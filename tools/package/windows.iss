; The Windows installer. tools/package.mjs passes Version, Numeric, Arch, Source and Out.
;
; AppId is what makes a newer installer an upgrade: it finds the copy that is there and replaces it in
; place. Never change it. Saved games are in the player's own folder and are not touched, not even when
; the game is removed.

#define Name "Infrastructure Technician Simulator"
#define Exe "InfrastructureTechnicianSimulator.exe"

[Setup]
AppId={{6E0B7E0C-5E1B-4C55-9C5B-2F2C8D3C9A41}
AppName={#Name}
AppVersion={#Version}
AppVerName={#Name} {#Version}
AppPublisher=Mica Technologies
AppPublisherURL=https://github.com/Mica-Technologies/InfrastructureTechnicianSimulator
AppUpdatesURL=https://github.com/Mica-Technologies/InfrastructureTechnicianSimulator/releases
VersionInfoVersion={#Numeric}
DefaultDirName={autopf}\{#Name}
DefaultGroupName={#Name}
DisableProgramGroupPage=yes
DisableDirPage=auto
; For this user alone unless they choose everyone, so no administrator is needed.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog commandline
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif
MinVersion=10.0
CloseApplications=yes
LicenseFile={#Source}\LICENSE
SetupIconFile=icon.ico
UninstallDisplayIcon={app}\icon.ico
WizardStyle=modern
Compression=lzma2/normal
LZMAUseSeparateProcess=yes
OutputDir={#Out}
OutputBaseFilename=InfrastructureTechnicianSimulator-{#Version}-windows-{#Arch}-setup

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

; An older version's maps go first: a file that a new map no longer has must not stay behind.
[InstallDelete]
Type: filesandordirs; Name: "{app}\maps"

[Files]
Source: "{#Source}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "icon.ico"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#Name}"; Filename: "{app}\{#Exe}"; IconFilename: "{app}\icon.ico"
Name: "{autodesktop}\{#Name}"; Filename: "{app}\{#Exe}"; IconFilename: "{app}\icon.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\{#Exe}"; Description: "{cm:LaunchProgram,{#Name}}"; Flags: nowait postinstall skipifsilent
