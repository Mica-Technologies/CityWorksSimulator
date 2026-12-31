/* City Works Simulator: the voice of the radio, as a small library that Godot loads.
 *
 * It runs one speech model with ONNX Runtime and gives back sound: which sounds to make comes from
 * game/scripts/speech. There is one class, CitySpeech, with two methods that GDScript calls:
 *   open(model: PackedByteArray, threads: int) -> String      "" when it is ready, else what went wrong
 *   speak(tokens: PackedInt32Array, style: PackedFloat32Array, speed: float) -> PackedFloat32Array
 * Both may be called from any thread, one call at a time for each CitySpeech.
 *
 * Built with -DSPEECH_STATIC, ONNX Runtime is inside. Otherwise it is looked for beside this library, and without it
 * the game goes on with captions only. See native/speech/README.md.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "gdextension_interface.h"
#include "onnxruntime_c_api.h"

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#define SHOWN __declspec(dllexport)
#else
#include <dlfcn.h>
#define SHOWN __attribute__((visibility("default")))
#endif

/* A String, a StringName and a packed array as Godot keeps them on 64 bits: none is larger than two pointers. */
typedef struct { void *a[2]; } Opaque;

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithUtf8Chars name_new;
static GDExtensionInterfaceStringNewWithUtf8Chars string_new;
static GDExtensionInterfaceClassdbConstructObject2 object_new;
static GDExtensionInterfaceObjectSetInstance object_set;
static GDExtensionInterfacePackedByteArrayOperatorIndexConst bytes_at;
static GDExtensionInterfacePackedInt32ArrayOperatorIndexConst ints_at;
static GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst floats_at;
static GDExtensionInterfacePackedFloat32ArrayOperatorIndex floats_for;
static GDExtensionPtrConstructor floats_new;
static GDExtensionPtrDestructor name_free, string_free, bytes_free, ints_free, floats_free;
static GDExtensionPtrBuiltInMethod bytes_size, ints_size, floats_size, floats_resize;
static GDExtensionTypeFromVariantConstructorFunc to_bytes, to_ints, to_floats, to_int, to_float;
static GDExtensionVariantFromTypeConstructorFunc from_string, from_floats;
static Opaque class_name, parent_name;

static const OrtApi *ort;
static OrtEnv *env;

typedef struct {
	OrtSession *session;
	OrtMemoryInfo *memory;
	void *model; /* the session reads from it as long as it lives */
} Speech;

/* ------------------------------------------------------------------------------------------ ONNX Runtime */

static const char *find_runtime(void) {
	const OrtApiBase *base = NULL;
	if (ort) return NULL;
#ifdef SPEECH_STATIC
	base = OrtGetApiBase();
#else
	const OrtApiBase *(ORT_API_CALL * get)(void) = NULL;
#ifdef _WIN32
	/* By its whole path: Windows has an older one of its own by the same name. */
	wchar_t at[2048];
	HMODULE me = NULL, it = NULL;
	GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCWSTR)&find_runtime, &me);
	DWORD n = GetModuleFileNameW(me, at, 2000);
	while (n > 0 && at[n - 1] != L'\\' && at[n - 1] != L'/') n--;
	at[n] = 0;
	wcscat(at, L"onnxruntime.dll");
	it = LoadLibraryExW(at, NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
	if (it) *(FARPROC *)&get = GetProcAddress(it, "OrtGetApiBase");
#else
	Dl_info me;
	char at[4096];
	void *it = NULL;
	if (dladdr((void *)&find_runtime, &me) && me.dli_fname && strlen(me.dli_fname) < 4000) {
		strcpy(at, me.dli_fname);
		char *end = strrchr(at, '/');
		end = end ? end + 1 : at;
#ifdef __APPLE__
		strcpy(end, "libonnxruntime.dylib");
#else
		strcpy(end, "libonnxruntime.so");
#endif
		it = dlopen(at, RTLD_NOW | RTLD_LOCAL);
	}
	if (it) *(void **)&get = dlsym(it, "OrtGetApiBase");
#endif
	if (!get) return "ONNX Runtime is not there";
	base = get();
#endif
	/* The oldest that has all that is used here. */
	ort = base ? base->GetApi(17) : NULL;
	return ort ? NULL : "ONNX Runtime is too old";
}

