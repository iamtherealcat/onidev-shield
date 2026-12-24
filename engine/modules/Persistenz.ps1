function Get-PersistenzMenge {
    param([AllowNull()][string[]]$Werte)
    $m = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($w in $Werte) { if ($null -ne $w) { [void]$m.Add($w) } }
    return , $m
}

$script:PersistenzOI = [System.StringComparison]::OrdinalIgnoreCase
$script:PersistenzLoaderClsid = '{A1B2C3D4-E5F6-7890-1234-567890ABCDEF}'
$script:PersistenzMusterCache = $null
$script:PersistenzSidCache = $null
$script:PersistenzProgrammOrdner = $null
$script:PersistenzAppDataOrdner = $null
$script:PersistenzInterpreter =Get-PersistenzMenge @('powershell.exe', 'pwsh.exe', 'powershell_ise.exe', 'cmd.exe', 'wscript.exe', 'cscript.exe',
    'mshta.exe', 'rundll32.exe', 'regsvr32.exe', 'conhost.exe', 'msiexec.exe', 'forfiles.exe', 'explorer.exe', 'cmstp.exe',
    'msbuild.exe', 'installutil.exe', 'regasm.exe', 'regsvcs.exe', 'bitsadmin.exe', 'certutil.exe', 'schtasks.exe', 'wmic.exe',
    'msxsl.exe', 'odbcconf.exe', 'pcalua.exe', 'scriptrunner.exe', 'hh.exe', 'bash.exe', 'wsl.exe', 'python.exe', 'pythonw.exe',
    'node.exe', 'java.exe', 'javaw.exe')
$script:PersistenzSkriptHosts = Get-PersistenzMenge @('powershell.exe', 'pwsh.exe', 'powershell_ise.exe', 'cmd.exe', 'wscript.exe', 'cscript.exe', 'mshta.exe')
$script:PersistenzSkriptEndungen = Get-PersistenzMenge @('.ps1', '.psm1', '.bat', '.cmd', '.vbs', '.vbe', '.js', '.jse', '.wsf', '.wsh', '.hta')
$script:PersistenzPeEndungen = $script:WaechterPeEndungen
$script:PersistenzBedienungshilfen = Get-PersistenzMenge @('sethc.exe', 'utilman.exe', 'osk.exe', 'magnify.exe', 'narrator.exe', 'displayswitch.exe', 'atbroker.exe')
$script:PersistenzSystemNamen = Get-PersistenzMenge @('svchost.exe', 'csrss.exe', 'lsass.exe', 'smss.exe', 'winlogon.exe', 'services.exe', 'wininit.exe',
    'explorer.exe', 'rundll32.exe', 'taskhostw.exe', 'dllhost.exe', 'conhost.exe', 'spoolsv.exe', 'ctfmon.exe', 'sihost.exe',
    'runtimebroker.exe', 'dwm.exe', 'audiodg.exe', 'searchindexer.exe', 'taskmgr.exe', 'regsvr32.exe', 'mshta.exe', 'userinit.exe')
$script:PersistenzWindowsWurzelNamen = Get-PersistenzMenge @('explorer.exe', 'regedit.exe', 'hh.exe', 'notepad.exe', 'write.exe', 'winhlp32.exe',
    'bfsvc.exe', 'splwow64.exe', 'helppane.exe')
$script:PersistenzLadeHosts = Get-PersistenzMenge @('rundll32.exe', 'regsvr32.exe')
$script:PersistenzSchwacheOptionen = Get-PersistenzMenge @('bypass', 'noprofile', 'hidden', 'powershell')
$script:PersistenzShellKlassen = @('exefile', 'batfile', 'cmdfile', 'comfile', 'htafile', 'regfile', 'lnkfile', 'piffile', 'txtfile',
    'Folder', 'Directory', 'ms-settings', 'mscfile', 'Launcher.SystemSettings')
$script:PersistenzUacKlassen = Get-PersistenzMenge @('exefile', 'ms-settings', 'mscfile', 'Launcher.SystemSettings', 'Folder')
$script:PersistenzStandardVerben = Get-PersistenzMenge @('open', 'opennew', 'runas', 'runasuser', 'edit', 'explore', 'find', 'print', 'printto')
$script:PersistenzLsaStandard = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:PersistenzLsaStandard['Authentication Packages'] = Get-PersistenzMenge @('msv1_0')
$script:PersistenzLsaStandard['Notification Packages'] = Get-PersistenzMenge @('scecli', 'rassfm')
$script:PersistenzLsaStandard['Security Packages'] = Get-PersistenzMenge @('kerberos', 'msv1_0', 'schannel', 'wdigest', 'tspkg', 'pku2u', 'cloudap', 'negoexts', 'livessp')
$script:PersistenzStandardDlls = Get-PersistenzMenge @('localspl', 'tcpmon', 'usbmon', 'apmon', 'fxsmon', 'appmon', 'wsdmon', 'inetpp', 'pjlmon', 'win32spl',
    'ifmon', 'rasmontr', 'authfwcfg', 'dhcpcmonitor', 'dot3cfg', 'fwcfg', 'hnetmon', 'netiohlp', 'nettrace', 'nshhttp', 'nshipsec',
    'nshwfp', 'p2pnetsh', 'rpcnsh', 'wcnnetsh', 'whhelper', 'wlancfg', 'wshelper', 'wwancfg', 'peerdistsh', 'napmontr', 'dhcpmonitor')
$script:PersistenzLoaderIndikatoren = Get-PersistenzMenge @('kombi-registry-payload', 'kombi-conhost-shell', 'kombi-xor-machineguid', 'kombi-shellcode',
    'pe-base64', 'pe-hex', 'logon-skript', 'pe-versteckt', 'getarnte-programmdatei')
$script:PersistenzUmgebungSchluessel = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
$script:PersistenzSystemKonten = Get-PersistenzMenge @('S-1-5-18', 'S-1-5-19', 'S-1-5-20', 'SYSTEM', 'LocalSystem', 'LOCAL SERVICE', 'LocalService',
    'NETWORK SERVICE', 'NetworkService')
$script:PersistenzNetzSchemata = Get-PersistenzMenge @('http', 'https', 'ftp', 'ftps', 'sftp', 'scp', 'tftp', 'smb', 'cifs', 'nfs', 'afp', 'dav',
    'davs', 'webdav', 'webdavs', 'ws', 'wss', 'ldap', 'ldaps', 'ssh', 'telnet', 'rdp', 'vnc', 'gopher', 'news', 'nntp', 'irc', 'ircs', 'rtsp',
    'rtmp', 'mms', 'git', 'svn', 'ipp', 'ipps', 'sip', 'sips', 'xmpp', 'wais')
$script:PersistenzSuchSchemata = Get-PersistenzMenge @('search-ms', 'search')
$script:PersistenzGefahrSchemata = Get-PersistenzMenge @('ms-msdt', 'ms-officecmd', 'ms-appinstaller', 'ms-word', 'ms-excel', 'ms-powerpoint',
    'ms-visio', 'ms-access', 'ms-project', 'ms-publisher', 'ms-spd', 'ms-infopath', 'ms-cxh', 'ms-cxh-full', 'javascript', 'vbscript', 'mk',
    'ms-its', 'its', 'mhtml', 'hcp', 'shell')
$script:PersistenzStartEndungen = Get-PersistenzMenge @('.msi', '.msp', '.jar', '.lnk', '.url', '.website', '.hta', '.sct', '.wsc', '.appref-ms',
    '.application', '.reg', '.inf', '.chm', '.msc', '.gadget', '.ws', '.vb', '.psd1', '.ps1xml', '.appx', '.msix', '.appxbundle', '.msixbundle')
$script:PersistenzAktivEndungen = Get-PersistenzMenge @('.jar', '.msi', '.msp', '.appx', '.msix', '.appxbundle', '.msixbundle', '.application',
    '.appref-ms', '.chm', '.msc', '.scf', '.settingcontent-ms', '.library-ms', '.searchconnector-ms', '.search-ms', '.xll', '.diagcab', '.iqy',
    '.slk', '.sct', '.wsc', '.rdp', '.reg', '.inf', '.gadget', '.cpl', '.scr', '.com', '.pif')
$script:PersistenzMakroEndungen = Get-PersistenzMenge @('.docm', '.dotm', '.xlsm', '.xltm', '.xlam', '.pptm', '.potm', '.ppsm', '.ppam', '.sldm',
    '.doc', '.dot', '.xls', '.xlt', '.ppt', '.pps', '.rtf', '.one')
$script:PersistenzWebStarter = Get-PersistenzMenge @('mshta.exe', 'regsvr32.exe', 'rundll32.exe', 'msiexec.exe', 'explorer.exe', 'hh.exe', 'cmd.exe')
$script:PersistenzStartordnerIgnorieren = Get-PersistenzMenge @('desktop.ini')
$script:PersistenzVerschachteltArgText = 'Im Befehl steht eine verschachtelte Umgebungsvariable, aber nur in einem Argument - nicht im gestarteten Programm und nicht in einer Datei, die es startet oder laedt. Windows ersetzt Variablen nur einmal, dort bleibt sie normaler Text. Das ist ungewoehnlich, aber allein kein Hinweis auf einen Angriff.'

function Get-PersistenzMuster {
    if ($null -ne $script:PersistenzMusterCache) { return $script:PersistenzMusterCache }
    $hive = '(?:HKEY_CURRENT_USER|HKEY_LOCAL_MACHINE|HKEY_USERS|HKEY_CLASSES_ROOT|HKCU|HKLM|HKU|HKCR)'
    $m = @{}
    $m.RegPfad = New-WaechterRegex -Muster ('(?<![A-Za-z0-9_])(?<p>(?:(?:Microsoft\.PowerShell\.Core\\)?Registry::)?' + $hive + '(?::[\\/]?|\\)[^"''`\r\n;|()<>,]{0,400})')
    $m.RegNetApi = New-WaechterRegex -Muster '(?<h>CurrentUser|LocalMachine|ClassesRoot|Users)\b[^\r\n]{0,160}?\.OpenSubKey\(\s*["''](?<p>[^"''\r\n]{1,400})["'']'
    $m.NameParam = New-WaechterRegex -Muster '-(?:Name|ExpandProperty|Property|ValueName)[:\s]\s*["'']?(?<n>[^"''\s;|)(,]{1,120})'
    $m.NameEigenschaft = New-WaechterRegex -Muster '\)\.(?<n>[A-Za-z_][A-Za-z0-9_]{0,79})\b(?!\s*\()'
    $m.NameGetValue = New-WaechterRegex -Muster '\.GetValue\(\s*["''](?<n>[^"''\r\n]{1,120})["'']'
    $m.NameRegV = New-WaechterRegex -Muster '\s/v\s+["'']?(?<n>[^"''\s]{1,120})'
    $m.EnvApi = New-WaechterRegex -Muster 'GetEnvironmentVariable\(\s*["''](?<n>[A-Za-z0-9_]{1,80})["'']\s*,\s*["'']?(?:\[(?:System\.)?EnvironmentVariableTarget\]::)?(?<z>User|Machine|1|2)\b'
    $m.EnvPs = New-WaechterRegex -Muster '\$env:(?<n>[A-Za-z_][A-Za-z0-9_]{0,79})'
    $m.EnvCmd = New-WaechterRegex -Muster '%(?<n>[A-Za-z_][A-Za-z0-9_]{0,79})%'
    $m.Guid = New-WaechterRegex -Muster '(?<![0-9a-f])(?<g>[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})(?![0-9a-f])'
    $m.EncParam = New-WaechterRegex -Muster '(?:^|[\s"''])[-/]e(?:c|n|nc|nco|ncod|ncode|ncoded|ncodedc|ncodedco|ncodedcom|ncodedcomm|ncodedcomma|ncodedcomman|ncodedcommand)?\s+["'']?(?<b>[A-Za-z0-9+/]{20,}={0,2})'
    $m.Leerraum = New-WaechterRegex -Muster '\s+'
    $m.AsciiLeerraumLauf = New-WaechterRegex -Muster '[ \t]+'
    $m.NurHex = New-WaechterRegex -Muster '^[0-9a-f]+$'
    $m.NurBase64 = New-WaechterRegex -Muster '^[A-Za-z0-9+/]+={0,2}$'
    $m.BlobLauf = New-WaechterRegex -Muster '[A-Za-z0-9+/]{4096,}'
    $m.BlobName = New-WaechterRegex -Muster '^(?:CacheBlock|Block|Chunk|Part|Data|Payload|Blob|Segment|Seg|Cache|Stage|Shell)[_\-.]?\d{0,4}$'
    $m.Pfadliste = New-WaechterRegex -Muster '^(?:Path|PATHEXT|PSModulePath|INCLUDE|LIB|LIBPATH|CLASSPATH|PYTHONPATH|NODE_PATH|PKG_CONFIG_PATH|[A-Za-z0-9_]*_?PATH|[A-Za-z0-9_]*_HOME|OneDrive[A-Za-z]*)$'
    $m.DotNetEnv = New-WaechterRegex -Muster '^(?:COR_ENABLE_PROFILING|COR_PROFILER|COR_PROFILER_PATH(?:_32|_64)?|CORECLR_ENABLE_PROFILING|CORECLR_PROFILER|CORECLR_PROFILER_PATH(?:_32|_64|_ARM32|_ARM64)?|DOTNET_STARTUP_HOOKS|DOTNET_ADDITIONAL_DEPS|DOTNET_SHARED_STORE)$'
    $m.ComPlus = New-WaechterRegex -Muster '^COMPlus_'
    $m.EnvStandard = New-WaechterRegex -Muster '^(?:windir|SystemRoot|SystemDrive|ProgramFiles|ProgramW6432|ProgramData|CommonProgramFiles|CommonProgramW6432|APPDATA|LOCALAPPDATA|USERPROFILE|HOMEDRIVE|HOMEPATH|HOMESHARE|PUBLIC|ALLUSERSPROFILE|TEMP|TMP|ComSpec|Path|PATHEXT|PSModulePath|USERNAME|USERDOMAIN|USERDOMAIN_ROAMINGPROFILE|COMPUTERNAME|LOGONSERVER|OS|NUMBER_OF_PROCESSORS|PROCESSOR_[A-Z]+|OneDrive|OneDriveConsumer|OneDriveCommercial|DriverData|SESSIONNAME|CD|DATE|TIME|ERRORLEVEL|RANDOM|PSHOME|HOME|PWD|args|true|false|null|_|dp0|~dp0)$'
    $m.DefenderIfeo = New-WaechterRegex -Muster '^(?:MsMpEng|MpCmdRun|NisSrv|MsSense|SenseCncProxy|SenseIR|SenseNdr|SenseSampleUploader|SenseTVM|MpDefenderCoreService|DefenderAgentScan|MsMpEngCP|ConfigSecurityPolicy|SecurityHealthService|SecurityHealthSystray|SecurityHealthHost|MpSigStub|MpUXSrv)\.exe$'
    $m.Nachahmung = New-WaechterRegex -Muster '^(?:svch[o0]sts?|scvhost|svhost|crss|lsas|lsasss|winlogin|winl0gon|expl0rer|explorer32|rundl32|rundll|dllhst|taskhost32|spoolsvc|wuauclt32|windowsupdate|winupdate|msupdate)\.exe$'
    $m.Konsolenwerkzeug = New-WaechterRegex -Muster '\\(?:clink|anaconda\d*|miniconda\d*|miniforge\d*|mambaforge|cmder|conemu[^\\]*|nvm|pyenv-win|oh-my-posh|starship)(?:\\|$)'
    $m.Konsolenaufruf = New-WaechterRegex -Muster '\b(?:clink|conda|anaconda|cmder|conemu|nvm|pyenv|oh-my-posh|starship|doskey)\b'
    $m.ProfilWerkzeug = New-WaechterRegex -Muster '\b(?:oh-my-posh|starship|zoxide|conda|mamba|fnm|mise|atuin|thefuck|carapace|pyenv|rbenv|scoop|chocolatey|posh-git|winget|gh|kubectl|helm|az|volta|nvm)\b'
    $m.ProfilIex = New-WaechterRegex -Muster (@('\b(?:i', 'ex|Invoke-', 'Expression)\b') -join '')
    $m.ProfilGefahr = New-WaechterRegex -Muster (@('://|from', 'base64|down', 'loadstring|down', 'loadfile|down', 'loaddata|web',
        'client|invoke-', 'webrequest|invoke-', 'restmethod|\s[-/]e(?:c|nc|ncoded', 'command)?\s+[A-Za-z0-9+/=]{20,}') -join '')
    $m.WindowsNtWindows = New-WaechterRegex -Muster '\\Windows NT\\CurrentVersion\\Windows$'
    $m.ServerSchluessel = New-WaechterRegex -Muster '^(?:InprocServer32|LocalServer32|InprocHandler32|LocalServer|InprocServer)$'
    $m.Bootexecute = New-WaechterRegex -Muster '^autocheck\s+autochk\s+(?:/[a-z]+(?::\S+)?\s+)*\*$'
    $m.ClsidSchluessel = New-WaechterRegex -Muster '^.*?\\CLSID\\\{[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\}'
    $m.HarmloserKopf = New-WaechterRegex -Muster '^(?:89504e47|ffd8ff|47494638|00000100|504b0304|1f8b08|0001000000ffffffff)'
    $m.NichtAscii = New-WaechterRegex -Muster '[^\x09\x0A\x0D\x20-\x7E]' -MitGrossKlein
    $m.UrlSchema = New-WaechterRegex -Muster '^(?<s>[a-z][a-z0-9+.\-]+):'
    $m.UncInBefehl = New-WaechterRegex -Muster '(?:(?<![A-Za-z0-9\\/])\\\\|(?<![A-Za-z0-9:\\/])(?://|\\/|/\\))[^\s"''<>|,;]{3,}'
    $m.WebInBefehl = New-WaechterRegex -Muster '\b(?:https?|ftps?|sftp|webdavs?|davs?|smb|nfs)://[^\s"''<>|]{3,}'
    $m.UrlZeile = New-WaechterRegex -Muster '^[ \t]*URL[ \t]*=(?<u>.*)$'
    $m.IconZeile = New-WaechterRegex -Muster '^[ \t]*IconFile[ \t]*=(?<u>.*)$'
    $m.IniAbschnitt = New-WaechterRegex -Muster '^[ \t]*\[(?<a>[^\]\r\n]*)\][ \t]*$'
    $eigene = [System.Collections.Generic.List[string]]::new()
    $bekannt = [System.Collections.Generic.List[string]]::new()
    foreach ($sf in @('UserProfile', 'ProgramFiles', 'ProgramFilesX86', 'Windows')) {
        $bekannt.Add([Environment]::GetFolderPath($sf, 'DoNotVerify'))
    }
    foreach ($art in @('ApplicationData', 'LocalApplicationData')) { $bekannt.Add([string](Get-WaechterBenutzerOrdner -Art $art)) }
    foreach ($art in @('ProgramData', 'Public')) { $bekannt.Add([string](Get-WaechterGemeinsamerOrdner -Art $art)) }
    foreach ($v in $bekannt) {
        if (-not [string]::IsNullOrEmpty($v) -and $m.NichtAscii.IsMatch($v)) { $eigene.Add($v.TrimEnd('\')) }
    }
    $eigene.Sort([System.Comparison[string]] { param($a, $b) $b.Length.CompareTo($a.Length) })
    $m.EigeneOrdner = [string[]]$eigene.ToArray()
    $script:PersistenzMusterCache = $m
    return $m
}

function Get-PersistenzZustand {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $z = $Kontext.Cache['Persistenz.Zustand']
    if ($null -ne $z) { return $z }
    $v = [System.StringComparer]::OrdinalIgnoreCase
    $genau = [System.StringComparer]::Ordinal
    $z = [pscustomobject]@{
        RegWerte      = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        RegSchluessel = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        Dateien       = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        Fehlend       = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        Nutzlasten    = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        Besucht       = [System.Collections.Generic.HashSet[string]]::new($v)
        Hinweise      = [System.Collections.Generic.HashSet[string]]::new($v)
        Analysen      = [System.Collections.Generic.Dictionary[string,object]]::new($genau)
        Skripte       = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        Befehle       = [System.Collections.Generic.Dictionary[string,object]]::new($genau)
        Zugriffe      = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        NurOnline     = [System.Collections.Generic.HashSet[string]]::new($v)
        NichtPruefbar = [System.Collections.Generic.Dictionary[string,string]]::new($v)
        NetzOrdner    = [System.Collections.Generic.HashSet[string]]::new($v)
        NetzGemeldet  = [System.Collections.Generic.HashSet[string]]::new($v)
        MehrdeutigGemeldet = [System.Collections.Generic.HashSet[string]]::new($v)
        Startordner   = [System.Collections.Generic.Dictionary[string,object]]::new($v)
        NurOnlineAnzahl = 0
        AnzahlFunde   = 0
    }
    $Kontext.Cache['Persistenz.Zustand'] = $z
    return $z
}

function Get-PersistenzMerken {
    param([Parameter(Mandatory = $true)][object]$Tabelle, [Parameter(Mandatory = $true)][string]$Schluessel,
          [AllowEmptyString()][string]$Name = '', [AllowNull()][psobject]$Leser)
    $id = $Schluessel + '|' + $Name
    $eintrag = $null
    if (-not $Tabelle.TryGetValue($id, [ref]$eintrag)) {
        $eintrag = [pscustomobject]@{ Schluessel = $Schluessel; Name = $Name; Leser = ([System.Collections.Generic.List[object]]::new()) }
        $Tabelle[$id] = $eintrag
    }
    if ($null -eq $Leser -or $eintrag.Leser.Count -ge 10) { return }
    foreach ($l in $eintrag.Leser) {
        if ([string]::Equals([string]$l.Ort, [string]$Leser.Ort, $script:PersistenzOI) -and [string]::Equals([string]$l.Name, [string]$Leser.Name, $script:PersistenzOI)) { return }
    }
    $eintrag.Leser.Add($Leser)
}

function Get-PersistenzHinweis {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Text, [string]$Typ = 'Detail')
    $z = Get-PersistenzZustand -Kontext $Kontext
    if ($z.Hinweise.Add($Text)) { Write-WaechterStatus -Typ $Typ $Text }
}

function Write-PersistenzElementFehler {
    param([AllowNull()][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pruefung, [AllowNull()][string]$Element, [AllowNull()][object]$Fehler)
    if ([string]::IsNullOrEmpty($Element)) { Write-WaechterElementFehler -Kontext $Kontext -Pruefung $Pruefung -Fehler $Fehler; return }
    $text = ''; $stelle = ''
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) {
        try { $text = [string]$Fehler.Exception.Message } catch { $text = '' }
        try {
            $ii = $Fehler.InvocationInfo
            if ($null -ne $ii -and $ii.ScriptLineNumber -gt 0) {
                $datei = ''; if (-not [string]::IsNullOrEmpty([string]$ii.ScriptName)) { $datei = [System.IO.Path]::GetFileName([string]$ii.ScriptName) + ', ' }
                $stelle = ' (' + $datei + 'Zeile ' + $ii.ScriptLineNumber + ')'
            }
        } catch { $stelle = '' }
    } elseif ($Fehler -is [System.Exception]) { $text = [string]$Fehler.Message }
    elseif ($null -ne $Fehler) { $text = [string]$Fehler }
    if ([string]::IsNullOrWhiteSpace($text)) { $text = 'unbekannter Fehler' }
    Write-WaechterElementFehler -Kontext $Kontext -Pruefung $Pruefung -Fehler ($Element + ': ' + $text.Trim($script:WaechterAsciiLeerraum) + $stelle)
}

function Test-PersistenzZugriffVerweigert {
    param([AllowNull()][object]$Fehler)
    $ex = $Fehler
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) { $ex = $Fehler.Exception }
    $tiefe = 0
    while ($null -ne $ex -and $ex -is [System.Exception] -and $tiefe -lt 5) {
        if ($ex -is [System.Security.SecurityException] -or $ex -is [System.UnauthorizedAccessException]) { return $true }
        if ($ex.HResult -eq -2147024891) { return $true }
        if ([string]::Equals($ex.GetType().FullName, 'Microsoft.Management.Infrastructure.CimException', [System.StringComparison]::Ordinal)) {
            $nc = $ex.PSObject.Properties['NativeErrorCode']
            if ($null -ne $nc -and [string]::Equals([string]$nc.Value, 'AccessDenied', [System.StringComparison]::Ordinal)) { return $true }
        }
        $ex = $ex.InnerException; $tiefe++
    }
    return $false
}

function Get-PersistenzSid {
    if ($null -eq $script:PersistenzSidCache) {
        try { $script:PersistenzSidCache = [string][System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value } catch { $script:PersistenzSidCache = '' }
    }
    return $script:PersistenzSidCache
}

function Get-PersistenzRegText {
    param([AllowNull()][object]$Daten)
    if ($null -eq $Daten) { return $null }
    if ($Daten -is [byte[]]) { return [BitConverter]::ToString($Daten).Replace('-', '').ToLowerInvariant() }
    if ($Daten -is [string[]]) { return ($Daten -join "`n") }
    return [string]$Daten
}

function Get-PersistenzRegWerte {
    param([Parameter(Mandatory = $true)][string]$Pfad, [string[]]$NurNamen)
    $liste = [System.Collections.Generic.List[object]]::new()
    $k = Open-WaechterRegistrySchluessel -Pfad $Pfad
    if ($null -eq $k) { return , $liste }
    $nur = $null; if ($null -ne $NurNamen) { $nur = Get-PersistenzMenge $NurNamen }
    try {
        $ps = ConvertTo-WaechterPsRegPfad $Pfad
        $namen = @()
        try { $namen = $k.GetValueNames() }
        catch { $namen = @(); Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz Registry lesen' -Element ('Schluessel ' + $ps) -Fehler $_ }
        foreach ($n in $namen) {
            if ($null -ne $nur -and -not $nur.Contains([string]$n)) { continue }
            try {
                $roh = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                $text = Get-PersistenzRegText $roh
                $laenge = 0; if ($null -ne $text) { $laenge = $text.Length }
                $liste.Add([pscustomobject]@{ Schluessel = $ps; Name = [string]$n; Art = [string]$k.GetValueKind($n); Wert = $text; Laenge = $laenge })
            } catch { Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz Registry lesen' -Element ('Wert ' + $ps + '\' + [string]$n) -Fehler $_ }
        }
    } finally { $k.Close() }
    return , $liste
}

function Get-PersistenzRegWert {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    $k = Open-WaechterRegistrySchluessel -Pfad $Pfad
    if ($null -eq $k) { return $null }
    try {
        $roh = $k.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ($null -eq $roh) { return $null }
        $text = [string](Get-PersistenzRegText $roh)
        return [pscustomobject]@{ Schluessel = (ConvertTo-WaechterPsRegPfad $Pfad); Name = $Name; Art = [string]$k.GetValueKind($Name); Wert = $text; Laenge = $text.Length }
    } catch {
        Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz Registry lesen' -Element ('Wert ' + $Pfad + '\' + $Name) -Fehler $_
        return $null
    } finally { $k.Close() }
}

function New-PersistenzRegWertEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [AllowEmptyString()][string]$Name = '', [AllowNull()][object]$Wert, [string]$Art = 'String')
    $text = Get-PersistenzRegText $Wert
    $laenge = 0; if ($null -ne $text) { $laenge = $text.Length }
    $ps = ConvertTo-WaechterPsRegPfad $Schluessel
    if ([string]::IsNullOrEmpty($ps)) { $ps = $Schluessel }
    return [pscustomobject]@{ Schluessel = $ps; Name = $Name; Art = $Art; Wert = $text; Laenge = $laenge }
}

function Get-PersistenzRegZahl {
    param([AllowNull()][string]$Text, [AllowNull()][string]$Art)
    $erg = [pscustomobject]@{ Wert = [long]0; Eindeutig = $true; Fehlt = $false }
    if ($null -eq $Text) { $erg.Fehlt = $true; return $erg }
    $o = [System.StringComparison]::OrdinalIgnoreCase
    $maske = [long]4294967295
    if ([string]::Equals($Art, 'DWord', $o) -or [string]::Equals($Art, 'QWord', $o)) {
        $w = [long]0
        if (-not [long]::TryParse($Text.Trim($script:WaechterAsciiLeerraum), [System.Globalization.NumberStyles]::AllowLeadingSign, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$w)) { $erg.Eindeutig = $false; return $erg }
        if ([string]::Equals($Art, 'QWord', $o) -and ($w -lt 0 -or $w -gt $maske)) { $erg.Eindeutig = $false }
        $erg.Wert = ($w -band $maske)
        return $erg
    }
    if ([string]::Equals($Art, 'Binary', $o)) {
        if ($Text.Length -ne 8) { $erg.Eindeutig = $false; return $erg }
        try {
            $b = [byte[]]::new(4)
            for ($i = 0; $i -lt 4; $i++) { $b[$i] = [Convert]::ToByte($Text.Substring($i * 2, 2), 16) }
            $erg.Wert = [long][BitConverter]::ToUInt32($b, 0)
        } catch { $erg.Eindeutig = $false }
        return $erg
    }
    $bekannt = ([string]::Equals($Art, 'String', $o) -or [string]::Equals($Art, 'ExpandString', $o) -or [string]::Equals($Art, 'MultiString', $o) -or [string]::IsNullOrEmpty($Art))
    if (-not $bekannt) { $erg.Eindeutig = $false }
    $s = $Text; $n = $s.Length; $i = 0
    while ($i -lt $n -and [int]$s[$i] -le 32) { $i++ }
    if ($i -ge $n) { return $erg }
    $minus = $false
    if ([int]$s[$i] -eq 45 -or [int]$s[$i] -eq 43) { $minus = ([int]$s[$i] -eq 45); $i++ }
    $basis = 10
    if ($i + 1 -lt $n -and [int]$s[$i] -eq 48) {
        $c = [int]$s[$i + 1]
        if ($c -eq 120) { $basis = 16; $i += 2 } elseif ($c -eq 111) { $basis = 8; $i += 2 } elseif ($c -eq 98) { $basis = 2; $i += 2 }
    }
    $wert = [long]0; $ziffern = 0; $ueberlauf = $false
    while ($i -lt $n) {
        $c = [int]$s[$i]; $d = -1
        if ($c -ge 48 -and $c -le 57) { $d = $c - 48 } elseif ($c -ge 97 -and $c -le 102) { $d = $c - 87 } elseif ($c -ge 65 -and $c -le 70) { $d = $c - 55 }
        if ($d -lt 0 -or $d -ge $basis) { break }
        $wert = $wert * $basis + $d
        if ($wert -gt $maske) { $ueberlauf = $true; $wert = $wert -band $maske }
        $ziffern++; $i++
    }
    $rest = $false
    for ($j = $i; $j -lt $n; $j++) { if ([int]$s[$j] -gt 32) { $rest = $true; break } }
    if ($ziffern -eq 0 -or $rest -or $ueberlauf) { $erg.Eindeutig = $false }
    if ($minus) { $wert = ((-$wert) -band $maske) }
    $erg.Wert = $wert
    return $erg
}

function Get-PersistenzZahl {
    param([AllowNull()][string]$Text)
    return [long](Get-PersistenzRegZahl -Text $Text -Art 'String').Wert
}

function Get-PersistenzSchalterAn {
    param([AllowNull()][psobject]$Wert)
    if ($null -eq $Wert) { return $false }
    $z = Get-PersistenzRegZahl -Text ([string]$Wert.Wert) -Art ([string]$Wert.Art)
    return (-not $z.Eindeutig -or $z.Wert -ne 0)
}

function Get-PersistenzDekodiert {
    param([AllowNull()][string]$Text, [int]$MinLaenge = 64, [int]$MaxBytes = 262144, [switch]$Binaer)
    if ([string]::IsNullOrEmpty($Text) -or $Text.Length -lt $MinLaenge) { return $null }
    $mu = Get-PersistenzMuster
    $t = $Text
    if (-not $Binaer) {
        if ($t.IndexOfAny([char[]]@([char]' ', [char]"`t", [char]"`r", [char]"`n")) -ge 0) { $t = $mu.Leerraum.Replace($t, '') }
        if ($t.StartsWith('0x', [System.StringComparison]::OrdinalIgnoreCase)) { $t = $t.Substring(2) }
        if ($t.Length -lt $MinLaenge) { return $null }
    }
    $bytes = $null; $art = 'Base64'
    if ($Binaer -or (($t.Length % 2 -eq 0) -and $mu.NurHex.IsMatch($t))) {
        $art = 'Hex'; if ($Binaer) { $art = 'Binaer' }
        if ($t.Length % 2 -ne 0) { $t = $t.Substring(0, $t.Length - 1) }
        if ($t.Length -gt ($MaxBytes * 2)) { $t = $t.Substring(0, $MaxBytes * 2) }
        try { $bytes = [System.Runtime.Remoting.Metadata.W3cXsd2001.SoapHexBinary]::Parse($t).Value } catch { return $null }
    } elseif ($mu.NurBase64.IsMatch($t)) {
        $t = $t.TrimEnd('=')
        $max = [int]([Math]::Ceiling($MaxBytes / 3.0) * 4)
        if ($t.Length -gt $max) { $t = $t.Substring(0, $max) }
        $rest = $t.Length % 4
        if ($rest -eq 1) { $t = $t.Substring(0, $t.Length - 1); $rest = 0 }
        if ($rest -gt 0) { $t = $t + ('=' * (4 - $rest)) }
        try { $bytes = [Convert]::FromBase64String($t) } catch { return $null }
    } else { return $null }
    $n = $bytes.Length
    if ($n -eq 0) { return $null }
    $probe = [Math]::Min($n, 2048)
    $zaehler = New-Object 'int[]' 256
    $nullen = 0; $druckbar = 0
    for ($i = 0; $i -lt $probe; $i++) {
        $b = $bytes[$i]; $zaehler[$b]++
        if ($b -eq 0) { $nullen++ } elseif (($b -ge 32 -and $b -lt 127) -or $b -eq 9 -or $b -eq 10 -or $b -eq 13) { $druckbar++ }
    }
    $entropie = 0.0
    foreach ($anzahl in $zaehler) { if ($anzahl -gt 0) { $anteil = $anzahl / [double]$probe; $entropie -= $anteil * [Math]::Log($anteil, 2) } }
    $lesbar = $null
    if ($nullen -ge ($probe * 0.4) -and ($druckbar + $nullen) -ge ($probe * 0.9)) { $lesbar = [System.Text.Encoding]::Unicode.GetString($bytes) }
    elseif ($druckbar -ge ($probe * 0.9)) { $lesbar = [System.Text.Encoding]::UTF8.GetString($bytes) }
    if ($null -ne $lesbar) { $lesbar = $lesbar.TrimEnd([char]0) }
    $kopf = [BitConverter]::ToString($bytes, 0, [Math]::Min($n, 9)).Replace('-', '').ToLowerInvariant()
    return [pscustomobject]@{ Art = $art; Laenge = $n; IstPE = ($n -ge 2 -and $bytes[0] -eq 0x4D -and $bytes[1] -eq 0x5A); Text = $lesbar; Entropie = [Math]::Round($entropie, 2); Kopf = $kopf }
}

function Get-PersistenzAnalyseSchluessel {
    param([AllowNull()][AllowEmptyString()][string]$Wert)
    $w = [string]$Wert
    if ($w.Length -le 4096) { return ('W|' + $w) }
    $bytes = New-Object 'byte[]' ($w.Length * 2)
    [System.Buffer]::BlockCopy($w.ToCharArray(), 0, $bytes, 0, $bytes.Length)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $h = $sha.ComputeHash($bytes) } finally { $sha.Dispose() }
    return ('H|' + $w.Length + '|' + [BitConverter]::ToString($h).Replace('-', ''))
}

function Get-PersistenzNutzlastAnalyse {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][AllowEmptyString()][string]$Wert,
          [int]$MinKodiert = 256, [switch]$Binaer, [int]$MinBinaer = 65536)
    $z = Get-PersistenzZustand -Kontext $Kontext
    $w = [string]$Wert
    $schl = [string]$MinKodiert + '|' + [bool]$Binaer + '|' + $MinBinaer + '|' + (Get-PersistenzAnalyseSchluessel $w)
    $alt = $null
    if ($z.Analysen.TryGetValue($schl, [ref]$alt)) { return $alt }
    $ind = New-Object System.Collections.Generic.List[string]
    $merk = New-Object System.Collections.Generic.List[string]
    $rohPunkte = 0
    if (-not $Binaer -and $w.Length -ge 8) {
        $probe = $w; if ($probe.Length -gt 300000) { $probe = $probe.Substring(0, 300000) }
        $bw = Test-WaechterBefehl -Text $probe
        $rohPunkte = [int]$bw.Punkte
        foreach ($i in $bw.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
        if ($rohPunkte -ge 10) { $merk.Add('Auffaelliger Inhalt: ' + $bw.Beschreibung + '.') }
    }
    $dek = $null
    if ($Binaer) { $dek = Get-PersistenzDekodiert -Text $w -MinLaenge 4 -Binaer } else { $dek = Get-PersistenzDekodiert -Text $w -MinLaenge 64 }
    $dekPunkte = 0; $dekText = $null; $istPE = $false; $art = 'Keine'; $entropie = 0.0; $bytes = 0; $kopf = ''
    if ($null -ne $dek) {
        $art = $dek.Art; $istPE = [bool]$dek.IstPE; $entropie = $dek.Entropie; $bytes = $dek.Laenge; $dekText = $dek.Text; $kopf = $dek.Kopf
        if ($null -ne $dekText) {
            $dek2 = Get-PersistenzDekodiert -Text $dekText -MinLaenge 64
            if ($null -ne $dek2) {
                if ($dek2.IstPE) { $istPE = $true }
                if ($null -ne $dek2.Text) { $dekText = $dek2.Text }
                $merk.Add('Die Daten sind mehrfach kodiert (typische Verschleierung).')
            }
            $probe2 = $dekText; if ($probe2.Length -gt 300000) { $probe2 = $probe2.Substring(0, 300000) }
            $bw2 = Test-WaechterBefehl -Text $probe2
            $dekPunkte = [int]$bw2.Punkte
            foreach ($i in $bw2.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
            if ($dekPunkte -ge 10) { $merk.Add('Nach dem Dekodieren: ' + $bw2.Beschreibung + '.') }
        }
        if ($istPE) { $merk.Add('Die Daten enthalten ein verstecktes Windows-Programm (MZ-Kopf).'); if (-not $ind.Contains('pe-versteckt')) { $ind.Add('pe-versteckt') } }
        if ([string]::Equals([string]$art, 'Binaer', [System.StringComparison]::Ordinal)) { $merk.Add(('Binaerdaten ({0} Bytes).' -f $bytes)) } else { $merk.Add(('{0}-kodierte Daten ({1} Bytes).' -f $art, $bytes)) }
        if ($entropie -ge 7.2 -and -not $istPE -and $null -eq $dekText -and $bytes -ge 512) {
            $merk.Add(('Die Bytes sind sehr zufaellig (Entropie {0} von 8): vermutlich verschluesselt.' -f $entropie))
            if (-not $ind.Contains('verschluesselt')) { $ind.Add('verschluesselt') }
        }
    }
    $istKodiert = ($null -ne $dek -and -not $Binaer)
    $punkte = [Math]::Max($rohPunkte, $dekPunkte)
    if ($istPE) { $punkte += 50 }
    $istNutzlast = $false
    if ($Binaer) { $istNutzlast = ($istPE -or $bytes -ge $MinBinaer -or $dekPunkte -ge 25) }
    else { $istNutzlast = ($istPE -or ($istKodiert -and $w.Length -ge $MinKodiert) -or ($w.Length -gt 1000 -and $rohPunkte -ge 25) -or $rohPunkte -ge 50 -or $dekPunkte -ge 25) }
    $erg = [pscustomobject]@{
        Laenge = $w.Length; Art = $art; IstKodiert = $istKodiert; IstPE = $istPE; Entropie = $entropie; Bytes = $bytes
        RohPunkte = $rohPunkte; DekodiertPunkte = $dekPunkte; Punkte = $punkte; Indikatoren = [string[]]$ind.ToArray()
        Merkmale = [string[]]$merk.ToArray(); DekodiertText = $dekText; IstNutzlast = $istNutzlast; Kopf = $kopf
    }
    $z.Analysen[$schl] = $erg
    return $erg
}

function Get-PersistenzPfadRand {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $o = [System.StringComparison]::Ordinal
    $rand = [char[]]@([char]32, [char]9)
    $k = $Text.TrimStart($rand)
    $zitat = ($k.Length -gt 0 -and [int]$k[0] -eq 34)
    if ($zitat) { $k = $k.Substring(1) }
    if ($k.StartsWith('\\?\', $o) -or $k.StartsWith('\??\', $o)) {
        if ($zitat) { $t = $k.TrimEnd($rand); if ($t.EndsWith('"', $o)) { $k = $t.Substring(0, $t.Length - 1) } }
        return $k
    }
    return $Text.Trim([char[]]@([char]32, [char]9, [char]34))
}

function Get-PersistenzExaktPfad {
    param([AllowNull()][string]$Pfad)
    $p = Get-PersistenzPfadRand $Pfad
    if ($p.Length -eq 0) { return $null }
    $o = [System.StringComparison]::Ordinal
    if ($p.StartsWith('\\?\', $o) -or $p.StartsWith('\??\', $o)) {
        $rest = $p.Substring(4)
        if ($rest -match '^(?:[A-Za-z]:\\|Volume\{[0-9A-Fa-f-]{36}\}\\)') { return ('\\?\' + $rest) }
        return $null
    }
    $p = $p.Replace([char]'/', [char]'\')
    if ($p.StartsWith('\\.\', $o)) { $p = $p.Substring(4) }
    if ($p -notmatch '^[A-Za-z]:\\') { return $null }
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($t in $p.Substring(3).Split([char]'\')) {
        if ($t.Length -eq 0 -or [string]::Equals($t, '.', $o)) { continue }
        if ([string]::Equals($t, '..', $o)) { if ($teile.Count -gt 0) { $teile.RemoveAt($teile.Count - 1) }; continue }
        $teile.Add($t)
    }
    if ($teile.Count -eq 0) { return $null }
    return ('\\?\' + $p.Substring(0, 3) + ($teile -join '\'))
}

function Test-PersistenzNameMehrdeutig {
    param([AllowNull()][string]$Name)
    if ([string]::IsNullOrEmpty($Name)) { return $false }
    $c = [int]$Name[$Name.Length - 1]
    return ($c -eq 0x2E -or $c -eq 0x20 -or $c -eq 0x85 -or $c -eq 0xA0)
}

function Get-PersistenzOhneMehrdeutigEnde {
    param([AllowNull()][string]$Name)
    if ([string]::IsNullOrEmpty($Name)) { return $Name }
    return $Name.TrimEnd([char[]]@([char]0x2E, [char]0x20, [char]0x85, [char]0xA0))
}

function Get-PersistenzMehrdeutigText {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Grund, [string]$Was = 'Das gestartete Programm bzw. Skript')
    $g = [string]$Grund; if (-not $g) { $g = $script:WaechterNichtPruefbarGrund }
    $anzeige = Get-WaechterKurztext (ConvertTo-WaechterAnzeigeText ([string]$Pfad)) 300
    return ($Was + ' "' + $anzeige + '" hat keinen eindeutigen Namen (' + $g + '). Ueber diesen Namen oeffnen Windows und andere Programme eine andere Datei als die mit genau diesem Namen, meist die gleichnamige ohne das Zeichen am Ende. Der Waechter hat deshalb keine der beiden geprueft - so verstecken Angreifer Programme vor Pruefwerkzeugen. Sieh bitte selbst nach, was dort liegt')
}

function Get-PersistenzMehrdeutigZusatz {
    param([AllowNull()][psobject]$Zugriff, [string]$Was = 'Die Datei')
    if ($null -eq $Zugriff -or $Zugriff.Mehrdeutig -ne $true) { return $null }
    $d = @{ NichtGeprueft = [string]$Zugriff.Grund; MehrdeutigePfade = [string[]]@([string]$Zugriff.Pfad) }
    if ($Zugriff.ExaktPfad) { $d.ExaktPfad = [string]$Zugriff.ExaktPfad }
    return [pscustomobject]@{ Text = (Get-PersistenzMehrdeutigText -Pfad ([string]$Zugriff.Pfad) -Grund ([string]$Zugriff.Grund) -Was $Was) + '.'; Daten = $d }
}

function Get-PersistenzZugriff {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][string]$Pfad)
    $z = Get-PersistenzZustand -Kontext $Kontext
    $p = Get-PersistenzPfadRand $Pfad
    $gemerkt = $null
    if ($p.Length -gt 0 -and $z.Zugriffe.TryGetValue($p, [ref]$gemerkt)) { return $gemerkt }
    $erg = [pscustomobject]@{ Pfad = $p; Normiert = $null; Darf = $false; Datei = $false; Ordner = $false; Existiert = $false
        Netzwerk = $false; NichtPruefbar = $false; Mehrdeutig = $false; ExaktPfad = $null; Ungueltig = $false; NurOnline = $false
        Grund = $null; NetzZiel = $null }
    if ($p.Length -eq 0) { $erg.Ungueltig = $true; return $erg }
    $pr = $null
    try { $pr = Get-WaechterNetzwerkPruefung -Pfad $p } catch { $pr = $null; $erg.Grund = $script:WaechterNichtPruefbarGrund + ' (' + $_.Exception.Message + ')' }
    if ($null -eq $pr) {
        $erg.NichtPruefbar = $true
    } elseif ($pr.IstNetzwerk) {
        $erg.Netzwerk = $true; $erg.Grund = [string]$pr.Grund; $erg.NetzZiel = $pr.NetzZiel
        if ([string]::IsNullOrEmpty($erg.Grund)) { $erg.Grund = $script:WaechterNetzwerkPfadGrund }
    } elseif (-not $pr.Ok) {
        if ([string]::Equals([string]$pr.Art, 'Ungueltig', [System.StringComparison]::Ordinal)) { $erg.Ungueltig = $true }
        else {
            $erg.NichtPruefbar = $true; $erg.Grund = [string]$pr.Grund
            if ([string]::Equals([string]$pr.Art, 'Mehrdeutig', [System.StringComparison]::Ordinal)) { $erg.Mehrdeutig = $true; $erg.ExaktPfad = Get-PersistenzExaktPfad $p }
        }
    } else {
        $erg.Normiert = [string]$pr.Normiert; $erg.Existiert = [bool]$pr.Existiert
        if ($pr.NurOnline) {
            $erg.NurOnline = $true; $erg.Grund = $script:WaechterNurOnlineGrund
            [void]$z.NurOnline.Add($erg.Normiert)
        } else {
            $erg.Darf = $true
            if ($erg.Existiert) {
                try { $erg.Datei = [System.IO.File]::Exists($erg.Normiert) } catch { $erg.Datei = $false }
                if (-not $erg.Datei) { try { $erg.Ordner = [System.IO.Directory]::Exists($erg.Normiert) } catch { $erg.Ordner = $false } }
            }
        }
    }
    if ($erg.NichtPruefbar) {
        if ([string]::IsNullOrEmpty($erg.Grund)) { $erg.Grund = $script:WaechterNichtPruefbarGrund }
        if (-not $z.NichtPruefbar.ContainsKey($p)) { $z.NichtPruefbar[$p] = $erg.Grund }
    }
    $z.Zugriffe[$p] = $erg
    return $erg
}

function Get-PersistenzNetzText {
    param([AllowNull()][string[]]$Pfade)
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($p in $Pfade) { if (-not [string]::IsNullOrEmpty($p) -and $liste.Count -lt 3) { $liste.Add('"' + (Get-WaechterKurztext (Get-PersistenzUnsichtbar $p).Anzeige 200) + '"') } }
    $t = 'Startet aus dem Netz, nicht geprueft'
    if ($liste.Count -gt 0) { $t += ' (' + ($liste -join ', ') + ')' }
    return ($t + ': Das Programm oder Skript liegt auf einem anderen Rechner bzw. im Internet. Der Waechter hat es absichtlich nicht geoeffnet - schon ein Zugriff kann Ihre Windows-Anmeldedaten an diesen Rechner senden, und der Inhalt dort kann jederzeit ausgetauscht werden')
}

function Get-PersistenzNetzTokens {
    param([AllowNull()][string]$Text, [switch]$MitWeb)
    $liste = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrEmpty($Text)) { return , $liste }
    $o = [System.StringComparison]::Ordinal
    $mu = Get-PersistenzMuster
    $ende = [char[]]@([char]')', [char]']', [char]'}', [char]'.', [char]34)
    if ($Text.IndexOf('\\', $o) -ge 0 -or $Text.IndexOf('//', $o) -ge 0 -or $Text.IndexOf('\/', $o) -ge 0 -or $Text.IndexOf('/\', $o) -ge 0) {
        foreach ($m in $mu.UncInBefehl.Matches($Text)) {
            $i = $m.Index
            if ($i -ge 2 -and [int]$Text[$i - 1] -eq 58 -and [char]::IsLetter($Text[$i - 2]) -and ($i -lt 3 -or ([int]$Text[$i - 3] -ne 47 -and [int]$Text[$i - 3] -ne 45))) { continue }
            $t = $m.Value.TrimEnd($ende)
            $n = $t.Replace([char]'/', [char]'\')
            if ($n.StartsWith('\\.\', $o) -or $n.StartsWith('\\?\', $o)) {
                $rest = $n.Substring(4)
                if (-not ($rest.StartsWith('UNC\', [System.StringComparison]::OrdinalIgnoreCase) -or $rest -match '^[A-Za-z]:')) { continue }
            }
            if ($t.Length -gt 2 -and (Test-WaechterNetzwerkPfad $t) -and -not $liste.Contains($t)) { $liste.Add($t) }
        }
    }
    if ($MitWeb -and $Text.IndexOf('://', $o) -ge 0) {
        foreach ($m in $mu.WebInBefehl.Matches($Text)) { $t = $m.Value.TrimEnd($ende); if (-not $liste.Contains($t)) { $liste.Add($t) } }
    }
    return , $liste
}

function Get-PersistenzDateiUrlPfad {
    param([Parameter(Mandatory = $true)][string]$Url)
    if ($Url.Length -lt 6) { return $null }
    $r = $Url.Substring(5)
    try { $r = [System.Uri]::UnescapeDataString($r) } catch { return $null }
    $r = $r.Replace([char]'\', [char]'/')
    $m = [regex]::Match($r, '^(?://localhost(?=/))?/*(?<d>[A-Za-z])[:|](?<r>/.*)?$', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($m.Success) {
        $rest = $m.Groups['r'].Value; if ([string]::IsNullOrEmpty($rest)) { $rest = '/' }
        return ($m.Groups['d'].Value + ':' + $rest.Replace([char]'/', [char]'\'))
    }
    $m = [regex]::Match($r, '^(?://|////+)(?<h>[^/]+)(?<r>/.*)?$')
    if ($m.Success) { return ('\\' + $m.Groups['h'].Value + $m.Groups['r'].Value.Replace([char]'/', [char]'\')) }
    return $null
}

function Get-PersistenzUrlArt {
    param([AllowNull()][string]$Url)
    $erg = [pscustomobject]@{ Schema = $null; Art = $null; Pfad = $null }
    if ([string]::IsNullOrWhiteSpace($Url)) { return $erg }
    $u = $Url.Trim([char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32, [char]34))
    $m = (Get-PersistenzMuster).UrlSchema.Match($u)
    if (-not $m.Success) { return $erg }
    $s = $m.Groups['s'].Value.ToLowerInvariant()
    if ($s.IndexOf([char]'.') -ge 0) { return $erg }
    $erg.Schema = $s
    if ([string]::Equals($s, 'file', [System.StringComparison]::Ordinal)) { $erg.Art = 'Datei'; $erg.Pfad = Get-PersistenzDateiUrlPfad $u }
    elseif ($script:PersistenzNetzSchemata.Contains($s)) { $erg.Art = 'Netz' }
    elseif ($script:PersistenzSuchSchemata.Contains($s)) { $erg.Art = 'Suche' }
    elseif ($script:PersistenzGefahrSchemata.Contains($s)) { $erg.Art = 'Gefahr' }
    else { $erg.Art = 'Protokoll' }
    return $erg
}

function Get-PersistenzProtokollBefehl {
    param([AllowNull()][string]$Schema)
    if ([string]::IsNullOrEmpty($Schema) -or $Schema -notmatch '^[A-Za-z][A-Za-z0-9+\-]*$') { return $null }
    foreach ($basis in @('HKCU:\Software\Classes\', 'HKLM:\SOFTWARE\Classes\')) {
        $w = Get-PersistenzRegWert -Pfad ($basis + $Schema + '\shell\open\command') -Name ''
        if ($null -ne $w -and -not [string]::IsNullOrWhiteSpace($w.Wert)) { return $w }
    }
    return $null
}

function Get-PersistenzErsetzModus {
    param([AllowNull()][string]$Art, [switch]$Systemkonto)
    $ja = [string]::Equals([string]$Art, 'ExpandString', [System.StringComparison]::OrdinalIgnoreCase)
    if ($Systemkonto) { if ($ja) { return 'System' }; return 'UnklarSystem' }
    if ($ja) { return 'Ja' }
    return 'Unklar'
}

function Get-PersistenzErsetzt {
    param([AllowNull()][string]$Wert, [AllowNull()][string]$Art)
    if ($null -eq $Wert) { return $null }
    if ([string]::Equals([string]$Art, 'ExpandString', [System.StringComparison]::OrdinalIgnoreCase)) { return [string](Expand-WaechterUmgebung -Text $Wert).Text }
    return $Wert
}

function Get-PersistenzLesarten {
    param([AllowNull()][string]$Text, [ValidateSet('Nein', 'Ja', 'Unklar', 'Ersetzt', 'System', 'UnklarSystem')][string]$Ersetzen = 'Nein')
    $liste = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrEmpty($Text)) { return , $liste }
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    if ([string]::Equals($Ersetzen, 'Nein', $oi) -or [string]::Equals($Ersetzen, 'Ersetzt', $oi) -or $Text.IndexOf([char]'%') -lt 0) { $liste.Add($Text); return , $liste }
    if ([string]::Equals($Ersetzen, 'Unklar', $oi) -or [string]::Equals($Ersetzen, 'UnklarSystem', $oi)) { $liste.Add($Text) }
    if ([string]::Equals($Ersetzen, 'System', $oi) -or [string]::Equals($Ersetzen, 'UnklarSystem', $oi)) {
        foreach ($l in (Get-WaechterUmgebungLesarten -Text $Text)) { $t = [string]$l.Text; if (-not $liste.Contains($t)) { $liste.Add($t) } }
    } else {
        $ers = [string](Expand-WaechterUmgebung -Text $Text).Text
        if (-not $liste.Contains($ers)) { $liste.Add($ers) }
    }
    return , $liste
}

function Get-PersistenzIstStartDatei {
    param([AllowNull()][string]$Pfad)
    $e = ''
    try { $e = [System.IO.Path]::GetExtension([string]$Pfad) } catch { return $false }
    if ([string]::IsNullOrEmpty($e)) { return $false }
    return ($script:PersistenzPeEndungen.Contains($e) -or $script:PersistenzSkriptEndungen.Contains($e) -or $script:PersistenzStartEndungen.Contains($e))
}

function Get-PersistenzSkriptText {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][string]$Pfad)
    $p = ConvertTo-WaechterNormPfad $Pfad -OhneUmgebung
    if (-not $p) { return $null }
    if (Test-WaechterAusgeschlossen -Pfad $p) { return $null }
    $z = Get-PersistenzZustand -Kontext $Kontext
    if ($z.Skripte.ContainsKey($p)) { return $z.Skripte[$p] }
    $text = $null
    try {
        $zg = Get-PersistenzZugriff -Kontext $Kontext -Pfad $p
        if ($zg.Datei) {
            $max = [long]$Kontext.MaxTextDateiBytes; if ($max -le 0) { $max = 2MB }
            $r = Read-WaechterTextDatei -Pfad $zg.Normiert -MaxBytes $max
            if (-not $r.IstBinaer -and -not $r.ZuGross -and -not $r.NichtGeprueft -and $null -eq $r.Fehler) { $text = $r.Text }
            elseif ($null -ne $r.Fehler -and -not $r.NichtGeprueft) {
                Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Skript lesen' -Element ('Datei ' + $p) -Fehler ([string]$r.Fehler)
            }
        }
    } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Skript lesen' -Element ('Datei ' + $p) -Fehler $_ }
    $z.Skripte[$p] = $text
    return $text
}

function Get-PersistenzRegNorm {
    param([AllowNull()][string]$Pfad)
    $liste = New-Object System.Collections.Generic.List[string]
    $t = Split-WaechterRegPfad $Pfad
    if ($null -eq $t) { return , $liste }
    $hive = [string]$t.Hive; $oi = $script:PersistenzOI
    $sid = $null; if ([string]::Equals($hive, 'HKU', $oi)) { $sid = Get-PersistenzSid }
    $lesarten = @($t.Lesarten); if ($lesarten.Count -eq 0) { $lesarten = @([string]$t.Unterpfad) }
    foreach ($u in $lesarten) {
        $u = [string]$u
        if ([string]::IsNullOrEmpty($u)) { continue }
        $neu = [System.Collections.Generic.List[string]]::new()
        if ([string]::Equals($hive, 'HKCU', $oi)) { $neu.Add('HKCU:\' + $u) }
        elseif ([string]::Equals($hive, 'HKLM', $oi)) { $neu.Add('HKLM:\' + $u) }
        elseif ([string]::Equals($hive, 'HKCR', $oi)) { $neu.Add('HKCU:\Software\Classes\' + $u); $neu.Add('HKLM:\SOFTWARE\Classes\' + $u) }
        elseif ([string]::Equals($hive, 'HKU', $oi)) {
            $teile = $u.Split([char[]]@([char]'\'), 2)
            $rest = ''; if ($teile.Length -gt 1) { $rest = $teile[1] }
            if ($sid -and [string]::Equals($teile[0], $sid, $oi)) { if ($rest) { $neu.Add('HKCU:\' + $rest) } }
            elseif ($sid -and [string]::Equals($teile[0], ($sid + '_Classes'), $oi)) { if ($rest) { $neu.Add('HKCU:\Software\Classes\' + $rest) } }
            else { $neu.Add('HKU:\' + $u) }
        }
        foreach ($n in $neu) {
            $doppelt = $false
            foreach ($x in $liste) { if ([string]::Equals($x, $n, $oi)) { $doppelt = $true; break } }
            if (-not $doppelt) { $liste.Add($n) }
        }
    }
    return , $liste
}

function Add-PersistenzVerweisSchluessel {
    param([Parameter(Mandatory = $true)][psobject]$Verweise, [AllowNull()][object]$Lesarten)
    if ($null -eq $Lesarten) { return }
    $gruppe = [System.Collections.Generic.List[string]]::new()
    $neu = $false
    foreach ($n in $Lesarten) {
        if ([string]::IsNullOrEmpty([string]$n)) { continue }
        $gruppe.Add([string]$n)
        if ($Verweise.Schluessel.Add([string]$n)) { $neu = $true }
    }
    if ($neu) { $Verweise.SchluesselGruppen.Add([string[]]$gruppe.ToArray()) }
}

function Get-PersistenzVerweise {
    param([AllowNull()][string]$Text, [ValidateSet('Nein', 'Ja', 'Unklar')][string]$Ersetzen = 'Nein')
    $v = [System.StringComparer]::OrdinalIgnoreCase
    $erg = [pscustomobject]@{
        Schluessel  = (New-Object 'System.Collections.Generic.HashSet[string]' ($v))
        SchluesselGruppen = [System.Collections.Generic.List[object]]::new()
        Namen       = (New-Object 'System.Collections.Generic.HashSet[string]' ($v))
        Guids       = (New-Object 'System.Collections.Generic.HashSet[string]' ($v))
        Umgebung    = (New-Object 'System.Collections.Generic.HashSet[string]' ($v))
        UmgebungApi = (New-Object 'System.Collections.Generic.HashSet[string]' ($v))
        Dateien     = (New-Object 'System.Collections.Generic.HashSet[string]' ($v))
    }
    if ([string]::IsNullOrEmpty($Text)) { return $erg }
    $t = $Text; if ($t.Length -gt 200000) { $t = $t.Substring(0, 200000) }
    $mu = Get-PersistenzMuster
    $oi = $script:PersistenzOI
    if ($t.IndexOf('HK', $oi) -ge 0) {
        foreach ($m in $mu.RegPfad.Matches($t)) {
            $p = $m.Groups['p'].Value
            $vor = 0; if ($m.Index -gt 0) { $vor = [int]$t[$m.Index - 1] }
            if ($vor -ne 34 -and $vor -ne 39) { $ws = $p.IndexOfAny([char[]]@([char]' ', [char]"`t")); if ($ws -gt 0) { $p = $p.Substring(0, $ws) } }
            $p = $p.TrimEnd([char[]]@([char]'\', [char]'.', [char]' '))
            Add-PersistenzVerweisSchluessel -Verweise $erg -Lesarten (Get-PersistenzRegNorm -Pfad $p)
        }
    }
    if ($t.IndexOf('OpenSubKey', $oi) -ge 0) {
        foreach ($m in $mu.RegNetApi.Matches($t)) {
            $h = 'HKCU'; $hg = $m.Groups['h'].Value
            if ([string]::Equals($hg, 'LocalMachine', $oi)) { $h = 'HKLM' }
            elseif ([string]::Equals($hg, 'ClassesRoot', $oi)) { $h = 'HKCR' }
            elseif ([string]::Equals($hg, 'Users', $oi)) { $h = 'HKU' }
            Add-PersistenzVerweisSchluessel -Verweise $erg -Lesarten (Get-PersistenzRegNorm -Pfad ($h + ':\' + $m.Groups['p'].Value.Trim('\')))
        }
    }
    foreach ($rx in @($mu.NameParam, $mu.NameEigenschaft, $mu.NameGetValue, $mu.NameRegV)) {
        foreach ($m in $rx.Matches($t)) { $n = $m.Groups['n'].Value.Trim($script:WaechterAsciiLeerraum); if ($n) { [void]$erg.Namen.Add($n) } }
    }
    if ($t.IndexOf('-', $oi) -ge 0) {
        foreach ($m in $mu.Guid.Matches($t)) { [void]$erg.Guids.Add('{' + $m.Groups['g'].Value.ToUpperInvariant() + '}') }
    }
    if ($t.IndexOf('GetEnvironmentVariable', $oi) -ge 0) {
        foreach ($m in $mu.EnvApi.Matches($t)) {
            $n = $m.Groups['n'].Value
            if (-not $mu.EnvStandard.IsMatch($n)) { [void]$erg.UmgebungApi.Add($n); [void]$erg.Umgebung.Add($n) }
        }
    }
    if ($t.IndexOf('$env:', $oi) -ge 0) {
        foreach ($m in $mu.EnvPs.Matches($t)) { $n = $m.Groups['n'].Value; if (-not $mu.EnvStandard.IsMatch($n)) { [void]$erg.Umgebung.Add($n) } }
    }
    if ($t.IndexOf([char]'%') -ge 0) {
        foreach ($m in $mu.EnvCmd.Matches($t)) { $n = $m.Groups['n'].Value; if (-not $mu.EnvStandard.IsMatch($n)) { [void]$erg.Umgebung.Add($n) } }
    }
    foreach ($l in (Get-PersistenzLesarten -Text $t -Ersetzen $Ersetzen)) {
        if ($l.IndexOf(':\', [System.StringComparison]::Ordinal) -ge 0 -or $l.IndexOf('\\', [System.StringComparison]::Ordinal) -ge 0) {
            foreach ($d in (Get-WaechterPfadeAusBefehl -Befehl $l)) { [void]$erg.Dateien.Add($d) }
        }
    }
    return $erg
}

function Get-PersistenzKetteVerfolgen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Leser,
          [AllowNull()][string]$Text, [int]$Tiefe = 0, [ValidateSet('Nein', 'Ja', 'Unklar')][string]$Ersetzen = 'Nein')
    if ([string]::IsNullOrEmpty($Text) -or $Tiefe -gt 3) { return }
    $z = Get-PersistenzZustand -Kontext $Kontext
    $v = Get-PersistenzVerweise -Text $Text -Ersetzen $Ersetzen
    $enc = Get-PersistenzEncText -Text $Text
    if ($enc -and $Tiefe -lt 3) { Get-PersistenzKetteVerfolgen -Kontext $Kontext -Leser $Leser -Text $enc -Tiefe ($Tiefe + 1) -Ersetzen Unklar }
    $keineNamen ='^(?:Length|Count|Value|Values|Name|Keys|PSObject|Properties|PSPath|PSChildName|PSParentPath|PSDrive|PSProvider|Property|SubKeyCount|ValueCount|Handle|Id|Path|Text|Trim|Split|FullName|Exception|Message)$'
    $geprueft = [System.Collections.Generic.Dictionary[string, bool]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($gruppe in $v.SchluesselGruppen) {
        if (($z.RegSchluessel.Count + $z.RegWerte.Count) -gt 3000) { break }
        $gefunden = $false; $fehlt = $null
        foreach ($s in $gruppe) {
            $da = $false
            if ($geprueft.TryGetValue($s, [ref]$da)) { if ($da) { $gefunden = $true }; continue }
            $werte = Get-PersistenzRegWerte -Pfad $s
            $existiert = ($werte.Count -gt 0)
            if (-not $existiert) { $existiert = Test-WaechterRegistrySchluessel -Pfad $s }
            if ($existiert) {
                $da = $true
                Get-PersistenzMerken -Tabelle $z.RegSchluessel -Schluessel $s -Leser $Leser
                $passend = 0
                foreach ($w in $werte) {
                    if ($v.Namen.Contains($w.Name)) { $passend++; Get-PersistenzWertVerfolgen -Kontext $Kontext -Leser $Leser -RegWert $w -Tiefe $Tiefe }
                }
                if ($passend -eq 0) {
                    foreach ($w in $werte) { if ($w.Laenge -ge 256) { Get-PersistenzWertVerfolgen -Kontext $Kontext -Leser $Leser -RegWert $w -Tiefe $Tiefe } }
                    $anzahl = 0
                    foreach ($n in $v.Namen) {
                        if ($anzahl -ge 3) { break }
                        if ($n -match $keineNamen) { continue }
                        Get-PersistenzMerken -Tabelle $z.Fehlend -Schluessel ($s + '\' + $n) -Leser $Leser
                        $anzahl++
                    }
                }
            } else {
                $pos = $s.LastIndexOf([char]'\')
                $w = $null
                if ($pos -gt 6) { $w = Get-PersistenzRegWert -Pfad $s.Substring(0, $pos) -Name $s.Substring($pos + 1) }
                if ($null -ne $w) { $da = $true; Get-PersistenzWertVerfolgen -Kontext $Kontext -Leser $Leser -RegWert $w -Tiefe $Tiefe }
                elseif ($null -eq $fehlt) { $fehlt = $s }
            }
            $geprueft[$s] = $da
            if ($da) { $gefunden = $true }
        }
        if (-not $gefunden -and $null -ne $fehlt) { Get-PersistenzMerken -Tabelle $z.Fehlend -Schluessel $fehlt -Leser $Leser }
    }
    foreach ($e in $v.Umgebung) {
        $gefunden = $false
        foreach ($basis in @('HKCU:\Environment', $script:PersistenzUmgebungSchluessel)) {
            $w = Get-PersistenzRegWert -Pfad $basis -Name $e
            if ($null -ne $w) { $gefunden = $true; Get-PersistenzWertVerfolgen -Kontext $Kontext -Leser $Leser -RegWert $w -Tiefe $Tiefe }
        }
        if (-not $gefunden -and $v.UmgebungApi.Contains($e)) { Get-PersistenzMerken -Tabelle $z.Fehlend -Schluessel ('HKCU:\Environment\' + $e) -Leser $Leser }
    }
    foreach ($g in $v.Guids) {
        foreach ($basis in @('HKCU:\Software\Classes\CLSID\', 'HKCU:\Software\Classes\WOW6432Node\CLSID\', 'HKLM:\SOFTWARE\Classes\CLSID\')) {
            $s = $basis + $g
            $k = Open-WaechterRegistrySchluessel -Pfad $s
            if ($null -eq $k) { continue }
            $unter = @()
            try { $unter = $k.GetSubKeyNames() }
            catch { $unter = @(); Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Ladeketten' -Element ('Schluessel ' + $s) -Fehler $_ }
            finally { $k.Close() }
            Get-PersistenzMerken -Tabelle $z.RegSchluessel -Schluessel $s -Leser $Leser
            foreach ($w in (Get-PersistenzRegWerte -Pfad $s)) {
                if ($w.Laenge -ge 256 -or $v.Namen.Contains($w.Name)) { Get-PersistenzWertVerfolgen -Kontext $Kontext -Leser $Leser -RegWert $w -Tiefe $Tiefe }
            }
            $nr = 0
            foreach ($u in $unter) {
                if (++$nr -gt 10) { break }
                foreach ($w in (Get-PersistenzRegWerte -Pfad ($s + '\' + $u))) {
                    if ($w.Laenge -ge 256) { Get-PersistenzWertVerfolgen -Kontext $Kontext -Leser $Leser -RegWert $w -Tiefe $Tiefe }
                }
            }
        }
    }
    foreach ($d in $v.Dateien) {
        Get-PersistenzMerken -Tabelle $z.Dateien -Schluessel $d -Leser $Leser
        if ($Tiefe -ge 3) { continue }
        $endung = ''
        try { $endung = [System.IO.Path]::GetExtension($d).ToLowerInvariant() } catch { $endung = '' }
        if ($script:PersistenzSkriptEndungen.Contains($endung)) {
            $st = Get-PersistenzSkriptText -Kontext $Kontext -Pfad $d
            if ($st -and $z.Besucht.Add('Datei|' + $d + '|' + $Leser.Ort + '|' + $Leser.Name)) {
                $sm = 'Unklar'
                if ([string]::Equals($endung, '.bat', [System.StringComparison]::Ordinal) -or [string]::Equals($endung, '.cmd', [System.StringComparison]::Ordinal)) { $sm = 'Ja' }
                Get-PersistenzKetteVerfolgen -Kontext $Kontext -Leser $Leser -Text $st -Tiefe ($Tiefe + 1) -Ersetzen $sm
            }
        }
    }
}

function Get-PersistenzWertVerfolgen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Leser,
          [Parameter(Mandatory = $true)][psobject]$RegWert, [int]$Tiefe = 0)
    $z = Get-PersistenzZustand -Kontext $Kontext
    Get-PersistenzMerken -Tabelle $z.RegWerte -Schluessel $RegWert.Schluessel -Name $RegWert.Name -Leser $Leser
    $id = $RegWert.Schluessel + '|' + $RegWert.Name
    if (-not $z.Besucht.Add('Wert|' + $id)) { return }
    $binaer = [string]::Equals([string]$RegWert.Art, 'Binary', [System.StringComparison]::Ordinal)
    $a = Get-PersistenzNutzlastAnalyse -Kontext $Kontext -Wert $RegWert.Wert -MinKodiert 100 -Binaer:$binaer -MinBinaer 2048
    if ($a.IstNutzlast -or $a.Punkte -ge 25) { $z.Nutzlasten[$id] = [pscustomobject]@{ RegWert = $RegWert; Analyse = $a } }
    if ($Tiefe -ge 3) { return }
    if ($null -ne $a.DekodiertText) { Get-PersistenzKetteVerfolgen -Kontext $Kontext -Leser $Leser -Text $a.DekodiertText -Tiefe ($Tiefe + 1) -Ersetzen Unklar }
    elseif (-not $binaer -and $RegWert.Laenge -lt 200000 -and $a.RohPunkte -ge 10) {
        Get-PersistenzKetteVerfolgen -Kontext $Kontext -Leser $Leser -Text ([string]$RegWert.Wert) -Tiefe ($Tiefe + 1) -Ersetzen Unklar
    }
}

function Get-PersistenzLeserGleich {
    param([AllowNull()][psobject]$Leser, [AllowNull()][string]$Ort, [AllowNull()][AllowEmptyString()][string]$Name)
    if ($null -eq $Leser) { return $false }
    return ([string]::Equals([string]$Leser.Ort, [string]$Ort, $script:PersistenzOI) -and [string]::Equals([string]$Leser.Name, [string]$Name, $script:PersistenzOI))
}

function Get-PersistenzLeser {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [ValidateSet('Wert', 'Schluessel', 'Datei', 'Fehlend')][string]$Art = 'Wert',
          [Parameter(Mandatory = $true)][string]$Schluessel, [AllowEmptyString()][string]$Name = '')
    $z = Get-PersistenzZustand -Kontext $Kontext
    $tab = $z.RegWerte
    $o = [System.StringComparison]::OrdinalIgnoreCase
    if ([string]::Equals($Art, 'Schluessel', $o)) { $tab = $z.RegSchluessel; $Name = '' }
    elseif ([string]::Equals($Art, 'Datei', $o)) { $tab = $z.Dateien; $Name = '' }
    elseif ([string]::Equals($Art, 'Fehlend', $o)) { $tab = $z.Fehlend; $Name = '' }
    $liste = [System.Collections.Generic.List[object]]::new()
    $eintrag = $null
    if ($tab.TryGetValue(($Schluessel + '|' + $Name), [ref]$eintrag)) {
        foreach ($l in $eintrag.Leser) {
            if (-not (Get-PersistenzLeserGleich -Leser $l -Ort $Schluessel -Name $Name)) { $liste.Add($l) }
        }
    }
    return , $liste
}

function Get-PersistenzLeserText {
    param([AllowNull()][object]$Leser)
    $teile = New-Object System.Collections.Generic.List[string]
    if ($null -ne $Leser) {
        foreach ($l in $Leser) {
            $t = [string]$l.Quelle + ' (' + [string]$l.Ort
            if (-not [string]::IsNullOrEmpty([string]$l.Name)) { $t += ' -> ' + [string]$l.Name }
            $teile.Add($t + ')')
            if ($teile.Count -ge 3) { break }
        }
    }
    return ($teile -join '; ')
}

function Get-PersistenzVerweisBeschreibung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Ort, [AllowEmptyString()][string]$Name = '')
    $z = Get-PersistenzZustand -Kontext $Kontext
    $teile = New-Object System.Collections.Generic.List[string]
    $selbst = [pscustomobject]@{ Ort = $Ort; Name = $Name }
    foreach ($e in $z.Nutzlasten.Values) {
        if ($teile.Count -ge 4) { break }
        $rw = $e.RegWert
        if (Get-PersistenzLeserGleich -Leser $selbst -Ort $rw.Schluessel -Name $rw.Name) { continue }
        $eintrag = $null
        if (-not $z.RegWerte.TryGetValue(($rw.Schluessel + '|' + $rw.Name), [ref]$eintrag)) { continue }
        foreach ($l in $eintrag.Leser) {
            if (Get-PersistenzLeserGleich -Leser $l -Ort $Ort -Name $Name) { $teile.Add($rw.Schluessel + '\' + $rw.Name + ' (vorhanden, versteckte Nutzlast)'); break }
        }
    }
    foreach ($e in $z.Fehlend.Values) {
        if ($teile.Count -ge 6) { break }
        foreach ($l in $e.Leser) { if (Get-PersistenzLeserGleich -Leser $l -Ort $Ort -Name $Name) { $teile.Add($e.Schluessel + ' (nicht vorhanden)'); break } }
    }
    if ($teile.Count -eq 0) { return '' }
    return ('Der Befehl liest Daten aus der Registry: ' + ($teile -join ', ') + '.')
}

function Get-PersistenzLiestNutzlast {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Ort, [AllowEmptyString()][string]$Name = '')
    $z = Get-PersistenzZustand -Kontext $Kontext
    $selbst = [pscustomobject]@{ Ort = $Ort; Name = $Name }
    foreach ($e in $z.Nutzlasten.Values) {
        $rw = $e.RegWert
        if (Get-PersistenzLeserGleich -Leser $selbst -Ort $rw.Schluessel -Name $rw.Name) { continue }
        $eintrag = $null
        if (-not $z.RegWerte.TryGetValue(($rw.Schluessel + '|' + $rw.Name), [ref]$eintrag)) { continue }
        foreach ($l in $eintrag.Leser) { if (Get-PersistenzLeserGleich -Leser $l -Ort $Ort -Name $Name) { return $true } }
    }
    return $false
}

function Get-PersistenzEncText {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $null }
    if (($Text.IndexOf('-e', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) -and ($Text.IndexOf('/e', [System.StringComparison]::OrdinalIgnoreCase) -lt 0)) { return $null }
    $m = (Get-PersistenzMuster).EncParam.Match($Text)
    if (-not $m.Success) { return $null }
    $d = Get-PersistenzDekodiert -Text $m.Groups['b'].Value -MinLaenge 20
    if ($null -eq $d) { return $null }
    return $d.Text
}

function Get-PersistenzLoaderTreffer {
    param([AllowNull()][string[]]$Indikatoren)
    if ($null -eq $Indikatoren) { return $false }
    foreach ($i in $Indikatoren) { if ($null -ne $i -and $script:PersistenzLoaderIndikatoren.Contains($i)) { return $true } }
    return $false
}

function Get-PersistenzSchwere {
    param([string]$Basis = 'Info', [int]$Punkte = 0, [int]$Zuschlaege = 0, [int]$Abschlaege = 0, [switch]$KritischErlaubt, [switch]$Loader)
    $s = Get-WaechterMaxSchwere @($Basis, (Get-WaechterSchwereAusPunkten $Punkte))
    if ($Zuschlaege -gt 0) { $s = Step-WaechterSchwere -Schwere $s -Stufen $Zuschlaege }
    if ($Abschlaege -gt 0) {
        $boden = 'Info'
        if ($Loader) { $boden = 'Kritisch' } elseif ($Punkte -ge 50) { $boden = 'Hoch' } elseif ($Punkte -ge 25) { $boden = 'Mittel' }
        if ((Get-WaechterSchwereRang $boden) -gt (Get-WaechterSchwereRang $s)) { $boden = $s }
        $s = Step-WaechterSchwere -Schwere $s -Stufen (-$Abschlaege) -Minimum $boden
    }
    if ([string]::Equals([string]$s, 'Kritisch', [System.StringComparison]::Ordinal) -and -not ($KritischErlaubt -or $Loader -or $Punkte -ge 80)) { $s = 'Hoch' }
    return $s
}

function Get-PersistenzAppDataWurzel {
    param([AllowNull()][string]$Pfad)
    $p = ConvertTo-WaechterNormPfad $Pfad -OhneUmgebung
    if (-not $p) { return $false }
    $ordner = $null
    try { $ordner = [System.IO.Path]::GetDirectoryName($p) } catch { return $false }
    if (-not $ordner) { return $false }
    if ($ordner -match '(?i)\\(?:Temp|Tmp)(?:\\|$)') { return $true }
    if ($null -eq $script:PersistenzAppDataOrdner) {
        $l = [System.Collections.Generic.List[string]]::new()
        foreach ($art in @('ApplicationData', 'LocalApplicationData')) {
            foreach ($w in @([Environment]::GetFolderPath($art, 'DoNotVerify'), (Get-WaechterBenutzerOrdner -Art $art))) {
                if ([string]::IsNullOrEmpty([string]$w)) { continue }
                $w = ([string]$w).TrimEnd('\')
                $l.Add($w)
                if ([string]::Equals($art, 'LocalApplicationData', [System.StringComparison]::Ordinal)) {
                    try { $eltern = [System.IO.Path]::GetDirectoryName($w); if ($eltern) { $l.Add($eltern.TrimEnd('\') + '\LocalLow') } }
                    catch { Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz AppData-Ordner' -Element ('Ordner ' + (ConvertTo-WaechterAnzeigeText $w)) -Fehler $_ }
                }
            }
        }
        $script:PersistenzAppDataOrdner = [string[]]$l.ToArray()
    }
    $o = $ordner.TrimEnd('\')
    foreach ($w in $script:PersistenzAppDataOrdner) { if ([string]::Equals($o, $w, $script:PersistenzOI)) { return $true } }
    return ($ordner -match '(?i)^[a-z]:\\Users\\[^\\]+\\AppData\\(?:Roaming|Local|LocalLow)$')
}

function Get-PersistenzWindowsWurzel {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $false }
    $ordner = $null
    try { $ordner = [System.IO.Path]::GetDirectoryName($Pfad) } catch { return $false }
    if ([string]::IsNullOrEmpty($ordner)) { return $false }
    return [string]::Equals($ordner.TrimEnd('\'), ([Environment]::GetFolderPath('Windows', 'DoNotVerify')).TrimEnd('\'), $script:PersistenzOI)
}

function Test-PersistenzProgrammOrdner {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $false }
    if ($null -eq $script:PersistenzProgrammOrdner) {
        $l = [System.Collections.Generic.List[string]]::new()
        foreach ($sf in @('ProgramFiles', 'ProgramFilesX86')) {
            $o = [Environment]::GetFolderPath($sf, 'DoNotVerify')
            if (-not [string]::IsNullOrEmpty($o)) { $o = $o.TrimEnd('\') + '\'; if (-not $l.Contains($o)) { $l.Add($o) } }
        }
        $script:PersistenzProgrammOrdner = [string[]]$l.ToArray()
    }
    foreach ($o in $script:PersistenzProgrammOrdner) { if ($Pfad.StartsWith($o, $script:PersistenzOI)) { return $true } }
    return $false
}

function Test-PersistenzEchterSvchost {
    param([AllowNull()][string]$Befehl)
    if ([string]::IsNullOrWhiteSpace($Befehl)) { return $false }
    $b = $Befehl.Trim($script:WaechterAsciiLeerraum)
    foreach ($o in @([Environment]::SystemDirectory, [Environment]::GetFolderPath('SystemX86', 'DoNotVerify'))) {
        if ([string]::IsNullOrEmpty($o)) { continue }
        $exe = $o.TrimEnd('\') + '\svchost.exe'
        foreach ($k in @(('"' + $exe + '"'), $exe)) {
            if ($b.StartsWith($k, $script:PersistenzOI) -and $b.Substring($k.Length) -match '^[ \t]+-k[ \t]+[^ \t]') { return $true }
        }
    }
    return $false
}

function Get-PersistenzPfadRest {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $Pfad }
    foreach ($basis in (Get-PersistenzMuster).EigeneOrdner) {
        if ($Pfad.StartsWith($basis + '\', $script:PersistenzOI)) { return $Pfad.Substring($basis.Length) }
    }
    return $Pfad
}

function Get-PersistenzUnsichtbar {
    param([AllowNull()][string]$Text)
    $erg = [pscustomobject]@{ Codes = [string[]]@(); Anzeige = [string]$Text; Bereinigt = [string]$Text }
    if ([string]::IsNullOrEmpty($Text)) { return $erg }
    $t = $Text.TrimEnd([char]0)
    if (-not (Get-PersistenzMuster).NichtAscii.IsMatch($t)) { return $erg }
    $codes = New-Object System.Collections.Generic.List[string]
    $anzeige = New-Object System.Text.StringBuilder ($t.Length + 16)
    $rein = New-Object System.Text.StringBuilder ($t.Length)
    $i = 0
    while ($i -lt $t.Length) {
        $c = $t[$i]; $cp = [int]$c; $breite = 1
        if ([char]::IsHighSurrogate($c) -and ($i + 1) -lt $t.Length -and [char]::IsLowSurrogate($t[$i + 1])) { $cp = [char]::ConvertToUtf32($c, $t[$i + 1]); $breite = 2 }
        $verdacht = $false
        if ($cp -lt 0x20) { $verdacht = ($cp -ne 9 -and $cp -ne 10 -and $cp -ne 13) }
        elseif ($cp -lt 0x7F) { $verdacht = $false }
        elseif ($cp -le 0xA0) { $verdacht = $true }
        elseif ($cp -eq 0x200C -or $cp -eq 0x200D -or $cp -eq 0xFE0E -or $cp -eq 0xFE0F) {
            $vorAscii = $true; if ($i -gt 0) { $vor = [int]$t[$i - 1]; $vorAscii = ($vor -ge 0x20 -and $vor -lt 0x7F) }
            $nachAscii = $true; if (($i + 1) -lt $t.Length) { $nach = [int]$t[$i + 1]; $nachAscii = ($nach -ge 0x20 -and $nach -lt 0x7F) }
            $verdacht = ($vorAscii -and $nachAscii)
        }
        elseif ($breite -eq 2) { $verdacht = (($cp -ge 0xE0000 -and $cp -le 0xE0FFF) -or ($cp -ge 0x1D173 -and $cp -le 0x1D17A) -or ($cp -ge 0x1BCA0 -and $cp -le 0x1BCA3)) }
        elseif ($cp -eq 0x1680 -or $cp -eq 0x3000) { $verdacht = $false }
        else {
            $kat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($c)
            $verdacht = ($kat -eq [System.Globalization.UnicodeCategory]::Format -or $kat -eq [System.Globalization.UnicodeCategory]::SpaceSeparator -or
                $kat -eq [System.Globalization.UnicodeCategory]::LineSeparator -or $kat -eq [System.Globalization.UnicodeCategory]::ParagraphSeparator -or
                $cp -eq 0x00AD -or $cp -eq 0x034F -or $cp -eq 0x061C -or $cp -eq 0x115F -or $cp -eq 0x1160 -or $cp -eq 0x17B4 -or $cp -eq 0x17B5 -or
                ($cp -ge 0x180B -and $cp -le 0x180F) -or ($cp -ge 0x2060 -and $cp -le 0x206F) -or $cp -eq 0x2800 -or $cp -eq 0x3164 -or
                $cp -eq 0xFFA0 -or ($cp -ge 0xFE00 -and $cp -le 0xFE0D) -or ($cp -ge 0xFFF0 -and $cp -le 0xFFF8))
        }
        if ($verdacht) {
            $code = 'U+{0:X4}' -f $cp
            if (-not $codes.Contains($code)) { $codes.Add($code) }
            [void]$anzeige.Append('<').Append($code).Append('>')
        } else { [void]$anzeige.Append($t, $i, $breite); [void]$rein.Append($t, $i, $breite) }
        $i += $breite
    }
    if ($codes.Count -gt 0) { $erg.Codes = [string[]]$codes.ToArray(); $erg.Anzeige = $anzeige.ToString(); $erg.Bereinigt = $rein.ToString() }
    return $erg
}

function Get-PersistenzVariablenStellen {
    param([AllowNull()][string]$Text, [switch]$MitSystemkonto)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ([string]::IsNullOrEmpty($Text)) { return , $liste }
    $i = $Text.IndexOf([char]'%')
    while ($i -ge 0) {
        $j = $Text.IndexOf([char]'%', $i + 1)
        if ($j -lt 0) { break }
        $aendert = $false
        if ($j -gt $i + 1) {
            $teil = $Text.Substring($i, $j - $i + 1)
            $aendert = [bool](Expand-WaechterUmgebung -Text $teil).Geaendert
            if (-not $aendert -and $MitSystemkonto) { $aendert = [bool](Expand-WaechterUmgebung -Text $teil -Systemkonto).Geaendert }
        }
        if ($aendert) {
            $liste.Add([int[]]@($i, $j))
            $i = $Text.IndexOf([char]'%', $j + 1)
        } else { $i = $j }
    }
    return , $liste
}

function Get-PersistenzVerschachteltBoden {
    param([AllowNull()][object]$Ort)
    if ([string]::Equals([string]$Ort, 'Argument', [System.StringComparison]::Ordinal)) { return 'Niedrig' }
    return 'Mittel'
}

function Get-PersistenzVerschachteltOrt {
    param([Parameter(Mandatory = $true)][psobject]$Info, [switch]$Starter, [switch]$MitSystemkonto)
    $o = [System.StringComparison]::Ordinal
    $b = [string]$Info.Befehl
    $stellen = Get-PersistenzVariablenStellen $b -MitSystemkonto:$MitSystemkonto
    if ($stellen.Count -eq 0 -or -not $Info.Ziel -or $null -ne $Info.UrlArt) { return 'Ziel' }
    $a = 0
    while ($a -lt $b.Length -and ([int]$b[$a] -eq 32 -or [int]$b[$a] -eq 9)) { $a++ }
    $ende = $b.Length; $argAnfang = $b.Length
    if ($a -lt $b.Length -and [int]$b[$a] -eq 34) {
        $zu = $b.IndexOf([char]34, $a + 1)
        if ($zu -gt $a + 1) { $ende = $zu; $argAnfang = $zu + 1 }
    } else {
        $grenzen = [System.Collections.Generic.List[int]]::new()
        for ($k = $a + 1; $k -lt $b.Length; $k++) {
            $c = [int]$b[$k]; $v = [int]$b[$k - 1]
            if (($c -eq 32 -or $c -eq 9) -and -not ($v -eq 32 -or $v -eq 9)) { $grenzen.Add($k) }
        }
        $grenzen.Add($b.Length)
        for ($g = 0; $g -lt $grenzen.Count -and $g -lt 12; $g++) {
            $akku = $b.Substring($a, $grenzen[$g] - $a)
            $da = Resolve-WaechterProgrammPfad $akku -NurWennExistiert
            if (-not $da -and $akku.EndsWith(',', $o)) { $da = Resolve-WaechterProgrammPfad $akku.TrimEnd(',') -NurWennExistiert }
            if ($da) { $ende = $grenzen[$g]; $argAnfang = $ende; break }
        }
    }
    foreach ($s in $stellen) { if ($s[0] -lt $ende) { return 'Ziel' } }
    if ($Starter) { return 'Ladepfad' }
    foreach ($d in $Info.Dateien) {
        if ([string]::Equals([string]$d, [string]$Info.Ziel, $script:PersistenzOI)) { continue }
        if ((Get-PersistenzVariablenStellen ([string]$d) -MitSystemkonto:$MitSystemkonto).Count -eq 0) { continue }
        if ((Get-PersistenzIstStartDatei ([string]$d)) -or (Get-PersistenzIstStartDatei (Get-PersistenzOhneMehrdeutigEnde ([string]$d)))) { return 'Ladepfad' }
    }
    $trenner = [char[]]@([char]32, [char]9, [char]34, [char]44, [char]59, [char]38, [char]124, [char]60, [char]62)
    $rand = [char[]]@([char]32, [char]9, [char]34)
    foreach ($s in $stellen) {
        $kand = [System.Collections.Generic.List[string]]::new()
        $l = 0; if ($s[0] -gt 0) { $l = $b.LastIndexOfAny($trenner, $s[0] - 1) + 1 }
        $r = $b.IndexOfAny($trenner, $s[1] + 1); if ($r -lt 0) { $r = $b.Length }
        $kand.Add($b.Substring($l, $r - $l))
        $anzahl = 0
        for ($k = $argAnfang; $k -lt $s[0]; $k++) { if ([int]$b[$k] -eq 34) { $anzahl++ } }
        if (($anzahl % 2) -eq 1) {
            $l2 = $b.LastIndexOf([char]34, $s[0]) + 1
            $r2 = $b.IndexOf([char]34, $s[1] + 1); if ($r2 -lt 0) { $r2 = $b.Length }
            $kand.Add($b.Substring($l2, $r2 - $l2))
        }
        foreach ($t in $kand) {
            $t = $t.Trim($rand)
            if ((Get-PersistenzIstStartDatei $t) -or (Get-PersistenzIstStartDatei (Get-PersistenzOhneMehrdeutigEnde $t))) { return 'Ladepfad' }
        }
    }
    return 'Argument'
}

function Get-PersistenzBefehlInfo {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][AllowEmptyString()][string]$Befehl,
          [switch]$SignaturImmer, [switch]$OhneSkriptInhalt,
          [ValidateSet('Nein', 'Ja', 'Unklar', 'Ersetzt', 'System', 'UnklarSystem', 'JaSystemkonto')][string]$Ersetzen = 'Nein',
          [AllowNull()][string]$Datei, [switch]$DurchCmd)
    $z = Get-PersistenzZustand -Kontext $Kontext
    $o = [System.StringComparison]::OrdinalIgnoreCase
    $ord = [System.StringComparison]::Ordinal
    $b = [string]$Befehl
    $modus = 'N'
    if (-not [string]::IsNullOrEmpty($Datei)) { $b = '"' + $Datei + '"' }
    elseif ([string]::Equals($Ersetzen, 'Ja', $o)) { $modus = 'J' }
    elseif ([string]::Equals($Ersetzen, 'Unklar', $o)) { $modus = 'U' }
    elseif ([string]::Equals($Ersetzen, 'Ersetzt', $o)) { $modus = 'E' }
    elseif ([string]::Equals($Ersetzen, 'System', $o)) { $modus = 'S' }
    elseif ([string]::Equals($Ersetzen, 'UnklarSystem', $o)) { $modus = 'X' }
    elseif ([string]::Equals($Ersetzen, 'JaSystemkonto', $o)) { $modus = 'K' }
    $schl = [string][bool]$SignaturImmer + '|' + [bool]$OhneSkriptInhalt + '|' + $modus + '|' + [bool]$DurchCmd + '|' + [string]$Datei + '|' + $b
    $alt = $null
    if ($z.Befehle.TryGetValue($schl, [ref]$alt)) { return $alt }
    if ([string]::Equals($modus, 'U', $ord) -or [string]::Equals($modus, 'S', $ord) -or [string]::Equals($modus, 'X', $ord)) {
        $lesarten = Get-PersistenzBefehlInfoLesarten -Kontext $Kontext -Befehl $b -SignaturImmer:$SignaturImmer -OhneSkriptInhalt:$OhneSkriptInhalt -Ersetzen $Ersetzen -DurchCmd:$DurchCmd
        $wahl = $lesarten[0]
        if ($lesarten.Count -gt 1) {
            $rang = -2
            foreach ($l in $lesarten) {
                $r = -1; $u = Get-PersistenzAutostartUrteil -Info $l; if ($null -ne $u) { $r = Get-WaechterSchwereRang $u.Schwere }
                if ($r -gt $rang) { $wahl = $l; $rang = $r }
            }
        }
        $z.Befehle[$schl] = $wahl
        return $wahl
    }
    $roh = $b
    $verschachtelt = $false
    if ([string]::Equals($modus, 'J', $ord)) {
        $ers = Expand-WaechterUmgebung -Text $b
        $b = [string]$ers.Text; $verschachtelt = [bool]$ers.Verschachtelt
    } elseif ([string]::Equals($modus, 'K', $ord)) {
        $ers = Expand-WaechterUmgebung -Text $b -Systemkonto
        $b = [string]$ers.Text
        $verschachtelt = ([bool]$ers.Verschachtelt -or [bool](Expand-WaechterUmgebung -Text $b).Geaendert)
    } elseif ([string]::Equals($modus, 'E', $ord)) {
        $verschachtelt = ([bool](Expand-WaechterUmgebung -Text $b).Geaendert -or [bool](Expand-WaechterUmgebung -Text $b -Systemkonto).Geaendert)
    }
    $lesart = 'Woertlich'
    if ([string]::Equals($modus, 'J', $ord) -or [string]::Equals($modus, 'E', $ord)) { $lesart = 'Ersetzt' }
    elseif ([string]::Equals($modus, 'K', $ord)) { $lesart = 'Systemkonto' }
    $info = [pscustomobject]@{
        Befehl = $b; BefehlRoh = $roh; Lesart = $lesart; LesartUnklar = $false; LesartAndere = $null; Verschachtelt = $verschachtelt; VerschachteltOrt = $null
        Ziel = $null; ZielName = ''; ZielEndung = ''; ZielExistiert = $false; ZielGerootet = $false
        ZielLesbar = $false; ZielNetzwerk = $false; ZielNichtPruefbar = $false; ZielNurOnline = $false; ZielGrund = $null
        ZielMehrdeutig = $false; Mehrdeutig = [System.Collections.Generic.List[string]]::new()
        MehrdeutigExakt = [System.Collections.Generic.List[string]]::new(); MehrdeutigGrund = $null
        ZielIstPE = $false; ZielIstInterpreter = $false; ZielIstSkriptHost = $false; ZielIstSkript = $false
        ZielBenutzerPfad = $false; ZielWindowsPfad = $false; ZielProgrammPfad = $false; ZielAppDataWurzel = $false
        ZielAnzeige = ''; Unsichtbar = [string[]]@(); UnsichtbarPfad = ''
        Signatur = $null; Tarnung = $false; TarnDateien = [System.Collections.Generic.List[string]]::new()
        Dateien = [System.Collections.Generic.List[string]]::new(); SkriptPfad = $null; SkriptText = $null; SkriptUngelesen = $false
        Url = $null; UrlArt = $null; UrlSchema = $null
        Netzwerk = $false; NetzPfade = [System.Collections.Generic.List[string]]::new(); NetzGrund = $null
        NichtGeprueft = [System.Collections.Generic.List[string]]::new(); NichtGeprueftGrund = $null
        Punkte = 0; Indikatoren = [string[]]@(); Beschreibung = ''; Loader = $false; Nachahmung = $false
    }
    $z.Befehle[$schl] = $info
    if ([string]::IsNullOrWhiteSpace($b)) { return $info }
    $mu = Get-PersistenzMuster
    $oi = $script:PersistenzOI
    $ziel = $null
    if (-not [string]::IsNullOrEmpty($Datei)) {
        $ziel = $Datei
    } else {
        $kopf = $b.Trim([char[]]@([char]32, [char]9))
        if ($kopf.StartsWith('"', [System.StringComparison]::Ordinal)) { $e1 = $kopf.IndexOf([char]'"', 1); if ($e1 -gt 1) { $kopf = $kopf.Substring(1, $e1 - 1) } }
        $ua = Get-PersistenzUrlArt $kopf
        if ($null -ne $ua.Art) {
            $info.Url = $kopf; $info.UrlArt = $ua.Art; $info.UrlSchema = $ua.Schema
            if ([string]::Equals($ua.Art, 'Datei', [System.StringComparison]::Ordinal)) {
                $ziel = $ua.Pfad
                if (-not $ziel) { $info.NichtGeprueft.Add($kopf); $info.NichtGeprueftGrund = $script:WaechterNichtPruefbarGrund + ' (file:-Adresse nicht eindeutig)' }
            } elseif ([string]::Equals($ua.Art, 'Protokoll', [System.StringComparison]::Ordinal)) {
                $h = Get-PersistenzProtokollBefehl $ua.Schema
                if ($null -ne $h) {
                    $hi = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl ([string]$h.Wert) -OhneSkriptInhalt -Ersetzen (Get-PersistenzErsetzModus $h.Art)
                    $ziel = $hi.Ziel
                }
            }
        } else {
            try { $ziel = Get-WaechterPfadAusBefehl -Befehl $b }
            catch { $ziel = $null; Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Befehl auswerten' -Element ('Befehl ' + (Get-WaechterKurztext $b 120)) -Fehler $_ }
        }
    }
    $windowsWurzel = $false
    if ($ziel) {
        $info.Ziel = $ziel
        $info.ZielAnzeige = (Get-PersistenzUnsichtbar $ziel).Anzeige
        try { $info.ZielName = [System.IO.Path]::GetFileName($ziel).ToLowerInvariant(); $info.ZielEndung = [System.IO.Path]::GetExtension($ziel).ToLowerInvariant() } catch { }
        $info.ZielGerootet = ($ziel -match '^(?:[a-zA-Z]:\\|\\\\)')
        $zg = Get-PersistenzZugriff -Kontext $Kontext -Pfad $ziel
        $info.ZielLesbar = $zg.Datei
        $info.ZielExistiert = ($zg.Datei -or ($zg.NurOnline -and $zg.Existiert))
        $info.ZielNetzwerk = $zg.Netzwerk
        $info.ZielNichtPruefbar = $zg.NichtPruefbar
        $info.ZielNurOnline = $zg.NurOnline
        if ($zg.Netzwerk -or $zg.NichtPruefbar -or $zg.NurOnline) { $info.ZielGrund = $zg.Grund }
        if ($zg.Mehrdeutig) {
            $info.ZielMehrdeutig = $true; $info.Mehrdeutig.Add([string]$zg.Pfad); $info.MehrdeutigGrund = [string]$zg.Grund
            if ($zg.ExaktPfad) { $info.MehrdeutigExakt.Add([string]$zg.ExaktPfad) }
        }
        $info.ZielIstInterpreter = $script:PersistenzInterpreter.Contains($info.ZielName)
        $info.ZielIstSkriptHost = $script:PersistenzSkriptHosts.Contains($info.ZielName)
        $info.ZielIstSkript = $script:PersistenzSkriptEndungen.Contains($info.ZielEndung)
        $info.ZielBenutzerPfad = Test-WaechterBenutzerPfad $ziel
        $info.ZielAppDataWurzel = Get-PersistenzAppDataWurzel $ziel
        $info.ZielProgrammPfad = Test-PersistenzProgrammOrdner $ziel
        $windowsWurzel = Get-PersistenzWindowsWurzel $ziel
        $info.ZielWindowsPfad = (((Test-WaechterSystemPfad $ziel) -and -not $info.ZielProgrammPfad) -or ($windowsWurzel -and $script:PersistenzWindowsWurzelNamen.Contains($info.ZielName)))
        if ($zg.Netzwerk) { $info.ZielWindowsPfad = $false; $info.ZielProgrammPfad = $false; $windowsWurzel = $false }
        if ($info.ZielGerootet -and -not $info.ZielWindowsPfad -and -not $windowsWurzel -and $script:PersistenzSystemNamen.Contains($info.ZielName)) { $info.Nachahmung = $true }
        if ($mu.Nachahmung.IsMatch($info.ZielName)) { $info.Nachahmung = $true }
        if ($zg.Netzwerk) { $info.NetzPfade.Add($ziel); $info.NetzGrund = $zg.Grund }
    }
    $menge = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $nachbar = $null
    if ($info.ZielMehrdeutig) {
        $kern = Get-PersistenzPfadRand ([string]$info.Ziel)
        if ($kern.StartsWith('\\?\', [System.StringComparison]::Ordinal) -or $kern.StartsWith('\??\', [System.StringComparison]::Ordinal)) { $kern = $kern.Substring(4) }
        $kern = Get-PersistenzOhneMehrdeutigEnde $kern
        if ($kern) { try { $nachbar = ConvertTo-WaechterNormPfad $kern -OhneUmgebung } catch { $nachbar = $kern } }
    }
    if ([string]::IsNullOrEmpty($Datei)) {
        foreach ($d in (Get-WaechterPfadeAusBefehl -Befehl $b)) {
            if ($nachbar -and [string]::Equals($d, $nachbar, $oi)) { continue }
            if ($menge.Add($d)) { $info.Dateien.Add($d) }
        }
    }
    if ($info.Ziel -and $info.ZielGerootet -and $menge.Add($info.Ziel)) { $info.Dateien.Add($info.Ziel) }
    $starter = ($info.ZielIstInterpreter -or $info.ZielIstSkriptHost -or $script:PersistenzLadeHosts.Contains($info.ZielName))
    $netzMenge = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($p in $info.NetzPfade) { [void]$netzMenge.Add($p) }
    foreach ($d in $info.Dateien) {
        if ($info.Ziel -and [string]::Equals($d, [string]$info.Ziel, $oi)) { continue }
        $dz = Get-PersistenzZugriff -Kontext $Kontext -Pfad $d
        if (-not ($dz.Netzwerk -or $dz.NichtPruefbar -or $dz.NurOnline)) { continue }
        $startDatei = Get-PersistenzIstStartDatei $d
        if (-not $startDatei -and $dz.Mehrdeutig) { $startDatei = Get-PersistenzIstStartDatei (Get-PersistenzOhneMehrdeutigEnde $d) }
        if (-not ($starter -or $startDatei)) { continue }
        if ($dz.Netzwerk) {
            if ($netzMenge.Add($d)) { $info.NetzPfade.Add($d) }
            if (-not $info.NetzGrund) { $info.NetzGrund = $dz.Grund }
        } else {
            if ($info.NichtGeprueft.Count -lt 5) { $info.NichtGeprueft.Add($d); if (-not $info.NichtGeprueftGrund) { $info.NichtGeprueftGrund = $dz.Grund } }
            if ($dz.Mehrdeutig -and -not $info.Mehrdeutig.Contains([string]$dz.Pfad) -and $info.Mehrdeutig.Count -lt 5) {
                $info.Mehrdeutig.Add([string]$dz.Pfad); if (-not $info.MehrdeutigGrund) { $info.MehrdeutigGrund = [string]$dz.Grund }
                if ($dz.ExaktPfad) { $info.MehrdeutigExakt.Add([string]$dz.ExaktPfad) }
            }
        }
    }
    if ($starter -or $script:PersistenzWebStarter.Contains($info.ZielName)) {
        foreach ($t in (Get-PersistenzNetzTokens -Text $b -MitWeb:($script:PersistenzWebStarter.Contains($info.ZielName)))) {
            $n = $t; try { $n = ConvertTo-WaechterNormPfad $t -OhneUmgebung } catch { $n = $t }
            if (-not $n) { $n = $t }
            $bekannt = ($netzMenge.Contains($n) -or $netzMenge.Contains($t))
            [void]$netzMenge.Add($n); [void]$netzMenge.Add($t)
            if (-not $bekannt) { $info.NetzPfade.Add($t) }
            if (-not $info.NetzGrund) { $info.NetzGrund = $script:WaechterNetzwerkPfadGrund }
        }
    }
    if ($null -ne $info.UrlArt -and [string]::Equals($info.UrlArt, 'Netz', [System.StringComparison]::Ordinal)) {
        if ($netzMenge.Add($info.Url)) { $info.NetzPfade.Add($info.Url) }
        if (-not $info.NetzGrund) { $info.NetzGrund = $script:WaechterNetzwerkPfadGrund }
    }
    $info.Netzwerk = ($info.NetzPfade.Count -gt 0)
    $prog = $b.TrimStart([char[]]@([char]32, [char]9))
    if ($prog.StartsWith('"', [System.StringComparison]::Ordinal)) {
        $ende = $prog.IndexOf([char]'"', 1)
        if ($ende -gt 0) { $prog = $prog.Substring(1, $ende - 1) } else { $prog = $prog.Substring(1) }
    } else { $leer = $prog.IndexOf([char]' '); if ($leer -gt 0) { $prog = $prog.Substring(0, $leer) } }
    $pruefen = [System.Collections.Generic.List[string]]::new()
    $pruefen.Add($prog)
    if ($info.Ziel) { $pruefen.Add([string]$info.Ziel) }
    foreach ($d in $info.Dateien) { $pruefen.Add($d) }
    foreach ($p in $pruefen) {
        if ((Get-PersistenzUnsichtbar (Get-PersistenzPfadRest $p)).Codes.Count -eq 0) { continue }
        $u = Get-PersistenzUnsichtbar $p
        $info.Unsichtbar = $u.Codes; $info.UnsichtbarPfad = $u.Anzeige
        $info.ZielWindowsPfad = $false; $info.ZielProgrammPfad = $false
        if ($info.Ziel) {
            $nameOhne = ''
            try { $nameOhne = [System.IO.Path]::GetFileName((Get-PersistenzUnsichtbar $info.Ziel).Bereinigt) } catch { $nameOhne = '' }
            if ($script:PersistenzSystemNamen.Contains($nameOhne) -or $script:PersistenzWindowsWurzelNamen.Contains($nameOhne) -or $mu.Nachahmung.IsMatch($nameOhne)) { $info.Nachahmung = $true }
        }
        break
    }
    $ladeHost = $script:PersistenzLadeHosts.Contains($info.ZielName)
    foreach ($d in $info.Dateien) {
        $endung = ''
        try { $endung = [System.IO.Path]::GetExtension($d).ToLowerInvariant() } catch { continue }
        if ($script:PersistenzPeEndungen.Contains($endung)) { continue }
        if (Test-WaechterAusgeschlossen -Pfad $d) { continue }
        $dz = Get-PersistenzZugriff -Kontext $Kontext -Pfad $d
        if (-not $dz.Datei) { continue }
        $pe = Get-WaechterPEInfo -Pfad $dz.Normiert
        if ($pe.NichtGeprueft) { continue }
        if ($pe.IstPE -or ($ladeHost -and $pe.HatMZ)) { $info.Tarnung = $true; $info.TarnDateien.Add($d) }
        elseif ($ladeHost -and -not $script:PersistenzSkriptEndungen.Contains($endung) -and -not [string]::Equals($endung, '.sct', $oi)) { $info.Tarnung = $true; $info.TarnDateien.Add($d) }
    }
    if (-not $OhneSkriptInhalt) {
        $skript = $null
        if ($info.ZielIstSkript -and $info.ZielLesbar) { $skript = $info.Ziel }
        else {
            foreach ($d in $info.Dateien) {
                $e = ''
                try { $e = [System.IO.Path]::GetExtension($d).ToLowerInvariant() } catch { }
                if ($script:PersistenzSkriptEndungen.Contains($e)) { $skript = $d; break }
            }
        }
        if ($skript) {
            $info.SkriptPfad = $skript; $info.SkriptText = Get-PersistenzSkriptText -Kontext $Kontext -Pfad $skript
            if ($null -eq $info.SkriptText) { $info.SkriptUngelesen = [bool](Get-PersistenzZugriff -Kontext $Kontext -Pfad $skript).Datei }
        }
    }
    $text = $b
    if ($info.SkriptText) { $text = $text + "`n" + $info.SkriptText }
    $enc = Get-PersistenzEncText -Text $b
    if ($enc) { $text = $text + "`n" + $enc }
    $bw = Test-WaechterBefehl -Text $text
    $info.Punkte = [int]$bw.Punkte
    $info.Indikatoren = [string[]]$bw.Indikatoren
    $info.Beschreibung = [string]$bw.Beschreibung
    if ($info.Tarnung -and [Array]::IndexOf([string[]]$bw.Indikatoren, 'dll-tarnung') -ge 0) {
        $restInd = [System.Collections.Generic.List[string]]::new()
        $restText = [System.Collections.Generic.List[string]]::new()
        $abzug = 0
        foreach ($tr in $bw.Treffer) {
            if ([string]::Equals([string]$tr.Name, 'dll-tarnung', [System.StringComparison]::Ordinal)) { $abzug += [int]$tr.Gewicht; continue }
            $restInd.Add([string]$tr.Name); $restText.Add([string]$tr.Beschreibung)
        }
        $info.Punkte = [Math]::Max(0, [int]$bw.Punkte - $abzug)
        $info.Indikatoren = [string[]]$restInd.ToArray()
        $info.Beschreibung = ($restText -join ', ')
    }
    $info.Loader = Get-PersistenzLoaderTreffer $bw.Indikatoren
    if ($info.Unsichtbar.Count -gt 0) {
        $info.Punkte += 50
        $info.Indikatoren = [string[]](@($info.Indikatoren) + 'unsichtbare-zeichen-pfad')
        $t = 'Pfad mit unsichtbaren Zeichen (' + ($info.Unsichtbar -join ', ') + ') "' + $info.UnsichtbarPfad + '": Er sieht aus wie ein bekannter Ordner (z.B. C:\Windows), fuehrt aber woanders hin - eine typische Tarnung von Schadsoftware'
        if ($info.Beschreibung) { $info.Beschreibung = $t + '; ' + $info.Beschreibung } else { $info.Beschreibung = $t }
    }
    if ($info.Verschachtelt) {
        $vOrt = 'Ladepfad'
        if (-not $DurchCmd) {
            $imSystem = ([string]::Equals($modus, 'K', $ord) -or [string]::Equals($modus, 'E', $ord))
            try { $vOrt = Get-PersistenzVerschachteltOrt -Info $info -Starter:($starter -or $info.ZielIstSkript) -MitSystemkonto:$imSystem }
            catch { $vOrt = 'Ziel'; Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Befehl auswerten' -Element ('Befehl ' + (Get-WaechterKurztext $b 120)) -Fehler $_ }
        }
        $info.VerschachteltOrt = $vOrt
        if (-not [string]::Equals($vOrt, 'Argument', [System.StringComparison]::Ordinal)) { $info.Punkte += 10 }
        $info.Indikatoren = [string[]](@($info.Indikatoren) + 'verschachtelte-variable')
        if (-not [string]::Equals($vOrt, 'Argument', [System.StringComparison]::Ordinal)) {
            $t = 'Verschachtelte Umgebungsvariable: Windows ersetzt Variablen nur einmal und startet "' + (Get-WaechterKurztext $b 200) + '" - die Variable darin gehoert woertlich zum Pfad. So kann ein Eintrag wie ein bekannter Ordner aussehen, aber eine andere Datei starten'
            if ($info.Beschreibung) { $info.Beschreibung = $t + '; ' + $info.Beschreibung } else { $info.Beschreibung = $t }
        }
    }
    if ($null -ne $info.UrlArt -and ([string]::Equals($info.UrlArt, 'Suche', [System.StringComparison]::Ordinal) -or [string]::Equals($info.UrlArt, 'Gefahr', [System.StringComparison]::Ordinal))) {
        $info.Punkte += 50
        if ([string]::Equals($info.UrlArt, 'Suche', [System.StringComparison]::Ordinal)) {
            $info.Indikatoren = [string[]](@($info.Indikatoren) + 'suche-protokoll')
            $t = 'Oeffnet eine Windows-Suche (' + $info.UrlSchema + ':). Damit lassen sich Dateien von fremden Rechnern so anzeigen, als laegen sie auf diesem PC - ein bekannter Trick, um Schadprogramme unterzuschieben'
        } else {
            $info.Indikatoren = [string[]](@($info.Indikatoren) + 'gefaehrliches-protokoll')
            $t = 'Oeffnet die Adresse "' + $info.UrlSchema + ':". Darueber lassen sich Programme, Skripte oder Dokumente aus dem Netz starten'
        }
        if ($info.Beschreibung) { $info.Beschreibung = $t + '; ' + $info.Beschreibung } else { $info.Beschreibung = $t }
    }
    if ($info.Netzwerk) {
        $info.Punkte += 50
        $info.Indikatoren = [string[]](@($info.Indikatoren) + 'startet-aus-netz')
        $t = Get-PersistenzNetzText ([string[]]$info.NetzPfade.ToArray())
        if ($info.Beschreibung) { $info.Beschreibung = $t + '; ' + $info.Beschreibung } else { $info.Beschreibung = $t }
    }
    if ($info.Mehrdeutig.Count -gt 0) {
        $doppelt = $false
        if ($info.Unsichtbar.Count -gt 0) {
            $doppelt = $true
            foreach ($code in $info.Unsichtbar) { if (-not ([string]::Equals([string]$code, 'U+00A0', [System.StringComparison]::Ordinal) -or [string]::Equals([string]$code, 'U+0085', [System.StringComparison]::Ordinal))) { $doppelt = $false; break } }
            if ($doppelt) {
                foreach ($mp in $info.Mehrdeutig) { $c = 0; if ($mp.Length -gt 0) { $c = [int]$mp[$mp.Length - 1] }; if (-not ($c -eq 0xA0 -or $c -eq 0x85)) { $doppelt = $false; break } }
            }
        }
        if (-not $doppelt) { $info.Punkte += 50 }
        $info.Indikatoren = [string[]](@($info.Indikatoren) + 'mehrdeutiger-name')
        $was = 'Eine gestartete Datei'; if ($info.ZielMehrdeutig) { $was = 'Das gestartete Programm bzw. Skript' }
        $t = Get-PersistenzMehrdeutigText -Pfad $info.Mehrdeutig[0] -Grund $info.MehrdeutigGrund -Was $was
        if ($info.Beschreibung) { $info.Beschreibung = $t + '; ' + $info.Beschreibung } else { $info.Beschreibung = $t }
    }
    $sigPfad = $null
    if ($info.ZielLesbar -and -not $info.ZielIstInterpreter -and -not $info.ZielWindowsPfad -and -not $info.ZielIstSkript) { $sigPfad = $info.Ziel }
    elseif ($info.ZielIstInterpreter) {
        foreach ($d in $info.Dateien) {
            if (-not [string]::Equals($d, [string]$info.Ziel, $oi) -and $d -match '(?i)\.(?:dll|ocx|cpl|exe|scr)$' -and -not ((Test-WaechterSystemPfad $d) -and -not (Test-PersistenzProgrammOrdner $d))) {
                if ((Get-PersistenzZugriff -Kontext $Kontext -Pfad $d).Datei) { $sigPfad = $d; break }
            }
        }
    }
    if ($sigPfad -and -not (Test-WaechterAusgeschlossen -Pfad $sigPfad)) {
        $pf = Test-PersistenzProgrammOrdner $sigPfad
        if (-not $pf -or $SignaturImmer -or $info.Punkte -ge 10) {
            try { $info.Signatur = Get-WaechterSignatur -Pfad $sigPfad }
            catch { $info.Signatur = $null; Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Signatur pruefen' -Element ('Datei ' + $sigPfad) -Fehler $_ }
        }
    }
    if ($null -ne $info.Signatur) { $info.ZielIstPE = Get-PersistenzSignaturIstPE $info.Signatur }
    return $info
}

function Get-PersistenzBefehlInfoLesarten {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][AllowEmptyString()][string]$Befehl,
          [switch]$SignaturImmer, [switch]$OhneSkriptInhalt,
          [ValidateSet('Nein', 'Ja', 'Unklar', 'Ersetzt', 'System', 'UnklarSystem', 'JaSystemkonto')][string]$Ersetzen = 'Nein', [switch]$DurchCmd)
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $ord = [System.StringComparison]::Ordinal
    $b = [string]$Befehl
    $liste = [System.Collections.Generic.List[object]]::new()
    $p = @{ Kontext = $Kontext; Befehl = $b; SignaturImmer = $SignaturImmer; OhneSkriptInhalt = $OhneSkriptInhalt; DurchCmd = $DurchCmd }
    $system = ([string]::Equals($Ersetzen, 'System', $oi) -or [string]::Equals($Ersetzen, 'UnklarSystem', $oi))
    $arten = [string[]]@($Ersetzen)
    if ([string]::Equals($Ersetzen, 'Unklar', $oi)) { $arten = [string[]]@('Ja', 'Nein') }
    elseif ([string]::Equals($Ersetzen, 'System', $oi)) { $arten = [string[]]@('JaSystemkonto', 'Ja') }
    elseif ([string]::Equals($Ersetzen, 'UnklarSystem', $oi)) { $arten = [string[]]@('JaSystemkonto', 'Ja', 'Nein') }
    if ($arten.Count -gt 1) {
        $aendert = [bool](Expand-WaechterUmgebung -Text $b).Geaendert
        if (-not $aendert -and $system) { $aendert = [bool](Expand-WaechterUmgebung -Text $b -Systemkonto).Geaendert }
        if (-not $aendert) { $arten = [string[]]@('Nein') }
    }
    $texte = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    $herkunft = [System.Collections.Generic.List[string]]::new()
    foreach ($a in $arten) {
        $i = Get-PersistenzBefehlInfo @p -Ersetzen $a
        if (-not $texte.Add([string]$i.Befehl)) { continue }
        $liste.Add($i); $herkunft.Add($a)
    }
    if ($liste.Count -lt 2) { return , $liste }
    $kopien = [System.Collections.Generic.List[object]]::new()
    for ($n = 0; $n -lt $liste.Count; $n++) {
        $andere = [System.Collections.Generic.List[string]]::new()
        for ($m = 0; $m -lt $liste.Count; $m++) { if ($m -ne $n) { $andere.Add([string]$liste[$m].Befehl) } }
        $k = $liste[$n].PSObject.Copy()
        $k.LesartUnklar = $true; $k.LesartAndere = ($andere -join ' | ')
        if ($system -and [string]::Equals($herkunft[$n], 'Ja', $ord)) { $k.Lesart = 'Prozess' }
        $kopien.Add($k)
    }
    return , $kopien
}

function Get-PersistenzSignaturIstPE {
    param([AllowNull()][psobject]$Signatur)
    if ($null -eq $Signatur) { return $false }
    $s = [string]$Signatur.Status
    $o = [System.StringComparison]::Ordinal
    if ($Signatur.NichtGeprueft -eq $true) { return $false }
    return -not ([string]::Equals($s, 'KeinPE', $o) -or [string]::Equals($s, 'NichtGefunden', $o) -or [string]::Equals($s, 'NichtGeprueft', $o))
}

function Get-PersistenzUnsigniert {
    param([AllowNull()][psobject]$Signatur)
    if ($null -eq $Signatur -or $Signatur.IstGueltig) { return $false }
    return (Get-PersistenzSignaturIstPE $Signatur)
}

function Get-PersistenzHerstellerSkripte {
    param([Parameter(Mandatory = $true)][psobject]$Info)
    $leer = [string[]]@()
    if ([int]$Info.Punkte -lt 10 -or -not $Info.ZielIstInterpreter -or -not ($Info.ZielWindowsPfad -or $Info.ZielProgrammPfad)) { return $leer }
    if ([string]::IsNullOrEmpty([string]$Info.SkriptPfad) -or $Info.SkriptUngelesen -eq $true) { return $leer }
    if ($Info.Tarnung -or $Info.Netzwerk -or $Info.Verschachtelt -or $Info.Nachahmung -or $Info.Loader) { return $leer }
    if ($Info.ZielNetzwerk -or $Info.ZielNichtPruefbar -or $Info.ZielNurOnline -or $Info.ZielMehrdeutig) { return $leer }
    if ($Info.Unsichtbar.Count -gt 0 -or $Info.Mehrdeutig.Count -gt 0 -or $Info.NichtGeprueft.Count -gt 0) { return $leer }
    $merkmale = @($Info.Indikatoren)
    if ($merkmale.Count -eq 0) { return $leer }
    foreach ($m in $merkmale) { if (-not $script:PersistenzSchwacheOptionen.Contains([string]$m)) { return $leer } }
    $skripte = [System.Collections.Generic.List[string]]::new()
    foreach ($d in $Info.Dateien) {
        if ($Info.Ziel -and [string]::Equals([string]$d, [string]$Info.Ziel, $script:PersistenzOI)) { continue }
        $n = $null
        try { $n = ConvertTo-WaechterNormPfad ([string]$d) -OhneUmgebung } catch { return $leer }
        if ([string]::IsNullOrEmpty($n)) { return $leer }
        $e = ''
        try { $e = [System.IO.Path]::GetExtension($n).ToLowerInvariant() } catch { return $leer }
        if (-not $script:PersistenzSkriptEndungen.Contains($e)) { return $leer }
        if (-not (Test-PersistenzProgrammOrdner $n) -or (Test-WaechterBenutzerPfad $n)) { return $leer }
        if (-not ([string]::Equals([string]$d, [string]$Info.SkriptPfad, $script:PersistenzOI) -or [string]::Equals($n, [string]$Info.SkriptPfad, $script:PersistenzOI))) { return $leer }
        $skripte.Add($n)
    }
    if ($skripte.Count -ne 1) { return $leer }
    return [string[]]$skripte.ToArray()
}

function Get-PersistenzAutostartUrteil {
    param([Parameter(Mandatory = $true)][psobject]$Info, [switch]$Deaktiviert, [switch]$Versteckt, [string]$MindestBasis = 'Info', [int]$ExtraPunkte = 0)
    $gruende = [System.Collections.Generic.List[string]]::new()
    $ind = [System.Collections.Generic.List[string]]::new()
    foreach ($i in $Info.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
    $basis = $MindestBasis; $zu = 0; $ab = 0; $kritischOk = $false
    $p = [int]$Info.Punkte + $ExtraPunkte
    $sig = $Info.Signatur
    $zielText = [string]$Info.ZielAnzeige; if (-not $zielText) { $zielText = [string]$Info.Ziel }
    if ($Info.Tarnung) {
        $basis = 'Kritisch'; $kritischOk = $true; $ind.Add('getarnte-programmdatei')
        $gruende.Add('Ein gestartetes Programm ist als harmlose Datei getarnt (Programmcode mit falscher Endung): ' + ($Info.TarnDateien -join ', ') + '.')
    }
    $hersteller = [string[]]@()
    if ($p -ge 10 -and $ExtraPunkte -eq 0) { $hersteller = @(Get-PersistenzHerstellerSkripte -Info $Info) }
    if ($p -ge 10) {
        if ($hersteller.Count -eq 0) {
            $basis = Get-WaechterMaxSchwere @($basis, 'Mittel')
            if ($p -ge 25) { $zu++ }
        }
        if ($Info.Beschreibung) { $gruende.Add('Der Befehl ist auffaellig: ' + $Info.Beschreibung + '.') }
        if ($hersteller.Count -gt 0) {
            $ind.Add('skript-programmordner')
            $gruende.Add('Das Skript liegt im Programme-Ordner, den nur Programme mit Adminrechten aendern koennen: ' + ($hersteller -join ', ') + '. Solche Startoptionen nutzen auch viele Hersteller fuer ihre eigenen Skripte. Wenn du das Programm kennst, ist der Eintrag vermutlich in Ordnung.')
        }
    }
    $netz = ($Info.Netzwerk -eq $true)
    if ($netz) { $basis = Get-WaechterMaxSchwere @($basis, 'Hoch') }
    $offen = ($Info.ZielNichtPruefbar -eq $true -or $Info.ZielNurOnline -eq $true)
    $mehrdeutig = ($null -ne $Info.Mehrdeutig -and $Info.Mehrdeutig.Count -gt 0)
    if ($mehrdeutig) { $basis = Get-WaechterMaxSchwere @($basis, 'Hoch') }
    if (-not $netz -and ($offen -or ($null -ne $Info.NichtGeprueft -and $Info.NichtGeprueft.Count -gt 0))) {
        $basis = Get-WaechterMaxSchwere @($basis, 'Hoch'); $ind.Add('nicht-auswertbar')
        $grund = [string]$Info.ZielGrund; $was = $zielText
        if (-not $offen) { $grund = [string]$Info.NichtGeprueftGrund; $was = ($Info.NichtGeprueft -join ', ') }
        if (-not $grund) { $grund = $script:WaechterNichtPruefbarGrund }
        $erklaert = $false
        if ($offen) { $erklaert = ($Info.ZielMehrdeutig -eq $true) }
        elseif ($mehrdeutig) {
            $erklaert = $true
            foreach ($x in $Info.NichtGeprueft) {
                if (-not ($Info.Mehrdeutig.Contains([string]$x) -or $Info.Mehrdeutig.Contains((Get-PersistenzPfadRand ([string]$x))))) { $erklaert = $false; break }
            }
        }
        if (-not $erklaert) { $gruende.Add('Das gestartete Programm bzw. Skript konnte nicht geprueft werden (' + $grund + '): ' + $was + '. Der Waechter oeffnet es deshalb nicht - bitte selbst nachsehen, was dort liegt.') }
    }
    $verschachtelt = ($Info.Verschachtelt -eq $true)
    $vBoden = Get-PersistenzVerschachteltBoden $Info.VerschachteltOrt
    if ($verschachtelt) {
        $basis = Get-WaechterMaxSchwere @($basis, $vBoden)
        if ([string]::Equals($vBoden, 'Niedrig', [System.StringComparison]::Ordinal)) { $gruende.Add($script:PersistenzVerschachteltArgText) }
    }
    if ($Info.ZielGerootet -and -not $Info.ZielExistiert -and -not $Info.ZielNetzwerk -and -not $offen -and -not $netz -and $p -lt 10 -and -not $Info.Tarnung) {
        $basis = Get-WaechterMaxSchwere @($basis, 'Niedrig'); $ind.Add('ziel-fehlt')
        $gruende.Add('Das gestartete Programm existiert nicht mehr (verwaister Eintrag): ' + $zielText + '.')
    }
    if ($Info.Unsichtbar.Count -gt 0) { $basis = Get-WaechterMaxSchwere @($basis, 'Hoch') }
    if ($null -ne $sig -and [string]::Equals([string]$sig.Status, 'Manipuliert', [System.StringComparison]::Ordinal)) {
        $basis = Get-WaechterMaxSchwere @($basis, 'Hoch'); $ind.Add('signatur-manipuliert')
        $gruende.Add('Die digitale Signatur des Programms ist beschaedigt: Die Datei wurde nach dem Signieren veraendert.')
    }
    $unsigniert = Get-PersistenzUnsigniert $sig
    $benutzer = ($Info.ZielBenutzerPfad -and $Info.ZielExistiert -and -not $Info.ZielIstInterpreter)
    if ($benutzer -and ($unsigniert -or $Info.ZielIstSkript)) {
        $b2 = 'Niedrig'
        if ($Info.ZielAppDataWurzel -or $Info.ZielIstSkript) { $b2 = 'Mittel' }
        if ($p -ge 10) { $b2 = Step-WaechterSchwere -Schwere $b2 -Stufen 1 }
        $basis = Get-WaechterMaxSchwere @($basis, $b2)
        if ($Info.ZielIstSkript) { $ind.Add('skript-benutzerpfad'); $gruende.Add('Es startet ein Skript aus einem Benutzerordner: ' + $zielText + '.') }
        else { $ind.Add('unsigniert-benutzerpfad'); $gruende.Add('Das Programm liegt in einem Benutzerordner und ist nicht digital signiert: ' + $zielText + '.') }
        if ($Info.ZielAppDataWurzel) { $ind.Add('appdata-wurzel'); $gruende.Add('Es liegt direkt im AppData- bzw. Temp-Ordner (typischer Ablageort von Schadsoftware).') }
    }
    if ($Info.Nachahmung -and ($unsigniert -or $benutzer -or -not $Info.ZielExistiert -or $Info.Unsichtbar.Count -gt 0)) {
        $basis = Get-WaechterMaxSchwere @($basis, 'Hoch'); $ind.Add('nachahmung')
        $gruende.Add('Der Programmname ahmt eine Windows-Systemdatei nach, liegt aber nicht im Windows-Ordner: ' + $zielText + '.')
    }
    if ([string]::Equals([string]$basis, 'Info', [System.StringComparison]::Ordinal) -and $p -lt 10) { return $null }
    if ($null -ne $sig -and $sig.IstGueltig -and $sig.IstBekannt -and $p -lt 25 -and -not $Info.Tarnung) {
        $ab++; $gruende.Add('Das Programm ist gueltig signiert von ' + (Get-WaechterSigniererName $sig.Signierer) + '.')
    }
    if ($Deaktiviert) { $ab++; $gruende.Add('Der Eintrag ist im Task-Manager deaktiviert und startet derzeit nicht.') }
    if ($Versteckt) { $zu++ }
    $schwere = Get-PersistenzSchwere -Basis $basis -Punkte $p -Zuschlaege $zu -Abschlaege $ab -KritischErlaubt:$kritischOk -Loader:([bool]$Info.Loader)
    if (($netz -or $offen -or $mehrdeutig) -and (Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Hoch')) { $schwere = 'Hoch' }
    if ($verschachtelt -and (Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang $vBoden)) { $schwere = $vBoden }
    return [pscustomobject]@{ Schwere = $schwere; Gruende = $gruende; Indikatoren = [string[]]$ind.ToArray(); Punkte = $p }
}

function Get-PersistenzGuidGefaelscht {
    param([AllowNull()][string]$Guid)
    if ([string]::IsNullOrEmpty($Guid)) { return $false }
    $h = ($Guid -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
    if ($h.Length -ne 32) { return $false }
    $folge = '0123456789ABCDEF'
    $treffer = 0; $lauf = 1
    for ($i = 1; $i -lt $h.Length; $i++) {
        $a = $folge.IndexOf($h[$i - 1]); $b = $folge.IndexOf($h[$i])
        if ($b -eq ($a + 1) -or ($a -eq 9 -and $b -eq 0)) { $lauf++ } else { if ($lauf -ge 4) { $treffer++ }; $lauf = 1 }
    }
    if ($lauf -ge 4) { $treffer++ }
    if ($h -match 'A1B2C3D4|E5F6A7B8') { $treffer++ }
    if ($h -match '(.)\1{7}') { $treffer++ }
    return ($treffer -ge 2)
}

function Get-PersistenzDaten {
    param([AllowNull()][psobject]$Info, [AllowNull()][string]$Wert, [hashtable]$Zusatz, [switch]$MitWertHash)
    $d = @{}
    if ($null -ne $Info) {
        if ($Info.Ziel) { $d.Ziel = [string]$Info.Ziel; $d.ZielExistiert = [bool]$Info.ZielExistiert }
        if ($null -ne $Info.Signatur) {
            $d.SignaturStatus = [string]$Info.Signatur.Status
            if ($Info.Signatur.Signierer) { $d.Signierer = [string]$Info.Signatur.Signierer }
        }
        if ($Info.Netzwerk -eq $true) {
            $d.NetzPfade = [string[]]$Info.NetzPfade.ToArray()
            $g = [string]$Info.NetzGrund; if (-not $g) { $g = $script:WaechterNetzwerkPfadGrund }
            $d.NichtGeprueft = $g
        } elseif ($Info.ZielGrund) { $d.NichtGeprueft = [string]$Info.ZielGrund }
        elseif ($null -ne $Info.NichtGeprueft -and $Info.NichtGeprueft.Count -gt 0) { $d.NichtGeprueft = [string]$Info.NichtGeprueftGrund }
        if ($null -ne $Info.Mehrdeutig -and $Info.Mehrdeutig.Count -gt 0) {
            $d.MehrdeutigePfade = [string[]]$Info.Mehrdeutig.ToArray()
            if (-not $d.ContainsKey('NichtGeprueft') -and $Info.MehrdeutigGrund) { $d.NichtGeprueft = [string]$Info.MehrdeutigGrund }
            if ($null -ne $Info.MehrdeutigExakt -and $Info.MehrdeutigExakt.Count -gt 0) {
                $d.ExaktPfad = [string]$Info.MehrdeutigExakt[0]
                if ($Info.MehrdeutigExakt.Count -gt 1) { $d.ExaktPfade = [string[]]$Info.MehrdeutigExakt.ToArray() }
            }
        }
        if ($Info.Url) { $d.Adresse = [string]$Info.Url }
        if ($null -ne $Info.BefehlRoh -and -not [string]::Equals([string]$Info.Befehl, [string]$Info.BefehlRoh, [System.StringComparison]::Ordinal)) { $d.BefehlErsetzt = [string]$Info.Befehl }
        if ($Info.LesartUnklar -eq $true) { $d.Lesart = [string]$Info.Lesart; $d.LesartAndere = [string]$Info.LesartAndere }
        if ($Info.Verschachtelt -eq $true) { $vo = [string]$Info.VerschachteltOrt; if (-not $vo) { $vo = 'Ziel' }; $d.VerschachteltOrt = $vo }
    }
    if ($MitWertHash) { $d.WertHash = Get-WaechterHash -Text ([string]$Wert) }
    if ($null -ne $Zusatz) { foreach ($k in $Zusatz.Keys) { if ($null -ne $Zusatz[$k]) { $d[$k] = $Zusatz[$k] } } }
    return $d
}

function Get-PersistenzDateiDaten {
    param([Parameter(Mandatory = $true)][hashtable]$Daten, [AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $Daten }
    $pr = $null
    try { $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad } catch { $pr = $null }
    $sperre = $script:WaechterNichtPruefbarGrund
    if ($null -ne $pr) { $sperre = Get-WaechterSperrGrund $pr }
    if ($null -ne $sperre) { $Daten.NichtGeprueft = [string]$sperre; return $Daten }
    if (-not $pr.Existiert) { return $Daten }
    try {
        $fi = [System.IO.FileInfo]::new([string]$pr.Normiert)
        if ($fi.Exists) {
            $Daten.Groesse = [long]$fi.Length
            $Daten.Aenderungszeit = Get-WaechterZeitText $fi.LastWriteTime
            $Daten.Erstellzeit = Get-WaechterZeitText $fi.CreationTime
            if (-not (Test-WaechterAusgeschlossen -Pfad $pr.Normiert)) { $h = Get-WaechterDateiHash -Pfad $pr.Normiert; if ($h) { $Daten.DateiHash = $h } }
        }
    } catch {
        Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz Dateiangaben' -Element ('Datei ' + [string]$pr.Normiert) -Fehler $_
    }
    return $Daten
}

function Get-PersistenzEmpfehlung {
    param([string]$Schwere, [AllowNull()][string]$Ort, [AllowNull()][string]$Zusatz)
    $e = Get-WaechterStandardEmpfehlung $Schwere
    if ($Zusatz) { $e = $Zusatz + ' ' + $e }
    $o = [string]$Ort
    $admin = ($o.StartsWith('HKLM:', $script:PersistenzOI) -or $o.StartsWith('WMI:', $script:PersistenzOI) -or
        $o.StartsWith(([Environment]::GetFolderPath('Windows', 'DoNotVerify')).TrimEnd('\') + '\', $script:PersistenzOI) -or (Test-PersistenzProgrammOrdner $o))
    if (-not [string]::Equals($Schwere, 'Info', [System.StringComparison]::Ordinal) -and $admin) { $e += ' Dafuer sind Administratorrechte noetig (Programm als Administrator starten).' }
    return $e
}

function Get-PersistenzNeuerFund {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Kategorie,
          [Parameter(Mandatory = $true)][string]$Schwere, [Parameter(Mandatory = $true)][string]$Titel,
          [Parameter(Mandatory = $true)][string]$Beschreibung, [Parameter(Mandatory = $true)][string]$Ort,
          [AllowNull()][AllowEmptyString()][string]$Name = '', [AllowNull()][AllowEmptyString()][string]$Wert = '',
          [AllowNull()][hashtable]$Aktion, [AllowNull()][string[]]$Indikatoren, [int]$Punkte = 0, [AllowNull()][hashtable]$Daten,
          [AllowNull()][string]$Empfehlung, [string[]]$GemeldetRegistry, [string[]]$GemeldetDatei, [string[]]$GemeldetAufgabe,
          [string[]]$GemeldetDienst)
    if ($null -ne $Indikatoren) {
        $boden = $null
        $vInd = ([Array]::IndexOf([string[]]$Indikatoren, 'verschachtelte-variable') -ge 0)
        $vBoden = 'Mittel'; if ($vInd -and $null -ne $Daten) { $vBoden = Get-PersistenzVerschachteltBoden $Daten['VerschachteltOrt'] }
        if ([Array]::IndexOf([string[]]$Indikatoren, 'startet-aus-netz') -ge 0 -or [Array]::IndexOf([string[]]$Indikatoren, 'mehrdeutiger-name') -ge 0) { $boden = 'Hoch' }
        elseif ($vInd) { $boden = $vBoden }
        if ($null -ne $boden -and (Get-WaechterSchwereRang $Schwere) -lt (Get-WaechterSchwereRang $boden)) { $Schwere = $boden }
        if ($vInd -and [string]::Equals($vBoden, 'Niedrig', [System.StringComparison]::Ordinal) -and $Beschreibung.IndexOf($script:PersistenzVerschachteltArgText, [System.StringComparison]::Ordinal) -lt 0) {
            $Beschreibung = $Beschreibung.TrimEnd($script:WaechterAsciiLeerraum) + ' ' + $script:PersistenzVerschachteltArgText
        }
    }
    if ([string]::IsNullOrEmpty($Empfehlung)) { $Empfehlung = Get-PersistenzEmpfehlung -Schwere $Schwere -Ort $Ort }
    $fund = New-WaechterFund -Modul 'Persistenz' -Kategorie $Kategorie -Schwere $Schwere -Titel $Titel -Beschreibung $Beschreibung `
        -Ort $Ort -Name $Name -Wert $Wert -Empfehlung $Empfehlung -Aktion $Aktion -Indikatoren $Indikatoren -Punkte $Punkte -Daten $Daten
    $gs = [string]$fund.Schwere
    foreach ($g in $GemeldetRegistry) { if ($g) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art 'Registry' -Schluessel $g -Schwere $gs) } }
    foreach ($g in $GemeldetDatei) { if ($g) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art 'Datei' -Schluessel $g -Schwere $gs) } }
    foreach ($g in $GemeldetAufgabe) { if ($g) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art 'Aufgabe' -Schluessel $g -Schwere $gs) } }
    foreach ($g in $GemeldetDienst) { if ($g) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art 'Dienst' -Schluessel $g -Schwere $gs) } }
    $z = Get-PersistenzZustand -Kontext $Kontext
    if ($null -ne $Daten -and $null -ne $Daten['NetzPfade']) { foreach ($np in @($Daten['NetzPfade'])) { if ($np) { [void]$z.NetzGemeldet.Add([string]$np) } } }
    if ($null -ne $Daten -and $null -ne $Daten['MehrdeutigePfade']) {
        foreach ($mp in @($Daten['MehrdeutigePfade'])) {
            if (-not $mp) { continue }
            [void]$z.MehrdeutigGemeldet.Add([string]$mp)
            try { [void](Register-WaechterGemeldet -Kontext $Kontext -Art 'Datei' -Schluessel ([string]$mp) -Schwere $gs) }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Gemeldet' -Element ('Datei ' + (ConvertTo-WaechterAnzeigeText ([string]$mp))) -Fehler $_ }
        }
    }
    $z.AnzahlFunde++
    return $fund
}

function Get-PersistenzEintrag {
    param([string]$Quelle, [string]$Ort, [AllowEmptyString()][string]$Name = '', [AllowNull()][string]$Befehl, [string]$Art = '',
          [hashtable]$Extra, [AllowNull()][string]$WertArt)
    if ($null -eq $WertArt) { $WertArt = $Art }
    return [pscustomobject]@{ Quelle = $Quelle; Ort = $Ort; Name = $Name; Befehl = [string]$Befehl; Art = $Art; WertArt = $WertArt; Extra = $Extra }
}

function Get-PersistenzEintragModus {
    param([AllowNull()][psobject]$Eintrag)
    if ($null -eq $Eintrag) { return 'Unklar' }
    $a = [string]$Eintrag.WertArt; if ([string]::IsNullOrEmpty($a)) { $a = [string]$Eintrag.Art }
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    if ([string]::Equals($a, 'ExpandString', $oi) -or [string]::Equals($a, 'Aufgabe', $oi)) { return 'Ja' }
    if ([string]::Equals($a, 'AufgabeSystem', $oi)) { return 'System' }
    if ([string]::Equals($a, 'WmiBefehl', $oi)) { return 'UnklarSystem' }
    if ([string]::Equals($a, 'Dienst', $oi)) { return 'Ersetzt' }
    if ([string]::Equals($a, 'Datei', $oi)) { return 'Nein' }
    return 'Unklar'
}

function New-PersistenzWinlogonEintrag {
    param([Parameter(Mandatory = $true)][ValidateSet('Benutzer', 'System', 'Notify', 'SafeBoot', IgnoreCase = $false)][string]$Art,
          [Parameter(Mandatory = $true)][string]$Ort, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name,
          [AllowNull()][AllowEmptyString()][string]$Befehl, [string]$WertArt = 'String')
    $quelle = 'Winlogon'
    if ([string]::Equals($Art, 'Benutzer', [System.StringComparison]::Ordinal)) { $quelle = 'Winlogon (Benutzer)' }
    elseif ([string]::Equals($Art, 'Notify', [System.StringComparison]::Ordinal)) { $quelle = 'Winlogon-Notify' }
    elseif ([string]::Equals($Art, 'SafeBoot', [System.StringComparison]::Ordinal)) { $quelle = 'Abgesicherter Modus' }
    return (Get-PersistenzEintrag -Quelle $quelle -Ort $Ort -Name $Name -Befehl $Befehl -Art $Art -WertArt $WertArt)
}

function Get-PersistenzWinlogonEintraege {
    param([string[]]$BenutzerSchluessel = @('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System'),
          [string[]]$SystemSchluessel = @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Winlogon'),
          [AllowEmptyString()][string]$SafeBootSchluessel = 'HKLM:\SYSTEM\CurrentControlSet\Control\SafeBoot')
    $namen = @('Shell', 'Userinit', 'Taskman', 'AppSetup', 'GinaDLL', 'UIHost', 'VMApplet', 'ShellInfrastructure', 'ShellAppRuntime', 'System')
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $BenutzerSchluessel) {
        $nur = $namen; if ($s -match '(?i)\\Policies\\System$') { $nur = @('Shell') }
        foreach ($w in (Get-PersistenzRegWerte -Pfad $s -NurNamen $nur)) {
            if ([string]::IsNullOrWhiteSpace($w.Wert)) { continue }
            $liste.Add((New-PersistenzWinlogonEintrag -Art 'Benutzer' -Ort $w.Schluessel -Name $w.Name -Befehl $w.Wert -WertArt $w.Art))
        }
    }
    foreach ($s in $SystemSchluessel) {
        foreach ($w in (Get-PersistenzRegWerte -Pfad $s -NurNamen $namen)) {
            if ([string]::IsNullOrWhiteSpace($w.Wert)) { continue }
            $liste.Add((New-PersistenzWinlogonEintrag -Art 'System' -Ort $w.Schluessel -Name $w.Name -Befehl $w.Wert -WertArt $w.Art))
        }
        foreach ($u in (Get-WaechterRegistryUnterschluessel -Pfad ($s + '\Notify'))) {
            $w = Get-PersistenzRegWert -Pfad ($s + '\Notify\' + $u) -Name 'DllName'
            if ($null -ne $w -and $w.Wert) { $liste.Add((New-PersistenzWinlogonEintrag -Art 'Notify' -Ort $w.Schluessel -Name 'DllName' -Befehl $w.Wert -WertArt $w.Art)) }
        }
    }
    if ($SafeBootSchluessel) {
        $w = Get-PersistenzRegWert -Pfad $SafeBootSchluessel -Name 'AlternateShell'
        if ($null -ne $w -and $w.Wert) { $liste.Add((New-PersistenzWinlogonEintrag -Art 'SafeBoot' -Ort $w.Schluessel -Name 'AlternateShell' -Befehl $w.Wert -WertArt $w.Art)) }
    }
    return , $liste
}

function Get-PersistenzRunOrte {
    $liste = New-Object System.Collections.Generic.List[string]
    foreach ($basis in @('HKCU:\Software', 'HKCU:\Software\WOW6432Node', 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node')) {
        foreach ($teil in @('Run', 'RunOnce', 'RunOnceEx', 'RunServices', 'RunServicesOnce', 'Policies\Explorer\Run')) {
            $liste.Add($basis + '\Microsoft\Windows\CurrentVersion\' + $teil)
        }
    }
    $liste.Add('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows')
    $liste.Add('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows')
    return , $liste
}

function Get-PersistenzRunEintraege {
    param([string[]]$Schluessel)
    if ($null -eq $Schluessel) { $Schluessel = (Get-PersistenzRunOrte).ToArray() }
    $mu = Get-PersistenzMuster
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $Schluessel) {
        $orte = New-Object System.Collections.Generic.List[string]
        $orte.Add($s)
        if ($s -match '(?i)\\RunOnceEx$') { foreach ($u in (Get-WaechterRegistryUnterschluessel -Pfad $s)) { $orte.Add($s + '\' + $u) } }
        foreach ($o in $orte) {
            $nur = $null; if ($mu.WindowsNtWindows.IsMatch($o)) { $nur = @('Load', 'Run') }
            foreach ($w in (Get-PersistenzRegWerte -Pfad $o -NurNamen $nur)) {
                if ([string]::IsNullOrWhiteSpace($w.Wert)) { continue }
                $wa = [string]$w.Art; if ([string]::Equals($wa, 'Binary', [System.StringComparison]::Ordinal) -or [string]::Equals($wa, 'DWord', [System.StringComparison]::Ordinal) -or [string]::Equals($wa, 'QWord', [System.StringComparison]::Ordinal)) { continue }
                if ($w.Name.Length -eq 0 -and $o -match '(?i)\\RunOnceEx(\\|$)') { continue }
                $liste.Add((Get-PersistenzEintrag -Quelle 'Run-Eintrag' -Ort $w.Schluessel -Name $w.Name -Befehl $w.Wert -Art $w.Art))
            }
        }
    }
    return , $liste
}

function Get-PersistenzFreigabeOrt {
    param([AllowNull()][string]$Schluessel)
    $s = [string]$Schluessel
    $basis = '\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\'
    if ($s -match '(?i)^HKCU:\\Software\\(WOW6432Node\\)?Microsoft\\Windows\\CurrentVersion\\Run$') { return ('HKCU:' + $basis + 'Run') }
    if ($s -match '(?i)^HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Run$') { return ('HKLM:' + $basis + 'Run') }
    if ($s -match '(?i)^HKLM:\\SOFTWARE\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\Run$') { return ('HKLM:' + $basis + 'Run32') }
    return $null
}

function Get-PersistenzDeaktiviert {
    param([AllowNull()][string]$FreigabeSchluessel, [AllowEmptyString()][string]$Name)
    if ([string]::IsNullOrEmpty($FreigabeSchluessel)) { return $false }
    $w = Get-PersistenzRegWert -Pfad $FreigabeSchluessel -Name $Name
    if ($null -eq $w -or -not [string]::Equals([string]$w.Art, 'Binary', [System.StringComparison]::Ordinal) -or $w.Laenge -lt 2) { return $false }
    $erstes = 0
    try { $erstes = [Convert]::ToInt32($w.Wert.Substring(0, 2), 16) } catch { return $false }
    return (($erstes -band 1) -eq 1)
}

function New-PersistenzAutoRunEintrag {
    param([Parameter(Mandatory = $true)][string]$Ort, [AllowNull()][AllowEmptyString()][string]$Befehl, [string]$Art = 'String', [string]$Name = 'AutoRun')
    return (Get-PersistenzEintrag -Quelle 'Konsolen-AutoRun' -Ort $Ort -Name $Name -Befehl $Befehl -Art $Art)
}

function Get-PersistenzAutoRunEintraege {
    param([string[]]$Schluessel = @('HKCU:\Software\Microsoft\Command Processor', 'HKLM:\SOFTWARE\Microsoft\Command Processor', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Command Processor'))
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $Schluessel) {
        foreach ($w in (Get-PersistenzRegWerte -Pfad $s -NurNamen @('AutoRun'))) {
            if ([string]::IsNullOrWhiteSpace($w.Wert)) { continue }
            $liste.Add((New-PersistenzAutoRunEintrag -Ort $w.Schluessel -Befehl $w.Wert -Art $w.Art -Name $w.Name))
        }
    }
    return , $liste
}

function Get-PersistenzEindeutigeSchluessel {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][string[]]$Pfade)
    $liste = [System.Collections.Generic.List[string]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($p in $Pfade) {
        if ([string]::IsNullOrWhiteSpace($p)) { continue }
        $kn = $null; $gemeldet = $false
        try { $kn = Get-WaechterRegKernelName -Pfad $p }
        catch { $kn = $null; $gemeldet = $true; Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Registry lesen' -Element ('Kernel-Name ' + $p) -Fehler $_ }
        if ([string]::IsNullOrEmpty([string]$kn)) {
            if (Test-WaechterRegistrySchluessel -Pfad $p) {
                $liste.Add($p)
                if (-not $gemeldet -and $null -eq (Get-WaechterNativFehler)) {
                    Get-PersistenzHinweis -Kontext $Kontext -Typ 'Warnung' -Text ('Persistenz: Kernel-Name von ' + $p + ' nicht lesbar - Eintraege dort erscheinen evtl. doppelt.')
                }
            }
            continue
        }
        if ($gesehen.Add([string]$kn)) { $liste.Add($p) }
    }
    return , $liste
}

function Get-PersistenzSchluesselWert {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel, [Parameter(Mandatory = $true)][string]$Name)
    $roh = $Schluessel.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    if ($null -eq $roh) { return $null }
    $art = 'Unknown'
    try { $art = [string]$Schluessel.GetValueKind($Name) } catch { $art = 'Unknown' }
    return [pscustomobject]@{ Wert = [string](Get-PersistenzRegText $roh); Art = $art }
}

function New-PersistenzIfeoEintrag {
    param([Parameter(Mandatory = $true)][string]$Exe, [Parameter(Mandatory = $true)][string]$Schluessel, $Debugger = $null,
          $DebuggerArt = $null, $VerifierDlls = $null, $GlobalFlag = $null, $GlobalFlagArt = $null, [switch]$Filter,
          $FilterFullPath = $null, [bool]$FilterAktiv = $true, $UseFilter = $null)
    return [pscustomobject]@{ Exe = $Exe; Schluessel = $Schluessel; Debugger = $Debugger; DebuggerArt = $DebuggerArt; VerifierDlls = $VerifierDlls
        GlobalFlag = $GlobalFlag; GlobalFlagArt = $GlobalFlagArt; Filter = [bool]$Filter; FilterFullPath = $FilterFullPath; FilterAktiv = $FilterAktiv
        UseFilter = $UseFilter }
}

function New-PersistenzSpeEintrag {
    param([Parameter(Mandatory = $true)][string]$Exe, [Parameter(Mandatory = $true)][string]$Ort,
          [AllowNull()][AllowEmptyString()][string]$Befehl, [AllowNull()][string]$Art = 'String', $ReportingMode = $null)
    return (Get-PersistenzEintrag -Quelle ('SilentProcessExit ' + $Exe) -Ort $Ort -Name 'MonitorProcess' -Befehl $Befehl -Art $Art -Extra @{ Exe = $Exe; ReportingMode = $ReportingMode })
}

function Get-PersistenzIfeoWerte {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel, [Parameter(Mandatory = $true)][string]$Ort,
          [Parameter(Mandatory = $true)][string]$Exe)
    $dbg = Get-PersistenzSchluesselWert -Schluessel $Schluessel -Name 'Debugger'
    $ver = Get-PersistenzSchluesselWert -Schluessel $Schluessel -Name 'VerifierDlls'
    $gf = Get-PersistenzSchluesselWert -Schluessel $Schluessel -Name 'GlobalFlag'
    if ($null -eq $dbg -and $null -eq $ver -and $null -eq $gf) { return $null }
    $e = New-PersistenzIfeoEintrag -Exe $Exe -Schluessel $Ort
    if ($null -ne $dbg) { $e.Debugger = $dbg.Wert; $e.DebuggerArt = $dbg.Art }
    if ($null -ne $ver) { $e.VerifierDlls = $ver.Wert }
    if ($null -ne $gf) { $e.GlobalFlag = $gf.Wert; $e.GlobalFlagArt = $gf.Art }
    return $e
}

function Get-PersistenzIfeoEintraege {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
          [string[]]$Schluessel = @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'))
    $mu = Get-PersistenzMuster
    $liste = [System.Collections.Generic.List[object]]::new()
    $verweigert = 0
    foreach ($s in (Get-PersistenzEindeutigeSchluessel -Kontext $Kontext -Pfade $Schluessel)) {
        $wurzel = Open-WaechterRegistrySchluessel -Pfad $s
        if ($null -eq $wurzel) { continue }
        $psWurzel = ConvertTo-WaechterPsRegPfad $s
        try {
            $namen = @()
            try { $namen = $wurzel.GetSubKeyNames() }
            catch { $namen = @(); Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 IFEO' -Element ('Schluessel ' + $psWurzel) -Fehler $_ }
            foreach ($n in $namen) {
                $uk = $null
                try { $uk = $wurzel.OpenSubKey($n, $false) }
                catch [System.Security.SecurityException], [System.UnauthorizedAccessException] { if (-not $mu.DefenderIfeo.IsMatch($n)) { $verweigert++ }; continue }
                catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 IFEO' -Element ('Schluessel ' + $psWurzel + '\' + $n) -Fehler $_; continue }
                if ($null -eq $uk) { continue }
                $ort = $psWurzel + '\' + $n
                try {
                    $e = Get-PersistenzIfeoWerte -Schluessel $uk -Ort $ort -Exe $n
                    if ($null -ne $e) { $liste.Add($e) }
                    if ($uk.SubKeyCount -gt 0) {
                        $uf = Get-PersistenzSchluesselWert -Schluessel $uk -Name 'UseFilter'
                        $filterAn = Get-PersistenzSchalterAn $uf
                        $ufText = $null; if ($null -ne $uf) { $ufText = $uf.Wert }
                        $unter = @()
                        try { $unter = $uk.GetSubKeyNames() }
                        catch [System.Security.SecurityException], [System.UnauthorizedAccessException] { $unter = @(); $verweigert++ }
                        foreach ($fn in $unter) {
                            $fk = $null
                            try { $fk = $uk.OpenSubKey($fn, $false) }
                            catch [System.Security.SecurityException], [System.UnauthorizedAccessException] { $verweigert++; continue }
                            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 IFEO' -Element ('Schluessel ' + $ort + '\' + $fn) -Fehler $_; continue }
                            if ($null -eq $fk) { continue }
                            try {
                                $fp = Get-PersistenzSchluesselWert -Schluessel $fk -Name 'FilterFullPath'
                                if ($null -eq $fp) { continue }
                                $fe = Get-PersistenzIfeoWerte -Schluessel $fk -Ort ($ort + '\' + $fn) -Exe $n
                                if ($null -eq $fe) { continue }
                                $fe.Filter = $true; $fe.FilterFullPath = [string]$fp.Wert; $fe.FilterAktiv = $filterAn; $fe.UseFilter = $ufText
                                $liste.Add($fe)
                            } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 IFEO' -Element ('Schluessel ' + $ort + '\' + $fn) -Fehler $_ }
                            finally { $fk.Close() }
                        }
                    }
                } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 IFEO' -Element ('Schluessel ' + $ort) -Fehler $_ }
                finally { $uk.Close() }
            }
        } finally { $wurzel.Close() }
    }
    if ($verweigert -gt 0) { Get-PersistenzHinweis -Kontext $Kontext -Typ 'Warnung' -Text ('Persistenz: {0} IFEO-Eintraege ohne Leserecht uebersprungen (nicht geprueft).' -f $verweigert) }
    return , $liste
}

function Get-PersistenzSpeEintraege {
    param([string[]]$Schluessel = @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SilentProcessExit', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\SilentProcessExit'),
          [psobject]$Kontext)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ($null -ne $Kontext) { $Schluessel = [string[]](Get-PersistenzEindeutigeSchluessel -Kontext $Kontext -Pfade $Schluessel).ToArray() }
    foreach ($s in $Schluessel) {
        foreach ($u in (Get-WaechterRegistryUnterschluessel -Pfad $s)) {
            $w = Get-PersistenzRegWert -Pfad ($s + '\' + $u) -Name 'MonitorProcess'
            if ($null -eq $w -or [string]::IsNullOrWhiteSpace($w.Wert)) { continue }
            $modus = Get-PersistenzRegWert -Pfad ($s + '\' + $u) -Name 'ReportingMode'
            $modusText = $null; if ($null -ne $modus) { $modusText = $modus.Wert }
            $liste.Add((New-PersistenzSpeEintrag -Exe $u -Ort $w.Schluessel -Befehl $w.Wert -Art $w.Art -ReportingMode $modusText))
        }
    }
    return , $liste
}

function New-PersistenzActiveSetupEintrag {
    param([Parameter(Mandatory = $true)][string]$Ort, [AllowNull()][AllowEmptyString()][string]$Befehl, [string]$Art = 'String')
    return (Get-PersistenzEintrag -Quelle 'Active Setup' -Ort $Ort -Name 'StubPath' -Befehl $Befehl -Art $Art)
}

function Get-PersistenzActiveSetupEintraege {
    param([string[]]$Schluessel = @('HKLM:\SOFTWARE\Microsoft\Active Setup\Installed Components', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Active Setup\Installed Components'))
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $Schluessel) {
        foreach ($u in (Get-WaechterRegistryUnterschluessel -Pfad $s)) {
            $w = Get-PersistenzRegWert -Pfad ($s + '\' + $u) -Name 'StubPath'
            if ($null -eq $w -or [string]::IsNullOrWhiteSpace($w.Wert)) { continue }
            $liste.Add((New-PersistenzActiveSetupEintrag -Ort $w.Schluessel -Befehl $w.Wert -Art $w.Art))
        }
    }
    return , $liste
}

function Get-PersistenzAufgabenListe {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    if ($Kontext.Cache.ContainsKey('Persistenz.Aufgaben')) { return , $Kontext.Cache['Persistenz.Aufgaben'] }
    $liste = @()
    try { $liste = @(Get-ScheduledTask -ErrorAction Stop) }
    catch {
        if (Test-PersistenzZugriffVerweigert $_) { Get-PersistenzHinweis -Kontext $Kontext -Typ Info -Text ('Persistenz: Geplante Aufgaben ohne Leserecht nicht pruefbar: ' + $_.Exception.Message) }
        else { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A6 Geplante Aufgaben' -Element 'Liste der geplanten Aufgaben' -Fehler $_ }
    }
    $Kontext.Cache['Persistenz.Aufgaben'] = $liste
    return , $liste
}

function Get-PersistenzAufgabeAktionen {
    param([Parameter(Mandatory = $true)][object]$Aufgabe)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($a in @($Aufgabe.Actions)) {
        if ($null -eq $a) { continue }
        $klasse = ''
        try { $klasse = [string]$a.CimClass.CimClassName } catch { $klasse = '' }
        $cls = $a.PSObject.Properties['ClassId']; $exec = $a.PSObject.Properties['Execute']
        if ($klasse -match 'ComHandler' -or ($null -ne $cls -and $cls.Value)) {
            $c = [string]$a.ClassId
            $liste.Add([pscustomobject]@{ Art = 'ComHandler'; Execute = ''; Arguments = ''; ClassId = $c; Befehl = ('ComHandler ' + $c) })
        } elseif ($null -ne $exec) {
            $e = [string]$a.Execute; $ar = [string]$a.Arguments
            $b = $e
            if ($e -and $e -notmatch '^\s*"' -and $e.IndexOf([char]' ') -ge 0) { $b = '"' + $e + '"' }
            if ($ar) { $b = $b + ' ' + $ar }
            $liste.Add([pscustomobject]@{ Art = 'Exec'; Execute = $e; Arguments = $ar; ClassId = ''; Befehl = $b })
        }
    }
    return , $liste
}

function Get-PersistenzAufgabeAusloeser {
    param([Parameter(Mandatory = $true)][object]$Aufgabe)
    $liste = New-Object System.Collections.Generic.List[string]
    foreach ($t in @($Aufgabe.Triggers)) {
        if ($null -eq $t) { continue }
        $k = ''
        try { $k = [string]$t.CimClass.CimClassName } catch { $k = '' }
        $n = 'Sonstiges'
        if ($k -match 'Logon') { $n = 'Anmeldung' } elseif ($k -match 'Boot') { $n = 'Systemstart' } elseif ($k -match 'Idle') { $n = 'Leerlauf' }
        elseif ($k -match 'Event') { $n = 'Ereignis' } elseif ($k -match 'Registration') { $n = 'Registrierung' }
        elseif ($k -match 'SessionStateChange') { $n = 'Sitzungswechsel' } elseif ($k -match 'Daily|Weekly|Monthly|Time') { $n = 'Zeitplan' }
        if (-not $liste.Contains($n)) { $liste.Add($n) }
    }
    return , $liste
}

function Test-PersistenzAufgabeSystemkonto {
    param([AllowNull()][object]$Aufgabe)
    if ($null -eq $Aufgabe) { return $false }
    $p = $null
    try { $p = $Aufgabe.Principal } catch { $p = $null }
    if ($null -eq $p) { return $false }
    $lt = ''
    try { $lt = [string]$p.LogonType } catch { $lt = '' }
    if ([string]::Equals($lt, 'ServiceAccount', $script:PersistenzOI) -or [string]::Equals($lt, '5', [System.StringComparison]::Ordinal)) { return $true }
    $u = ''
    try { $u = ([string]$p.UserId).Trim($script:WaechterAsciiLeerraum) } catch { $u = '' }
    if ([string]::IsNullOrEmpty($u)) { return $false }
    if ($script:PersistenzSystemKonten.Contains($u)) { return $true }
    return $script:PersistenzSystemKonten.Contains($u.Substring($u.LastIndexOf([char]'\') + 1))
}

function Get-PersistenzServiceDll {
    param([Parameter(Mandatory = $true)][string]$Name, [string]$Basis = 'HKLM:\SYSTEM\CurrentControlSet\Services')
    foreach ($p in @(($Basis + '\' + $Name + '\Parameters'), ($Basis + '\' + $Name))) {
        $w = Get-PersistenzRegWert -Pfad $p -Name 'ServiceDll'
        if ($null -ne $w -and $w.Wert) { return $w.Wert }
    }
    return $null
}

function Get-PersistenzTreiberListe {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$Basis = 'HKLM:\SYSTEM\CurrentControlSet\Services')
    if ($Kontext.Cache.ContainsKey('Persistenz.Treiber')) { return , $Kontext.Cache['Persistenz.Treiber'] }
    $liste = [System.Collections.Generic.List[object]]::new()
    $wurzel = Open-WaechterRegistrySchluessel -Pfad $Basis
    $verweigert = 0
    if ($null -ne $wurzel) {
        $psBasis = ConvertTo-WaechterPsRegPfad $Basis
        try {
            foreach ($n in $wurzel.GetSubKeyNames()) {
                $k = $null
                try { $k = $wurzel.OpenSubKey($n, $false) }
                catch [System.Security.SecurityException], [System.UnauthorizedAccessException] { $verweigert++; continue }
                catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A7 Treiber' -Element ('Schluessel ' + $psBasis + '\' + $n) -Fehler $_; continue }
                if ($null -eq $k) { continue }
                try {
                    $typ = $k.GetValue('Type', $null); $start = $k.GetValue('Start', $null)
                    if ($null -ne $typ -and $null -ne $start -and (([int]$typ) -band 3) -ne 0 -and [int]$start -le 3) {
                        $bild = [string]$k.GetValue('ImagePath', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                        if (-not [string]::IsNullOrWhiteSpace($bild)) { $liste.Add([pscustomobject]@{ Name = $n; ImagePath = $bild; Start = [int]$start; Typ = [int]$typ }) }
                    }
                } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A7 Treiber' -Element ('Schluessel ' + $psBasis + '\' + $n) -Fehler $_ }
                finally { $k.Close() }
            }
        } finally { $wurzel.Close() }
    }
    if ($verweigert -gt 0) { Get-PersistenzHinweis -Kontext $Kontext -Typ Info -Text ('Persistenz: {0} Dienst-/Treibereintraege ohne Leserecht uebersprungen (nicht geprueft).' -f $verweigert) }
    $Kontext.Cache['Persistenz.Treiber'] = $liste
    return , $liste
}

function Get-PersistenzWmiObjekte {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    if ($Kontext.Cache.ContainsKey('Persistenz.WMI')) { return $Kontext.Cache['Persistenz.WMI'] }
    $erg = [pscustomobject]@{ Filter = @(); CommandLine = @(); ActiveScript = @(); Bindungen = @(); Fehler = $null }
    $klassen = [ordered]@{ Filter = '__EventFilter'; CommandLine = 'CommandLineEventConsumer'; ActiveScript = 'ActiveScriptEventConsumer'; Bindungen = '__FilterToConsumerBinding' }
    foreach ($feld in $klassen.Keys) {
        try { $erg.$feld = @(Get-CimInstance -Namespace 'root\subscription' -ClassName $klassen[$feld] -ErrorAction Stop) }
        catch {
            $erg.Fehler = $_.Exception.Message
            if (-not (Test-PersistenzZugriffVerweigert $_)) { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A8 WMI-Abonnements' -Element ('Klasse root\subscription:' + $klassen[$feld]) -Fehler $_ }
        }
    }
    if ($erg.Fehler) { Get-PersistenzHinweis -Kontext $Kontext -Text ('Persistenz: WMI-Abonnements nicht vollstaendig lesbar (ohne Adminrechte normal): ' + $erg.Fehler) }
    $Kontext.Cache['Persistenz.WMI'] = $erg
    return $erg
}

function Get-PersistenzAutostartOrdner {
    $liste = [System.Collections.Generic.List[object]]::new()
    $basis = '\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
    $wege = @(
        @('HKCU:', $false, 'Autostart-Ordner der Person (GetFolderPath)', 'Startup'),
        @('HKCU:', $false, 'Autostart-Ordner der Person (Registry)', 'Registry'),
        @('HKLM:', $true, 'Autostart-Ordner fuer alle Benutzer (GetFolderPath)', 'CommonStartup'),
        @('HKLM:', $true, 'Autostart-Ordner fuer alle Benutzer (Registry)', 'Registry'))
    foreach ($weg in $wege) {
        $o = $null
        try {
            if (-not [string]::Equals([string]$weg[3], 'Registry', [System.StringComparison]::Ordinal)) { $o = [Environment]::GetFolderPath([string]$weg[3], 'DoNotVerify') }
            elseif ([bool]$weg[1]) { $o = Get-WaechterGemeinsamerOrdner -Art CommonStartup }
            else { $o = Get-WaechterBenutzerOrdner -Art Startup }
        } catch { Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz A5 Autostart-Ordner' -Element ([string]$weg[2]) -Fehler $_; continue }
        if ([string]::IsNullOrEmpty([string]$o)) { continue }
        $o = [string]$o
        $neu = $true
        foreach ($x in $liste) { if ([string]::Equals(([string]$x.Ordner).TrimEnd('\'), $o.TrimEnd('\'), $script:PersistenzOI)) { $neu = $false; break } }
        if ($neu) { $liste.Add([pscustomobject]@{ Ordner = $o; Freigabe = ([string]$weg[0] + $basis); Alle = [bool]$weg[1] }) }
    }
    return , $liste
}

function Get-PersistenzImOrdner {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Ordner)
    if ([string]::IsNullOrEmpty($Pfad) -or [string]::IsNullOrEmpty($Ordner)) { return $false }
    $pos = $Pfad.TrimEnd('\').LastIndexOf([char]'\')
    if ($pos -le 0) { return $false }
    return [string]::Equals($Pfad.Substring(0, $pos).TrimEnd('\'), $Ordner.TrimEnd('\'), $script:PersistenzOI)
}

function Get-PersistenzAutostartDateien {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Ordner)
    $z = Get-PersistenzZustand -Kontext $Kontext
    $alt = $null
    if ($z.Startordner.TryGetValue($Ordner, [ref]$alt)) { return $alt }
    $erg = [pscustomobject]@{ Ordner = $Ordner; Dateien = ([System.Collections.Generic.List[object]]::new()); Links = ([System.Collections.Generic.List[object]]::new())
        Mehrdeutig = ([System.Collections.Generic.List[object]]::new()); NurOnline = 0; Wurzel = $null }
    $z.Startordner[$Ordner] = $erg
    $d = Get-WaechterDateien -Wurzeln @($Ordner) -MaxTiefe 1
    if ($d.UebersprungeneWurzeln.Count -gt 0) { $erg.Wurzel = $d.UebersprungeneWurzeln[0]; return $erg }
    $basis = ConvertTo-WaechterNormPfad $Ordner -OhneUmgebung
    foreach ($f in $d.Dateien) {
        if (-not (Get-PersistenzImOrdner -Pfad $f.FullName -Ordner $basis)) { continue }
        if ($script:PersistenzStartordnerIgnorieren.Contains($f.Name) -and (([int]$f.Attributes -band 6) -eq 6)) { continue }
        $erg.Dateien.Add($f)
    }
    foreach ($l in $d.Links) { if (Get-PersistenzImOrdner -Pfad ([string]$l.Pfad) -Ordner $basis) { $erg.Links.Add($l) } }
    foreach ($m in $d.Mehrdeutig) { if ($null -ne $m -and (Get-PersistenzImOrdner -Pfad ([string]$m.Pfad) -Ordner $basis)) { $erg.Mehrdeutig.Add($m) } }
    $erg.NurOnline = [int]$d.NurOnline
    $z.NurOnlineAnzahl += $erg.NurOnline
    return $erg
}

function Get-PersistenzVerknuepfung {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $shell = $null; $lnk = $null
    try {
        $shell = New-Object -ComObject WScript.Shell
        $lnk = $shell.CreateShortcut($Pfad)
        return [pscustomobject]@{ Ziel = [string]$lnk.TargetPath; Argumente = [string]$lnk.Arguments; Fenster = [int]$lnk.WindowStyle; Symbol = [string]$lnk.IconLocation }
    } catch {
        Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz Verknuepfung lesen' -Element ('Datei ' + $Pfad) -Fehler $_
        return $null
    }
    finally {
        if ($null -ne $lnk) { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($lnk) }
        if ($null -ne $shell) { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
    }
}

function Get-PersistenzDokumenteOrdner {
    return (Get-WaechterBenutzerOrdner -Art MyDocuments)
}

function Get-PersistenzDokumenteOrdnerAlle {
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($weg in @('Registry', 'GetFolderPath')) {
        $d = $null
        try {
            if ([string]::Equals($weg, 'Registry', [System.StringComparison]::Ordinal)) { $d = [string](Get-PersistenzDokumenteOrdner) }
            else { $d = [Environment]::GetFolderPath('MyDocuments', 'DoNotVerify') }
        } catch { Write-PersistenzElementFehler -Kontext $null -Pruefung 'Persistenz A13 PowerShell-Profile' -Element ('Dokumente-Ordner (' + $weg + ')') -Fehler $_; continue }
        if ([string]::IsNullOrEmpty($d)) { continue }
        $neu = $true
        foreach ($x in $liste) { if ([string]::Equals($x.TrimEnd('\'), $d.TrimEnd('\'), $script:PersistenzOI)) { $neu = $false; break } }
        if ($neu) { $liste.Add($d) }
    }
    return , [string[]]$liste.ToArray()
}

function Test-PersistenzLaufwerkFehlt {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $false }
    $p = $Pfad
    foreach ($v in @('\\?\', '\\.\', '\??\')) { if ($p.StartsWith($v, [System.StringComparison]::Ordinal)) { $p = $p.Substring(4); break } }
    if ($p.Length -lt 2 -or $p[1] -ne [char]':') { return $false }
    $c = [int]$p[0]
    if (-not (($c -ge 65 -and $c -le 90) -or ($c -ge 97 -and $c -le 122))) { return $false }
    $typ = [System.IO.DriveType]::Unknown
    try { $typ = (New-Object System.IO.DriveInfo([string][char]($c -band 0xDF))).DriveType }
    catch { return $true }
    return ($typ -eq [System.IO.DriveType]::NoRootDirectory)
}

function Get-PersistenzProfilPfade {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [switch]$NurOnline)
    $liste = [System.Collections.Generic.List[string]]::new()
    $online = [System.Collections.Generic.List[string]]::new()
    $kandidaten = [System.Collections.Generic.List[string]]::new()
    $dokVon = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($dok in (Get-PersistenzDokumenteOrdnerAlle)) {
        if (Test-PersistenzLaufwerkFehlt $dok) {
            Get-PersistenzHinweis -Kontext $Kontext -Typ Warnung -Text ('Persistenz: PowerShell-Profile im Dokumente-Ordner nicht geprueft - das Laufwerk von ' + (ConvertTo-WaechterAnzeigeText $dok) + ' gibt es in diesem Prozess nicht (z.B. ein verbundenes Laufwerk im Lauf mit Adminrechten).')
            continue
        }
        try {
            foreach ($n in @('profile.ps1', 'Microsoft.PowerShell_profile.ps1', 'Microsoft.PowerShellISE_profile.ps1', 'Microsoft.VSCode_profile.ps1')) {
                foreach ($unter in @('WindowsPowerShell', 'PowerShell')) {
                    $k = [System.IO.Path]::Combine($dok, $unter, $n)
                    $kandidaten.Add($k); $dokVon[$k] = $dok
                }
            }
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A13 PowerShell-Profile' -Element ('Dokumente-Ordner ' + (ConvertTo-WaechterAnzeigeText $dok)) -Fehler $_ }
    }
    $sysOrdner = [System.Collections.Generic.List[object]]::new()
    $sys = [Environment]::SystemDirectory
    $sysOrdner.Add(@($sys, 'WindowsPowerShell', 'v1.0'))
    $x86 = [Environment]::GetFolderPath('SystemX86', 'DoNotVerify')
    if ($x86 -and -not [string]::Equals($x86.TrimEnd('\'), $sys.TrimEnd('\'), $script:PersistenzOI)) { $sysOrdner.Add(@($x86, 'WindowsPowerShell', 'v1.0')) }
    $pf = [Environment]::GetFolderPath('ProgramFiles', 'DoNotVerify')
    if ($pf) { $sysOrdner.Add(@($pf, 'PowerShell', '7')) }
    foreach ($teile in $sysOrdner) {
        try {
            $o = [System.IO.Path]::Combine([string[]]$teile)
            foreach ($n in @('profile.ps1', 'Microsoft.PowerShell_profile.ps1', 'Microsoft.PowerShellISE_profile.ps1')) { $kandidaten.Add([System.IO.Path]::Combine($o, $n)) }
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A13 PowerShell-Profile' -Element ('Ordner ' + (ConvertTo-WaechterAnzeigeText ([string]$teile[0]))) -Fehler $_ }
    }
    foreach ($k in $kandidaten) {
        $zg = Get-PersistenzZugriff -Kontext $Kontext -Pfad $k
        if ($zg.Netzwerk) {
            $netzOrdner = $null
            if (-not $dokVon.TryGetValue($k, [ref]$netzOrdner)) { $netzOrdner = $k; try { $netzOrdner = [System.IO.Path]::GetDirectoryName($k) } catch { $netzOrdner = $k } }
            Get-PersistenzHinweis -Kontext $Kontext -Typ Warnung -Text ('Persistenz: PowerShell-Profile im Dokumente-Ordner nicht geprueft - der Ordner liegt im Netz (' + $netzOrdner + '). ' + $script:WaechterNetzwerkPfadGrund + '.')
            continue
        }
        if ($zg.NichtPruefbar) {
            $ordner = $k; try { $ordner = [System.IO.Path]::GetDirectoryName($k) } catch { $ordner = $k }
            Get-PersistenzHinweis -Kontext $Kontext -Typ Warnung -Text ('Persistenz: PowerShell-Profile in ' + $ordner + ' nicht geprueft - ' + [string]$zg.Grund + '.')
            continue
        }
        if ($zg.NurOnline -and $zg.Existiert -and -not $online.Contains($zg.Normiert)) { $online.Add($zg.Normiert) }
        if ($zg.Datei -and -not $liste.Contains($zg.Normiert)) { $liste.Add($zg.Normiert) }
    }
    if ($NurOnline) { return , $online }
    return , $liste
}

function Get-PersistenzProfilBereinigt {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $mu = Get-PersistenzMuster
    $sb = New-Object System.Text.StringBuilder
    foreach ($zeile in $Text.Split([char[]]@([char]"`n"))) {
        if ($mu.ProfilIex.IsMatch($zeile) -and $mu.ProfilWerkzeug.IsMatch($zeile) -and -not $mu.ProfilGefahr.IsMatch($zeile)) { continue }
        [void]$sb.Append($zeile).Append("`n")
    }
    return $sb.ToString()
}

function Get-PersistenzClsidServer {
    param([AllowNull()][string]$Clsid, [string[]]$Wurzeln = @('HKCU:\Software\Classes\CLSID', 'HKLM:\SOFTWARE\Classes\CLSID'), [switch]$Systemkonto)
    if ([string]::IsNullOrWhiteSpace($Clsid)) { return $null }
    $c = $Clsid.Trim($script:WaechterAsciiLeerraum); if (-not $c.StartsWith('{', [System.StringComparison]::Ordinal)) { $c = '{' + $c + '}' }
    foreach ($w in $Wurzeln) {
        foreach ($art in @('InprocServer32', 'LocalServer32')) {
            $v = Get-PersistenzRegWert -Pfad ($w + '\' + $c + '\' + $art) -Name ''
            if ($null -ne $v -and $v.Wert) {
                $texte = [System.Collections.Generic.List[string]]::new()
                if ($Systemkonto -and [string]::Equals([string]$v.Art, 'ExpandString', [System.StringComparison]::OrdinalIgnoreCase)) {
                    foreach ($l in (Get-WaechterUmgebungLesarten -Text ([string]$v.Wert))) { $texte.Add([string]$l.Text) }
                } else { $texte.Add([string](Get-PersistenzErsetzt -Wert ([string]$v.Wert) -Art ([string]$v.Art))) }
                $pfade = [System.Collections.Generic.List[string]]::new()
                foreach ($t in $texte) { $pf = [string](Get-WaechterPfadAusBefehl -Befehl $t); if ($pf -and -not $pfade.Contains($pf)) { $pfade.Add($pf) } }
                $erster = $null; if ($pfade.Count -gt 0) { $erster = $pfade[0] }
                return [pscustomobject]@{ Schluessel = ($w + '\' + $c + '\' + $art); Art = $art; Roh = $v.Wert; WertArt = [string]$v.Art; Ersetzt = $texte[0]
                    Pfad = $erster; Pfade = [string[]]$pfade.ToArray(); Hkcu = $w.StartsWith('HKCU:', [System.StringComparison]::OrdinalIgnoreCase) }
            }
        }
    }
    return $null
}

function Get-PersistenzStartbefehle {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[object]]::new()
    try { foreach ($e in (Get-PersistenzWinlogonEintraege)) { $liste.Add($e) } } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Winlogon' -Fehler $_ }
    try {
        foreach ($s in @('HKCU:\Environment', $script:PersistenzUmgebungSchluessel)) {
            $w = Get-PersistenzRegWert -Pfad $s -Name 'UserInitMprLogonScript'
            if ($null -ne $w -and $w.Wert) { $liste.Add((Get-PersistenzEintrag -Quelle 'Anmeldeskript' -Ort $w.Schluessel -Name $w.Name -Befehl $w.Wert -Art $w.Art)) }
        }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Anmeldeskript' -Fehler $_ }
    try { foreach ($e in (Get-PersistenzRunEintraege)) { $liste.Add($e) } } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Run-Schluessel' -Fehler $_ }
    try { foreach ($e in (Get-PersistenzAutoRunEintraege)) { $liste.Add($e) } } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Konsolen-AutoRun' -Fehler $_ }
    try { foreach ($e in (Get-PersistenzSpeEintraege -Kontext $Kontext)) { $liste.Add($e) } } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 SilentProcessExit' -Fehler $_ }
    try {
        foreach ($e in (Get-PersistenzIfeoEintraege -Kontext $Kontext)) {
            if ($e.Debugger) { $liste.Add((Get-PersistenzEintrag -Quelle ('IFEO-Debugger ' + $e.Exe) -Ort $e.Schluessel -Name 'Debugger' -Befehl $e.Debugger -WertArt $e.DebuggerArt)) }
        }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 IFEO-Debugger' -Fehler $_ }
    try { foreach ($e in (Get-PersistenzActiveSetupEintraege)) { $liste.Add($e) } } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Active Setup' -Fehler $_ }
    try {
        foreach ($t in (Get-PersistenzAufgabenListe -Kontext $Kontext)) {
            $tp = [string]$t.TaskPath
            $wa = 'Aufgabe'; if (Test-PersistenzAufgabeSystemkonto $t) { $wa = 'AufgabeSystem' }
            foreach ($a in (Get-PersistenzAufgabeAktionen -Aufgabe $t)) {
                if ([string]::Equals([string]$a.Art, 'ComHandler', [System.StringComparison]::Ordinal) -and $tp.StartsWith('\Microsoft\', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                $liste.Add((Get-PersistenzEintrag -Quelle 'Geplante Aufgabe' -Ort ($tp + [string]$t.TaskName) -Name ([string]$t.TaskName) -Befehl $a.Befehl -WertArt $wa))
            }
        }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Geplante Aufgaben' -Fehler $_ }
    try {
        foreach ($d in (Get-WaechterDienstListe -Kontext $Kontext)) {
            $pn = [string]$d.PathName
            if ([string]::IsNullOrWhiteSpace($pn) -or (Test-PersistenzEchterSvchost $pn)) { continue }
            $liste.Add((Get-PersistenzEintrag -Quelle 'Dienst' -Ort ('HKLM:\SYSTEM\CurrentControlSet\Services\' + [string]$d.Name) -Name '' -Befehl $pn -WertArt 'Dienst'))
        }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Dienste' -Fehler $_ }
    try {
        $wmi = Get-PersistenzWmiObjekte -Kontext $Kontext
        foreach ($c in $wmi.CommandLine) {
            $b = [string]$c.CommandLineTemplate; if (-not $b) { $b = [string]$c.ExecutablePath }
            $liste.Add((Get-PersistenzEintrag -Quelle 'WMI-Abonnement' -Ort ('WMI:root\subscription\CommandLineEventConsumer\' + [string]$c.Name) -Name ([string]$c.Name) -Befehl $b -WertArt 'WmiBefehl'))
        }
        foreach ($c in $wmi.ActiveScript) {
            $liste.Add((Get-PersistenzEintrag -Quelle 'WMI-Abonnement' -Ort ('WMI:root\subscription\ActiveScriptEventConsumer\' + [string]$c.Name) -Name ([string]$c.Name) -Befehl ([string]$c.ScriptText)))
        }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 WMI-Abonnements' -Fehler $_ }
    try {
        foreach ($o in (Get-PersistenzAutostartOrdner)) {
            $inhalt = Get-PersistenzAutostartDateien -Kontext $Kontext -Ordner $o.Ordner
            foreach ($f in $inhalt.Dateien) {
                $b = '"' + $f.FullName + '"'
                if ([string]::Equals($f.Extension, '.lnk', $script:PersistenzOI)) {
                    $l = Get-PersistenzVerknuepfung -Pfad $f.FullName
                    if ($null -ne $l -and -not [string]::IsNullOrWhiteSpace($l.Ziel)) { $b = ('"' + $l.Ziel + '" ' + $l.Argumente).Trim([char[]]@([char]32, [char]9)) }
                }
                $liste.Add((Get-PersistenzEintrag -Quelle 'Autostart-Ordner' -Ort $f.FullName -Name $f.Name -Befehl $b -WertArt 'Datei'))
            }
        }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Autostart-Ordner' -Fehler $_ }
    try {
        foreach ($p in (Get-PersistenzProfilPfade -Kontext $Kontext)) {
            $liste.Add((Get-PersistenzEintrag -Quelle 'PowerShell-Profil' -Ort $p -Name ([System.IO.Path]::GetFileName($p)) -Befehl ('"' + $p + '"') -WertArt 'Datei'))
        }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 PowerShell-Profile' -Fehler $_ }
    return , $liste
}

function Find-PersistenzLadeketten {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][object[]]$Befehle)
    if ($null -eq $Befehle) { $Befehle = (Get-PersistenzStartbefehle -Kontext $Kontext).ToArray() }
    foreach ($b in $Befehle) {
        if ($null -eq $b -or [string]::IsNullOrWhiteSpace([string]$b.Befehl)) { continue }
        try {
            if ($null -ne (Test-WaechterWhitelist -Modul 'Persistenz' -Ort $b.Ort -Name $b.Name -Wert $b.Befehl)) { continue }
            $leser = [pscustomobject]@{ Quelle = [string]$b.Quelle; Ort = [string]$b.Ort; Name = [string]$b.Name }
            foreach ($text in (Get-PersistenzLesarten -Text ([string]$b.Befehl) -Ersetzen (Get-PersistenzEintragModus $b))) {
                Get-PersistenzKetteVerfolgen -Kontext $Kontext -Leser $leser -Text $text -Tiefe 0 -Ersetzen Nein
            }
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A0 Ladeketten' -Element ('Startbefehl ' + [string]$b.Ort + ' (' + [string]$b.Quelle + ')') -Fehler $_ }
    }
}

function Find-PersistenzWinlogon {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$BenutzerSchluessel, [string[]]$SystemSchluessel, [AllowNull()][string]$SafeBootSchluessel)
    $p = @{}
    if ($PSBoundParameters.ContainsKey('BenutzerSchluessel')) { $p.BenutzerSchluessel = $BenutzerSchluessel }
    if ($PSBoundParameters.ContainsKey('SystemSchluessel')) { $p.SystemSchluessel = $SystemSchluessel }
    if ($PSBoundParameters.ContainsKey('SafeBootSchluessel')) { $p.SafeBootSchluessel = [string]$SafeBootSchluessel }
    foreach ($e in (Get-PersistenzWinlogonEintraege @p)) {
        try { Find-PersistenzWinlogonBewertung -Kontext $Kontext -Eintrag $e }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A1 Winlogon' -Element ('Wert ' + [string]$e.Ort + '\' + [string]$e.Name) -Fehler $_ }
    }
}

function Get-PersistenzWinlogonNorm {
    param([AllowNull()][string]$Text, [Parameter(Mandatory = $true)][string]$Win)
    $ascii = [char[]]@([char]32, [char]9)
    $t = ([string]$Text).Trim($ascii).ToLowerInvariant()
    $t = (Get-PersistenzMuster).AsciiLeerraumLauf.Replace($t, ' ').TrimEnd(',').Trim($ascii)
    return $t.Replace($Win + '\system32\', '').Replace($Win + '\', '')
}

function Find-PersistenzWinlogonBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $e = $Eintrag
    $winOrdner = ([Environment]::GetFolderPath('Windows', 'DoNotVerify')).TrimEnd('\')
    $soll = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $soll['shell'] = 'explorer.exe'; $soll['userinit'] = ($winOrdner + '\system32\userinit.exe,')
    $soll['vmapplet'] = 'SystemPropertiesPerformance.exe /pagefile'; $soll['shellinfrastructure'] = 'sihost.exe'
    $soll['shellappruntime'] = 'ShellAppRuntime.exe'; $soll['alternateshell'] = 'cmd.exe'
    $win = $winOrdner.ToLowerInvariant()
    $n = [string]$e.Name; $nk = $n.ToLowerInvariant(); $wert = [string]$e.Befehl
    $o = [System.StringComparison]::Ordinal
    $modus = Get-PersistenzEintragModus $e
    $schreibweise = $false; $info = $null
    $istSystem = -not ([string]::Equals($e.Art, 'Benutzer', $o) -or [string]::Equals($e.Art, 'Notify', $o))
    if ($istSystem -and $soll.ContainsKey($nk) -and [string]::Equals($modus, 'Unklar', $o) -and $wert.IndexOf([char]'%') -ge 0) {
        $sollNorm = Get-PersistenzWinlogonNorm -Text $soll[$nk] -Win $win
        if (-not [string]::Equals((Get-PersistenzWinlogonNorm -Text $wert -Win $win), $sollNorm, $o) -and
            [string]::Equals((Get-PersistenzWinlogonNorm -Text (Get-PersistenzErsetzt -Wert $wert -Art 'ExpandString') -Win $win), $sollNorm, $o)) {
            $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $wert -SignaturImmer -Ersetzen Ja
            if ($info.Unsichtbar.Count -eq 0) { $schreibweise = $true } else { $info = $null }
        }
    }
    if ($null -eq $info) { $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $wert -SignaturImmer -Ersetzen $modus }
    $ind = New-Object System.Collections.Generic.List[string]
    foreach ($i in $info.Indikatoren) { $ind.Add($i) }
    $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $e.Ort -Name $n
    $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $e.Ort -Name $n
    $aktion = $null; $schwere = 'Hoch'; $titel = ''; $text = ''; $notifyNetz = $null; $notifyMd = $null
    $kritisch = ($info.Punkte -ge 10 -or $info.Tarnung -or $nutzlast)
    if ([string]::Equals($e.Art, 'Benutzer', [System.StringComparison]::Ordinal)) {
        $ind.Add('winlogon-benutzer')
        $titel = 'Zusaetzlicher Anmelde-Start im Benutzerprofil (Winlogon ' + $n + ')'
        $text = 'Unter ' + $e.Ort + ' steht der Wert "' + $n + '". Diesen Wert gibt es dort normalerweise nicht: Windows startet den Befehl bei jeder Anmeldung zusaetzlich. Genau so arbeiten dateilose Loader (Zusatz zur Windows-Shell mit unsichtbarer Konsole).'
        $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $e.Ort -Name $n
    } elseif ([string]::Equals($e.Art, 'Notify', [System.StringComparison]::Ordinal)) {
        $sig = $null
        $dllText = [string](Get-PersistenzErsetzt -Wert $wert -Art $e.WertArt)
        $dll = $null; try { $dll = Resolve-WaechterProgrammPfad -Pfad $dllText } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $dll = $null }
        if (-not $dll) { $dll = $dllText }
        $dz = Get-PersistenzZugriff -Kontext $Kontext -Pfad $dll
        if ($dz.Datei) { $sig = Get-WaechterSignatur -Pfad $dz.Normiert }
        if (-not $dz.Netzwerk -and -not $info.Netzwerk -and $null -ne $sig -and $sig.IstGueltig -and $sig.IstMicrosoft -and (Test-WaechterSystemPfad $dz.Normiert)) { return }
        $schwere = 'Mittel'; $ind.Add('winlogon-notify')
        $titel = 'Unbekannte Winlogon-Erweiterung (Notify)'
        $text = 'Unter ' + $e.Ort + ' ist eine DLL eingetragen, die Windows bei jeder Anmeldung laedt: ' + $wert + '. Solche Erweiterungen sind veraltet und werden von Schadsoftware missbraucht.'
        if ($dz.Netzwerk -and -not $info.Netzwerk) {
            $schwere = 'Hoch'; $ind.Add('startet-aus-netz'); $text += ' ' + (Get-PersistenzNetzText @($dll)) + '.'
            $notifyNetz = $dz
        } elseif (-not $dz.Netzwerk -and ($dz.NichtPruefbar -or $dz.NurOnline)) {
            $ind.Add('nicht-auswertbar')
            $notifyMd = Get-PersistenzMehrdeutigZusatz -Zugriff $dz -Was 'Die DLL'
            if ($null -ne $notifyMd) {
                $schwere = 'Hoch'; if (-not $ind.Contains('mehrdeutiger-name')) { $ind.Add('mehrdeutiger-name') }
                if ([Array]::IndexOf([string[]]$info.Indikatoren, 'mehrdeutiger-name') -lt 0) { $text += ' ' + $notifyMd.Text }
            } else { $text += ' Die DLL wurde nicht geprueft (' + $dz.Grund + ').' }
        }
        $aktion = New-WaechterAktion -Typ RegistrySchluessel -Schluessel $e.Ort
    } else {
        $norm = Get-PersistenzWinlogonNorm -Text (Get-PersistenzErsetzt -Wert $wert -Art $e.WertArt) -Win $win
        if ($soll.ContainsKey($nk)) {
            if ($info.Unsichtbar.Count -eq 0 -and [string]::Equals($norm, (Get-PersistenzWinlogonNorm -Text $soll[$nk] -Win $win), $o)) { return }
            if ($schreibweise) {
                $schwere = 'Niedrig'
                $titel = 'Winlogon-Wert in anderer Schreibweise (' + $n + ')'
                $text = 'Der Wert "' + $n + '" unter ' + $e.Ort + ' weicht nur in der Schreibweise vom Windows-Standard "' + $soll[$nk] + '" ab: Er nennt dieselbe Datei ueber eine Umgebungsvariable, ist aber als einfacher Text (REG_SZ) statt als REG_EXPAND_SZ gespeichert. Das ist meist harmlos. Wenn du willst, schreibt die Reparatur den Standardwert zurueck.'
                $ind.Add('winlogon-schreibweise')
            } else {
                $titel = 'Windows-Anmeldung veraendert (Winlogon ' + $n + ')'
                $text = 'Der Wert "' + $n + '" unter ' + $e.Ort + ' weicht vom Windows-Standard "' + $soll[$nk] + '" ab. Alles, was hier zusaetzlich steht, startet bei jeder Anmeldung mit vollen Rechten der angemeldeten Person.'
                $ind.Add('winlogon-abweichung')
            }
            $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $e.Ort -Name $n -Sollwert $soll[$nk] -SollwertArt String
        } else {
            $schwere = 'Mittel'
            $titel = 'Ungewoehnlicher Winlogon-Eintrag (' + $n + ')'
            $text = 'Unter ' + $e.Ort + ' steht der Wert "' + $n + '" mit dem Befehl "' + (Get-WaechterKurztext $wert 200) + '". Dieser Wert ist auf normalen Windows-Systemen leer oder nicht vorhanden.'
            $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $e.Ort -Name $n
            $ind.Add('winlogon-unbekannt')
        }
    }
    if ($kritisch) { $schwere = 'Kritisch' }
    elseif ($info.Punkte -ge 25) { $schwere = Get-PersistenzSchwere -Basis $schwere -Punkte $info.Punkte -Zuschlaege 1 }
    $gruende = New-Object System.Collections.Generic.List[string]
    if ($info.Punkte -ge 10) { $gruende.Add('Auffaellig: ' + $info.Beschreibung + '.') }
    if ($info.Tarnung) { $gruende.Add('Getarnte Programmdatei: ' + ($info.TarnDateien -join ', ') + '.'); $ind.Add('getarnte-programmdatei') }
    if ($verweis) { $gruende.Add($verweis) }
    if ($nutzlast) { $ind.Add('liest-registry-nutzlast') }
    $beschreibung = ($text + ' ' + ($gruende -join ' ')).Trim($script:WaechterAsciiLeerraum)
    $daten = Get-PersistenzDaten -Info $info -Wert $wert -MitWertHash -Zusatz @{ Quelle = $e.Quelle }
    if ($null -ne $notifyNetz) { $daten.NetzPfade = [string[]]@([string]$notifyNetz.Pfad); $daten.NichtGeprueft = [string]$notifyNetz.Grund }
    if ($null -ne $notifyMd) { foreach ($k in $notifyMd.Daten.Keys) { if (-not $daten.ContainsKey($k)) { $daten[$k] = $notifyMd.Daten[$k] } } }
    $dateien = @(); if ($info.Ziel -and -not $info.ZielWindowsPfad -and -not $info.ZielIstInterpreter) { $dateien = @($info.Ziel) }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Winlogon' -Schwere $schwere -Titel $titel -Beschreibung $beschreibung -Ort $e.Ort -Name $n -Wert $wert `
        -Aktion $aktion -Indikatoren $ind.ToArray() -Punkte $info.Punkte -Daten $daten -GemeldetRegistry @($e.Ort + '\' + $n) -GemeldetDatei $dateien
}

function Find-PersistenzUmgebung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$BenutzerSchluessel = 'HKCU:\Environment',
          [string]$SystemSchluessel = $script:PersistenzUmgebungSchluessel,
          [string[]]$ClsidWurzeln = @('HKCU:\Software\Classes\CLSID', 'HKLM:\SOFTWARE\Classes\CLSID'))
    foreach ($paar in @(@($BenutzerSchluessel, $true), @($SystemSchluessel, $false))) {
        if ([string]::IsNullOrEmpty([string]$paar[0])) { continue }
        foreach ($w in (Get-PersistenzRegWerte -Pfad ([string]$paar[0]))) {
            try { Find-PersistenzUmgebungWert -Kontext $Kontext -RegWert $w -Benutzer:([bool]$paar[1]) -ClsidWurzeln $ClsidWurzeln }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A2 Umgebung' -Element ('Wert ' + [string]$w.Schluessel + '\' + [string]$w.Name) -Fehler $_ }
        }
    }
}

function Find-PersistenzUmgebungWert {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$RegWert, [switch]$Benutzer,
          [string[]]$ClsidWurzeln = @('HKCU:\Software\Classes\CLSID', 'HKLM:\SOFTWARE\Classes\CLSID'))
    $mu = Get-PersistenzMuster
    $n = [string]$RegWert.Name; $wert = [string]$RegWert.Wert; $ort = [string]$RegWert.Schluessel
    $kat = $null; $schwere = $null; $titel = $null; $text = $null; $punkte = 0
    $ind = New-Object System.Collections.Generic.List[string]
    $zusatz = @{}
    $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $ort -Name $n
    $info = $null
    $oi = $script:PersistenzOI
    if ([string]::Equals($n, 'UserInitMprLogonScript', $oi)) {
        if ([string]::IsNullOrWhiteSpace($wert)) { return }
        $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $wert -SignaturImmer -Ersetzen (Get-PersistenzErsetzModus ([string]$RegWert.Art))
        $punkte = $info.Punkte
        foreach ($i in $info.Indikatoren) { $ind.Add($i) }
        $ind.Add('anmeldeskript')
        $kat = 'Anmeldeskript'; $schwere = 'Hoch'
        $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $ort -Name $n
        $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $ort -Name $n
        if ($info.Punkte -ge 10 -or $info.Tarnung -or $nutzlast) { $schwere = 'Kritisch' }
        $titel = 'Verstecktes Anmeldeskript (UserInitMprLogonScript)'
        $text = 'Unter ' + $ort + ' ist ein Anmeldeskript eingetragen. Windows fuehrt es bei jeder Anmeldung unsichtbar aus. Normale Heimrechner nutzen diesen Wert nicht; dateilose Loader nisten sich genau hier ein.'
        if ($info.Punkte -ge 10) { $text += ' Auffaellig: ' + $info.Beschreibung + '.' }
        if ($info.Tarnung) { $text += ' Getarnte Programmdatei: ' + ($info.TarnDateien -join ', ') + '.'; $ind.Add('getarnte-programmdatei') }
        if ($verweis) { $text += ' ' + $verweis }
        if ($nutzlast) { $ind.Add('liest-registry-nutzlast') }
    } elseif ([string]::Equals($n, 'windir', $oi) -or [string]::Equals($n, 'SystemRoot', $oi)) {
        $echt = ([Environment]::GetFolderPath('Windows', 'DoNotVerify')).TrimEnd('\')
        $aufgeloest = ([string](Get-PersistenzErsetzt -Wert $wert -Art ([string]$RegWert.Art))).Trim($script:WaechterAsciiLeerraum).TrimEnd('\')
        $versteckt = Get-PersistenzUnsichtbar $aufgeloest
        if (-not $Benutzer -and $versteckt.Codes.Count -eq 0 -and [string]::Equals($aufgeloest, $echt, $oi)) { return }
        $kat = 'Shell-Hijacking'; $schwere = 'Kritisch'; $ind.Add('umgebung-windir'); $ind.Add('uac-umgehung')
        $titel = 'Windows-Ordner umgeleitet (Umgebungsvariable ' + $n + ')'
        if ($Benutzer) {
            $text = 'In den Umgebungsvariablen der angemeldeten Person (' + $ort + ') ist "' + $n + '" gesetzt. Das ist nie normal: Damit kann ein Angreifer Windows-Aufgaben mit Adminrechten (z.B. die Aufgabe SilentCleanup) auf ein eigenes Programm umlenken und so die Benutzerkontensteuerung (UAC) umgehen.'
        } else {
            $text = 'Die Systemvariable "' + $n + '" zeigt auf "' + $versteckt.Anzeige + '" statt auf den echten Windows-Ordner "' + $echt + '". Programme mit Adminrechten wuerden dann Dateien aus diesem fremden Ordner laden.'
            if ([string]::Equals($n, 'windir', $oi)) { $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $ort -Name $n -Sollwert '%SystemRoot%' -SollwertArt ExpandString }
        }
        if ($versteckt.Codes.Count -gt 0) {
            $ind.Add('unsichtbare-zeichen-pfad')
            $text += ' Der Wert enthaelt unsichtbare Zeichen (' + ($versteckt.Codes -join ', ') + ') und sieht deshalb nur aus wie der echte Windows-Ordner.'
        }
    } elseif ($mu.DotNetEnv.IsMatch($n)) {
        $kat = 'DLL-Injektion'; $schwere = 'Kritisch'; $ind.Add('dotnet-umgebung')
        $titel = '.NET-Programme laden fremden Code (Umgebungsvariable ' + $n + ')'
        $text = 'Die Umgebungsvariable "' + $n + '" (' + $ort + ') sorgt dafuer, dass eine fremde DLL bzw. ein fremdes .NET-Programm in JEDES .NET-Programm geladen wird, auch in solche mit Adminrechten. Wert: "' + (Get-WaechterKurztext $wert 200) + '".'
        if ($n -match '(?i)_ENABLE_PROFILING$' -and [string]::Equals($wert.Trim($script:WaechterAsciiLeerraum), '0', [System.StringComparison]::Ordinal)) {
            $schwere = 'Hoch'; $zusatz.Deaktiviert = $true
            $text += ' Der Schalter steht derzeit auf 0 (aus), kann aber jederzeit wieder eingeschaltet werden.'
        }
        $dll = $null
        if ($n -match '(?i)^(?:COR|CORECLR)_PROFILER$') {
            $server = Get-PersistenzClsidServer -Clsid $wert -Wurzeln $ClsidWurzeln
            if ($null -ne $server) { $dll = $server.Pfad; $zusatz.ProfilerSchluessel = $server.Schluessel; $text += ' Die CLSID verweist auf die DLL "' + $server.Roh + '" (' + $server.Schluessel + ').' }
            else { $text += ' Die CLSID ist nicht registriert (kein Profiler-Programm gefunden).' }
        } elseif ($n -match '(?i)_PATH|STARTUP_HOOKS|ADDITIONAL_DEPS|SHARED_STORE') {
            $erster = ([string](Get-PersistenzErsetzt -Wert $wert -Art ([string]$RegWert.Art))).Split(';')[0].Trim([char[]]@([char]9, [char]32, [char]34))
            if ($erster) { $dll = ConvertTo-WaechterNormPfad $erster -OhneUmgebung }
        }
        if ($dll) {
            $zusatz.Ziel = $dll
            $dz = Get-PersistenzZugriff -Kontext $Kontext -Pfad $dll
            $zusatz.ZielExistiert = ($dz.Datei -or ($dz.NurOnline -and $dz.Existiert))
            if ($dz.Netzwerk) {
                $ind.Add('startet-aus-netz'); $zusatz.NetzPfade = [string[]]@($dll); $zusatz.NichtGeprueft = [string]$dz.Grund
                $text += ' ' + (Get-PersistenzNetzText @($dll)) + '.'
            } elseif ($dz.NichtPruefbar -or $dz.NurOnline) {
                $zusatz.NichtGeprueft = [string]$dz.Grund
                $md = Get-PersistenzMehrdeutigZusatz -Zugriff $dz -Was 'Die DLL'
                if ($null -ne $md) {
                    $ind.Add('mehrdeutiger-name'); $text += ' ' + $md.Text
                    foreach ($k in $md.Daten.Keys) { $zusatz[$k] = $md.Daten[$k] }
                } else { $text += ' Die DLL wurde nicht geprueft (' + $dz.Grund + ').' }
            } elseif ($dz.Datei -and -not (Test-WaechterAusgeschlossen -Pfad $dz.Normiert)) {
                $sig = Get-WaechterSignatur -Pfad $dz.Normiert
                $zusatz.SignaturStatus = [string]$sig.Status; if ($sig.Signierer) { $zusatz.Signierer = [string]$sig.Signierer }
                if ($sig.IstGueltig) { $text += ' Die DLL ist signiert von ' + (Get-WaechterSigniererName $sig.Signierer) + '; nur behalten, wenn Sie dieses Entwickler- oder Ueberwachungswerkzeug bewusst nutzen.' }
                elseif (Get-PersistenzUnsigniert $sig) { $text += ' Die DLL ist nicht gueltig signiert.' }
                elseif ($sig.NichtGeprueft -eq $true) { $text += ' Die DLL wurde nicht geprueft (' + $sig.Grund + ').' }
            }
        }
    } elseif ($mu.ComPlus.IsMatch($n)) {
        $kat = 'DLL-Injektion'; $schwere = 'Hoch'; $ind.Add('complus-umgebung')
        $titel = '.NET-Laufzeit umgestellt (Umgebungsvariable ' + $n + ')'
        $text = 'Die Umgebungsvariable "' + $n + '" (' + $ort + ') veraendert das Verhalten aller .NET-Programme. Angreifer nutzen das z.B., um mit COMPlus_ETWEnabled=0 die Ereignisprotokollierung (und damit Virenscanner-Einblicke) abzuschalten.'
    } elseif ([string]::Equals($n, 'PSModulePath', $oi)) {
        if (-not $Benutzer) { return }
        $standard = Get-PersistenzMenge @()
        $basen = [System.Collections.Generic.List[object]]::new()
        $dok = Get-PersistenzDokumenteOrdner
        if ($dok) { $basen.Add(@($dok)) }
        $profilOrdner = [Environment]::GetFolderPath('UserProfile', 'DoNotVerify')
        if ($profilOrdner) { $basen.Add(@($profilOrdner, 'Documents')) }
        foreach ($basis in $basen) {
            try {
                $b = [System.IO.Path]::Combine([string[]]$basis)
                [void]$standard.Add([System.IO.Path]::Combine($b, 'WindowsPowerShell', 'Modules').TrimEnd('\'))
                [void]$standard.Add([System.IO.Path]::Combine($b, 'PowerShell', 'Modules').TrimEnd('\'))
            } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A2 Umgebung' -Element ('Modulordner unter ' + (ConvertTo-WaechterAnzeigeText ([string]$basis[0]))) -Fehler $_ }
        }
        $fremd = [System.Collections.Generic.List[string]]::new()
        $netzTeile = [System.Collections.Generic.List[string]]::new()
        $gefaehrlich = [System.Collections.Generic.List[string]]::new()
        $andere = [System.Collections.Generic.List[string]]::new()
        $modulWert = [string](Get-PersistenzErsetzt -Wert $wert -Art ([string]$RegWert.Art))
        foreach ($teil in $modulWert.Split(';')) {
            $t = $teil.Trim([char[]]@([char]32, [char]9, [char]34)).TrimEnd('\')
            if (-not $t) { continue }
            if ($standard.Contains($t)) { continue }
            if (Test-WaechterNetzwerkPfad $t) { $netzTeile.Add($t); $fremd.Add($t); $gefaehrlich.Add($t); continue }
            if (Test-WaechterSystemPfad $t) { continue }
            $fremd.Add($t)
            if (Test-WaechterAblagePfad -Pfad $t) { $gefaehrlich.Add($t) } else { $andere.Add($t) }
        }
        if ($fremd.Count -eq 0) { return }
        $kat = 'PowerShell-Profil'; $schwere = 'Mittel'; $ind.Add('psmodulepath-benutzer')
        $titel = 'PowerShell laedt Module aus zusaetzlichen Ordnern'
        if ($gefaehrlich.Count -gt 0) {
            if ($gefaehrlich.Count -gt $netzTeile.Count) { $ind.Add('modulordner-ablageort') }
            $text = 'Der persoenliche Modulpfad (PSModulePath in ' + $ort + ') enthaelt Ordner, in die ohne Adminrechte geschrieben werden kann: ' + ($gefaehrlich -join ', ') + '. Dort abgelegte Module koennen gleichnamige Windows-Befehle ersetzen und bei jedem PowerShell-Start mitlaufen.'
            if ($andere.Count -gt 0) { $text += ' Weitere zusaetzliche Ordner: ' + ($andere -join ', ') + '.' }
        } else {
            $schwere = 'Info'
            $text = 'Der persoenliche Modulpfad (PSModulePath in ' + $ort + ') enthaelt zusaetzliche Ordner: ' + ($andere -join ', ') + '. PowerShell sucht auch dort nach Modulen. Das richten meist Entwickler oder Werkzeuge bewusst ein. Wenn du die Ordner nicht kennst, sieh nach, welche Module dort liegen.'
        }
        if ($netzTeile.Count -gt 0) {
            $schwere = 'Hoch'; $ind.Add('startet-aus-netz'); $zusatz.NetzPfade = [string[]]$netzTeile.ToArray(); $zusatz.NichtGeprueft = $script:WaechterNetzwerkPfadGrund
            $text += ' ' + (Get-PersistenzNetzText ([string[]]$netzTeile.ToArray())) + '.'
        }
    } else {
        if ($wert.Length -lt 100) { return }
        $istListe = $mu.Pfadliste.IsMatch($n)
        $a = Get-PersistenzNutzlastAnalyse -Kontext $Kontext -Wert $wert -MinKodiert 100 -Binaer:([string]::Equals([string]$RegWert.Art, 'Binary', [System.StringComparison]::Ordinal)) -MinBinaer 1024
        $kandidat = ($a.IstPE -or $a.Punkte -ge 25 -or (-not $istListe -and ($wert.Length -gt 1000 -or $a.IstKodiert -or $a.IstNutzlast)))
        if ($istListe -and $mu.BlobLauf.IsMatch($wert)) { $kandidat = $true }
        if (-not $kandidat) { return }
        $leser = Get-PersistenzLeser -Kontext $Kontext -Art Wert -Schluessel $ort -Name $n
        $punkte = $a.Punkte
        foreach ($i in $a.Indikatoren) { $ind.Add($i) }
        $ind.Add('registry-nutzlast')
        $kat = 'Registry-Nutzlast'; $schwere = 'Hoch'
        if ($a.IstPE -or $a.DekodiertPunkte -ge 25 -or $a.RohPunkte -ge 50 -or $leser.Count -gt 0) { $schwere = 'Kritisch' }
        $titel = 'Versteckte Daten in der Umgebungsvariable "' + $n + '"'
        $text = 'In ' + $ort + ' steht unter "' + $n + '" ein Block aus ' + $wert.Length + ' Zeichen. Normale Umgebungsvariablen enthalten kurze Pfade oder Einstellungen. Dateilose Schadsoftware legt hier ihren Code ab (ein bekannter Name dafuer ist "UserCache"). ' + ($a.Merkmale -join ' ')
        if ($leser.Count -gt 0) { $text += ' Diese Daten werden von einem Autostart gelesen: ' + (Get-PersistenzLeserText $leser) + '.'; $ind.Add('von-autostart-gelesen') }
    }
    if ($null -eq $kat) { return }
    $daten = Get-PersistenzDaten -Info $info -Wert $wert -MitWertHash -Zusatz $zusatz
    $daten.Quelle = 'Umgebungsvariablen'
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie $kat -Schwere $schwere -Titel $titel -Beschreibung $text.Trim($script:WaechterAsciiLeerraum) -Ort $ort -Name $n -Wert $wert `
        -Aktion $aktion -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten -GemeldetRegistry @($ort + '\' + $n)
}

function Find-PersistenzClsidNutzlast {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
          [string[]]$Wurzeln = @('HKCU:\Software\Classes\CLSID', 'HKCU:\Software\Classes\WOW6432Node\CLSID'), [int]$MaxFunde = 20)
    $anzahl = 0
    foreach ($w in $Wurzeln) {
        foreach ($c in (Get-WaechterRegistryUnterschluessel -Pfad $w)) {
            if ($anzahl -ge $MaxFunde) { return }
            try {
                $e = Get-PersistenzClsidEintrag -Schluessel ($w + '\' + $c) -Clsid $c
                foreach ($f in (Find-PersistenzClsidBewertung -Kontext $Kontext -Eintrag $e)) { $anzahl++; $f }
            } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A3 CLSID-Nutzlasten' -Element ('Schluessel ' + $w + '\' + $c) -Fehler $_ }
        }
    }
}

function Find-PersistenzClsidSchluessel {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Schluessel, [string]$Clsid = '')
    Find-PersistenzClsidBewertung -Kontext $Kontext -Eintrag (Get-PersistenzClsidEintrag -Schluessel $Schluessel -Clsid $Clsid)
}

function New-PersistenzClsidEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [string]$Clsid = '', [AllowNull()][object[]]$Werte = @(), [bool]$HatServer = $false)
    if (-not $Clsid) { $Clsid = $Schluessel.Substring($Schluessel.LastIndexOf([char]'\') + 1) }
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($x in $Werte) { if ($null -ne $x) { $liste.Add($x) } }
    return [pscustomobject]@{ Schluessel = $Schluessel; Clsid = $Clsid; Werte = $liste; HatServer = $HatServer }
}

function Get-PersistenzClsidEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [string]$Clsid = '')
    $mu = Get-PersistenzMuster
    $werte = [System.Collections.Generic.List[object]]::new()
    foreach ($x in (Get-PersistenzRegWerte -Pfad $Schluessel)) { $werte.Add($x) }
    $hatServer = $false; $nr = 0
    foreach ($u in (Get-WaechterRegistryUnterschluessel -Pfad $Schluessel)) {
        if ($mu.ServerSchluessel.IsMatch($u)) { $hatServer = $true }
        if (++$nr -gt 20) { continue }
        foreach ($x in (Get-PersistenzRegWerte -Pfad ($Schluessel + '\' + $u))) { $werte.Add($x) }
    }
    return (New-PersistenzClsidEintrag -Schluessel $Schluessel -Clsid $Clsid -Werte $werte -HatServer $hatServer)
}

function Find-PersistenzClsidBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $mu = Get-PersistenzMuster
    $Schluessel = [string]$Eintrag.Schluessel; $Clsid = [string]$Eintrag.Clsid; $hatServer = [bool]$Eintrag.HatServer
    $werte = $Eintrag.Werte; if ($null -eq $werte) { $werte = @() }
    $kand = [System.Collections.Generic.List[object]]::new()
    $zeichen = 0; $bytes = 0; $pe = $false; $maxPunkte = 0; $nurText = $true
    $ind = New-Object System.Collections.Generic.List[string]
    $merk = New-Object System.Collections.Generic.List[string]
    foreach ($x in $werte) {
        if ($x.Laenge -lt 256) { continue }
        $binaer = [string]::Equals([string]$x.Art, 'Binary', [System.StringComparison]::Ordinal)
        $blobName = ($mu.BlobName.IsMatch($x.Name) -and $x.Laenge -ge 1024)
        $a = Get-PersistenzNutzlastAnalyse -Kontext $Kontext -Wert $x.Wert -MinKodiert 256 -Binaer:$binaer -MinBinaer 2048
        $istKand = ($a.IstPE -or $a.IstNutzlast -or $blobName -or (-not $binaer -and $x.Laenge -gt 4096))
        if (-not $istKand) { continue }
        if ($binaer -or $a.IstPE -or $a.IstKodiert) { $nurText = $false }
        $kand.Add([pscustomobject]@{ RegWert = $x; Analyse = $a })
        $zeichen += $x.Laenge
        if ($a.Bytes -gt 0) { $bytes += $a.Bytes } else { $bytes += $x.Laenge }
        if ($a.IstPE) { $pe = $true }
        if ($a.Punkte -gt $maxPunkte) { $maxPunkte = $a.Punkte }
        foreach ($i in $a.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
        foreach ($m in $a.Merkmale) { if (-not $merk.Contains($m) -and $merk.Count -lt 4) { $merk.Add($m) } }
    }
    if ($kand.Count -eq 0) { return }
    $leser = Get-PersistenzLeser -Kontext $Kontext -Art Schluessel -Schluessel $Schluessel
    foreach ($k in $kand) {
        foreach ($l in (Get-PersistenzLeser -Kontext $Kontext -Art Wert -Schluessel $k.RegWert.Schluessel -Name $k.RegWert.Name)) { $leser.Add($l) }
    }
    $loaderGuid = [string]::Equals($Clsid, $script:PersistenzLoaderClsid, $script:PersistenzOI)
    $gefaelscht = Get-PersistenzGuidGefaelscht -Guid $Clsid
    $nurLangerText = ($nurText -and $maxPunkte -lt 10)
    if ($nurLangerText) { $ind.Add('clsid-langer-text') } else { $ind.Add('clsid-nutzlast') }
    $basis = 'Hoch'; if ($hatServer) { $basis = 'Mittel' }
    $zu = 0; if ($gefaelscht) { $zu++; $ind.Add('gefaelschte-clsid') }
    if ($nurText) {
        $kritisch = ($loaderGuid -or $leser.Count -gt 0)
        $loader = Get-PersistenzLoaderTreffer $ind.ToArray()
        if ($nurLangerText) { $schwere = Get-PersistenzSchwere -Basis 'Mittel' -Zuschlaege $zu -KritischErlaubt:$kritisch }
        else { $schwere = Get-PersistenzSchwere -Basis 'Hoch' -Punkte $maxPunkte -Zuschlaege $zu -Loader:$loader -KritischErlaubt:$kritisch }
    } else {
        $kritisch = ($loaderGuid -or $pe -or $maxPunkte -ge 50 -or $bytes -gt 32768 -or $leser.Count -gt 0)
        $schwere = Get-PersistenzSchwere -Basis $basis -Punkte $maxPunkte -Zuschlaege $zu -KritischErlaubt:$kritisch
    }
    if ($kritisch) { $schwere = 'Kritisch' }
    if ($nurText) {
        $text = 'Unter ' + $Schluessel + ' liegen ' + $kand.Count + ' Werte mit zusammen ' + $zeichen + ' Zeichen lesbarem Text. Ein normaler COM-Eintrag enthaelt nur kurze Angaben wie einen Programmpfad, so lange Texte sind an diesem Ort ungewoehnlich.'
        if (-not $hatServer) { $text += ' Der Eintrag hat keinen Programmverweis (InprocServer32/LocalServer32): Windows startet darueber nichts, er speichert nur Daten.' }
    } else {
        $text = 'Unter ' + $Schluessel + ' liegen ' + $kand.Count + ' Werte mit zusammen ' + $zeichen + ' Zeichen kodierter Daten. Ein normaler COM-Eintrag enthaelt nur kurze Angaben wie einen Programmpfad. So grosse Datenbloecke sind typisch fuer dateilose Schadsoftware, die ihr Programm versteckt in der Registry ablegt.'
        if (-not $hatServer) { $text += ' Der Eintrag hat keinen Programmverweis (InprocServer32/LocalServer32) - er dient also nur als Versteck.' }
    }
    if ($loaderGuid) { $text += ' Das ist die CLSID eines bekannten dateilosen Loaders: ' + $script:PersistenzLoaderClsid + '.'; $ind.Add('loader-clsid') }
    elseif ($gefaelscht) { $text += ' Die Kennung ' + $Clsid + ' sieht ausgedacht aus (aufsteigende Zeichenfolgen).' }
    if ($merk.Count -gt 0) { $text += ' ' + ($merk -join ' ') }
    if ($leser.Count -gt 0) { $text += ' Die Daten werden von einem Autostart gelesen: ' + (Get-PersistenzLeserText $leser) + '.'; $ind.Add('von-autostart-gelesen') }
    elseif ($nurLangerText) { $text += ' Auffaellige Befehle hat der Waechter darin nicht gefunden. Wenn du das zugehoerige Programm kennst, ist der Eintrag vermutlich harmlos.' }
    elseif ($nurText) { $text += ' Der Text enthaelt auffaellige Befehle. Wenn du das zugehoerige Programm nicht kennst, entferne den Eintrag.' }
    $wertText = ('{0} Werte, {1} Zeichen' -f $kand.Count, $zeichen)
    $namen = New-Object System.Collections.Generic.List[string]
    foreach ($k in $kand) { $namen.Add($k.RegWert.Schluessel + '\' + $k.RegWert.Name) }
    $daten = @{ Clsid = $Clsid; AnzahlWerte = $kand.Count; Zeichen = $zeichen; Bytes = $bytes; WertNamen = ($namen.GetRange(0, [Math]::Min(10, $namen.Count)) -join '; '); Quelle = 'CLSID' }
    $gemeldet = @($Schluessel) + $namen.ToArray()
    $titel = 'Versteckte Daten in COM-Eintrag ' + $Clsid; if ($nurLangerText) { $titel = 'Langer Text in COM-Eintrag ' + $Clsid }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Registry-Nutzlast' -Schwere $schwere -Titel $titel -Beschreibung $text `
        -Ort $Schluessel -Name '' -Wert $wertText -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $Schluessel) `
        -Indikatoren $ind.ToArray() -Punkte $maxPunkte -Daten $daten -GemeldetRegistry $gemeldet
}

function Find-PersistenzRunWerte {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Schluessel, [AllowNull()][string]$FreigabeSchluessel)
    $fest = $PSBoundParameters.ContainsKey('FreigabeSchluessel')
    foreach ($e in (Get-PersistenzRunEintraege -Schluessel $Schluessel)) {
        try { Find-PersistenzRunWertBewertung -Kontext $Kontext -Eintrag $e -FreigabeSchluessel $FreigabeSchluessel -FreigabeFest:$fest }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A4 Run-Schluessel' -Element ('Wert ' + [string]$e.Ort + '\' + [string]$e.Name) -Fehler $_ }
    }
}

function Find-PersistenzRunWertBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag,
          [AllowNull()][string]$FreigabeSchluessel, [switch]$FreigabeFest)
    $mu = Get-PersistenzMuster
    $fs = $FreigabeSchluessel
    if (-not $FreigabeFest) { $fs = Get-PersistenzFreigabeOrt -Schluessel $Eintrag.Ort }
    $deaktiviert = Get-PersistenzDeaktiviert -FreigabeSchluessel $fs -Name $Eintrag.Name
    $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $Eintrag.Befehl -Ersetzen (Get-PersistenzEintragModus $Eintrag)
    $mindest = 'Info'; if ($mu.WindowsNtWindows.IsMatch($Eintrag.Ort)) { $mindest = 'Mittel' }
    $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $Eintrag.Ort -Name $Eintrag.Name
    $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $Eintrag.Ort -Name $Eintrag.Name
    $u = Get-PersistenzAutostartUrteil -Info $info -Deaktiviert:$deaktiviert -MindestBasis $mindest
    if ($null -eq $u -and -not $nutzlast) { return }
    $ind = New-Object System.Collections.Generic.List[string]
    $gruende = New-Object System.Collections.Generic.List[string]
    $schwere = 'Mittel'; $punkte = $info.Punkte
    if ($null -ne $u) { foreach ($i in $u.Indikatoren) { $ind.Add($i) }; foreach ($g in $u.Gruende) { $gruende.Add($g) }; $schwere = $u.Schwere; $punkte = $u.Punkte }
    if ($verweis) { $gruende.Add($verweis) }
    if ($nutzlast) { $schwere = 'Kritisch'; $ind.Add('liest-registry-nutzlast') }
    if ($deaktiviert) { $ind.Add('deaktiviert') }
    $art = $Eintrag.Ort.Substring($Eintrag.Ort.LastIndexOf([char]'\') + 1)
    $text = 'Unter ' + $Eintrag.Ort + ' startet der Eintrag "' + $Eintrag.Name + '" automatisch (' + $art + '): ' + (Get-WaechterKurztext $Eintrag.Befehl 300) + '. ' + ($gruende -join ' ')
    if ((Get-WaechterSchwereRang $schwere) -le (Get-WaechterSchwereRang 'Niedrig') -and $punkte -lt 10) {
        if ($ind.Contains('ziel-fehlt')) { $text += ' Der Eintrag bewirkt nichts mehr und kann entfernt werden.' }
        else { $text += ' Wenn Sie dieses Programm selbst installiert haben und kennen, ist der Eintrag unbedenklich; sonst entfernen.' }
    }
    $daten = Get-PersistenzDaten -Info $info -Wert $Eintrag.Befehl -MitWertHash -Zusatz @{ Deaktiviert = [bool]$deaktiviert; Quelle = 'Run-Schluessel' }
    $dateien = @(); if ($info.Ziel -and $info.ZielExistiert -and -not $info.Tarnung -and -not $info.ZielIstInterpreter -and -not $info.ZielWindowsPfad) { $dateien = @($info.Ziel) }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Registry' -Schwere $schwere -Titel ('Autostart-Eintrag "' + $Eintrag.Name + '"') -Beschreibung $text.Trim($script:WaechterAsciiLeerraum) `
        -Ort $Eintrag.Ort -Name $Eintrag.Name -Wert $Eintrag.Befehl -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $Eintrag.Ort -Name $Eintrag.Name) `
        -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten -GemeldetRegistry @($Eintrag.Ort + '\' + $Eintrag.Name) -GemeldetDatei $dateien
}

function Find-PersistenzKonsolenAutoRun {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Schluessel)
    $p = @{}; if ($PSBoundParameters.ContainsKey('Schluessel')) { $p.Schluessel = $Schluessel }
    foreach ($e in (Get-PersistenzAutoRunEintraege @p)) {
        try { Find-PersistenzKonsolenAutoRunBewertung -Kontext $Kontext -Eintrag $e }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A13 Konsolen-AutoRun' -Element ('Wert ' + [string]$e.Ort + '\' + [string]$e.Name) -Fehler $_ }
    }
}

function Find-PersistenzKonsolenAutoRunBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $mu = Get-PersistenzMuster
    $e = $Eintrag
    $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $e.Befehl -SignaturImmer -Ersetzen (Get-PersistenzEintragModus $e) -DurchCmd
    $ind = New-Object System.Collections.Generic.List[string]
    foreach ($i in $info.Indikatoren) { $ind.Add($i) }
    $ind.Add('konsolen-autorun')
    $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $e.Ort -Name $e.Name
    $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $e.Ort -Name $e.Name
    $werkzeug = ($mu.Konsolenwerkzeug.IsMatch([string]$info.Ziel) -or $mu.Konsolenwerkzeug.IsMatch($e.Befehl) -or $mu.Konsolenaufruf.IsMatch($e.Befehl))
    $sig = $info.Signatur
    if ($null -eq $sig -and $info.ZielLesbar -and $info.ZielWindowsPfad -and -not $info.ZielIstInterpreter -and -not $info.ZielIstSkript -and -not (Test-WaechterAusgeschlossen -Pfad ([string]$info.Ziel))) {
        $sig = Get-WaechterSignatur -Pfad ([string]$info.Ziel)
    }
    $signiertSystem = ($info.ZielExistiert -and ($info.ZielWindowsPfad -or $info.ZielProgrammPfad) -and -not $info.ZielBenutzerPfad -and -not $info.ZielIstInterpreter -and -not $info.ZielIstSkript -and $null -ne $sig -and $sig.IstGueltig)
    $basis = 'Hoch'; if ($signiertSystem) { $basis = 'Mittel' }
    $schwere = $basis
    $text = 'Unter ' + $e.Ort + ' ist ein AutoRun-Befehl eingetragen: ' + (Get-WaechterKurztext $e.Befehl 300) + '. Er laeuft bei JEDEM Start der Eingabeaufforderung (cmd.exe) mit, auch wenn Programme sie unsichtbar im Hintergrund starten.'
    if ($info.Tarnung -or $nutzlast -or $info.Loader -or $info.Verschachtelt -eq $true) {
        $schwere = 'Kritisch'
        if ($info.Punkte -ge 10) { $text += ' Auffaellig: ' + $info.Beschreibung + '.' }
        if ($info.Tarnung) { $text += ' Getarnte Programmdatei: ' + ($info.TarnDateien -join ', ') + '.'; $ind.Add('getarnte-programmdatei') }
        if ($nutzlast) { $ind.Add('liest-registry-nutzlast') }
    } elseif ($info.Punkte -ge 10) {
        $schwere = Get-PersistenzSchwere -Basis $basis -Punkte $info.Punkte -Loader:$info.Loader
        $text += ' Auffaellig: ' + $info.Beschreibung + '.'
    } elseif ($werkzeug) {
        $schwere = 'Niedrig'
        $text += ' Es handelt sich offenbar um ein bekanntes Konsolenwerkzeug (z.B. Clink oder Anaconda) ohne auffaellige Befehle. Wenn Sie es selbst eingerichtet haben, ist alles in Ordnung.'
    } elseif ($signiertSystem) {
        $text += ' Das Programm ist gueltig signiert und liegt im Windows- oder Programme-Ordner. Wenn du den Eintrag nicht selbst eingerichtet hast, entferne ihn.'
    }
    if ($verweis) { $text += ' ' + $verweis }
    $daten = Get-PersistenzDaten -Info $info -Wert $e.Befehl -MitWertHash -Zusatz @{ Quelle = 'Command Processor' }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Konsolen-AutoRun' -Schwere $schwere -Titel 'Befehl bei jedem Start der Eingabeaufforderung (AutoRun)' `
        -Beschreibung $text -Ort $e.Ort -Name $e.Name -Wert $e.Befehl -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $e.Ort -Name $e.Name) `
        -Indikatoren $ind.ToArray() -Punkte $info.Punkte -Daten $daten -GemeldetRegistry @($e.Ort + '\' + $e.Name)
}

function Find-PersistenzProfile {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Pfade)
    if ($null -eq $Pfade) {
        $Pfade = (Get-PersistenzProfilPfade -Kontext $Kontext).ToArray()
        foreach ($pfad in (Get-PersistenzProfilPfade -Kontext $Kontext -NurOnline)) {
            $n = [System.IO.Path]::GetFileName($pfad)
            $text = 'Das PowerShell-Profil ' + $pfad + ' laeuft bei jedem Start von PowerShell automatisch mit. Es liegt nur online (z.B. OneDrive-Platzhalter); der Waechter hat es nicht geoeffnet, weil schon das Lesen es herunterlaedt (' + $script:WaechterNurOnlineGrund + '). Bitte selbst nachsehen, was darin steht.'
            $empf = 'Das Profil (Pfad siehe oben) in einem Editor oeffnen und pruefen. Unbekannte Befehle entfernen oder die Datei loeschen, wenn Sie kein Profil eingerichtet haben. Danach erneut scannen.'
            Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'PowerShell-Profil' -Schwere 'Hoch' -Titel ('PowerShell-Profil nicht pruefbar (' + $n + ')') -Beschreibung $text `
                -Ort $pfad -Name $n -Wert '' -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren @('powershell-profil', 'nicht-auswertbar', 'nur-online') -Punkte 50 `
                -Daten @{ Quelle = 'PowerShell-Profil'; NichtGeprueft = $script:WaechterNurOnlineGrund } -Empfehlung $empf -GemeldetDatei @($pfad)
        }
    }
    foreach ($pfad in $Pfade) {
        try {
            $roh = Get-PersistenzSkriptText -Kontext $Kontext -Pfad $pfad
            if ([string]::IsNullOrWhiteSpace($roh)) { continue }
            $text = Get-PersistenzProfilBereinigt -Text $roh
            $enc = Get-PersistenzEncText -Text $text
            if ($enc) { $text = $text + "`n" + $enc }
            $bw = Test-WaechterBefehl -Text $text
            $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $pfad -Name ([System.IO.Path]::GetFileName($pfad))
            $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $pfad -Name ([System.IO.Path]::GetFileName($pfad))
            if ($bw.Punkte -lt 25 -and -not $nutzlast) { continue }
            $schwere = 'Hoch'
            if ($bw.Punkte -ge 50 -or $nutzlast) { $schwere = 'Kritisch' }
            $ind = New-Object System.Collections.Generic.List[string]
            foreach ($i in $bw.Indikatoren) { $ind.Add($i) }
            $ind.Add('powershell-profil')
            $beschreibung = 'Das PowerShell-Profil ' + $pfad + ' laeuft bei jedem Start von PowerShell automatisch mit.'
            if ($bw.Punkte -ge 10) { $beschreibung += ' Es enthaelt auffaellige Befehle: ' + $bw.Beschreibung + '.' }
            if ($verweis) { $beschreibung += ' ' + $verweis }
            if ($nutzlast) { $ind.Add('liest-registry-nutzlast') }
            $daten = Get-PersistenzDateiDaten -Daten @{ Quelle = 'PowerShell-Profil' } -Pfad $pfad
            Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'PowerShell-Profil' -Schwere $schwere -Titel ('Auffaelliges PowerShell-Profil (' + [System.IO.Path]::GetFileName($pfad) + ')') `
                -Beschreibung $beschreibung -Ort $pfad -Name ([System.IO.Path]::GetFileName($pfad)) -Wert '' -Aktion (New-WaechterAktion -Typ Datei -Pfad $pfad) `
                -Indikatoren $ind.ToArray() -Punkte $bw.Punkte -Daten $daten -GemeldetDatei @($pfad)
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A13 PowerShell-Profile' -Element ('Datei ' + [string]$pfad) -Fehler $_ }
    }
}

function Find-PersistenzAutostartOrdner {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Ordner, [AllowNull()][string]$FreigabeSchluessel)
    $z = Get-PersistenzZustand -Kontext $Kontext
    $orte = [System.Collections.Generic.List[object]]::new()
    if ($PSBoundParameters.ContainsKey('Ordner')) { foreach ($o in $Ordner) { $orte.Add([pscustomobject]@{ Ordner = $o; Freigabe = $FreigabeSchluessel; Alle = $false }) } }
    else { foreach ($o in (Get-PersistenzAutostartOrdner)) { $orte.Add($o) } }
    foreach ($o in $orte) {
        $opfad = [string]$o.Ordner
        if ([string]::IsNullOrWhiteSpace($opfad)) { continue }
        $inhalt = $null
        try { $inhalt = Get-PersistenzAutostartDateien -Kontext $Kontext -Ordner $opfad }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A5 Autostart-Ordner' -Element ('Ordner ' + $opfad) -Fehler $_; continue }
        if ($null -ne $inhalt.Wurzel) {
            try { Find-PersistenzAutostartOrdnerOffen -Kontext $Kontext -Ordner $opfad -Pruefung $inhalt.Wurzel }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A5 Autostart-Ordner' -Element ('Ordner ' + $opfad) -Fehler $_ }
            continue
        }
        foreach ($f in $inhalt.Dateien) {
            try { Find-PersistenzAutostartDatei -Kontext $Kontext -Datei $f -FreigabeSchluessel $o.Freigabe }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A5 Autostart-Ordner' -Element ('Datei ' + $f.FullName) -Fehler $_ }
        }
        foreach ($l in $inhalt.Links) {
            try { Find-PersistenzAutostartLink -Kontext $Kontext -Link $l }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A5 Autostart-Ordner' -Element ('Link ' + [string]$l.Pfad) -Fehler $_ }
        }
        foreach ($m in $inhalt.Mehrdeutig) {
            try { Find-PersistenzAutostartMehrdeutig -Kontext $Kontext -Eintrag $m -FreigabeSchluessel $o.Freigabe }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A5 Autostart-Ordner' -Element ('Datei ' + (ConvertTo-WaechterAnzeigeText ([string]$m.Pfad))) -Fehler $_ }
        }
        if ($inhalt.NurOnline -gt 0) {
            $text = ('Im Autostart-Ordner "{0}" liegen {1} Dateien nur online (z.B. OneDrive-Platzhalter). Windows laedt und oeffnet sie beim Anmelden. Der Waechter hat sie nicht geoeffnet, weil schon das Lesen sie herunterlaedt ({2}). Bitte selbst nachsehen, was dort liegt.' -f $opfad, $inhalt.NurOnline, $script:WaechterNurOnlineGrund)
            $empf = 'Den Autostart-Ordner oeffnen (Windows-Taste + R, shell:startup bzw. shell:common startup) und die Dateien dort pruefen. Unbekannte Dateien loeschen. Danach erneut scannen.'
            Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ordner' -Schwere 'Hoch' -Titel 'Nicht gepruefte Dateien im Autostart-Ordner (nur online)' `
                -Beschreibung $text -Ort $opfad -Name '' -Wert '' -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren @('nicht-auswertbar', 'nur-online') -Punkte 50 `
                -Daten @{ Quelle = 'Autostart-Ordner'; Anzahl = [int]$inhalt.NurOnline; NichtGeprueft = $script:WaechterNurOnlineGrund } -Empfehlung $empf
        }
    }
}

function Find-PersistenzAutostartOrdnerOffen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][psobject]$Pruefung)
    $z = Get-PersistenzZustand -Kontext $Kontext
    $schl = $Ordner.TrimEnd('\')
    $grund = [string]$Pruefung.Grund
    $empf = 'Pruefen Sie, wer den Autostart-Ordner verlegt hat. In Firmennetzen kann eine Ordnerumleitung gewollt sein - fragen Sie im Zweifel Ihre IT. Sonst den Speicherort des Ordners wiederherstellen (Eigenschaften, Pfad, Standard wiederherstellen). Danach erneut scannen.'
    if ($Pruefung.IstNetzwerk) {
        if ($z.NetzOrdner.Contains($schl)) { return }
        [void]$z.NetzOrdner.Add($schl)
        if (-not $grund) { $grund = $script:WaechterNetzwerkPfadGrund }
        $ziel = [string]$Pruefung.NetzZiel; if (-not $ziel) { $ziel = $schl }
        $text = 'Der Autostart-Ordner "' + $schl + '" liegt im Netz. Windows oeffnet beim Anmelden alles darin. ' + (Get-PersistenzNetzText @($ziel)) + '. Der Ordner wurde deshalb nicht durchsucht (' + $grund + ').'
        Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ordner' -Schwere 'Hoch' -Titel 'Autostart-Ordner liegt im Netz' -Beschreibung $text `
            -Ort $schl -Name '' -Wert '' -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren @('startet-aus-netz', 'autostart-ordner-netz') -Punkte 50 `
            -Daten @{ Quelle = 'Autostart-Ordner'; NetzPfade = [string[]]@($ziel); NichtGeprueft = $grund } -Empfehlung $empf
        return
    }
    if (-not $grund) { $grund = $script:WaechterNichtPruefbarGrund }
    $text = 'Der Weg zum Autostart-Ordner "' + $schl + '" laesst sich nicht pruefen (' + $grund + '). Windows oeffnet beim Anmelden alles darin; der Waechter hat den Ordner deshalb nicht geoeffnet. Bitte selbst nachsehen, wohin er fuehrt und was dort liegt.'
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ordner' -Schwere 'Hoch' -Titel 'Autostart-Ordner nicht pruefbar' -Beschreibung $text `
        -Ort $schl -Name '' -Wert '' -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren @('nicht-auswertbar', 'autostart-ordner-offen') -Punkte 50 `
        -Daten @{ Quelle = 'Autostart-Ordner'; NichtGeprueft = $grund } -Empfehlung $empf
}

function Find-PersistenzAutostartMehrdeutig {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag, [AllowNull()][string]$FreigabeSchluessel)
    $pfad = [string]$Eintrag.Pfad
    if ($pfad.Length -eq 0) { return }
    $name = [string]$Eintrag.Name
    if ($name.Length -eq 0) { $name = $pfad.Substring($pfad.TrimEnd('\').LastIndexOf([char]'\') + 1) }
    $istOrdner = ($Eintrag.IstOrdner -eq $true)
    $grund = [string]$Eintrag.Grund; if (-not $grund) { $grund = $script:WaechterNichtPruefbarGrund }
    $exakt = [string]$Eintrag.ExaktPfad; if (-not $exakt) { $exakt = [string](Get-PersistenzExaktPfad $pfad) }
    $anzeige = ConvertTo-WaechterAnzeigeText $name
    $nachbar = Get-PersistenzOhneMehrdeutigEnde $name
    $attr = 0; if ($null -ne $Eintrag.PSObject.Properties['Attribute'] -and $null -ne $Eintrag.Attribute) { $attr = [int]$Eintrag.Attribute }
    $versteckt = (($attr -band 2) -ne 0)
    $deaktiviert = $false
    if (-not $istOrdner) { $deaktiviert = Get-PersistenzDeaktiviert -FreigabeSchluessel $FreigabeSchluessel -Name $name }
    $ind = [System.Collections.Generic.List[string]]::new()
    $ind.Add('mehrdeutiger-name'); $ind.Add('nicht-auswertbar')
    $art = 'Datei'; $nom = 'die Datei'; $akk = 'die Datei'; $er = 'Sie'; $ihn = 'sie'; $anderes = 'eine andere Datei'
    if ($istOrdner) { $art = 'Ordner'; $nom = 'der Ordner'; $akk = 'den Ordner'; $er = 'Er'; $ihn = 'ihn'; $anderes = 'einen anderen Ordner' }
    $titel = $art + ' mit mehrdeutigem Namen im Autostart-Ordner: ' + $anzeige
    $text = 'Im Autostart-Ordner liegt ' + $nom + ' "' + $anzeige + '". Windows oeffnet beim Anmelden jede Datei in diesem Ordner. Der Name ist nicht eindeutig (' + $grund + '): Ueber diesen Namen oeffnen Windows und andere Programme ' + $anderes
    if ($nachbar.Length -gt 0 -and -not [string]::Equals($nachbar, $name, [System.StringComparison]::Ordinal)) { $text += ' (hier "' + (ConvertTo-WaechterAnzeigeText $nachbar) + '")' }
    if ($istOrdner) { $text += '. Der Waechter hat ihn deshalb nicht durchsucht - so verstecken Angreifer Dateien vor Pruefwerkzeugen. Sieh bitte selbst nach, was darin liegt.' }
    else { $text += '. Der Waechter hat deshalb keine der beiden geprueft - so verstecken Angreifer Programme vor Pruefwerkzeugen. Sieh bitte selbst nach, was dort liegt.' }
    if ($Eintrag.IstLink -eq $true) { $ind.Add('link-im-autostart'); $text += ' ' + $er + ' ist ein Link; sein Ziel wurde nicht geprueft.' }
    if ($Eintrag.NurOnline -eq $true) { $ind.Add('nur-online'); $text += ' ' + $er + ' liegt nur online.' }
    if ($versteckt) { $ind.Add('versteckte-datei'); $text += ' ' + $er + ' ist versteckt.' }
    if ($deaktiviert) { $ind.Add('deaktiviert'); $text += ' Der Eintrag ist im Task-Manager deaktiviert und startet derzeit nicht.' }
    $empf = 'Oeffne den Autostart-Ordner (Windows-Taste + R, dann shell:startup bzw. shell:common startup eingeben) und sieh nach, was "' + $anzeige + '" ist. Kennst du ' + $akk + ' nicht, loesche ' + $ihn + '. Der Explorer schafft das bei solchen Namen oft nicht; den genauen Pfad findest du in den Details des Funds (ExaktPfad). Danach erneut scannen.'
    $daten = @{ Quelle = 'Autostart-Ordner'; NichtGeprueft = $grund; IstOrdner = $istOrdner; MehrdeutigePfade = [string[]]@($pfad); NurOnline = ($Eintrag.NurOnline -eq $true); Deaktiviert = [bool]$deaktiviert }
    if ($exakt) { $daten.ExaktPfad = $exakt }
    if ($null -ne $Eintrag.PSObject.Properties['IstLink'] -and $null -ne $Eintrag.IstLink) { $daten.IstLink = [bool]$Eintrag.IstLink }
    $gemeldet = [System.Collections.Generic.List[string]]::new(); $gemeldet.Add($pfad); if ($exakt) { $gemeldet.Add($exakt) }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ordner' -Schwere 'Hoch' -Titel $titel -Beschreibung $text -Ort $pfad -Name $name -Wert '' `
        -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren $ind.ToArray() -Punkte 50 -Daten $daten -Empfehlung $empf -GemeldetDatei $gemeldet.ToArray()
}

function Find-PersistenzAutostartLink {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Link)
    $pfad = [string]$Link.Pfad
    $name = $pfad; $pos = $pfad.TrimEnd('\').LastIndexOf([char]'\'); if ($pos -ge 0) { $name = $pfad.TrimEnd('\').Substring($pos + 1) }
    $ziel = [string]$Link.Ziel
    $art = 'Link'; if ([string]::Equals([string]$Link.Typ, 'Junction', [System.StringComparison]::OrdinalIgnoreCase)) { $art = 'Verzeichnisverbindung (Junction)' }
    elseif ($Link.IstOrdner) { $art = 'symbolischer Ordner-Link' } else { $art = 'symbolischer Link' }
    $ind = [System.Collections.Generic.List[string]]::new()
    $gruende = [System.Collections.Generic.List[string]]::new()
    $zusatz = @{ Quelle = 'Autostart-Ordner'; LinkTyp = [string]$Link.Typ; LinkZiel = $ziel }
    $info = $null; $schwere = 'Mittel'; $punkte = 25
    if ($Link.IstNetzwerk) {
        $netz = [string]$Link.NetzZiel; if (-not $netz) { $netz = $ziel }
        $grund = [string]$Link.Grund; if (-not $grund) { $grund = $script:WaechterNetzwerkPfadGrund }
        $schwere = 'Hoch'; $punkte = 50; $ind.Add('startet-aus-netz'); $ind.Add('link-im-autostart')
        $gruende.Add((Get-PersistenzNetzText @($netz)) + '.')
        $zusatz.NetzPfade = [string[]]@($netz); $zusatz.NichtGeprueft = $grund
    } elseif (-not $Link.Pruefbar) {
        $grund = [string]$Link.Grund; if (-not $grund) { $grund = $script:WaechterNichtPruefbarGrund }
        $schwere = 'Hoch'; $punkte = 50; $ind.Add('nicht-auswertbar'); $ind.Add('link-im-autostart')
        $gruende.Add('Das Ziel des Links laesst sich nicht pruefen (' + $grund + '): ' + (Get-WaechterKurztext $ziel 200) + '. Der Waechter folgt dem Link deshalb nicht - bitte selbst nachsehen.')
        $zusatz.NichtGeprueft = $grund
    } elseif ($Link.IstOrdner) {
        return
    } else {
        $ind.Add('link-im-autostart')
        $gruende.Add('Normalerweise liegen hier nur Verknuepfungen; ein symbolischer Link ist ungewoehnlich (Anlegen braucht Administratorrechte).')
        if ($ziel -match '^(?:[a-zA-Z]:\\|\\\\)') {
            $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Datei $ziel -SignaturImmer
            $u = Get-PersistenzAutostartUrteil -Info $info -MindestBasis 'Mittel'
            if ($null -ne $u) {
                foreach ($i in $u.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
                foreach ($g in $u.Gruende) { $gruende.Add($g) }
                $schwere = Get-WaechterMaxSchwere @($schwere, $u.Schwere); $punkte = [Math]::Max($punkte, [int]$u.Punkte)
            }
        }
    }
    $text = 'Im Autostart-Ordner liegt der ' + $art + ' "' + $name + '" auf "' + (Get-WaechterKurztext $ziel 200) + '". Windows oeffnet beim Anmelden das Ziel. ' + ($gruende -join ' ')
    $empf = 'Den Link "' + $name + '" im Autostart-Ordner loeschen, wenn Sie ihn nicht selbst angelegt haben (nur den Link, nicht das Ziel). Danach erneut scannen.'
    $daten = Get-PersistenzDaten -Info $info -Zusatz $zusatz
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ordner' -Schwere $schwere -Titel ('Link im Autostart-Ordner: ' + $name) -Beschreibung $text.Trim([char[]]@([char]32)) `
        -Ort $pfad -Name $name -Wert $ziel -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten -Empfehlung $empf -GemeldetDatei @($pfad)
}

function Get-PersistenzIniWert {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '' }
    $v = $Text.Trim([char[]]@([char]32, [char]9))
    if ($v.Length -ge 2) {
        $a = [int]$v[0]; $e = [int]$v[$v.Length - 1]
        if (($a -eq 34 -and $e -eq 34) -or ($a -eq 39 -and $e -eq 39)) { $v = $v.Substring(1, $v.Length - 2) }
    }
    return $v
}

function Get-PersistenzUrlDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $erg = [pscustomobject]@{ Adressen = ([System.Collections.Generic.List[string]]::new()); Symbole = ([System.Collections.Generic.List[string]]::new()); Fehler = $null }
    $r = Read-WaechterTextDatei -Pfad $Pfad -MaxBytes 65536
    if ($r.NichtGeprueft) { $erg.Fehler = [string]$r.Grund; return $erg }
    if ($r.ZuGross) { $erg.Fehler = 'Datei zu gross fuer eine Internetverknuepfung'; return $erg }
    if ($r.IstBinaer) { $erg.Fehler = 'keine Textdatei'; return $erg }
    if ($null -ne $r.Fehler -or $null -eq $r.Text) { $erg.Fehler = [string]$r.Fehler; if (-not $erg.Fehler) { $erg.Fehler = 'nicht lesbar' }; return $erg }
    $mu = Get-PersistenzMuster
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $abschnitt = ''
    foreach ($zeile in $r.Text.Split([char[]]@([char]13, [char]10))) {
        if ($zeile.Length -eq 0) { continue }
        $a = $mu.IniAbschnitt.Match($zeile)
        if ($a.Success) { $abschnitt = $a.Groups['a'].Value.Trim([char[]]@([char]32, [char]9)); continue }
        $breit = [string]::Equals($abschnitt, 'InternetShortcut.W', $oi)
        if (-not ($abschnitt.Length -eq 0 -or $breit -or [string]::Equals($abschnitt, 'InternetShortcut', $oi))) { continue }
        $liste = $erg.Adressen
        $m = $mu.UrlZeile.Match($zeile)
        if (-not $m.Success) { $m = $mu.IconZeile.Match($zeile); $liste = $erg.Symbole }
        if (-not $m.Success) { continue }
        $v = Get-PersistenzIniWert $m.Groups['u'].Value
        if ($v.Length -eq 0) { continue }
        if (-not $liste.Contains($v)) { $liste.Add($v) }
        if ($breit -and $v.IndexOf([char]'+') -ge 0) {
            $u7 = $null
            try { $u7 = [System.Text.Encoding]::UTF7.GetString([System.Text.Encoding]::GetEncoding(28591).GetBytes($v)) } catch { $u7 = $null }
            if ($u7 -and -not $liste.Contains($u7)) { $liste.Add($u7) }
        }
    }
    return $erg
}

function Get-PersistenzSymbolNetz {
    param([AllowNull()][string]$Symbol)
    if ([string]::IsNullOrWhiteSpace($Symbol)) { return $null }
    $s = $Symbol.Trim([char[]]@([char]32, [char]9, [char]34))
    $k = $s.LastIndexOf([char]',')
    if ($k -gt 0 -and $s.Substring($k + 1).Trim([char[]]@([char]32, [char]9)) -match '^-?\d+$') { $s = $s.Substring(0, $k).Trim([char[]]@([char]32, [char]9, [char]34)) }
    if ($s.Length -eq 0) { return $null }
    if (Test-WaechterNetzwerkPfad $s) { return $s }
    return $null
}

function Find-PersistenzAutostartDatei {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][System.IO.FileInfo]$Datei, [AllowNull()][string]$FreigabeSchluessel)
    $pfad = $Datei.FullName
    if (Test-WaechterAusgeschlossen -Pfad $pfad) { return }
    $name = $Datei.Name
    $oi = $script:PersistenzOI
    $endung = ''; try { $endung = $Datei.Extension.ToLowerInvariant() } catch { $endung = '' }
    $versteckt = (([int]$Datei.Attributes -band 2) -ne 0)
    $deaktiviert = Get-PersistenzDeaktiviert -FreigabeSchluessel $FreigabeSchluessel -Name $name
    $zg = Get-PersistenzZugriff -Kontext $Kontext -Pfad $pfad
    $ind = [System.Collections.Generic.List[string]]::new()
    $gruende = [System.Collections.Generic.List[string]]::new()
    $zusatz = @{ Deaktiviert = [bool]$deaktiviert; Quelle = 'Autostart-Ordner' }
    $info = $null; $u = $null; $titel = 'Datei im Autostart-Ordner: ' + $name; $wert = ''
    $schwere = $null; $punkte = 0; $aktionPfad = $null; $empf = $null
    if (-not $zg.Datei) {
        $grund = [string]$zg.Grund; if (-not $grund) { $grund = $script:WaechterNichtPruefbarGrund }
        $md = Get-PersistenzMehrdeutigZusatz -Zugriff $zg
        if ($zg.Netzwerk) { $ind.Add('startet-aus-netz'); $gruende.Add((Get-PersistenzNetzText @($pfad)) + '.'); $zusatz.NetzPfade = [string[]]@($pfad) }
        elseif ($null -ne $md) {
            $ind.Add('mehrdeutiger-name'); $ind.Add('nicht-auswertbar'); $gruende.Add($md.Text)
            foreach ($k in $md.Daten.Keys) { $zusatz[$k] = $md.Daten[$k] }
        }
        else { $ind.Add('nicht-auswertbar'); $gruende.Add('Die Datei konnte nicht geprueft werden (' + $grund + '). Der Waechter oeffnet sie deshalb nicht - bitte selbst nachsehen, was dort liegt.') }
        $zusatz.NichtGeprueft = $grund
        $schwere = 'Hoch'; $punkte = 50; $titel = 'Nicht pruefbare Datei im Autostart-Ordner: ' + $name
        $empf = 'Den Autostart-Ordner oeffnen (Windows-Taste + R, shell:startup bzw. shell:common startup) und "' + $name + '" pruefen. Kennen Sie die Datei nicht, loeschen. Danach erneut scannen.'
    } else {
        $np = [string]$zg.Normiert
        $aktionPfad = $np
        if ([string]::Equals($endung, '.lnk', $oi)) {
            $titel = 'Verknuepfung im Autostart-Ordner: ' + $name
            $l = Get-PersistenzVerknuepfung -Pfad $np
            if ($null -eq $l -or [string]::IsNullOrWhiteSpace($l.Ziel)) {
                $schwere = Get-PersistenzSchwere -Basis 'Mittel' -Punkte 25 -Zuschlaege ([int]$versteckt)
                $punkte = 25; $ind.Add('nicht-auswertbar')
                if ($null -eq $l) { $gruende.Add('Die Verknuepfung liess sich nicht lesen; was sie startet, ist unbekannt.') }
                else { $ind.Add('verknuepfung-ohne-dateiziel'); $gruende.Add('Die Verknuepfung zeigt auf kein Programm mit Dateipfad (z.B. eine App oder ein Systemobjekt); was genau startet, konnte nicht geprueft werden.') }
            } else {
                $wert = ('"' + $l.Ziel + '" ' + $l.Argumente).Trim([char[]]@([char]32, [char]9))
                $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $wert -Ersetzen Unklar
                $u = Get-PersistenzAutostartUrteil -Info $info -Deaktiviert:$deaktiviert -Versteckt:$versteckt
            }
            if ($null -ne $l) {
                $sym = Get-PersistenzSymbolNetz $l.Symbol
                if ($sym) {
                    $ind.Add('symbol-aus-netz'); $schwere = Get-WaechterMaxSchwere @([string]$schwere, 'Mittel'); $punkte = [Math]::Max($punkte, 25)
                    $gruende.Add('Das Symbol der Verknuepfung liegt im Netz ("' + (Get-WaechterKurztext $sym 200) + '"): Schon das Anzeigen des Ordners laedt es von dort und kann Ihre Windows-Anmeldedaten an diesen Rechner senden.')
                    $zusatz.SymbolNetz = $sym
                }
            }
        } elseif ([string]::Equals($endung, '.url', $oi) -or [string]::Equals($endung, '.website', $oi)) {
            $titel = 'Internetverknuepfung im Autostart-Ordner: ' + $name
            $ud = Get-PersistenzUrlDatei -Pfad $np
            if ($null -ne $ud.Fehler -or $ud.Adressen.Count -eq 0) {
                $warum = [string]$ud.Fehler; if (-not $warum) { $warum = 'keine Zeile URL=' }
                $schwere = Get-PersistenzSchwere -Basis 'Mittel' -Punkte 25 -Zuschlaege ([int]$versteckt)
                $punkte = 25; $ind.Add('nicht-auswertbar')
                $gruende.Add('Die Internetverknuepfung enthaelt keine auswertbare Adresse (' + $warum + '); was sie oeffnet, ist unbekannt.')
            } else {
                $zusatz.Adressen = [string[]]$ud.Adressen.ToArray()
                $besterRang = -2
                foreach ($adr in $ud.Adressen) {
                    $i = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $adr -Ersetzen Nein
                    $mind = 'Niedrig'; $extraInd = $null; $extraText = $null
                    $art = [string]$i.UrlArt
                    if ($art.Length -eq 0 -or [string]::Equals($art, 'Datei', [System.StringComparison]::Ordinal)) {
                        if ($i.Ziel -and (Get-PersistenzIstStartDatei $i.Ziel) -and ($i.ZielExistiert -or $i.ZielNichtPruefbar -or $i.ZielNurOnline -or $i.ZielNetzwerk)) {
                            $mind = 'Hoch'; $extraInd = 'url-startet-programm'
                            $extraText = 'Die Internetverknuepfung startet beim Anmelden ein Programm bzw. Skript: ' + [string]$i.ZielAnzeige + '.'
                        } elseif ($i.Ziel -and $i.ZielExistiert) {
                            $extraInd = 'url-oeffnet-datei'; $extraText = 'Die Internetverknuepfung oeffnet beim Anmelden eine Datei: ' + [string]$i.ZielAnzeige + '.'
                        }
                    } elseif ([string]::Equals($art, 'Protokoll', [System.StringComparison]::Ordinal)) {
                        $extraInd = 'url-protokoll'
                        $extraText = 'Die Internetverknuepfung oeffnet die Adresse "' + [string]$i.UrlSchema + ':" mit dem dafuer eingetragenen Programm'
                        if ($i.Ziel) { $extraText += ' (' + [string]$i.ZielAnzeige + ')' }
                        $extraText += '.'
                    }
                    $ui = Get-PersistenzAutostartUrteil -Info $i -Deaktiviert:$deaktiviert -Versteckt:$versteckt -MindestBasis $mind
                    $rang = -1; if ($null -ne $ui) { $rang = Get-WaechterSchwereRang $ui.Schwere }
                    if ($rang -le $besterRang) { continue }
                    $besterRang = $rang; $info = $i; $u = $ui; $wert = $adr
                    $zusatz.UrlIndikator = $extraInd; $zusatz.UrlText = $extraText
                }
                if ($zusatz.UrlIndikator) { $ind.Add([string]$zusatz.UrlIndikator) }
                if ($zusatz.UrlText) { $gruende.Add([string]$zusatz.UrlText) }
                $zusatz.Remove('UrlIndikator'); $zusatz.Remove('UrlText')
            }
            foreach ($s in $ud.Symbole) {
                $sym = Get-PersistenzSymbolNetz $s
                if (-not $sym) { continue }
                $ind.Add('symbol-aus-netz'); $schwere = Get-WaechterMaxSchwere @([string]$schwere, 'Mittel'); $punkte = [Math]::Max($punkte, 25)
                $gruende.Add('Das Symbol der Internetverknuepfung liegt im Netz ("' + (Get-WaechterKurztext $sym 200) + '"): Schon das Anzeigen des Ordners laedt es von dort und kann Ihre Windows-Anmeldedaten an diesen Rechner senden.')
                $zusatz.SymbolNetz = $sym
                break
            }
        } elseif ($script:PersistenzSkriptEndungen.Contains($endung)) {
            $titel = 'Skript im Autostart-Ordner: ' + $name
            $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Datei $pfad
            $u = Get-PersistenzAutostartUrteil -Info $info -Deaktiviert:$deaktiviert -Versteckt:$versteckt -MindestBasis 'Mittel'
        } else {
            $pe = Get-WaechterPEInfo -Pfad $np
            if ($pe.NichtGeprueft) {
                $grund = [string]$pe.Grund; if (-not $grund) { $grund = $script:WaechterNichtPruefbarGrund }
                $schwere = 'Hoch'; $punkte = 50; $ind.Add('nicht-auswertbar'); $zusatz.NichtGeprueft = $grund
                $gruende.Add('Die Datei konnte nicht geprueft werden (' + $grund + '). Der Waechter oeffnet sie deshalb nicht - bitte selbst nachsehen, was dort liegt.')
            } elseif ($pe.IstPE) {
                $titel = 'Programm direkt im Autostart-Ordner: ' + $name
                $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Datei $pfad -SignaturImmer
                $mindest = 'Info'
                if (-not $script:PersistenzPeEndungen.Contains($endung)) { $info.Tarnung = $true; if (-not $info.TarnDateien.Contains($pfad)) { $info.TarnDateien.Add($pfad) } }
                $sig = $info.Signatur
                if (-not (Get-PersistenzSignaturIstPE $sig)) {
                    $mindest = 'Hoch'; $ind.Add('nicht-auswertbar')
                    $st = 'nicht pruefbar'; if ($null -ne $sig -and $sig.Status) { $st = [string]$sig.Status }
                    $gruende.Add('Die digitale Signatur dieses Programms konnte nicht geprueft werden (' + $st + ').')
                } elseif (-not $sig.IstGueltig) { $mindest = 'Hoch' }
                $u = Get-PersistenzAutostartUrteil -Info $info -Deaktiviert:$deaktiviert -Versteckt:$versteckt -MindestBasis $mindest
            } else {
                $basis = 'Niedrig'; $p0 = 10
                if ($script:PersistenzAktivEndungen.Contains($endung)) {
                    $basis = 'Hoch'; $p0 = 50; $ind.Add('aktive-datei-im-autostart')
                    $gruende.Add('Dateien dieser Art (' + $endung + ') koennen beim Oeffnen Programme starten oder Inhalte von fremden Rechnern laden.')
                } elseif ($script:PersistenzMakroEndungen.Contains($endung)) {
                    $basis = 'Mittel'; $p0 = 25; $ind.Add('dokument-im-autostart')
                    $gruende.Add('Ein Office-Dokument (' + $endung + ') wird bei jeder Anmeldung geoeffnet; Dokumente dieser Art koennen Makros enthalten.')
                } elseif (Get-PersistenzIstStartDatei $pfad) {
                    $basis = 'Mittel'; $p0 = 25; $ind.Add('datei-im-autostart')
                    $gruende.Add('Dateien dieser Art (' + $endung + ') startet Windows wie ein Programm.')
                } else {
                    $ind.Add('datei-im-autostart')
                    $gruende.Add('Windows oeffnet sie bei jeder Anmeldung mit dem zugehoerigen Programm. Normalerweise liegen hier nur Verknuepfungen.')
                }
                if ($deaktiviert) { $gruende.Add('Der Eintrag ist im Task-Manager deaktiviert und startet derzeit nicht.') }
                $schwere = Get-PersistenzSchwere -Basis $basis -Punkte $p0 -Zuschlaege ([int]$versteckt) -Abschlaege ([int]$deaktiviert)
                $punkte = $p0
            }
        }
    }
    $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $pfad -Name $name
    if ($null -ne $u) {
        foreach ($i in $u.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
        foreach ($g in $u.Gruende) { $gruende.Add($g) }
        if ($null -eq $schwere) { $schwere = $u.Schwere } else { $schwere = Get-WaechterMaxSchwere @($schwere, $u.Schwere) }
        $punkte = [Math]::Max($punkte, [int]$u.Punkte)
    }
    if ($null -eq $schwere -and -not $nutzlast) { return }
    if ($null -eq $schwere) { $schwere = 'Mittel' }
    if ($versteckt) { $ind.Add('versteckte-datei') }
    if ($deaktiviert) { $ind.Add('deaktiviert') }
    $text = 'Im Autostart-Ordner liegt "' + (Get-PersistenzUnsichtbar $name).Anzeige + '". Windows oeffnet beim Anmelden jede Datei in diesem Ordner.'
    if ($wert) { $text += ' Gestartet wird: ' + (Get-WaechterKurztext $wert 300) + '.' }
    if ($gruende.Count -gt 0) { $text += ' ' + ($gruende -join ' ') }
    if ($versteckt) { $text += ' Die Datei ist versteckt.' }
    if ($nutzlast) { $schwere = 'Kritisch'; $ind.Add('liest-registry-nutzlast'); $text += ' ' + (Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $pfad -Name $name) }
    $daten = Get-PersistenzDaten -Info $info -Zusatz $zusatz
    $aktion = New-WaechterAktion -Typ Keine
    $dateien = [System.Collections.Generic.List[string]]::new()
    $dateien.Add($pfad)
    if ($aktionPfad) {
        $daten = Get-PersistenzDateiDaten -Daten $daten -Pfad $aktionPfad
        $aktion = New-WaechterAktion -Typ Datei -Pfad $aktionPfad
        if ($null -ne $info -and $info.Ziel -and $info.ZielExistiert -and -not $info.Tarnung -and -not $info.ZielIstInterpreter -and -not $info.ZielWindowsPfad -and -not $dateien.Contains([string]$info.Ziel)) { $dateien.Add([string]$info.Ziel) }
    }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ordner' -Schwere $schwere -Titel $titel -Beschreibung $text.Trim([char[]]@([char]32)) -Ort $pfad -Name $name `
        -Wert $wert -Aktion $aktion -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten -Empfehlung $empf -GemeldetDatei $dateien.ToArray()
}

function Find-PersistenzOrdnerUmleitung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
          [string]$BenutzerSchluessel = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders',
          [string]$SystemSchluessel = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders')
    $z = Get-PersistenzZustand -Kontext $Kontext
    $pruef = @(
        @($BenutzerSchluessel, 'Startup', [Environment]::GetFolderPath('UserProfile', 'DoNotVerify'), '%USERPROFILE%\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup'),
        @($SystemSchluessel, 'Common Startup', (Get-WaechterGemeinsamerOrdner -Art ProgramData), '%ProgramData%\Microsoft\Windows\Start Menu\Programs\Startup')
    )
    foreach ($p in $pruef) {
        if ([string]::IsNullOrEmpty([string]$p[0])) { continue }
        try {
            $w = Get-PersistenzRegWert -Pfad $p[0] -Name $p[1]
            if ($null -eq $w -or [string]::IsNullOrWhiteSpace($w.Wert)) { continue }
            $ziel = ([string](Get-PersistenzErsetzt -Wert $w.Wert -Art $w.Art)).Trim([char[]]@([char]32, [char]9, [char]34)).TrimEnd('\')
            $basis = ([string]$p[2]).TrimEnd('\')
            $netz = Test-WaechterNetzwerkPfad $ziel
            if (-not $netz -and [string]::IsNullOrEmpty($basis)) { throw ('Vergleichsordner fuer "' + $p[1] + '" nicht ermittelbar') }
            if (-not $netz -and $ziel.StartsWith($basis + '\', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            $schwere = 'Mittel'; $punkte = 0
            $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('autostart-umgeleitet')
            $zusatz = @{ Quelle = 'User Shell Folders'; Ziel = $ziel }
            $text = 'Der Autostart-Ordner "' + $p[1] + '" wurde umgeleitet nach "' + $ziel + '" (' + $w.Schluessel + '). Alles in diesem Ordner startet bei der Anmeldung.'
            if ($basis) { $text += ' Normal ist ein Ordner unter "' + $basis + '".' }
            if ($netz) {
                $schwere = 'Hoch'; $punkte = 50; $ind.Add('startet-aus-netz'); $ind.Add('autostart-ordner-netz')
                $text += ' ' + (Get-PersistenzNetzText @($ziel)) + '. Der Ordner wurde nicht durchsucht. In Firmennetzen kann eine Ordnerumleitung gewollt sein - fragen Sie im Zweifel Ihre IT.'
                $zusatz.NetzPfade = [string[]]@($ziel); $zusatz.NichtGeprueft = $script:WaechterNetzwerkPfadGrund
                [void]$z.NetzOrdner.Add($ziel)
            }
            $daten = Get-PersistenzDaten -Wert $w.Wert -MitWertHash -Zusatz $zusatz
            Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ordner' -Schwere $schwere -Titel ('Autostart-Ordner umgeleitet (' + $p[1] + ')') -Beschreibung $text `
                -Ort $w.Schluessel -Name $p[1] -Wert $w.Wert -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $w.Schluessel -Name $p[1] -Sollwert $p[3] -SollwertArt ExpandString) `
                -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten -GemeldetRegistry @($w.Schluessel + '\' + $p[1])
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A5 Ordner-Umleitung' -Element ('Wert ' + [string]$p[0] + '\' + [string]$p[1]) -Fehler $_ }
    }
}

function Find-PersistenzAufgaben {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][object[]]$Aufgaben, [switch]$OhneTaskCache)
    if ($null -eq $Aufgaben) { $Aufgaben = Get-PersistenzAufgabenListe -Kontext $Kontext }
    foreach ($t in $Aufgaben) {
        if ($null -eq $t) { continue }
        try { Find-PersistenzAufgabeVerdacht -Kontext $Kontext -Aufgabe $t }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A6 Geplante Aufgaben' -Element ('Aufgabe ' + [string]$t.TaskPath + [string]$t.TaskName) -Fehler $_ }
    }
    if ($OhneTaskCache) { return }
    if ($Kontext.IstAdmin) { Find-PersistenzAufgabenCache -Kontext $Kontext }
    else { Get-PersistenzHinweis -Kontext $Kontext -Text 'Persistenz: Versteckte Aufgaben im TaskCache nur mit Adminrechten pruefbar (uebersprungen).' }
}

function Find-PersistenzAufgabeVerdacht {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][object]$Aufgabe)
    $tp = [string]$Aufgabe.TaskPath; if (-not $tp) { $tp = '\' }
    $tn = [string]$Aufgabe.TaskName
    $ort = $tp + $tn
    $ms = ($tp -like '\Microsoft\*')
    $aktionen = Get-PersistenzAufgabeAktionen -Aufgabe $Aufgabe
    if ($aktionen.Count -eq 0) { return }
    $versteckt = $false; try { $versteckt = [bool]$Aufgabe.Settings.Hidden } catch { }
    $deaktiviert = [string]::Equals([string]$Aufgabe.State, 'Disabled', [System.StringComparison]::OrdinalIgnoreCase)
    $hoechste = $false; try { $hoechste = [string]::Equals([string]$Aufgabe.Principal.RunLevel, 'Highest', [System.StringComparison]::OrdinalIgnoreCase) } catch { }
    $aufgabeModus = 'Ja'; if (Test-PersistenzAufgabeSystemkonto $Aufgabe) { $aufgabeModus = 'System' }
    $bestSchwere = $null; $bestInfo = $null; $punkte = 0
    $vOrt = $null
    $gruende = [System.Collections.Generic.List[string]]::new()
    $ind = [System.Collections.Generic.List[string]]::new()
    $werte = [System.Collections.Generic.List[string]]::new()
    $dateien = [System.Collections.Generic.List[string]]::new()
    $netzPfade = [System.Collections.Generic.List[string]]::new()
    $mdPfade = [System.Collections.Generic.List[string]]::new(); $mdExakt = [System.Collections.Generic.List[string]]::new(); $mdGrund = $null
    foreach ($a in $aktionen) {
        $werte.Add($a.Befehl)
        $schwere = $null
        if ([string]::Equals([string]$a.Art, 'ComHandler', [System.StringComparison]::Ordinal)) {
            $server = Get-PersistenzClsidServer -Clsid $a.ClassId -Systemkonto:([string]::Equals($aufgabeModus, 'System', [System.StringComparison]::Ordinal))
            if ($null -eq $server -or $server.Pfade.Count -eq 0) { continue }
            $dll = $null; $sz = $null; $benutzer = $false; $sig = $null
            foreach ($sp in $server.Pfade) {
                $sz1 = Get-PersistenzZugriff -Kontext $Kontext -Pfad $sp
                $ben1 = Test-WaechterBenutzerPfad $sp
                if (-not $ben1 -and -not $server.Hkcu -and -not $sz1.Netzwerk -and -not $sz1.Mehrdeutig) { continue }
                $sig1 = $null
                if ($sz1.Datei -and -not (Test-WaechterAusgeschlossen -Pfad $sz1.Normiert)) { $sig1 = Get-WaechterSignatur -Pfad $sz1.Normiert }
                if (-not $sz1.Netzwerk -and $null -ne $sig1 -and $sig1.IstGueltig -and $sig1.IstBekannt -and -not $server.Hkcu) { continue }
                $dll = $sp; $sz = $sz1; $benutzer = $ben1; $sig = $sig1; break
            }
            if ($null -eq $dll) { continue }
            $schwere = 'Hoch'
            if ($sz.Netzwerk) {
                $gruende.Add('Die Aufgabe startet eine COM-Komponente (' + $server.Schluessel + '). ' + (Get-PersistenzNetzText @($dll)) + '.')
                if (-not $ind.Contains('startet-aus-netz')) { $ind.Add('startet-aus-netz') }
                $netzPfade.Add([string]$dll)
            } elseif ($benutzer) {
                $gruende.Add('Die Aufgabe startet eine COM-Komponente, deren DLL im Benutzerordner liegt: ' + $dll + ' (' + $server.Schluessel + ').')
                $ind.Add('comhandler-benutzerpfad')
            } else {
                $gruende.Add('Die Aufgabe startet eine COM-Komponente: ' + $dll + ' (' + $server.Schluessel + ').')
            }
            if ($server.Hkcu) { $schwere = 'Kritisch'; $ind.Add('com-ueberschreibung'); $gruende.Add('Die COM-Registrierung wurde im Benutzerprofil (HKCU) ueberschrieben - typisch fuer COM-Hijacking.') }
            if (Get-PersistenzUnsigniert $sig) { $gruende.Add('Die DLL ist nicht gueltig signiert.') }
            elseif (-not $sz.Netzwerk -and ($sz.NichtPruefbar -or $sz.NurOnline)) {
                $md = Get-PersistenzMehrdeutigZusatz -Zugriff $sz -Was 'Die DLL der COM-Komponente'
                if ($null -ne $md) {
                    $gruende.Add($md.Text)
                    if (-not $ind.Contains('mehrdeutiger-name')) { $ind.Add('mehrdeutiger-name') }
                    foreach ($mp in $md.Daten.MehrdeutigePfade) { if (-not $mdPfade.Contains([string]$mp)) { $mdPfade.Add([string]$mp) } }
                    if ($md.Daten.ExaktPfad -and -not $mdExakt.Contains([string]$md.Daten.ExaktPfad)) { $mdExakt.Add([string]$md.Daten.ExaktPfad) }
                    if (-not $mdGrund) { $mdGrund = [string]$md.Daten.NichtGeprueft }
                } else { $gruende.Add('Die DLL wurde nicht geprueft (' + $sz.Grund + ').') }
                if (-not $ind.Contains('nicht-auswertbar')) { $ind.Add('nicht-auswertbar') }
            }
            if (-not $sz.Netzwerk) { $dateien.Add($dll) }
        } else {
            $wahl = $null
            foreach ($info in (Get-PersistenzBefehlInfoLesarten -Kontext $Kontext -Befehl $a.Befehl -Ersetzen $aufgabeModus)) {
                $benutzerDatei = $false
                foreach ($d in $info.Dateien) { if (Test-WaechterBenutzerPfad $d) { $benutzerDatei = $true; break } }
                if ($ms -and ($info.ZielWindowsPfad -or $info.ZielIstInterpreter -or -not $info.ZielGerootet) -and $info.Punkte -lt 25 -and -not $info.Tarnung -and -not $benutzerDatei) { continue }
                if ($ms -and -not $info.ZielExistiert -and $info.Punkte -lt 10 -and -not $benutzerDatei) { continue }
                $u = Get-PersistenzAutostartUrteil -Info $info -Deaktiviert:$deaktiviert -Versteckt:($versteckt -and -not $ms)
                if ($null -eq $u) { continue }
                $s = $u.Schwere
                if ([Array]::IndexOf([string[]]$u.Indikatoren, 'unsigniert-benutzerpfad') -ge 0) { $s = Get-WaechterMaxSchwere @($s, 'Hoch') }
                if ($info.ZielIstSkriptHost -and $info.Punkte -ge 50) { $s = 'Kritisch' }
                $nachahmung = ($tn -match '(?i)microsoft|windows|google|update|onedrive|defender' -and -not $ms -and $info.ZielBenutzerPfad -and (Get-PersistenzUnsigniert $info.Signatur))
                if ($nachahmung) { $s = Get-WaechterMaxSchwere @($s, 'Hoch') }
                if ($null -eq $wahl -or (Get-WaechterSchwereRang $s) -gt (Get-WaechterSchwereRang $wahl.Schwere)) {
                    $wahl = [pscustomobject]@{ Info = $info; Urteil = $u; Schwere = $s; Nachahmung = $nachahmung }
                }
            }
            if ($null -eq $wahl) { continue }
            $info = $wahl.Info; $u = $wahl.Urteil; $schwere = $wahl.Schwere
            if ($info.Verschachtelt -eq $true -and ($null -eq $vOrt -or [string]::Equals($vOrt, 'Argument', [System.StringComparison]::Ordinal))) {
                $vOrt = [string]$info.VerschachteltOrt; if (-not $vOrt) { $vOrt = 'Ziel' }
            }
            if ($wahl.Nachahmung) {
                $ind.Add('nachahmung')
                $gruende.Add('Der Name "' + $tn + '" klingt nach einem bekannten Hersteller, das Programm liegt aber unsigniert in einem Benutzerordner.')
            }
            foreach ($i in $u.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
            foreach ($g in $u.Gruende) { if (-not $gruende.Contains($g)) { $gruende.Add($g) } }
            if ($u.Punkte -gt $punkte) { $punkte = $u.Punkte }
            if ($null -eq $bestInfo) { $bestInfo = $info }
            if ($info.Netzwerk) { foreach ($np in $info.NetzPfade) { if (-not $netzPfade.Contains($np)) { $netzPfade.Add($np) } } }
            if ($info.Ziel -and $info.ZielExistiert -and -not $info.Tarnung -and -not $info.ZielIstInterpreter -and -not $info.ZielWindowsPfad) { $dateien.Add($info.Ziel) }
        }
        if ($null -ne $schwere -and ($null -eq $bestSchwere -or (Get-WaechterSchwereRang $schwere) -gt (Get-WaechterSchwereRang $bestSchwere))) { $bestSchwere = $schwere }
    }
    $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $ort -Name $tn
    if ($null -eq $bestSchwere -and -not $nutzlast) { return }
    $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $ort -Name $tn
    if ($verweis) { $gruende.Add($verweis) }
    if ($nutzlast) { $bestSchwere = 'Kritisch'; $ind.Add('liest-registry-nutzlast') }
    $ausloeser = Get-PersistenzAufgabeAusloeser -Aufgabe $Aufgabe
    $text = 'Die geplante Aufgabe "' + $ort + '" startet: ' + (Get-WaechterKurztext ($werte -join ' | ') 300) + '.'
    if ($ausloeser.Count -gt 0) { $text += ' Ausloeser: ' + ($ausloeser -join ', ') + '.' }
    if ($versteckt -and -not $ms) { $text += ' Die Aufgabe ist als versteckt markiert.'; $ind.Add('versteckte-aufgabe') }
    if ($hoechste) { $text += ' Sie laeuft mit hoechsten Rechten.' }
    $text += ' ' + ($gruende -join ' ')
    $zusatz = @{ Quelle = 'Geplante Aufgabe'; Deaktiviert = [bool]$deaktiviert; Versteckt = [bool]$versteckt; HoechsteRechte = [bool]$hoechste; Ausloeser = ($ausloeser -join ', ') }
    if ($netzPfade.Count -gt 0) { $zusatz.NetzPfade = [string[]]$netzPfade.ToArray(); $zusatz.NichtGeprueft = $script:WaechterNetzwerkPfadGrund }
    try { if ($Aufgabe.Author) { $zusatz.Autor = [string]$Aufgabe.Author } } catch { }
    $daten = Get-PersistenzDaten -Info $bestInfo -Zusatz $zusatz
    if ($null -ne $vOrt) { $daten.VerschachteltOrt = $vOrt }
    if ($mdPfade.Count -gt 0) {
        $alle = [System.Collections.Generic.List[string]]::new()
        if ($null -ne $daten['MehrdeutigePfade']) { foreach ($mp in @($daten['MehrdeutigePfade'])) { $alle.Add([string]$mp) } }
        foreach ($mp in $mdPfade) { if (-not $alle.Contains($mp)) { $alle.Add($mp) } }
        $daten.MehrdeutigePfade = [string[]]$alle.ToArray()
        if (-not $daten['ExaktPfad'] -and $mdExakt.Count -gt 0) { $daten.ExaktPfad = $mdExakt[0] }
        if ($mdExakt.Count -gt 1 -or ($daten['ExaktPfad'] -and $mdExakt.Count -gt 0 -and -not [string]::Equals([string]$daten['ExaktPfad'], $mdExakt[0], [System.StringComparison]::Ordinal))) {
            $ex = [System.Collections.Generic.List[string]]::new()
            if ($null -ne $daten['ExaktPfade']) { foreach ($x in @($daten['ExaktPfade'])) { $ex.Add([string]$x) } } elseif ($daten['ExaktPfad']) { $ex.Add([string]$daten['ExaktPfad']) }
            foreach ($x in $mdExakt) { if (-not $ex.Contains($x)) { $ex.Add($x) } }
            $daten.ExaktPfade = [string[]]$ex.ToArray()
        }
        if (-not $daten['NichtGeprueft'] -and $mdGrund) { $daten.NichtGeprueft = $mdGrund }
    }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Geplante Aufgabe' -Schwere $bestSchwere -Titel ('Geplante Aufgabe "' + $tn + '"') -Beschreibung $text.Trim($script:WaechterAsciiLeerraum) `
        -Ort $ort -Name $tn -Wert ($werte -join ' | ') -Aktion (New-WaechterAktion -Typ GeplanteAufgabe -Pfad $tp -Name $tn) -Indikatoren $ind.ToArray() `
        -Punkte $punkte -Daten $daten -GemeldetAufgabe @($ort) -GemeldetDatei $dateien.ToArray()
}

function Find-PersistenzAufgabenCache {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$Wurzel = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree')
    $stapel = New-Object System.Collections.Generic.Stack[string]
    $stapel.Push('')
    $n = 0
    while ($stapel.Count -gt 0 -and $n -lt 5000) {
        $rel = $stapel.Pop(); $n++
        $pfad = $Wurzel; if ($rel) { $pfad = $Wurzel + '\' + $rel }
        $k = Open-WaechterRegistrySchluessel -Pfad $pfad
        if ($null -eq $k) { continue }
        $id = $null; $sd = $null; $unter = @(); $gelesen = $false
        try { $id = $k.GetValue('Id', $null); $sd = $k.GetValue('SD', $null); $unter = $k.GetSubKeyNames(); $gelesen = $true }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A6 TaskCache' -Element ('Schluessel ' + $pfad) -Fehler $_ }
        finally { $k.Close() }
        foreach ($u in $unter) { if ($rel) { $stapel.Push($rel + '\' + $u) } else { $stapel.Push($u) } }
        if (-not $gelesen -or -not $rel -or $null -eq $id -or $null -ne $sd) { continue }
        $ordner = '\'; $name = $rel
        $pos = $rel.LastIndexOf([char]'\')
        if ($pos -ge 0) { $ordner = '\' + $rel.Substring(0, $pos) + '\'; $name = $rel.Substring($pos + 1) }
        if (Test-WaechterGemeldet -Kontext $Kontext -Art Aufgabe -Schluessel ($ordner + $name) -Schwere 'Hoch') { continue }
        $text = 'Die geplante Aufgabe "' + $ordner + $name + '" hat keine Sicherheitsbeschreibung (Wert SD fehlt unter ' + $pfad + '). Dadurch ist sie in der Aufgabenplanung unsichtbar, laeuft aber trotzdem. Diese Tarntechnik wird von Angreifern genutzt.'
        Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Geplante Aufgabe' -Schwere 'Hoch' -Titel ('Unsichtbare geplante Aufgabe "' + $name + '"') -Beschreibung $text `
            -Ort ($ordner + $name) -Name $name -Wert ('TaskCache ohne SD: ' + $pfad) -Aktion (New-WaechterAktion -Typ GeplanteAufgabe -Pfad $ordner -Name $name) `
            -Indikatoren @('aufgabe-ohne-sd') -Daten @{ Quelle = 'TaskCache'; Schluessel = $pfad } -GemeldetAufgabe @($ordner + $name)
    }
}

function New-PersistenzComEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [string]$Clsid = '', [AllowNull()][string[]]$Unterschluessel = @(),
          [AllowNull()][object[]]$Werte = @(), [bool]$HklmVorhanden = $false)
    if (-not $Clsid) { $Clsid = $Schluessel.Substring($Schluessel.LastIndexOf([char]'\') + 1) }
    $unter = [string[]]@(); if ($null -ne $Unterschluessel) { $unter = [string[]]$Unterschluessel }
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($x in $Werte) { if ($null -ne $x) { $liste.Add($x) } }
    return [pscustomobject]@{ Schluessel = $Schluessel; Clsid = $Clsid; Unterschluessel = $unter; Werte = $liste; HklmVorhanden = $HklmVorhanden }
}

function Get-PersistenzComEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [string]$Clsid = '', [Parameter(Mandatory = $true)][string]$HklmWurzel)
    $mu = Get-PersistenzMuster
    if (-not $Clsid) { $Clsid = $Schluessel.Substring($Schluessel.LastIndexOf([char]'\') + 1) }
    $unter = Get-WaechterRegistryUnterschluessel -Pfad $Schluessel
    $werte = [System.Collections.Generic.List[object]]::new()
    foreach ($u in $unter) {
        $v = $null
        if ($mu.ServerSchluessel.IsMatch($u)) { $v = Get-PersistenzRegWert -Pfad ($Schluessel + '\' + $u) -Name '' }
        elseif ([string]::Equals($u, 'TreatAs', $script:PersistenzOI)) { $v = Get-PersistenzRegWert -Pfad ($Schluessel + '\TreatAs') -Name '' }
        if ($null -ne $v) { $werte.Add($v) }
    }
    foreach ($s in @($Schluessel, ($Schluessel + '\InprocServer32'))) {
        $v = Get-PersistenzRegWert -Pfad $s -Name 'ScriptletURL'
        if ($null -ne $v) { $werte.Add($v) }
    }
    $hklm = Test-WaechterRegistrySchluessel -Pfad ($HklmWurzel + '\' + $Clsid)
    return (New-PersistenzComEintrag -Schluessel $Schluessel -Clsid $Clsid -Unterschluessel $unter -Werte $werte.ToArray() -HklmVorhanden $hklm)
}

function Get-PersistenzComWert {
    param([Parameter(Mandatory = $true)][psobject]$Eintrag, [Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    $ps = $null
    foreach ($w in $Eintrag.Werte) {
        if ($null -eq $w -or -not [string]::Equals([string]$w.Name, $Name, $script:PersistenzOI)) { continue }
        if ([string]::Equals([string]$w.Schluessel, $Pfad, $script:PersistenzOI)) { return $w }
        if ($null -eq $ps) { $ps = ConvertTo-WaechterPsRegPfad $Pfad; if ([string]::IsNullOrEmpty($ps)) { $ps = $Pfad } }
        if ([string]::Equals([string]$w.Schluessel, $ps, $script:PersistenzOI)) { return $w }
    }
    return $null
}

function Find-PersistenzComHijacking {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
          [string[]]$Wurzeln = @('HKCU:\Software\Classes\CLSID', 'HKCU:\Software\Classes\WOW6432Node\CLSID'),
          [string]$HklmWurzel = 'HKLM:\SOFTWARE\Classes\CLSID')
    foreach ($w in $Wurzeln) {
        foreach ($c in (Get-WaechterRegistryUnterschluessel -Pfad $w)) {
            $schl = $w + '\' + $c
            try {
                $e = Get-PersistenzComEintrag -Schluessel $schl -Clsid $c -HklmWurzel $HklmWurzel
                Find-PersistenzComBewertung -Kontext $Kontext -Eintrag $e
            } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A12 COM-Hijacking' -Element ('CLSID ' + [string]$c) -Fehler $_ }
        }
    }
}

function Find-PersistenzComBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $mu = Get-PersistenzMuster
    $schl = [string]$Eintrag.Schluessel; $c = [string]$Eintrag.Clsid
    $unter = $Eintrag.Unterschluessel
    $gruende = New-Object System.Collections.Generic.List[string]
    $ind = New-Object System.Collections.Generic.List[string]
    $schwere = $null; $info = $null; $serverWert = ''; $serverName = ''
    foreach ($u in $unter) {
        if ($mu.ServerSchluessel.IsMatch($u)) {
            $v = Get-PersistenzComWert -Eintrag $Eintrag -Pfad ($schl + '\' + $u) -Name ''
            if ($null -eq $v -or [string]::IsNullOrWhiteSpace($v.Wert)) { continue }
            $i = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $v.Wert -Ersetzen (Get-PersistenzErsetzModus ([string]$v.Art))
            $benutzer = ($i.ZielBenutzerPfad -and $i.ZielExistiert)
            $unsigniert = Get-PersistenzUnsigniert $i.Signatur
            if (($benutzer -and $unsigniert) -or $i.Tarnung -or $i.Punkte -ge 25) {
                $schwere = 'Hoch'; $info = $i; $serverWert = $v.Wert; $serverName = $u
                if ($benutzer -and $unsigniert) { $gruende.Add('Die COM-Komponente laedt "' + $v.Wert + '" aus einem Benutzerordner, ohne gueltige Signatur.') }
                else { $gruende.Add('Die COM-Komponente laedt "' + $v.Wert + '".') }
                if ($i.Punkte -ge 25) { $gruende.Add('Auffaellig: ' + $i.Beschreibung + '.') }
                if ($i.Tarnung) { $schwere = 'Kritisch'; $gruende.Add('Getarnte Programmdatei: ' + ($i.TarnDateien -join ', ') + '.'); $ind.Add('getarnte-programmdatei') }
                $ind.Add('com-server-benutzerpfad')
                foreach ($x in @('startet-aus-netz', 'mehrdeutiger-name')) { if ([Array]::IndexOf([string[]]$i.Indikatoren, $x) -ge 0 -and -not $ind.Contains($x)) { $ind.Add($x) } }
            }
        } elseif ([string]::Equals($u, 'TreatAs', $script:PersistenzOI)) {
            $v = Get-PersistenzComWert -Eintrag $Eintrag -Pfad ($schl + '\TreatAs') -Name ''
            if ($null -ne $v -and $v.Wert) { $schwere = Get-WaechterMaxSchwere @([string]$schwere, 'Hoch'); $ind.Add('com-treatas'); $gruende.Add('Die Komponente wird per TreatAs auf ' + $v.Wert + ' umgeleitet.'); if (-not $serverWert) { $serverWert = 'TreatAs ' + $v.Wert; $serverName = 'TreatAs' } }
        }
    }
    foreach ($s in @($schl, ($schl + '\InprocServer32'))) {
        $v = Get-PersistenzComWert -Eintrag $Eintrag -Pfad $s -Name 'ScriptletURL'
        if ($null -ne $v -and $v.Wert) { $schwere = Get-WaechterMaxSchwere @([string]$schwere, 'Hoch'); $ind.Add('com-scriptlet'); $gruende.Add('Die Komponente laedt ein Skript (ScriptletURL): ' + $v.Wert + '.'); if (-not $serverWert) { $serverWert = $v.Wert; $serverName = 'ScriptletURL' } }
    }
    if ($null -eq $schwere) { return }
    if ($Eintrag.HklmVorhanden) {
        $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen 1; $ind.Add('com-ueberschreibung')
        $gruende.Add('Dieselbe CLSID ist auch systemweit registriert: Der Eintrag im Benutzerprofil ueberschreibt also eine echte Windows- oder Programmkomponente.')
    }
    if (Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $schl -Schwere $schwere) { return }
    $text = 'Unter ' + $schl + ' ist eine COM-Komponente im Benutzerprofil registriert. Programme, die diese Komponente nutzen, laden dann fremden Code - ganz ohne Adminrechte. ' + ($gruende -join ' ')
    $daten = Get-PersistenzDaten -Info $info -Wert $serverWert -MitWertHash -Zusatz @{ Quelle = 'COM'; Clsid = $c }
    $dateien = @(); if ($null -ne $info -and $info.Ziel -and -not $info.Tarnung) { $dateien = @($info.Ziel) }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'COM-Hijacking' -Schwere $schwere -Titel ('COM-Komponente im Benutzerprofil umgeleitet (' + $c + ')') `
        -Beschreibung $text.Trim($script:WaechterAsciiLeerraum) -Ort $schl -Name $serverName -Wert $serverWert -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $schl) `
        -Indikatoren $ind.ToArray() -Punkte ([int]$(if ($null -ne $info) { $info.Punkte } else { 0 })) -Daten $daten -GemeldetRegistry @($schl) -GemeldetDatei $dateien
}

function New-PersistenzShellEintrag {
    param([Parameter(Mandatory = $true)][string]$Klasse, [Parameter(Mandatory = $true)][string]$Verb, [Parameter(Mandatory = $true)][string]$Schluessel,
          [AllowNull()][AllowEmptyString()][string]$Befehl = '', [AllowEmptyString()][string]$BefehlArt = 'String', [AllowNull()][object]$Delegate = $null)
    $d = $null; if ($null -ne $Delegate) { $d = [string]$Delegate }
    return [pscustomobject]@{ Klasse = $Klasse; Verb = $Verb; Schluessel = $Schluessel; Befehl = [string]$Befehl; BefehlArt = $BefehlArt; Delegate = $d }
}

function Get-PersistenzShellEintrag {
    param([Parameter(Mandatory = $true)][string]$Klasse, [Parameter(Mandatory = $true)][string]$Verb, [Parameter(Mandatory = $true)][string]$Schluessel)
    $cmd = $Schluessel
    if (-not (Test-WaechterRegistrySchluessel -Pfad $cmd)) { return $null }
    $befehl = ''; $befehlArt = ''; $delegate = $null
    $v = Get-PersistenzRegWert -Pfad $cmd -Name ''; if ($null -ne $v) { $befehl = [string]$v.Wert; $befehlArt = [string]$v.Art }
    $d = Get-PersistenzRegWert -Pfad $cmd -Name 'DelegateExecute'; if ($null -ne $d) { $delegate = [string]$d.Wert }
    return (New-PersistenzShellEintrag -Klasse $Klasse -Verb $Verb -Schluessel $cmd -Befehl $befehl -BefehlArt $befehlArt -Delegate $delegate)
}

function Find-PersistenzShellHijacking {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$KlassenWurzel = 'HKCU:\Software\Classes', [string[]]$Klassen = $script:PersistenzShellKlassen)
    foreach ($kl in $Klassen) {
        $shell = $KlassenWurzel + '\' + $kl + '\shell'
        foreach ($verb in (Get-WaechterRegistryUnterschluessel -Pfad $shell)) {
            try {
                $e = Get-PersistenzShellEintrag -Klasse $kl -Verb $verb -Schluessel ($shell + '\' + $verb + '\command')
                if ($null -ne $e) { Find-PersistenzShellBewertung -Kontext $Kontext -Eintrag $e }
            } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A12 Shell-Hijacking' -Element ('Schluessel ' + $shell + '\' + [string]$verb + '\command') -Fehler $_ }
        }
    }
}

function Find-PersistenzShellBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $kl = [string]$Eintrag.Klasse; $verb = [string]$Eintrag.Verb; $cmd = [string]$Eintrag.Schluessel
    $befehl = [string]$Eintrag.Befehl; $befehlArt = [string]$Eintrag.BefehlArt
    $delegate = $null; if ($null -ne $Eintrag.Delegate) { $delegate = [string]$Eintrag.Delegate }
    if ([string]::IsNullOrWhiteSpace($befehl) -and $null -eq $delegate) { return }
    $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $befehl -SignaturImmer -Ersetzen (Get-PersistenzErsetzModus $befehlArt)
    $standard = $script:PersistenzStandardVerben.Contains([string]$verb)
    $uac = $script:PersistenzUacKlassen.Contains([string]$kl)
    $ordnerKlasse = [string]::Equals([string]$kl, 'Folder', $script:PersistenzOI)
    $ind = New-Object System.Collections.Generic.List[string]
    foreach ($i in $info.Indikatoren) { $ind.Add($i) }
    $verdacht = ($info.Punkte -ge 10 -or $info.Tarnung -or ($info.ZielBenutzerPfad -and (Get-PersistenzUnsigniert $info.Signatur)))
    $ordnerUac = ($uac -and $ordnerKlasse -and $standard -and $null -ne $delegate)
    $schwere = $null
    if ($uac -and -not $ordnerKlasse -and ($befehl -or $null -ne $delegate)) { $schwere = 'Kritisch' }
    elseif ($ordnerUac) { $schwere = 'Kritisch' }
    elseif ($standard) { $schwere = 'Hoch'; if ($verdacht -and $info.Punkte -ge 25) { $schwere = 'Kritisch' } }
    elseif ($verdacht) { $schwere = 'Mittel'; if ($info.Punkte -ge 25) { $schwere = 'Hoch' } }
    if ($null -eq $schwere) { return }
    $uacMuster = (($uac -and -not $ordnerKlasse) -or $ordnerUac)
    $ind.Add('shell-hijacking')
    if ($uacMuster) { $ind.Add('uac-umgehung') } elseif ($ordnerKlasse) { $ind.Add('shell-umleitung') }
    $text = 'Unter ' + $cmd + ' ist festgelegt, was beim Oeffnen von "' + $kl + '" (Aktion "' + $verb + '") passiert: ' + (Get-WaechterKurztext $befehl 300) + '.'
    if ($null -ne $delegate) { $text += ' Zusaetzlich ist DelegateExecute gesetzt.' }
    if ($uacMuster) { $text += ' Diese Umleitung im Benutzerprofil ist ein bekannter Trick, um Programme mit Adminrechten ohne Rueckfrage (UAC-Umgehung) zu starten.' }
    elseif ($ordnerKlasse -and $standard) { $text += ' Beim Oeffnen von Ordnern startet dieses Programm. Im Benutzerprofil gibt es diesen Eintrag normalerweise nicht. Wenn du ihn nicht selbst eingerichtet hast, entferne ihn.' }
    elseif ($standard) { $text += ' Im Benutzerprofil gibt es diesen Eintrag normalerweise nicht; er ueberschreibt das Windows-Verhalten.' }
    if ($info.Punkte -ge 10) { $text += ' Auffaellig: ' + $info.Beschreibung + '.' }
    $daten = Get-PersistenzDaten -Info $info -Wert $befehl -Zusatz @{ Quelle = 'Shell-Klassen'; DelegateExecute = $delegate }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Shell-Hijacking' -Schwere $schwere -Titel ('Datei-Aktion umgeleitet (' + $kl + ' / ' + $verb + ')') -Beschreibung $text `
        -Ort $cmd -Name '' -Wert $befehl -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $cmd) -Indikatoren $ind.ToArray() -Punkte $info.Punkte `
        -Daten $daten -GemeldetRegistry @($cmd)
}

function Find-PersistenzIfeo {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$IfeoSchluessel, [string[]]$SpeSchluessel)
    $pi = @{ Kontext = $Kontext }; if ($PSBoundParameters.ContainsKey('IfeoSchluessel')) { $pi.Schluessel = $IfeoSchluessel }
    $ps = @{ Kontext = $Kontext }; if ($PSBoundParameters.ContainsKey('SpeSchluessel')) { $ps.Schluessel = $SpeSchluessel }
    $eintraege = Get-PersistenzIfeoEintraege @pi
    $ausloeser = Get-PersistenzIfeoAusloeser -Kontext $Kontext -Eintraege $eintraege
    foreach ($e in $eintraege) {
        try { Find-PersistenzIfeoBewertung -Kontext $Kontext -Eintrag $e }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 IFEO' -Element ('Schluessel ' + [string]$e.Schluessel) -Fehler $_ }
    }
    foreach ($e in (Get-PersistenzSpeEintraege @ps)) {
        try { Find-PersistenzSpeBewertung -Kontext $Kontext -Eintrag $e -Ausloeser $ausloeser }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 SilentProcessExit' -Element ('Wert ' + [string]$e.Ort + '\' + [string]$e.Name) -Fehler $_ }
    }
}

function Get-PersistenzIfeoAusloeser {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()]$Eintraege)
    $flags = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $Eintraege) {
        try {
            if ($null -eq $e.GlobalFlag -or ($e.Filter -and -not $e.FilterAktiv)) { continue }
            $exe = $e.Exe.ToLowerInvariant()
            $gz = Get-PersistenzRegZahl -Text $e.GlobalFlag -Art $e.GlobalFlagArt
            $an = (-not $gz.Eindeutig -or ($gz.Wert -band 0x200) -ne 0)
            $f = $null
            if (-not $flags.TryGetValue($exe, [ref]$f)) {
                $f = [pscustomobject]@{ Scharf = $false; Unklar = $false; Text = $null; Art = $null; Ort = $null; Filter = $null }
                $flags[$exe] = $f
            }
            if ($an -and (-not $f.Scharf -or ($null -ne $f.Filter -and -not $e.Filter))) {
                $f.Scharf = $true; $f.Unklar = (-not $gz.Eindeutig); $f.Text = $e.GlobalFlag; $f.Art = $e.GlobalFlagArt; $f.Ort = $e.Schluessel
                $f.Filter = $null; if ($e.Filter) { $f.Filter = [string]$e.FilterFullPath }
            } elseif (-not $f.Scharf -and $null -eq $f.Text) { $f.Text = $e.GlobalFlag; $f.Art = $e.GlobalFlagArt; $f.Ort = $e.Schluessel }
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A9 IFEO' -Element ('Schluessel ' + [string]$e.Schluessel) -Fehler $_ }
    }
    return , $flags
}

function Find-PersistenzIfeoBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $e = $Eintrag
    $exe = $e.Exe.ToLowerInvariant()
    $exeU = Get-PersistenzUnsichtbar $e.Exe
    $exeText = $exeU.Anzeige
    $filterText = ''
    if ($e.Filter) {
        $filterText = ' Der Eintrag ist ein Filter (UseFilter): Er gilt nur fuer ' + $exeText + ' unter dem Pfad "' + (Get-PersistenzUnsichtbar ([string]$e.FilterFullPath)).Anzeige + '".'
        if (-not $e.FilterAktiv) { $filterText += ' Der Filter ist derzeit ausgeschaltet (UseFilter fehlt oder ist 0) - der Eintrag wirkt also gerade nicht, kann aber mit einem einzigen Registry-Wert scharf geschaltet werden.' }
    }
    $filterZusatz = @{ Quelle = 'IFEO' }
    if ($e.Filter) { $filterZusatz.FilterFullPath = [string]$e.FilterFullPath; $filterZusatz.UseFilter = $e.UseFilter; $filterZusatz.Deaktiviert = (-not $e.FilterAktiv) }
    if ($e.Debugger) {
        $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $e.Debugger -SignaturImmer -Ersetzen (Get-PersistenzErsetzModus ([string]$e.DebuggerArt))
        $ind = [System.Collections.Generic.List[string]]::new()
        foreach ($i in $info.Indikatoren) { $ind.Add($i) }
        $ind.Add('ifeo-debugger')
        $schwere = Get-PersistenzSchwere -Basis 'Hoch' -Punkte $info.Punkte -Loader:$info.Loader
        $text = 'Unter ' + $e.Schluessel + ' ist ein "Debugger" eingetragen. Jeder Start von ' + $exeText + ' startet stattdessen: ' + (Get-WaechterKurztext $e.Debugger 300) + '.'
        if ($script:PersistenzBedienungshilfen.Contains($exe)) {
            $schwere = 'Kritisch'; $ind.Add('bedienungshilfe-hintertuer')
            $text += ' ' + $exeText + ' ist eine Bedienungshilfe, die schon auf dem Anmeldebildschirm startet. So entsteht eine Hintertuer mit Systemrechten ohne Passwort.'
        } elseif ([string]::Equals($exe, 'taskmgr.exe', $script:PersistenzOI) -and $null -ne $info.Signatur -and $info.Signatur.IstGueltig -and $info.Punkte -lt 10) {
            $schwere = 'Info'
            $text += ' Der Task-Manager wird durch ein gueltig signiertes Programm ersetzt (' + (Get-WaechterSigniererName $info.Signatur.Signierer) + ', z.B. Process Explorer). Das ist meist gewollt.'
        }
        if ($exeU.Codes.Count -gt 0) {
            $ind.Add('unsichtbare-zeichen-name')
            $text += ' Der Programmname enthaelt unsichtbare Zeichen (' + ($exeU.Codes -join ', ') + ') und sieht nur aus wie "' + $exeU.Bereinigt + '" - ein Hinweis auf Tarnung.'
        }
        if ($info.Punkte -ge 10) { $text += ' Auffaellig: ' + $info.Beschreibung + '.' }
        if ($e.Filter) {
            $ind.Add('ifeo-filter'); $text += $filterText
            if (-not $e.FilterAktiv) {
                $ind.Add('derzeit-inaktiv')
                if ((Get-WaechterSchwereRang $schwere) -gt (Get-WaechterSchwereRang 'Mittel')) { $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen -1 }
            }
        }
        $daten = Get-PersistenzDaten -Info $info -Wert $e.Debugger -MitWertHash -Zusatz $filterZusatz
        Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'IFEO' -Schwere $schwere -Titel ('Programmstart umgeleitet: ' + $exeText) -Beschreibung $text -Ort $e.Schluessel `
            -Name 'Debugger' -Wert $e.Debugger -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $e.Schluessel -Name 'Debugger') -Indikatoren $ind.ToArray() `
            -Punkte $info.Punkte -Daten $daten -GemeldetRegistry @($e.Schluessel + '\Debugger')
    }
    if ($e.VerifierDlls) {
        $dll = $null; $dz = $null; $nr = 0; $mdTeil = $null
        foreach ($teil in ([string]$e.VerifierDlls).Split([char[]]@([char]32, [char]9, [char]10, [char]13, [char]44, [char]59), [System.StringSplitOptions]::RemoveEmptyEntries)) {
            if (++$nr -gt 16) { break }
            $kand = Resolve-WaechterProgrammPfad -Pfad $teil
            if (-not $kand) { continue }
            $kz = Get-PersistenzZugriff -Kontext $Kontext -Pfad $kand
            if ($kz.Mehrdeutig -and $null -eq $mdTeil) { $mdTeil = $kz }
            if ($null -ne $dll) { continue }
            $ksig = $null
            if ($kz.Datei -and -not (Test-WaechterAusgeschlossen -Pfad $kz.Normiert)) { $ksig = Get-WaechterSignatur -Pfad $kz.Normiert }
            if ($null -ne $ksig -and $ksig.IstMicrosoft -and (Test-WaechterSystemPfad $kand)) { continue }
            $dll = $kand; $dz = $kz
        }
        if ($null -eq $dll) { return }
        $vind = [System.Collections.Generic.List[string]]::new(); $vind.Add('ifeo-verifierdlls')
        $vschwere = 'Hoch'
        $text = 'Unter ' + $e.Schluessel + ' sind "VerifierDlls" eingetragen (' + $e.VerifierDlls + '). Diese DLL wird beim Start von ' + $exeText + ' automatisch mitgeladen. Ausser bei Entwicklern ist das nicht normal.'
        $vmd = $null
        if ($dz.Netzwerk) { $vind.Add('startet-aus-netz'); $text += ' ' + (Get-PersistenzNetzText @($dll)) + '.' }
        elseif ($dz.NichtPruefbar -or $dz.NurOnline) {
            $vind.Add('nicht-auswertbar')
            $vmd = Get-PersistenzMehrdeutigZusatz -Zugriff $dz -Was 'Die DLL'
            if ($null -ne $vmd) { $vind.Add('mehrdeutiger-name'); $text += ' ' + $vmd.Text }
            else { $text += ' Die DLL wurde nicht geprueft (' + $dz.Grund + ').' }
        }
        if ($null -eq $vmd -and $null -ne $mdTeil) {
            $vmd = Get-PersistenzMehrdeutigZusatz -Zugriff $mdTeil -Was 'Eine weitere DLL der Liste'
            if ($null -ne $vmd) { $vind.Add('mehrdeutiger-name'); $text += ' ' + $vmd.Text }
        }
        if ($e.Filter) {
            $vind.Add('ifeo-filter'); $text += $filterText
            if (-not $e.FilterAktiv) { $vind.Add('derzeit-inaktiv'); $vschwere = 'Mittel' }
        }
        $vzusatz = $filterZusatz.Clone(); $vzusatz.Ziel = $dll
        if ($dz.Netzwerk -or $dz.NichtPruefbar -or $dz.NurOnline) { $vzusatz.NichtGeprueft = [string]$dz.Grund }
        if ($null -ne $vmd) { foreach ($k in $vmd.Daten.Keys) { if (-not $vzusatz.ContainsKey($k)) { $vzusatz[$k] = $vmd.Daten[$k] } } }
        $daten = Get-PersistenzDaten -Wert $e.VerifierDlls -MitWertHash -Zusatz $vzusatz
        Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'DLL-Injektion' -Schwere $vschwere -Titel ('DLL wird in ' + $exeText + ' eingeschleust (VerifierDlls)') -Beschreibung $text `
            -Ort $e.Schluessel -Name 'VerifierDlls' -Wert $e.VerifierDlls -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $e.Schluessel -Name 'VerifierDlls') `
            -Indikatoren $vind.ToArray() -Daten $daten -GemeldetRegistry @($e.Schluessel + '\VerifierDlls')
    }
}

function Find-PersistenzSpeBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag,
          [AllowNull()][System.Collections.Generic.Dictionary[string,object]]$Ausloeser)
    $e = $Eintrag
    if ([string]::IsNullOrWhiteSpace([string]$e.Befehl)) { return }
    $exe = ([string]$e.Extra.Exe).ToLowerInvariant()
    $exeU = Get-PersistenzUnsichtbar ([string]$e.Extra.Exe)
    $exeText = $exeU.Anzeige
    $f = $null; if ($null -ne $Ausloeser) { [void]$Ausloeser.TryGetValue($exe, [ref]$f) }
    $scharf = ($null -ne $f -and $f.Scharf)
    $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $e.Befehl -SignaturImmer -Ersetzen (Get-PersistenzEintragModus $e)
    $ind = [System.Collections.Generic.List[string]]::new()
    foreach ($i in $info.Indikatoren) { $ind.Add($i) }
    $ind.Add('silentprocessexit')
    if ($exeU.Codes.Count -gt 0) { $ind.Add('unsichtbare-zeichen-name') }
    $basis = 'Mittel'; if ($scharf) { $basis = 'Hoch' }
    $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $e.Ort -Name $e.Name
    $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $e.Ort -Name $e.Name
    $abschlag = 0; if (-not $scharf -and $info.Punkte -lt 80 -and -not $info.Loader) { $abschlag = 1 }
    $schwere = Get-PersistenzSchwere -Basis $basis -Punkte $info.Punkte -Abschlaege $abschlag -Loader:$info.Loader -KritischErlaubt:($nutzlast -or $info.Tarnung)
    if ($nutzlast -or $info.Tarnung) { $schwere = 'Kritisch' }
    $text = 'Unter ' + $e.Ort + ' ist eine stille Ueberwachung fuer ' + $exeText + ' eingerichtet: Sobald dieses Programm endet, startet Windows den Befehl: ' + (Get-WaechterKurztext $e.Befehl 300) + '.'
    if ($exeU.Codes.Count -gt 0) { $text += ' Der Programmname enthaelt unsichtbare Zeichen (' + ($exeU.Codes -join ', ') + ') und sieht nur aus wie "' + $exeU.Bereinigt + '" - ein Hinweis auf Tarnung.' }
    if ($info.Punkte -ge 10) { $text += ' Auffaellig: ' + $info.Beschreibung + '.' }
    if ($info.Tarnung) { $text += ' Getarnte Programmdatei: ' + ($info.TarnDateien -join ', ') + '.'; $ind.Add('getarnte-programmdatei') }
    $gfText = $null
    if ($scharf -and $f.Unklar) {
        $gfText = [string]$f.Text
        $text += ' Der Ausloeser GlobalFlag unter IFEO\' + $exeText + ' ist nicht eindeutig lesbar ("' + (Get-WaechterKurztext (Get-PersistenzUnsichtbar $gfText).Anzeige 60) + '", gespeichert als ' + $f.Art + '). Windows liest solche Werte oft trotzdem als gesetzt (z.B. "0x200;" als 0x200) - der Eintrag gilt deshalb als aktiv: Der Befehl laeuft bei jedem Beenden.'
        $ind.Add('globalflag-unklar')
    } elseif ($scharf) {
        $gfText = '0x' + (Get-PersistenzRegZahl -Text ([string]$f.Text) -Art $f.Art).Wert.ToString('X')
        $text += ' Der Ausloeser ist gesetzt (GlobalFlag 0x200 unter IFEO\' + $exeText + '): Der Befehl laeuft bei jedem Beenden.'
    } else {
        if ($null -ne $f) { $gfText = '0x' + (Get-PersistenzRegZahl -Text ([string]$f.Text) -Art $f.Art).Wert.ToString('X') }
        $text += ' Der Ausloeser (GlobalFlag 0x200 unter IFEO\' + $exeText + ') fehlt derzeit - der Eintrag ist also gerade nicht aktiv, kann aber jederzeit mit einem einzigen Registry-Wert wieder scharf geschaltet werden.'; $ind.Add('derzeit-inaktiv')
    }
    if ($scharf -and $null -ne $f.Filter) { $text += ' Der Ausloeser steht in einem Filter-Eintrag und gilt nur fuer ' + $exeText + ' unter "' + (Get-PersistenzUnsichtbar $f.Filter).Anzeige + '".'; $ind.Add('ifeo-filter') }
    if ($verweis) { $text += ' ' + $verweis }
    if ($info.Loader) { $text += ' Das entspricht dem Muster eines bekannten dateilosen Loaders.' }
    $zusatz = @{ Quelle = 'SilentProcessExit'; Deaktiviert = (-not $scharf); GlobalFlag = $gfText; ReportingMode = $e.Extra.ReportingMode }
    if ($scharf -and $null -ne $f.Filter) { $zusatz.FilterFullPath = $f.Filter }
    $daten = Get-PersistenzDaten -Info $info -Wert $e.Befehl -MitWertHash -Zusatz $zusatz
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'IFEO' -Schwere $schwere -Titel ('Befehl beim Beenden von ' + $exeText + ' (SilentProcessExit)') -Beschreibung $text `
        -Ort $e.Ort -Name $e.Name -Wert $e.Befehl -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $e.Ort -Name $e.Name) -Indikatoren $ind.ToArray() `
        -Punkte $info.Punkte -Daten $daten -GemeldetRegistry @($e.Ort + '\' + $e.Name)
}

function New-PersistenzAppInitEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [AllowNull()][psobject]$Liste, [AllowNull()][psobject]$Schalter)
    return [pscustomobject]@{ Schluessel = $Schluessel; Liste = $Liste; Schalter = $Schalter }
}

function Get-PersistenzAppInitEintraege {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$WindowsSchluessel)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $WindowsSchluessel) {
        $w = Get-PersistenzRegWert -Pfad $s -Name 'AppInit_DLLs'
        if ($null -eq $w -or [string]::IsNullOrWhiteSpace($w.Wert)) { continue }
        $liste.Add((New-PersistenzAppInitEintrag -Schluessel $s -Liste $w -Schalter (Get-PersistenzRegWert -Pfad $s -Name 'LoadAppInit_DLLs')))
    }
    return , $liste
}

function New-PersistenzAppCertEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [AllowNull()][psobject]$Wert)
    return [pscustomobject]@{ Schluessel = $Schluessel; Wert = $Wert }
}

function Get-PersistenzAppCertEintraege {
    param([Parameter(Mandatory = $true)][string]$AppCertSchluessel)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($w in (Get-PersistenzRegWerte -Pfad $AppCertSchluessel)) {
        if ([string]::IsNullOrWhiteSpace($w.Wert)) { continue }
        $liste.Add((New-PersistenzAppCertEintrag -Schluessel $AppCertSchluessel -Wert $w))
    }
    return , $liste
}

function Find-PersistenzDllInjektion {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
          [string[]]$WindowsSchluessel = @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Windows'),
          [string]$AppCertSchluessel = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\AppCertDlls')
    foreach ($e in (Get-PersistenzAppInitEintraege -WindowsSchluessel $WindowsSchluessel)) {
        try { Find-PersistenzAppInitBewertung -Kontext $Kontext -Eintrag $e }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A10 AppInit_DLLs' -Element ('Wert ' + [string]$e.Schluessel + '\AppInit_DLLs') -Fehler $_ }
    }
    foreach ($e in (Get-PersistenzAppCertEintraege -AppCertSchluessel $AppCertSchluessel)) {
        try { Find-PersistenzAppCertBewertung -Kontext $Kontext -Eintrag $e }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A10 AppCertDlls' -Element ('Wert ' + [string]$e.Wert.Schluessel + '\' + [string]$e.Wert.Name) -Fehler $_ }
    }
}

function Find-PersistenzAppInitBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $s = [string]$Eintrag.Schluessel; $w = $Eintrag.Liste; $laden = $Eintrag.Schalter
    if ($null -eq $w -or [string]::IsNullOrWhiteSpace($w.Wert)) { return }
    $aktiv = Get-PersistenzSchalterAn $laden
    $schwere = 'Hoch'; if (-not $aktiv) { $schwere = 'Mittel' }
    $text = 'Unter ' + $s + ' ist AppInit_DLLs gesetzt: ' + $w.Wert + '. Diese DLLs werden in fast jedes Programm mit Fenster geladen.'
    if ($aktiv) {
        $lz = Get-PersistenzRegZahl -Text $laden.Wert -Art $laden.Art
        if ($lz.Eindeutig) { $text += ' Die Funktion ist eingeschaltet (LoadAppInit_DLLs = ' + $lz.Wert + ').' }
        else { $text += ' Der Schalter LoadAppInit_DLLs ist nicht eindeutig lesbar ("' + (Get-WaechterKurztext (Get-PersistenzUnsichtbar ([string]$laden.Wert)).Anzeige 60) + '", gespeichert als ' + $laden.Art + ') - die Funktion gilt deshalb als eingeschaltet.' }
    } else { $text += ' Die Funktion ist derzeit ausgeschaltet (LoadAppInit_DLLs fehlt oder 0).' }
    $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('appinit-dlls')
    $daten = Get-PersistenzDaten -Wert $w.Wert -MitWertHash -Zusatz @{ Quelle = 'AppInit_DLLs'; Deaktiviert = (-not $aktiv) }
    $md = Get-PersistenzListeMehrdeutig -Kontext $Kontext -Text ([string]$w.Wert) -Art $w.Art -Teilen -Systemkonto
    if ($null -ne $md) { $schwere = 'Hoch'; $ind.Add('mehrdeutiger-name'); $text += ' ' + $md.Text; foreach ($k in $md.Daten.Keys) { $daten[$k] = $md.Daten[$k] } }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'DLL-Injektion' -Schwere $schwere -Titel 'DLL wird in alle Programme geladen (AppInit_DLLs)' -Beschreibung $text `
        -Ort $s -Name 'AppInit_DLLs' -Wert $w.Wert -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $s -Name 'AppInit_DLLs' -Sollwert '' -SollwertArt String) `
        -Indikatoren $ind.ToArray() -Daten $daten -GemeldetRegistry @($s + '\AppInit_DLLs')
}

function Find-PersistenzAppCertBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $AppCertSchluessel = [string]$Eintrag.Schluessel; $w = $Eintrag.Wert
    if ([string]::IsNullOrWhiteSpace($w.Wert)) { return }
    $text = 'Unter ' + $AppCertSchluessel + ' ist die DLL "' + $w.Wert + '" eingetragen. Sie wird in jedes Programm geladen, das neue Prozesse startet. Das wird praktisch nur von Schadsoftware genutzt.'
    $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('appcert-dlls')
    $daten = Get-PersistenzDaten -Wert $w.Wert -MitWertHash -Zusatz @{ Quelle = 'AppCertDlls' }
    $md = Get-PersistenzListeMehrdeutig -Kontext $Kontext -Text ([string]$w.Wert) -Art $w.Art -Systemkonto
    if ($null -ne $md) { $ind.Add('mehrdeutiger-name'); $text += ' ' + $md.Text; foreach ($k in $md.Daten.Keys) { $daten[$k] = $md.Daten[$k] } }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'DLL-Injektion' -Schwere 'Hoch' -Titel 'DLL wird bei jedem Programmstart geladen (AppCertDlls)' -Beschreibung $text `
        -Ort $w.Schluessel -Name $w.Name -Wert $w.Wert -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $w.Schluessel -Name $w.Name) -Indikatoren $ind.ToArray() `
        -Daten $daten -GemeldetRegistry @($w.Schluessel + '\' + $w.Name)
}

function Get-PersistenzListeMehrdeutig {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][string]$Text, [AllowNull()][string]$Art, [switch]$Teilen, [switch]$Systemkonto)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    foreach ($lesart in (Get-PersistenzLesarten -Text $Text -Ersetzen (Get-PersistenzErsetzModus $Art -Systemkonto:$Systemkonto))) {
        $teile = [string[]]@($lesart)
        if ($Teilen) { $teile = $lesart.Split([char[]]@([char]32, [char]9, [char]10, [char]13, [char]44, [char]59), [System.StringSplitOptions]::RemoveEmptyEntries) }
        $nr = 0
        foreach ($t in $teile) {
            if (++$nr -gt 16) { break }
            $kand = $null
            try { $kand = Resolve-WaechterProgrammPfad -Pfad $t }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A10 DLL-Liste' -Element ('DLL ' + (ConvertTo-WaechterAnzeigeText $t)) -Fehler $_; continue }
            if (-not $kand) { continue }
            $zg = Get-PersistenzZugriff -Kontext $Kontext -Pfad $kand
            if ($zg.Mehrdeutig) { return (Get-PersistenzMehrdeutigZusatz -Zugriff $zg -Was 'Die DLL') }
        }
    }
    return $null
}

function Find-PersistenzErweiterungDll {
    param([AllowNull()][string]$Name, [switch]$Exe, [AllowNull()][string]$Art, [switch]$Systemkonto)
    $n = ([string]$Name).Trim([char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32, [char]34))
    if (-not $n) { return $null }
    if (-not $Systemkonto -or -not [string]::Equals([string]$Art, 'ExpandString', [System.StringComparison]::OrdinalIgnoreCase)) {
        return (Get-PersistenzErweiterungDllUrteil -Name ([string](Get-PersistenzErsetzt -Wert $n -Art $Art)) -Exe:$Exe)
    }
    $wahl = $null; $rang = -2
    foreach ($l in (Get-WaechterUmgebungLesarten -Text $n)) {
        $u = Get-PersistenzErweiterungDllUrteil -Name ([string]$l.Text) -Exe:$Exe
        $r = -1; if ($null -ne $u) { $r = Get-WaechterSchwereRang $u.Schwere }
        if ($r -gt $rang) { $wahl = $u; $rang = $r }
    }
    return $wahl
}

function Get-PersistenzErweiterungDllUrteil {
    param([AllowNull()][AllowEmptyString()][string]$Name, [switch]$Exe)
    $n = [string]$Name
    $datei = $n
    $ohneOrdner = ($n.IndexOf([char]'\') -lt 0 -and $n.IndexOf([char]'/') -lt 0)
    if ($ohneOrdner -and -not $n.EndsWith('.', [System.StringComparison]::Ordinal)) { if ($Exe) { if (-not $n.EndsWith('.exe', $script:PersistenzOI)) { $datei = $n + '.exe' } } elseif (-not $n.EndsWith('.dll', $script:PersistenzOI)) { $datei = $n + '.dll' } }
    if (Test-WaechterNetzwerkPfad $datei) {
        return [pscustomobject]@{ Schwere = 'Hoch'; Pfad = $datei; Text = (Get-PersistenzNetzText @($datei)) + '.'; Signatur = $null; Netzwerk = $true; NichtGeprueft = $script:WaechterNetzwerkPfadGrund }
    }
    $pr = $null
    $pruefPfad = $null
    if ($datei.IndexOf([char]'\') -ge 0) { $pruefPfad = $datei }
    elseif ($ohneOrdner -and (Test-PersistenzNameMehrdeutig $datei)) { $pruefPfad = ([Environment]::SystemDirectory).TrimEnd('\') + '\' + $datei }
    if ($pruefPfad) {
        $pr = Get-WaechterNetzwerkPruefung -Pfad $pruefPfad
        if ($pr.IstNetzwerk) { return [pscustomobject]@{ Schwere = 'Hoch'; Pfad = $datei; Text = (Get-PersistenzNetzText @($datei)) + '.'; Signatur = $null; Netzwerk = $true; NichtGeprueft = [string]$pr.Grund } }
        if (-not $pr.Ok -and [string]::Equals([string]$pr.Art, 'Mehrdeutig', [System.StringComparison]::Ordinal)) {
            $g = [string](Get-WaechterSperrGrund $pr); if (-not $g) { $g = [string]$pr.Grund }
            return [pscustomobject]@{ Schwere = 'Hoch'; Pfad = $datei; Text = (Get-PersistenzMehrdeutigText -Pfad $datei -Grund $g -Was 'Die Datei') + '.'; Signatur = $null; Netzwerk = $false
                NichtGeprueft = $g; Mehrdeutig = $true; ExaktPfad = (Get-PersistenzExaktPfad $pruefPfad) }
        }
        if ((-not $pr.Ok -and -not [string]::Equals([string]$pr.Art, 'Ungueltig', [System.StringComparison]::Ordinal)) -or ($pr.Ok -and $pr.NurOnline)) {
            $g = Get-WaechterSperrGrund $pr
            return [pscustomobject]@{ Schwere = 'Mittel'; Pfad = $datei; Text = 'Die Datei "' + $datei + '" wurde nicht geprueft (' + $g + ').'; Signatur = $null; Netzwerk = $false; NichtGeprueft = $g }
        }
    }
    $pfad = Resolve-WaechterProgrammPfad -Pfad $datei -NurWennExistiert
    if (-not $pfad) { return [pscustomobject]@{ Schwere = 'Mittel'; Pfad = $datei; Text = 'Die Datei "' + $datei + '" wurde nicht gefunden (Rest einer Installation oder entfernte Schadsoftware).' } }
    if (Test-WaechterAusgeschlossen -Pfad $pfad) { return $null }
    $sig = Get-WaechterSignatur -Pfad $pfad
    if ($sig.IstMicrosoft) { return $null }
    if ($sig.NichtGeprueft -eq $true) {
        return [pscustomobject]@{ Schwere = 'Mittel'; Pfad = $pfad; Text = 'Die Datei "' + $pfad + '" wurde nicht geprueft (' + $sig.Grund + ').'; Signatur = $sig; Netzwerk = $false; NichtGeprueft = [string]$sig.Grund }
    }
    $wer = 'nicht gueltig signiert'; if ($sig.IstGueltig) { $wer = 'signiert von ' + (Get-WaechterSigniererName $sig.Signierer) + ', aber nicht von Microsoft' }
    return [pscustomobject]@{ Schwere = 'Hoch'; Pfad = $pfad; Text = 'Die Datei "' + $pfad + '" ist ' + $wer + '.'; Signatur = $sig; Netzwerk = $false; NichtGeprueft = $null }
}

function Get-PersistenzErweiterungInd {
    param([Parameter(Mandatory = $true)][string]$Basis, [AllowNull()][object[]]$Teile)
    $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add($Basis)
    foreach ($t in $Teile) {
        if ($null -eq $t) { continue }
        if ($t.Netzwerk -eq $true -and -not $ind.Contains('startet-aus-netz')) { $ind.Add('startet-aus-netz') }
        elseif ($t.Netzwerk -ne $true -and $null -ne $t.NichtGeprueft -and -not $ind.Contains('nicht-auswertbar')) { $ind.Add('nicht-auswertbar') }
        if ($t.Mehrdeutig -eq $true -and -not $ind.Contains('mehrdeutiger-name')) { $ind.Add('mehrdeutiger-name') }
    }
    return [string[]]$ind.ToArray()
}

function Add-PersistenzErweiterungMehrdeutig {
    param([Parameter(Mandatory = $true)][hashtable]$Daten, [AllowNull()][object[]]$Teile)
    $pfade = [System.Collections.Generic.List[string]]::new(); $exakt = [System.Collections.Generic.List[string]]::new(); $grund = $null
    foreach ($t in $Teile) {
        if ($null -eq $t -or $t.Mehrdeutig -ne $true) { continue }
        if (-not $pfade.Contains([string]$t.Pfad)) { $pfade.Add([string]$t.Pfad) }
        if ($t.ExaktPfad -and -not $exakt.Contains([string]$t.ExaktPfad)) { $exakt.Add([string]$t.ExaktPfad) }
        if (-not $grund) { $grund = [string]$t.NichtGeprueft }
    }
    if ($pfade.Count -eq 0) { return $Daten }
    $Daten.MehrdeutigePfade = [string[]]$pfade.ToArray()
    if ($exakt.Count -gt 0) { $Daten.ExaktPfad = $exakt[0] }
    if ($exakt.Count -gt 1) { $Daten.ExaktPfade = [string[]]$exakt.ToArray() }
    if (-not $Daten['NichtGeprueft'] -and $grund) { $Daten.NichtGeprueft = $grund }
    return $Daten
}

function New-PersistenzDruckmonitorEintrag {
    param([Parameter(Mandatory = $true)][string]$Monitor, [Parameter(Mandatory = $true)][string]$Schluessel, [AllowNull()][psobject]$Driver)
    return [pscustomobject]@{ Monitor = $Monitor; Schluessel = $Schluessel; Driver = $Driver }
}

function Get-PersistenzDruckmonitorEintrag {
    param([Parameter(Mandatory = $true)][string]$MonitorSchluessel, [Parameter(Mandatory = $true)][string]$Monitor)
    $schl = $MonitorSchluessel + '\' + $Monitor
    return (New-PersistenzDruckmonitorEintrag -Monitor $Monitor -Schluessel $schl -Driver (Get-PersistenzRegWert -Pfad $schl -Name 'Driver'))
}

function Find-PersistenzSystemerweiterungen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$LsaSchluessel = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa',
          [string]$SessionSchluessel = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager',
          [string]$MonitorSchluessel = 'HKLM:\SYSTEM\CurrentControlSet\Control\Print\Monitors', [string]$NetShSchluessel = 'HKLM:\SOFTWARE\Microsoft\NetSh')
    foreach ($s in @($LsaSchluessel, ($LsaSchluessel + '\OSConfig'))) {
        foreach ($w in (Get-PersistenzRegWerte -Pfad $s -NurNamen @('Authentication Packages', 'Notification Packages', 'Security Packages'))) {
            try { Find-PersistenzLsaBewertung -Kontext $Kontext -Eintrag $w }
            catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A11 LSA-Pakete' -Element ('Wert ' + [string]$w.Schluessel + '\' + [string]$w.Name) -Fehler $_ }
        }
    }
    foreach ($w in (Get-PersistenzRegWerte -Pfad $SessionSchluessel -NurNamen @('BootExecute', 'BootExecuteNoPnpSync', 'SetupExecute', 'PlatformExecute'))) {
        try { Find-PersistenzBootExecuteBewertung -Kontext $Kontext -Eintrag $w }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A11 BootExecute' -Element ('Wert ' + [string]$w.Schluessel + '\' + [string]$w.Name) -Fehler $_ }
    }
    foreach ($m in (Get-WaechterRegistryUnterschluessel -Pfad $MonitorSchluessel)) {
        try {
            Find-PersistenzDruckmonitorBewertung -Kontext $Kontext -Eintrag (Get-PersistenzDruckmonitorEintrag -MonitorSchluessel $MonitorSchluessel -Monitor $m)
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A11 Druckmonitore' -Element ('Schluessel ' + $MonitorSchluessel + '\' + [string]$m) -Fehler $_ }
    }
    foreach ($w in (Get-PersistenzRegWerte -Pfad $NetShSchluessel)) {
        try {
            Find-PersistenzNetShBewertung -Kontext $Kontext -Eintrag $w
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A11 NetSh-Helfer' -Element ('Wert ' + [string]$w.Schluessel + '\' + [string]$w.Name) -Fehler $_ }
    }
}

function Find-PersistenzLsaBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $w = $Eintrag
    $standard = $null
    if (-not $script:PersistenzLsaStandard.TryGetValue([string]$w.Name, [ref]$standard)) { $standard = Get-PersistenzMenge @() }
    $behalten = New-Object System.Collections.Generic.List[string]; $fremd = [System.Collections.Generic.List[object]]::new()
    foreach ($teil in ([string]$w.Wert).Split([char[]]@([char]"`n", [char]' ', [char]','), [System.StringSplitOptions]::RemoveEmptyEntries)) {
        $t = $teil.Trim([char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32, [char]34))
        if (-not $t) { continue }
        $kurz = ($t -replace '(?i)\.dll$', '').ToLowerInvariant()
        if ($standard.Contains($kurz)) { $behalten.Add($t); continue }
        $p = Find-PersistenzErweiterungDll -Name $t -Art ([string]$w.Art) -Systemkonto
        if ($null -eq $p) { $behalten.Add($t) } else { $fremd.Add($p) }
    }
    if ($fremd.Count -eq 0) { return }
    $schwere = 'Mittel'; foreach ($f in $fremd) { if ([string]::Equals([string]$f.Schwere, 'Hoch', [System.StringComparison]::Ordinal)) { $schwere = 'Hoch' } }
    $texte = New-Object System.Collections.Generic.List[string]; foreach ($f in $fremd) { $texte.Add($f.Text) }
    $text = 'In ' + $w.Schluessel + ' ("' + $w.Name + '") ist ein unbekanntes Sicherheitspaket eingetragen. Es wird in den Anmeldedienst (LSASS) geladen und sieht dort Passwoerter. ' + ($texte -join ' ')
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Systemerweiterung' -Schwere $schwere -Titel ('Unbekanntes Paket im Anmeldedienst (' + $w.Name + ')') -Beschreibung $text `
        -Ort $w.Schluessel -Name $w.Name -Wert $w.Wert -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $w.Schluessel -Name $w.Name -Sollwert ([string[]]$behalten.ToArray()) -SollwertArt MultiString) `
        -Indikatoren (Get-PersistenzErweiterungInd 'lsa-paket' $fremd.ToArray()) -Daten (Add-PersistenzErweiterungMehrdeutig -Daten (Get-PersistenzDaten -Wert $w.Wert -MitWertHash -Zusatz @{ Quelle = 'LSA' }) -Teile $fremd.ToArray()) -GemeldetRegistry @($w.Schluessel + '\' + $w.Name)
}

function Find-PersistenzBootExecuteBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $mu = Get-PersistenzMuster
    $w = $Eintrag
    $behalten = New-Object System.Collections.Generic.List[string]; $fremd = [System.Collections.Generic.List[object]]::new()
    foreach ($zeile in ([string]$w.Wert).Split([char[]]@([char]"`n"), [System.StringSplitOptions]::RemoveEmptyEntries)) {
        $z2 = $zeile.Trim($script:WaechterAsciiLeerraum)
        if (-not $z2) { continue }
        if ($mu.Bootexecute.IsMatch($z2)) { $behalten.Add($z2); continue }
        $p = Find-PersistenzErweiterungDll -Name ($z2.Split(' ')[0]) -Exe -Art ([string]$w.Art) -Systemkonto
        if ($null -eq $p) { $behalten.Add($z2) } else { $fremd.Add($p) }
    }
    if ($fremd.Count -eq 0) { return }
    $schwere = 'Mittel'; foreach ($f in $fremd) { if ([string]::Equals([string]$f.Schwere, 'Hoch', [System.StringComparison]::Ordinal)) { $schwere = 'Hoch' } }
    $texte = New-Object System.Collections.Generic.List[string]; foreach ($f in $fremd) { $texte.Add($f.Text) }
    $text = 'Unter ' + $w.Schluessel + ' ("' + $w.Name + '") startet beim Hochfahren ein Programm, noch bevor Windows vollstaendig laeuft: ' + (Get-WaechterKurztext $w.Wert 200) + '. ' + ($texte -join ' ')
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Systemerweiterung' -Schwere $schwere -Titel ('Programm beim Systemstart (' + $w.Name + ')') -Beschreibung $text `
        -Ort $w.Schluessel -Name $w.Name -Wert $w.Wert -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $w.Schluessel -Name $w.Name -Sollwert ([string[]]$behalten.ToArray()) -SollwertArt MultiString) `
        -Indikatoren (Get-PersistenzErweiterungInd 'bootexecute' $fremd.ToArray()) -Daten (Add-PersistenzErweiterungMehrdeutig -Daten (Get-PersistenzDaten -Wert $w.Wert -MitWertHash -Zusatz @{ Quelle = 'BootExecute' }) -Teile $fremd.ToArray()) -GemeldetRegistry @($w.Schluessel + '\' + $w.Name)
}

function Find-PersistenzDruckmonitorBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $m = [string]$Eintrag.Monitor; $schl = [string]$Eintrag.Schluessel; $w = $Eintrag.Driver
    if ($null -eq $w -or [string]::IsNullOrWhiteSpace($w.Wert)) { return }
    $kurz = ([System.IO.Path]::GetFileNameWithoutExtension($w.Wert.Trim($script:WaechterAsciiLeerraum))).ToLowerInvariant()
    if ($script:PersistenzStandardDlls.Contains($kurz) -and $w.Wert.IndexOf([char]'\') -lt 0 -and -not (Test-PersistenzNameMehrdeutig $w.Wert.Trim($script:WaechterAsciiLeerraum))) { return }
    $p = Find-PersistenzErweiterungDll -Name $w.Wert -Art ([string]$w.Art) -Systemkonto
    if ($null -eq $p) { return }
    $text = 'Der Druckmonitor "' + $m + '" laedt die DLL "' + $w.Wert + '" in den Druckdienst (laeuft mit Systemrechten). ' + $p.Text
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Systemerweiterung' -Schwere $p.Schwere -Titel ('Unbekannter Druckmonitor "' + $m + '"') -Beschreibung $text `
        -Ort $schl -Name 'Driver' -Wert $w.Wert -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $schl) -Indikatoren (Get-PersistenzErweiterungInd 'druckmonitor' @($p)) `
        -Daten (Add-PersistenzErweiterungMehrdeutig -Daten (Get-PersistenzDaten -Wert $w.Wert -Zusatz @{ Quelle = 'Druckmonitor'; Ziel = $p.Pfad; NichtGeprueft = $p.NichtGeprueft }) -Teile @($p)) -GemeldetRegistry @($schl)
}

function Find-PersistenzNetShBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $w = $Eintrag
    if ([string]::IsNullOrWhiteSpace($w.Wert) -or [string]::Equals([string]$w.Art, 'DWord', [System.StringComparison]::Ordinal)) { return }
    $kurz = ([System.IO.Path]::GetFileNameWithoutExtension($w.Wert.Trim($script:WaechterAsciiLeerraum))).ToLowerInvariant()
    if ($script:PersistenzStandardDlls.Contains($kurz) -and $w.Wert.IndexOf([char]'\') -lt 0 -and -not (Test-PersistenzNameMehrdeutig $w.Wert.Trim($script:WaechterAsciiLeerraum))) { return }
    $p = Find-PersistenzErweiterungDll -Name $w.Wert -Art ([string]$w.Art)
    if ($null -eq $p) { return }
    $text = 'Der NetSh-Helfer "' + $w.Name + '" laedt die DLL "' + $w.Wert + '" bei jedem Aufruf von netsh (oft mit Adminrechten). ' + $p.Text
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Systemerweiterung' -Schwere $p.Schwere -Titel ('Unbekannter NetSh-Helfer "' + $w.Name + '"') -Beschreibung $text `
        -Ort $w.Schluessel -Name $w.Name -Wert $w.Wert -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $w.Schluessel -Name $w.Name) -Indikatoren (Get-PersistenzErweiterungInd 'netsh-helfer' @($p)) `
        -Daten (Add-PersistenzErweiterungMehrdeutig -Daten (Get-PersistenzDaten -Wert $w.Wert -MitWertHash -Zusatz @{ Quelle = 'NetSh'; Ziel = $p.Pfad; NichtGeprueft = $p.NichtGeprueft }) -Teile @($p)) -GemeldetRegistry @($w.Schluessel + '\' + $w.Name)
}

function Find-PersistenzDienste {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][object[]]$Dienste, [AllowNull()][object[]]$Treiber)
    if ($null -eq $Dienste) { $Dienste = Get-WaechterDienstListe -Kontext $Kontext }
    foreach ($d in $Dienste) {
        if ($null -eq $d) { continue }
        try { Find-PersistenzDienstVerdacht -Kontext $Kontext -Dienst $d }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A7 Dienste' -Element ('Dienst ' + [string]$d.Name) -Fehler $_ }
    }
    if ($null -eq $Treiber) { $Treiber = (Get-PersistenzTreiberListe -Kontext $Kontext).ToArray() }
    foreach ($t in $Treiber) {
        if ($null -eq $t) { continue }
        try { Find-PersistenzTreiberVerdacht -Kontext $Kontext -Treiber $t }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A7 Treiber' -Element ('Treiber ' + [string]$t.Name) -Fehler $_ }
    }
}

function Find-PersistenzDienstVerdacht {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][object]$Dienst, [AllowNull()][string]$ServiceDll)
    $name = [string]$Dienst.Name; $pn = [string]$Dienst.PathName
    if ([string]::IsNullOrWhiteSpace($name) -or [string]::IsNullOrWhiteSpace($pn)) { return }
    $ort = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $name
    $befehl = $pn; $istDll = $false; $modus = 'Ersetzt'
    if (Test-PersistenzEchterSvchost $pn) {
        if (-not $PSBoundParameters.ContainsKey('ServiceDll')) { $ServiceDll = Get-PersistenzServiceDll -Name $name }
        if ([string]::IsNullOrWhiteSpace($ServiceDll)) { return }
        $befehl = $ServiceDll; $istDll = $true; $modus = 'System'
    }
    $wahl = $null
    foreach ($l in (Get-PersistenzBefehlInfoLesarten -Kontext $Kontext -Befehl $befehl -Ersetzen $modus)) {
        $u = Get-PersistenzDienstUrteil -Kontext $Kontext -Name $name -Ort $ort -Info $l
        if ($null -eq $u) { continue }
        if ($null -eq $wahl -or (Get-WaechterSchwereRang $u.Schwere) -gt (Get-WaechterSchwereRang $wahl.Schwere)) { $wahl = $u }
    }
    if ($null -eq $wahl) { return }
    $info = $wahl.Info; $ziel = [string]$info.Ziel
    $art = 'Programm'; if ($istDll) { $art = 'Dienst-DLL (svchost)' }
    $text = 'Der Dienst "' + $name + '"'
    if ($Dienst.DisplayName) { $text += ' (' + [string]$Dienst.DisplayName + ')' }
    $text += ' startet automatisch mit Systemrechten. ' + $art + ': ' + (Get-WaechterKurztext $befehl 300) + '. ' + ($wahl.Gruende -join ' ')
    $zusatz = @{ Quelle = 'Dienst'; StartModus = [string]$Dienst.StartMode; Zustand = [string]$Dienst.State; Konto = [string]$Dienst.StartName }
    $daten = Get-PersistenzDaten -Info $info -Zusatz $zusatz
    $dateien = @(); if ($ziel -and $info.ZielExistiert -and -not $info.Tarnung -and -not $info.ZielIstInterpreter) { $dateien = @($ziel) }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Dienst' -Schwere $wahl.Schwere -Titel ('Verdaechtiger Dienst "' + $name + '"') -Beschreibung $text.Trim($script:WaechterAsciiLeerraum) -Ort $ort -Name $name `
        -Wert $befehl -Aktion (New-WaechterAktion -Typ Dienst -Name $name) -Indikatoren $wahl.Indikatoren -Punkte $info.Punkte -Daten $daten -GemeldetDienst @($name) -GemeldetDatei $dateien
}

function Get-PersistenzDienstUrteil {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$Ort,
          [Parameter(Mandatory = $true)][psobject]$Info)
    $ziel = [string]$Info.Ziel
    $windowsWurzel = Get-PersistenzWindowsWurzel $ziel
    $ablage = $false
    if ($ziel -and -not $info.Netzwerk) { $ablage = [bool](Test-WaechterAblagePfad -Pfad $ziel -Datei) }
    $sig = $info.Signatur
    if ($null -eq $sig -and $info.ZielLesbar -and ($windowsWurzel -or $ablage) -and -not (Test-WaechterAusgeschlossen -Pfad $ziel)) { $sig = Get-WaechterSignatur -Pfad $ziel }
    $bekannt = ($null -ne $sig -and $sig.IstGueltig -and $sig.IstBekannt)
    $unsigniert = Get-PersistenzUnsigniert $sig
    $gruende = [System.Collections.Generic.List[string]]::new()
    $ind = [System.Collections.Generic.List[string]]::new()
    foreach ($i in $info.Indikatoren) { $ind.Add($i) }
    $schwere = $null; $kritischOk = $false
    if ($info.Netzwerk) { $schwere = 'Hoch' }
    elseif ($info.ZielNichtPruefbar -or $info.ZielNurOnline) {
        $schwere = 'Mittel'; $ind.Add('nicht-auswertbar')
        if ($info.ZielMehrdeutig) { $schwere = 'Hoch' }
        else { $gruende.Add('Die Datei wurde nicht geprueft (' + $info.ZielGrund + '): ' + $info.ZielAnzeige + '.') }
    }
    if ($info.ZielIstSkriptHost) {
        $schwere = 'Hoch'; $ind.Add('dienst-skripthost')
        $gruende.Add('Der Dienst startet einen Skript-Interpreter (' + $info.ZielName + '). Echte Dienste sind fast immer eigene Programme.')
        if ($info.Punkte -ge 25) { $schwere = 'Kritisch'; $kritischOk = $true }
    }
    if ($info.ZielExistiert -and ($info.ZielBenutzerPfad -or $ablage -or ($windowsWurzel -and -not $info.ZielWindowsPfad)) -and -not $bekannt -and -not $info.ZielIstInterpreter) {
        $schwere = Get-WaechterMaxSchwere @([string]$schwere, 'Hoch'); $ind.Add('dienst-benutzerpfad')
        $gruende.Add('Die Datei liegt an einem ungewoehnlichen Ort fuer Dienste (Benutzerordner, Ablageort wie Temp oder Downloads, oder im Windows-Ordner ausserhalb der Systemordner): ' + $info.ZielAnzeige + '.')
    } elseif ($unsigniert -and -not $info.ZielWindowsPfad -and -not $info.ZielProgrammPfad) {
        $schwere = Get-WaechterMaxSchwere @([string]$schwere, 'Mittel'); $ind.Add('dienst-unsigniert')
        $gruende.Add('Die Datei ist nicht digital signiert: ' + $info.ZielAnzeige + '.')
    }
    if ($info.Tarnung) { $schwere = 'Kritisch'; $kritischOk = $true; $ind.Add('getarnte-programmdatei'); $gruende.Add('Getarnte Programmdatei: ' + ($info.TarnDateien -join ', ') + '.') }
    if ($info.Unsichtbar.Count -gt 0) { $schwere = Get-WaechterMaxSchwere @([string]$schwere, 'Hoch') }
    if ($info.Punkte -ge 25 -and $null -eq $schwere) { $schwere = Get-PersistenzSchwere -Basis 'Mittel' -Punkte $info.Punkte -Loader:$info.Loader }
    if ($info.Verschachtelt -eq $true) { $schwere = Get-WaechterMaxSchwere @([string]$schwere, (Get-PersistenzVerschachteltBoden $info.VerschachteltOrt)) }
    if ($null -eq $schwere) { return }
    if ($info.Punkte -ge 10) { $gruende.Add('Auffaellig: ' + $info.Beschreibung + '.') }
    $nliest = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $ort -Name ''
    if ($nliest) { $schwere = 'Kritisch'; $kritischOk = $true; $gruende.Add((Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $ort -Name '')); $ind.Add('liest-registry-nutzlast') }
    if ($unsigniert -and $name -match '^[A-Za-z0-9]{6,20}$' -and ($name -creplace '[^0-9]', '').Length -ge 2 -and ($name -creplace '[^aeiouAEIOU]', '').Length -le 1) {
        $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen 1; $ind.Add('zufallsname'); $gruende.Add('Der Dienstname "' + $name + '" sieht zufaellig erzeugt aus.')
    }
    if ([string]::Equals([string]$schwere, 'Kritisch', [System.StringComparison]::Ordinal) -and -not ($kritischOk -or $info.Loader -or $info.Punkte -ge 80)) { $schwere = 'Hoch' }
    return [pscustomobject]@{ Info = $info; Schwere = [string]$schwere; Gruende = $gruende; Indikatoren = [string[]]$ind.ToArray() }
}

function Find-PersistenzTreiberVerdacht {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][object]$Treiber)
    $name = [string]$Treiber.Name
    $ort = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $name
    $roh = [string]$Treiber.ImagePath
    if ([string]::IsNullOrWhiteSpace($roh)) { return }
    $lesarten = Get-WaechterUmgebungLesarten -Text $roh
    $wahl = $null; $wahlLesart = $null
    foreach ($l in $lesarten) {
        $u = Get-PersistenzTreiberUrteil -Kontext $Kontext -Name $name -Bild ([string]$l.Text) -Start $Treiber.Start
        if ($null -eq $u) { continue }
        if ($null -eq $wahl -or (Get-WaechterSchwereRang $u.Schwere) -gt (Get-WaechterSchwereRang $wahl.Schwere)) { $wahl = $u; $wahlLesart = $l }
    }
    if ($null -eq $wahl) { return }
    $daten = $wahl.Daten
    if ($lesarten.Count -gt 1) {
        $andere = [System.Collections.Generic.List[string]]::new()
        foreach ($l in $lesarten) { if (-not [object]::ReferenceEquals($l, $wahlLesart)) { $andere.Add([string]$l.Text) } }
        $daten.Lesart = [string]$wahlLesart.Lesart; $daten.LesartAndere = ($andere -join ' | ')
    }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Dienst' -Schwere $wahl.Schwere -Titel $wahl.Titel -Beschreibung $wahl.Text -Ort $ort -Name $name `
        -Wert $roh -Aktion (New-WaechterAktion -Typ Dienst -Name $name) -Indikatoren $wahl.Indikatoren -Daten $daten -GemeldetDienst @($name) -GemeldetDatei $wahl.Dateien
}

function Get-PersistenzTreiberUrteil {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Name, [AllowNull()][AllowEmptyString()][string]$Bild,
          [AllowNull()][object]$Start)
    if ([string]::IsNullOrWhiteSpace($Bild)) { return $null }
    $kandidat = Resolve-WaechterProgrammPfad -Pfad $bild
    if ($kandidat) {
        $zg = Get-PersistenzZugriff -Kontext $Kontext -Pfad $kandidat
        if ($zg.Netzwerk -or $zg.NichtPruefbar -or $zg.NurOnline) {
            $schwere = 'Mittel'; $ind = @('treiber-ausserhalb', 'nicht-auswertbar')
            $text = 'Der Treiber "' + $name + '" soll beim Start die Datei "' + (Get-PersistenzUnsichtbar $kandidat).Anzeige + '" in den Windows-Kern laden. Sie wurde nicht geprueft (' + $zg.Grund + ').'
            if ($zg.Netzwerk) { $schwere = 'Hoch'; $ind = @('treiber-ausserhalb', 'startet-aus-netz'); $text = 'Der Treiber "' + $name + '" soll beim Start Code in den Windows-Kern laden. ' + (Get-PersistenzNetzText @($kandidat)) + '.' }
            $daten = @{ Quelle = 'Treiber'; Ziel = $kandidat; ZielExistiert = $false; NichtGeprueft = [string]$zg.Grund; Start = $Start }
            $md = $null; if (-not $zg.Netzwerk) { $md = Get-PersistenzMehrdeutigZusatz -Zugriff $zg -Was 'Die Treiberdatei' }
            $titel = 'Treiber ausserhalb des Treiberordners: ' + $name
            if ($null -ne $md) {
                $schwere = 'Hoch'; $ind = @('nicht-auswertbar', 'mehrdeutiger-name'); $titel = 'Treiber mit mehrdeutigem Dateinamen: ' + $name
                $text = 'Der Treiber "' + $name + '" soll beim Start Code in den Windows-Kern laden. ' + $md.Text
                foreach ($k in $md.Daten.Keys) { $daten[$k] = $md.Daten[$k] }
            }
            return [pscustomobject]@{ Schwere = $schwere; Titel = $titel; Text = $text; Indikatoren = [string[]]$ind; Daten = $daten; Dateien = [string[]]@() }
        }
    }
    $pfad = Resolve-WaechterProgrammPfad -Pfad $bild -NurWennExistiert
    if (-not $pfad) { return $null }
    $sys = ([Environment]::SystemDirectory).TrimEnd('\')
    if ($pfad.StartsWith($sys + '\drivers\', $script:PersistenzOI) -or $pfad.StartsWith($sys + '\DriverStore\', $script:PersistenzOI)) { return $null }
    if (Test-WaechterAusgeschlossen -Pfad $pfad) { return $null }
    $sig = Get-WaechterSignatur -Pfad $pfad
    if ($sig.IstGueltig -and $sig.IstBekannt) { return $null }
    $schwere = 'Hoch'; $grund = 'Die Treiberdatei ist nicht gueltig signiert.'
    if ($sig.IstGueltig) { $schwere = 'Niedrig'; $grund = 'Die Treiberdatei ist gueltig signiert von ' + (Get-WaechterSigniererName $sig.Signierer) + ' (kein bekannter Hersteller in der Liste).' }
    elseif ($sig.NichtGeprueft -eq $true) { $schwere = 'Mittel'; $grund = 'Die Treiberdatei wurde nicht geprueft (' + $sig.Grund + ').' }
    $text = 'Der Treiber "' + $name + '" laedt beim Start die Datei ' + $pfad + ' in den Windows-Kern. Normale Treiber liegen unter C:\Windows\System32\drivers. ' + $grund
    $daten = @{ Quelle = 'Treiber'; Ziel = $pfad; ZielExistiert = $true; SignaturStatus = [string]$sig.Status; Start = $Start }
    if ($sig.Signierer) { $daten.Signierer = [string]$sig.Signierer }
    return [pscustomobject]@{ Schwere = $schwere; Titel = ('Treiber ausserhalb des Treiberordners: ' + $name); Text = $text; Indikatoren = [string[]]@('treiber-ausserhalb'); Daten = $daten; Dateien = [string[]]@($pfad) }
}

function Find-PersistenzWmi {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][psobject]$Objekte)
    if ($null -eq $Objekte) { $Objekte = Get-PersistenzWmiObjekte -Kontext $Kontext }
    foreach ($art in @('CommandLine', 'ActiveScript')) {
        foreach ($c in @($Objekte.$art)) {
            if ($null -eq $c) { continue }
            try {
                $name = [string]$c.Name
                $klasse = 'CommandLineEventConsumer'; $befehl = ''; $ersetzen = 'UnklarSystem'
                if ([string]::Equals($art, 'CommandLine', [System.StringComparison]::Ordinal)) { $befehl = [string]$c.CommandLineTemplate; if (-not $befehl) { $befehl = [string]$c.ExecutablePath } }
                else { $klasse = 'ActiveScriptEventConsumer'; $befehl = [string]$c.ScriptText; $ersetzen = 'Nein'; if (-not $befehl) { $befehl = [string]$c.ScriptFileName } }
                $ort = 'WMI:root\subscription\' + $klasse + '\' + $name
                $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $befehl -Ersetzen $ersetzen
                $ind = New-Object System.Collections.Generic.List[string]
                foreach ($i in $info.Indikatoren) { $ind.Add($i) }
                $ind.Add('wmi-consumer')
                $schwere = 'Hoch'; if ($info.Punkte -ge 10 -or $info.Tarnung) { $schwere = 'Kritisch' }
                $filter = ''
                foreach ($b in @($Objekte.Bindungen)) {
                    try { if ([string]::Equals([string]$b.Consumer.Name, $name, $script:PersistenzOI)) { $filter = [string]$b.Filter.Name; break } } catch { }
                }
                $abfrage = ''
                foreach ($f in @($Objekte.Filter)) { if ($filter -and [string]::Equals([string]$f.Name, $filter, $script:PersistenzOI)) { $abfrage = [string]$f.Query; break } }
                $text = 'Ein WMI-Abonnement "' + $name + '" fuehrt automatisch Code aus, sobald ein bestimmtes Systemereignis eintritt - auch ohne Anmeldung und unsichtbar: ' + (Get-WaechterKurztext $befehl 300) + '.'
                if ($abfrage) { $text += ' Ausloeser (Filter "' + $filter + '"): ' + (Get-WaechterKurztext $abfrage 200) + '.' }
                if ($info.Punkte -ge 10) { $text += ' Auffaellig: ' + $info.Beschreibung + '.' }
                if ($info.Tarnung) { $text += ' Getarnte Programmdatei: ' + ($info.TarnDateien -join ', ') + '.'; $ind.Add('getarnte-programmdatei') }
                $verweis = Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $ort -Name $name
                if ($verweis) { $text += ' ' + $verweis }
                if (Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $ort -Name $name) { $schwere = 'Kritisch'; $ind.Add('liest-registry-nutzlast') }
                $lit = ConvertTo-WaechterPsLiteral $name
                if ($lit) {
                    $empf = 'Als Administrator in PowerShell entfernen: Get-CimInstance -Namespace root\subscription -ClassName ' + $klasse + ' | Where-Object { [string]::Equals($_.Name, ' + $lit + ', [System.StringComparison]::Ordinal) } | Remove-CimInstance - ebenso den zugehoerigen __EventFilter und die __FilterToConsumerBinding. Danach erneut scannen.'
                } else {
                    $empf = 'Als Administrator entfernen: im WMI-Namensraum root\subscription den ' + $klasse + ' mit dem oben genannten Namen, den zugehoerigen __EventFilter und die __FilterToConsumerBinding loeschen (z.B. mit einer IT-kundigen Person). Der Name enthaelt Zeilenumbrueche oder Steuerzeichen, deshalb gibt es hier keinen fertigen Befehl. Danach erneut scannen.'
                }
                $daten = Get-PersistenzDaten -Info $info -Wert $befehl -MitWertHash -Zusatz @{ Quelle = 'WMI'; Filter = $filter; Abfrage = $abfrage }
                Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'WMI-Abonnement' -Schwere $schwere -Titel ('WMI-Abonnement "' + $name + '" startet Code') -Beschreibung $text `
                    -Ort $ort -Name $name -Wert $befehl -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren $ind.ToArray() -Punkte $info.Punkte -Daten $daten -Empfehlung $empf
            } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A8 WMI-Abonnements' -Element ('WMI-Consumer (' + $art + ') "' + [string]$c.Name + '"') -Fehler $_ }
        }
    }
}

function Find-PersistenzActiveSetup {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Schluessel)
    $p = @{}; if ($PSBoundParameters.ContainsKey('Schluessel')) { $p.Schluessel = $Schluessel }
    foreach ($e in (Get-PersistenzActiveSetupEintraege @p)) {
        try { Find-PersistenzActiveSetupBewertung -Kontext $Kontext -Eintrag $e }
        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A15 Active Setup' -Element ('Wert ' + [string]$e.Ort + '\' + [string]$e.Name) -Fehler $_ }
    }
}

function Find-PersistenzActiveSetupBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $e = $Eintrag
    $info = Get-PersistenzBefehlInfo -Kontext $Kontext -Befehl $e.Befehl -Ersetzen (Get-PersistenzEintragModus $e)
    $unsigniert = Get-PersistenzUnsigniert $info.Signatur
    $benutzer = ($info.ZielBenutzerPfad -and $info.ZielExistiert -and ($unsigniert -or $info.ZielIstSkript))
    $nutzlast = Get-PersistenzLiestNutzlast -Kontext $Kontext -Ort $e.Ort -Name $e.Name
    $offen = ($info.ZielNichtPruefbar -or $info.ZielNurOnline)
    if ($info.Punkte -lt 10 -and -not $info.Tarnung -and -not $benutzer -and -not $nutzlast -and -not $offen) { return }
    $ind = New-Object System.Collections.Generic.List[string]
    foreach ($i in $info.Indikatoren) { $ind.Add($i) }
    $ind.Add('active-setup')
    $schwere = Get-PersistenzSchwere -Basis 'Hoch' -Punkte $info.Punkte -Loader:$info.Loader -KritischErlaubt:($info.Tarnung -or $nutzlast)
    if ($info.Tarnung -or $nutzlast -or $info.Loader) { $schwere = 'Kritisch' }
    $text = 'Unter ' + $e.Ort + ' startet "Active Setup" bei der ersten Anmeldung jeder Person einmalig: ' + (Get-WaechterKurztext $e.Befehl 300) + '.'
    if ($info.Punkte -ge 10) { $text += ' Auffaellig: ' + $info.Beschreibung + '.' }
    if ($benutzer) { $text += ' Das Ziel liegt in einem Benutzerordner und ist nicht signiert: ' + $info.ZielAnzeige + '.' }
    if ($info.Tarnung) { $text += ' Getarnte Programmdatei: ' + ($info.TarnDateien -join ', ') + '.'; $ind.Add('getarnte-programmdatei') }
    if ($nutzlast) { $text += ' ' + (Get-PersistenzVerweisBeschreibung -Kontext $Kontext -Ort $e.Ort -Name $e.Name) }
    $daten = Get-PersistenzDaten -Info $info -Wert $e.Befehl -MitWertHash -Zusatz @{ Quelle = 'Active Setup' }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Active Setup' -Schwere $schwere -Titel 'Auffaelliger Active-Setup-Eintrag' -Beschreibung $text -Ort $e.Ort -Name $e.Name `
        -Wert $e.Befehl -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $e.Ort -Name $e.Name) -Indikatoren $ind.ToArray() -Punkte $info.Punkte -Daten $daten `
        -GemeldetRegistry @($e.Ort + '\' + $e.Name)
}

function Find-PersistenzKorrelation {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [int]$MaxFunde = 20)
    $z = Get-PersistenzZustand -Kontext $Kontext
    $mu = Get-PersistenzMuster
    $anzahl = 0
    $gruppen = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $z.Nutzlasten.Values) {
        $rw = $e.RegWert
        $id = $rw.Schluessel + '\' + $rw.Name
        if ((Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $id -Schwere 'Kritisch') -or (Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $rw.Schluessel -Schwere 'Kritisch')) { continue }
        $leser = Get-PersistenzLeser -Kontext $Kontext -Art Wert -Schluessel $rw.Schluessel -Name $rw.Name
        if ($leser.Count -eq 0) { continue }
        $gk = $id; $istSchluessel = $false
        $m = $mu.ClsidSchluessel.Match($rw.Schluessel)
        if ($m.Success) {
            $gk = $m.Value; $istSchluessel = $true
            if (Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $gk -Schwere 'Kritisch') { continue }
        }
        $g = $null
        if (-not $gruppen.TryGetValue($gk, [ref]$g)) {
            $g = [pscustomobject]@{ Schluessel = $gk; IstSchluessel = $istSchluessel; Eintraege = ([System.Collections.Generic.List[object]]::new()); Leser = ([System.Collections.Generic.List[object]]::new()); LeserIds = (New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)) }
            $gruppen[$gk] = $g
        }
        $g.Eintraege.Add($e)
        foreach ($l in $leser) { if ($g.LeserIds.Add([string]$l.Ort + '|' + [string]$l.Name)) { $g.Leser.Add($l) } }
    }
    foreach ($g in $gruppen.Values) {
        if ($anzahl -ge $MaxFunde) { return }
        try {
            $ind = New-Object System.Collections.Generic.List[string]
            $merk = New-Object System.Collections.Generic.List[string]
            $namen = New-Object System.Collections.Generic.List[string]
            $zeichen = 0; $punkte = 0
            foreach ($e in $g.Eintraege) {
                $a = $e.Analyse
                $zeichen += [int]$e.RegWert.Laenge
                if ($a.Punkte -gt $punkte) { $punkte = [int]$a.Punkte }
                foreach ($i in $a.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
                foreach ($mm in $a.Merkmale) { if ($merk.Count -lt 4 -and -not $merk.Contains($mm)) { $merk.Add($mm) } }
                $namen.Add($e.RegWert.Schluessel + '\' + $e.RegWert.Name)
            }
            $ind.Add('registry-nutzlast'); $ind.Add('von-autostart-gelesen')
            $erster = $g.Eintraege[0].RegWert
            $daten = @{ Quelle = 'Korrelation'; AnzahlWerte = $g.Eintraege.Count; Zeichen = $zeichen; Leser = (Get-PersistenzLeserText $g.Leser) }
            if ($g.IstSchluessel) {
                $ort = $g.Schluessel; $name = ''; $wert = ('{0} Werte, {1} Zeichen' -f $g.Eintraege.Count, $zeichen)
                $aktion = New-WaechterAktion -Typ RegistrySchluessel -Schluessel $g.Schluessel
                $titel = 'Versteckte Daten in einem COM-Eintrag, die ein Autostart liest'
                $daten.WertNamen = ($namen.GetRange(0, [Math]::Min(10, $namen.Count)) -join '; ')
                $gemeldet = @($g.Schluessel) + $namen.ToArray()
            } else {
                $ort = $erster.Schluessel; $name = $erster.Name; $wert = [string]$erster.Wert
                $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $erster.Schluessel -Name $erster.Name
                $titel = 'Versteckte Daten in der Registry, die ein Autostart liest ("' + $erster.Name + '")'
                $daten.WertHash = Get-WaechterHash -Text $wert
                $gemeldet = $namen.ToArray()
            }
            $text = 'Unter ' + $ort + ' liegen versteckte Daten (' + $zeichen + ' Zeichen). Sie werden automatisch von einem Autostart gelesen: ' + (Get-PersistenzLeserText $g.Leser) + '. So arbeitet dateilose Schadsoftware: Der eigentliche Code liegt nicht als Datei auf der Festplatte, sondern versteckt in der Registry, und der Autostart laedt ihn bei jeder Anmeldung in den Speicher. ' + ($merk -join ' ')
            $anzahl++
            Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Registry-Nutzlast' -Schwere 'Kritisch' -Titel $titel -Beschreibung $text.Trim($script:WaechterAsciiLeerraum) -Ort $ort -Name $name -Wert $wert `
                -Aktion $aktion -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten -GemeldetRegistry $gemeldet
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A14 Korrelation' -Element ('Registry ' + [string]$g.Schluessel) -Fehler $_ }
    }
    foreach ($e in $z.Dateien.Values) {
        if ($anzahl -ge $MaxFunde) { return }
        try {
            $pfad = [string]$e.Schluessel
            if (-not $pfad) { continue }
            $zg = Get-PersistenzZugriff -Kontext $Kontext -Pfad $pfad
            if ($zg.Netzwerk) {
                if ($z.NetzGemeldet.Contains($pfad) -or -not (Get-PersistenzIstStartDatei $pfad)) { continue }
                if (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere 'Hoch') { continue }
                $leser = Get-PersistenzLeser -Kontext $Kontext -Art Datei -Schluessel $pfad
                if ($leser.Count -eq 0) { continue }
                $lt = Get-PersistenzLeserText $leser
                $grund = [string]$zg.Grund; if (-not $grund) { $grund = $script:WaechterNetzwerkPfadGrund }
                $daten = @{ Quelle = 'Korrelation'; Leser = $lt; NetzPfade = [string[]]@($pfad); NichtGeprueft = $grund }
                $kurz = $pfad; $pos = $pfad.LastIndexOfAny([char[]]@([char]'\', [char]'/')); if ($pos -ge 0 -and $pos -lt $pfad.Length - 1) { $kurz = $pfad.Substring($pos + 1) }
                $anzahl++
                Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ziel' -Schwere 'Hoch' -Titel ('Autostart verwendet eine Datei aus dem Netz: ' + (Get-WaechterKurztext $kurz 80)) `
                    -Beschreibung ((Get-PersistenzNetzText @($pfad)) + '. Verwendet von: ' + $lt + '.') -Ort $pfad -Name $kurz -Wert '' `
                    -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren @('startet-aus-netz', 'autostart-ziel') -Punkte 50 -Daten $daten -GemeldetDatei @($pfad)
                continue
            }
            if ($zg.Mehrdeutig) {
                if ($z.MehrdeutigGemeldet.Contains($pfad) -or $z.MehrdeutigGemeldet.Contains([string]$zg.Pfad)) { continue }
                if (-not ((Get-PersistenzIstStartDatei $pfad) -or (Get-PersistenzIstStartDatei (Get-PersistenzOhneMehrdeutigEnde $pfad)))) { continue }
                if (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere 'Hoch') { continue }
                $leser = Get-PersistenzLeser -Kontext $Kontext -Art Datei -Schluessel $pfad
                if ($leser.Count -eq 0) { continue }
                $lt = Get-PersistenzLeserText $leser
                $md = Get-PersistenzMehrdeutigZusatz -Zugriff $zg -Was 'Die Datei'
                $daten = @{ Quelle = 'Korrelation'; Leser = $lt }
                foreach ($k in $md.Daten.Keys) { $daten[$k] = $md.Daten[$k] }
                $kurz = $pfad; $pos = $pfad.LastIndexOf([char]'\'); if ($pos -ge 0 -and $pos -lt $pfad.Length - 1) { $kurz = $pfad.Substring($pos + 1) }
                $anzahl++
                Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ziel' -Schwere 'Hoch' -Titel ('Autostart verwendet eine Datei mit mehrdeutigem Namen: ' + (Get-WaechterKurztext $kurz 80)) `
                    -Beschreibung ($md.Text + ' Verwendet von: ' + $lt + '.') -Ort $pfad -Name $kurz -Wert '' `
                    -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren @('mehrdeutiger-name', 'autostart-ziel', 'nicht-auswertbar') -Punkte 50 -Daten $daten -GemeldetDatei @($pfad)
                continue
            }
            if (-not $zg.Datei) { continue }
            $np = [string]$zg.Normiert
            if ((Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere 'Kritisch') -or (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $np -Schwere 'Kritisch') -or (Test-WaechterAusgeschlossen -Pfad $np)) { continue }
            $leser = Get-PersistenzLeser -Kontext $Kontext -Art Datei -Schluessel $pfad
            if ($leser.Count -eq 0) { continue }
            $endung = [System.IO.Path]::GetExtension($np).ToLowerInvariant()
            $schwere = $null; $ind = [System.Collections.Generic.List[string]]::new(); $text = ''; $punkte = 0; $titel = ''
            $daten = @{ Quelle = 'Korrelation'; Leser = (Get-PersistenzLeserText $leser) }
            if (-not $script:PersistenzPeEndungen.Contains($endung) -and -not $script:PersistenzSkriptEndungen.Contains($endung)) {
                $pe = Get-WaechterPEInfo -Pfad $np
                if ($pe.NichtGeprueft -or -not $pe.IstPE) { continue }
                $sig = Get-WaechterSignatur -Pfad $np
                if ($sig.IstGueltig -and ($sig.IstMicrosoft -or $sig.IstBekannt)) { continue }
                $schwere = 'Kritisch'; $punkte = 80; $ind.Add('getarnte-programmdatei'); $ind.Add('pe-versteckt')
                $daten.SignaturStatus = [string]$sig.Status
                $titel = 'Getarntes Programm wird automatisch gestartet: ' + [System.IO.Path]::GetFileName($np)
                $text = 'Die Datei ' + $np + ' sieht durch ihre Endung "' + $endung + '" harmlos aus, ist aber ein Windows-Programm (Programmcode mit falscher Endung). Sie wird von einem Autostart verwendet: ' + $daten.Leser + '. So tarnt Schadsoftware ihre Programmdateien.'
            } elseif ($script:PersistenzSkriptEndungen.Contains($endung) -and (Test-WaechterBenutzerPfad $np)) {
                $st = Get-PersistenzSkriptText -Kontext $Kontext -Pfad $np
                if (-not $st) { continue }
                $bw = Test-WaechterBefehl -Text $st
                if ($bw.Punkte -lt 50) { continue }
                $schwere = 'Hoch'; $punkte = [int]$bw.Punkte
                foreach ($i in $bw.Indikatoren) { $ind.Add($i) }
                if (Get-PersistenzLoaderTreffer $bw.Indikatoren) { $schwere = 'Kritisch' }
                $ind.Add('skript-benutzerpfad')
                $titel = 'Auffaelliges Skript wird automatisch gestartet: ' + [System.IO.Path]::GetFileName($np)
                $text = 'Das Skript ' + $np + ' liegt in einem Benutzerordner und wird von einem Autostart verwendet: ' + $daten.Leser + '. Es enthaelt auffaellige Befehle: ' + $bw.Beschreibung + '.'
            } else { continue }
            if ((Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere $schwere) -or (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $np -Schwere $schwere)) { continue }
            $ind.Add('autostart-ziel')
            $daten = Get-PersistenzDateiDaten -Daten $daten -Pfad $np
            $anzahl++
            Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Autostart-Ziel' -Schwere $schwere -Titel $titel -Beschreibung $text -Ort $np -Name ([System.IO.Path]::GetFileName($np)) `
                -Wert '' -Aktion (New-WaechterAktion -Typ Datei -Pfad $np) -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten -GemeldetDatei @($np, $pfad)
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A14 Korrelation' -Element ('Datei ' + [string]$e.Schluessel) -Fehler $_ }
    }
}

function New-PersistenzBreitensucheEintrag {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name,
          $Daten = $null, [bool]$Binaer = $false)
    return [pscustomobject]@{ Schluessel = $Schluessel; Name = $Name; Daten = $Daten; Binaer = $Binaer }
}

function Find-PersistenzRegistryBreitensuche {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$Wurzel = 'HKCU:\Software', [int]$MaxTiefe = 6,
          [int]$BudgetMs = 8000, [int]$MaxFunde = 20)
    $mu = Get-PersistenzMuster
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $auslassen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($a in @('Microsoft\Windows\CurrentVersion\CloudStore', 'Microsoft\Windows\Shell\Bags', 'Microsoft\Windows\Shell\BagMRU',
                     'Classes\Local Settings', 'Microsoft\Office', 'Microsoft\Windows\CurrentVersion\Explorer\ComDlg32',
                     'Microsoft\Windows\CurrentVersion\Explorer\RecentDocs', 'Microsoft\Windows\CurrentVersion\Explorer\UserAssist',
                     'Microsoft\Windows\CurrentVersion\Explorer\TaskBand', 'Classes\CLSID', 'Classes\WOW6432Node\CLSID',
                     'Classes\Wow6432Node\CLSID', 'Wow6432Node\Classes\CLSID')) { [void]$auslassen.Add($a) }
    $basis = Open-WaechterRegistrySchluessel -Pfad $Wurzel
    if ($null -eq $basis) { return }
    $psWurzel = ConvertTo-WaechterPsRegPfad $Wurzel
    $kandidaten = [System.Collections.Generic.List[object]]::new()
    $schlange = New-Object 'System.Collections.Generic.Queue[object]'
    $schlange.Enqueue([pscustomobject]@{ Rel = ''; Tiefe = 0 })
    $schluessel = 0; $abgebrochen = $false; $verweigert = 0
    $ohneExpand = [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
    $pruefung = 'Persistenz A3 Registry-Breitensuche'
    try {
        while ($schlange.Count -gt 0) {
            if ($uhr.ElapsedMilliseconds -gt $BudgetMs) { $abgebrochen = $true; break }
            $eintrag = $schlange.Dequeue()
            $rel = $eintrag.Rel
            $ps = $psWurzel; if ($rel) { $ps = $psWurzel + '\' + $rel }
            $k = $null
            if ($rel) {
                try { $k = $basis.OpenSubKey($rel, $false) }
                catch [System.Security.SecurityException], [System.UnauthorizedAccessException] { $verweigert++; continue }
                catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung $pruefung -Element ('Schluessel ' + $ps) -Fehler $_; continue }
            } else { $k = $basis }
            if ($null -eq $k) { continue }
            $schluessel++
            try {
                $namen = $null
                try { $namen = $k.GetValueNames() }
                catch { $namen = $null; Write-PersistenzElementFehler -Kontext $Kontext -Pruefung $pruefung -Element ('Schluessel ' + $ps) -Fehler $_ }
                if ($null -ne $namen) {
                    foreach ($n in $namen) {
                        $v = $null
                        try { $v = $k.GetValue($n, $null, $ohneExpand) }
                        catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung $pruefung -Element ('Wert ' + $ps + '\' + [string]$n) -Fehler $_; continue }
                        if ($null -eq $v) { continue }
                        $kand = $false; $binaer = $false
                        if ($v -is [string]) { $kand = ($v.Length -gt 8192) }
                        elseif ($v -is [byte[]]) { $kand = ($v.Length -gt 65536); $binaer = $true }
                        elseif ($v -is [string[]]) { $v = ($v -join "`n"); $kand = ($v.Length -gt 8192) }
                        if (-not $kand) { continue }
                        if (-not $binaer -and -not $mu.BlobLauf.IsMatch($v)) { continue }
                        $kandidaten.Add((New-PersistenzBreitensucheEintrag -Schluessel $ps -Name ([string]$n) -Daten $v -Binaer $binaer))
                        if ($kandidaten.Count -ge 200) { break }
                    }
                }
                if ($eintrag.Tiefe -lt $MaxTiefe -and $kandidaten.Count -lt 200) {
                    $unter = $null
                    try { $unter = $k.GetSubKeyNames() }
                    catch { $unter = $null; Write-PersistenzElementFehler -Kontext $Kontext -Pruefung $pruefung -Element ('Schluessel ' + $ps) -Fehler $_ }
                    if ($null -ne $unter) {
                        foreach ($u in $unter) {
                            $r2 = $u; if ($rel) { $r2 = $rel + '\' + $u }
                            if ($auslassen.Contains($r2)) { continue }
                            $schlange.Enqueue([pscustomobject]@{ Rel = $r2; Tiefe = ($eintrag.Tiefe + 1) })
                        }
                    }
                }
            } finally { if ($rel) { $k.Close() } }
        }
    } finally { $basis.Close() }
    if ($verweigert -gt 0) { Get-PersistenzHinweis -Kontext $Kontext -Typ Info -Text ('Persistenz: Registry-Breitensuche: {0} Schluessel ohne Leserecht uebersprungen (nicht geprueft).' -f $verweigert) }
    if ($abgebrochen) { Get-PersistenzHinweis -Kontext $Kontext -Text ('Persistenz: Registry-Breitensuche nach ' + $BudgetMs + ' ms beendet (' + $schluessel + ' Schluessel geprueft, Rest aus Zeitgruenden ausgelassen).') }
    else { Write-WaechterStatus -Typ Detail ('Persistenz: Registry-Breitensuche vollstaendig (' + $schluessel + ' Schluessel, ' + $kandidaten.Count + ' Kandidaten).') }
    $anzahl = 0
    foreach ($c in $kandidaten) {
        if ($anzahl -ge $MaxFunde) { break }
        try {
            foreach ($f in (Find-PersistenzBreitensucheBewertung -Kontext $Kontext -Eintrag $c)) { $anzahl++; $f }
        } catch { Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz A3 Registry-Breitensuche' -Element ('Wert ' + [string]$c.Schluessel + '\' + [string]$c.Name) -Fehler $_ }
    }
}

function Find-PersistenzBreitensucheBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
    $mu = Get-PersistenzMuster
    $c = $Eintrag
    $id = $c.Schluessel + '\' + $c.Name
    if ((Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $id -Schwere 'Kritisch') -or (Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $c.Schluessel -Schwere 'Kritisch')) { return }
    $text = $c.Daten; $art = 'String'
    if ($c.Binaer) { $text = Get-PersistenzRegText $c.Daten; $art = 'Binary' }
    $a = Get-PersistenzNutzlastAnalyse -Kontext $Kontext -Wert $text -MinKodiert 8192 -Binaer:$c.Binaer -MinBinaer 65536
    $leser = Get-PersistenzLeser -Kontext $Kontext -Art Wert -Schluessel $c.Schluessel -Name $c.Name
    foreach ($l in (Get-PersistenzLeser -Kontext $Kontext -Art Schluessel -Schluessel $c.Schluessel)) { $leser.Add($l) }
    $korreliert = ($leser.Count -gt 0)
    $kodiertLesbar = ($a.IstKodiert -and -not $a.IstPE -and $null -ne $a.DekodiertText)
    $dekMerkmale = ($kodiertLesbar -and $a.DekodiertPunkte -ge 10)
    if (-not $korreliert -and -not $a.IstPE -and $a.Punkte -lt 25 -and -not $kodiertLesbar) {
        if ($null -ne $a.DekodiertText) { return }
        if ($a.Kopf -and $mu.HarmloserKopf.IsMatch([string]$a.Kopf)) { return }
        if ([string]::Equals([string]$a.Art, 'Keine', [System.StringComparison]::Ordinal)) { return }
        if ($c.Binaer -and $a.Entropie -lt 7.2) { return }
    }
    $ind = New-Object System.Collections.Generic.List[string]
    foreach ($i in $a.Indikatoren) { $ind.Add($i) }
    $ind.Add('registry-blob')
    $loader = Get-PersistenzLoaderTreffer $a.Indikatoren
    $schwere = Get-PersistenzSchwere -Basis 'Mittel' -Punkte $a.Punkte -Loader:$loader -KritischErlaubt:($korreliert -or $a.IstPE)
    if ($korreliert -or $a.IstPE) { $schwere = 'Kritisch' }
    elseif ($kodiertLesbar) {
        if ($dekMerkmale) { $schwere = Get-PersistenzSchwere -Basis 'Mittel' -Punkte $a.DekodiertPunkte -Loader:$loader }
        else { $schwere = 'Niedrig' }
    }
    if ((Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $id -Schwere $schwere) -or (Test-WaechterGemeldet -Kontext $Kontext -Art Registry -Schluessel $c.Schluessel -Schwere $schwere)) { return }
    $groesse = $c.Daten.Length
    $einheit = 'Zeichen'; if ($c.Binaer) { $einheit = 'Bytes' }
    $beschreibung = 'Unter ' + $c.Schluessel + ' steht im Wert "' + $c.Name + '" ein grosser Datenblock (' + $groesse + ' ' + $einheit + '). Programme speichern dort normalerweise nur kurze Einstellungen. Grosse kodierte oder verschluesselte Bloecke koennen versteckten Schadcode enthalten (dateilose Schadsoftware). ' + ($a.Merkmale -join ' ')
    if ($korreliert) { $beschreibung += ' Die Daten werden von einem Autostart gelesen: ' + (Get-PersistenzLeserText $leser) + '.'; $ind.Add('von-autostart-gelesen') }
    elseif ($dekMerkmale) { $beschreibung += ' Der dekodierte Text enthaelt auffaellige Befehle. Einen Autostart, der ihn liest, hat der Waechter nicht gefunden. Wenn du das zugehoerige Programm nicht kennst, entferne den Wert.' }
    elseif ($kodiertLesbar -and [string]::Equals([string]$schwere, 'Niedrig', [System.StringComparison]::Ordinal)) { $beschreibung += ' Dekodiert ist es lesbarer Text ohne auffaellige Befehle, und es gibt keinen Hinweis, dass ein Autostart ihn liest. Wenn du das zugehoerige Programm kennst, ist der Eintrag wahrscheinlich harmlos.' }
    elseif ([string]::Equals([string]$schwere, 'Mittel', [System.StringComparison]::Ordinal)) { $beschreibung += ' Es gibt keinen Hinweis, dass ein Autostart diese Daten liest. Wenn das zugehoerige Programm bekannt ist, ist der Eintrag wahrscheinlich harmlos.' }
    $daten = @{ Quelle = 'Registry-Breitensuche'; Groesse = $groesse; Art = $art; Entropie = $a.Entropie; WertHash = (Get-WaechterHash -Text $text) }
    Get-PersistenzNeuerFund -Kontext $Kontext -Kategorie 'Registry-Nutzlast' -Schwere $schwere -Titel ('Grosser Datenblock in der Registry ("' + $c.Name + '")') -Beschreibung $beschreibung.Trim($script:WaechterAsciiLeerraum) `
        -Ort $c.Schluessel -Name $c.Name -Wert $text -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $c.Schluessel -Name $c.Name) -Indikatoren $ind.ToArray() `
        -Punkte $a.Punkte -Daten $daten -GemeldetRegistry @($id)
}

function Invoke-WaechterPersistenz {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $persistenzUhr = [System.Diagnostics.Stopwatch]::StartNew()
    $Kontext.Cache.Remove('Persistenz.Zustand')
    $persistenzZustand = Get-PersistenzZustand -Kontext $Kontext
    $persistenzSchritte = @(
        @('A0 Ladeketten', 3, { Find-PersistenzLadeketten -Kontext $Kontext }),
        @('A1 Winlogon', 10, { Find-PersistenzWinlogon -Kontext $Kontext }),
        @('A2 Anmeldeskript und Umgebung', 15, { Find-PersistenzUmgebung -Kontext $Kontext }),
        @('A3 CLSID-Nutzlasten', 20, { Find-PersistenzClsidNutzlast -Kontext $Kontext }),
        @('A4 Run-Schluessel', 28, { Find-PersistenzRunWerte -Kontext $Kontext }),
        @('A13 Konsolen-AutoRun', 32, { Find-PersistenzKonsolenAutoRun -Kontext $Kontext }),
        @('A13 PowerShell-Profile', 35, { Find-PersistenzProfile -Kontext $Kontext }),
        @('A5 Ordner-Umleitung', 38, { Find-PersistenzOrdnerUmleitung -Kontext $Kontext }),
        @('A5 Autostart-Ordner', 40, { Find-PersistenzAutostartOrdner -Kontext $Kontext }),
        @('A6 Geplante Aufgaben', 48, { Find-PersistenzAufgaben -Kontext $Kontext }),
        @('A12 COM-Hijacking', 54, { Find-PersistenzComHijacking -Kontext $Kontext }),
        @('A12 Shell-Hijacking', 58, { Find-PersistenzShellHijacking -Kontext $Kontext }),
        @('A9 IFEO und Bedienungshilfen', 64, { Find-PersistenzIfeo -Kontext $Kontext }),
        @('A10 DLL-Injektion', 68, { Find-PersistenzDllInjektion -Kontext $Kontext }),
        @('A11 Systemerweiterungen', 72, { Find-PersistenzSystemerweiterungen -Kontext $Kontext }),
        @('A7 Dienste und Treiber', 80, { Find-PersistenzDienste -Kontext $Kontext }),
        @('A8 WMI-Abonnements', 86, { Find-PersistenzWmi -Kontext $Kontext }),
        @('A15 Active Setup', 89, { Find-PersistenzActiveSetup -Kontext $Kontext }),
        @('A14 Korrelation', 92, { Find-PersistenzKorrelation -Kontext $Kontext })
    )
    try {
        foreach ($persistenzSchritt in $persistenzSchritte) {
            Write-WaechterStatus -Typ Fortschritt -Text ('Persistenz: ' + $persistenzSchritt[0]) -Prozent $persistenzSchritt[1]
            foreach ($persistenzObjekt in (Invoke-WaechterPruefung -Pruefung ('Persistenz ' + $persistenzSchritt[0]) -Block $persistenzSchritt[2])) {
                if ($null -ne $persistenzObjekt -and $persistenzObjekt.PSObject.TypeNames.Contains('Waechter.Fund')) { $persistenzObjekt }
            }
        }
        $persistenzRest = 18000 - $persistenzUhr.ElapsedMilliseconds; $persistenzMax = 8000
        if ($Kontext.Schnell) { $persistenzRest = 9000 - $persistenzUhr.ElapsedMilliseconds; $persistenzMax = 3000 }
        $persistenzBudget = [int][Math]::Min($persistenzMax, $persistenzRest)
        if ($persistenzBudget -ge 500) {
            Write-WaechterStatus -Typ Fortschritt -Text 'Persistenz: A3 Registry-Breitensuche' -Prozent 95
            foreach ($persistenzObjekt in (Invoke-WaechterPruefung -Pruefung 'Persistenz A3 Registry-Breitensuche' -Block { Find-PersistenzRegistryBreitensuche -Kontext $Kontext -BudgetMs $persistenzBudget })) {
                if ($null -ne $persistenzObjekt -and $persistenzObjekt.PSObject.TypeNames.Contains('Waechter.Fund')) { $persistenzObjekt }
            }
        } else {
            Get-PersistenzHinweis -Kontext $Kontext -Text 'Persistenz: Registry-Breitensuche aus Zeitgruenden uebersprungen.' -Typ Info
        }
    } catch {
        Write-PersistenzElementFehler -Kontext $Kontext -Pruefung 'Persistenz Ablauf' -Element 'Interner Fehler, Pruefung unvollstaendig' -Fehler $_
    }
    $persistenzOnline = $persistenzZustand.NurOnline.Count + [int]$persistenzZustand.NurOnlineAnzahl
    if ($persistenzOnline -gt 0) { Write-WaechterStatus -Typ Info ('{0} Dateien liegen nur online und wurden nicht geprueft.' -f $persistenzOnline) }
    if ($persistenzZustand.NichtPruefbar.Count -gt 0) {
        $persistenzBeispiele = [System.Collections.Generic.List[string]]::new()
        foreach ($persistenzPaar in $persistenzZustand.NichtPruefbar.GetEnumerator()) {
            if ($persistenzBeispiele.Count -ge 3) { break }
            $persistenzBeispiele.Add((Get-WaechterKurztext $persistenzPaar.Key 160) + ' (' + $persistenzPaar.Value + ')')
        }
        Write-WaechterStatus -Typ Warnung ('Persistenz: {0} Pfade aus Autostart-Eintraegen nicht geprueft, z.B. {1}.' -f $persistenzZustand.NichtPruefbar.Count, ($persistenzBeispiele -join '; '))
    }
    Write-WaechterStatus -Typ Fortschritt -Text 'Persistenz: fertig' -Prozent 100
    Write-WaechterStatus -Typ Detail ('Persistenz: ' + $persistenzZustand.AnzahlFunde + ' Funde in ' + $persistenzUhr.ElapsedMilliseconds + ' ms.')
}
