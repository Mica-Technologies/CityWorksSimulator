#!/usr/bin/env bash
# Builds the speech library with ONNX Runtime inside, for the system this runs on:
#   native/speech/build.sh <windows|linux|macos> <x64|arm64> <a folder to work in>
# It needs Python 3.10 or newer, CMake 3.28 or newer (below 4) and the usual C++ compiler (Visual Studio on Windows).
# ONNX Runtime comes from its own release on GitHub, and only the parts that the voice uses are built: operators.config.
set -euo pipefail
system=$1 cpu=$2 work=$3
version=1.23.2 commit=a83fc4d58cb48eb68890dd689f94f28288cf2278
here=$(cd "$(dirname "$0")" && pwd)
out=$here/../../game/speech/bin
python=$(command -v python3 || command -v python)
jobs=${JOBS:-$("$python" -c 'import os; print(os.cpu_count())')}
mkdir -p "$work" "$out"
work=$(cd "$work" && pwd)
if [ "$system" = windows ]; then here=$(cygpath -m "$here") work=$(cygpath -m "$work") out=$(cygpath -m "$out"); fi

if [ ! -d "$work/onnxruntime" ]; then
	git clone -q --depth 1 --branch "v$version" https://github.com/microsoft/onnxruntime.git "$work/onnxruntime"
fi
got=$(git -C "$work/onnxruntime" rev-parse HEAD)
echo "ONNX Runtime $version is $got"
[ "$got" = "$commit" ] || { echo "That is not the source this was written for: $commit" >&2; exit 1; }

args=(--config MinSizeRel --minimal_build --disable_ml_ops --include_ops_by_config "$here/operators.config"
	--enable_reduced_operator_type_support --skip_tests --skip_submodule_sync --parallel "$jobs" --compile_no_warning_as_error)
defines=(onnxruntime_BUILD_UNIT_TESTS=OFF CMAKE_POSITION_INDEPENDENT_CODE=ON)
more=()
case $system in
	windows) args+=(--enable_msvc_static_runtime); [ "$cpu" = arm64 ] && args+=(--arm64); more+=(-A "$([ "$cpu" = arm64 ] && echo ARM64 || echo x64)") ;;
	macos) arch=$([ "$cpu" = arm64 ] && echo arm64 || echo x86_64); args+=(--osx_arch "$arch" --apple_deploy_target 13.3); more+=("-DCMAKE_OSX_ARCHITECTURES=$arch" -DCMAKE_OSX_DEPLOYMENT_TARGET=13.3) ;;
	linux) args+=(--allow_running_as_root) ;;
esac
"$python" "$work/onnxruntime/tools/ci_build/build.py" --build_dir "$work/build-$cpu" "${args[@]}" --cmake_extra_defines "${defines[@]}"

cmake -S "$here" -B "$work/speech-$cpu" -DCMAKE_BUILD_TYPE=MinSizeRel "-DORT_SOURCE=$work/onnxruntime" "-DORT_BUILD=$work/build-$cpu/MinSizeRel" "-DOUT_NAME=cityspeech.$system.$cpu" ${more[@]+"${more[@]}"}
cmake --build "$work/speech-$cpu" --config MinSizeRel --verbose
made=$(find "$work/speech-$cpu" -name "cityspeech.$system.$cpu.*" \( -name '*.dll' -o -name '*.so' -o -name '*.dylib' \) | head -1)
[ "$system" = windows ] || strip -x "$made"
cp "$made" "$out/"
ls -l "$out"