#ifndef _WIN32
#include <pthread.h>
#include <sys/mman.h>
/*
 * Memory for the model. malloc on macOS and Linux keeps the large blocks that a line took, some 250 MB of them, in case
 * they are wanted again. These go back to the system when the line is done. Until then a few are kept: a new one is slow.
 * On Windows large blocks go back by themselves.
 */
#define PAGE 65536
#define BIG (1 << 20)
#define KEEP 12
static const OrtMemoryInfo *pages_are;
static pthread_mutex_t pages_lock = PTHREAD_MUTEX_INITIALIZER;
static struct { char *at; size_t size; } spare[KEEP];

static void *ORT_API_CALL pages_alloc(OrtAllocator *me, size_t n) {
	(void)me;
	char *p = NULL;
	if (n > SIZE_MAX / 2) return NULL;
	if (n < BIG) {
		if (posix_memalign((void **)&p, 64, n + 64)) return NULL;
		*(size_t *)p = 0;
		return p + 64;
	}
	size_t all = (n + 2 * PAGE - 1) / PAGE * PAGE;
	int best = -1;
	pthread_mutex_lock(&pages_lock);
	for (int i = 0; i < KEEP; i++)
		if (spare[i].at && spare[i].size >= all && spare[i].size / 2 <= all && (best < 0 || spare[i].size < spare[best].size)) best = i;
	if (best >= 0) {
		p = spare[best].at;
		spare[best].at = NULL;
	}
	pthread_mutex_unlock(&pages_lock);
	if (p) return p + PAGE;
	p = mmap(NULL, all, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
	if (p == MAP_FAILED) return NULL;
	*(size_t *)(p + PAGE - 64) = all;
	return p + PAGE;
}

static void ORT_API_CALL pages_free(OrtAllocator *me, void *q) {
	(void)me;
	if (!q) return;
	size_t all = *(size_t *)((char *)q - 64);
	if (!all) {
		free((char *)q - 64);
		return;
	}
	char *p = (char *)q - PAGE;
	int least = 0;
	pthread_mutex_lock(&pages_lock);
	for (int i = 0; i < KEEP; i++) {
		if (!spare[i].at) { least = i; break; }
		if (spare[i].size < spare[least].size) least = i;
	}
	char *out = spare[least].at;
	size_t size = spare[least].size;
	spare[least].at = p;
	spare[least].size = all;
	pthread_mutex_unlock(&pages_lock);
	if (out) munmap(out, size);
}

/* Between two lines. */
static void pages_drop(void) {
	pthread_mutex_lock(&pages_lock);
	for (int i = 0; i < KEEP; i++) {
		if (spare[i].at) munmap(spare[i].at, spare[i].size);
		spare[i].at = NULL;
	}
	pthread_mutex_unlock(&pages_lock);
}

static const OrtMemoryInfo *ORT_API_CALL pages_info(const OrtAllocator *me) {
	(void)me;
	return pages_are;
}
static OrtAllocator pages = { .version = ORT_API_VERSION, .Alloc = pages_alloc, .Free = pages_free, .Info = pages_info };
#else
static void pages_drop(void) {}
#endif

static int failed(OrtStatus *st, char *why, size_t room) {
	if (!st) return 0;
	snprintf(why, room, "%s", ort->GetErrorMessage(st));
	ort->ReleaseStatus(st);
	return 1;
}

static void shut(Speech *s) {
	if (s->session) ort->ReleaseSession(s->session);
	pages_drop();
	if (s->memory) ort->ReleaseMemoryInfo(s->memory);
	free(s->model);
	memset(s, 0, sizeof *s);
}

static void open_model(Speech *s, const uint8_t *model, int64_t size, int64_t threads, char *why, size_t room) {
	OrtSessionOptions *o = NULL;
	const char *lack = find_runtime();
	why[0] = 0;
	if (lack) {
		snprintf(why, room, "%s", lack);
		return;
	}
	shut(s);
	if (!model || size <= 0) {
		snprintf(why, room, "There is no model");
		return;
	}
	s->model = malloc((size_t)size);
	if (!s->model) {
		snprintf(why, room, "There is no memory for the model");
		return;
	}
	memcpy(s->model, model, (size_t)size);
	if (!env && failed(ort->CreateEnv(ORT_LOGGING_LEVEL_ERROR, "city", &env), why, room)) goto out;
#ifndef _WIN32
	if (!pages_are) {
		OrtMemoryInfo *are = NULL;
		if (failed(ort->CreateCpuMemoryInfo(OrtDeviceAllocator, OrtMemTypeDefault, &are), why, room)) goto out;
		pages_are = are;
		if (failed(ort->RegisterAllocator(env, &pages), why, room)) goto out;
	}
#endif
	if (failed(ort->CreateSessionOptions(&o), why, room)) goto out;
	if (failed(ort->SetIntraOpNumThreads(o, threads > 0 ? (int)threads : 1), why, room)) goto out;
	if (failed(ort->SetInterOpNumThreads(o, 1), why, room)) goto out;
	/* A thread that waits must sleep: spinning would take the time from the game. */
	if (failed(ort->AddSessionConfigEntry(o, "session.intra_op.allow_spinning", "0"), why, room)) goto out;
	if (failed(ort->AddSessionConfigEntry(o, "session.use_ort_model_bytes_directly", "1"), why, room)) goto out;
	/* Lines differ in length, and memory kept for the longest one is never given back. */
	if (failed(ort->DisableCpuMemArena(o), why, room)) goto out;
#ifndef _WIN32
	if (failed(ort->AddSessionConfigEntry(o, "session.use_env_allocators", "1"), why, room)) goto out;
#endif
	if (failed(ort->DisableMemPattern(o), why, room)) goto out;
	if (failed(ort->CreateSessionFromArray(env, s->model, (size_t)size, o, &s->session), why, room)) goto out;
	failed(ort->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &s->memory), why, room);
out:
	if (o) ort->ReleaseSessionOptions(o);
	if (why[0]) shut(s);
}

