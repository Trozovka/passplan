; PassPlan Windows installer (Inno Setup 6). Build: ISCC.exe navbook.iss
#define AppName "PassPlan"
#define AppVersion "1.6.1"
#define Publisher "John Winsome Munar"
#define Src "..\app\build\windows\x64\runner\Release"

[Setup]
AppId={{9B3E5D21-7C4A-4E8B-B6F2-1D9A0C7E3F54}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#Publisher}
AppPublisherURL=https://captainmunar.com/passplan/
AppSupportURL=https://captainmunar.com/passplan/guide.html
AppUpdatesURL=https://captainmunar.com/passplan/#download
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\installer\out
OutputBaseFilename=PassPlan-Setup-{#AppVersion}
SetupIconFile=..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\passplan.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"

[Files]
Source: "{#Src}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[InstallDelete]
; the app was called Navbook before version 1.4.0
Type: files; Name: "{app}\navbook.exe"
Type: files; Name: "{autoprograms}\Navbook.lnk"
Type: files; Name: "{autodesktop}\Navbook.lnk"

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\passplan.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\passplan.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\passplan.exe"; Description: "Open PassPlan now"; Flags: nowait postinstall skipifsilent
