$script:QuarantaeneIdMuster          = '^q-[0-9]{8}-[0-9]{4}\z'
$script:QuarantaeneSicherungIdMuster = '^s-[0-9]{8}-[0-9]{6}-[0-9a-f]{4}\z'
$script:QuarantaeneEintragName       = 'eintrag.json'
$script:QuarantaeneEintragFormat     = 2
$script:QuarantaeneSicherungName     = 'original.quarantaene'
$script:QuarantaeneSicherungFormat   = 'Waechter-Quarantaene-Sicherung'
$script:QuarantaeneMaxSicherung      = 268435456
$script:QuarantaeneVerschleierung    = $script:WaechterXorVerfahren
$script:QuarantaeneMaxWarnungen      = 50
$script:QuarantaeneAnzeigeRoh   = 1048576
$script:QuarantaeneAnzeigeDaten = New-WaechterRegex -MitGrossKlein -Muster '[A-Za-z0-9+/]{40,}={0,2}|(?:(?:0[xX])?[0-9A-Fa-f]{2}(?:[ \t]*[,;][ \t]*|[ \t]+)){15,}(?:0[xX])?[0-9A-Fa-f]{2}'
$script:QuarantaeneAnzeigeHttp  = New-WaechterRegex -Muster '\bhttp(s?)(?=://)'
$script:QuarantaeneAnzeigeZeichen = [char[]]'0123456789+/,;'
$script:QuarantaeneAnzeigeErsatz = [System.Text.RegularExpressions.MatchEvaluator] {
    param($m)
    if ($m.Value.IndexOfAny($script:QuarantaeneAnzeigeZeichen) -lt 0) { return $m.Value }
    return ('[Daten, ' + $m.Length + ' Zeichen entfernt]')
}
$script:QuarantaeneAdminText         = 'Adminrechte noetig - Waechter als Administrator starten (Menue 5).'
$script:QuarantaeneMaxSchluessel     = 5000
$script:QuarantaeneMaxWerte          = 20000
$script:QuarantaeneAufgabenAdapter   = $null
$script:QuarantaeneDienstAdapter     = $null
$script:QuarantaeneProjektVorschauFunktion    = 'Get-WaechterProjektBereinigungVorschau'
$script:QuarantaeneProjektBereinigungFunktion = 'Invoke-WaechterProjektBereinigung'
$script:QuarantaeneLetzteZusammenfassung      = $null
$script:QuarantaeneGuid = '\{[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\}'
$script:QuarantaeneRegArten = @('String', 'ExpandString', 'MultiString', 'DWord', 'QWord', 'Binary', 'None')
$script:QuarantaeneHives    = @('HKCU', 'HKLM', 'HKU', 'HKCR')
$script:QuarantaeneUnsichtbarMuster = & {
    $sb = [System.Text.StringBuilder]::new('[\p{Cc}\p{Cf}\p{Co}\p{Cs}\p{Cn}\p{Zl}\p{Zp}')
    foreach ($b in @(@(0x00A0, 0x00A0), @(0x00AD, 0x00AD), @(0x034F, 0x034F), @(0x115F, 0x1160), @(0x17B4, 0x17B5), @(0x180E, 0x180E), @(0x2000, 0x200F),
                     @(0x2028, 0x202F), @(0x205F, 0x206F), @(0x3000, 0x3000), @(0x3164, 0x3164), @(0xFEFF, 0xFEFF), @(0xFFA0, 0xFFA0))) {
        [void]$sb.AppendFormat('{0}u{1:X4}', [char]92, [int]$b[0])
        if ([int]$b[1] -ne [int]$b[0]) { [void]$sb.AppendFormat('-{0}u{1:X4}', [char]92, [int]$b[1]) }
    }
    [void]$sb.Append(']')
    $sb.ToString()
}