/* Gives the sound in `out`, to be let go with ReleaseValue, and how many samples it has. */
static int64_t run_model(Speech *s, const int32_t *tokens, int64_t n, const float *style, int64_t m, float speed, OrtValue **out, float **sound) {
	static const char *in_names[] = { "input_ids", "style", "speed" }, *out_names[] = { "waveform" };
	int64_t shape_t[] = { 1, n }, shape_s[] = { 1, m }, shape_v[] = { 1 }, count = 0;
	OrtValue *in[3] = { NULL, NULL, NULL };
	OrtTensorTypeAndShapeInfo *info = NULL;
	char why[512] = "";
	int64_t *ids;
	size_t len = 0;
	if (!s->session || n <= 0 || m <= 0) return 0;
	ids = malloc((size_t)n * sizeof *ids);
	if (!ids) return 0;
	for (int64_t i = 0; i < n; i++) ids[i] = tokens[i];
	if (failed(ort->CreateTensorWithDataAsOrtValue(s->memory, ids, (size_t)n * sizeof *ids, shape_t, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &in[0]), why, sizeof why)) goto out;
	if (failed(ort->CreateTensorWithDataAsOrtValue(s->memory, (void *)style, (size_t)m * sizeof *style, shape_s, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &in[1]), why, sizeof why)) goto out;
	if (failed(ort->CreateTensorWithDataAsOrtValue(s->memory, &speed, sizeof speed, shape_v, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &in[2]), why, sizeof why)) goto out;
	if (failed(ort->Run(s->session, NULL, in_names, (const OrtValue *const *)in, 3, out_names, 1, out), why, sizeof why)) goto out;
	if (failed(ort->GetTensorTypeAndShape(*out, &info), why, sizeof why)) goto out;
	if (failed(ort->GetTensorShapeElementCount(info, &len), why, sizeof why)) goto out;
	if (failed(ort->GetTensorMutableData(*out, (void **)sound), why, sizeof why)) goto out;
	count = (int64_t)len;
out:
	if (why[0]) fprintf(stderr, "Speech: %s\n", why);
	if (info) ort->ReleaseTensorTypeAndShapeInfo(info);
	for (int i = 0; i < 3; i++)
		if (in[i]) ort->ReleaseValue(in[i]);
	free(ids);
	return count;
}

