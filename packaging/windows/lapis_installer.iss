; =============================================================================
; Lapis Toolchain - Inno Setup Installer Script
; =============================================================================
#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

#ifndef SourceDir
  #define SourceDir "..\..\scratch\installer_stage"
#endif

#ifndef OutputDir
  #define OutputDir "..\..\bin\windows"
#endif

#ifndef OutputBaseFilename
  #define OutputBaseFilename "lapis-setup-windows-x86_64"
#endif

[Setup]
AppId={{D1A2E3B4-5C6D-7E8F-9A0B-1C2D3E4F5A6B}
AppName=Lapis
AppVersion={#AppVersion}
AppPublisher=LibGodot Crystal Contributors
AppPublisherURL=https://github.com/sol-vin/lapis
AppSupportURL=https://github.com/sol-vin/lapis/issues
AppUpdatesURL=https://github.com/sol-vin/lapis/releases
DefaultDirName={autopf}\Lapis
DefaultGroupName=Lapis Toolchain
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseFilename}
Compression=lzma2/normal
LZMANumBlockThreads=4
SolidCompression=no
WizardStyle=modern
ChangesEnvironment=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
UninstallDisplayIcon={app}\bin\lapis.exe

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "envPath"; Description: "Add Lapis to PATH environment variable"; GroupDescription: "Environment Settings:"; Flags: checkedonce

[Files]
Source: "{#SourceDir}\lapis.exe"; DestDir: "{app}\bin"; Flags: ignoreversion
Source: "{#SourceDir}\vswhere.exe"; DestDir: "{app}\bin"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\crystalline.exe"; DestDir: "{app}\bin"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\radare2.exe"; DestDir: "{app}\bin"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\r2.exe"; DestDir: "{app}\bin"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\*.dll"; DestDir: "{app}\bin"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\lib\*.lib"; DestDir: "{app}\lib"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\addons\crystal_integration\*"; DestDir: "{app}\addons\crystal_integration"; Flags: ignoreversion recursesubdirs createallsubdirs skipifsourcedoesntexist
Source: "{#SourceDir}\README.md"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\LICENSE"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#SourceDir}\install_deps.ps1"; DestDir: "{tmp}"; Flags: deleteafterinstall
Source: "{#SourceDir}\innosetup-installer.exe"; DestDir: "{tmp}"; Flags: ignoreversion skipifsourcedoesntexist deleteafterinstall

[Icons]
Name: "{group}\Lapis Command Prompt"; Filename: "{cmd}"; Parameters: "/k ""{app}\bin\lapis.exe --help"""
Name: "{group}\Uninstall Lapis"; Filename: "{uninstallexe}"

[Code]
var
  PrereqPage: TInputOptionWizardPage;
  HasCrystal: Boolean;
  HasCrystalEnv: Boolean;
  HasMSVC: Boolean;
  HasRadare2: Boolean;
  HasGit: Boolean;
  HasCrystalline: Boolean;
  HasInnoSetup: Boolean;

function IsCommandInPath(const Cmd: string): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(ExpandConstant('{cmd}'), '/c where ' + Cmd + ' > nul 2>&1', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

function CanRunExecutable(const ExePath: string; const VerArg: string): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(ExpandConstant('{cmd}'), '/c ""' + ExePath + '" ' + VerArg + ' > nul 2>&1"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

function FindCrystalExecutable(): string;
var
  UserProf: string;
  LocalApp: string;
  Cand: string;
begin
  Result := '';
  UserProf := GetEnv('USERPROFILE');
  LocalApp := ExpandConstant('{localappdata}');

  Cand := LocalApp + '\Programs\Crystal\crystal.exe';
  if FileExists(Cand) then begin Result := Cand; Exit; end;
  Cand := LocalApp + '\Programs\Crystal\bin\crystal.exe';
  if FileExists(Cand) then begin Result := Cand; Exit; end;

  if UserProf <> '' then
  begin
    Cand := UserProf + '\scoop\apps\crystal\current\crystal.exe';
    if FileExists(Cand) then begin Result := Cand; Exit; end;
    Cand := UserProf + '\scoop\apps\crystal\current\bin\crystal.exe';
    if FileExists(Cand) then begin Result := Cand; Exit; end;
    Cand := UserProf + '\scoop\shims\crystal.exe';
    if FileExists(Cand) then begin Result := Cand; Exit; end;
  end;

  if FileExists('C:\Program Files\Crystal\crystal.exe') then begin Result := 'C:\Program Files\Crystal\crystal.exe'; Exit; end;
  if FileExists('C:\Program Files\Crystal\bin\crystal.exe') then begin Result := 'C:\Program Files\Crystal\bin\crystal.exe'; Exit; end;
  if FileExists('C:\Crystal\crystal.exe') then begin Result := 'C:\Crystal\crystal.exe'; Exit; end;
  if FileExists('C:\Crystal\bin\crystal.exe') then begin Result := 'C:\Crystal\bin\crystal.exe'; Exit; end;

  if IsCommandInPath('crystal.exe') then
    Result := 'crystal.exe';
end;

function CheckCrystalInstalled(): Boolean;
var
  CrystalExe: string;
  VerFile: string;
  VerOut: AnsiString;
  VerStr: string;
  ResultCode: Integer;
begin
  CrystalExe := FindCrystalExecutable();
  if CrystalExe = '' then
  begin
    Result := False;
    Exit;
  end;

  VerFile := ExpandConstant('{tmp}\crystal_ver_check.txt');
  DeleteFile(VerFile);
  if Exec(ExpandConstant('{cmd}'), '/c ""' + CrystalExe + '" --version > "' + VerFile + '" 2>&1"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and
     (ResultCode = 0) and LoadStringFromFile(VerFile, VerOut) then
  begin
    VerStr := String(VerOut);
    Result := IsCommandInPath('crystal.exe') and
              ((Pos('Crystal 1.2', VerStr) > 0) or (Pos('Crystal 1.3', VerStr) > 0) or (Pos('Crystal 2.', VerStr) > 0));
  end
  else
    Result := False;
  DeleteFile(VerFile);
end;

function HasEnvVarRegistered(const VarName: string): Boolean;
var
  Val: string;
begin
  Result := (RegQueryStringValue(HKCU, 'Environment', VarName, Val) and (Trim(Val) <> '')) or
            (RegQueryStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', VarName, Val) and (Trim(Val) <> ''));
end;

function CheckCrystalEnvConfigured(): Boolean;
begin
  Result := HasEnvVarRegistered('CRYSTAL_ENV') and
            HasEnvVarRegistered('CRYSTAL_PATH') and
            HasEnvVarRegistered('CRYSTAL_LIBRARY_PATH');
end;

function CheckMSVCInstalled(): Boolean;
var
  PF86: string;
  PF: string;
  VsWhere: string;
  OutFile: string;
  OutText: AnsiString;
  ResultCode: Integer;
begin
  PF86 := GetEnv('ProgramFiles(x86)');
  PF := GetEnv('ProgramFiles');
  VsWhere := '';
  if (PF86 <> '') and FileExists(PF86 + '\Microsoft Visual Studio\Installer\vswhere.exe') then
    VsWhere := PF86 + '\Microsoft Visual Studio\Installer\vswhere.exe'
  else if (PF <> '') and FileExists(PF + '\Microsoft Visual Studio\Installer\vswhere.exe') then
    VsWhere := PF + '\Microsoft Visual Studio\Installer\vswhere.exe';

  if VsWhere <> '' then
  begin
    OutFile := ExpandConstant('{tmp}\vswhere_check.txt');
    DeleteFile(OutFile);
    if Exec(ExpandConstant('{cmd}'), '/c ""' + VsWhere + '" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath > "' + OutFile + '" 2>&1"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and
       (ResultCode = 0) and LoadStringFromFile(OutFile, OutText) then
    begin
      DeleteFile(OutFile);
      if Trim(String(OutText)) <> '' then
      begin
        Result := True;
        Exit;
      end;
    end;
    DeleteFile(OutFile);
  end;

  Result := DirExists('C:\Program Files\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC') or
            DirExists('C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC') or
            DirExists('C:\Program Files\Microsoft Visual Studio\2022\Professional\VC\Tools\MSVC') or
            DirExists('C:\Program Files\Microsoft Visual Studio\2022\Enterprise\VC\Tools\MSVC') or
            DirExists('C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC') or
            DirExists('C:\Program Files (x86)\Microsoft Visual Studio\2019\BuildTools\VC\Tools\MSVC') or
            DirExists('C:\Program Files (x86)\Microsoft Visual Studio\2019\Community\VC\Tools\MSVC');
end;

function CheckRadare2Installed(): Boolean;
begin
  Result := IsCommandInPath('radare2.exe') and CanRunExecutable('radare2.exe', '-v');
end;

function CheckGitInstalled(): Boolean;
begin
  Result := IsCommandInPath('git.exe') and CanRunExecutable('git.exe', '--version');
end;

function CheckCrystallineInstalled(): Boolean;
var
  UserProf: string;
  ProgFiles: string;
begin
  UserProf := GetEnv('USERPROFILE');
  ProgFiles := GetEnv('ProgramFiles');
  Result := IsCommandInPath('crystalline.exe') or
            ((ProgFiles <> '') and FileExists(ProgFiles + '\Lapis\bin\crystalline.exe')) or
            FileExists('C:\Program Files\Lapis\bin\crystalline.exe') or
            FileExists('C:\Program Files\crystalline\bin\crystalline.exe') or
            FileExists('C:\crystalline\bin\crystalline.exe') or
            ((UserProf <> '') and FileExists(UserProf + '\scoop\shims\crystalline.exe')) or
            ((UserProf <> '') and FileExists(UserProf + '\scoop\apps\crystalline\current\crystalline.exe')) or
            FileExists(ExpandConstant('{localappdata}\Programs\Lapis\bin\crystalline.exe'));
end;

function CheckInnoSetupInstalled(): Boolean;
begin
  Result := IsCommandInPath('iscc.exe') and CanRunExecutable('iscc.exe', '/?');
end;

function AppendPathSafely(const ExistingPath: string; const Entry: string): string;
begin
  if Trim(ExistingPath) = '' then
    Result := Entry
  else if ExistingPath[Length(ExistingPath)] = ';' then
    Result := ExistingPath + Entry
  else
    Result := ExistingPath + ';' + Entry;
end;

procedure InitializeWizard;
var
  Desc: string;
begin
  HasCrystal := CheckCrystalInstalled();
  HasCrystalEnv := CheckCrystalEnvConfigured();
  HasMSVC := CheckMSVCInstalled();
  HasRadare2 := CheckRadare2Installed();
  HasGit := CheckGitInstalled();
  HasCrystalline := CheckCrystallineInstalled();
  HasInnoSetup := CheckInnoSetupInstalled();

  PrereqPage := CreateInputOptionPage(
    wpSelectDir,
    'Companion Development Tools',
    'Detect and install optional & companion development tools',
    'Lapis embeds the LLVM 24 Crystal compiler, stdlib VFS, and in-process LLD linker directly inside lapis_compiler.dll — no external Crystal or Make installation is required.' + #13#10 +
    'Select any companion tools below to have the installer configure them automatically.',
    False, False
  );

  // 0: MSVC C++ Build Tools & Windows SDK (provides Windows system .lib files for in-process lld-link)
  if HasMSVC then
    Desc := 'MSVC C++ Build Tools & Windows SDK (Found on system)'
  else
    Desc := 'Install MSVC C++ Build Tools & Windows SDK (Needed for Windows system .lib linking)';
  PrereqPage.Add(Desc);
  PrereqPage.Values[0] := not HasMSVC;

  // 1: radare2 Debugger
  if HasRadare2 then
    Desc := 'radare2 Native Debugger & Decompiler (Verified in PATH)'
  else
    Desc := 'Install radare2 Native Debugger (Recommended for in-editor debugging & decompilation)';
  PrereqPage.Add(Desc);
  PrereqPage.Values[1] := not HasRadare2;

  // 2: Git
  if HasGit then
    Desc := 'Git for Windows (Verified in PATH)'
  else
    Desc := 'Install & Register Git (Recommended for shard repository fetching)';
  PrereqPage.Add(Desc);
  PrereqPage.Values[2] := not HasGit;

  // 3: Optional Standalone Crystal CLI
  if HasCrystal and HasCrystalEnv then
    Desc := 'Standalone Crystal CLI (Verified in PATH — optional; compiler is already embedded)'
  else
    Desc := 'Standalone Crystal CLI & Shards (Optional — Crystal compiler is already embedded in Lapis)';
  PrereqPage.Add(Desc);
  PrereqPage.Values[3] := False;

  // 4: Crystalline LSP
  if HasCrystalline then
    Desc := 'Crystalline Language Server (Found on system)'
  else
    Desc := 'Crystalline LSP (Optional - requires custom Windows build or WSL)';
  PrereqPage.Add(Desc);
  PrereqPage.Values[4] := False;

  // 5: Inno Setup Compiler
  if HasInnoSetup then
    Desc := 'Inno Setup Compiler (Verified in PATH)'
  else
    Desc := 'Install Inno Setup Compiler (Optional - for packaging Windows game installers)';
  PrereqPage.Add(Desc);
  PrereqPage.Values[5] := False;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  DepsToInstall: string;
  PsArgs: string;
  ResultCode: Integer;
  ScriptPath: string;
  LogPath: string;
  PowerShellExe: string;
  AppBinDir: string;
  OrigPath: string;
  NewPath: string;
begin
  if CurStep = ssPostInstall then
  begin
    AppBinDir := ExpandConstant('{app}\bin');

    // 1. PATH Registration
    if WizardIsTaskSelected('envPath') then
    begin
      if IsAdminInstallMode then
      begin
        if RegQueryStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', OrigPath) then
        begin
          if Pos(Uppercase(AppBinDir), Uppercase(OrigPath)) = 0 then
          begin
            NewPath := AppendPathSafely(OrigPath, AppBinDir);
            if not RegWriteStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', NewPath) then
            begin
              if RegQueryStringValue(HKCU, 'Environment', 'Path', OrigPath) then
              begin
                if Pos(Uppercase(AppBinDir), Uppercase(OrigPath)) = 0 then
                  RegWriteStringValue(HKCU, 'Environment', 'Path', AppendPathSafely(OrigPath, AppBinDir));
              end
              else
                RegWriteStringValue(HKCU, 'Environment', 'Path', AppBinDir);
            end;
          end;
        end;
      end
      else
      begin
        if RegQueryStringValue(HKCU, 'Environment', 'Path', OrigPath) then
        begin
          if Pos(Uppercase(AppBinDir), Uppercase(OrigPath)) = 0 then
            RegWriteStringValue(HKCU, 'Environment', 'Path', AppendPathSafely(OrigPath, AppBinDir));
        end
        else
        begin
          RegWriteStringValue(HKCU, 'Environment', 'Path', AppBinDir);
        end;
      end;
    end;

    // 2. Companion Dependency Auto-Installation (skipped when /SKIPDEPS=1 or no items selected)
    if ExpandConstant('{param:SKIPDEPS|0}') = '1' then
      Exit;

    DepsToInstall := '';
    if PrereqPage.Values[0] then
    begin
      if Length(DepsToInstall) > 0 then DepsToInstall := DepsToInstall + ',';
      DepsToInstall := DepsToInstall + 'vctools';
    end;
    if PrereqPage.Values[1] then
    begin
      if Length(DepsToInstall) > 0 then DepsToInstall := DepsToInstall + ',';
      DepsToInstall := DepsToInstall + 'radare2';
    end;
    if PrereqPage.Values[2] then
    begin
      if Length(DepsToInstall) > 0 then DepsToInstall := DepsToInstall + ',';
      DepsToInstall := DepsToInstall + 'git';
    end;
    if PrereqPage.Values[3] then
    begin
      if Length(DepsToInstall) > 0 then DepsToInstall := DepsToInstall + ',';
      DepsToInstall := DepsToInstall + 'crystal';
    end;
    if PrereqPage.Values[4] then
    begin
      if Length(DepsToInstall) > 0 then DepsToInstall := DepsToInstall + ',';
      DepsToInstall := DepsToInstall + 'crystalline';
    end;
    if PrereqPage.Values[5] then
    begin
      if Length(DepsToInstall) > 0 then DepsToInstall := DepsToInstall + ',';
      DepsToInstall := DepsToInstall + 'innosetup';
    end;

    ScriptPath := ExpandConstant('{tmp}\install_deps.ps1');
    LogPath := ExpandConstant('{app}\install_deps.log');
    if (Length(DepsToInstall) > 0) and FileExists(ScriptPath) then
    begin
      PowerShellExe := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
      if not FileExists(PowerShellExe) then
        PowerShellExe := 'powershell.exe';

      WizardForm.StatusLabel.Caption := 'Installing selected companion development tools...';
      PsArgs := '-NoProfile -ExecutionPolicy Bypass -File "' + ScriptPath + '" -Tools "' + DepsToInstall + '" -InstallBinDir "' + AppBinDir + '" -LogPath "' + LogPath + '" -Silent';
      if PrereqPage.Values[3] then
        PsArgs := PsArgs + ' -ConfigureCrystalEnv';

      Exec(
        PowerShellExe,
        PsArgs,
        '',
        SW_SHOW,
        ewWaitUntilTerminated,
        ResultCode
      );

      if (ResultCode <> 0) and (not WizardSilent) then
      begin
        MsgBox(
          'One or more companion tools could not be verified automatically.' + #13#10 + #13#10 +
          'Review the detailed installation log at:' + #13#10 +
          LogPath + #13#10 + #13#10 +
          'You can also run "lapis doctor autofix" from a terminal at any time.',
          mbInformation,
          MB_OK
        );
      end;
    end;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  AppBinDir: string;
  OrigPath: string;
  PosIdx: Integer;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    AppBinDir := ExpandConstant('{app}\bin');
    // Remove from HKCU
    if RegQueryStringValue(HKCU, 'Environment', 'Path', OrigPath) then
    begin
      PosIdx := Pos(';' + AppBinDir, OrigPath);
      if PosIdx > 0 then
      begin
        Delete(OrigPath, PosIdx, Length(';' + AppBinDir));
        RegWriteStringValue(HKCU, 'Environment', 'Path', OrigPath);
      end
      else
      begin
        PosIdx := Pos(AppBinDir + ';', OrigPath);
        if PosIdx > 0 then
        begin
          Delete(OrigPath, PosIdx, Length(AppBinDir + ';'));
          RegWriteStringValue(HKCU, 'Environment', 'Path', OrigPath);
        end
        else if OrigPath = AppBinDir then
        begin
          RegWriteStringValue(HKCU, 'Environment', 'Path', '');
        end;
      end;
    end;
    // Remove from HKLM if installed in admin mode
    if IsAdminInstallMode and RegQueryStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', OrigPath) then
    begin
      PosIdx := Pos(';' + AppBinDir, OrigPath);
      if PosIdx > 0 then
      begin
        Delete(OrigPath, PosIdx, Length(';' + AppBinDir));
        RegWriteStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', OrigPath);
      end
      else
      begin
        PosIdx := Pos(AppBinDir + ';', OrigPath);
        if PosIdx > 0 then
        begin
          Delete(OrigPath, PosIdx, Length(AppBinDir + ';'));
          RegWriteStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', OrigPath);
        end
        else if OrigPath = AppBinDir then
        begin
          RegWriteStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', '');
        end;
      end;
    end;
  end;
end;