$script:QuarantaeneSchluesselBereiche = @(
    @{ Name = 'COM-Klasse (HKLM\Software\Classes\CLSID)'; Hives = @('HKLM')
       Muster = ('^SOFTWARE\\(?:WOW6432Node\\)?Classes\\(?:WOW6432Node\\)?CLSID\\' + $script:QuarantaeneGuid + '(?:\\.*)?\z') }
    @{ Name = 'Image File Execution Options'; Hives = @('HKLM')
       Muster = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Image File Execution Options\\[^\\]+(?:\\.*)?\z' }
    @{ Name = 'SilentProcessExit'; Hives = @('HKLM')
       Muster = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\SilentProcessExit\\[^\\]+(?:\\.*)?\z' }
    @{ Name = 'Active Setup'; Hives = @('HKLM', 'HKCU')
       Muster = ('^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Active Setup\\Installed Components\\' + $script:QuarantaeneGuid + '(?:\\.*)?\z') }
    @{ Name = 'Winlogon-Erweiterung (Notify)'; Hives = @('HKLM')
       Muster = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Winlogon\\Notify\\[^\\]+(?:\\.*)?\z' }
    @{ Name = 'Druckmonitor'; Hives = @('HKLM')
       Muster = '^SYSTEM\\(?:CurrentControlSet|ControlSet[0-9]{3})\\Control\\Print\\Monitors\\[^\\]+(?:\\.*)?\z'
       Ausnahme = '^SYSTEM\\(?:CurrentControlSet|ControlSet[0-9]{3})\\Control\\Print\\Monitors\\(?:Local Port|Standard TCP/IP Port|USB Monitor|WSD Port|Appmon|IPP Port|Universal Print Monitor|Microsoft Shared Fax Monitor|Microsoft Document Imaging Writer Monitor)(?:\\.*)?\z' }
)
$script:QuarantaeneKlassenContainer = @('CLSID', 'Interface', 'TypeLib', 'AppID', 'Applications', 'SystemFileAssociations',
    'Directory', 'Drive', 'Folder', '*', 'AllFilesystemObjects', 'DesktopBackground', 'ActivatableClasses', 'PackagedCom', 'Extensions', 'MIME')

$script:QuarantaeneWindowsOrdner = 'C:\Windows'
try { $script:QuarantaeneWindowsOrdner = ([Environment]::GetFolderPath('Windows')).TrimEnd('\') } catch { }
if ([string]::IsNullOrEmpty($script:QuarantaeneWindowsOrdner)) { $script:QuarantaeneWindowsOrdner = 'C:\Windows' }
$script:QuarantaeneSystemOrdner = $script:QuarantaeneWindowsOrdner + '\System32'
try { $script:QuarantaeneSystemOrdner = ([Environment]::SystemDirectory).TrimEnd('\') } catch { }
if ([string]::IsNullOrEmpty($script:QuarantaeneSystemOrdner)) { $script:QuarantaeneSystemOrdner = $script:QuarantaeneWindowsOrdner + '\System32' }
$script:QuarantaeneSteuerSatz = '^SYSTEM\\(?:CurrentControlSet|ControlSet[0-9]{3})\\'
$script:QuarantaeneSollwertRegeln = @(
    @{ Name = 'Winlogon Shell'; Hives = @('HKLM', 'HKCU'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Winlogon\z'
       WertName = '^Shell\z'; Arten = @('String', 'ExpandString'); Soll = '^explorer\.exe\z' }
    @{ Name = 'Winlogon Userinit'; Hives = @('HKLM', 'HKCU'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Winlogon\z'
       WertName = '^Userinit\z'; Arten = @('String', 'ExpandString')
       Soll = ('^' + [regex]::Escape($script:QuarantaeneWindowsOrdner) + '\\system32\\userinit\.exe,?\z') }
    @{ Name = 'Winlogon VMApplet'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Winlogon\z'
       WertName = '^VMApplet\z'; Arten = @('String', 'ExpandString'); Soll = '^SystemPropertiesPerformance\.exe /pagefile\z' }
    @{ Name = 'Winlogon ShellInfrastructure'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Winlogon\z'
       WertName = '^ShellInfrastructure\z'; Arten = @('String', 'ExpandString'); Soll = '^sihost\.exe\z' }
    @{ Name = 'Winlogon ShellAppRuntime'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Winlogon\z'
       WertName = '^ShellAppRuntime\z'; Arten = @('String', 'ExpandString'); Soll = '^ShellAppRuntime\.exe\z' }
    @{ Name = 'Abgesicherter Modus AlternateShell'; Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\SafeBoot\z')
       WertName = '^AlternateShell\z'; Arten = @('String', 'ExpandString'); Soll = '^cmd\.exe\z' }
    @{ Name = 'Systemvariable windir'; Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\Session Manager\\Environment\z')
       WertName = '^windir\z'; Arten = @('ExpandString'); Soll = '^%SystemRoot%\z' }
    @{ Name = 'Autostart-Ordner (Startup)'; Hives = @('HKCU'); Schluessel = '^Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\User Shell Folders\z'
       WertName = '^Startup\z'; Arten = @('ExpandString'); Soll = '^%USERPROFILE%\\AppData\\Roaming\\Microsoft\\Windows\\Start Menu\\Programs\\Startup\z' }
    @{ Name = 'Autostart-Ordner (Common Startup)'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Explorer\\User Shell Folders\z'
       WertName = '^Common Startup\z'; Arten = @('ExpandString'); Soll = '^%ProgramData%\\Microsoft\\Windows\\Start Menu\\Programs\\Startup\z' }
    @{ Name = 'AppInit_DLLs (leeren)'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Windows\z'
       WertName = '^AppInit_DLLs\z'; Arten = @('String'); Soll = '^\z' }
    @{ Name = 'Hosts-Ordner (DataBasePath)'; Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Services\\Tcpip\\Parameters\z')
       WertName = '^DataBasePath\z'; Arten = @('ExpandString'); Soll = '^%SystemRoot%\\System32\\drivers\\etc\z' }
    @{ Name = 'LSA-Pakete (nur entfernen)'; Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\Lsa(?:\\OSConfig)?\z')
       WertName = '^(?:Authentication|Notification|Security) Packages\z'; Arten = @('MultiString'); Modus = 'Teilmenge'; Trenner = "`n ,"
       Geschuetzt = '^(?:msv1_0|scecli|rassfm|kdcpw|kerberos|schannel|wdigest|tspkg|pku2u|cloudap|negoexts|livessp|negotiate|credssp)(?:\.dll)?\z' }
    @{ Name = 'Systemstart-Programme (nur entfernen)'; Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\Session Manager\z')
       WertName = '^(?:BootExecute|BootExecuteNoPnpSync|SetupExecute|PlatformExecute)\z'; Arten = @('MultiString'); Modus = 'Teilmenge'; Trenner = "`n"
       Geschuetzt = '^autocheck\s+autochk\b' }
    @{ Name = 'UAC EnableLUA'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System\z'
       WertName = '^EnableLUA\z'; Arten = @('DWord'); Soll = '^1\z' }
    @{ Name = 'UAC ConsentPromptBehaviorAdmin'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System\z'
       WertName = '^ConsentPromptBehaviorAdmin\z'; Arten = @('DWord'); Soll = '^[1-5]\z' }
    @{ Name = 'UAC PromptOnSecureDesktop'; Hives = @('HKLM'); Schluessel = '^SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System\z'
       WertName = '^PromptOnSecureDesktop\z'; Arten = @('DWord'); Soll = '^1\z' }
)

$script:QuarantaeneNieLoeschenRegeln = @(
    @{ Hives = @('HKLM'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows NT\\CurrentVersion\\Winlogon\z'; WertName = '^(?:Shell|Userinit)\z' }
    @{ Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\Session Manager\\Environment\z')
       WertName = '^(?:Path|PATHEXT|ComSpec|windir|OS|PROCESSOR_ARCHITECTURE|NUMBER_OF_PROCESSORS|TEMP|TMP|PSModulePath|DriverData|USERNAME)\z' }
    @{ Hives = @('HKCU'); Schluessel = '^Environment\z'; WertName = '^(?:Path|TEMP|TMP)\z' }
    @{ Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\Lsa(?:\\OSConfig)?\z'); WertName = '^(?:Authentication|Notification|Security) Packages\z' }
    @{ Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\Session Manager\z'); WertName = '^BootExecute\z' }
    @{ Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Control\\SafeBoot\z'); WertName = '^AlternateShell\z' }
    @{ Hives = @('HKLM'); Schluessel = ($script:QuarantaeneSteuerSatz + 'Services\\Tcpip\\Parameters\z'); WertName = '^DataBasePath\z' }
    @{ Hives = @('HKLM', 'HKCU'); Schluessel = '^SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows\\CurrentVersion\\Explorer\\(?:User )?Shell Folders\z'; WertName = '^.*\z' }
)

$script:QuarantaeneKernDienste = @('RpcSs', 'RpcEptMapper', 'DcomLaunch', 'LSM', 'SamSs', 'Winmgmt', 'EventLog', 'PlugPlay',
    'Power', 'BFE', 'MpsSvc', 'WinDefend', 'WdNisSvc', 'SecurityHealthService', 'wscsvc', 'Schedule', 'ProfSvc', 'gpsvc',
    'CryptSvc', 'Dhcp', 'Dnscache', 'nsi', 'BrokerInfrastructure', 'SystemEventsBroker', 'CoreMessagingRegistrar',
    'StateRepository', 'UserManager', 'Wcmsvc', 'TrustedInstaller', 'msiserver', 'wuauserv', 'Sense', 'AudioSrv',
    'AudioEndpointBuilder', 'LanmanWorkstation', 'netprofm', 'NlaSvc', 'Themes', 'ShellHWDetection', 'TimeBrokerSvc',
    'KeyIso', 'VaultSvc', 'Appinfo', 'seclogon', 'EFS')

function Get-QuarantaeneFeld {
    param([AllowNull()][object]$Objekt, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Objekt) { return $null }
    $v = $null
    if ($Objekt -is [System.Collections.IDictionary]) {
        $gefunden = $false
        foreach ($k in $Objekt.Keys) {
            if ([string]::Equals([string]$k, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { $v = $Objekt[$k]; $gefunden = $true; break }
        }
        if (-not $gefunden) { return $null }
    } else {
        $p = $Objekt.PSObject.Properties[$Name]
        if ($null -eq $p) { return $null }
        $v = $p.Value
    }
    if ($null -eq $v) { return $null }
    return , $v
}

function Get-QuarantaeneKanon {
    param([AllowNull()][object]$Wert, [Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$Erlaubt)
    if ($null -eq $Wert) { return $null }
    $s = [string]$Wert
    foreach ($e in $Erlaubt) { if ([string]::Equals($s, $e, [System.StringComparison]::OrdinalIgnoreCase)) { return $e } }
    return $null
}

function Invoke-QuarantaeneFeldSetzen {
    param([Parameter(Mandatory = $true)][object]$Objekt, [Parameter(Mandatory = $true)][string]$Name, [AllowNull()][object]$Wert)
    if ($Objekt -is [System.Collections.IDictionary]) { $Objekt[$Name] = $Wert; return }
    $p = $Objekt.PSObject.Properties[$Name]
    if ($null -ne $p) { $p.Value = $Wert; return }
    $Objekt.PSObject.Properties.Add((New-Object System.Management.Automation.PSNoteProperty($Name, $Wert)))
}

function Get-QuarantaeneErgebnis {
    param([AllowNull()][object]$Id, [Parameter(Mandatory = $true)][string]$Ergebnis, [AllowNull()][object]$Text,
          [AllowNull()][object]$Sicherung, [AllowNull()][object]$QuarantaeneId)
    $i = $null; if (-not [string]::IsNullOrEmpty([string]$Id)) { $i = [string]$Id }
    $s = $null; if (-not [string]::IsNullOrEmpty([string]$Sicherung)) { $s = [string]$Sicherung }
    $q = $null; if (-not [string]::IsNullOrEmpty([string]$QuarantaeneId)) { $q = [string]$QuarantaeneId }
    $t = ''; if ($null -ne $Text) { $t = [string]$Text }
    return [pscustomobject]@{ Id = $i; Ergebnis = $Ergebnis; Text = $t; Sicherung = $s; QuarantaeneId = $q }
}

function Get-QuarantaeneAbbruch {
    param([Parameter(Mandatory = $true)][string]$Ergebnis, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [AllowNull()][string]$Typ)
    return [pscustomobject]@{ Ergebnis = $Ergebnis; Text = $Text; Typ = $Typ }
}

function Get-QuarantaeneIstAdmin {
    param([AllowNull()][object]$Kontext)
    $v = Get-QuarantaeneFeld $Kontext 'IstAdmin'
    if ($null -ne $v) { return [bool]$v }
    return [bool](Test-WaechterAdmin)
}

function Get-QuarantaeneTestmodus {
    return [bool]$script:WaechterTestModusAktiv
}

function Get-QuarantaeneKurz {
    param([AllowNull()][object]$Text, [int]$Max = 300)
    if ($null -eq $Text) { return '' }
    return [string](Get-WaechterKurztext -Text ([string]$Text) -Max $Max)
}

function Get-QuarantaeneFehlerText {
    param([AllowNull()][object]$Fehler, [AllowNull()][object]$Kontext)
    $ex = $Fehler
    if ($ex -is [System.Management.Automation.ErrorRecord]) { $ex = $ex.Exception }
    while ($null -ne $ex -and $null -ne $ex.InnerException -and
           ($ex -is [System.Management.Automation.RuntimeException] -or $ex -is [System.Reflection.TargetInvocationException])) { $ex = $ex.InnerException }
    if ($null -eq $ex) { return 'Unbekannter Fehler.' }
    $code = $ex.HResult -band 0xFFFF
    if ($ex -is [System.UnauthorizedAccessException] -or $ex -is [System.Security.SecurityException] -or
        ($ex -is [System.Runtime.InteropServices.COMException] -and $code -eq 5)) {
        if (Get-QuarantaeneIstAdmin $Kontext) { return 'Zugriff verweigert (auch mit Adminrechten) - der Eintrag ist geschuetzt.' }
        return ('Zugriff verweigert. ' + $script:QuarantaeneAdminText)
    }
    if ($ex -is [System.IO.IOException] -and ($code -eq 32 -or $code -eq 33)) {
        return 'Die Datei ist gerade in Benutzung (gesperrt). Bitte das Programm beenden oder den PC neu starten und danach erneut versuchen.'
    }
    $m = ([string]$ex.Message).Trim($script:WaechterAsciiLeerraum)
    if ($m.Length -eq 0) { $m = $ex.GetType().Name }
    return (Get-QuarantaeneKurz $m 400)
}

function Invoke-QuarantaeneProtokoll {
    param([Parameter(Mandatory = $true)][string]$Aktion, [AllowEmptyCollection()][object[]]$Teile)
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($t in $Teile) { if (-not [string]::IsNullOrEmpty([string]$t)) { $liste.Add((Get-QuarantaeneAnzeige $t 300)) } }
    $grund = Get-QuarantaeneNetzGrund -Pfad (Get-WaechterPfad -Art Protokoll)
    if ($null -ne $grund) { Write-WaechterStatus -Typ Warnung ('Aktionsprotokoll nicht geschrieben: ' + (Get-QuarantaeneKurz $grund 400)); return }
    Write-WaechterProtokoll -Aktion $Aktion -Text ($liste -join ' | ')
}

function Get-QuarantaeneBenutzer {
    $konto = Get-WaechterKonto
    if (-not [string]::IsNullOrEmpty([string]$konto.Domaene)) { return ([string]$konto.Domaene + '\' + [string]$konto.Name) }
    return [string]$konto.Name
}

function Get-QuarantaeneHex {
    param([AllowNull()][byte[]]$Bytes)
    if ($null -eq $Bytes) { return '' }
    return ([System.BitConverter]::ToString($Bytes).Replace('-', '').ToLowerInvariant())
}

function Get-QuarantaeneUtf16Bytes {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return , (New-Object byte[] 0) }
    $zeichen = $Text.ToCharArray()
    $bytes = New-Object byte[] ($zeichen.Length * 2)
    [System.Buffer]::BlockCopy($zeichen, 0, $bytes, 0, $bytes.Length)
    return , $bytes
}

function Get-QuarantaeneUtf16Text {
    param([AllowNull()][byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return '' }
    if (($Bytes.Length % 2) -ne 0) { throw 'Gesicherte Textdaten sind beschaedigt (ungerade Laenge).' }
    $zeichen = New-Object char[] ($Bytes.Length / 2)
    [System.Buffer]::BlockCopy($Bytes, 0, $zeichen, 0, $Bytes.Length)
    return [string]::new($zeichen)
}

function Get-QuarantaeneBytesMitNull {
    param([AllowEmptyCollection()][byte[]]$Bytes, [int]$Anzahl)
    if ($null -eq $Bytes) { $Bytes = New-Object byte[] 0 }
    $neu = New-Object byte[] ($Bytes.Length + $Anzahl)
    [System.Array]::Copy($Bytes, 0, $neu, 0, $Bytes.Length)
    return , $neu
}

function Get-QuarantaeneArgumentZeile {
    param([AllowEmptyCollection()][string[]]$Argumente)
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($a in $Argumente) {
        if (-not [string]::IsNullOrEmpty($a) -and $a -notmatch '[\s"]') { $teile.Add($a); continue }
        $e = [regex]::Replace($a, '(\\*)"', '$1$1\"')
        $e = [regex]::Replace($e, '(\\+)\z', '$1$1')
        $teile.Add('"' + $e + '"')
    }
    return ($teile -join ' ')
}

function Invoke-QuarantaeneProzess {
    param([Parameter(Mandatory = $true)][string]$Datei, [Parameter(Mandatory = $true)][string[]]$Argumente, [int]$TimeoutMs = 30000)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Datei
    $psi.Arguments = Get-QuarantaeneArgumentZeile $Argumente
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardInput = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    try {
        $p.StandardInput.Close()
        $aus = $p.StandardOutput.ReadToEndAsync()
        $err = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit($TimeoutMs)) {
            $beendet = ' (Programm beendet)'
            try { $p.Kill() } catch { $beendet = ' (Programm liess sich nicht beenden: ' + (Get-QuarantaeneFehlerText $_) + ')' }
            throw ('Zeitueberschreitung beim Aufruf von ' + [System.IO.Path]::GetFileName($Datei) + $beendet)
        }
        $p.WaitForExit()
        return [pscustomobject]@{ ExitCode = $p.ExitCode; Ausgabe = ([string]$aus.Result + ' ' + [string]$err.Result).Trim($script:WaechterAsciiLeerraum) }
    } finally { $p.Dispose() }
}

function Get-QuarantaeneRegBasis {
    param([Parameter(Mandatory = $true)][string]$Hive)
    $h = $null
    switch -Regex -CaseSensitive ($Hive) {
        '^HKCU\z' { $h = [Microsoft.Win32.RegistryHive]::CurrentUser }
        '^HKLM\z' { $h = [Microsoft.Win32.RegistryHive]::LocalMachine }
        '^HKU\z'  { $h = [Microsoft.Win32.RegistryHive]::Users }
    }
    if ($null -eq $h) { throw ('Unbekannter Registry-Zweig: ' + (Get-QuarantaeneKurz $Hive 40)) }
    return [Microsoft.Win32.RegistryKey]::OpenBaseKey($h, [Microsoft.Win32.RegistryView]::Registry64)
}

function Get-QuarantaeneRegZiel {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $null }
    $t = Split-WaechterRegPfad $Pfad
    if ($null -eq $t -or -not [bool]$t.Exakt -or [bool]$t.Gekuerzt) { return $null }
    $hive = Get-QuarantaeneKanon $t.Hive $script:QuarantaeneHives; $unter = [string]$t.Unterpfad
    if ($null -eq $hive -or $unter.Length -eq 0 -or [regex]::IsMatch($unter, '[\x00-\x1F\x7F]')) { return $null }
    foreach ($seg in $unter.Split('\')) {
        if ($seg.Length -eq 0 -or [string]::Equals($seg, '.', [System.StringComparison]::Ordinal) -or [string]::Equals($seg, '..', [System.StringComparison]::Ordinal) -or $seg.IndexOf([char]0) -ge 0) { return $null }
    }
    if ([string]::Equals($hive, 'HKU', [System.StringComparison]::Ordinal)) {
        $sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $teile = $unter.Split([char[]]@('\'), 2)
        $rest = ''; if ($teile.Length -gt 1) { $rest = $teile[1] }
        if ([string]::Equals($teile[0], $sid, [System.StringComparison]::OrdinalIgnoreCase)) { $hive = 'HKCU'; $unter = $rest }
        elseif ([string]::Equals($teile[0], ($sid + '_Classes'), [System.StringComparison]::OrdinalIgnoreCase)) { $hive = 'HKCU'; $unter = 'Software\Classes'; if ($rest.Length -gt 0) { $unter += '\' + $rest } }
        if ($unter.Length -eq 0) { return $null }
    } elseif ([string]::Equals($hive, 'HKCR', [System.StringComparison]::Ordinal)) {
        $benutzer = 'Software\Classes\' + $unter
        $basis = Get-QuarantaeneRegBasis 'HKCU'
        $k = $null
        try { $k = $basis.OpenSubKey($benutzer, $false) } catch { return $null } finally { $basis.Close() }
        if ($null -ne $k) { $k.Close(); $hive = 'HKCU'; $unter = $benutzer }
        else { $hive = 'HKLM'; $unter = 'SOFTWARE\Classes\' + $unter }
    }
    $lang = 'HKEY_USERS'
    if ([string]::Equals($hive, 'HKCU', [System.StringComparison]::Ordinal)) { $lang = 'HKEY_CURRENT_USER' }
    elseif ([string]::Equals($hive, 'HKLM', [System.StringComparison]::Ordinal)) { $lang = 'HKEY_LOCAL_MACHINE' }
    $ps = $hive + ':\' + $unter
    if ($unter.TrimEnd($script:WaechterAsciiLeerraum).Length -ne $unter.Length) { $ps += '\' }
    $rund = Split-WaechterRegPfad $ps
    if ($null -eq $rund -or -not [bool]$rund.Exakt -or [bool]$rund.Gekuerzt -or
        -not [string]::Equals([string]$rund.Hive, $hive, [System.StringComparison]::Ordinal) -or
        -not [string]::Equals([string]$rund.Unterpfad, $unter, [System.StringComparison]::Ordinal)) { return $null }
    return [pscustomobject]@{
        Hive = $hive; Unterpfad = $unter; PsPfad = $ps; RegPfad = ($lang + '\' + $unter)
        BrauchtAdmin = (-not [string]::Equals($hive, 'HKCU', [System.StringComparison]::Ordinal)); Angefragt = $Pfad
    }
}

function Get-QuarantaeneRegPfadFehler {
    param([AllowNull()][string]$Pfad)
    $t = $null
    if (-not [string]::IsNullOrEmpty($Pfad)) { $t = Split-WaechterRegPfad $Pfad }
    if ($null -ne $t -and (-not [bool]$t.Exakt -or [bool]$t.Gekuerzt)) {
        return ('Registry-Pfad im Bericht nicht eindeutig: Windows liest ihn auf verschiedenen Wegen verschieden (Leerraum am Rand, doppelter Trenner oder NUL) - keine Aktion. Pruefe den Schluessel bitte von Hand: ' + (Get-QuarantaeneKurz $Pfad 200))
    }
    return ('Ungueltiger Registry-Pfad im Bericht: ' + (Get-QuarantaeneKurz $Pfad 200))
}

function Get-QuarantaeneRegSchluessel {
    param([Parameter(Mandatory = $true)][object]$Ziel, [switch]$Schreiben)
    $basis = Get-QuarantaeneRegBasis $Ziel.Hive
    try { return $basis.OpenSubKey($Ziel.Unterpfad, [bool]$Schreiben) } finally { $basis.Close() }
}

function Get-QuarantaeneRegWertName {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel, [AllowEmptyString()][string]$Name)
    foreach ($n in $Schluessel.GetValueNames()) { if ([string]::Equals($n, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { return $n } }
    return $null
}

function Get-QuarantaeneRegTypName {
    param([AllowNull()][string]$Art)
    switch -Regex -CaseSensitive ($Art) {
        '^String\z' { return 'REG_SZ' } '^ExpandString\z' { return 'REG_EXPAND_SZ' } '^MultiString\z' { return 'REG_MULTI_SZ' }
        '^DWord\z' { return 'REG_DWORD' } '^QWord\z' { return 'REG_QWORD' } '^Binary\z' { return 'REG_BINARY' } '^None\z' { return 'REG_NONE' }
    }
    return ('unbekannt (' + (Get-QuarantaeneKurz $Art 40) + ')')
}

function Get-QuarantaeneRegDaten {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    $art = [string]$Schluessel.GetValueKind($Name)
    $roh = $Schluessel.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $bytes = $null; $daten = $null; $anzahl = $null
    switch -Regex -CaseSensitive ($art) {
        '^(?:String|ExpandString)\z' { $daten = [string]$roh; $bytes = Get-QuarantaeneUtf16Bytes $daten }
        '^MultiString\z' {
            $liste = [string[]]@($roh)
            if ($null -eq $roh) { $liste = [string[]]@() }
            $daten = $liste; $anzahl = $liste.Length
            $bytes = Get-QuarantaeneUtf16Bytes ([string]::Join([string][char]0, $liste))
        }
        '^DWord\z' { $bytes = [System.BitConverter]::GetBytes([int]$roh); $daten = [System.BitConverter]::ToUInt32($bytes, 0) }
        '^QWord\z' { $bytes = [System.BitConverter]::GetBytes([long]$roh); $daten = [System.BitConverter]::ToUInt64($bytes, 0) }
        '^(?:Binary|None)\z' { $bytes = [byte[]]$roh; if ($null -eq $roh) { $bytes = New-Object byte[] 0 } }
    }
    if ($null -eq $bytes) { throw ('Werttyp wird nicht unterstuetzt (' + $art + ') - nicht exakt sicherbar, daher keine Aenderung.') }
    $text = ConvertTo-WaechterRegText $roh
    if ($null -eq $text) { $text = '' }
    return [pscustomobject]@{ Art = $art; Daten = $daten; DatenBase64 = [Convert]::ToBase64String($bytes); Anzahl = $anzahl
                              Text = [string]$text; Hash = (Get-WaechterHash ([string]$text)); Laenge = $bytes.Length }
}

function Get-QuarantaeneRegObjekt {
    param([Parameter(Mandatory = $true)][string]$Art, [AllowNull()][object]$Base64, [AllowNull()][object]$Anzahl)
    if ($null -eq $Base64) { throw 'Gesicherte Daten fehlen.' }
    $kanon = Get-QuarantaeneKanon $Art $script:QuarantaeneRegArten
    if ($null -eq $kanon) { throw ('Werttyp wird nicht unterstuetzt: ' + (Get-QuarantaeneKurz $Art 40)) }
    $bytes = [Convert]::FromBase64String([string]$Base64)
    switch -Regex -CaseSensitive ($kanon) {
        '^(?:String|ExpandString)\z' { return (Get-QuarantaeneUtf16Text $bytes) }
        '^MultiString\z' {
            $n = 0; if ($null -ne $Anzahl) { $n = [int]$Anzahl }
            if ($n -eq 0) {
                if ($bytes.Length -ne 0) { throw 'MultiString-Daten passen nicht zur Anzahl.' }
                return , ([string[]]@())
            }
            $teile = (Get-QuarantaeneUtf16Text $bytes).Split([char]0)
            if ($teile.Length -ne $n) { throw 'MultiString-Daten passen nicht zur Anzahl.' }
            return , ([string[]]$teile)
        }
        '^DWord\z' { if ($bytes.Length -ne 4) { throw 'DWord-Daten beschaedigt.' }; return [System.BitConverter]::ToInt32($bytes, 0) }
        '^QWord\z' { if ($bytes.Length -ne 8) { throw 'QWord-Daten beschaedigt.' }; return [System.BitConverter]::ToInt64($bytes, 0) }
        '^(?:Binary|None)\z' { return , $bytes }
    }
    throw ('Werttyp wird nicht unterstuetzt: ' + (Get-QuarantaeneKurz $Art 40))
}

function Get-QuarantaeneRegEscape {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '' }
    return $Text.Replace('\', '\\').Replace('"', '\"')
}

function Get-QuarantaeneRegHex {
    param([AllowEmptyCollection()][byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return '' }
    $hex = [System.BitConverter]::ToString($Bytes).Replace('-', ',').ToLowerInvariant()
    if ($hex.Length -le 75) { return $hex }
    $sb = New-Object System.Text.StringBuilder ($hex.Length + 8 * [int]($hex.Length / 75 + 1))
    $pos = 0
    while ($pos -lt $hex.Length) {
        $len = [Math]::Min(75, $hex.Length - $pos)
        if ($pos -gt 0) { [void]$sb.Append("\`r`n  ") }
        [void]$sb.Append($hex, $pos, $len)
        $pos += $len
    }
    return $sb.ToString()
}

function Get-QuarantaeneRegZeile {
    param([AllowEmptyString()][string]$Name, [string]$Art, [AllowNull()][object]$Base64, [AllowNull()][object]$Anzahl)
    $links = '@'; if ($Name.Length -gt 0) { $links = '"' + (Get-QuarantaeneRegEscape $Name) + '"' }
    $bytes = [Convert]::FromBase64String([string]$Base64)
    switch -Regex -CaseSensitive ($Art) {
        '^String\z' {
            $s = Get-QuarantaeneUtf16Text $bytes
            if ($s -match '[\x00-\x1F]') { return ($links + '=hex(1):' + (Get-QuarantaeneRegHex (Get-QuarantaeneBytesMitNull $bytes 2))) }
            return ($links + '="' + (Get-QuarantaeneRegEscape $s) + '"')
        }
        '^ExpandString\z' { return ($links + '=hex(2):' + (Get-QuarantaeneRegHex (Get-QuarantaeneBytesMitNull $bytes 2))) }
        '^MultiString\z' {
            $n = 0; if ($null -ne $Anzahl) { $n = [int]$Anzahl }
            if ($n -eq 0) { return ($links + '=hex(7):00,00') }
            return ($links + '=hex(7):' + (Get-QuarantaeneRegHex (Get-QuarantaeneBytesMitNull $bytes 4)))
        }
        '^DWord\z'  { return ($links + '=dword:' + [System.BitConverter]::ToUInt32($bytes, 0).ToString('x8', [System.Globalization.CultureInfo]::InvariantCulture)) }
        '^QWord\z'  { return ($links + '=hex(b):' + (Get-QuarantaeneRegHex $bytes)) }
        '^Binary\z' { return ($links + '=hex:' + (Get-QuarantaeneRegHex $bytes)) }
        '^None\z'   { return ($links + '=hex(0):' + (Get-QuarantaeneRegHex $bytes)) }
    }
    return ('; ' + $links + ' (Typ ' + $Art + ' nicht darstellbar)')
}

function Invoke-QuarantaeneRegTextSchreiben {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$Hinweis,
          [Parameter(Mandatory = $true)][System.Text.StringBuilder]$Inhalt)
    $text = 'Windows Registry Editor Version 5.00' + "`r`n`r`n" + '; ' + $Hinweis.Replace("`r", ' ').Replace("`n", ' ') + "`r`n`r`n" + $Inhalt.ToString()
    $daten = Get-QuarantaeneUtf16Bytes $text
    $bytes = New-Object byte[] ($daten.Length + 2)
    $bytes[0] = 0xFF; $bytes[1] = 0xFE
    [System.Array]::Copy($daten, 0, $bytes, 2, $daten.Length)
    return (Invoke-QuarantaeneVerschleiertSchreiben -Ordner $Ordner -Name $Name -Bytes $bytes)
}

function Get-QuarantaeneRegBaum {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel)
    $ergebnis = [System.Collections.Generic.List[object]]::new()
    $stapel = [System.Collections.Generic.Stack[string]]::new()
    $stapel.Push('')
    $werteGesamt = 0
    while ($stapel.Count -gt 0) {
        $rel = $stapel.Pop()
        $k = $Schluessel
        if ($rel.Length -gt 0) {
            $k = $Schluessel.OpenSubKey($rel, $false)
            if ($null -eq $k) { throw ('Unterschluessel nicht lesbar: ' + $rel) }
        }
        try {
            $werte = [System.Collections.Generic.List[object]]::new()
            $namen = [string[]]$k.GetValueNames()
            [System.Array]::Sort($namen, [System.StringComparer]::Ordinal)
            foreach ($n in $namen) {
                $d = Get-QuarantaeneRegDaten -Schluessel $k -Name $n
                $werte.Add([ordered]@{ Name = $n; Art = $d.Art; DatenBase64 = $d.DatenBase64; Anzahl = $d.Anzahl })
            }
            $werteGesamt += $werte.Count
            if ([int]$werteGesamt -gt $script:QuarantaeneMaxWerte) { throw ('Der Schluessel ist zu gross (mehr als ' + $script:QuarantaeneMaxWerte + ' Werte).') }
            $ergebnis.Add([ordered]@{ Pfad = $rel; Werte = $werte.ToArray() })
            if ($ergebnis.Count -gt $script:QuarantaeneMaxSchluessel) { throw ('Der Schluessel ist zu gross (mehr als ' + $script:QuarantaeneMaxSchluessel + ' Unterschluessel).') }
            $unter = [string[]]$k.GetSubKeyNames()
            [System.Array]::Sort($unter, [System.StringComparer]::Ordinal)
            for ($i = $unter.Length - 1; $i -ge 0; $i--) {
                if ($rel.Length -eq 0) { $stapel.Push($unter[$i]) } else { $stapel.Push($rel + '\' + $unter[$i]) }
            }
        } finally { if ($rel.Length -gt 0) { $k.Close() } }
    }
    return , ($ergebnis.ToArray())
}

function Get-QuarantaeneRegBaumFingerabdruck {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Baum)
    $sb = New-Object System.Text.StringBuilder
    foreach ($s in $Baum) {
        if ($null -eq $s) { continue }
        [void]$sb.Append('K|').Append([Convert]::ToBase64String((Get-QuarantaeneUtf16Bytes ([string](Get-QuarantaeneFeld $s 'Pfad'))))).Append("`n")
        $werte = Get-QuarantaeneFeld $s 'Werte'
        foreach ($w in $werte) {
            if ($null -eq $w) { continue }
            $anz = Get-QuarantaeneFeld $w 'Anzahl'; $anzText = ''
            if ($null -ne $anz) { $anzText = ([long]$anz).ToString([System.Globalization.CultureInfo]::InvariantCulture) }
            [void]$sb.Append('V|').Append([Convert]::ToBase64String((Get-QuarantaeneUtf16Bytes ([string](Get-QuarantaeneFeld $w 'Name'))))).Append('|')
            [void]$sb.Append([string](Get-QuarantaeneFeld $w 'Art')).Append('|').Append($anzText).Append('|').Append([string](Get-QuarantaeneFeld $w 'DatenBase64')).Append("`n")
        }
    }
    return (Get-WaechterHash $sb.ToString())
}

function Get-QuarantaeneRegBaumAnzahl {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Baum)
    $w = 0
    foreach ($s in $Baum) {
        if ($null -eq $s) { continue }
        $werte = Get-QuarantaeneFeld $s 'Werte'
        foreach ($x in $werte) { if ($null -ne $x) { $w++ } }
    }
    return [pscustomobject]@{ Schluessel = @($Baum).Count; Werte = $w }
}

function Get-QuarantaeneRegBaumGueltig {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Baum)
    if (@($Baum).Count -eq 0) { return $false }
    if (([string](Get-QuarantaeneFeld $Baum[0] 'Pfad')).Length -ne 0) { return $false }
    foreach ($s in $Baum) {
        if ($null -eq $s) { return $false }
        $rel = [string](Get-QuarantaeneFeld $s 'Pfad')
        if ($rel.Length -eq 0) { continue }
        foreach ($seg in $rel.Split('\')) { if ($seg.Length -eq 0 -or [string]::Equals($seg, '.', [System.StringComparison]::Ordinal) -or [string]::Equals($seg, '..', [System.StringComparison]::Ordinal)) { return $false } }
    }
    return $true
}

function Invoke-QuarantaeneRegBaumSchreiben {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Wurzel, [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Baum, [switch]$Zusammenfuehren)
    foreach ($s in $Baum) {
        if ($null -eq $s) { continue }
        $rel = [string](Get-QuarantaeneFeld $s 'Pfad')
        $k = $Wurzel
        if ($rel.Length -gt 0) { $k = $Wurzel.CreateSubKey($rel) }
        try {
            $werte = Get-QuarantaeneFeld $s 'Werte'
            foreach ($w in $werte) {
                if ($null -eq $w) { continue }
                $name = [string](Get-QuarantaeneFeld $w 'Name')
                if ($Zusammenfuehren -and $null -ne (Get-QuarantaeneRegWertName -Schluessel $k -Name $name)) { continue }
                $art = Get-QuarantaeneKanon (Get-QuarantaeneFeld $w 'Art') $script:QuarantaeneRegArten
                if ($null -eq $art) { throw 'Unbekannter Werttyp in der Sicherung.' }
                $obj = Get-QuarantaeneRegObjekt -Art $art -Base64 (Get-QuarantaeneFeld $w 'DatenBase64') -Anzahl (Get-QuarantaeneFeld $w 'Anzahl')
                $k.SetValue($name, $obj, [Microsoft.Win32.RegistryValueKind]$art)
            }
        } finally { if ($rel.Length -gt 0) { $k.Close() } }
    }
}

function Get-QuarantaeneRegBaumText {
    param([Parameter(Mandatory = $true)][string]$RegPfad, [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Baum)
    $sb = New-Object System.Text.StringBuilder
    foreach ($s in $Baum) {
        if ($null -eq $s) { continue }
        $rel = [string](Get-QuarantaeneFeld $s 'Pfad')
        $voll = $RegPfad; if ($rel.Length -gt 0) { $voll = $RegPfad + '\' + $rel }
        [void]$sb.Append('[').Append($voll).Append("]`r`n")
        $werte = Get-QuarantaeneFeld $s 'Werte'
        foreach ($w in $werte) {
            if ($null -eq $w) { continue }
            [void]$sb.Append((Get-QuarantaeneRegZeile -Name ([string](Get-QuarantaeneFeld $w 'Name')) -Art ([string](Get-QuarantaeneFeld $w 'Art')) -Base64 (Get-QuarantaeneFeld $w 'DatenBase64') -Anzahl (Get-QuarantaeneFeld $w 'Anzahl'))).Append("`r`n")
        }
        [void]$sb.Append("`r`n")
    }
    return , $sb
}

function Get-QuarantaeneSchluesselBereich {
    param([Parameter(Mandatory = $true)][object]$Ziel)
    $u = [string]$Ziel.Unterpfad
    $opt = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
    foreach ($b in $script:QuarantaeneSchluesselBereiche) {
        if ($null -eq (Get-QuarantaeneKanon $Ziel.Hive $b.Hives)) { continue }
        if (-not [regex]::IsMatch($u, $b.Muster, $opt)) { continue }
        if ($b.Ausnahme -and [regex]::IsMatch($u, $b.Ausnahme, $opt)) { continue }
        return $b.Name
    }
    if ([string]::Equals([string]$Ziel.Hive, 'HKCU', [System.StringComparison]::Ordinal)) {
        $m = [regex]::Match($u, '^Software\\Classes\\(.+)\z', $opt)
        if ($m.Success) {
            $teile = $m.Groups[1].Value.Split('\')
            $erst = $teile[0]
            if ([string]::Equals($erst, 'Local Settings', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
            $min = 1
            if ([string]::Equals($erst, 'WOW6432Node', [System.StringComparison]::OrdinalIgnoreCase)) { $min = 3 }
            elseif ($null -ne (Get-QuarantaeneKanon $erst $script:QuarantaeneKlassenContainer)) { $min = 2 }
            if ($teile.Length -ge $min) { return 'Benutzer-Klassen (HKCU\Software\Classes)' }
            return $null
        }
        if ((Get-QuarantaeneTestmodus) -and [regex]::IsMatch($u, '^Software\\WaechterTest\\[^\\]+\\[^\\]+(?:\\.*)?\z', $opt)) { return 'Testbereich (HKCU\Software\WaechterTest)' }
    }
    return $null
}

function Get-QuarantaeneZahl {
    param([AllowNull()][object]$Wert, [int]$Bits)
    if ($null -eq $Wert) { return $null }
    $t = ([string]$Wert).Trim($script:WaechterAsciiLeerraum)
    $d = [decimal]0
    if ($t -match '^0[xX]([0-9a-fA-F]{1,16})\z') {
        $u = [uint64]0
        if (-not [uint64]::TryParse($Matches[1], [System.Globalization.NumberStyles]::AllowHexSpecifier, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$u)) { return $null }
        $d = [decimal]$u
    } elseif (-not [decimal]::TryParse($t, [System.Globalization.NumberStyles]::AllowLeadingSign, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { return $null }
    if ($Bits -eq 32) {
        if ([decimal]::Compare($d, [decimal][int]::MinValue) -lt 0 -or [decimal]::Compare($d, [decimal][uint32]::MaxValue) -gt 0) { return $null }
        if ([decimal]::Compare($d, [decimal][int]::MaxValue) -gt 0) { $d = $d - [decimal]4294967296 }
        return [pscustomobject]@{ Wert = [int]$d; Text = ([decimal]([System.BitConverter]::ToUInt32([System.BitConverter]::GetBytes([int]$d), 0))).ToString([System.Globalization.CultureInfo]::InvariantCulture) }
    }
    if ([decimal]::Compare($d, [decimal][long]::MinValue) -lt 0 -or [decimal]::Compare($d, [decimal][uint64]::MaxValue) -gt 0) { return $null }
    if ([decimal]::Compare($d, [decimal][long]::MaxValue) -gt 0) { $d = $d - [decimal]::Parse('18446744073709551616', [System.Globalization.CultureInfo]::InvariantCulture) }
    return [pscustomobject]@{ Wert = [long]$d; Text = ([decimal]([System.BitConverter]::ToUInt64([System.BitConverter]::GetBytes([long]$d), 0))).ToString([System.Globalization.CultureInfo]::InvariantCulture) }
}

function Get-QuarantaeneSollwert {
    param([Parameter(Mandatory = $true)][object]$Ziel, [AllowEmptyString()][string]$Name, [AllowNull()][object]$Sollwert, [AllowNull()][object]$SollwertArt)
    $nein = { param($g) return [pscustomobject]@{ Erlaubt = $false; Grund = $g; Regel = $null; Art = $null; Wert = $null; Base64 = $null; Anzahl = $null; Text = $null } }
    $artRoh = [string]$SollwertArt; if ($artRoh.Length -eq 0) { $artRoh = 'String' }
    $art = Get-QuarantaeneKanon $artRoh @('String', 'ExpandString', 'DWord', 'QWord', 'MultiString')
    if ($null -eq $art) { return (& $nein ('Ungueltige Sollwert-Art im Bericht: ' + (Get-QuarantaeneKurz $artRoh 40))) }
    if ($null -eq $Sollwert) { return (& $nein 'Sollwert fehlt im Bericht.') }
    $wert = $null; $text = $null; $bytes = $null; $anzahl = $null
    switch -Regex -CaseSensitive ($art) {
        '^DWord\z' { $z = Get-QuarantaeneZahl $Sollwert 32; if ($null -eq $z) { return (& $nein 'Ungueltiger Sollwert (DWord).') }; $wert = $z.Wert; $text = $z.Text; $bytes = [System.BitConverter]::GetBytes([int]$wert) }
        '^QWord\z' { $z = Get-QuarantaeneZahl $Sollwert 64; if ($null -eq $z) { return (& $nein 'Ungueltiger Sollwert (QWord).') }; $wert = $z.Wert; $text = $z.Text; $bytes = [System.BitConverter]::GetBytes([long]$wert) }
        '^MultiString\z' {
            $liste = [System.Collections.Generic.List[string]]::new()
            foreach ($e in $Sollwert) { if ($null -ne $e) { $liste.Add([string]$e) } }
            $wert = [string[]]$liste.ToArray(); $anzahl = $wert.Length; $text = ($wert -join "`n")
            $bytes = Get-QuarantaeneUtf16Bytes ([string]::Join([string][char]0, $wert))
        }
        default { $wert = [string]$Sollwert; $text = $wert; $bytes = Get-QuarantaeneUtf16Bytes $wert }
    }
    $opt = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
    $sicht = Get-QuarantaeneRegelSicht $Ziel
    $regel = $null; $teilmenge = $false; $trenner = $null; $geschuetzt = $null
    foreach ($r in $script:QuarantaeneSollwertRegeln) {
        if ($null -eq (Get-QuarantaeneKanon $sicht.Hive $r.Hives)) { continue }
        if (-not [regex]::IsMatch($sicht.Unterpfad, $r.Schluessel, $opt)) { continue }
        if (-not [regex]::IsMatch($Name, $r.WertName, $opt)) { continue }
        if ($null -eq (Get-QuarantaeneKanon $art $r.Arten)) { return (& $nein ('Sollwert-Art ' + $art + ' ist fuer ' + $r.Name + ' nicht erlaubt.')) }
        if ([string]::Equals([string]$r.Modus, 'Teilmenge', [System.StringComparison]::Ordinal)) {
            $teilmenge = $true; $trenner = [string]$r.Trenner; $geschuetzt = [string]$r.Geschuetzt
        } elseif (-not [regex]::IsMatch($text, $r.Soll, $opt)) {
            return (& $nein ('Der Sollwert "' + (Get-QuarantaeneKurz $text 80) + '" ist fuer ' + $r.Name + ' nicht freigegeben.'))
        }
        $regel = $r.Name
        break
    }
    if ($null -eq $regel) {
        if ((Get-QuarantaeneTestmodus) -and [string]::Equals([string]$Ziel.Hive, 'HKCU', [System.StringComparison]::Ordinal) -and [regex]::IsMatch([string]$Ziel.Unterpfad, '^Software\\WaechterTest\\', $opt)) { $regel = 'Testbereich' }
        else { return (& $nein 'Fuer diesen Wert ist kein Sollwert freigegeben (nur bekannte Windows-Standardwerte, siehe Sollwert-Liste) - keine Aenderung.') }
    }
    return [pscustomobject]@{ Erlaubt = $true; Grund = $null; Regel = $regel; Art = $art; Wert = $wert; Base64 = [Convert]::ToBase64String($bytes); Anzahl = $anzahl; Text = $text
                              Teilmenge = $teilmenge; Trenner = $trenner; Geschuetzt = $geschuetzt }
}

function Get-QuarantaeneRegelSicht {
    param([Parameter(Mandatory = $true)][object]$Ziel)
    if (-not [string]::Equals([string]$Ziel.Hive, 'HKU', [System.StringComparison]::Ordinal)) { return [pscustomobject]@{ Hive = [string]$Ziel.Hive; Unterpfad = [string]$Ziel.Unterpfad } }
    $teile = ([string]$Ziel.Unterpfad).Split([char[]]@('\'), 2)
    $rest = ''; if ($teile.Length -gt 1) { $rest = $teile[1] }
    if ($teile[0] -match '_Classes\z') { if ($rest.Length -gt 0) { $rest = 'Software\Classes\' + $rest } else { $rest = 'Software\Classes' } }
    return [pscustomobject]@{ Hive = 'HKCU'; Unterpfad = $rest }
}

function Get-QuarantaeneListenTeile {
    param([AllowNull()][object]$Wert, [Parameter(Mandatory = $true)][string]$Trenner)
    $liste = [System.Collections.Generic.List[string]]::new()
    $zeichen = $Trenner.ToCharArray()
    $leer = $script:WaechterAsciiLeerraum
    foreach ($e in $Wert) {
        if ($null -eq $e) { continue }
        foreach ($t in ([string]$e).Split($zeichen, [System.StringSplitOptions]::RemoveEmptyEntries)) {
            $x = $t.Trim($leer).Trim([char]34).Trim($leer)
            if ($x.Length -gt 0) { $liste.Add($x) }
        }
    }
    return , $liste
}

function Get-QuarantaeneTeilmengeFehler {
    param([Parameter(Mandatory = $true)][object]$Soll, [Parameter(Mandatory = $true)][object]$Daten)
    if ($null -eq (Get-QuarantaeneKanon $Daten.Art @('String', 'ExpandString', 'MultiString'))) { return ('Der aktuelle Wert ist keine Liste (' + (Get-QuarantaeneRegTypName $Daten.Art) + ') - keine Aenderung.') }
    $frei = Get-QuarantaeneListenTeile -Wert $Daten.Daten -Trenner $Soll.Trenner
    $neu = Get-QuarantaeneListenTeile -Wert $Soll.Wert -Trenner $Soll.Trenner
    foreach ($n in $neu) {
        $idx = -1
        for ($i = 0; $i -lt $frei.Count; $i++) { if ([string]::Equals($frei[$i], $n, [System.StringComparison]::OrdinalIgnoreCase)) { $idx = $i; break } }
        if ($idx -lt 0) { return ('Der Sollwert enthaelt "' + (Get-QuarantaeneKurz $n 80) + '", das im aktuellen Wert nicht steht - es darf nur entfernt werden. Keine Aenderung.') }
        $frei.RemoveAt($idx)
    }
    $opt = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
    foreach ($w in $frei) {
        if ([regex]::IsMatch($w, $Soll.Geschuetzt, $opt)) { return ('Der Windows-Standardeintrag "' + (Get-QuarantaeneKurz $w 80) + '" wird nie entfernt - keine Aenderung.') }
    }
    return $null
}

function Get-QuarantaeneNieLoeschen {
    param([Parameter(Mandatory = $true)][object]$Ziel, [AllowEmptyString()][string]$Name)
    $opt = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
    $sicht = Get-QuarantaeneRegelSicht $Ziel
    foreach ($r in $script:QuarantaeneNieLoeschenRegeln) {
        if ($null -eq (Get-QuarantaeneKanon $sicht.Hive $r.Hives)) { continue }
        if ([regex]::IsMatch($sicht.Unterpfad, $r.Schluessel, $opt) -and [regex]::IsMatch($Name, $r.WertName, $opt)) { return $true }
    }
    return $false
}

function Get-QuarantaeneNormText {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '' }
    return ([regex]::Replace($Text.Replace('"', ''), '[\t\n\v\f\r ]+', ' ')).Trim($script:WaechterAsciiLeerraum).ToLowerInvariant()
}

function Get-QuarantaeneWertPasst {
    param([Parameter(Mandatory = $true)][object]$Fund, [AllowEmptyCollection()][object[]]$Kandidaten, [switch]$Locker)
    $daten = Get-QuarantaeneFeld $Fund 'Daten'
    $hash = [string](Get-QuarantaeneFeld $daten 'WertHash')
    $wert = Get-QuarantaeneFeld $Fund 'Wert'
    $hatWert = -not [string]::IsNullOrEmpty([string]$wert)
    if ($hash.Length -gt 0) {
        $h = $hash.ToLowerInvariant()
        foreach ($k in $Kandidaten) { if ($null -ne $k -and [string]::Equals((Get-WaechterHash ([string]$k)), $h, [System.StringComparison]::Ordinal)) { return $true } }
        if (-not $Locker) { return $false }
    }
    if (-not $hatWert) { if ($hash.Length -gt 0) { return $false }; return $null }
    $w = [string]$wert
    foreach ($k in $Kandidaten) { if ($null -ne $k -and [string]::Equals([string](Get-WaechterKurztext ([string]$k)), $w, [System.StringComparison]::Ordinal)) { return $true } }
    if ($Locker) {
        $wn = Get-QuarantaeneNormText $w
        foreach ($k in $Kandidaten) { if ($null -ne $k -and [string]::Equals((Get-QuarantaeneNormText ([string](Get-WaechterKurztext ([string]$k)))), $wn, [System.StringComparison]::Ordinal)) { return $true } }
    }
    return $false
}

function Get-QuarantaeneNetzGrund {
    param([AllowNull()][string]$Pfad, [switch]$OhneOnline)
    $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad
    if ($null -eq $pr -or -not [bool]$pr.Ok) {
        $g = ''
        if ($null -ne $pr) { $g = [string]$pr.Grund }
        if ($g.Length -eq 0) { $g = $script:WaechterNichtPruefbarGrund }
        return $g
    }
    if ([bool]$pr.NurOnline -and -not $OhneOnline) { return $script:WaechterNurOnlineGrund }
    return $null
}

function Get-QuarantaeneNetzText {
    param([AllowNull()][string]$Grund, [AllowNull()][object]$Pfad)
    return ((Get-QuarantaeneKurz $Grund 400) + ' - es wird nichts angefasst: ' + (Get-QuarantaeneKurz $Pfad 200))
}

function Get-QuarantaeneDateiPfad {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    if ($Pfad.IndexOfAny([System.IO.Path]::GetInvalidPathChars()) -ge 0) { return $null }
    if ([char]::IsWhiteSpace($Pfad[0]) -or [char]::IsWhiteSpace($Pfad[$Pfad.Length - 1])) { return $null }
    foreach ($seg in $Pfad.Replace('/', '\').Split('\')) {
        if ($seg.Length -eq 0) { continue }
        $letztes = [int]$seg[$seg.Length - 1]
        if ($letztes -eq 46 -or $letztes -eq 32 -or $letztes -eq 0x85 -or $letztes -eq 0xA0) { return $null }
    }
    $p = ConvertTo-WaechterNormPfad $Pfad -OhneUmgebung
    if ([string]::IsNullOrEmpty($p)) { return $null }
    return (ConvertTo-WaechterSicheresZiel $p)
}

function Test-QuarantaeneMehrdeutigerFund {
    param([Parameter(Mandatory = $true)][object]$Fund)
    $ind = Get-QuarantaeneFeld $Fund 'Indikatoren'
    foreach ($i in @($ind)) {
        if ([string]::Equals([string]$i, 'mehrdeutiger-name', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Get-QuarantaeneExaktZiel {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad) -or $Pfad.Length -gt 32000) { return $null }
    if (-not $Pfad.StartsWith('\\?\', [System.StringComparison]::Ordinal)) { return $null }
    $rest = $Pfad.Substring(4)
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($rest)) { return $null }
    $pos = $rest.LastIndexOf([char]'\')
    if ($pos -lt 2) { return $null }
    $name = $rest.Substring($pos + 1)
    $eltern = $rest.Substring(0, $pos)
    if ($pos -eq 2) { $eltern = $rest.Substring(0, 3) }
    if ($name.Length -eq 0 -or $name.Length -gt 255) { return $null }
    if ($name.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $name.IndexOf([char]0xF8FF) -ge 0) { return $null }
    $kern = $name.TrimEnd([char[]]@([char]0x2E, [char]0x20, [char]0x85, [char]0xA0))
    if ($kern.Length -eq 0) { return $null }
    $grund = Get-WaechterNamenGrund -Name $name -Letzter
    if ($null -eq $grund) { return $null }
    $z = Split-WaechterLokalPfad -Pfad $eltern
    if ($null -eq $z -or -not [string]::Equals([string]$z.Pfad, $eltern, [System.StringComparison]::Ordinal)) { return $null }
    return [pscustomobject]@{ Exakt = $Pfad; Eltern = $eltern; Name = $name; Kern = $kern; Grund = $grund }
}

function Get-QuarantaeneExaktSperre {
    param([Parameter(Mandatory = $true)][object]$Ziel)
    $netz = Get-QuarantaeneNetzGrund -Pfad $Ziel.Eltern -OhneOnline
    if ($null -ne $netz) { return [pscustomobject]@{ Ergebnis = 'fehler'; Text = (Get-QuarantaeneNetzText $netz $Ziel.Eltern) } }
    $verweis = Get-QuarantaeneVerweis $Ziel.Eltern
    if ($verweis) { return [pscustomobject]@{ Ergebnis = 'fehler'; Text = ('Der Pfad fuehrt ueber eine Junction bzw. einen symbolischen Link (' + (Get-QuarantaeneKurz $verweis 200) + ') - aus Sicherheitsgruenden keine Aktion.') } }
    $attr = $null
    try { $attr = Get-WaechterPfadAttribute -Pfad $Ziel.Exakt }
    catch { return [pscustomobject]@{ Ergebnis = 'fehler'; Text = ('Die Datei kann nicht gelesen werden: ' + (Get-QuarantaeneFehlerText $_)) } }
    if ($null -eq $attr) { return [pscustomobject]@{ Ergebnis = 'uebersprungen'; Text = ('Die Datei existiert nicht mehr: ' + (Get-QuarantaeneKurz $Ziel.Exakt 200)) } }
    $a = [int]$attr
    if (($a -band [int][System.IO.FileAttributes]::Directory) -ne 0) { return [pscustomobject]@{ Ergebnis = 'fehler'; Text = 'Das Ziel ist ein Ordner - es werden nur einzelne Dateien in Quarantaene genommen.' } }
    if (($a -band 0x441000) -ne 0) { return [pscustomobject]@{ Ergebnis = 'fehler'; Text = (Get-QuarantaeneNetzText $script:WaechterNurOnlineGrund $Ziel.Exakt) } }
    if (($a -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) { return [pscustomobject]@{ Ergebnis = 'fehler'; Text = 'Die Datei ist ein Link oder Platzhalter - aus Sicherheitsgruenden keine Aktion.' } }
    return $null
}

function Get-QuarantaeneExaktSignatur {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $sig = $null
    try { $sig = Get-AuthenticodeSignature -LiteralPath $Pfad -ErrorAction Stop }
    catch { return [pscustomobject]@{ IstMicrosoft = $false; Text = 'unbekannt'; Fehler = (Get-QuarantaeneFehlerText $_) } }
    if ($null -eq $sig -or -not [string]::Equals([string]$sig.Path, $Pfad, [System.StringComparison]::Ordinal)) {
        return [pscustomobject]@{ IstMicrosoft = $false; Text = 'unbekannt'; Fehler = 'das Ergebnis gehoert zu einem anderen Pfad' }
    }
    $status = [string]$sig.Status
    $text = 'Ungueltig (' + $status + ')'
    switch -CaseSensitive ($status) {
        'Valid'                  { $text = 'Gueltig' }
        'NotSigned'              { $text = 'Unsigniert' }
        'HashMismatch'           { $text = 'Manipuliert' }
        'NotTrusted'             { $text = 'NichtVertrauenswuerdig' }
        'NotSupportedFileFormat' { $text = 'KeinPE' }
        'UnknownError'           { $text = 'Unsigniert oder nicht pruefbar' }
    }
    $subjekt = $null
    if ($null -ne $sig.SignerCertificate) { $subjekt = [string]$sig.SignerCertificate.Subject }
    $ms = $false
    if ([string]::Equals($status, 'Valid', [System.StringComparison]::Ordinal) -and -not [string]::IsNullOrEmpty($subjekt)) {
        $ms = [regex]::IsMatch($subjekt, '(?i)(O|CN)="?Microsoft (Corporation|Windows)', [System.Text.RegularExpressions.RegexOptions]::CultureInvariant)
    }
    if (-not [string]::IsNullOrEmpty($subjekt)) { $text += ' (' + (Get-WaechterSigniererName $subjekt) + ')' }
    return [pscustomobject]@{ IstMicrosoft = $ms; Text = $text; Fehler = $null }
}

function Get-QuarantaeneVerweis {
    param([Parameter(Mandatory = $true)][string]$Pfad, [switch]$NurSelbst)
    if (-not $NurSelbst) { return (Get-WaechterUmleitung -Pfad $Pfad) }
    $attr = $null
    try { $attr = Get-WaechterPfadAttribute -Pfad $Pfad } catch { return $Pfad }
    if ($null -ne $attr -and (([int]$attr -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
        if ([bool](Get-WaechterLinkDaten -Pfad $Pfad).IstLink) { return $Pfad }
    }
    return $null
}

function Get-QuarantaeneDateiHash {
    param([Parameter(Mandatory = $true)][string]$Pfad, [AllowNull()][object]$Kontext)
    try {
        $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        try {
            $sha = [System.Security.Cryptography.SHA256]::Create()
            try { $h = $sha.ComputeHash($fs) } finally { $sha.Dispose() }
        } finally { $fs.Dispose() }
        return [pscustomobject]@{ Hash = (Get-QuarantaeneHex $h); Fehler = $null }
    } catch {
        return [pscustomobject]@{ Hash = $null; Fehler = (Get-QuarantaeneFehlerText $_ $Kontext) }
    }
}

function Get-QuarantaeneAnzeige {
    param([AllowNull()][object]$Text, [int]$Max = 300)
    if ($null -eq $Text) { return '' }
    $s = [string]$Text
    $gesamt = $s.Length
    if ($gesamt -eq 0) { return '' }
    if ($Max -lt 1) { $Max = 1 }
    $roh = [Math]::Min([long]$script:QuarantaeneAnzeigeRoh, [long]$Max * 64)
    $vorgekappt = ([long]$gesamt -gt $roh)
    if ($vorgekappt) { $s = $s.Substring(0, [int]$roh) }
    $s = $script:QuarantaeneAnzeigeDaten.Replace($s, $script:QuarantaeneAnzeigeErsatz)
    $s = $script:QuarantaeneAnzeigeHttp.Replace($s, 'hxxp$1')
    if ($s.IndexOf('://', [System.StringComparison]::Ordinal) -ge 0) { $s = $s.Replace('://', '[:]//') }
    $k = Get-WaechterKurzform -Text $s -Max $Max
    $t = [string]$k.Text
    if ([bool]$k.Gekuerzt) {
        $alt = ' ... [gekuerzt, ' + $k.Laenge + ' Zeichen gesamt]'
        if ($t.EndsWith($alt, [System.StringComparison]::Ordinal)) { $t = $t.Substring(0, $t.Length - $alt.Length) }
        $t = $t + ' ... [gekuerzt, ' + $gesamt + ' Zeichen gesamt]'
    } elseif ($vorgekappt) {
        $t = $t + ' ... [gekuerzt, ' + $gesamt + ' Zeichen gesamt]'
    }
    return $t
}

function Get-QuarantaeneIdText {
    param([AllowNull()][object]$Id)
    $s = [string]$Id
    if ([regex]::IsMatch($s, '^[A-Za-z0-9._-]{1,120}\z')) { return $s }
    return (Get-QuarantaeneAnzeige $s 120)
}

function Get-QuarantaeneVerschleiertBytes {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Name, [AllowNull()][string]$Sha256)
    $soll = [string]$Sha256
    if (-not [regex]::IsMatch($soll, '^[0-9a-f]{64}\z')) { return [pscustomobject]@{ Bytes = $null; Fehler = ('Die Pruefsumme der Sicherung ' + $Name + ' fehlt oder ist ungueltig - nicht wiederherstellbar.') } }
    $pfad = [System.IO.Path]::Combine($Ordner, $Name)
    if (-not [System.IO.File]::Exists($pfad)) { return [pscustomobject]@{ Bytes = $null; Fehler = ('Die Sicherung ' + $Name + ' fehlt - nicht wiederherstellbar.') } }
    if (Get-QuarantaeneVerweis $pfad -NurSelbst) { return [pscustomobject]@{ Bytes = $null; Fehler = ('Die Sicherung ' + $Name + ' ist ein Link - abgebrochen.') } }
    $ms = $null; $erg = $null
    try {
        $fs = [System.IO.File]::Open($pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        try {
            if ($fs.Length -gt $script:QuarantaeneMaxSicherung) { throw ('ungewoehnlich gross (' + $fs.Length + ' Bytes)') }
            $ms = [System.IO.MemoryStream]::new([int]$fs.Length)
            $erg = Invoke-WaechterXorStrom -Quelle $fs -Ziel $ms
        } finally { $fs.Dispose() }
    } catch {
        return [pscustomobject]@{ Bytes = $null; Fehler = ('Die Sicherung ' + $Name + ' kann nicht gelesen werden: ' + (Get-QuarantaeneFehlerText $_)) }
    }
    if (-not [string]::Equals([string]$erg.Sha256, $soll, [System.StringComparison]::Ordinal)) {
        return [pscustomobject]@{ Bytes = $null; Fehler = ('Die Sicherung ' + $Name + ' ist beschaedigt (Pruefsumme passt nicht) - nichts geaendert.') }
    }
    return [pscustomobject]@{ Bytes = $ms.ToArray(); Fehler = $null }
}

function Invoke-QuarantaeneVerschleiertSchreiben {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $ziel = [System.IO.Path]::Combine($Ordner, $Name)
    $tmp = [System.IO.Path]::Combine($Ordner, ($Name + '.' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.tmp'))
    $erg = $null
    try {
        $ein = [System.IO.MemoryStream]::new($Bytes, $false)
        try {
            $aus = [System.IO.File]::Open($tmp, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            try { $erg = Invoke-WaechterXorStrom -Quelle $ein -Ziel $aus -KlartextIstQuelle; $aus.Flush($true) } finally { $aus.Dispose() }
        } finally { $ein.Dispose() }
        if ([System.IO.File]::Exists($ziel)) { [System.IO.File]::Replace($tmp, $ziel, [NullString]::Value) }
        else { [System.IO.File]::Move($tmp, $ziel) }
    } catch {
        $fehlerAblage = $_
        try { if ([System.IO.File]::Exists($tmp)) { [System.IO.File]::Delete($tmp) } }
        catch { Write-WaechterStatus -Typ Warnung ('Temporaere Datei konnte nicht entfernt werden (bitte von Hand loeschen): ' + (Get-QuarantaeneKurz $tmp 200)) }
        throw $fehlerAblage
    }
    $kontrolle = Get-QuarantaeneVerschleiertBytes -Ordner $Ordner -Name $Name -Sha256 ([string]$erg.Sha256)
    if ($null -ne $kontrolle.Fehler -or $kontrolle.Bytes.Length -ne $Bytes.Length) { throw ('Die Ablage ' + $Name + ' ist nicht exakt lesbar - abgebrochen, nichts geaendert.') }
    return [ordered]@{ Datei = $Name; Sha256 = [string]$erg.Sha256; Laenge = [long]$erg.Laenge; Verschleierung = $script:QuarantaeneVerschleierung }
}

function Get-QuarantaeneBasisOrdner {
    param([switch]$Erstellen)
    $pfad = Get-WaechterPfad -Art Quarantaene
    $grund = Get-QuarantaeneNetzGrund -Pfad $pfad -OhneOnline
    if ($null -ne $grund) { throw ('Der Quarantaene-Ordner wird nicht benutzt: ' + (Get-QuarantaeneNetzText $grund $pfad)) }
    if ($Erstellen) { $pfad = Get-WaechterPfad -Art Quarantaene -Erstellen }
    return [System.IO.Path]::GetFullPath($pfad).TrimEnd('\')
}

function Get-QuarantaeneEintragOrdner {
    param([AllowNull()][string]$Id)
    if ([string]::IsNullOrEmpty($Id) -or -not [regex]::IsMatch($Id, $script:QuarantaeneIdMuster)) { return $null }
    $basis = Get-QuarantaeneBasisOrdner
    $ordner = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($basis, $Id))
    $eltern = [System.IO.Path]::GetDirectoryName($ordner)
    if (-not [string]::Equals($eltern, $basis, [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    if (-not [string]::Equals([System.IO.Path]::GetFileName($ordner), $Id, [System.StringComparison]::Ordinal)) { return $null }
    return $ordner
}

function Invoke-QuarantaeneOrdnerAnlegen {
    $basis = Get-QuarantaeneBasisOrdner -Erstellen
    if (Get-QuarantaeneVerweis $basis -NurSelbst) { throw ('Der Quarantaene-Ordner ist umgeleitet (Junction/Link) - abgebrochen: ' + $basis) }
    $tag = (Get-Date).ToString('yyyyMMdd', [System.Globalization.CultureInfo]::InvariantCulture)
    $max = 0
    foreach ($d in [System.IO.Directory]::GetDirectories($basis, ('q-' + $tag + '-*'))) {
        $m = [regex]::Match([System.IO.Path]::GetFileName($d), ('^q-' + $tag + '-([0-9]{4})\z'))
        if ($m.Success) { $z = [int]$m.Groups[1].Value; if ([int]$z -gt $max) { $max = $z } }
    }
    for ($nr = $max + 1; $nr -le 9999; $nr++) {
        $id = 'q-' + $tag + '-' + $nr.ToString('0000', [System.Globalization.CultureInfo]::InvariantCulture)
        $ordner = Get-QuarantaeneEintragOrdner $id
        if ($null -eq $ordner -or [System.IO.Directory]::Exists($ordner) -or [System.IO.File]::Exists($ordner)) { continue }
        [void][System.IO.Directory]::CreateDirectory($ordner)
        $platzhalter = [System.IO.Path]::Combine($ordner, $script:QuarantaeneEintragName)
        $fs = $null
        try { $fs = [System.IO.File]::Open($platzhalter, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None) }
        catch { if ([System.IO.File]::Exists($platzhalter)) { continue }; throw }
        try {
            $json = '{ "QuarantaeneId": "' + $id + '", "Status": "fehlgeschlagen", "Hinweis": "Eintrag wird angelegt." }'
            $b = (New-Object System.Text.UTF8Encoding($false)).GetBytes($json)
            $fs.Write($b, 0, $b.Length)
        } finally { $fs.Dispose() }
        return [pscustomobject]@{ Id = $id; Ordner = $ordner }
    }
    throw 'Keine freie Quarantaene-Id fuer heute (9999 erreicht).'
}

function Invoke-QuarantaeneEintragSchreiben {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][object]$Eintrag)
    $ziel = [System.IO.Path]::Combine($Ordner, $script:QuarantaeneEintragName)
    $tmp = [System.IO.Path]::Combine($Ordner, ('eintrag.' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.tmp'))
    Export-WaechterJson -Objekt $Eintrag -Pfad $tmp -Tiefe 12
    try {
        if ([System.IO.File]::Exists($ziel)) { [System.IO.File]::Replace($tmp, $ziel, [NullString]::Value) }
        else { [System.IO.File]::Move($tmp, $ziel) }
    } catch {
        [System.IO.File]::Copy($tmp, $ziel, $true)
        [System.IO.File]::Delete($tmp)
    }
}

function Invoke-QuarantaeneEintragVorAenderung {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][object]$Eintrag)
    $Eintrag['Status'] = 'aktiv'
    $Eintrag['Wiederherstellbar'] = $true
    $Eintrag['Text'] = 'Die Aenderung hat begonnen, ihr Ergebnis wurde aber nicht mehr eingetragen (Abbruch oder eintrag.json gesperrt). Pruefe den Originalort - Wiederherstellen ueberschreibt nie etwas.'
    Invoke-QuarantaeneEintragSchreiben -Ordner $Ordner -Eintrag $Eintrag
}

function Get-QuarantaeneEintrag {
    param([AllowNull()][string]$Id, [switch]$Leise)
    $ordner = Get-QuarantaeneEintragOrdner $Id
    if ($null -eq $ordner -or -not [System.IO.Directory]::Exists($ordner)) { return $null }
    $eintrag = $null; $grund = $null
    try {
        if (Get-QuarantaeneVerweis $ordner -NurSelbst) { throw 'Der Ordner ist eine Junction bzw. ein Link.' }
        $datei = [System.IO.Path]::Combine($ordner, $script:QuarantaeneEintragName)
        if (-not [System.IO.File]::Exists($datei)) { throw 'eintrag.json fehlt.' }
        if (([System.IO.File]::GetAttributes($datei) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'eintrag.json ist ein Link.' }
        $eintrag = Import-WaechterJson -Pfad $datei
        if (-not ($eintrag -is [System.Management.Automation.PSCustomObject])) { throw 'Kein gueltiges JSON-Objekt.' }
        if (-not [string]::Equals([string](Get-QuarantaeneFeld $eintrag 'QuarantaeneId'), $Id, [System.StringComparison]::Ordinal)) { throw 'QuarantaeneId passt nicht zum Ordner.' }
    } catch {
        $grund = Get-QuarantaeneFehlerText $_
        $eintrag = $null
    }
    if ($null -eq $eintrag) {
        if (-not $Leise) { Write-WaechterStatus -Typ Warnung ('Quarantaene-Eintrag ' + $Id + ' ist beschaedigt und wird uebersprungen: ' + $grund) }
        return [pscustomobject]@{ Id = $Id; Ordner = $ordner; Eintrag = $null; Fehler = $grund }
    }
    return [pscustomobject]@{ Id = $Id; Ordner = $ordner; Eintrag = $eintrag; Fehler = $null }
}

function Invoke-QuarantaeneOrdnerEntfernen {
    param([AllowNull()][string]$Id)
    try {
        $ordner = Get-QuarantaeneEintragOrdner $Id
        if ($null -eq $ordner -or -not [System.IO.Directory]::Exists($ordner)) { return }
        if (Get-QuarantaeneVerweis $ordner -NurSelbst) { return }
        $eintragDatei = [System.IO.Path]::Combine($ordner, $script:QuarantaeneEintragName)
        if ([System.IO.File]::Exists($eintragDatei)) {
            [System.IO.File]::SetAttributes($eintragDatei, [System.IO.FileAttributes]::Normal)
            [System.IO.File]::Delete($eintragDatei)
        }
        foreach ($f in [System.IO.Directory]::GetFiles($ordner)) {
            [System.IO.File]::SetAttributes($f, [System.IO.FileAttributes]::Normal)
            [System.IO.File]::Delete($f)
        }
        [System.IO.Directory]::Delete($ordner, $false)
    } catch {
        Write-WaechterStatus -Typ Warnung ('Unvollstaendiger Quarantaene-Ordner ' + $Id + ' konnte nicht entfernt werden (bitte von Hand loeschen): ' + (Get-QuarantaeneFehlerText $_))
    }
}

function Invoke-QuarantaeneSicherungSchreiben {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][object]$Eintrag, [Parameter(Mandatory = $true)][object]$Pruefung,
          [Parameter(Mandatory = $true)][object]$Original, [Parameter(Mandatory = $true)][object]$Uebersicht, [AllowNull()][object]$Anzeige)
    $huelle = [ordered]@{ Format = $script:QuarantaeneSicherungFormat; FormatVersion = 1; QuarantaeneId = [string]$Eintrag['QuarantaeneId']
                          AktionTyp = [string]$Eintrag['AktionTyp']; Aktion = $Pruefung.Aktion; Fund = $Pruefung.FundExakt; Original = $Original }
    $json = ConvertTo-Json -InputObject $huelle -Depth 16 -Compress
    $Eintrag['Inhalt'] = Invoke-QuarantaeneVerschleiertSchreiben -Ordner $Ordner -Name $script:QuarantaeneSicherungName -Bytes (Get-QuarantaeneUtf16Bytes $json)
    $Eintrag['Format'] = $script:QuarantaeneEintragFormat
    $Eintrag['Original'] = $Uebersicht
    $Eintrag['Anzeige'] = Get-QuarantaeneAnzeige $Anzeige 120
    Invoke-QuarantaeneEintragSchreiben -Ordner $Ordner -Eintrag $Eintrag
    $e = Import-WaechterJson -Pfad ([System.IO.Path]::Combine($Ordner, $script:QuarantaeneEintragName))
    $s = Get-QuarantaeneSicherung -Eintrag $e -Ordner $Ordner
    if ($null -ne $s.Fehler) { throw ('Die Sicherung ist nicht exakt lesbar - abgebrochen, nichts geaendert (' + $s.Fehler + ')') }
    $soll = ConvertTo-Json -InputObject $Original -Depth 16 -Compress
    $ist = ConvertTo-Json -InputObject $s.Original -Depth 16 -Compress
    if (-not [string]::Equals($soll, $ist, [System.StringComparison]::Ordinal)) { throw 'Die Sicherung ist nicht exakt lesbar (ungewoehnliche Zeichen) - abgebrochen, nichts geaendert.' }
    return $s.Original
}

function Get-QuarantaeneSicherung {
    param([Parameter(Mandatory = $true)][object]$Eintrag, [Parameter(Mandatory = $true)][string]$Ordner)
    $inhalt = Get-QuarantaeneFeld $Eintrag 'Inhalt'
    if ($null -eq $inhalt -or -not [string]::Equals([string](Get-QuarantaeneFeld $inhalt 'Datei'), $script:QuarantaeneSicherungName, [System.StringComparison]::Ordinal)) {
        return [pscustomobject]@{ Original = $null; Fehler = ('Der Quarantaene-Eintrag enthaelt keine Sicherung (' + $script:QuarantaeneSicherungName + ') - nicht wiederherstellbar.') }
    }
    $b = Get-QuarantaeneVerschleiertBytes -Ordner $Ordner -Name $script:QuarantaeneSicherungName -Sha256 ([string](Get-QuarantaeneFeld $inhalt 'Sha256'))
    if ($null -ne $b.Fehler) { return [pscustomobject]@{ Original = $null; Fehler = $b.Fehler } }
    $h = $null
    try { $h = ConvertFrom-Json -InputObject (Get-QuarantaeneUtf16Text $b.Bytes) }
    catch { return [pscustomobject]@{ Original = $null; Fehler = ('Die Sicherung ' + $script:QuarantaeneSicherungName + ' ist ungueltig: ' + (Get-QuarantaeneFehlerText $_)) } }
    if (-not ($h -is [System.Management.Automation.PSCustomObject]) -or
        -not [string]::Equals([string](Get-QuarantaeneFeld $h 'Format'), $script:QuarantaeneSicherungFormat, [System.StringComparison]::Ordinal)) {
        return [pscustomobject]@{ Original = $null; Fehler = ('Die Sicherung ' + $script:QuarantaeneSicherungName + ' ist ungueltig.') }
    }
    if (-not [string]::Equals([string](Get-QuarantaeneFeld $h 'QuarantaeneId'), [string](Get-QuarantaeneFeld $Eintrag 'QuarantaeneId'), [System.StringComparison]::Ordinal) -or
        -not [string]::Equals([string](Get-QuarantaeneFeld $h 'AktionTyp'), [string](Get-QuarantaeneFeld $Eintrag 'AktionTyp'), [System.StringComparison]::Ordinal)) {
        return [pscustomobject]@{ Original = $null; Fehler = 'Die Sicherung gehoert zu einem anderen Quarantaene-Eintrag - abgebrochen.' }
    }
    $o = Get-QuarantaeneFeld $h 'Original'
    if ($null -eq $o) { return [pscustomobject]@{ Original = $null; Fehler = ('Die Sicherung ' + $script:QuarantaeneSicherungName + ' ist ungueltig (keine Originaldaten).') } }
    return [pscustomobject]@{ Original = $o; Fehler = $null }
}

function Get-QuarantaeneEintragNeu {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][object]$Pruefung,
          [Parameter(Mandatory = $true)][string]$Id, [Parameter(Mandatory = $true)][string]$Ordner, [AllowNull()][object]$Kontext)
    $name = Get-QuarantaeneFeld $Fund 'Name'
    if ($null -ne $name) { $name = Get-QuarantaeneAnzeige $name 200 }
    $methode = $null
    if ([string]::Equals([string]$Pruefung.Typ, 'DateiBereinigen', [System.StringComparison]::Ordinal)) { $methode = Get-QuarantaeneKanon $Pruefung.Aktion['Methode'] $script:WaechterBereinigenMethoden }
    return [ordered]@{
        QuarantaeneId     = $Id
        FundId            = (Get-QuarantaeneIdText (Get-QuarantaeneFeld $Fund 'Id'))
        Titel             = (Get-QuarantaeneAnzeige (Get-QuarantaeneFeld $Fund 'Titel') 200)
        Modul             = (Get-QuarantaeneAnzeige (Get-QuarantaeneFeld $Fund 'Modul') 60)
        Kategorie         = (Get-QuarantaeneAnzeige (Get-QuarantaeneFeld $Fund 'Kategorie') 80)
        Schwere           = (Get-QuarantaeneAnzeige (Get-QuarantaeneFeld $Fund 'Schwere') 20)
        AktionTyp         = [string]$Pruefung.Typ
        Aktion            = [ordered]@{ Typ = [string]$Pruefung.Typ; Methode = $methode }
        Ort               = (Get-QuarantaeneAnzeige (Get-QuarantaeneFeld $Fund 'Ort') 300)
        Name              = $name
        Format            = $script:QuarantaeneEintragFormat
        Anzeige           = $null
        Inhalt            = $null
        Kopie             = $null
        Zeitpunkt         = (Get-WaechterZeitText (Get-Date))
        Benutzer          = (Get-QuarantaeneBenutzer)
        IstAdmin          = [bool](Get-QuarantaeneIstAdmin $Kontext)
        Status            = 'fehlgeschlagen'
        Wiederherstellbar = $false
        Sicherung         = $Ordner
        SicherungsId      = $null
        Original          = $null
        Text              = $null
        EngineVersion     = $script:WaechterVersion
        Verlauf           = @()
        Wiederherstellung = $null
    }
}

function Invoke-QuarantaeneVerlauf {
    param([Parameter(Mandatory = $true)][object]$Eintrag, [Parameter(Mandatory = $true)][string]$Aktion, [string]$Ergebnis, [AllowNull()][string]$Text)
    $liste = [System.Collections.Generic.List[object]]::new()
    $bisher = Get-QuarantaeneFeld $Eintrag 'Verlauf'
    foreach ($v in $bisher) { if ($null -ne $v) { $liste.Add($v) } }
    $t = $null; if ($null -ne $Text) { $t = Get-QuarantaeneAnzeige $Text 1000 }
    $liste.Add([ordered]@{ Zeitpunkt = (Get-WaechterZeitText (Get-Date)); Aktion = $Aktion; Ergebnis = $Ergebnis; Benutzer = (Get-QuarantaeneBenutzer); Text = $t })
    Invoke-QuarantaeneFeldSetzen -Objekt $Eintrag -Name 'Verlauf' -Wert ($liste.ToArray())
}

function Get-QuarantaeneComNichtGefunden {
    param([AllowNull()][object]$Fehler)
    $ex = $Fehler
    if ($ex -is [System.Management.Automation.ErrorRecord]) { $ex = $ex.Exception }
    while ($null -ne $ex) {
        $h = $ex.HResult
        if ($h -eq -2147024894 -or $h -eq -2147024893) { return $true }
        $ex = $ex.InnerException
    }
    return $false
}

function Get-QuarantaeneAufgabeCom {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Name)
    $dienst = New-Object -ComObject 'Schedule.Service'
    $dienst.Connect()
    $ordnerPfad = $Pfad.TrimEnd('\'); if ($ordnerPfad.Length -eq 0) { $ordnerPfad = '\' }
    $ordner = $null; $aufgabe = $null
    try { $ordner = $dienst.GetFolder($ordnerPfad) } catch { if (Get-QuarantaeneComNichtGefunden $_) { return $null }; throw }
    try { $aufgabe = $ordner.GetTask($Name) } catch { if (Get-QuarantaeneComNichtGefunden $_) { return $null }; throw }
    $def = $aufgabe.Definition
    $aktionen = [System.Collections.Generic.List[object]]::new()
    foreach ($a in $def.Actions) {
        if ([int]$a.Type -eq 0) { $aktionen.Add([pscustomobject]@{ Art = 'Exec'; Execute = [string]$a.Path; Arguments = [string]$a.Arguments; ClassId = '' }) }
        elseif ([int]$a.Type -eq 5) { $aktionen.Add([pscustomobject]@{ Art = 'ComHandler'; Execute = ''; Arguments = ''; ClassId = [string]$a.ClassId }) }
        else { $aktionen.Add([pscustomobject]@{ Art = ('Typ' + [string]$a.Type); Execute = ''; Arguments = ''; ClassId = '' }) }
    }
    $benutzer = $null
    try { $benutzer = [string]$def.Principal.UserId; if (-not $benutzer) { $benutzer = [string]$def.Principal.GroupId } } catch { $benutzer = $null }
    return [pscustomobject]@{ Pfad = $Pfad; Name = [string]$aufgabe.Name; Aktiv = [bool]$aufgabe.Enabled; Xml = [string]$aufgabe.Xml
                              Aktionen = $aktionen.ToArray(); Benutzer = $benutzer }
}

function Invoke-QuarantaeneAufgabeCom {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Name, [bool]$Aktiv)
    $dienst = New-Object -ComObject 'Schedule.Service'
    $dienst.Connect()
    $ordnerPfad = $Pfad.TrimEnd('\'); if ($ordnerPfad.Length -eq 0) { $ordnerPfad = '\' }
    $aufgabe = $dienst.GetFolder($ordnerPfad).GetTask($Name)
    $aufgabe.Enabled = $Aktiv
}

function Invoke-QuarantaeneAufgabeRegistrieren {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$Xml)
    $null = Register-ScheduledTask -Xml $Xml -TaskName $Name -TaskPath $Pfad -ErrorAction Stop
}

function Get-QuarantaeneAufgabenAdapter {
    if ($null -ne $script:QuarantaeneAufgabenAdapter) { return $script:QuarantaeneAufgabenAdapter }
    return @{
        Lesen        = { param($Pfad, $Name) Get-QuarantaeneAufgabeCom -Pfad $Pfad -Name $Name }
        Setzen       = { param($Pfad, $Name, $Aktiv) Invoke-QuarantaeneAufgabeCom -Pfad $Pfad -Name $Name -Aktiv ([bool]$Aktiv) }
        Registrieren = { param($Pfad, $Name, $Xml) Invoke-QuarantaeneAufgabeRegistrieren -Pfad $Pfad -Name $Name -Xml $Xml }
    }
}

function Get-QuarantaeneAufgabeTexte {
    param([AllowNull()][object[]]$Aktionen)
    $einzeln = [System.Collections.Generic.List[string]]::new()
    $roh = [System.Collections.Generic.List[string]]::new()
    foreach ($a in @($Aktionen)) {
        if ($null -eq $a) { continue }
        if ([string]::Equals([string]$a.Art, 'ComHandler', [System.StringComparison]::Ordinal)) { $einzeln.Add('ComHandler ' + [string]$a.ClassId); $roh.Add('ComHandler ' + [string]$a.ClassId); continue }
        $e = [string]$a.Execute; $ar = [string]$a.Arguments
        $b = $e
        if ($e -and $e -notmatch '^\s*"' -and $e.IndexOf([char]' ') -ge 0) { $b = '"' + $e + '"' }
        if ($ar) { $b = $b + ' ' + $ar }
        $einzeln.Add($b)
        $r = $e; if ($ar) { $r = $e + ' ' + $ar }
        $roh.Add($r)
    }
    $k = [System.Collections.Generic.List[object]]::new()
    foreach ($trenner in @(' | ', "`n", '; ', ' ')) {
        $k.Add(($einzeln.ToArray() -join $trenner)); $k.Add(($roh.ToArray() -join $trenner))
    }
    return , ($k.ToArray())
}

function Get-QuarantaeneAufgabeFremd {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Benutzer)
    if (([string]$Pfad).StartsWith('\Microsoft\', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    if ([string]::IsNullOrEmpty($Benutzer)) { return $true }
    $ich = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    foreach ($k in @((Get-WaechterKonto).Name, (Get-QuarantaeneBenutzer), $ich.Name, $ich.User.Value)) { if ([string]::Equals($Benutzer, [string]$k, [System.StringComparison]::OrdinalIgnoreCase)) { return $false } }
    return $true
}

function Get-QuarantaeneDienstZustand {
    param([Parameter(Mandatory = $true)][string]$Name)
    $basis = Get-QuarantaeneRegBasis 'HKLM'
    $k = $null
    try { $k = $basis.OpenSubKey('SYSTEM\CurrentControlSet\Services\' + $Name, $false) } finally { $basis.Close() }
    if ($null -eq $k) { return $null }
    $opt = [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
    $start = $null; $verz = $null; $image = $null; $anzeige = $null; $dll = $null
    try {
        $start = $k.GetValue('Start', $null); $verz = $k.GetValue('DelayedAutostart', $null)
        $image = $k.GetValue('ImagePath', $null, $opt); $anzeige = $k.GetValue('DisplayName', $null, $opt)
        $p = $k.OpenSubKey('Parameters', $false)
        if ($null -ne $p) { try { $dll = $p.GetValue('ServiceDll', $null, $opt) } finally { $p.Close() } }
    } finally { $k.Close() }
    $zustand = 'Unbekannt'
    try {
        Add-Type -AssemblyName System.ServiceProcess -ErrorAction Stop
        $sc = New-Object System.ServiceProcess.ServiceController($Name)
        try { $zustand = [string]$sc.Status } finally { $sc.Dispose() }
    } catch { $zustand = 'Unbekannt' }
    $st = -1; if ($null -ne $start) { $st = [int]$start }
    return [pscustomobject]@{ Name = $Name; Anzeigename = [string]$anzeige; StartTyp = $st; Verzoegert = ($null -ne $verz -and [int]$verz -eq 1)
                              Zustand = $zustand; ImagePath = [string]$image; ServiceDll = [string]$dll }
}

function Invoke-QuarantaeneDienstStarttyp {
    param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][int]$StartTyp, [bool]$Verzoegert)
    if ($StartTyp -lt 0 -or $StartTyp -gt 4) { throw ('Ungueltiger Starttyp: ' + $StartTyp) }
    $wert = @('boot', 'system', 'auto', 'demand', 'disabled')[$StartTyp]
    if ($StartTyp -eq 2 -and $Verzoegert) { $wert = 'delayed-auto' }
    $r = Invoke-QuarantaeneProzess -Datei ([System.IO.Path]::Combine($script:QuarantaeneSystemOrdner, 'sc.exe')) -Argumente @('config', $Name, 'start=', $wert)
    if ($r.ExitCode -eq 5) { throw (New-Object System.UnauthorizedAccessException('sc.exe: Zugriff verweigert')) }
    if ($r.ExitCode -ne 0) { throw ('sc.exe meldet Fehler ' + $r.ExitCode + ': ' + (Get-QuarantaeneKurz $r.Ausgabe 200)) }
}

function Invoke-QuarantaeneDienstStoppen {
    param([Parameter(Mandatory = $true)][string]$Name)
    $r = Invoke-QuarantaeneProzess -Datei ([System.IO.Path]::Combine($script:QuarantaeneSystemOrdner, 'sc.exe')) -Argumente @('stop', $Name)
    if ($r.ExitCode -ne 0 -and $r.ExitCode -ne 1062) { throw ('sc.exe meldet Fehler ' + $r.ExitCode) }
}

function Get-QuarantaeneDienstRegKopie {
    param([Parameter(Mandatory = $true)][string]$Name)
    $ziel = Get-QuarantaeneRegZiel ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $Name)
    if ($null -eq $ziel) { return $null }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    if ($null -eq $k) { return $null }
    $baum = $null
    try { $baum = Get-QuarantaeneRegBaum -Schluessel $k } finally { $k.Close() }
    return (Get-QuarantaeneRegBaumText -RegPfad $ziel.RegPfad -Baum $baum)
}

function Get-QuarantaeneDienstAdapter {
    if ($null -ne $script:QuarantaeneDienstAdapter) { return $script:QuarantaeneDienstAdapter }
    return @{
        Lesen          = { param($Name) Get-QuarantaeneDienstZustand -Name $Name }
        Deaktivieren   = { param($Name) Invoke-QuarantaeneDienstStarttyp -Name $Name -StartTyp 4 -Verzoegert $false }
        Stoppen        = { param($Name) Invoke-QuarantaeneDienstStoppen -Name $Name }
        StartTypSetzen = { param($Name, $StartTyp, $Verzoegert) Invoke-QuarantaeneDienstStarttyp -Name $Name -StartTyp ([int]$StartTyp) -Verzoegert ([bool]$Verzoegert) }
        RegKopie       = { param($Name) Get-QuarantaeneDienstRegKopie -Name $Name }
    }
}

function Get-QuarantaeneStartTypText {
    param([int]$StartTyp, [bool]$Verzoegert)
    if ($StartTyp -lt 0 -or $StartTyp -gt 4) { return ('unbekannt (' + $StartTyp + ')') }
    if ($StartTyp -eq 2 -and $Verzoegert) { return 'Automatisch (verzoegert)' }
    return @('Boot', 'System', 'Automatisch', 'Manuell', 'Deaktiviert')[$StartTyp]
}

function Get-QuarantaeneNameGueltig {
    param([AllowNull()][string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name) -or $Name.Length -gt 256) { return $false }
    return (-not [regex]::IsMatch($Name, '[\\/\x00-\x1F\x7F]'))
}

function Get-QuarantaenePruefung {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][object]$Kontext)
    if (Test-QuarantaeneMehrdeutigerFund $Fund) {
        try { return (Get-QuarantaenePruefungMehrdeutig -Fund $Fund -Kontext $Kontext) }
        catch { return (Get-QuarantaeneAbbruch 'fehler' ('Pruefung fehlgeschlagen: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) 'Datei') }
    }
    $aktionRoh = Get-QuarantaeneFeld $Fund 'Aktion'
    $fehler = $null
    try { $fehler = Test-WaechterAktion -Aktion $aktionRoh } catch { $fehler = $_.Exception.Message }
    if ($fehler) { return (Get-QuarantaeneAbbruch 'fehler' ('Ungueltige Aktion im Bericht: ' + (Get-QuarantaeneKurz $fehler 200))) }
    $aktion = ConvertTo-WaechterHashtable $aktionRoh
    if (-not ($aktion -is [hashtable])) { return (Get-QuarantaeneAbbruch 'fehler' 'Ungueltige Aktion im Bericht: kein Objekt.') }
    $typ = Get-QuarantaeneKanon $aktion['Typ'] $script:WaechterAktionTypen
    if ([string]::Equals($typ, 'Keine', [System.StringComparison]::Ordinal)) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Fuer diesen Fund ist keine Aktion vorgesehen.' $typ) }
    $wl = Get-QuarantaeneFeld $Fund 'Whitelist'
    if (-not [string]::IsNullOrEmpty([string]$wl)) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Bekannter, legitimer Eintrag (Whitelist ' + (Get-QuarantaeneKurz $wl 60) + ') - keine Aktion.') $typ) }
    try {
        switch -Regex -CaseSensitive ($typ) {
            '^RegistryWert\z'       { return (Get-QuarantaenePruefungRegWert -Fund $Fund -Aktion $aktion -Kontext $Kontext) }
            '^RegistrySchluessel\z' { return (Get-QuarantaenePruefungRegSchluessel -Fund $Fund -Aktion $aktion -Kontext $Kontext) }
            '^Datei\z'              { return (Get-QuarantaenePruefungDatei -Fund $Fund -Aktion $aktion -Kontext $Kontext) }
            '^GeplanteAufgabe\z'    { return (Get-QuarantaenePruefungAufgabe -Fund $Fund -Aktion $aktion -Kontext $Kontext) }
            '^Dienst\z'             { return (Get-QuarantaenePruefungDienst -Fund $Fund -Aktion $aktion -Kontext $Kontext) }
            '^DateiBereinigen\z'    { return (Get-QuarantaenePruefungBereinigung -Fund $Fund -Aktion $aktion -Kontext $Kontext) }
        }
    } catch {
        return (Get-QuarantaeneAbbruch 'fehler' ('Pruefung fehlgeschlagen: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) $typ)
    }
    return (Get-QuarantaeneAbbruch 'fehler' ('Unbekannter Aktionstyp: ' + $typ) $typ)
}

function Get-QuarantaenePruefungRegWert {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][hashtable]$Aktion, [AllowNull()][object]$Kontext)
    $typ = 'RegistryWert'
    $name = [string]$Aktion['Name']
    $ziel = Get-QuarantaeneRegZiel ([string]$Aktion['Schluessel'])
    if ($null -eq $ziel) { return (Get-QuarantaeneAbbruch 'fehler' (Get-QuarantaeneRegPfadFehler ([string]$Aktion['Schluessel'])) $typ) }
    $soll = $null
    if ($Aktion.ContainsKey('Sollwert')) {
        $soll = Get-QuarantaeneSollwert -Ziel $ziel -Name $name -Sollwert $Aktion['Sollwert'] -SollwertArt $Aktion['SollwertArt']
        if (-not $soll.Erlaubt) { return (Get-QuarantaeneAbbruch 'fehler' $soll.Grund $typ) }
    } elseif (Get-QuarantaeneNieLoeschen -Ziel $ziel -Name $name) {
        return (Get-QuarantaeneAbbruch 'fehler' ('Der Wert "' + (Get-QuarantaeneKurz $name 80) + '" unter ' + (Get-QuarantaeneKurz $ziel.PsPfad 200) + ' ist ein wichtiger Windows-Wert und wird nie geloescht - moeglich ist nur das Zuruecksetzen auf den Windows-Standard (Aktion mit Sollwert). Bitte von Hand pruefen.') $typ)
    }
    if ($ziel.BrauchtAdmin -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneAbbruch 'fehler' $script:QuarantaeneAdminText $typ) }
    $anzeige = '(Standardwert)'; if ($name.Length -gt 0) { $anzeige = '"' + (Get-QuarantaeneKurz $name 120) + '"' }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    if ($null -eq $k) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Der Registry-Schluessel existiert nicht mehr: ' + (Get-QuarantaeneKurz $ziel.PsPfad 200)) $typ) }
    $echt = $null; $daten = $null
    try {
        $echt = Get-QuarantaeneRegWertName -Schluessel $k -Name $name
        if ($null -ne $echt) { $daten = Get-QuarantaeneRegDaten -Schluessel $k -Name $echt }
    } finally { $k.Close() }
    if ($null -eq $echt) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Der Registry-Wert ' + $anzeige + ' existiert nicht mehr.') $typ) }
    $passt = Get-QuarantaeneWertPasst -Fund $Fund -Kandidaten @($daten.Text)
    if ($passt -eq $false) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Der Registry-Wert wurde seit dem Scan veraendert - bitte neu scannen.' $typ) }
    if ($null -ne $soll -and $soll.Teilmenge) {
        $tm = Get-QuarantaeneTeilmengeFehler -Soll $soll -Daten $daten
        if ($tm) { return (Get-QuarantaeneAbbruch 'fehler' $tm $typ) }
    }
    if ($null -ne $soll -and [string]::Equals([string]$daten.Art, [string]$soll.Art, [System.StringComparison]::Ordinal) -and [string]::Equals([string]$daten.DatenBase64, [string]$soll.Base64, [System.StringComparison]::Ordinal)) {
        return (Get-QuarantaeneAbbruch 'uebersprungen' 'Der Wert steht bereits auf dem Windows-Standard - nichts zu tun.' $typ)
    }
    $hinweise = [System.Collections.Generic.List[string]]::new()
    if ($null -eq $passt) { $hinweise.Add('Hinweis: Der Bericht enthaelt keinen Vergleichswert; gesichert wird der aktuelle Inhalt.') }
    return [pscustomobject]@{ Ergebnis = $null; Text = $null; Typ = $typ; Aktion = $Aktion; Ziel = $ziel; Name = $echt; Anzeige = $anzeige
                              Daten = $daten; Soll = $soll; Hinweise = $hinweise.ToArray() }
}

function Get-QuarantaenePruefungRegSchluessel {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][hashtable]$Aktion, [AllowNull()][object]$Kontext)
    $typ = 'RegistrySchluessel'
    $ziel = Get-QuarantaeneRegZiel ([string]$Aktion['Schluessel'])
    if ($null -eq $ziel) { return (Get-QuarantaeneAbbruch 'fehler' (Get-QuarantaeneRegPfadFehler ([string]$Aktion['Schluessel'])) $typ) }
    $bereich = Get-QuarantaeneSchluesselBereich $ziel
    if ($null -eq $bereich) { return (Get-QuarantaeneAbbruch 'fehler' ('Ziel ausserhalb erlaubter Bereiche: ' + (Get-QuarantaeneKurz $ziel.PsPfad 200)) $typ) }
    if ($ziel.BrauchtAdmin -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneAbbruch 'fehler' $script:QuarantaeneAdminText $typ) }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    if ($null -eq $k) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Der Registry-Schluessel existiert nicht mehr: ' + (Get-QuarantaeneKurz $ziel.PsPfad 200)) $typ) }
    $baum = $null
    try { $baum = Get-QuarantaeneRegBaum -Schluessel $k } finally { $k.Close() }
    $fp = Get-QuarantaeneRegBaumFingerabdruck $baum
    $sh = [string](Get-QuarantaeneFeld (Get-QuarantaeneFeld $Fund 'Daten') 'SchluesselHash')
    if ($sh.Length -gt 0 -and -not [string]::Equals($sh, $fp, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Der Registry-Schluessel wurde seit dem Scan veraendert - bitte neu scannen.' $typ) }
    $anzahl = Get-QuarantaeneRegBaumAnzahl $baum
    return [pscustomobject]@{ Ergebnis = $null; Text = $null; Typ = $typ; Aktion = $Aktion; Ziel = $ziel; Bereich = $bereich; Baum = $baum
                              Fingerabdruck = $fp; AnzahlSchluessel = $anzahl.Schluessel; AnzahlWerte = $anzahl.Werte; Hinweise = @() }
}

function Get-QuarantaenePruefungDatei {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][hashtable]$Aktion, [AllowNull()][object]$Kontext)
    $typ = 'Datei'
    $roh = [string]$Aktion['Pfad']
    if (Test-WaechterNetzwerkPfad $roh) { return (Get-QuarantaeneAbbruch 'fehler' (Get-QuarantaeneNetzText $script:WaechterNetzwerkPfadGrund $roh) $typ) }
    $pfad = Get-QuarantaeneDateiPfad $roh
    if ($null -eq $pfad) { return (Get-QuarantaeneAbbruch 'fehler' ('Ungueltiger Dateipfad im Bericht: ' + (Get-QuarantaeneKurz $roh 200)) $typ) }
    if (Test-WaechterAusgeschlossen -Pfad $pfad) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Die Datei liegt in einem ausgeschlossenen Ordner (Engine, Datenordner oder Ausschlussliste) - keine Aktion.' $typ) }
    $netz = Get-QuarantaeneNetzGrund -Pfad $pfad
    if ($null -ne $netz) { return (Get-QuarantaeneAbbruch 'fehler' (Get-QuarantaeneNetzText $netz $pfad) $typ) }
    if ([System.IO.Directory]::Exists($pfad)) { return (Get-QuarantaeneAbbruch 'fehler' 'Das Ziel ist ein Ordner - es werden nur einzelne Dateien in Quarantaene genommen.' $typ) }
    if (-not [System.IO.File]::Exists($pfad)) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Die Datei existiert nicht mehr: ' + (Get-QuarantaeneKurz $pfad 200)) $typ) }
    $verweis = Get-QuarantaeneVerweis $pfad
    if ($verweis) { return (Get-QuarantaeneAbbruch 'fehler' ('Der Pfad fuehrt ueber eine Junction bzw. einen symbolischen Link (' + (Get-QuarantaeneKurz $verweis 200) + ') - aus Sicherheitsgruenden keine Aktion.') $typ) }
    $sig = Get-WaechterSignatur -Pfad $pfad -AuchSkripte
    if ($null -ne $sig -and [bool]$sig.IstMicrosoft) { return (Get-QuarantaeneAbbruch 'fehler' ('Geschuetzte Systemdatei mit gueltiger Microsoft-Signatur - wird nie in Quarantaene genommen: ' + (Get-QuarantaeneKurz $pfad 200)) $typ) }
    $istSystem = [bool](Test-WaechterSystemPfad $pfad)
    if ($istSystem -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneAbbruch 'fehler' $script:QuarantaeneAdminText $typ) }
    $h = Get-QuarantaeneDateiHash -Pfad $pfad -Kontext $Kontext
    if ($null -eq $h.Hash) { return (Get-QuarantaeneAbbruch 'fehler' ('Die Datei kann nicht gelesen werden: ' + $h.Fehler) $typ) }
    $hinweise = [System.Collections.Generic.List[string]]::new()
    $vergleiche = 0
    foreach ($soll in @([string](Get-QuarantaeneFeld (Get-QuarantaeneFeld $Fund 'Daten') 'DateiHash'), [string](Get-QuarantaeneFeld $Fund 'Sha256'))) {
        if ($soll.Length -eq 0) { continue }
        $vergleiche++
        if (-not [string]::Equals($soll, $h.Hash, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Die Datei wurde seit dem Scan veraendert - bitte neu scannen.' $typ) }
    }
    if ($vergleiche -eq 0) { $hinweise.Add('Hinweis: Der Bericht enthaelt keine Pruefsumme der Datei; gesichert wird der aktuelle Inhalt.') }
    $info = New-Object System.IO.FileInfo($pfad)
    $sigText = 'unbekannt'; if ($null -ne $sig) { $sigText = [string]$sig.Status; if ($sig.Signierer) { $sigText += ' (' + (Get-WaechterSigniererName ([string]$sig.Signierer)) + ')' } }
    return [pscustomobject]@{ Ergebnis = $null; Text = $null; Typ = $typ; Aktion = $Aktion; Pfad = $pfad; Hash = $h.Hash; Groesse = $info.Length
                              Signatur = $sigText; IstSystem = $istSystem; NameMehrdeutig = $false; NameGrund = $null; ExaktZiel = $null; Hinweise = $hinweise.ToArray() }
}

function Get-QuarantaenePruefungMehrdeutig {
    param([Parameter(Mandatory = $true)][object]$Fund, [AllowNull()][object]$Kontext)
    $typ = 'Datei'
    $wl = Get-QuarantaeneFeld $Fund 'Whitelist'
    if (-not [string]::IsNullOrEmpty([string]$wl)) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Bekannter, legitimer Eintrag (Whitelist ' + (Get-QuarantaeneKurz $wl 60) + ') - keine Aktion.') $typ) }
    $aktionRoh = Get-QuarantaeneFeld $Fund 'Aktion'
    if ($null -ne $aktionRoh) {
        $fehler = $null
        try { $fehler = Test-WaechterAktion -Aktion $aktionRoh } catch { $fehler = $_.Exception.Message }
        if ($fehler) { return (Get-QuarantaeneAbbruch 'fehler' ('Ungueltige Aktion im Bericht: ' + (Get-QuarantaeneKurz $fehler 200)) $typ) }
        $at = Get-QuarantaeneKanon (Get-QuarantaeneFeld (ConvertTo-WaechterHashtable $aktionRoh) 'Typ') @('Keine', 'Datei')
        if ($null -eq $at) { return (Get-QuarantaeneAbbruch 'fehler' 'Widerspruechlicher Fund: mehrdeutiger Name, aber eine Aktion fuer etwas anderes als eine Datei - keine Aktion. Pruefe den Fund bitte von Hand.' $typ) }
    }
    $daten = Get-QuarantaeneFeld $Fund 'Daten'
    if ([bool](Get-QuarantaeneFeld $daten 'IstOrdner')) { return (Get-QuarantaeneAbbruch 'fehler' 'Ordner mit mehrdeutigem Namen nimmt der Waechter nicht in Quarantaene. Pruefe den Ordner bitte von Hand.' $typ) }
    $roh = [string](Get-QuarantaeneFeld $daten 'ExaktPfad')
    if ($roh.Length -eq 0) { return (Get-QuarantaeneAbbruch 'fehler' 'Der Name ist nicht eindeutig, aber der Fund nennt keinen exakten Pfad (Daten.ExaktPfad) - keine Aktion. Pruefe die Datei bitte von Hand.' $typ) }
    $z = Get-QuarantaeneExaktZiel $roh
    if ($null -eq $z) { return (Get-QuarantaeneAbbruch 'fehler' ('Ungueltiger exakter Pfad im Bericht: ' + (Get-QuarantaeneKurz $roh 200) + ' - keine Aktion.') $typ) }
    if (Test-WaechterAusgeschlossen -Pfad $z.Exakt) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Die Datei liegt in einem ausgeschlossenen Ordner (Engine, Datenordner oder Ausschlussliste) - keine Aktion.' $typ) }
    $sperre = Get-QuarantaeneExaktSperre -Ziel $z
    if ($null -ne $sperre) { return (Get-QuarantaeneAbbruch $sperre.Ergebnis $sperre.Text $typ) }
    $sig = Get-QuarantaeneExaktSignatur -Pfad $z.Exakt
    if ($null -ne $sig.Fehler) { return (Get-QuarantaeneAbbruch 'fehler' ('Die Signatur der Datei laesst sich nicht pruefen (' + (Get-QuarantaeneKurz $sig.Fehler 200) + ') - keine Aktion.') $typ) }
    if ($sig.IstMicrosoft) { return (Get-QuarantaeneAbbruch 'fehler' ('Geschuetzte Systemdatei mit gueltiger Microsoft-Signatur - wird nie in Quarantaene genommen: ' + (Get-QuarantaeneKurz $z.Exakt 200)) $typ) }
    $istSystem = [bool](Test-WaechterSystemPfad ([System.IO.Path]::Combine($z.Eltern, $z.Kern)))
    if ($istSystem -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneAbbruch 'fehler' $script:QuarantaeneAdminText $typ) }
    $h = Get-QuarantaeneDateiHash -Pfad $z.Exakt -Kontext $Kontext
    if ($null -eq $h.Hash) { return (Get-QuarantaeneAbbruch 'fehler' ('Die Datei kann nicht gelesen werden: ' + $h.Fehler) $typ) }
    $hinweise = [System.Collections.Generic.List[string]]::new()
    $hinweise.Add('Hinweis: Der Name ist nicht eindeutig (' + $z.Grund + '). Der Waechter greift nur ueber den exakten Pfad zu; die Datei ohne dieses Zeichen am Ende bleibt unberuehrt.')
    $vergleiche = 0
    foreach ($soll in @([string](Get-QuarantaeneFeld $daten 'DateiHash'), [string](Get-QuarantaeneFeld $Fund 'Sha256'))) {
        if ($soll.Length -eq 0) { continue }
        $vergleiche++
        if (-not [string]::Equals($soll, $h.Hash, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Die Datei wurde seit dem Scan veraendert - bitte neu scannen.' $typ) }
    }
    if ($vergleiche -eq 0) { $hinweise.Add('Hinweis: Der Bericht enthaelt keine Pruefsumme der Datei; gesichert wird der aktuelle Inhalt.') }
    $aktion = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    $aktion['Typ'] = 'Datei'; $aktion['Pfad'] = $z.Exakt
    $groesse = (New-Object System.IO.FileInfo($z.Exakt)).Length
    return [pscustomobject]@{ Ergebnis = $null; Text = $null; Typ = $typ; Aktion = $aktion; Pfad = $z.Exakt; Hash = $h.Hash; Groesse = $groesse
                              Signatur = $sig.Text; IstSystem = $istSystem; NameMehrdeutig = $true; NameGrund = $z.Grund; ExaktZiel = $z; Hinweise = $hinweise.ToArray() }
}

function Get-QuarantaenePruefungAufgabe {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][hashtable]$Aktion, [AllowNull()][object]$Kontext)
    $typ = 'GeplanteAufgabe'
    $tpfad = [string]$Aktion['Pfad']; $name = [string]$Aktion['Name']
    if (-not (Get-QuarantaeneNameGueltig $name) -or $tpfad -match '[\x00-\x1F\x7F/*?]' -or $tpfad -match '\\\\' -or $tpfad -match '\\\.\.?\\') {
        return (Get-QuarantaeneAbbruch 'fehler' ('Ungueltige Aufgabe im Bericht: ' + (Get-QuarantaeneKurz ($tpfad + $name) 200)) $typ)
    }
    $voll = $tpfad + $name
    $adapter = Get-QuarantaeneAufgabenAdapter
    $a = $null
    try { $a = & $adapter.Lesen $tpfad $name } catch { return (Get-QuarantaeneAbbruch 'fehler' ('Die Aufgabe kann nicht gelesen werden: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) $typ) }
    if ($null -eq $a) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Die geplante Aufgabe existiert nicht mehr: ' + (Get-QuarantaeneKurz $voll 200)) $typ) }
    $fremd = Get-QuarantaeneAufgabeFremd -Pfad $tpfad -Benutzer ([string]$a.Benutzer)
    if ($fremd -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneAbbruch 'fehler' $script:QuarantaeneAdminText $typ) }
    $passt = Get-QuarantaeneWertPasst -Fund $Fund -Kandidaten (Get-QuarantaeneAufgabeTexte $a.Aktionen) -Locker
    if ($passt -eq $false) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Die geplante Aufgabe wurde seit dem Scan veraendert - bitte neu scannen.' $typ) }
    if (-not [bool]$a.Aktiv) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Die geplante Aufgabe ist bereits deaktiviert - nichts zu tun.' $typ) }
    $hinweise = [System.Collections.Generic.List[string]]::new()
    if ($null -eq $passt) { $hinweise.Add('Hinweis: Der Bericht enthaelt keinen Vergleichswert; gesichert wird die aktuelle Definition.') }
    return [pscustomobject]@{ Ergebnis = $null; Text = $null; Typ = $typ; Aktion = $Aktion; TaskPfad = $tpfad; TaskName = [string]$a.Name; Voll = $voll
                              Aufgabe = $a; Fremd = $fremd; Hinweise = $hinweise.ToArray() }
}

function Get-QuarantaenePruefungDienst {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][hashtable]$Aktion, [AllowNull()][object]$Kontext)
    $typ = 'Dienst'
    $name = [string]$Aktion['Name']
    if (-not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneAbbruch 'fehler' $script:QuarantaeneAdminText $typ) }
    if (-not (Get-QuarantaeneNameGueltig $name)) { return (Get-QuarantaeneAbbruch 'fehler' ('Ungueltiger Dienstname im Bericht: ' + (Get-QuarantaeneKurz $name 100)) $typ) }
    if ([regex]::IsMatch($name, $script:QuarantaeneUnsichtbarMuster)) { return (Get-QuarantaeneAbbruch 'fehler' ('Der Dienstname enthaelt unsichtbare Zeichen (' + (Get-QuarantaeneKurz $name 100) + ') - aus Sicherheitsgruenden keine Aktion, bitte von Hand pruefen.') $typ) }
    $kern = Get-QuarantaeneKanon $name $script:QuarantaeneKernDienste
    if ($null -ne $kern) { return (Get-QuarantaeneAbbruch 'fehler' ('Windows-Kerndienst ' + $kern + ' wird nie deaktiviert.') $typ) }
    $adapter = Get-QuarantaeneDienstAdapter
    $d = $null
    try { $d = & $adapter.Lesen $name } catch { return (Get-QuarantaeneAbbruch 'fehler' ('Der Dienst kann nicht gelesen werden: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) $typ) }
    if ($null -eq $d) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Der Dienst existiert nicht mehr: ' + (Get-QuarantaeneKurz $name 100)) $typ) }
    $kand = [System.Collections.Generic.List[object]]::new()
    foreach ($v in @([string]$d.ImagePath, [string]$d.ServiceDll)) {
        if ($v.Length -eq 0) { continue }
        $kand.Add($v)
        $ersetzt = Expand-WaechterUmgebung -Text $v
        if ([bool]$ersetzt.Geaendert) { $kand.Add([string]$ersetzt.Text) }
    }
    $passt = Get-QuarantaeneWertPasst -Fund $Fund -Kandidaten $kand.ToArray() -Locker
    if ($passt -eq $false) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Der Dienst wurde seit dem Scan veraendert (anderes Programm) - bitte neu scannen.' $typ) }
    if ([int]$d.StartTyp -eq 4) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Der Dienst ist bereits deaktiviert - nichts zu tun.' $typ) }
    if ([int]$d.StartTyp -lt 0 -or [int]$d.StartTyp -gt 4) { return (Get-QuarantaeneAbbruch 'fehler' ('Unbekannter Starttyp des Dienstes (' + [string]$d.StartTyp + ') - keine Aenderung.') $typ) }
    $hinweise = [System.Collections.Generic.List[string]]::new()
    if ($null -eq $passt) { $hinweise.Add('Hinweis: Der Bericht enthaelt keinen Vergleichswert; gesichert wird der aktuelle Zustand.') }
    return [pscustomobject]@{ Ergebnis = $null; Text = $null; Typ = $typ; Aktion = $Aktion; Dienst = $d; Hinweise = $hinweise.ToArray() }
}

function Get-QuarantaenePruefungBereinigung {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][hashtable]$Aktion, [AllowNull()][object]$Kontext)
    $typ = 'DateiBereinigen'
    $roh = [string]$Aktion['Pfad']
    if (Test-WaechterNetzwerkPfad $roh) { return (Get-QuarantaeneAbbruch 'fehler' (Get-QuarantaeneNetzText $script:WaechterNetzwerkPfadGrund $roh) $typ) }
    $pfad = Get-QuarantaeneDateiPfad $roh
    if ($null -eq $pfad) { return (Get-QuarantaeneAbbruch 'fehler' ('Ungueltiger Dateipfad im Bericht: ' + (Get-QuarantaeneKurz $roh 200)) $typ) }
    if ($null -eq (Get-Command -Name $script:QuarantaeneProjektBereinigungFunktion -CommandType Function -ErrorAction SilentlyContinue)) {
        return (Get-QuarantaeneAbbruch 'fehler' 'Die Bereinigung von Projektdateien ist nicht verfuegbar (Modul Projekte fehlt).' $typ)
    }
    if (Test-WaechterAusgeschlossen -Pfad $pfad) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Die Datei liegt in einem ausgeschlossenen Ordner (Engine, Datenordner oder Ausschlussliste) - keine Aktion.' $typ) }
    $netz = Get-QuarantaeneNetzGrund -Pfad $pfad
    if ($null -ne $netz) { return (Get-QuarantaeneAbbruch 'fehler' (Get-QuarantaeneNetzText $netz $pfad) $typ) }
    if (-not [System.IO.File]::Exists($pfad)) { return (Get-QuarantaeneAbbruch 'uebersprungen' ('Die Datei existiert nicht mehr: ' + (Get-QuarantaeneKurz $pfad 200)) $typ) }
    $verweis = Get-QuarantaeneVerweis $pfad
    if ($verweis) { return (Get-QuarantaeneAbbruch 'fehler' ('Der Pfad fuehrt ueber eine Junction bzw. einen symbolischen Link (' + (Get-QuarantaeneKurz $verweis 200) + ') - aus Sicherheitsgruenden keine Aktion.') $typ) }
    $h = Get-QuarantaeneDateiHash -Pfad $pfad -Kontext $Kontext
    if ($null -eq $h.Hash) { return (Get-QuarantaeneAbbruch 'fehler' ('Die Datei kann nicht gelesen werden: ' + $h.Fehler) $typ) }
    $details = $Aktion['Details']
    $dh = ''; if ($details -is [hashtable]) { $dh = [string]$details['DateiHash'] }
    if ($dh.Length -gt 0 -and -not [string]::Equals($dh, $h.Hash, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneAbbruch 'uebersprungen' 'Datei wurde seit dem Scan geaendert - bitte neu scannen.' $typ) }
    return [pscustomobject]@{ Ergebnis = $null; Text = $null; Typ = $typ; Aktion = $Aktion; Pfad = $pfad; Hash = $h.Hash; Groesse = (New-Object System.IO.FileInfo($pfad)).Length; Hinweise = @() }
}

function Get-QuarantaeneTypErgebnis {
    param([Parameter(Mandatory = $true)][string]$Ergebnis, [AllowNull()][string]$Text, [AllowNull()][object]$Sicherung)
    return [pscustomobject]@{ Ergebnis = $Ergebnis; Text = $Text; Sicherung = $Sicherung }
}

function Invoke-QuarantaeneRegWert {
    param([Parameter(Mandatory = $true)][object]$Pruefung, [Parameter(Mandatory = $true)][object]$Eintrag,
          [Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][hashtable]$Zustand)
    $ziel = $Pruefung.Ziel; $daten = $Pruefung.Daten; $name = [string]$Pruefung.Name; $soll = $Pruefung.Soll
    $vorgang = 'Geloescht'; if ($null -ne $soll) { $vorgang = 'Sollwert' }
    $original = [ordered]@{
        Schluessel = $ziel.PsPfad; AngefragterSchluessel = [string]$ziel.Angefragt; Name = $name; Art = $daten.Art
        RegTyp = (Get-QuarantaeneRegTypName $daten.Art); Daten = $daten.Daten; DatenBase64 = $daten.DatenBase64; Anzahl = $daten.Anzahl
        WertHash = $daten.Hash; Laenge = $daten.Laenge; Vorgang = $vorgang
        Sollwert = $null; SollwertArt = $null; SollwertBase64 = $null; SollwertAnzahl = $null; SollwertRegel = $null
    }
    if ($null -ne $soll) { $original.Sollwert = $soll.Wert; $original.SollwertArt = $soll.Art; $original.SollwertBase64 = $soll.Base64; $original.SollwertAnzahl = $soll.Anzahl; $original.SollwertRegel = $soll.Regel }
    $uebersicht = [ordered]@{
        Schluessel = (Get-QuarantaeneAnzeige $ziel.PsPfad 300); Name = (Get-QuarantaeneAnzeige $name 200); Art = $daten.Art
        RegTyp = (Get-QuarantaeneRegTypName $daten.Art); Laenge = $daten.Laenge; Anzahl = $daten.Anzahl; WertHash = $daten.Hash
        Vorgang = $vorgang; SollwertRegel = $null
    }
    if ($null -ne $soll) { $uebersicht.SollwertRegel = $soll.Regel }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('[').Append($ziel.RegPfad).Append("]`r`n").Append((Get-QuarantaeneRegZeile -Name $name -Art $daten.Art -Base64 $daten.DatenBase64 -Anzahl $daten.Anzahl)).Append("`r`n")
    $Eintrag['Kopie'] = Invoke-QuarantaeneRegTextSchreiben -Ordner $Ordner -Name 'wert.reg.quarantaene' -Hinweis ('Kopie aus Quarantaene ' + $Eintrag['QuarantaeneId'] + ' (nur zur Information) - NICHT importieren, Wiederherstellung ueber den Waechter.') -Inhalt $sb
    $kontrolle = Invoke-QuarantaeneSicherungSchreiben -Ordner $Ordner -Eintrag $Eintrag -Pruefung $Pruefung -Original $original -Uebersicht $uebersicht -Anzeige $daten.Text
    if (-not [string]::Equals([string]$kontrolle.DatenBase64, [string]$daten.DatenBase64, [System.StringComparison]::Ordinal) -or
        -not [string]::Equals([string]$kontrolle.Name, $name, [System.StringComparison]::Ordinal) -or
        -not [string]::Equals([string]$kontrolle.Art, [string]$daten.Art, [System.StringComparison]::Ordinal)) {
        throw 'Die Sicherung des Werts ist nicht exakt lesbar - abgebrochen, nichts geaendert.'
    }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel -Schreiben
    if ($null -eq $k) { return (Get-QuarantaeneTypErgebnis 'uebersprungen' 'Der Registry-Schluessel ist inzwischen verschwunden - nichts geaendert.') }
    try {
        if ($null -eq (Get-QuarantaeneRegWertName -Schluessel $k -Name $name)) { return (Get-QuarantaeneTypErgebnis 'uebersprungen' 'Der Registry-Wert ist inzwischen verschwunden - nichts geaendert.') }
        $jetzt = Get-QuarantaeneRegDaten -Schluessel $k -Name $name
        if (-not [string]::Equals([string]$jetzt.Art, [string]$daten.Art, [System.StringComparison]::Ordinal) -or -not [string]::Equals([string]$jetzt.DatenBase64, [string]$daten.DatenBase64, [System.StringComparison]::Ordinal)) { return (Get-QuarantaeneTypErgebnis 'uebersprungen' 'Der Registry-Wert wurde gerade veraendert - nichts geaendert, bitte neu scannen.') }
        Invoke-QuarantaeneEintragVorAenderung -Ordner $Ordner -Eintrag $Eintrag
        if ($null -ne $soll) { $k.SetValue($name, $soll.Wert, [Microsoft.Win32.RegistryValueKind]$soll.Art) }
        else { $k.DeleteValue($name, $true) }
        $Zustand.Geaendert = $true
    } finally { $k.Close() }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    $ok = $false
    if ($null -ne $k) {
        try {
            $n = Get-QuarantaeneRegWertName -Schluessel $k -Name $name
            if ($null -eq $soll) { $ok = ($null -eq $n) }
            elseif ($null -ne $n) { $nach = Get-QuarantaeneRegDaten -Schluessel $k -Name $n; $ok = ([string]::Equals([string]$nach.Art, [string]$soll.Art, [System.StringComparison]::Ordinal) -and [string]::Equals([string]$nach.DatenBase64, [string]$soll.Base64, [System.StringComparison]::Ordinal)) }
        } finally { $k.Close() }
    } elseif ($null -eq $soll) { $ok = $true }
    if (-not $ok) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Aenderung konnte nicht bestaetigt werden. Die Sicherung bleibt erhalten (wiederherstellbar).') }
    if ($null -ne $soll) { return (Get-QuarantaeneTypErgebnis 'ok' ('Registry-Wert ' + $Pruefung.Anzeige + ' auf den Windows-Standard gesetzt (' + (Get-QuarantaeneKurz $soll.Text 80) + '). Alter Wert gesichert, wiederherstellbar.')) }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Registry-Wert ' + $Pruefung.Anzeige + ' entfernt und in Quarantaene gesichert (wiederherstellbar).'))
}

function Invoke-QuarantaeneRegSchluessel {
    param([Parameter(Mandatory = $true)][object]$Pruefung, [Parameter(Mandatory = $true)][object]$Eintrag,
          [Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][hashtable]$Zustand, [AllowNull()][object]$Kontext)
    $ziel = $Pruefung.Ziel; $baum = $Pruefung.Baum; $fp = $Pruefung.Fingerabdruck
    $sicherung = [ordered]@{ Format = 'Waechter-Registry-Baum'; FormatVersion = 1; Schluessel = $ziel.PsPfad; RegPfad = $ziel.RegPfad
                             Fingerabdruck = $fp; AnzahlSchluessel = $Pruefung.AnzahlSchluessel; AnzahlWerte = $Pruefung.AnzahlWerte; Baum = $baum }
    $original = [ordered]@{ Schluessel = $ziel.PsPfad; AngefragterSchluessel = [string]$ziel.Angefragt; Bereich = $Pruefung.Bereich
                            Fingerabdruck = $fp; AnzahlSchluessel = $Pruefung.AnzahlSchluessel; AnzahlWerte = $Pruefung.AnzahlWerte; Sicherung = $sicherung }
    $uebersicht = [ordered]@{ Schluessel = (Get-QuarantaeneAnzeige $ziel.PsPfad 300); Bereich = $Pruefung.Bereich
                              Fingerabdruck = $fp; AnzahlSchluessel = $Pruefung.AnzahlSchluessel; AnzahlWerte = $Pruefung.AnzahlWerte }
    $Eintrag['Kopie'] = Invoke-QuarantaeneRegTextSchreiben -Ordner $Ordner -Name 'schluessel.reg.quarantaene' -Hinweis ('Kopie aus Quarantaene ' + $Eintrag['QuarantaeneId'] + ' (nur zur Information) - NICHT importieren, Wiederherstellung ueber den Waechter.') -Inhalt (Get-QuarantaeneRegBaumText -RegPfad $ziel.RegPfad -Baum $baum)
    $kontrolle = Invoke-QuarantaeneSicherungSchreiben -Ordner $Ordner -Eintrag $Eintrag -Pruefung $Pruefung -Original $original -Uebersicht $uebersicht `
        -Anzeige ([string]$Pruefung.AnzahlSchluessel + ' Schluessel, ' + [string]$Pruefung.AnzahlWerte + ' Werte')
    $kb = Get-QuarantaeneFeld (Get-QuarantaeneFeld $kontrolle 'Sicherung') 'Baum'
    if (-not [string]::Equals((Get-QuarantaeneRegBaumFingerabdruck @($kb)), $fp, [System.StringComparison]::Ordinal)) { throw 'Die Sicherung des Registry-Schluessels ist nicht exakt lesbar - abgebrochen, nichts geaendert.' }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    if ($null -eq $k) { return (Get-QuarantaeneTypErgebnis 'uebersprungen' 'Der Registry-Schluessel ist inzwischen verschwunden - nichts geaendert.') }
    $jetzt = $null
    try { $jetzt = Get-QuarantaeneRegBaum -Schluessel $k } finally { $k.Close() }
    if (-not [string]::Equals((Get-QuarantaeneRegBaumFingerabdruck $jetzt), $fp, [System.StringComparison]::Ordinal)) { return (Get-QuarantaeneTypErgebnis 'uebersprungen' 'Der Registry-Schluessel wurde gerade veraendert - nichts geaendert, bitte neu scannen.') }
    Invoke-QuarantaeneEintragVorAenderung -Ordner $Ordner -Eintrag $Eintrag
    $pos = $ziel.Unterpfad.LastIndexOf([char]'\')
    $elternPfad = $ziel.Unterpfad.Substring(0, $pos); $blatt = $ziel.Unterpfad.Substring($pos + 1)
    $basis = Get-QuarantaeneRegBasis $ziel.Hive
    try {
        $eltern = $basis.OpenSubKey($elternPfad, $true)
        if ($null -eq $eltern) { return (Get-QuarantaeneTypErgebnis 'uebersprungen' 'Der Registry-Schluessel ist inzwischen verschwunden - nichts geaendert.') }
        try {
            try {
                $eltern.DeleteSubKeyTree($blatt, $true)
                $Zustand.Geaendert = $true
            } catch {
                $fehlerText = Get-QuarantaeneFehlerText $_ $Kontext
                $intakt = $false
                try { $k2 = Get-QuarantaeneRegSchluessel -Ziel $ziel; if ($null -ne $k2) { try { $intakt = [string]::Equals((Get-QuarantaeneRegBaumFingerabdruck (Get-QuarantaeneRegBaum -Schluessel $k2)), $fp, [System.StringComparison]::Ordinal) } finally { $k2.Close() } } } catch { $intakt = $false }
                if (-not $intakt) {
                    try {
                        $w = $basis.CreateSubKey($ziel.Unterpfad)
                        try { Invoke-QuarantaeneRegBaumSchreiben -Wurzel $w -Baum $baum -Zusammenfuehren } finally { $w.Close() }
                        $k3 = Get-QuarantaeneRegSchluessel -Ziel $ziel
                        if ($null -ne $k3) { try { $intakt = [string]::Equals((Get-QuarantaeneRegBaumFingerabdruck (Get-QuarantaeneRegBaum -Schluessel $k3)), $fp, [System.StringComparison]::Ordinal) } finally { $k3.Close() } }
                    } catch { $intakt = $false }
                }
                if (-not $intakt) { $Zustand.Geaendert = $true }
                throw ('Der Registry-Schluessel konnte nicht geloescht werden: ' + $fehlerText)
            }
        } finally { $eltern.Close() }
    } finally { $basis.Close() }
    $rest = Get-QuarantaeneRegSchluessel -Ziel $ziel
    if ($null -ne $rest) { $rest.Close(); return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Registry-Schluessel ist noch vorhanden. Die Sicherung bleibt erhalten (wiederherstellbar).') }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Registry-Schluessel ' + (Get-QuarantaeneKurz $ziel.PsPfad 200) + ' entfernt (' + $Pruefung.AnzahlSchluessel + ' Schluessel, ' + $Pruefung.AnzahlWerte + ' Werte gesichert, wiederherstellbar).'))
}

function Get-QuarantaeneSicherungSperre {
    $pfad = Get-WaechterPfad -Art Sicherungen
    $grund = Get-QuarantaeneNetzGrund -Pfad $pfad -OhneOnline
    if ($null -ne $grund) { return ('Der Sicherungsordner wird nicht benutzt: ' + (Get-QuarantaeneNetzText $grund $pfad)) }
    return $null
}

function Invoke-QuarantaeneDatei {
    param([Parameter(Mandatory = $true)][object]$Pruefung, [Parameter(Mandatory = $true)][object]$Eintrag,
          [Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][hashtable]$Zustand)
    $pfad = $Pruefung.Pfad
    $mehrdeutig = [bool]$Pruefung.NameMehrdeutig
    if ($mehrdeutig) {
        $sperre = Get-QuarantaeneExaktSperre -Ziel $Pruefung.ExaktZiel
        if ($null -ne $sperre) { return (Get-QuarantaeneTypErgebnis $sperre.Ergebnis $sperre.Text) }
    } else {
        $netz = Get-QuarantaeneNetzGrund -Pfad $pfad
        if ($null -ne $netz) { return (Get-QuarantaeneTypErgebnis 'fehler' (Get-QuarantaeneNetzText $netz $pfad)) }
    }
    $sperreSicherung = Get-QuarantaeneSicherungSperre
    if ($null -ne $sperreSicherung) { return (Get-QuarantaeneTypErgebnis 'fehler' $sperreSicherung) }
    $info = New-Object System.IO.FileInfo($pfad)
    $attribute = $info.Attributes
    $schreibschutz = (($attribute -band [System.IO.FileAttributes]::ReadOnly) -ne 0)
    $o = [System.StringComparison]::Ordinal
    try {
        if ($schreibschutz) { [System.IO.File]::SetAttributes($pfad, ($attribute -band (-bnot [System.IO.FileAttributes]::ReadOnly))) }
        $quelle = [System.IO.File]::Open($pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::Read -bor [System.IO.FileShare]::Delete))
        try {
            $laenge = [long]$quelle.Length
            $ist = $null
            $sha = [System.Security.Cryptography.SHA256]::Create()
            try { $ist = Get-QuarantaeneHex ($sha.ComputeHash($quelle)) } finally { $sha.Dispose() }
            if (-not [string]::Equals($ist, [string]$Pruefung.Hash, $o) -or $laenge -ne $info.Length) { throw 'Die Datei wurde waehrend der Aktion veraendert - nichts geaendert, bitte neu scannen.' }
            $s = Save-WaechterSicherung -Pfad $pfad -Grund 'Quarantaene' -FundId ([string]$Eintrag['FundId'])
            if (-not [bool]$s.Verschleiert -or -not [string]::Equals([string]$s.OriginalPfad, $pfad, $o) -or
                -not [string]::Equals([string]$s.Sha256, [string]$Pruefung.Hash, $o) -or [long]$s.Groesse -ne $laenge -or
                -not [regex]::IsMatch([string]$s.Id, $script:QuarantaeneSicherungIdMuster)) {
                throw ('Die Sicherung ' + (Get-QuarantaeneKurz $s.Id 40) + ' passt nicht exakt zur Datei (Pfad, Pruefsumme oder Laenge) - nichts geaendert.')
            }
            $sid = [string]$s.Id
            $Eintrag['SicherungsId'] = $sid
            $original = [ordered]@{
                Pfad = $pfad; NameMehrdeutig = $mehrdeutig; Groesse = $laenge; Sha256 = $Pruefung.Hash; Attribute = [string]$attribute; AttributeWert = [int]$attribute
                Erstellt = $info.CreationTimeUtc.ToFileTimeUtc(); Geaendert = $info.LastWriteTimeUtc.ToFileTimeUtc(); Zugriff = $info.LastAccessTimeUtc.ToFileTimeUtc()
                ErstelltText = (Get-WaechterZeitText $info.CreationTime); GeaendertText = (Get-WaechterZeitText $info.LastWriteTime)
                Signatur = $Pruefung.Signatur; SicherungsId = $sid; Verschleierung = $script:QuarantaeneVerschleierung
            }
            $uebersicht = [ordered]@{
                Pfad = (Get-QuarantaeneAnzeige $pfad 300); NameMehrdeutig = $mehrdeutig; NameGrund = $Pruefung.NameGrund; Groesse = $laenge; Sha256 = $Pruefung.Hash
                Attribute = [string]$attribute; ErstelltText = $original.ErstelltText; GeaendertText = $original.GeaendertText
                Signatur = (Get-QuarantaeneAnzeige $Pruefung.Signatur 120); SicherungsId = $sid; Verschleierung = $script:QuarantaeneVerschleierung
            }
            $k = Invoke-QuarantaeneSicherungSchreiben -Ordner $Ordner -Eintrag $Eintrag -Pruefung $Pruefung -Original $original -Uebersicht $uebersicht -Anzeige $pfad
            if (-not [string]::Equals([string]$k.Pfad, $pfad, $o) -or -not [string]::Equals([string]$k.Sha256, [string]$Pruefung.Hash, $o) -or -not [string]::Equals([string]$k.SicherungsId, $sid, $o)) {
                throw 'Der Dateipfad laesst sich nicht exakt sichern (ungewoehnliche Zeichen) - nichts geaendert.'
            }
            Invoke-QuarantaeneEintragVorAenderung -Ordner $Ordner -Eintrag $Eintrag
            [System.IO.File]::Delete($pfad)
            $Zustand.Geaendert = $true
        } finally { $quelle.Dispose() }
    } catch {
        $fehlerAktion = $_
        if (-not $Zustand.Geaendert -and $schreibschutz) {
            try { [System.IO.File]::SetAttributes($pfad, $attribute) }
            catch { Write-WaechterStatus -Typ Warnung ('Der Schreibschutz von ' + (Get-QuarantaeneKurz $pfad 200) + ' konnte nicht wieder gesetzt werden: ' + (Get-QuarantaeneFehlerText $_)) }
        }
        throw $fehlerAktion
    }
    if ([System.IO.File]::Exists($pfad)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Datei konnte nicht vollstaendig entfernt werden (noch in Benutzung). Nach einem Neustart erneut pruefen. Die Kopie bleibt in der Quarantaene.') }
    if ($mehrdeutig) {
        return (Get-QuarantaeneTypErgebnis 'ok' ('Datei mit mehrdeutigem Namen (' + $Pruefung.NameGrund + ') in Quarantaene verschoben: ' + (Get-QuarantaeneKurz $pfad 200) + ' (verschleiert abgelegt, wiederherstellbar). Die Datei ohne dieses Zeichen am Ende ist unberuehrt.'))
    }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Datei in Quarantaene verschoben: ' + (Get-QuarantaeneKurz $pfad 200) + ' (verschleiert abgelegt, wiederherstellbar).'))
}

function Invoke-QuarantaeneAufgabe {
    param([Parameter(Mandatory = $true)][object]$Pruefung, [Parameter(Mandatory = $true)][object]$Eintrag,
          [Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][hashtable]$Zustand)
    $a = $Pruefung.Aufgabe; $adapter = Get-QuarantaeneAufgabenAdapter
    $xml = [string]$a.Xml
    $texte = Get-QuarantaeneAufgabeTexte $a.Aktionen
    $original = [ordered]@{ Pfad = $Pruefung.TaskPfad; Name = $Pruefung.TaskName; Aktiv = $true; Aktionen = [string]$texte[0]
                            AktionenHash = (Get-WaechterHash ([string]$texte[0])); Benutzer = [string]$a.Benutzer
                            XmlBase64 = [System.Convert]::ToBase64String((Get-QuarantaeneUtf16Bytes $xml)); XmlHash = (Get-WaechterHash $xml) }
    $uebersicht = [ordered]@{ Pfad = (Get-QuarantaeneAnzeige $Pruefung.TaskPfad 200); Name = (Get-QuarantaeneAnzeige $Pruefung.TaskName 200); Aktiv = $true
                              AktionenHash = $original.AktionenHash; Benutzer = (Get-QuarantaeneAnzeige $a.Benutzer 100); XmlHash = $original.XmlHash }
    $kontrolle = Invoke-QuarantaeneSicherungSchreiben -Ordner $Ordner -Eintrag $Eintrag -Pruefung $Pruefung -Original $original -Uebersicht $uebersicht -Anzeige ([string]$texte[0])
    if (-not [string]::Equals([string]$kontrolle.XmlBase64, $original.XmlBase64, [System.StringComparison]::Ordinal) -or
        -not [string]::Equals([string]$kontrolle.Pfad, [string]$Pruefung.TaskPfad, [System.StringComparison]::Ordinal) -or
        -not [string]::Equals([string]$kontrolle.Name, [string]$Pruefung.TaskName, [System.StringComparison]::Ordinal)) {
        throw 'Die Sicherung der Aufgabe ist nicht exakt lesbar - abgebrochen, nichts geaendert.'
    }
    Invoke-QuarantaeneEintragVorAenderung -Ordner $Ordner -Eintrag $Eintrag
    & $adapter.Setzen $Pruefung.TaskPfad $Pruefung.TaskName $false
    $Zustand.Geaendert = $true
    $nach = & $adapter.Lesen $Pruefung.TaskPfad $Pruefung.TaskName
    if ($null -eq $nach -or [bool]$nach.Aktiv) {
        if ($null -ne $nach) { $Zustand.Geaendert = $false }
        return (Get-QuarantaeneTypErgebnis 'fehler' 'Die geplante Aufgabe konnte nicht deaktiviert werden.')
    }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Geplante Aufgabe deaktiviert (nicht geloescht): ' + (Get-QuarantaeneKurz $Pruefung.Voll 200) + '. Wiederherstellen aktiviert sie wieder.'))
}

function Invoke-QuarantaeneDienst {
    param([Parameter(Mandatory = $true)][object]$Pruefung, [Parameter(Mandatory = $true)][object]$Eintrag,
          [Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][hashtable]$Zustand)
    $d = $Pruefung.Dienst; $adapter = Get-QuarantaeneDienstAdapter
    $original = [ordered]@{ Name = [string]$d.Name; Anzeigename = [string]$d.Anzeigename; StartTyp = [int]$d.StartTyp; Verzoegert = [bool]$d.Verzoegert
                            Zustand = [string]$d.Zustand; ImagePath = [string]$d.ImagePath; ServiceDll = [string]$d.ServiceDll
                            BinaerHash = (Get-WaechterHash ([string]$d.ImagePath + '|' + [string]$d.ServiceDll)) }
    $uebersicht = [ordered]@{ Name = [string]$d.Name; Anzeigename = (Get-QuarantaeneAnzeige $d.Anzeigename 200); StartTyp = [int]$d.StartTyp; Verzoegert = [bool]$d.Verzoegert
                              Zustand = (Get-QuarantaeneAnzeige $d.Zustand 40); BinaerHash = $original.BinaerHash }
    $prog = [string]$d.ImagePath; if (-not [string]::IsNullOrEmpty([string]$d.ServiceDll)) { $prog += ' | ServiceDll: ' + [string]$d.ServiceDll }
    $kopieHinweis = ''
    try {
        $kopie = $null
        if ($null -ne $adapter.RegKopie) { $kopie = & $adapter.RegKopie ([string]$d.Name) }
        if ($kopie -is [System.Text.StringBuilder]) {
            $Eintrag['Kopie'] = Invoke-QuarantaeneRegTextSchreiben -Ordner $Ordner -Name 'dienst.reg.quarantaene' -Hinweis ('Kopie aus Quarantaene ' + $Eintrag['QuarantaeneId'] + ' (nur zur Information) - NICHT importieren.') -Inhalt $kopie
        }
    } catch { $kopieHinweis = ' Hinweis: Die Kopie dienst.reg.quarantaene fehlt (' + (Get-QuarantaeneFehlerText $_) + ').' }
    $kontrolle = Invoke-QuarantaeneSicherungSchreiben -Ordner $Ordner -Eintrag $Eintrag -Pruefung $Pruefung -Original $original -Uebersicht $uebersicht -Anzeige $prog
    if (-not [string]::Equals([string]$kontrolle.Name, [string]$d.Name, [System.StringComparison]::Ordinal) -or [int]$kontrolle.StartTyp -ne [int]$d.StartTyp) {
        throw 'Die Sicherung des Dienstes ist nicht exakt lesbar - abgebrochen, nichts geaendert.'
    }
    Invoke-QuarantaeneEintragVorAenderung -Ordner $Ordner -Eintrag $Eintrag
    & $adapter.Deaktivieren ([string]$d.Name)
    $Zustand.Geaendert = $true
    $nach = & $adapter.Lesen ([string]$d.Name)
    if ($null -eq $nach -or [int]$nach.StartTyp -ne 4) {
        if ($null -ne $nach -and [int]$nach.StartTyp -eq [int]$d.StartTyp) { $Zustand.Geaendert = $false }
        return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Dienst konnte nicht deaktiviert werden.')
    }
    $stopp = 'Der Dienst war nicht gestartet.'
    if (-not [string]::Equals([string]$d.Zustand, 'Stopped', [System.StringComparison]::OrdinalIgnoreCase)) {
        try { & $adapter.Stoppen ([string]$d.Name); $stopp = 'Der Dienst wurde angehalten.' }
        catch { $stopp = 'Der Dienst konnte nicht angehalten werden und laeuft bis zum naechsten Neustart weiter.' }
    }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Dienst ' + [string]$d.Name + ' deaktiviert (vorher: ' + (Get-QuarantaeneStartTypText ([int]$d.StartTyp) ([bool]$d.Verzoegert)) + '). ' + $stopp + ' Wiederherstellbar.' + $kopieHinweis))
}

function Invoke-QuarantaeneBereinigung {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][object]$Pruefung, [Parameter(Mandatory = $true)][object]$Eintrag,
          [Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][hashtable]$Zustand, [AllowNull()][object]$Kontext)
    $aktion = $Pruefung.Aktion
    $original = [ordered]@{ Pfad = $Pruefung.Pfad; HashVorher = $Pruefung.Hash; Groesse = $Pruefung.Groesse; Methode = [string]$aktion['Methode']
                            Details = $aktion['Details'] }
    $uebersicht = [ordered]@{ Pfad = (Get-QuarantaeneAnzeige $Pruefung.Pfad 300); HashVorher = $Pruefung.Hash; Groesse = $Pruefung.Groesse
                              Methode = [string]$aktion['Methode']; HashNachher = $null; KopiePfad = $null }
    $ausschnitt = $null
    if ($aktion['Details'] -is [hashtable]) { $ausschnitt = $aktion['Details']['Ausschnitt'] }
    $kontrolle = Invoke-QuarantaeneSicherungSchreiben -Ordner $Ordner -Eintrag $Eintrag -Pruefung $Pruefung -Original $original -Uebersicht $uebersicht -Anzeige $ausschnitt
    if (-not [string]::Equals([string]$kontrolle.Pfad, [string]$Pruefung.Pfad, [System.StringComparison]::Ordinal)) { throw 'Der Dateipfad laesst sich nicht exakt sichern (ungewoehnliche Zeichen) - nichts geaendert.' }
    $fn = $script:QuarantaeneProjektBereinigungFunktion
    $r = & $fn -Fund $Fund -Kontext $Kontext -Bestaetigt
    if ($null -eq $r) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Keine Rueckmeldung der Bereinigung.') }
    $erg = Get-QuarantaeneKanon (Get-QuarantaeneFeld $r 'Ergebnis') @('ok', 'fehler', 'uebersprungen')
    if ($null -eq $erg) { $erg = 'fehler' }
    $text = [string](Get-QuarantaeneFeld $r 'Text')
    $hashJetzt = (Get-QuarantaeneDateiHash -Pfad $Pruefung.Pfad).Hash
    $geaendert = -not [string]::Equals([string]$hashJetzt, [string]$Pruefung.Hash, [System.StringComparison]::Ordinal)
    $istOk = [string]::Equals($erg, 'ok', [System.StringComparison]::Ordinal)
    if (-not $istOk -and -not $geaendert) {
        if ($text.Length -eq 0) { $text = 'Bereinigung nicht ausgefuehrt.' }
        return (Get-QuarantaeneTypErgebnis $erg $text)
    }
    $Zustand.Geaendert = $true
    $sid = [string](Get-QuarantaeneFeld $r 'SicherungsId')
    $kopie = [string](Get-QuarantaeneFeld $r 'Sicherung')
    $Eintrag['Original']['HashNachher'] = $hashJetzt
    $Eintrag['Original']['KopiePfad'] = $kopie
    $sidGueltig = [regex]::IsMatch($sid, $script:QuarantaeneSicherungIdMuster)
    $sidPasst = $false
    if ($sidGueltig) {
        $meta = Get-WaechterSicherung -Id $sid
        $sidPasst = ($null -ne $meta -and [string]::Equals((ConvertTo-WaechterNormPfad ([string]$meta.OriginalPfad)), $Pruefung.Pfad, [System.StringComparison]::OrdinalIgnoreCase))
    }
    if ($sidPasst) {
        $Eintrag['SicherungsId'] = $sid
        try { Invoke-QuarantaeneEintragVorAenderung -Ordner $Ordner -Eintrag $Eintrag }
        catch { Write-WaechterStatus -Typ Warnung ('Quarantaene-Eintrag ' + [string]$Eintrag['QuarantaeneId'] + ' konnte nach der Bereinigung nicht sofort aktualisiert werden: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) }
    }
    if (-not $istOk) {
        if ($text.Length -eq 0) { $text = 'Bereinigung fehlgeschlagen.' }
        $zusatz = ' Die Datei wurde dabei veraendert.'
        if ($sidPasst) { $zusatz += ' Das Original ist gesichert (' + $sid + ') und ueber "Wiederherstellen" zurueckholbar.' }
        return (Get-QuarantaeneTypErgebnis 'fehler' ($text + $zusatz))
    }
    if (-not $sidGueltig) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Bereinigt, aber ohne gueltige Sicherungs-Id - Wiederherstellung ueber den Waechter nicht moeglich. ' + $text)) }
    if (-not $sidPasst) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Bereinigt, aber die Sicherung ' + $sid + ' passt nicht zur Datei - bitte pruefen. ' + $text)) }
    if ($text.Length -eq 0) { $text = 'Datei bereinigt.' }
    return (Get-QuarantaeneTypErgebnis 'ok' ($text + ' Original gesichert (' + $sid + '), wiederherstellbar.') $kopie)
}

function Invoke-QuarantaeneRegWertZurueck {
    param([Parameter(Mandatory = $true)][object]$Original, [AllowNull()][object]$Kontext)
    $ziel = Get-QuarantaeneRegZiel ([string]$Original.Schluessel)
    if ($null -eq $ziel) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltiger Registry-Pfad im Quarantaene-Eintrag.') }
    if ($ziel.BrauchtAdmin -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneTypErgebnis 'fehler' $script:QuarantaeneAdminText) }
    $name = [string]$Original.Name
    $art = Get-QuarantaeneKanon $Original.Art $script:QuarantaeneRegArten
    $vorgang = Get-QuarantaeneKanon $Original.Vorgang @('Geloescht', 'Sollwert')
    if ($null -eq $art -or $null -eq $vorgang) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Quarantaene-Eintrag ist beschaedigt (Werttyp/Vorgang unbekannt) - nichts geaendert.') }
    $obj = Get-QuarantaeneRegObjekt -Art $art -Base64 $Original.DatenBase64 -Anzahl $Original.Anzahl
    $text = ConvertTo-WaechterRegText $obj; if ($null -eq $text) { $text = '' }
    if (-not [string]::Equals((Get-WaechterHash ([string]$text)), [string]$Original.WertHash, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die gesicherten Daten sind beschaedigt (Pruefsumme passt nicht) - nichts geaendert.') }
    $anzeige = '(Standardwert)'; if ($name.Length -gt 0) { $anzeige = '"' + (Get-QuarantaeneKurz $name 120) + '"' }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    if ([string]::Equals($vorgang, 'Sollwert', [System.StringComparison]::Ordinal)) {
        if ($null -eq $k) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Registry-Schluessel existiert nicht mehr - es wird nichts angelegt.') }
        try {
            $n = Get-QuarantaeneRegWertName -Schluessel $k -Name $name
            if ($null -eq $n) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Wert ' + $anzeige + ' fehlt inzwischen - es wird nichts angelegt.')) }
            $jetzt = Get-QuarantaeneRegDaten -Schluessel $k -Name $n
            if (-not [string]::Equals([string]$jetzt.Art, [string]$Original.SollwertArt, [System.StringComparison]::OrdinalIgnoreCase) -or -not [string]::Equals([string]$jetzt.DatenBase64, [string]$Original.SollwertBase64, [System.StringComparison]::Ordinal)) {
                return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Wert ' + $anzeige + ' wurde inzwischen veraendert - es wird nichts ueberschrieben.'))
            }
        } finally { $k.Close() }
    } else {
        if ($null -ne $k) {
            $n = $null
            try { $n = Get-QuarantaeneRegWertName -Schluessel $k -Name $name } finally { $k.Close() }
            if ($null -ne $n) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Registry-Wert ' + $anzeige + ' existiert inzwischen wieder - es wird nichts ueberschrieben. Bitte den vorhandenen Wert pruefen.')) }
        }
    }
    $basis = Get-QuarantaeneRegBasis $ziel.Hive
    try {
        $w = $basis.CreateSubKey($ziel.Unterpfad)
        try { $w.SetValue($name, $obj, [Microsoft.Win32.RegistryValueKind]$art) } finally { $w.Close() }
    } finally { $basis.Close() }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    $ok = $false
    if ($null -ne $k) {
        try { $n = Get-QuarantaeneRegWertName -Schluessel $k -Name $name; if ($null -ne $n) { $nach = Get-QuarantaeneRegDaten -Schluessel $k -Name $n; $ok = ([string]::Equals([string]$nach.Art, $art, [System.StringComparison]::Ordinal) -and [string]::Equals([string]$nach.DatenBase64, [string]$Original.DatenBase64, [System.StringComparison]::Ordinal)) } } finally { $k.Close() }
    }
    if (-not $ok) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Wiederherstellung des Registry-Werts konnte nicht bestaetigt werden.') }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Registry-Wert ' + $anzeige + ' unter ' + (Get-QuarantaeneKurz $ziel.PsPfad 200) + ' wiederhergestellt.'))
}

function Invoke-QuarantaeneRegSchluesselZurueck {
    param([Parameter(Mandatory = $true)][object]$Original, [AllowNull()][object]$Kontext)
    $s = Get-QuarantaeneFeld $Original 'Sicherung'
    if ($null -eq $s -or -not [string]::Equals([string](Get-QuarantaeneFeld $s 'Format'), 'Waechter-Registry-Baum', [System.StringComparison]::Ordinal)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Sicherung des Registry-Schluessels ist ungueltig.') }
    $sb = Get-QuarantaeneFeld $s 'Baum'
    $baum = @($sb)
    if (-not (Get-QuarantaeneRegBaumGueltig $baum)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Sicherung des Registry-Schluessels ist ungueltig (Pfade).') }
    $fp = Get-QuarantaeneRegBaumFingerabdruck $baum
    if (-not [string]::Equals($fp, [string]$s.Fingerabdruck, [System.StringComparison]::OrdinalIgnoreCase) -or -not [string]::Equals($fp, [string]$Original.Fingerabdruck, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Sicherung ist beschaedigt (Pruefsumme passt nicht) - nichts geaendert.') }
    $ziel = Get-QuarantaeneRegZiel ([string]$Original.Schluessel)
    if ($null -eq $ziel -or -not [string]::Equals($ziel.PsPfad, [string]$s.Schluessel, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltiger Registry-Pfad im Quarantaene-Eintrag.') }
    if ($null -eq (Get-QuarantaeneSchluesselBereich $ziel)) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Ziel ausserhalb erlaubter Bereiche: ' + (Get-QuarantaeneKurz $ziel.PsPfad 200))) }
    if ($ziel.BrauchtAdmin -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneTypErgebnis 'fehler' $script:QuarantaeneAdminText) }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    if ($null -ne $k) { $k.Close(); return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Registry-Schluessel ' + (Get-QuarantaeneKurz $ziel.PsPfad 200) + ' existiert inzwischen wieder - es wird nichts ueberschrieben. Bitte den vorhandenen Schluessel pruefen.')) }
    $basis = Get-QuarantaeneRegBasis $ziel.Hive
    try {
        $w = $basis.CreateSubKey($ziel.Unterpfad)
        try { Invoke-QuarantaeneRegBaumSchreiben -Wurzel $w -Baum $baum } finally { $w.Close() }
    } finally { $basis.Close() }
    $k = Get-QuarantaeneRegSchluessel -Ziel $ziel
    $ok = $false
    if ($null -ne $k) { try { $ok = [string]::Equals((Get-QuarantaeneRegBaumFingerabdruck (Get-QuarantaeneRegBaum -Schluessel $k)), $fp, [System.StringComparison]::Ordinal) } finally { $k.Close() } }
    if (-not $ok) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Registry-Schluessel wurde angelegt, stimmt aber nicht exakt mit der Sicherung ueberein - bitte pruefen.') }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Registry-Schluessel ' + (Get-QuarantaeneKurz $ziel.PsPfad 200) + ' wiederhergestellt (' + $baum.Count + ' Schluessel).'))
}

function Invoke-QuarantaeneDateiZurueck {
    param([Parameter(Mandatory = $true)][object]$Original, [AllowNull()][object]$Kontext)
    $roh = [string]$Original.Pfad
    $mehrdeutig = [bool](Get-QuarantaeneFeld $Original 'NameMehrdeutig')
    $pfad = $null; $pruefPfad = $null; $systemPfad = $null
    if ($mehrdeutig) {
        $z = Get-QuarantaeneExaktZiel $roh
        if ($null -eq $z) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltiger Dateipfad im Quarantaene-Eintrag.') }
        $pfad = $z.Exakt; $pruefPfad = $z.Eltern; $systemPfad = [System.IO.Path]::Combine($z.Eltern, $z.Kern)
    } else {
        if (Test-WaechterNetzwerkPfad $roh) { return (Get-QuarantaeneTypErgebnis 'fehler' (Get-QuarantaeneNetzText $script:WaechterNetzwerkPfadGrund $roh)) }
        $pfad = Get-QuarantaeneDateiPfad $roh
        if ($null -eq $pfad) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltiger Dateipfad im Quarantaene-Eintrag.') }
        $pruefPfad = $pfad; $systemPfad = $pfad
    }
    $soll = ([string]$Original.Sha256).ToLowerInvariant()
    if ($soll -notmatch '^[0-9a-f]{64}\z') { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Pruefsumme im Quarantaene-Eintrag fehlt oder ist ungueltig.') }
    $sid = [string](Get-QuarantaeneFeld $Original 'SicherungsId')
    if (-not [regex]::IsMatch($sid, $script:QuarantaeneSicherungIdMuster)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Keine gueltige Sicherungs-Id im Quarantaene-Eintrag (aeltere Ablage ohne Kern-Sicherung) - nicht wiederherstellbar.') }
    if (Test-WaechterAusgeschlossen -Pfad $pfad) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Das Ziel liegt in einem ausgeschlossenen Ordner (Engine, Datenordner oder Ausschlussliste) - keine Wiederherstellung dorthin.') }
    $netz = Get-QuarantaeneNetzGrund -Pfad $pruefPfad -OhneOnline
    if ($null -ne $netz) { return (Get-QuarantaeneTypErgebnis 'fehler' (Get-QuarantaeneNetzText $netz $pruefPfad)) }
    $belegt = $false; $ordnerDa = $false
    if ($mehrdeutig) {
        $att = $null
        try { $att = Get-WaechterPfadAttribute -Pfad $pfad }
        catch { return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Originalort laesst sich nicht pruefen (' + (Get-QuarantaeneFehlerText $_ $Kontext) + ') - es wird nichts wiederhergestellt.')) }
        $belegt = ($null -ne $att)
        $ordnerDa = ($belegt -and (([System.IO.FileAttributes]$att -band [System.IO.FileAttributes]::Directory) -ne 0))
    } else {
        $ordnerDa = [System.IO.Directory]::Exists($pfad)
        $belegt = ($ordnerDa -or [System.IO.File]::Exists($pfad))
    }
    if ($ordnerDa) {
        return (Get-QuarantaeneTypErgebnis 'fehler' ('Am Originalort liegt inzwischen ein Ordner mit diesem Namen: ' + (Get-QuarantaeneKurz $pfad 200) + ' - es wird nichts ueberschrieben. Pruefe den Ordner bitte bzw. benenne ihn um und stell die Datei dann erneut wieder her.'))
    }
    if ($belegt) {
        return (Get-QuarantaeneTypErgebnis 'fehler' ('Am Originalort existiert inzwischen wieder eine Datei: ' + (Get-QuarantaeneKurz $pfad 200) + ' - es wird nichts ueberschrieben. Bitte die vorhandene Datei pruefen bzw. umbenennen und erneut wiederherstellen.'))
    }
    $verweis = Get-QuarantaeneVerweis $pruefPfad
    if ($verweis) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Zielpfad fuehrt ueber eine Junction bzw. einen symbolischen Link (' + (Get-QuarantaeneKurz $verweis 200) + ') - keine Wiederherstellung.')) }
    if ((Test-WaechterSystemPfad $systemPfad) -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneTypErgebnis 'fehler' $script:QuarantaeneAdminText) }
    $sperreSicherung = Get-QuarantaeneSicherungSperre
    if ($null -ne $sperreSicherung) { return (Get-QuarantaeneTypErgebnis 'fehler' $sperreSicherung) }
    $meta = Get-WaechterSicherung -Id $sid
    if ($null -eq $meta) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Die Sicherung ' + $sid + ' fehlt oder ist unlesbar - nichts wiederhergestellt.')) }
    if (-not [string]::Equals([string]$meta.OriginalPfad, $pfad, [System.StringComparison]::OrdinalIgnoreCase) -or
        -not [string]::Equals(([string]$meta.Sha256).ToLowerInvariant(), $soll, [System.StringComparison]::Ordinal)) {
        return (Get-QuarantaeneTypErgebnis 'fehler' ('Die Sicherung ' + $sid + ' gehoert zu einer anderen Datei (Pfad oder Pruefsumme passt nicht) - nichts wiederhergestellt.'))
    }
    $r = Restore-WaechterSicherung -Id $sid -Ziel $pfad
    if (-not [bool]$r.Erfolg) { return (Get-QuarantaeneTypErgebnis 'fehler' ([string]$r.Text)) }
    $hinweis = ''
    try {
        if ($null -ne $Original.Erstellt) { [System.IO.File]::SetCreationTimeUtc($pfad, [DateTime]::FromFileTimeUtc([long]$Original.Erstellt)) }
        if ($null -ne $Original.Geaendert) { [System.IO.File]::SetLastWriteTimeUtc($pfad, [DateTime]::FromFileTimeUtc([long]$Original.Geaendert)) }
        if ($null -ne $Original.Zugriff) { [System.IO.File]::SetLastAccessTimeUtc($pfad, [DateTime]::FromFileTimeUtc([long]$Original.Zugriff)) }
        if ($null -ne $Original.AttributeWert) {
            $erlaubt = [int]([System.IO.FileAttributes]::ReadOnly -bor [System.IO.FileAttributes]::Hidden -bor [System.IO.FileAttributes]::System -bor [System.IO.FileAttributes]::Archive -bor [System.IO.FileAttributes]::NotContentIndexed)
            $att = [int]$Original.AttributeWert -band $erlaubt
            if ($att -eq 0) { $att = [int][System.IO.FileAttributes]::Normal }
            [System.IO.File]::SetAttributes($pfad, [System.IO.FileAttributes]$att)
        }
    } catch { $hinweis = ' (Zeitstempel/Attribute konnten nicht vollstaendig gesetzt werden)' }
    $kontrolle = Get-QuarantaeneDateiHash -Pfad $pfad -Kontext $Kontext
    if (-not [string]::Equals([string]$kontrolle.Hash, $soll, [System.StringComparison]::Ordinal)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die wiederhergestellte Datei passt nicht zur Pruefsumme - bitte pruefen.') }
    if ($mehrdeutig) { $hinweis += ' (mehrdeutiger Name, genau unter diesem Namen angelegt)' }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Datei wiederhergestellt: ' + (Get-QuarantaeneKurz $pfad 200) + $hinweis))
}

function Invoke-QuarantaeneAufgabeZurueck {
    param([Parameter(Mandatory = $true)][object]$Original, [AllowNull()][object]$Kontext)
    $tpfad = [string]$Original.Pfad; $name = [string]$Original.Name
    if (-not (Get-QuarantaeneNameGueltig $name) -or -not ($tpfad.StartsWith('\', [System.StringComparison]::Ordinal) -and $tpfad.EndsWith('\', [System.StringComparison]::Ordinal)) -or $tpfad -match '[\x00-\x1F\x7F/*?]' -or $tpfad -match '\\\\' -or $tpfad -match '\\\.\.?\\') {
        return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltige Aufgabe im Quarantaene-Eintrag.')
    }
    $voll = Get-QuarantaeneKurz ($tpfad + $name) 200
    if ((Get-QuarantaeneAufgabeFremd -Pfad $tpfad -Benutzer ([string]$Original.Benutzer)) -and -not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneTypErgebnis 'fehler' $script:QuarantaeneAdminText) }
    $adapter = Get-QuarantaeneAufgabenAdapter
    $a = & $adapter.Lesen $tpfad $name
    if ($null -eq $a) {
        $xb = [string](Get-QuarantaeneFeld $Original 'XmlBase64')
        if ($xb.Length -eq 0) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Aufgabe fehlt und die Sicherung enthaelt keine Aufgabendefinition.') }
        $xml = $null
        try { $xml = Get-QuarantaeneUtf16Text ([System.Convert]::FromBase64String($xb)) }
        catch { return (Get-QuarantaeneTypErgebnis 'fehler' ('Die Sicherung der Aufgabendefinition ist beschaedigt (' + (Get-QuarantaeneFehlerText $_ $Kontext) + ').')) }
        if (-not [string]::Equals((Get-WaechterHash $xml), [string]$Original.XmlHash, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Sicherung der Aufgabendefinition ist beschaedigt (Pruefsumme passt nicht).') }
        & $adapter.Registrieren $tpfad $name $xml
        $a = & $adapter.Lesen $tpfad $name
        if ($null -eq $a) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Aufgabe konnte nicht neu angelegt werden.') }
        if (-not [bool]$a.Aktiv) { & $adapter.Setzen $tpfad $name $true }
        return (Get-QuarantaeneTypErgebnis 'ok' ('Geplante Aufgabe aus der Sicherung neu angelegt: ' + $voll))
    }
    $jetzt = Get-QuarantaeneAufgabeTexte $a.Aktionen
    if (-not [string]::Equals((Get-WaechterHash ([string]$jetzt[0])), [string]$Original.AktionenHash, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Aufgabe wurde inzwischen veraendert (andere Aktionen) - es wird nichts ueberschrieben.') }
    if ([bool]$a.Aktiv) { return (Get-QuarantaeneTypErgebnis 'ok' ('Die geplante Aufgabe war bereits wieder aktiviert: ' + $voll)) }
    & $adapter.Setzen $tpfad $name $true
    $n = & $adapter.Lesen $tpfad $name
    if ($null -eq $n -or -not [bool]$n.Aktiv) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Aufgabe konnte nicht wieder aktiviert werden.') }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Geplante Aufgabe wieder aktiviert: ' + $voll))
}

function Invoke-QuarantaeneDienstZurueck {
    param([Parameter(Mandatory = $true)][object]$Original, [AllowNull()][object]$Kontext)
    if (-not (Get-QuarantaeneIstAdmin $Kontext)) { return (Get-QuarantaeneTypErgebnis 'fehler' $script:QuarantaeneAdminText) }
    $name = [string]$Original.Name
    if (-not (Get-QuarantaeneNameGueltig $name) -or [regex]::IsMatch($name, $script:QuarantaeneUnsichtbarMuster)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltiger Dienstname im Quarantaene-Eintrag.') }
    $alt = [int]$Original.StartTyp; $verz = [bool]$Original.Verzoegert
    if ($alt -lt 0 -or $alt -gt 3) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltiger Starttyp im Quarantaene-Eintrag.') }
    $adapter = Get-QuarantaeneDienstAdapter
    $d = & $adapter.Lesen $name
    if ($null -eq $d) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Dienst ' + $name + ' existiert nicht mehr - nichts wiederherzustellen.')) }
    if (-not [string]::Equals((Get-WaechterHash ([string]$d.ImagePath + '|' + [string]$d.ServiceDll)), [string]$Original.BinaerHash, [System.StringComparison]::OrdinalIgnoreCase)) {
        return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Dienst wurde inzwischen veraendert (anderes Programm) - es wird nichts ueberschrieben.')
    }
    if ([int]$d.StartTyp -ne 4) {
        if ([int]$d.StartTyp -eq $alt) { return (Get-QuarantaeneTypErgebnis 'ok' ('Der Starttyp des Dienstes ' + $name + ' war bereits wiederhergestellt.')) }
        return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Starttyp wurde inzwischen geaendert - es wird nichts ueberschrieben.')
    }
    & $adapter.StartTypSetzen $name $alt $verz
    $n = & $adapter.Lesen $name
    if ($null -eq $n -or [int]$n.StartTyp -ne $alt) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Der Starttyp konnte nicht wiederhergestellt werden.') }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Dienst ' + $name + ' wiederhergestellt (Starttyp ' + (Get-QuarantaeneStartTypText $alt $verz) + '). Er wird nicht automatisch gestartet - bei Bedarf neu starten.'))
}

function Invoke-QuarantaeneBereinigungZurueck {
    param([Parameter(Mandatory = $true)][object]$Eintrag, [Parameter(Mandatory = $true)][object]$Original, [AllowNull()][object]$Kontext)
    $sid = [string](Get-QuarantaeneFeld $Eintrag 'SicherungsId')
    if (-not [regex]::IsMatch($sid, $script:QuarantaeneSicherungIdMuster)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Keine gueltige Sicherungs-Id im Quarantaene-Eintrag - nicht wiederherstellbar.') }
    $roh = [string]$Original.Pfad
    if (Test-WaechterNetzwerkPfad $roh) { return (Get-QuarantaeneTypErgebnis 'fehler' (Get-QuarantaeneNetzText $script:WaechterNetzwerkPfadGrund $roh)) }
    $pfad = Get-QuarantaeneDateiPfad $roh
    if ($null -eq $pfad) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Ungueltiger Dateipfad im Quarantaene-Eintrag.') }
    if (Test-WaechterAusgeschlossen -Pfad $pfad) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Das Ziel liegt in einem ausgeschlossenen Ordner (Engine, Datenordner oder Ausschlussliste) - keine Wiederherstellung dorthin.') }
    $netz = Get-QuarantaeneNetzGrund -Pfad $pfad
    if ($null -ne $netz) { return (Get-QuarantaeneTypErgebnis 'fehler' (Get-QuarantaeneNetzText $netz $pfad)) }
    $verweis = Get-QuarantaeneVerweis $pfad
    if ($verweis) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Der Zielpfad fuehrt ueber eine Junction bzw. einen symbolischen Link (' + (Get-QuarantaeneKurz $verweis 200) + ') - keine Wiederherstellung.')) }
    $meta = Get-WaechterSicherung -Id $sid
    if ($null -eq $meta) { return (Get-QuarantaeneTypErgebnis 'fehler' ('Sicherung ' + $sid + ' nicht gefunden.')) }
    if (-not [string]::Equals((ConvertTo-WaechterNormPfad ([string]$meta.OriginalPfad)), $pfad, [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Sicherung gehoert zu einer anderen Datei - abgebrochen.') }
    $vorher = ([string]$Original.HashVorher).ToLowerInvariant()
    $nachher = ([string](Get-QuarantaeneFeld (Get-QuarantaeneFeld $Eintrag 'Original') 'HashNachher')).ToLowerInvariant()
    $r = $null
    if ([System.IO.File]::Exists($pfad)) {
        $h = Get-QuarantaeneDateiHash -Pfad $pfad -Kontext $Kontext
        if ($null -ne $h.Hash -and [string]::Equals([string]$h.Hash, $vorher, [System.StringComparison]::Ordinal)) { return (Get-QuarantaeneTypErgebnis 'ok' ('Die Datei hat bereits wieder den Originalinhalt: ' + (Get-QuarantaeneKurz $pfad 200))) }
        if ($null -eq $h.Hash -or $nachher -notmatch '^[0-9a-f]{64}\z' -or -not [string]::Equals([string]$h.Hash, $nachher, [System.StringComparison]::Ordinal)) {
            return (Get-QuarantaeneTypErgebnis 'fehler' 'Die Datei wurde nach der Bereinigung erneut veraendert - es wird nichts ueberschrieben.')
        }
        $r = Restore-WaechterSicherung -Id $sid -Ziel $pfad -ErwarteterZielHash $nachher
    } else {
        $r = Restore-WaechterSicherung -Id $sid -Ziel $pfad
    }
    if (-not [bool]$r.Erfolg) { return (Get-QuarantaeneTypErgebnis 'fehler' ([string]$r.Text)) }
    $k = Get-QuarantaeneDateiHash -Pfad $pfad -Kontext $Kontext
    if ($vorher.Length -gt 0 -and -not [string]::Equals([string]$k.Hash, $vorher, [System.StringComparison]::Ordinal)) { return (Get-QuarantaeneTypErgebnis 'fehler' 'Die wiederhergestellte Datei passt nicht zur Pruefsumme des Originals - bitte pruefen.') }
    return (Get-QuarantaeneTypErgebnis 'ok' ('Originaldatei wiederhergestellt: ' + (Get-QuarantaeneKurz $pfad 200)))
}

function Get-QuarantaeneVorschauText {
    param([Parameter(Mandatory = $true)][object]$Pruefung, [AllowNull()][object]$Kontext)
    $z = [System.Collections.Generic.List[string]]::new()
    $admin = 'nicht noetig'
    switch -Regex -CaseSensitive ([string]$Pruefung.Typ) {
        '^RegistryWert\z' {
            $d = $Pruefung.Daten
            if ($null -ne $Pruefung.Soll) { $z.Add('Aktion: Registry-Wert auf den Windows-Standard setzen (alter Wert wird gesichert).') }
            else { $z.Add('Aktion: Registry-Wert entfernen (in Quarantaene verschieben).') }
            $z.Add('Schluessel: ' + (Get-QuarantaeneKurz $Pruefung.Ziel.PsPfad 300))
            $z.Add('Wert: ' + $Pruefung.Anzeige + '  (' + (Get-QuarantaeneRegTypName $d.Art) + ', ' + $d.Laenge + ' Bytes)')
            $z.Add('Aktueller Inhalt: ' + (Get-QuarantaeneKurz $d.Text 300))
            if ($null -ne $Pruefung.Soll) { $z.Add('Neuer Inhalt: ' + (Get-QuarantaeneKurz $Pruefung.Soll.Text 200) + '  (' + $Pruefung.Soll.Regel + ')') }
            $z.Add('Sicherung: Der Wert wird vorher exakt gesichert und kann jederzeit wiederhergestellt werden.')
            if ($Pruefung.Ziel.BrauchtAdmin) { $admin = 'noetig (vorhanden)' }
        }
        '^RegistrySchluessel\z' {
            $z.Add('Aktion: Registry-Schluessel samt Unterschluesseln entfernen (in Quarantaene verschieben).')
            $z.Add('Schluessel: ' + (Get-QuarantaeneKurz $Pruefung.Ziel.PsPfad 300))
            $z.Add('Umfang: ' + $Pruefung.AnzahlSchluessel + ' Schluessel, ' + $Pruefung.AnzahlWerte + ' Werte')
            $z.Add('Bereich: ' + $Pruefung.Bereich)
            $z.Add('Sicherung: Der komplette Schluessel wird vorher exakt gesichert und kann jederzeit wiederhergestellt werden.')
            if ($Pruefung.Ziel.BrauchtAdmin) { $admin = 'noetig (vorhanden)' }
        }
        '^Datei\z' {
            $z.Add('Aktion: Datei in Quarantaene verschieben (verschleiert ablegen, Original entfernen). Die Datei wird nicht ausgefuehrt.')
            $z.Add('Datei: ' + (Get-QuarantaeneKurz $Pruefung.Pfad 300))
            if ([bool]$Pruefung.NameMehrdeutig) { $z.Add('Name nicht eindeutig: ' + $Pruefung.NameGrund + '. Zugriff nur ueber den exakten Pfad - die Datei ohne dieses Zeichen am Ende bleibt unberuehrt.') }
            $z.Add('Groesse: ' + $Pruefung.Groesse + ' Bytes, SHA256 ' + $Pruefung.Hash)
            $z.Add('Signatur: ' + (Get-QuarantaeneKurz $Pruefung.Signatur 120))
            $z.Add('Sicherung: Die Datei wird verschleiert (nicht ausfuehrbar) in der Quarantaene abgelegt und kann jederzeit wiederhergestellt werden.')
            if ($Pruefung.IstSystem) { $admin = 'noetig (vorhanden)' }
        }
        '^GeplanteAufgabe\z' {
            $z.Add('Aktion: Geplante Aufgabe deaktivieren (nicht loeschen).')
            $z.Add('Aufgabe: ' + (Get-QuarantaeneKurz $Pruefung.Voll 300))
            $z.Add('Aktionen: ' + (Get-QuarantaeneKurz ((Get-QuarantaeneAufgabeTexte $Pruefung.Aufgabe.Aktionen)[0]) 300))
            $z.Add('Benutzer: ' + (Get-QuarantaeneKurz $Pruefung.Aufgabe.Benutzer 100))
            $z.Add('Sicherung: Die Aufgabendefinition wird gesichert; Wiederherstellen aktiviert die Aufgabe wieder.')
            if ($Pruefung.Fremd) { $admin = 'noetig (vorhanden)' }
        }
        '^Dienst\z' {
            $d = $Pruefung.Dienst
            $z.Add('Aktion: Dienst deaktivieren und anhalten (nicht loeschen).')
            $anz = ''; if (-not [string]::IsNullOrEmpty([string]$d.Anzeigename)) { $anz = '  (' + (Get-QuarantaeneKurz $d.Anzeigename 120) + ')' }
            $z.Add('Dienst: ' + (Get-QuarantaeneKurz $d.Name 120) + $anz)
            $prog = [string]$d.ImagePath; if (-not [string]::IsNullOrEmpty([string]$d.ServiceDll)) { $prog += ' | ServiceDll: ' + [string]$d.ServiceDll }
            $z.Add('Programm: ' + (Get-QuarantaeneKurz $prog 300))
            $z.Add('Starttyp jetzt: ' + (Get-QuarantaeneStartTypText ([int]$d.StartTyp) ([bool]$d.Verzoegert)) + ', Zustand: ' + (Get-QuarantaeneKurz $d.Zustand 40))
            $z.Add('Sicherung: Starttyp und Zustand werden gemerkt; Wiederherstellen setzt den Starttyp zurueck (ohne automatischen Start).')
            $admin = 'noetig (vorhanden)'
        }
    }
    $z.Add('Adminrechte: ' + $admin)
    foreach ($h in @($Pruefung.Hinweise)) { if ($h) { $z.Add([string]$h) } }
    return ($z.ToArray() -join "`n")
}

function Get-WaechterVorschau {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject]$Fund,
        [Parameter(Mandatory = $true)][psobject]$Kontext
    )
    try {
        $p = Get-QuarantaenePruefung -Fund $Fund -Kontext $Kontext
        if ($null -ne $p.Ergebnis) { return [pscustomobject]@{ Machbar = $false; Text = $null; Fehler = [string]$p.Text } }
        if ([string]::Equals([string]$p.Typ, 'DateiBereinigen', [System.StringComparison]::Ordinal)) {
            $fn = $script:QuarantaeneProjektVorschauFunktion
            if ($null -eq (Get-Command -Name $fn -CommandType Function -ErrorAction SilentlyContinue)) {
                return [pscustomobject]@{ Machbar = $false; Text = $null; Fehler = 'Die Vorschau der Bereinigung ist nicht verfuegbar (Modul Projekte fehlt).' }
            }
            $v = & $fn -Fund $Fund -Kontext $Kontext
            if ($null -eq $v) { return [pscustomobject]@{ Machbar = $false; Text = $null; Fehler = 'Keine Rueckmeldung der Bereinigungs-Vorschau.' } }
            $machbar = [bool](Get-QuarantaeneFeld $v 'Machbar')
            $text = [string](Get-QuarantaeneFeld $v 'Text')
            if (-not $machbar) {
                $f = [string](Get-QuarantaeneFeld $v 'Fehler'); if ($f.Length -eq 0) { $f = 'Bereinigung nicht moeglich.' }
                return [pscustomobject]@{ Machbar = $false; Text = $null; Fehler = $f }
            }
            $text = $text.TrimEnd($script:WaechterAsciiLeerraum) + "`n" + 'Sicherung: Die Originaldatei wird vorher gesichert und kann ueber "Wiederherstellen" zurueckgeholt werden.'
            return [pscustomobject]@{ Machbar = $true; Text = $text; Fehler = $null }
        }
        return [pscustomobject]@{ Machbar = $true; Text = (Get-QuarantaeneVorschauText -Pruefung $p -Kontext $Kontext); Fehler = $null }
    } catch {
        return [pscustomobject]@{ Machbar = $false; Text = $null; Fehler = ('Vorschau fehlgeschlagen: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) }
    }
}

function Invoke-WaechterAktion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject]$Fund,
        [Parameter(Mandatory = $true)][psobject]$Kontext
    )
    $fundId = [string](Get-QuarantaeneFeld $Fund 'Id')
    $titel = [string](Get-QuarantaeneFeld $Fund 'Titel')
    $p = $null
    try { $p = Get-QuarantaenePruefung -Fund $Fund -Kontext $Kontext }
    catch { $p = Get-QuarantaeneAbbruch 'fehler' ('Pruefung fehlgeschlagen: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) }
    if ($null -ne $p.Ergebnis) {
        Invoke-QuarantaeneProtokoll -Aktion 'Quarantaene' -Teile @($p.Ergebnis, $fundId, $p.Typ, $titel, $p.Text)
        return (Get-QuarantaeneErgebnis -Id $fundId -Ergebnis $p.Ergebnis -Text $p.Text)
    }
    $zustand = @{ Geaendert = $false }
    $neu = $null; $eintrag = $null; $r = $null
    try {
        Invoke-QuarantaeneFeldSetzen -Objekt $p -Name 'FundExakt' -Wert (ConvertTo-WaechterHashtable $Fund)
        $neu = Invoke-QuarantaeneOrdnerAnlegen
        $eintrag = Get-QuarantaeneEintragNeu -Fund $Fund -Pruefung $p -Id $neu.Id -Ordner $neu.Ordner -Kontext $Kontext
        switch -Regex -CaseSensitive ([string]$p.Typ) {
            '^RegistryWert\z'       { $r = Invoke-QuarantaeneRegWert -Pruefung $p -Eintrag $eintrag -Ordner $neu.Ordner -Zustand $zustand }
            '^RegistrySchluessel\z' { $r = Invoke-QuarantaeneRegSchluessel -Pruefung $p -Eintrag $eintrag -Ordner $neu.Ordner -Zustand $zustand -Kontext $Kontext }
            '^Datei\z'              { $r = Invoke-QuarantaeneDatei -Pruefung $p -Eintrag $eintrag -Ordner $neu.Ordner -Zustand $zustand }
            '^GeplanteAufgabe\z'    { $r = Invoke-QuarantaeneAufgabe -Pruefung $p -Eintrag $eintrag -Ordner $neu.Ordner -Zustand $zustand }
            '^Dienst\z'             { $r = Invoke-QuarantaeneDienst -Pruefung $p -Eintrag $eintrag -Ordner $neu.Ordner -Zustand $zustand }
            '^DateiBereinigen\z'    { $r = Invoke-QuarantaeneBereinigung -Fund $Fund -Pruefung $p -Eintrag $eintrag -Ordner $neu.Ordner -Zustand $zustand -Kontext $Kontext }
        }
        if ($null -eq $r) { $r = Get-QuarantaeneTypErgebnis 'fehler' 'Keine Rueckmeldung der Aktion.' }
    } catch {
        $r = Get-QuarantaeneTypErgebnis 'fehler' (Get-QuarantaeneFehlerText $_ $Kontext)
    }
    $qid = $null; $sicherung = $null
    if ($null -ne $neu) {
        if (-not $zustand.Geaendert) {
            Invoke-QuarantaeneOrdnerEntfernen $neu.Id
        } else {
            $qid = $neu.Id; $sicherung = $neu.Ordner
            if ([string]::Equals([string]$r.Ergebnis, 'ok', [System.StringComparison]::Ordinal)) { $eintrag['Status'] = 'aktiv'; $eintrag['Wiederherstellbar'] = $true }
            else {
                $eintrag['Status'] = 'fehlgeschlagen'
                $wh = ($null -ne $eintrag['Inhalt'])
                if ([string]::Equals([string]$p.Typ, 'DateiBereinigen', [System.StringComparison]::Ordinal) -and -not [regex]::IsMatch([string]$eintrag['SicherungsId'], $script:QuarantaeneSicherungIdMuster)) { $wh = $false }
                $eintrag['Wiederherstellbar'] = $wh
            }
            $eintrag['Text'] = Get-QuarantaeneAnzeige ([string]$r.Text) 1000
            Invoke-QuarantaeneVerlauf -Eintrag $eintrag -Aktion 'Quarantaene' -Ergebnis ([string]$r.Ergebnis) -Text ([string]$r.Text)
            try { Invoke-QuarantaeneEintragSchreiben -Ordner $neu.Ordner -Eintrag $eintrag }
            catch { $r = Get-QuarantaeneTypErgebnis 'fehler' ([string]$r.Text + ' Achtung: Der Quarantaene-Eintrag konnte nicht aktualisiert werden: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) }
            if (-not [string]::IsNullOrEmpty([string]$r.Sicherung)) { $sicherung = [string]$r.Sicherung }
        }
    }
    Invoke-QuarantaeneProtokoll -Aktion 'Quarantaene' -Teile @($r.Ergebnis, $fundId, $qid, $p.Typ, $titel, $r.Text)
    return (Get-QuarantaeneErgebnis -Id $fundId -Ergebnis ([string]$r.Ergebnis) -Text $r.Text -Sicherung $sicherung -QuarantaeneId $qid)
}

function Get-QuarantaeneEintragWiederherstellbar {
    param([Parameter(Mandatory = $true)][object]$Eintrag)
    $o = [System.StringComparison]::Ordinal
    $roh = Get-QuarantaeneFeld $Eintrag 'Wiederherstellbar'
    if (-not ($roh -is [bool]) -or -not $roh) { return $false }
    $status = [string](Get-QuarantaeneFeld $Eintrag 'Status')
    if (-not ([string]::Equals($status, 'aktiv', $o) -or [string]::Equals($status, 'fehlgeschlagen', $o))) { return $false }
    if (-not [string]::Equals([string](Get-QuarantaeneFeld (Get-QuarantaeneFeld $Eintrag 'Inhalt') 'Datei'), $script:QuarantaeneSicherungName, $o)) { return $false }
    $typ = [string](Get-QuarantaeneFeld $Eintrag 'AktionTyp')
    if ([string]::Equals($typ, 'Datei', $o) -or [string]::Equals($typ, 'DateiBereinigen', $o)) {
        return [regex]::IsMatch([string](Get-QuarantaeneFeld $Eintrag 'SicherungsId'), $script:QuarantaeneSicherungIdMuster)
    }
    return $true
}

function Get-WaechterQuarantaeneListe {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject]$Kontext,
        [switch]$Alle
    )
    $liste = [System.Collections.Generic.List[object]]::new()
    $basis = Get-QuarantaeneBasisOrdner
    if (-not [System.IO.Directory]::Exists($basis)) { return }
    $defekt = 0
    foreach ($d in [System.IO.Directory]::GetDirectories($basis, 'q-*')) {
        $id = [System.IO.Path]::GetFileName($d)
        if (-not [regex]::IsMatch($id, $script:QuarantaeneIdMuster)) { continue }
        $g = Get-QuarantaeneEintrag -Id $id -Leise
        if ($null -eq $g) { continue }
        if ($null -eq $g.Eintrag) {
            $defekt++
            if ($defekt -le $script:QuarantaeneMaxWarnungen) { Write-WaechterStatus -Typ Warnung ('Quarantaene-Eintrag ' + $id + ' ist beschaedigt und wird uebersprungen: ' + $g.Fehler) }
            continue
        }
        $e = $g.Eintrag
        $status = [string](Get-QuarantaeneFeld $e 'Status')
        $istAktiv = [string]::Equals($status, 'aktiv', [System.StringComparison]::Ordinal)
        $wh = Get-QuarantaeneEintragWiederherstellbar $e
        if (-not $Alle -and -not $istAktiv -and -not $wh) { continue }
        $liste.Add([pscustomobject]@{
            QuarantaeneId = $id; FundId = [string](Get-QuarantaeneFeld $e 'FundId'); Titel = [string](Get-QuarantaeneFeld $e 'Titel')
            AktionTyp = [string](Get-QuarantaeneFeld $e 'AktionTyp'); Ort = [string](Get-QuarantaeneFeld $e 'Ort')
            Zeitpunkt = [string](Get-QuarantaeneFeld $e 'Zeitpunkt'); Wiederherstellbar = $wh; Status = $status; Sicherung = $g.Ordner
        })
    }
    if ($defekt -gt $script:QuarantaeneMaxWarnungen) {
        Write-WaechterStatus -Typ Warnung ('Quarantaene-Liste: und ' + ($defekt - $script:QuarantaeneMaxWarnungen) + ' weitere defekte Eintraege (uebersprungen).')
    }
    if ($liste.Count -eq 0) { return }
    $liste.Sort([System.Comparison[object]]{
        param($a, $b)
        $c = [string]::CompareOrdinal([string]$b.Zeitpunkt, [string]$a.Zeitpunkt)
        if ($c -ne 0) { return $c }
        return [string]::CompareOrdinal([string]$b.QuarantaeneId, [string]$a.QuarantaeneId)
    })
    return $liste.ToArray()
}

function Invoke-QuarantaeneWiederherstellungEinzeln {
    param([Parameter(Mandatory = $true)][object]$Kontext, [AllowNull()][string]$QuarantaeneId)
    $qid = [string]$QuarantaeneId
    if (-not [regex]::IsMatch($qid, $script:QuarantaeneIdMuster)) {
        $text = 'Ungueltige Quarantaene-Id: ' + (Get-QuarantaeneKurz $qid 60) + ' (erwartet q-yyyyMMdd-NNNN).'
        Invoke-QuarantaeneProtokoll -Aktion 'Wiederherstellen' -Teile @('fehler', $text)
        return (Get-QuarantaeneErgebnis -Id $null -Ergebnis 'fehler' -Text $text -QuarantaeneId $qid)
    }
    $g = Get-QuarantaeneEintrag -Id $qid
    if ($null -eq $g -or $null -eq $g.Eintrag) {
        $text = 'Quarantaene-Eintrag ' + $qid + ' nicht gefunden.'
        if ($null -ne $g) { $text = 'Quarantaene-Eintrag ' + $qid + ' ist beschaedigt: ' + $g.Fehler }
        Invoke-QuarantaeneProtokoll -Aktion 'Wiederherstellen' -Teile @('fehler', $qid, $text)
        return (Get-QuarantaeneErgebnis -Id $null -Ergebnis 'fehler' -Text $text -QuarantaeneId $qid)
    }
    $e = $g.Eintrag
    $fundId = [string](Get-QuarantaeneFeld $e 'FundId')
    $statusRoh = [string](Get-QuarantaeneFeld $e 'Status')
    $status = Get-QuarantaeneKanon $statusRoh @('aktiv', 'fehlgeschlagen', 'wiederhergestellt')
    if ($null -ne $status -and -not [string]::Equals($statusRoh, $status, [System.StringComparison]::Ordinal)) { $status = $null }
    $typRoh = [string](Get-QuarantaeneFeld $e 'AktionTyp')
    $typ = Get-QuarantaeneKanon $typRoh $script:WaechterAktionTypen
    if ($null -eq $typ) { $typ = $typRoh }
    $r = $null
    $original = $null
    if ([string]::Equals($status, 'wiederhergestellt', [System.StringComparison]::Ordinal)) { $r = Get-QuarantaeneTypErgebnis 'uebersprungen' 'Dieser Eintrag wurde bereits wiederhergestellt.' }
    elseif ($null -eq $status) { $r = Get-QuarantaeneTypErgebnis 'fehler' ('Unbekannter Status im Quarantaene-Eintrag: ' + (Get-QuarantaeneKurz $statusRoh 40)) }
    elseif ($null -eq (Get-QuarantaeneKanon $typRoh $script:WaechterAktionTypen)) { $r = Get-QuarantaeneTypErgebnis 'fehler' ('Unbekannter Aktionstyp im Quarantaene-Eintrag: ' + (Get-QuarantaeneKurz $typRoh 40)) }
    else {
        $s = $null
        try { $s = Get-QuarantaeneSicherung -Eintrag $e -Ordner $g.Ordner }
        catch { $s = [pscustomobject]@{ Original = $null; Fehler = ('Die Sicherung kann nicht gelesen werden: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) } }
        if ($null -ne $s.Fehler) { $r = Get-QuarantaeneTypErgebnis 'fehler' ([string]$s.Fehler) }
        else { $original = $s.Original }
    }
    if ($null -ne $original) {
        try {
            switch -Regex -CaseSensitive ([string]$typ) {
                '^RegistryWert\z'       { $r = Invoke-QuarantaeneRegWertZurueck -Original $original -Kontext $Kontext }
                '^RegistrySchluessel\z' { $r = Invoke-QuarantaeneRegSchluesselZurueck -Original $original -Kontext $Kontext }
                '^Datei\z'              { $r = Invoke-QuarantaeneDateiZurueck -Original $original -Kontext $Kontext }
                '^GeplanteAufgabe\z'    { $r = Invoke-QuarantaeneAufgabeZurueck -Original $original -Kontext $Kontext }
                '^Dienst\z'             { $r = Invoke-QuarantaeneDienstZurueck -Original $original -Kontext $Kontext }
                '^DateiBereinigen\z'    { $r = Invoke-QuarantaeneBereinigungZurueck -Eintrag $e -Original $original -Kontext $Kontext }
                default                 { $r = Get-QuarantaeneTypErgebnis 'fehler' ('Unbekannter Aktionstyp im Quarantaene-Eintrag: ' + (Get-QuarantaeneKurz $typ 40)) }
            }
        } catch { $r = Get-QuarantaeneTypErgebnis 'fehler' ('Wiederherstellung fehlgeschlagen: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) }
        if ($null -eq $r) { $r = Get-QuarantaeneTypErgebnis 'fehler' 'Keine Rueckmeldung der Wiederherstellung.' }
        $istOk = [string]::Equals([string]$r.Ergebnis, 'ok', [System.StringComparison]::Ordinal)
        try {
            if ($istOk) {
                Invoke-QuarantaeneFeldSetzen -Objekt $e -Name 'Status' -Wert 'wiederhergestellt'
                Invoke-QuarantaeneFeldSetzen -Objekt $e -Name 'Wiederherstellbar' -Wert $false
                Invoke-QuarantaeneFeldSetzen -Objekt $e -Name 'Wiederherstellung' -Wert ([ordered]@{ Zeitpunkt = (Get-WaechterZeitText (Get-Date)); Benutzer = (Get-QuarantaeneBenutzer); Text = (Get-QuarantaeneAnzeige ([string]$r.Text) 1000) })
            }
            Invoke-QuarantaeneVerlauf -Eintrag $e -Aktion 'Wiederherstellen' -Ergebnis ([string]$r.Ergebnis) -Text ([string]$r.Text)
            Invoke-QuarantaeneEintragSchreiben -Ordner $g.Ordner -Eintrag $e
        } catch {
            if ($istOk) { $r = Get-QuarantaeneTypErgebnis 'ok' ([string]$r.Text + ' Hinweis: Der Quarantaene-Eintrag konnte nicht aktualisiert werden: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) }
        }
    }
    Invoke-QuarantaeneProtokoll -Aktion 'Wiederherstellen' -Teile @($r.Ergebnis, $qid, $fundId, $typ, $r.Text)
    return (Get-QuarantaeneErgebnis -Id $fundId -Ergebnis ([string]$r.Ergebnis) -Text $r.Text -Sicherung $g.Ordner -QuarantaeneId $qid)
}

function Invoke-WaechterWiederherstellung {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject]$Kontext,
        [string]$QuarantaeneId
    )
    if (-not [string]::IsNullOrEmpty($QuarantaeneId)) {
        try { return (Invoke-QuarantaeneWiederherstellungEinzeln -Kontext $Kontext -QuarantaeneId $QuarantaeneId) }
        catch { return (Get-QuarantaeneErgebnis -Id $null -Ergebnis 'fehler' -Text ('Wiederherstellung fehlgeschlagen: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) -QuarantaeneId $QuarantaeneId) }
    }
    try { Invoke-QuarantaeneWiederherstellungInteraktiv -Kontext $Kontext }
    catch { Write-WaechterStatus -Typ Fehler ('Wiederherstellung abgebrochen: ' + (Get-QuarantaeneFehlerText $_ $Kontext)) }
}

function Get-QuarantaeneAuswahl {
    param([AllowNull()][string]$Eingabe, [Parameter(Mandatory = $true)][int]$Anzahl)
    if ($null -eq $Eingabe) { return , ([int[]]@()) }
    $t = $Eingabe.Trim($script:WaechterAsciiLeerraum)
    if ($t.Length -eq 0) { return , ([int[]]@()) }
    if ($t -match '^(?i)(alle|a|all)\z') { if ($Anzahl -lt 1) { return , ([int[]]@()) }; return , ([int[]](1..$Anzahl)) }
    $menge = [System.Collections.Generic.SortedSet[int]]::new()
    foreach ($teil in $t.Split([char[]]@(',', ';', ' '), [System.StringSplitOptions]::RemoveEmptyEntries)) {
        $m = [regex]::Match($teil, '^([0-9]{1,6})(?:-([0-9]{1,6}))?\z')
        if (-not $m.Success) { return $null }
        $von = [int]$m.Groups[1].Value; $bis = $von
        if ($m.Groups[2].Success) { $bis = [int]$m.Groups[2].Value }
        if ($von -lt 1 -or [int]$bis -gt $Anzahl -or [int]$von -gt [int]$bis) { return $null }
        for ($i = $von; [int]$i -le [int]$bis; $i++) { [void]$menge.Add($i) }
    }
    if ($menge.Count -eq 0) { return $null }
    $arr = New-Object int[] $menge.Count
    $menge.CopyTo($arr)
    return , $arr
}

function Get-QuarantaeneRang {
    param([AllowNull()][object]$Fund)
    $s = Get-QuarantaeneKanon (Get-QuarantaeneFeld $Fund 'Schwere') ([string[]]@($script:WaechterSchwereRang.Keys))
    if ($null -ne $s) { return [int]$script:WaechterSchwereRang[$s] }
    $r = Get-QuarantaeneFeld $Fund 'SchwereRang'
    $z = 0
    if ($null -ne $r -and [int]::TryParse([string]$r, [ref]$z) -and $z -ge 0 -and $z -le 4) { return $z }
    return 0
}

function Get-QuarantaeneZaehlungNeu {
    return [pscustomobject]@{ ok = 0; fehler = 0; uebersprungen = 0; abgelehnt = 0 }
}

function Invoke-QuarantaeneZaehlung {
    param([Parameter(Mandatory = $true)][object]$Zaehlung, [AllowNull()][string]$Ergebnis)
    if ([string]::Equals($Ergebnis, 'ok', [System.StringComparison]::Ordinal)) { $Zaehlung.ok++ }
    elseif ([string]::Equals($Ergebnis, 'uebersprungen', [System.StringComparison]::Ordinal)) { $Zaehlung.uebersprungen++ }
    else { $Zaehlung.fehler++ }
}

function Get-QuarantaeneInteraktivAuswahl {
    param([Parameter(Mandatory = $true)][int]$Anzahl)
    for ($versuch = 0; $versuch -lt 3; $versuch++) {
        $antwort = Read-WaechterEingabe -Frage 'Auswahl (z.B. 1,3,5 oder 2-4 oder alle; Enter = Abbruch)'
        if ($null -eq $antwort) { return , ([int[]]@()) }
        $a = Get-QuarantaeneAuswahl -Eingabe $antwort -Anzahl $Anzahl
        if ($null -ne $a) { return , $a }
        Write-WaechterStatus -Typ Warnung 'Ungueltige Auswahl - bitte Nummern aus der Liste angeben.'
    }
    return $null
}

function Invoke-WaechterQuarantaene {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject]$Kontext,
        [AllowNull()][object[]]$Funde
    )
    try {
        if (-not (Test-WaechterInteraktiv)) { Write-WaechterStatus -Typ Warnung 'Quarantaene ist nur in der Konsole interaktiv moeglich (App: Knopf "Quarantaene").'; return }
        $quelle = $Funde
        if ($null -eq $quelle) {
            $pfad = Get-WaechterNeuesterBericht
            if ([string]::IsNullOrEmpty($pfad)) { Write-WaechterStatus -Typ Warnung 'Kein Bericht gefunden - bitte zuerst scannen.'; return }
            $quelle = @((Import-WaechterBerichtJson -Pfad $pfad).Funde)
        }
        $kandidaten = [System.Collections.Generic.List[object]]::new()
        for ($rang = 4; $rang -ge 0; $rang--) {
            foreach ($f in $quelle) {
                if ($null -eq $f) { continue }
                $typ = [string](Get-QuarantaeneFeld (Get-QuarantaeneFeld $f 'Aktion') 'Typ')
                $mehrdeutig = Test-QuarantaeneMehrdeutigerFund $f
                if (-not $mehrdeutig -and ($typ.Length -eq 0 -or [string]::Equals($typ, 'Keine', [System.StringComparison]::OrdinalIgnoreCase))) { continue }
                if ([int](Get-QuarantaeneRang $f) -ne $rang) { continue }
                $kandidaten.Add($f)
            }
        }
        if ($kandidaten.Count -eq 0) { Write-WaechterStatus -Typ Ok 'Keine Funde mit moeglicher Aktion - nichts zu tun.'; return }
        Write-WaechterStatus -Typ Schritt ('Funde mit moeglicher Aktion: ' + $kandidaten.Count)
        for ($i = 0; $i -lt $kandidaten.Count; $i++) {
            $f = $kandidaten[$i]
            $schwere = $script:WaechterSchwereNamen[(Get-QuarantaeneRang $f)]
            $typ = [string](Get-QuarantaeneFeld (Get-QuarantaeneFeld $f 'Aktion') 'Typ')
            if (Test-QuarantaeneMehrdeutigerFund $f) { $typ = 'Datei, Name nicht eindeutig' }
            Write-WaechterStatus -Typ Info ('{0,3}) [{1}] {2} - {3}  ({4})' -f ($i + 1), $schwere, (Get-QuarantaeneKurz (Get-QuarantaeneFeld $f 'Titel') 120), (Get-QuarantaeneKurz (Get-QuarantaeneFeld $f 'Ort') 160), $typ)
        }
        $auswahl = Get-QuarantaeneInteraktivAuswahl -Anzahl $kandidaten.Count
        if ($null -eq $auswahl) { Write-WaechterStatus -Typ Warnung 'Keine gueltige Auswahl - abgebrochen, nichts geaendert.'; return }
        if ($auswahl.Length -eq 0) { Write-WaechterStatus -Typ Info 'Abgebrochen - nichts geaendert.'; return }
        $zus = Get-QuarantaeneZaehlungNeu
        foreach ($nr in $auswahl) {
            $f = $kandidaten[$nr - 1]
            Write-WaechterStatus -Typ Schritt ('[' + $nr + '] ' + (Get-QuarantaeneKurz (Get-QuarantaeneFeld $f 'Titel') 160))
            $v = Get-WaechterVorschau -Fund $f -Kontext $Kontext
            if (-not $v.Machbar) { Write-WaechterStatus -Typ Warnung ('Nicht moeglich: ' + $v.Fehler); $zus.uebersprungen++; continue }
            foreach ($zeile in ([string]$v.Text).Split("`n")) { Write-WaechterStatus -Typ Info ('    ' + $zeile) }
            if (-not (Read-WaechterJaNein -Frage 'Diese Aktion jetzt ausfuehren?')) { Write-WaechterStatus -Typ Info 'Nicht bestaetigt - uebersprungen.'; $zus.abgelehnt++; continue }
            $r = Invoke-WaechterAktion -Fund $f -Kontext $Kontext
            $st = 'Ok'
            if ([string]::Equals([string]$r.Ergebnis, 'fehler', [System.StringComparison]::Ordinal)) { $st = 'Fehler' }
            elseif (-not [string]::Equals([string]$r.Ergebnis, 'ok', [System.StringComparison]::Ordinal)) { $st = 'Warnung' }
            Write-WaechterStatus -Typ $st ([string]$r.Text)
            Invoke-QuarantaeneZaehlung -Zaehlung $zus -Ergebnis ([string]$r.Ergebnis)
        }
        Write-WaechterStatus -Typ Schritt ('Zusammenfassung: {0} erledigt, {1} Fehler, {2} uebersprungen, {3} nicht bestaetigt.' -f $zus.ok, $zus.fehler, $zus.uebersprungen, $zus.abgelehnt)
        if ($zus.ok -gt 0) { Write-WaechterStatus -Typ Info 'Alles Entfernte liegt in der Quarantaene und ist wiederherstellbar (Menue 4). Bitte danach erneut scannen.' }
        $script:QuarantaeneLetzteZusammenfassung = $zus
    } catch {
        Write-WaechterStatus -Typ Fehler ('Quarantaene abgebrochen: ' + (Get-QuarantaeneFehlerText $_ $Kontext))
    }
}

function Invoke-QuarantaeneWiederherstellungInteraktiv {
    param([Parameter(Mandatory = $true)][object]$Kontext)
    if (-not (Test-WaechterInteraktiv)) { Write-WaechterStatus -Typ Warnung 'Ohne Konsole ist die Wiederherstellung nur mit Quarantaene-Id moeglich.'; return }
    $eintraege = @(Get-WaechterQuarantaeneListe -Kontext $Kontext)
    if ($eintraege.Count -eq 0) { Write-WaechterStatus -Typ Info 'Die Quarantaene ist leer - nichts wiederherzustellen.'; return }
    Write-WaechterStatus -Typ Schritt ('Eintraege in der Quarantaene: ' + $eintraege.Count)
    for ($i = 0; $i -lt $eintraege.Count; $i++) {
        $e = $eintraege[$i]
        Write-WaechterStatus -Typ Info ('{0,3}) {1}  {2}  {3}  {4}' -f ($i + 1), $e.QuarantaeneId, $e.Zeitpunkt, $e.AktionTyp, (Get-QuarantaeneKurz $e.Titel 120))
    }
    $auswahl = Get-QuarantaeneInteraktivAuswahl -Anzahl $eintraege.Count
    if ($null -eq $auswahl) { Write-WaechterStatus -Typ Warnung 'Keine gueltige Auswahl - abgebrochen, nichts geaendert.'; return }
    if ($auswahl.Length -eq 0) { Write-WaechterStatus -Typ Info 'Abgebrochen - nichts geaendert.'; return }
    $zus = Get-QuarantaeneZaehlungNeu
    foreach ($nr in $auswahl) {
        $e = $eintraege[$nr - 1]
        Write-WaechterStatus -Typ Schritt ('[' + $nr + '] ' + $e.QuarantaeneId + ': ' + (Get-QuarantaeneKurz $e.Titel 160))
        Write-WaechterStatus -Typ Info ('    Ort: ' + (Get-QuarantaeneKurz $e.Ort 300))
        if (-not (Read-WaechterJaNein -Frage 'Diesen Eintrag wiederherstellen?')) { Write-WaechterStatus -Typ Info 'Nicht bestaetigt - uebersprungen.'; $zus.abgelehnt++; continue }
        $r = Invoke-QuarantaeneWiederherstellungEinzeln -Kontext $Kontext -QuarantaeneId $e.QuarantaeneId
        $st = 'Ok'
        if ([string]::Equals([string]$r.Ergebnis, 'fehler', [System.StringComparison]::Ordinal)) { $st = 'Fehler' }
        elseif (-not [string]::Equals([string]$r.Ergebnis, 'ok', [System.StringComparison]::Ordinal)) { $st = 'Warnung' }
        Write-WaechterStatus -Typ $st ([string]$r.Text)
        Invoke-QuarantaeneZaehlung -Zaehlung $zus -Ergebnis ([string]$r.Ergebnis)
    }
    Write-WaechterStatus -Typ Schritt ('Zusammenfassung: {0} wiederhergestellt, {1} Fehler, {2} uebersprungen, {3} nicht bestaetigt.' -f $zus.ok, $zus.fehler, $zus.uebersprungen, $zus.abgelehnt)
    $script:QuarantaeneLetzteZusammenfassung = $zus
}