/* ------------------------------------------------------------------------------------------------ Godot */

static int64_t size_of(GDExtensionPtrBuiltInMethod size, GDExtensionConstTypePtr array) {
	int64_t n = 0;
	size((GDExtensionTypePtr)array, NULL, &n, 0);
	return n;
}

static void do_open(Speech *s, GDExtensionConstTypePtr model, int64_t threads, GDExtensionTypePtr r_string) {
	char why[512];
	int64_t n = size_of(bytes_size, model);
	open_model(s, n > 0 ? bytes_at(model, 0) : NULL, n, threads, why, sizeof why);
	string_free(r_string);
	string_new(r_string, why);
}

static void do_speak(Speech *s, GDExtensionConstTypePtr tokens, GDExtensionConstTypePtr style, double speed, GDExtensionTypePtr r_floats) {
	OrtValue *out = NULL;
	float *sound = NULL;
	int64_t n = size_of(ints_size, tokens), m = size_of(floats_size, style), got = 0, ok = 0;
	if (n > 0 && m > 0) got = run_model(s, ints_at(tokens, 0), n, floats_at(style, 0), m, (float)speed, &out, &sound);
	const void *args[] = { &got };
	floats_resize(r_floats, args, &ok, 1);
	if (got > 0) memcpy(floats_for(r_floats, 0), sound, (size_t)got * sizeof *sound);
	if (out) ort->ReleaseValue(out);
	pages_drop();
}

static void ptr_open(void *u, GDExtensionClassInstancePtr s, const GDExtensionConstTypePtr *a, GDExtensionTypePtr r) {
	(void)u;
	do_open(s, a[0], *(const int64_t *)a[1], r);
}

static void ptr_speak(void *u, GDExtensionClassInstancePtr s, const GDExtensionConstTypePtr *a, GDExtensionTypePtr r) {
	(void)u;
	do_speak(s, a[0], a[1], *(const double *)a[2], r);
}

static int wrong(GDExtensionInt n, GDExtensionInt want, GDExtensionCallError *e) {
	if (n == want) return 0;
	e->error = n < want ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
	e->expected = (int32_t)want;
	return 1;
}

static void call_open(void *u, GDExtensionClassInstancePtr s, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	Opaque model, said;
	int64_t threads = 1;
	(void)u;
	if (wrong(n, 2, e)) return;
	to_bytes(&model, (GDExtensionVariantPtr)a[0]);
	to_int(&threads, (GDExtensionVariantPtr)a[1]);
	string_new(&said, "");
	do_open(s, &model, threads, &said);
	from_string(r, &said);
	string_free(&said);
	bytes_free(&model);
	e->error = GDEXTENSION_CALL_OK;
}

