#ifndef SourceRoot
  #define SourceRoot "C:\AlandoRevitPlugin\AlandoRevitOficial"
#endif

#ifndef MyappName
  #define MyappName "Revitiliano Brabo"
#endif

#ifndef MyAppVersion
  #define MyAppVersion "1.1.05"
#endif

#ifndef MyAppURL
  #define MyAppURL "<www.instagram.com/alan.araujo.revit>"
#endif

[Setup]
AppId={{2E1AB20C-1E22-4C87-84D8-5C50B5A0C8A1}
AppName={#MyappName}
AppVersion={#MyAppVersion}
AppPublisher=AlanAraujo
DefaultDirName={autopf}\{#MyappName}
DisableProgramGroupPage=yes
OutputDir=C:\AlandoRevitPlugin\AlandoRevitOficial_Installer_Backups\installer
OutputBaseFilename={#MyappName}-Installer
Compression=lzma2
SolidCompression=yes
WizardStyle=classic
PrivilegesRequired=lowest
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=revitiliano-brabo.ico
WizardImageFile=RevitilianoBraboLateral.png
WizardSmallImageFile=RevitilianoBraboTopo.png
WizardImageBackColor =$1D1D1D
LicenseFile=CONTRATO_DE_USO_SOFTWARE.md
DisableWelcomePage=no


[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Files]
Source: "C:\AlandoRevitPlugin\AlandoRevitOficial_Installer_Backups\installer\stage\app\AlandoRevitLauncher.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "C:\AlandoRevitPlugin\AlandoRevitOficial_Installer_Backups\installer\stage\payload\*"; DestDir: "{app}\payload"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "C:\AlandoRevitPlugin\AlandoRevitOficial_Installer_Backups\installer\stage\manifests\*"; DestDir: "{app}\manifests"; Flags: ignoreversion
Source: "revitiliano-brabo.ico"; DestDir: "{app}"

[Messages]
WelcomeLabel1=Bem-vindo ao REVITILIANO BRABO
WelcomeLabel2=Pronto para instalar o melhor plugin Revitiliano do mundo para Revit? Se prepara!

[Run]
Filename: "{app}\AlandoRevitLauncher.exe"; Parameters: "--install-all --silent --no-build --no-open-revit"; Flags: runhidden waituntilterminated

[UninstallRun]
Filename: "{app}\AlandoRevitLauncher.exe"; Parameters: "--uninstall-all --silent --no-build --no-open-revit"; RunOnceId: "{#MyappName}-Uninstall"; Flags: runhidden waituntilterminated




