static void call_speak(void *u, GDExtensionClassInstancePtr s, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	Opaque tokens, style, sound;
	double speed = 1.0;
	(void)u;
	if (wrong(n, 3, e)) return;
	to_ints(&tokens, (GDExtensionVariantPtr)a[0]);
	to_floats(&style, (GDExtensionVariantPtr)a[1]);
	to_float(&speed, (GDExtensionVariantPtr)a[2]);
	floats_new(&sound, NULL);
	do_speak(s, &tokens, &style, speed, &sound);
	from_floats(r, &sound);
	floats_free(&sound);
	floats_free(&style);
	ints_free(&tokens);
	e->error = GDEXTENSION_CALL_OK;
}

static GDExtensionObjectPtr create(void *u, GDExtensionBool notify) {
	(void)u;
	(void)notify;
	GDExtensionObjectPtr o = object_new(&parent_name);
	object_set(o, &class_name, calloc(1, sizeof(Speech)));
	return o;
}

static void destroy(void *u, GDExtensionClassInstancePtr s) {
	(void)u;
	if (ort) shut(s);
	free(s);
}

static void add_method(GDExtensionInterfaceClassdbRegisterExtensionClassMethod add, const char *name, GDExtensionClassMethodCall call, GDExtensionClassMethodPtrCall ptrcall, GDExtensionVariantType gives, int n, const char *const *names, const GDExtensionVariantType *types, const GDExtensionClassMethodArgumentMetadata *kinds) {
	Opaque own, none, empty, arg[4];
	GDExtensionPropertyInfo back, args[4];
	GDExtensionClassMethodInfo m;
	GDExtensionClassMethodArgumentMetadata meta[4];
	name_new(&own, name);
	name_new(&none, "");
	string_new(&empty, "");
	memset(&back, 0, sizeof back);
	back.type = gives;
	back.name = &none;
	back.class_name = &none;
	back.hint_string = &empty;
	back.usage = 6; /* PROPERTY_USAGE_DEFAULT */
	for (int i = 0; i < n; i++) {
		name_new(&arg[i], names[i]);
		args[i] = back;
		args[i].type = types[i];
		args[i].name = &arg[i];
		meta[i] = kinds[i];
	}
	memset(&m, 0, sizeof m);
	m.name = &own;
	m.call_func = call;
	m.ptrcall_func = ptrcall;
	m.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
	m.has_return_value = 1;
	m.return_value_info = &back;
	m.argument_count = (uint32_t)n;
	m.arguments_info = args;
	m.arguments_metadata = meta;
	add(library, &class_name, &m);
	for (int i = 0; i < n; i++) name_free(&arg[i]);
	string_free(&empty);
	name_free(&none);
	name_free(&own);
}

static GDExtensionInterfaceGetProcAddress get_proc;

static void start(void *u, GDExtensionInitializationLevel level) {
	(void)u;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
#define GET(var, type, name) var = (type)get_proc(name)
	GDExtensionInterfaceVariantGetPtrBuiltinMethod builtin;
	GDExtensionInterfaceVariantGetPtrConstructor maker;
	GDExtensionInterfaceVariantGetPtrDestructor ender;
	GDExtensionInterfaceGetVariantToTypeConstructor to;
	GDExtensionInterfaceGetVariantFromTypeConstructor from;
	GDExtensionInterfaceClassdbRegisterExtensionClass4 add_class;
	GDExtensionInterfaceClassdbRegisterExtensionClassMethod add;
	GET(name_new, GDExtensionInterfaceStringNameNewWithUtf8Chars, "string_name_new_with_utf8_chars");
	GET(string_new, GDExtensionInterfaceStringNewWithUtf8Chars, "string_new_with_utf8_chars");
	GET(object_new, GDExtensionInterfaceClassdbConstructObject2, "classdb_construct_object2");
	GET(object_set, GDExtensionInterfaceObjectSetInstance, "object_set_instance");
	GET(bytes_at, GDExtensionInterfacePackedByteArrayOperatorIndexConst, "packed_byte_array_operator_index_const");
	GET(ints_at, GDExtensionInterfacePackedInt32ArrayOperatorIndexConst, "packed_int32_array_operator_index_const");
	GET(floats_at, GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst, "packed_float32_array_operator_index_const");
	GET(floats_for, GDExtensionInterfacePackedFloat32ArrayOperatorIndex, "packed_float32_array_operator_index");
	GET(builtin, GDExtensionInterfaceVariantGetPtrBuiltinMethod, "variant_get_ptr_builtin_method");
	GET(maker, GDExtensionInterfaceVariantGetPtrConstructor, "variant_get_ptr_constructor");
	GET(ender, GDExtensionInterfaceVariantGetPtrDestructor, "variant_get_ptr_destructor");
	GET(to, GDExtensionInterfaceGetVariantToTypeConstructor, "get_variant_to_type_constructor");
	GET(from, GDExtensionInterfaceGetVariantFromTypeConstructor, "get_variant_from_type_constructor");
	GET(add_class, GDExtensionInterfaceClassdbRegisterExtensionClass4, "classdb_register_extension_class4");
	GET(add, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method");
	name_free = ender(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	string_free = ender(GDEXTENSION_VARIANT_TYPE_STRING);
	bytes_free = ender(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	ints_free = ender(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
	floats_free = ender(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
	floats_new = maker(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, 0);
	to_bytes = to(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	to_ints = to(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
	to_floats = to(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
	to_int = to(GDEXTENSION_VARIANT_TYPE_INT);
	to_float = to(GDEXTENSION_VARIANT_TYPE_FLOAT);
	from_string = from(GDEXTENSION_VARIANT_TYPE_STRING);
	from_floats = from(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
	Opaque size, resize;
	name_new(&size, "size");
	name_new(&resize, "resize");
	/* The numbers are Godot's marks for the form of a method: see extension_api.json. */
	bytes_size = builtin(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, &size, 3173160232);
	ints_size = builtin(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, &size, 3173160232);
	floats_size = builtin(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, &size, 3173160232);
	floats_resize = builtin(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, &resize, 848867239);
	name_free(&size);
	name_free(&resize);
	if (!bytes_size || !ints_size || !floats_size || !floats_resize) return;

	name_new(&class_name, "CitySpeech");
	name_new(&parent_name, "RefCounted");
	GDExtensionClassCreationInfo4 c;
	memset(&c, 0, sizeof c);
	c.is_exposed = 1;
	c.create_instance_func = create;
	c.free_instance_func = destroy;
	add_class(library, &class_name, &parent_name, &c);
	{
		static const char *const names[] = { "model", "threads" };
		static const GDExtensionVariantType types[] = { GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_INT };
		static const GDExtensionClassMethodArgumentMetadata kinds[] = { GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64 };
		add_method(add, "open", call_open, ptr_open, GDEXTENSION_VARIANT_TYPE_STRING, 2, names, types, kinds);
	}
	{
		static const char *const names[] = { "tokens", "style", "speed" };
		static const GDExtensionVariantType types[] = { GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, GDEXTENSION_VARIANT_TYPE_FLOAT };
		static const GDExtensionClassMethodArgumentMetadata kinds[] = { GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_REAL_IS_DOUBLE };
		add_method(add, "speak", call_speak, ptr_speak, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, 3, names, types, kinds);
	}
}

static void stop(void *u, GDExtensionInitializationLevel level) {
	(void)u;
	if (level != GDEXTENSION_INITIALIZATION_SCENE || !name_free) return;
	GDExtensionInterfaceClassdbUnregisterExtensionClass drop = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get_proc("classdb_unregister_extension_class");
	drop(library, &class_name);
	name_free(&class_name);
	name_free(&parent_name);
}

SHOWN GDExtensionBool city_speech_init(GDExtensionInterfaceGetProcAddress proc, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *r) {
	get_proc = proc;
	library = lib;
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r->initialize = start;
	r->deinitialize = stop;
	return 1;
}
