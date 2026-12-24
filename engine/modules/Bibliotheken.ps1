$script:BibliothekenMaxScanBytes = 8MB
$script:BibliothekenBlockBytes = 1MB
$script:BibliothekenUeberlappung = 600
$script:BibliothekenMaxHashBytes = 100MB
$script:BibliothekenMaxTextBytes = 1MB
$script:BibliothekenKopfBytes = 4096
$script:BibliothekenMaxPeKopf = 65536
$script:BibliothekenEntropieGrenze = 7.2
$script:BibliothekenEntropieProbe = 16384
$script:BibliothekenFortschrittMs = 250
$script:BibliothekenMaxInfoEinzeln = 10
$script:BibliothekenMaxSignaturPruefungen = 100
$script:BibliothekenMaxTiefe = 64
$script:BibliothekenMaxArchivMitglieder = 20000
$script:BibliothekenMaxImporte = 8192
$script:BibliothekenMaxSammelPfade = 25
$script:BibliothekenDefenderZeitlimitSek = 900
$script:BibliothekenMaxPthBytes = 8MB

$script:BibliothekenDefenderPfadTest = $null
$script:BibliothekenDefenderAusgabeTest = $null
$script:BibliothekenDefenderExitTest = 2
$script:BibliothekenDefenderAufrufe = [System.Collections.Generic.List[string]]::new()
$script:BibliothekenNuGetBenutzerPfadTest = $null
$script:BibliothekenPythonOrteTest = $null

$script:BibliothekenSchadHashes = @()

$script:BibliothekenWurzelHinweise = [System.Collections.Generic.List[string]]::new()
$script:BibliothekenMuster = $null
$script:BibliothekenLetzterLauf = $null

function New-BibliothekenMenge {
    param([string[]]$Werte)
    $h = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($w in $Werte) { if (-not [string]::IsNullOrEmpty($w)) { [void]$h.Add($w) } }
    return ,$h
}

function New-BibliothekenRegex {
    param([Parameter(Mandatory = $true)][string]$Muster, [switch]$MitGrossKlein,
        [System.Text.RegularExpressions.RegexOptions]$Zusatz = [System.Text.RegularExpressions.RegexOptions]::None)
    $o = [System.Text.RegularExpressions.RegexOptions]::CultureInvariant -bor $Zusatz
    if (-not $MitGrossKlein) { $o = $o -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase }
    $grenze = $script:WaechterRegexZeitlimit
    if ($null -eq $grenze) { $grenze = [TimeSpan]::FromSeconds(2) }
    return New-Object System.Text.RegularExpressions.Regex($Muster, $o, ([TimeSpan]$grenze))
}

function New-BibliothekenMuster {
    if ($null -ne $script:BibliothekenMuster) { return }
    $ind = [System.Collections.Generic.List[object]]::new()
    $neu = {
        param([string]$Name, [string[]]$Anker, [string]$Muster, [int]$Punkte, [bool]$Stark, [string]$Text)
        $ind.Add([pscustomobject]@{ Name = $Name; Anker = $Anker; Regex = (New-BibliothekenRegex -Muster $Muster); Punkte = $Punkte; Stark = $Stark; Text = $Text })
    }
    $ps = 'power' + 'shell'; $pw = 'pw' + 'sh'
    $b64 = 'frombase' + '64string'
    $iex = '(?:\|\s*iex\b|(?<![a-z0-9_.$-])iex\s*[\(\$''"]|invoke-ex' + 'pression\b)'
    $kodiert = '[-/]e(?:c|n|nc|nco|ncod|ncode|ncoded|ncodedc|ncodedco|ncodedcom|ncodedcomm|ncodedcomma|ncodedcomman|ncodedcommand)?\s+["'']?[a-z0-9+/]{20,}'
    $js = 'java' + 'script:'; $vbs = 'vb' + 'script:'
    & $neu 'conhost-headless' @('con' + 'host') ('con' + 'host(?:\.exe)?["'']?\s+--head' + 'less\s+(?!--|%)\S') 50 $true ('startet Programme in einer unsichtbaren Konsole (con' + 'host --head' + 'less)')
    & $neu 'powershell-kodiert' @($ps, $pw) ('(?:' + $ps + '|' + $pw + ')(?:\.exe)?["'']?[^\r\n<>]{0,200}?\s' + $kodiert) 45 $true 'startet PowerShell mit einem kodierten, unlesbaren Befehl'
    & $neu 'base64-ausfuehren' @($b64) ($b64 + '[\s\S]{0,400}?' + $iex + '|' + $iex + '[\s\S]{0,300}?' + $b64) 40 $true 'dekodiert Base64-Text und fuehrt ihn als Code aus'
    & $neu 'usercache-base64' @('user' + 'cache') ('user' + 'cache[\s\S]{0,400}?' + $b64 + '|' + $b64 + '[\s\S]{0,400}?user' + 'cache') 50 $true 'liest kodierten Code aus einem Speicherort namens UserCache (Muster eines dateilosen Laders)'
    & $neu 'defender-ausnahme' @('mp' + 'preference') ('add-mp' + 'preference\b[^\r\n]{0,300}?-exclusion(?:path|process|extension|ipaddress)') 50 $true 'traegt eine Ausnahme in Windows Defender ein'
    & $neu 'defender-abschalten' @('mp' + 'preference') ('set-mp' + 'preference\b[^\r\n]{0,300}?-disable(?:realtimemonitoring|behaviormonitoring|ioavprotection|scriptscanning|intrusionpreventionsystem)\s+(?:\$true|1|true)') 50 $true 'schaltet den Echtzeitschutz von Windows Defender ab'
    & $neu 'regsvr32-url' @('regsvr' + '32') ('regsvr' + '32(?:\.exe)?\b[^\r\n]{0,300}?/i:\s*["'']?(?:https?|ftp)://') 45 $true 'laedt mit regsvr32 Skriptcode aus dem Internet'
    & $neu 'rundll32-skript' @('rundll' + '32') ('rundll' + '32(?:\.exe)?\b[^\r\n]{0,300}?(?:' + $js + '|' + $vbs + '|msh' + 'tml,\s*runhtml' + 'application)') 45 $true 'fuehrt mit rundll32 Skriptcode aus'
    & $neu 'mshta-url' @('msh' + 'ta') ('msh' + 'ta(?:\.exe)?["'']?\s+["'']?(?:https?://|' + $js + '|' + $vbs + ')') 40 $true 'startet mit mshta Code aus dem Internet oder aus Skripttext'
    & $neu 'certutil-missbrauch' @('cert' + 'util') ('cert' + 'util(?:\.exe)?\b[^\r\n]{0,300}?\s[-/](?:url' + 'cache|decode' + 'hex|decode)\b') 40 $true 'missbraucht certutil zum Herunterladen oder Dekodieren'
    $dl = '\.down' + 'load(?:string|file|data)'
    & $neu 'download-webclient' @('net.web' + 'client') ('net\.web' + 'client[\s\S]{0,300}?' + $dl + '|' + $dl + '[\s\S]{0,300}?net\.web' + 'client') 35 $true ('laedt mit Net.Web' + 'Client Daten aus dem Internet')
    & $neu 'bitsadmin-download' @('bits' + 'admin') ('bits' + 'admin(?:\.exe)?\b[^\r\n]{0,200}?\s/(?:transfer|addfile)\b') 35 $true 'laedt mit bitsadmin Dateien im Hintergrund herunter'
    & $neu 'aufgabe-anmeldung' @('sch' + 'tasks') ('sch' + 'tasks(?:\.exe)?\b[^\r\n]{0,300}?/create\b[^\r\n]{0,400}?\bonlogon\b') 35 $true 'legt eine geplante Aufgabe an, die bei jeder Anmeldung startet'
    & $neu 'silentprocessexit-monitor' @('silentprocess' + 'exit') ('silentprocess' + 'exit[\s\S]{0,300}?monitorprocess|monitorprocess[\s\S]{0,300}?silentprocess' + 'exit') 35 $true 'startet ein Programm, sobald ein anderes endet (SilentProcessExit)'
    & $neu 'ifeo-debugger' @('image file ' + 'execution options') ('image file ' + 'execution options[\s\S]{0,300}?\bdebugger\b') 30 $true 'schaltet sich als "Debugger" vor andere Programme (Image File Execution Options)'
    & $neu 'winlogon-start' @('win' + 'logon') ('currentversion\\win' + 'logon[\s\S]{0,200}?\b(?:userinit|shell)\b') 30 $true 'veraendert den Programmstart bei der Windows-Anmeldung (Winlogon)'
    & $neu 'silentprocessexit' @('silentprocess' + 'exit') ('silentprocess' + 'exit') 10 $false 'erwaehnt SilentProcessExit'

    $nachAnker = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    $reihe = [System.Collections.Generic.List[string]]::new()
    foreach ($i in $ind) {
        foreach ($a in $i.Anker) {
            $l = $null
            if (-not $nachAnker.TryGetValue($a, [ref]$l)) { $l = [System.Collections.Generic.List[object]]::new(); $nachAnker[$a] = $l; $reihe.Add($a) }
            $l.Add($i)
        }
    }
    $anker = [System.Collections.Generic.List[object]]::new()
    foreach ($a in $reihe) { $anker.Add([pscustomobject]@{ Text = $a; Indikatoren = $nachAnker[$a].ToArray(); Flagge = $null }) }
    foreach ($f in @(('virtualalloc' + 'ex'), ('writeprocess' + 'memory'), ('referenceassembly' + 'attribute'))) {
        $anker.Add([pscustomobject]@{ Text = $f; Indikatoren = @(); Flagge = $f })
    }

    $script:BibliothekenLatin1 = [System.Text.Encoding]::GetEncoding(28591)
    $script:BibliothekenNul = [string][char]0
    $script:BibliothekenMuster = [pscustomobject]@{
        Anker            = $anker.ToArray()
        PeEndungen       = (New-BibliothekenMenge @('.exe', '.dll', '.sys', '.ocx', '.cpl', '.scr', '.drv', '.efi', '.mui', '.mun', '.node', '.pyd', '.so',
                                '.winmd', '.netmodule', '.ax', '.acm', '.xll', '.wll', '.tsp', '.ime', '.com', '.tlb', '.olb', '.fon', '.icl', '.msstyles',
                                '.api', '.rll', '.flt', '.cnv', '.bpl', '.dpl', '.vst3', '.clap', '.aaxplugin', '.ofx', '.mll', '.mexw32', '.mexw64', '.8bf',
                                '.8bi', '.aex', '.arx', '.asi', '.xpl', '.sfx', '.vxd', '.wcx', '.wcx64', '.wlx', '.wlx64', '.wfx', '.wfx64', '.wdx', '.wdx64'))
        PackerSektionen  = (New-BibliothekenMenge @('UPX0', 'UPX1', 'UPX2', '.themida', '.winlice', '.vmp0', '.vmp1', '.vmp2', '.enigma1', '.enigma2', '.aspack',
                                '.MPRESS1', '.MPRESS2', '.petite', '.nsp0', '.nsp1', '.nsp2', 'PEC2', 'PEC2TO', 'PECompact2'))
        TarnEndungen     = (New-BibliothekenMenge @('.txt', '.pdf', '.png', '.jpg', '.jpeg', '.gif', '.bmp', '.ico', '.doc', '.docx', '.xls', '.xlsx', '.ppt',
                                '.pptx', '.rtf', '.csv', '.mp3', '.mp4', '.wav', '.avi', '.mkv', '.zip', '.rar', '.7z', '.htm', '.html'))
        SkriptEndungen   = (New-BibliothekenMenge @('.js', '.mjs', '.cjs', '.ps1', '.psm1', '.cmd', '.bat', '.vbs'))
        NuGetSkripte     = (New-BibliothekenMenge @('install.ps1', 'init.ps1', 'uninstall.ps1'))
        BuildOrdner      = (New-BibliothekenMenge @('build', 'buildTransitive', 'buildMultiTargeting', 'buildCrossTargeting'))
        BuildEndungen    = (New-BibliothekenMenge @('.props', '.targets'))
        ZwischenEndungen = (New-BibliothekenMenge @('.obj', '.pdb', '.ilk', '.tlog', '.idb', '.ipch', '.cache'))
        Massenordner     = (New-BibliothekenMenge @('node_modules', 'packages', 'bin', 'obj', 'build', 'out', 'target', 'Debug', 'Release'))
        ApphostPdb       = (New-BibliothekenMenge @('apphost.pdb', 'singlefilehost.pdb'))
        ApphostExe       = (New-BibliothekenMenge @('apphost.exe', 'singlefilehost.exe'))
        ThreadStart      = (New-BibliothekenMenge @(('CreateRemote' + 'Thread'), ('CreateRemote' + 'ThreadEx'), ('NtCreate' + 'ThreadEx'), ('ZwCreate' + 'ThreadEx'),
                                ('QueueUser' + 'APC'), ('NtQueue' + 'ApcThread'), ('RtlCreate' + 'UserThread')))
        InjektionsImporte = [string[]]@(('Open' + 'Process'), ('VirtualAlloc' + 'Ex'), ('WriteProcess' + 'Memory'))
        GruppeVersteckt  = (New-BibliothekenMenge @('hidden', 'vbs-versteckt', 'conhost-headless'))
        GruppeKodiert    = (New-BibliothekenMenge @(('encoded' + 'command'), ('FromBase64' + 'String'), 'base64-dekodieren', 'pe-base64', 'pe-hex'))
        GruppeDownload   = (New-BibliothekenMenge @('download', 'webclient', 'webrequest', 'bits', 'certutil', 'pipe-shell', 'paste-dienst'))
        LaufRegex        = (New-BibliothekenRegex -Muster '(.)\1*' -MitGrossKlein -Zusatz ([System.Text.RegularExpressions.RegexOptions]::Singleline))
        VsErweiterung    = (New-BibliothekenRegex -Muster '\\microsoft\\visualstudio\\[^\\]+\\extensions\\')
        ExecRegex        = (New-BibliothekenRegex -Muster '<exec\b[^>]*?\bcommand\s*=\s*(?:"([^"]*)"|''([^'']*)'')')
        DownloadAufgabe  = (New-BibliothekenRegex -Muster ('<down' + 'loadfile\b'))
        InlineAufgabe    = (New-BibliothekenRegex -Muster ('<usingtask\b[^>]*?\btaskfactory\s*=\s*["''](?:roslyn)?code' + 'taskfactory["''][\s\S]*?(?:</usingtask\s*>|\z)'))
        InlineGefahr     = (New-BibliothekenRegex -Muster ('process\.' + 'start\b|process' + 'startinfo\b|new\s+process\s*\(|net\.web' + 'client\b|\bweb' + 'client\b|httpclient\b|web' + 'request\b|\.down' + 'load(?:string|file|data)|assembly\.' + 'load\s*\(\s*(?!["@])'))
        QuellenBereich   = (New-BibliothekenRegex -Muster '<packagesources\b[^>]*>([\s\S]*?)</packagesources\s*>')
        AddElement       = (New-BibliothekenRegex -Muster '<add\b[^>]*>')
        KeyAttribut      = (New-BibliothekenRegex -Muster '\bkey\s*=\s*(?:"([^"]*)"|''([^'']*)'')')
        ValueAttribut    = (New-BibliothekenRegex -Muster '\bvalue\s*=\s*(?:"([^"]*)"|''([^'']*)'')')
        KlartextPasswort = (New-BibliothekenRegex -Muster '<add\b[^>]*\bkey\s*=\s*["'']cleartextpassword["''][^>]*>')
        ElementVorher    = (New-BibliothekenRegex -Muster '<(?!add\b|/|!|\?)([a-z_][\w.\-]*)[^>]*>' -Zusatz ([System.Text.RegularExpressions.RegexOptions]::RightToLeft))
        ManifestElement  = (New-BibliothekenRegex -Muster '<(dependentassembly|file)\b([^>]*)>([\s\S]*?)</\1\s*>')
        CodebaseAttribut = (New-BibliothekenRegex -Muster '\b(?:codebase|name)\s*=\s*"([^"]*)"')
        SizeAttribut     = (New-BibliothekenRegex -Muster '\bsize\s*=\s*"(\d+)"')
        DigestMethode    = (New-BibliothekenRegex -Muster 'digestmethod\b[^>]*algorithm\s*=\s*"[^"]*#(sha256|sha1)"')
        DigestWert       = (New-BibliothekenRegex -Muster '<(?:[\w]+:)?digestvalue>\s*([a-z0-9+/=]+)\s*</')
        WdkTreiber       = (New-BibliothekenRegex -Muster '<drivertype>|windowskernelmodedriver|<drivertargetplatform>|windowsusermodedriver')
        TargetName       = (New-BibliothekenRegex -Muster '<targetname>[ \t\r\n]*([^<]*?[^< \t\r\n])[ \t\r\n]*</targetname>')
        DefenderBedrohung = (New-BibliothekenRegex -Muster '^[ \t]*(?:threat|bedrohung)[ \t]*:[ \t]*([^ \t].*?)[ \t]*$')
        DefenderDatei    = (New-BibliothekenRegex -Muster '^[ \t]*(?:file|datei|containerfile)[ \t]*:[ \t]*([^ \t].*?)[ \t]*$')
        Hex64            = (New-BibliothekenRegex -Muster '^[0-9a-f]{64}$')
    }
}

function Read-BibliothekenBereich {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [long]$Offset, [long]$Laenge)
    if ($Laenge -le 0 -or $Offset -lt 0 -or $Offset -ge $Strom.Length) { return ,(New-Object byte[] 0) }
    $n = [int][Math]::Min($Laenge, $Strom.Length - $Offset)
    $puffer = New-Object byte[] $n
    [void]$Strom.Seek($Offset, [System.IO.SeekOrigin]::Begin)
    $gesamt = 0
    while ($gesamt -lt $n) {
        $g = $Strom.Read($puffer, $gesamt, $n - $gesamt)
        if ($g -le 0) { break }
        $gesamt += $g
    }
    if ($gesamt -lt $n) { $kurz = New-Object byte[] $gesamt; [Array]::Copy($puffer, $kurz, $gesamt); return ,$kurz }
    return ,$puffer
}

function ConvertFrom-BibliothekenBytes {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $n = $Bytes.Length
    if ($n -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { return [System.Text.Encoding]::UTF8.GetString($Bytes, 3, $n - 3) }
    if ($n -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) { return [System.Text.Encoding]::Unicode.GetString($Bytes, 2, $n - 2) }
    if ($n -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) { return [System.Text.Encoding]::BigEndianUnicode.GetString($Bytes, 2, $n - 2) }
    return [System.Text.Encoding]::UTF8.GetString($Bytes)
}

function Read-BibliothekenText {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [long]$Max = $script:BibliothekenMaxTextBytes)
    return (ConvertFrom-BibliothekenBytes -Bytes (Read-BibliothekenBereich -Strom $Strom -Offset 0 -Laenge $Max))
}

function New-BibliothekenLeseStrom {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    return [System.IO.FileStream]::new($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read,
        ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete), 4096, [System.IO.FileOptions]::None)
}

function Get-BibliothekenKontextWert {
    param($Kontext, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Kontext) { return $null }
    if ($Kontext -is [System.Collections.IDictionary]) { if ($Kontext.Contains($Name)) { return $Kontext[$Name] }; return $null }
    $p = $Kontext.PSObject.Properties[$Name]
    if ($null -eq $p) { return $null }
    return $p.Value
}

function Get-BibliothekenKontextListe {
    param($Kontext, [Parameter(Mandatory = $true)][string]$Name)
    $liste = [System.Collections.Generic.List[string]]::new()
    $w = Get-BibliothekenKontextWert -Kontext $Kontext -Name $Name
    if ($null -eq $w) { return ,$liste }
    if ($w -is [string]) { $w = @($w) }
    foreach ($x in $w) {
        $t = [string]$x
        if ($t.Trim($script:WaechterAsciiLeerraum).Length -gt 0) { $liste.Add($t) }
    }
    return ,$liste
}

function Test-BibliothekenUnterPfad {
    param([Parameter(Mandatory = $true)][string]$Pfad, $Wurzeln)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    foreach ($w in $Wurzeln) {
        $ws = [string]$w
        if ([string]::IsNullOrEmpty($ws)) { continue }
        if ([string]::Equals($Pfad, $ws, $oic)) { return $true }
        $praefix = $ws
        if (-not $praefix.EndsWith('\', [System.StringComparison]::Ordinal)) { $praefix = $praefix + '\' }
        if ($Pfad.StartsWith($praefix, $oic)) { return $true }
    }
    return $false
}

function Get-BibliothekenLesarten {
    param([AllowNull()][AllowEmptyString()][string]$Text, [ValidateSet('Ja', 'Unklar')][string]$Ersetzen = 'Unklar')
    if ($null -eq $Text) { return [pscustomobject]@{ Texte = [string[]]@(); Rest = $false; Verschachtelt = $false } }
    $texte = [System.Collections.Generic.List[string]]::new()
    $e = Expand-WaechterUmgebung -Text $Text
    $einmal = [string]$e.Text
    if (-not $e.Geaendert -or [string]::Equals($Ersetzen, 'Unklar', [System.StringComparison]::Ordinal)) { $texte.Add($Text) }
    if ($e.Geaendert) { $texte.Add($einmal) }
    return [pscustomobject]@{ Texte = [string[]]$texte.ToArray(); Rest = ($einmal.IndexOf([char]'%') -ge 0); Verschachtelt = [bool]$e.Verschachtelt }
}

function Get-BibliothekenWurzelArt {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $z = Split-WaechterLokalPfad $Pfad
    if ($null -eq $z) { return 'Projekt' }
    $t = $z.Teile
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    for ($i = 0; $i -lt $t.Length - 1; $i++) {
        if ([string]::Equals($t[$i], '.nuget', $oic) -and [string]::Equals($t[$i + 1], 'packages', $oic)) { return 'Bibliothek' }
        if ([string]::Equals($t[$i], '.vscode', $oic) -and [string]::Equals($t[$i + 1], 'extensions', $oic)) { return 'Bibliothek' }
        if ($i -lt $t.Length - 3 -and [string]::Equals($t[$i], 'Microsoft', $oic) -and [string]::Equals($t[$i + 1], 'VisualStudio', $oic) -and
            [string]::Equals($t[$i + 3], 'Extensions', $oic)) { return 'Bibliothek' }
    }
    return 'Projekt'
}

function Get-BibliothekenUnterordner {
    param([Parameter(Mandatory = $true)][string]$Pfad, [string]$Muster = '*', [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise)
    $liste = [System.Collections.Generic.List[string]]::new()
    $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad
    if (-not $pr.Ok) {
        $Hinweise.Add('Ordner ' + (ConvertTo-WaechterAnzeigeText $Pfad) + ' uebersprungen: ' + [string]$pr.Grund)
        return ,$liste
    }
    if (-not $pr.Existiert) { return ,$liste }
    try {
        $di = [System.IO.DirectoryInfo]::new([string]$pr.Normiert)
        if (-not $di.Exists) { return ,$liste }
        $en = $di.EnumerateDirectories($Muster).GetEnumerator()
        try { while ($en.MoveNext()) { $liste.Add($en.Current.FullName) } } finally { $en.Dispose() }
    } catch {
        $Hinweise.Add('Ordner ' + $Pfad + ' konnte nicht gelesen werden, darin liegende Wurzeln fehlen: ' + [string](Get-WaechterInnererFehler $_.Exception).Message)
    }
    $liste.Sort([System.StringComparer]::OrdinalIgnoreCase)
    return ,$liste
}

function Get-BibliothekenProzessOrdner {
    param([Parameter(Mandatory = $true)][ValidateSet('LocalApplicationData', 'ApplicationData', 'MyDocuments')][string]$Art)
    return [Environment]::GetFolderPath([System.Environment+SpecialFolder]$Art)
}

function Get-BibliothekenBenutzerOrdner {
    param([Parameter(Mandatory = $true)][ValidateSet('LocalApplicationData', 'ApplicationData', 'MyDocuments')][string]$Art,
          [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise)
    $liste = [System.Collections.Generic.List[string]]::new()
    $ungueltig = [System.IO.Path]::GetInvalidPathChars()
    $name = 'Ordner je Benutzer ' + $Art
    $reg = ''; $grund = 'ist in der Registry nicht ermittelbar'
    try { $reg = [string](Get-WaechterBenutzerOrdner -Art $Art) }
    catch { $reg = ''; $grund = 'ist in der Registry nicht lesbar (' + [string](Get-WaechterInnererFehler $_.Exception).Message + ')' }
    if ($reg.Length -gt 0 -and $reg.IndexOfAny($ungueltig) -ge 0) {
        $grund = 'steht in der Registry mit Zeichen, die in Pfaden nicht erlaubt sind (' + (ConvertTo-WaechterAnzeigeText $reg) + ')'
        $reg = ''
    }
    $proz = ''
    try { $proz = [string](Get-BibliothekenProzessOrdner -Art $Art) } catch { $proz = '' }
    if ($proz.IndexOfAny($ungueltig) -ge 0) { $proz = '' }
    if ($reg.Length -gt 0) {
        $liste.Add($reg)
        if ($proz.Length -gt 0 -and -not [string]::Equals($reg.TrimEnd([char]'\'), $proz.TrimEnd([char]'\'), [System.StringComparison]::OrdinalIgnoreCase)) {
            $liste.Add($proz)
            $Hinweise.Add($name + ': Registry ' + (ConvertTo-WaechterAnzeigeText $reg) + ', Prozessumgebung (GetFolderPath) ' + (ConvertTo-WaechterAnzeigeText $proz) +
                ' - die Angaben weichen ab (z.B. umgebogenes %USERPROFILE%); beide Ordner werden durchsucht.')
        }
    } elseif ($proz.Length -gt 0) {
        $liste.Add($proz)
        $Hinweise.Add($name + ' ' + $grund + '; gesucht wird nur in ' + (ConvertTo-WaechterAnzeigeText $proz) + ' aus der Prozessumgebung (GetFolderPath).')
    } else {
        $Hinweise.Add($name + ' ' + $grund + ' und auch ueber GetFolderPath nicht; dort wird nicht gesucht.')
    }
    return ,$liste
}

function Get-BibliothekenStandardWurzeln {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise)
    $liste = [System.Collections.Generic.List[string]]::new()
    $profil = [Environment]::GetFolderPath([System.Environment+SpecialFolder]::UserProfile)
    if (-not [string]::IsNullOrEmpty($profil)) { $liste.Add([System.IO.Path]::Combine($profil, 'source', 'repos')) }
    foreach ($dokumente in (Get-BibliothekenBenutzerOrdner -Art 'MyDocuments' -Hinweise $Hinweise)) {
        foreach ($d in (Get-BibliothekenUnterordner -Pfad $dokumente -Muster 'Visual Studio *' -Hinweise $Hinweise)) {
            $liste.Add([System.IO.Path]::Combine($d, 'Projects'))
        }
    }
    if (-not [string]::IsNullOrEmpty($profil)) { $liste.Add([System.IO.Path]::Combine($profil, '.nuget', 'packages')) }
    foreach ($lokal in (Get-BibliothekenBenutzerOrdner -Art 'LocalApplicationData' -Hinweise $Hinweise)) {
        $vs = [System.IO.Path]::Combine($lokal, 'Microsoft', 'VisualStudio')
        foreach ($d in (Get-BibliothekenUnterordner -Pfad $vs -Muster '*' -Hinweise $Hinweise)) {
            $liste.Add([System.IO.Path]::Combine($d, 'Extensions'))
        }
    }
    if (-not [string]::IsNullOrEmpty($profil)) { $liste.Add([System.IO.Path]::Combine($profil, '.vscode', 'extensions')) }
    return ,$liste
}

function Resolve-BibliothekenWurzeln {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()]$Kandidaten, [System.Collections.Generic.List[string]]$Hinweise)
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $eintraege = [System.Collections.Generic.List[object]]::new()
    foreach ($p in $Kandidaten) {
        $text = [string]$p
        if ($text.Trim($script:WaechterAsciiLeerraum).Length -eq 0) { continue }
        $pr = Get-WaechterNetzwerkPruefung -Pfad $text
        if (-not $pr.Ok) { if ($null -ne $Hinweise) { $Hinweise.Add('KomplettScan-Wurzel ' + (ConvertTo-WaechterAnzeigeText $text) + ' uebersprungen: ' + [string]$pr.Grund) }; continue }
        if (-not $pr.Existiert) { continue }
        $n = [string]$pr.Normiert
        if ($n.Length -gt 3 -and $n.EndsWith('\', [System.StringComparison]::Ordinal)) { $n = $n.TrimEnd([char]'\') }
        if (-not [System.IO.Directory]::Exists($n)) { continue }
        if (-not $gesehen.Add($n)) { continue }
        $eintraege.Add([pscustomobject]@{ Pfad = $n; Art = (Get-BibliothekenWurzelArt -Pfad $n) })
    }
    $eintraege.Sort([System.Comparison[object]]{
        param($a, $b)
        $c = $a.Pfad.Length.CompareTo($b.Pfad.Length)
        if ($c -ne 0) { return $c }
        return [string]::CompareOrdinal($a.Pfad, $b.Pfad)
    })
    return ,$eintraege
}

function Get-WaechterKomplettScanWurzeln {
    [CmdletBinding()]
    param([string[]]$ProjektPfade)
    $hinweise = [System.Collections.Generic.List[string]]::new()
    $roh = [System.Collections.Generic.List[string]]::new()
    if ($null -ne $ProjektPfade) {
        foreach ($p in $ProjektPfade) {
            $t = Get-WaechterPfadRand -Text ([string]$p)
            if ($t.Length -gt 0) { $roh.Add($t) }
        }
    }
    if ($roh.Count -eq 0) {
        foreach ($p in (Get-BibliothekenStandardWurzeln -Hinweise $hinweise)) { $roh.Add($p) }
    }
    $eintraege = Resolve-BibliothekenWurzeln -Kandidaten $roh -Hinweise $hinweise
    $alle = [System.Collections.Generic.List[string]]::new()
    $projekt = [System.Collections.Generic.List[string]]::new()
    $bibliothek = [System.Collections.Generic.List[string]]::new()
    foreach ($e in $eintraege) {
        $schonDrin = Test-BibliothekenUnterPfad -Pfad $e.Pfad -Wurzeln $alle
        if ([string]::Equals([string]$e.Art, 'Projekt', [System.StringComparison]::Ordinal)) {
            if (-not (Test-BibliothekenUnterPfad -Pfad $e.Pfad -Wurzeln $projekt)) { $projekt.Add($e.Pfad) }
        } elseif (-not $schonDrin) { $bibliothek.Add($e.Pfad) }
        if (-not $schonDrin) { $alle.Add($e.Pfad) }
    }
    $script:BibliothekenWurzelHinweise.Clear()
    foreach ($h in $hinweise) { $script:BibliothekenWurzelHinweise.Add($h) }
    return [pscustomobject]@{
        Projektwurzeln     = [string[]]$projekt.ToArray()
        Bibliothekswurzeln = [string[]]$bibliothek.ToArray()
        Alle               = [string[]]$alle.ToArray()
        Hinweise           = [string[]]$hinweise.ToArray()
    }
}

function Get-BibliothekenPeKopf {
    param([Parameter(Mandatory = $true)][byte[]]$Kopf, [int]$KopfLaenge, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    if ($KopfLaenge -lt 64 -or $Kopf[0] -ne 0x4D -or $Kopf[1] -ne 0x5A) { return $null }
    $lfanew = [long][BitConverter]::ToInt32($Kopf, 60)
    if ($lfanew -lt 4 -or ($lfanew + 24) -gt $script:BibliothekenMaxPeKopf -or ($lfanew + 24) -gt $Strom.Length) { return $null }
    $b = $Kopf; $bl = $KopfLaenge
    if (($lfanew + 24) -gt $bl) {
        $b = Read-BibliothekenBereich -Strom $Strom -Offset 0 -Laenge ([Math]::Min([long]$script:BibliothekenMaxPeKopf, $lfanew + 1024))
        $bl = $b.Length
        if (($lfanew + 24) -gt $bl) { return $null }
    }
    $i = [int]$lfanew
    if ($b[$i] -ne 0x50 -or $b[$i + 1] -ne 0x45 -or $b[$i + 2] -ne 0 -or $b[$i + 3] -ne 0) { return $null }
    $fh = $i + 4
    $maschine = [int][BitConverter]::ToUInt16($b, $fh)
    $anzahl = [Math]::Min([int][BitConverter]::ToUInt16($b, $fh + 2), 96)
    $optGroesse = [int][BitConverter]::ToUInt16($b, $fh + 16)
    $merkmale = [int][BitConverter]::ToUInt16($b, $fh + 18)
    $opt = $fh + 20
    $sekStart = $opt + $optGroesse
    $noetig = $sekStart + 40 * $anzahl
    $unvollstaendig = $false
    if ($noetig -gt $bl) {
        if ($noetig -le $script:BibliothekenMaxPeKopf) { $b = Read-BibliothekenBereich -Strom $Strom -Offset 0 -Laenge $noetig; $bl = $b.Length }
        if ($noetig -gt $bl) { $unvollstaendig = $true }
    }
    $pe = [pscustomobject]@{ IstPE = $true; Maschine = $maschine; Ist64 = $false; IstDll = (($merkmale -band 0x2000) -ne 0); IstNet = $false
        Dateityp = 'PE32'; Sektionen = ([System.Collections.Generic.List[object]]::new()); ImportRva = [long]0; ImportGroesse = [long]0
        DebugRva = [long]0; DebugGroesse = [long]0; KopfGroesse = [long]0; Unvollstaendig = $unvollstaendig }
    if ($optGroesse -ge 2 -and ($opt + 2) -le $bl) {
        $magic = [int][BitConverter]::ToUInt16($b, $opt)
        $verz = -1; $anzVerz = [long]0
        if ($magic -eq 0x20b) {
            $pe.Ist64 = $true; $pe.Dateityp = 'PE32+'
            if ($optGroesse -ge 112 -and ($opt + 112) -le $bl) { $anzVerz = [long][BitConverter]::ToUInt32($b, $opt + 108); $verz = $opt + 112 }
        } elseif ($magic -eq 0x10b) {
            if ($optGroesse -ge 96 -and ($opt + 96) -le $bl) { $anzVerz = [long][BitConverter]::ToUInt32($b, $opt + 92); $verz = $opt + 96 }
        }
        if ($optGroesse -ge 64 -and ($opt + 64) -le $bl) { $pe.KopfGroesse = [long][BitConverter]::ToUInt32($b, $opt + 60) }
        if ($verz -ge 0) {
            $anz = [int][Math]::Min($anzVerz, [long]16)
            $anz = [Math]::Min($anz, [int][Math]::Floor(($opt + $optGroesse - $verz) / 8))
            for ($d = 0; $d -lt $anz; $d++) {
                $p = $verz + 8 * $d
                if (($p + 8) -gt $bl) { break }
                $rva = [long][BitConverter]::ToUInt32($b, $p); $gr = [long][BitConverter]::ToUInt32($b, $p + 4)
                if ($d -eq 1) { $pe.ImportRva = $rva; $pe.ImportGroesse = $gr }
                elseif ($d -eq 6) { $pe.DebugRva = $rva; $pe.DebugGroesse = $gr }
                elseif ($d -eq 14 -and $rva -ne 0 -and $gr -ne 0) { $pe.IstNet = $true; $pe.Dateityp = '.NET' }
            }
        }
    }
    for ($s = 0; $s -lt $anzahl; $s++) {
        $p = $sekStart + 40 * $s
        if (($p + 40) -gt $bl) { break }
        $pe.Sektionen.Add([pscustomobject]@{ Name = [System.Text.Encoding]::ASCII.GetString($b, $p, 8).TrimEnd([char]0)
            VGroesse = [long][BitConverter]::ToUInt32($b, $p + 8); VAdresse = [long][BitConverter]::ToUInt32($b, $p + 12)
            RohGroesse = [long][BitConverter]::ToUInt32($b, $p + 16); RohOffset = [long][BitConverter]::ToUInt32($b, $p + 20)
            Merkmale = [long][BitConverter]::ToUInt32($b, $p + 36) })
    }
    return $pe
}

function New-BibliothekenRvaLeser {
    param([Parameter(Mandatory = $true)]$Pe, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    return [pscustomobject]@{ Pe = $Pe; Strom = $Strom; Puffer = ([System.Collections.Generic.Dictionary[int, byte[]]]::new()) }
}

function Get-BibliothekenRvaStelle {
    param([Parameter(Mandatory = $true)]$Leser, [long]$Rva)
    $pe = $Leser.Pe
    for ($i = 0; $i -lt $pe.Sektionen.Count; $i++) {
        $s = $pe.Sektionen[$i]
        $umfang = [Math]::Max($s.VGroesse, $s.RohGroesse)
        if ($Rva -lt $s.VAdresse -or $Rva -ge ($s.VAdresse + $umfang)) { continue }
        $delta = $Rva - $s.VAdresse
        if ($delta -ge $s.RohGroesse) { return $null }
        $puffer = $null
        if (-not $Leser.Puffer.TryGetValue($i, [ref]$puffer)) {
            $puffer = Read-BibliothekenBereich -Strom $Leser.Strom -Offset $s.RohOffset -Laenge ([Math]::Min($s.RohGroesse, [long]16MB))
            $Leser.Puffer[$i] = $puffer
        }
        if ($delta -ge $puffer.Length) { return $null }
        return [pscustomobject]@{ Puffer = $puffer; Index = [int]$delta }
    }
    return $null
}

function Get-BibliothekenRvaText {
    param([Parameter(Mandatory = $true)]$Leser, [long]$Rva, [int]$Max = 256)
    $st = Get-BibliothekenRvaStelle -Leser $Leser -Rva $Rva
    if ($null -eq $st) { return $null }
    $n = [Math]::Min($Max, $st.Puffer.Length - $st.Index)
    if ($n -le 0) { return $null }
    $ende = [Array]::IndexOf($st.Puffer, [byte]0, $st.Index, $n)
    if ($ende -lt 0) { $ende = $st.Index + $n }
    return [System.Text.Encoding]::ASCII.GetString($st.Puffer, $st.Index, $ende - $st.Index)
}

function Get-BibliothekenImportNamen {
    param([Parameter(Mandatory = $true)]$Pe, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    $namen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ($Pe.ImportRva -le 0) { return ,$namen }
    $leser = New-BibliothekenRvaLeser -Pe $Pe -Strom $Strom
    $breite = 4; if ($Pe.Ist64) { $breite = 8 }
    $gesamt = 0
    for ($d = 0; $d -lt 1024; $d++) {
        $st = Get-BibliothekenRvaStelle -Leser $leser -Rva ($Pe.ImportRva + 20 * $d)
        if ($null -eq $st -or ($st.Index + 20) -gt $st.Puffer.Length) { break }
        $oft = [long][BitConverter]::ToUInt32($st.Puffer, $st.Index)
        $nameRva = [long][BitConverter]::ToUInt32($st.Puffer, $st.Index + 12)
        $ft = [long][BitConverter]::ToUInt32($st.Puffer, $st.Index + 16)
        if ($oft -eq 0 -and $nameRva -eq 0 -and $ft -eq 0) { break }
        $thunk = $oft; if ($thunk -eq 0) { $thunk = $ft }
        if ($thunk -eq 0) { continue }
        $tst = Get-BibliothekenRvaStelle -Leser $leser -Rva $thunk
        if ($null -eq $tst) { continue }
        $puf = $tst.Puffer; $pos = $tst.Index
        while (($pos + $breite) -le $puf.Length -and $gesamt -lt $script:BibliothekenMaxImporte) {
            $hinweisRva = [long]0; $ordinal = $false
            if ($breite -eq 8) {
                $v = [BitConverter]::ToInt64($puf, $pos)
                if ($v -eq 0) { break }
                if ($v -lt 0) { $ordinal = $true } else { $hinweisRva = $v -band 0x7FFFFFFF }
            } else {
                $v = [long][BitConverter]::ToUInt32($puf, $pos)
                if ($v -eq 0) { break }
                if (($v -band 2147483648) -ne 0) { $ordinal = $true } else { $hinweisRva = $v }
            }
            $pos += $breite; $gesamt++
            if ($ordinal) { continue }
            $n = Get-BibliothekenRvaText -Leser $leser -Rva ($hinweisRva + 2) -Max 256
            if (-not [string]::IsNullOrEmpty($n)) { [void]$namen.Add($n) }
        }
    }
    return ,$namen
}

function Get-BibliothekenPdbPfad {
    param([Parameter(Mandatory = $true)]$Pe, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    if ($Pe.DebugRva -le 0 -or $Pe.DebugGroesse -lt 28) { return $null }
    $leser = New-BibliothekenRvaLeser -Pe $Pe -Strom $Strom
    $st = Get-BibliothekenRvaStelle -Leser $leser -Rva $Pe.DebugRva
    if ($null -eq $st) { return $null }
    $anzahl = [int][Math]::Min([long]16, [long][Math]::Floor($Pe.DebugGroesse / 28))
    for ($i = 0; $i -lt $anzahl; $i++) {
        $p = $st.Index + 28 * $i
        if (($p + 28) -gt $st.Puffer.Length) { break }
        if ([BitConverter]::ToUInt32($st.Puffer, $p + 12) -ne 2) { continue }
        $groesse = [long][BitConverter]::ToUInt32($st.Puffer, $p + 16)
        $roh = [long][BitConverter]::ToUInt32($st.Puffer, $p + 24)
        if ($groesse -lt 25 -or $roh -le 0) { continue }
        $daten = Read-BibliothekenBereich -Strom $Strom -Offset $roh -Laenge ([Math]::Min($groesse, [long]2048))
        if ($daten.Length -lt 25 -or $daten[0] -ne 0x52 -or $daten[1] -ne 0x53 -or $daten[2] -ne 0x44 -or $daten[3] -ne 0x53) { continue }
        $ende = [Array]::IndexOf($daten, [byte]0, 24)
        if ($ende -lt 0) { $ende = $daten.Length }
        return [System.Text.Encoding]::UTF8.GetString($daten, 24, $ende - 24)
    }
    return $null
}

function Get-BibliothekenEntropie {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Daten)
    $n = $Daten.Length
    if ($n -lt 256) { return 0.0 }
    $k = New-Object byte[] $n
    [Array]::Copy($Daten, $k, $n)
    [Array]::Sort($k)
    $t = $script:BibliothekenLatin1.GetString($k)
    $e = 0.0; $gesamt = [double]$n
    foreach ($mt in $script:BibliothekenMuster.LaufRegex.Matches($t)) { $p = $mt.Length / $gesamt; $e -= $p * [Math]::Log($p, 2) }
    return $e
}

function Get-BibliothekenAusschnitt {
    param([AllowNull()][string]$Text, [int]$Max = 80)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $t = $Text; if ($t.Length -gt $Max) { $t = $t.Substring(0, $Max) + '...' }
    $z = $t.ToCharArray()
    for ($i = 0; $i -lt $z.Length; $i++) { $c = [int]$z[$i]; if ($c -lt 32 -or $c -gt 126) { $z[$i] = [char]'.' } }
    return [string]::new($z)
}

function Find-BibliothekenMerkmaleImText {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)]$Ergebnis)
    foreach ($anker in $script:BibliothekenMuster.Anker) {
        $at = $anker.Text
        $pos = $Text.IndexOf($at, [System.StringComparison]::Ordinal)
        $runden = 0
        while ($pos -ge 0 -and $runden -lt 64) {
            $runden++
            if ($null -ne $anker.Flagge) { [void]$Ergebnis.Flaggen.Add($anker.Flagge); break }
            $von = [Math]::Max(0, $pos - 300)
            $bis = [Math]::Min($Text.Length, $pos + $at.Length + 400)
            $fenster = $Text.Substring($von, $bis - $von)
            $offen = $false
            foreach ($i in $anker.Indikatoren) {
                if ($Ergebnis.Namen.Contains($i.Name)) { continue }
                $offen = $true
                $mt = $i.Regex.Match($fenster)
                if ($mt.Success) {
                    [void]$Ergebnis.Namen.Add($i.Name)
                    $Ergebnis.Treffer.Add([pscustomobject]@{ Name = $i.Name; Punkte = $i.Punkte; Stark = $i.Stark; Text = $i.Text; Ausschnitt = (Get-BibliothekenAusschnitt $mt.Value) })
                }
            }
            if (-not $offen) { break }
            $pos = $Text.IndexOf($at, $pos + $at.Length, [System.StringComparison]::Ordinal)
        }
    }
}

function Find-BibliothekenZeichenketten {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [Parameter(Mandatory = $true)]$Lauf, [long]$Start = 0, [long]$Laenge = -1,
          [long]$ProbeOffset = -1, [int]$ProbeLaenge = 0, $Ergebnis = $null)
    $erg = $Ergebnis
    if ($null -eq $erg) {
        $erg = [pscustomobject]@{ Namen = ([System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal))
            Treffer = ([System.Collections.Generic.List[object]]::new()); Flaggen = ([System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal))
            Probe = $null; Bytes = [long]0 }
    }
    $ende = $Strom.Length
    if ($Laenge -ge 0) { $ende = [Math]::Min($ende, $Start + $Laenge) }
    $ende = [Math]::Min($ende, $Start + [long]$script:BibliothekenMaxScanBytes)
    $puffer = $Lauf.Block
    $ueberlappung = $script:BibliothekenUeberlappung
    $rest = ''
    $pos = $Start
    [void]$Strom.Seek($pos, [System.IO.SeekOrigin]::Begin)
    while ($pos -lt $ende) {
        $soll = [int][Math]::Min([long]$puffer.Length, $ende - $pos)
        $n = 0
        while ($n -lt $soll) { $g = $Strom.Read($puffer, $n, $soll - $n); if ($g -le 0) { break }; $n += $g }
        if ($n -le 0) { break }
        if ($ProbeOffset -ge 0 -and $null -eq $erg.Probe -and $ProbeOffset -ge $pos -and ($ProbeOffset + $ProbeLaenge) -le ($pos + $n)) {
            $probe = New-Object byte[] $ProbeLaenge
            [Array]::Copy($puffer, [int]($ProbeOffset - $pos), $probe, 0, $ProbeLaenge)
            $erg.Probe = $probe
        }
        $text = $script:BibliothekenLatin1.GetString($puffer, 0, $n).Replace($script:BibliothekenNul, '').ToLowerInvariant()
        Find-BibliothekenMerkmaleImText -Text ($rest + $text) -Ergebnis $erg
        if ($text.Length -gt $ueberlappung) { $rest = $text.Substring($text.Length - $ueberlappung) } else { $rest = $text }
        $pos += $n
        $erg.Bytes += $n
        if ($n -lt $soll) { break }
    }
    $Lauf.Statistik.Bytes += $erg.Bytes
    return $erg
}

function Get-BibliothekenBewertung {
    param([Parameter(Mandatory = $true)]$Zeichen)
    $punkte = 0; $stark = $false
    $ind = [System.Collections.Generic.List[string]]::new(); $texte = [System.Collections.Generic.List[string]]::new()
    $monitor = $Zeichen.Namen.Contains('silentprocessexit-monitor')
    foreach ($t in $Zeichen.Treffer) {
        if ($monitor -and [string]::Equals($t.Name, 'silentprocessexit', [System.StringComparison]::Ordinal)) { continue }
        $punkte += $t.Punkte
        if ($t.Stark) { $stark = $true }
        $ind.Add($t.Name)
        $texte.Add($t.Text + ' ("' + $t.Ausschnitt + '")')
    }
    $melden = ($stark -or ($ind.Count -ge 2 -and $punkte -ge 25))
    $schwere = Get-WaechterSchwereAusPunkten $punkte
    if ($melden -and (Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Mittel')) { $schwere = 'Mittel' }
    return [pscustomobject]@{ Melden = $melden; Punkte = $punkte; Stark = $stark; Schwere = $schwere
        Indikatoren = [string[]]$ind.ToArray(); Texte = [string[]]$texte.ToArray() }
}

function Get-BibliothekenTitel {
    param([Parameter(Mandatory = $true)][string]$Kategorie, [string]$Name)
    $tabelle = @(
        @('Bekannter-Schadcode-Hash', 'Bekannte Schadsoftware'),
        @('Getarnte-Programmdatei', 'Programmdatei mit falscher Endung'),
        @('Lib-Archiv-mit-Programm', 'Bibliotheksarchiv enthaelt ein ganzes Programm'),
        @('Injektions-Importe', 'Programmdatei kann Code in andere Programme einschleusen'),
        @('Verdaechtige-Zeichenketten', 'Verdaechtige Befehle in Programmdatei'),
        @('Gepackte-Bibliothek', 'Gepackte oder verschluesselte Programmdatei'),
        @('Vorkompilierte-Binaerdatei', 'Fertige Programmdatei ohne Herkunftsnachweis'),
        @('NuGet-Skript', 'NuGet-Paket bringt ein Skript mit'),
        @('NuGet-Build-Befehl', 'NuGet-Paket fuehrt beim Bauen verdaechtige Befehle aus'),
        @('NuGet-Quelle', 'Unsichere NuGet-Paketquelle'),
        @('Erweiterung-Skript', 'Verdaechtiges Skript in Erweiterung oder Paket'),
        @('Netzwerk-Link', 'Link zeigt ins Netzwerk'),
        @('Mehrdeutiger-Name', 'Datei oder Ordner mit mehrdeutigem Namen (nicht geprueft)'),
        @('Defender-Treffer', 'Windows Defender meldet eine Bedrohung'),
        @('Python-Pfaddatei', 'Python fuehrt beim Start Code aus')
    )
    $t = 'Auffaellige Datei'
    foreach ($z in $tabelle) { if ([string]::Equals($z[0], $Kategorie, [System.StringComparison]::Ordinal)) { $t = $z[1]; break } }
    if ([string]::IsNullOrEmpty($Name)) { return $t }
    return ($t + ': ' + $Name)
}

function Get-BibliothekenEmpfehlung {
    param([string]$Kategorie, [string]$Schwere)
    $o = [System.StringComparison]::Ordinal
    if ([string]::Equals($Kategorie, 'NuGet-Quelle', $o)) {
        return 'Die Paketquelle in dieser nuget.config auf die https-Adresse des Anbieters umstellen oder den Eintrag entfernen. Passwoerter nicht im Klartext speichern, sondern ueber die Anmeldung von Visual Studio oder einen Anmeldeinformations-Anbieter fuer NuGet.'
    }
    if ([string]::Equals($Kategorie, 'Netzwerk-Link', $o)) {
        return 'Pruefen Sie, wer diesen Link angelegt hat und ob Sie ihn brauchen. Wenn nicht, nur den Link selbst im Explorer loeschen (nicht den Inhalt des Ziels). Bis dahin den Link nicht oeffnen.'
    }
    if ([string]::Equals($Kategorie, 'Mehrdeutiger-Name', $o)) {
        return 'Pruef, woher dieser Eintrag stammt (Paket, Erweiterung, Download). Kennst du ihn nicht, entferne das Paket bzw. die Erweiterung und bezieh sie nur aus der offiziellen Quelle neu; bau oder starte das Projekt bis dahin nicht. Scanne danach erneut.'
    }
    $rang = Get-WaechterSchwereRang $Schwere
    if ([string]::Equals($Kategorie, 'Python-Pfaddatei', $o)) {
        if ($rang -le (Get-WaechterSchwereRang 'Niedrig')) {
            return 'Pruef, zu welchem Python-Paket diese Datei gehoert (Name, Ordner, Aenderungsdatum). Kennst du das Paket und brauchst du es, ist nichts zu tun. Sonst verschieb die Datei in die Quarantaene (Aktion ausfuehren) und installier das Paket nur aus der offiziellen Quelle neu. Scanne danach erneut.'
        }
        return 'Starte Python aus dieser Installation bzw. Umgebung vorerst nicht, auch keine Programme, die sie nutzen. Verschieb die Datei in die Quarantaene (Aktion ausfuehren). Kennst du das Paket nicht, entferne es oder leg die Umgebung neu an und installier Pakete nur aus der offiziellen Quelle. Scanne danach erneut.'
    }
    if ($rang -le 0) {
        return 'Nur zur Information, keine Aktion noetig. Kennen Sie die Datei nicht, fuehren Sie sie nicht aus und beziehen Sie das Paket, die Erweiterung oder das SDK, aus dem sie stammt, nur aus der offiziellen Quelle neu.'
    }
    if ([string]::Equals($Kategorie, 'NuGet-Skript', $o) -or [string]::Equals($Kategorie, 'NuGet-Build-Befehl', $o)) {
        return 'Dieses Paket nicht mehr verwenden: die Projektmappe vorerst nicht oeffnen und nicht bauen, die Datei in Quarantaene verschieben (Aktion ausfuehren), das Paket aus dem Projekt entfernen und nur aus der offiziellen Quelle neu beziehen. Danach erneut scannen.'
    }
    if ([string]::Equals($Kategorie, 'Erweiterung-Skript', $o)) {
        return 'Die Erweiterung bzw. das Paket deinstallieren, die Datei in Quarantaene verschieben (Aktion ausfuehren) und erneut scannen. Erweiterungen nur aus dem offiziellen Marketplace installieren.'
    }
    if ([string]::Equals($Kategorie, 'Defender-Treffer', $o)) {
        return 'Datei in Quarantaene verschieben (Aktion ausfuehren) oder in Windows-Sicherheit behandeln lassen. Danach erneut scannen.'
    }
    if ($rang -le 2) {
        return 'Pruefen: Kennen Sie diese Datei und wissen Sie, woher sie stammt? Wenn nicht, in Quarantaene verschieben (Aktion ausfuehren) und erneut scannen.'
    }
    return 'Datei in Quarantaene verschieben (Aktion ausfuehren). Stammt sie aus einem Paket, einer Erweiterung oder einem Download, diese Quelle entfernen und nur aus der offiziellen Quelle neu beziehen. Danach erneut scannen.'
}

function New-BibliothekenBefund {
    param([Parameter(Mandatory = $true)][string]$Kategorie, [Parameter(Mandatory = $true)][string]$Schwere, [Parameter(Mandatory = $true)][string]$Titel,
          [Parameter(Mandatory = $true)][string]$Beschreibung, [Parameter(Mandatory = $true)][string]$Ort, [string]$Wert, [string]$Name,
          [string[]]$Indikatoren, [int]$Punkte = 0, [string]$Sha256, [string]$Signatur, [string]$Signierer, [string]$Dateityp,
          [bool]$AktionDatei = $true, [string]$Sammeln, [bool]$Immer = $false, [string]$Empfehlung, [hashtable]$Daten, [string]$Schluessel)
    if ([string]::IsNullOrEmpty($Empfehlung)) { $Empfehlung = Get-BibliothekenEmpfehlung -Kategorie $Kategorie -Schwere $Schwere }
    if ($null -eq $Indikatoren) { $Indikatoren = [string[]]@() }
    if ($null -eq $Daten) { $Daten = @{} }
    if ([string]::IsNullOrEmpty($Schluessel)) { $Schluessel = $Ort }
    return [pscustomobject]@{ Kategorie = $Kategorie; Schwere = $Schwere; Titel = $Titel; Beschreibung = $Beschreibung; Ort = $Ort; Wert = $Wert
        Name = $Name; Indikatoren = [string[]]$Indikatoren; Punkte = $Punkte; Sha256 = $Sha256; Signatur = $Signatur; Signierer = $Signierer
        Dateityp = $Dateityp; AktionDatei = $AktionDatei; Sammeln = $Sammeln; Immer = $Immer; Empfehlung = $Empfehlung; Daten = $Daten
        Schluessel = $Schluessel }
}

function Add-BibliothekenRegel {
    param([Parameter(Mandatory = $true)]$Liste, [string]$Kategorie, [string]$Schwere, [string]$Text, [string[]]$Indikatoren,
          [bool]$Abschwaechbar, [int]$Rang, [int]$Punkte = 0)
    $Liste.Add([pscustomobject]@{ Kategorie = $Kategorie; Schwere = $Schwere; Text = $Text; Indikatoren = [string[]]$Indikatoren
        Abschwaechbar = $Abschwaechbar; Rang = $Rang; Punkte = $Punkte; Titel = $null; Empfehlung = $null })
}

function Get-BibliothekenSha256 {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [Parameter(Mandatory = $true)]$Lauf)
    if ($Strom.Length -gt $script:BibliothekenMaxHashBytes) { return $null }
    [void]$Strom.Seek(0, [System.IO.SeekOrigin]::Begin)
    $h = $Lauf.Sha.ComputeHash($Strom)
    $Lauf.Statistik.Hashes++
    return [System.BitConverter]::ToString($h).Replace('-', '').ToLowerInvariant()
}

function Get-BibliothekenBefundAusRegeln {
    param([Parameter(Mandatory = $true)]$Regeln, [Parameter(Mandatory = $true)]$Datei, [Parameter(Mandatory = $true)]$Lauf,
          [Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [string]$Dateityp, $Signatur, [string]$Signierer, [hashtable]$Daten)
    $haupt = $null
    foreach ($r in $Regeln) {
        if ($null -eq $haupt) { $haupt = $r; continue }
        $a = Get-WaechterSchwereRang $r.Schwere; $b = Get-WaechterSchwereRang $haupt.Schwere
        if ($a -gt $b -or ($a -eq $b -and $r.Rang -lt $haupt.Rang)) { $haupt = $r }
    }
    $ind = [System.Collections.Generic.List[string]]::new()
    $text = $haupt.Text; $punkte = $haupt.Punkte
    foreach ($r in $Regeln) {
        foreach ($i in $r.Indikatoren) { if (-not [string]::IsNullOrEmpty($i) -and -not $ind.Contains($i)) { $ind.Add($i) } }
        if (-not [object]::ReferenceEquals($r, $haupt)) { $text = $text + ' Ausserdem: ' + $r.Text; $punkte += $r.Punkte }
    }
    $sha = Get-BibliothekenSha256 -Strom $Strom -Lauf $Lauf
    $sammeln = $null
    if ((Get-WaechterSchwereRang $haupt.Schwere) -le 0) {
        if ([string]::Equals($haupt.Kategorie, 'Vorkompilierte-Binaerdatei', [System.StringComparison]::Ordinal) -and $Regeln.Count -eq 1) { $sammeln = 'Vorkompiliert' }
        else { $sammeln = 'Info' }
    }
    $sigFeld = $null; $sigText = 'nicht geprueft'
    if ($null -ne $Signatur) { $sigFeld = ConvertTo-WaechterSignaturFeld -Status ([string]$Signatur.Status); $sigText = [string]$Signatur.Status }
    $wert = $Dateityp + ', ' + $Datei.Length + ' Bytes, Signatur: ' + $sigText
    if (-not [string]::IsNullOrEmpty($Signierer)) { $wert = $wert + ' (' + $Signierer + ')' }
    if ($null -eq $Daten) { $Daten = @{} }
    $regelNamen = [System.Collections.Generic.List[string]]::new()
    foreach ($r in $Regeln) { $regelNamen.Add($r.Kategorie + ':' + $r.Schwere) }
    $Daten['Regeln'] = [string[]]$regelNamen.ToArray()
    $titel = Get-BibliothekenTitel -Kategorie $haupt.Kategorie -Name $Datei.Name
    if (-not [string]::IsNullOrEmpty([string]$haupt.Titel)) { $titel = [string]$haupt.Titel + ': ' + $Datei.Name }
    return (New-BibliothekenBefund -Kategorie $haupt.Kategorie -Schwere $haupt.Schwere -Titel $titel `
        -Beschreibung $text -Ort $Datei.FullName -Wert $wert -Name $Datei.Name -Indikatoren ([string[]]$ind.ToArray()) -Punkte $punkte -Sha256 $sha `
        -Signatur $sigFeld -Signierer $Signierer -Dateityp $Dateityp -AktionDatei $true -Sammeln $sammeln -Empfehlung ([string]$haupt.Empfehlung) -Daten $Daten)
}

function Test-BibliothekenEigenerBuild {
    param([Parameter(Mandatory = $true)]$Datei, [Parameter(Mandatory = $true)]$Pe, [AllowNull()][string]$Pdb, $Zeichen, [Parameter(Mandatory = $true)]$Lauf)
    if (([string]$Pdb).Trim($script:WaechterAsciiLeerraum).Length -gt 0) {
        $pdbText = $Pdb.Trim([char[]]@([char]32, [char]9)).Replace([char]'/', [char]'\')
        $z = Split-WaechterLokalPfad $pdbText
        if ($null -ne $z -and $Lauf.ProjektWurzeln.Count -gt 0 -and (Test-BibliothekenUnterPfad -Pfad $z.Pfad -Wurzeln $Lauf.ProjektWurzeln)) { return ('PDB-Pfad im Projekt: ' + $z.Pfad) }
        $pdbName = $pdbText.Substring($pdbText.LastIndexOf([char]'\') + 1)
        if ($script:BibliothekenMuster.ApphostPdb.Contains($pdbName)) {
            if ($script:BibliothekenMuster.ApphostExe.Contains($Datei.Name)) { return 'Programmstarter des .NET SDK' }
            $basis = [System.IO.Path]::GetFileNameWithoutExtension($Datei.Name)
            if ([System.IO.File]::Exists([System.IO.Path]::Combine($Datei.DirectoryName, $basis + '.dll'))) { return ('Programmstarter des .NET SDK fuer ' + $basis + '.dll') }
        }
    }
    if ($Pe.IstNet -and $null -ne $Zeichen -and $Zeichen.Flaggen.Contains(('referenceassembly' + 'attribute'))) { return 'Referenz-Assembly (.NET)' }
    return $null
}

function Get-BibliothekenCMakeStufe {
    param([Parameter(Mandatory = $true)]$Datei, [Parameter(Mandatory = $true)]$Lauf)
    if ($Datei.FullName.IndexOf('\CMakeFiles\', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { return $null }
    if ($null -eq $ExecutionContext.InvokeCommand.GetCommand('Get-ProjektCMakeEinstufung', [System.Management.Automation.CommandTypes]::Function)) { return $null }
    try { return (Get-ProjektCMakeEinstufung -Pfad $Datei.FullName -ErrorAction Stop) }
    catch { Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: CMake-Einstufung' -Fehler $_ -Pfad $Datei.FullName; return $null }
}

function Get-BibliothekenCMakeHindernis {
    param([Parameter(Mandatory = $true)]$Datei, $Signatur, [bool]$Referenziert, [bool]$Merkmale)
    $o = [System.StringComparison]::Ordinal
    if ($Referenziert) { return 'ein Build-Befehl oder Skript im Projekt verwendet die Datei' }
    $basis = $Datei.Name.Substring(0, $Datei.Name.Length - $Datei.Extension.Length)
    $innen = [System.IO.Path]::GetExtension($basis.TrimEnd([char[]]@([char]32, [char]9)))
    if (-not [string]::IsNullOrEmpty($innen) -and ($script:BibliothekenMuster.PeEndungen.Contains($innen) -or $script:BibliothekenMuster.TarnEndungen.Contains($innen))) { return 'doppelte Endung' }
    if ((([int]$Datei.Attributes) -band 0x2) -ne 0) { return 'die Datei ist versteckt' }
    if ($Merkmale) { return 'die Datei enthaelt ausserdem verdaechtige Befehle oder verschluesselten Code' }
    $status = ''; if ($null -ne $Signatur) { $status = [string]$Signatur.Status }
    if ([string]::Equals($status, 'Unsigniert', $o)) { return $null }
    if ([string]::Equals($status, 'Ungueltig', $o) -or [string]::Equals($status, 'NichtVertrauenswuerdig', $o)) {
        $s = [string]$Signatur.Signierer
        if (-not [string]::IsNullOrEmpty($s) -and [string]::Equals($s, [string]$Signatur.Aussteller, $o)) { return $null }
        return 'ungueltige Signatur'
    }
    if ([string]::Equals($status, 'Manipuliert', $o)) { return 'die Signatur passt nicht mehr zum Inhalt' }
    if ([string]::Equals($status, 'Gueltig', $o)) { return 'gueltig signiert (CMake-Testprogramme sind nie signiert)' }
    return ('Signatur nicht pruefbar (' + $status + ')')
}

function Get-BibliothekenManifeste {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)]$Lauf)
    $texte = $null
    if ($Lauf.ManifestCache.TryGetValue($Ordner, [ref]$texte)) { return ,$texte }
    $texte = [System.Collections.Generic.List[string]]::new()
    $sperre = [int]$script:WaechterNurOnlineMaske -bor 0x400
    $aktuell = $Ordner
    try {
        $en = ([System.IO.DirectoryInfo]::new($Ordner)).EnumerateFiles('*.manifest').GetEnumerator()
        try {
            while ($texte.Count -lt 20 -and $en.MoveNext()) {
                $mf = $en.Current
                if ((([int]$mf.Attributes) -band $sperre) -ne 0) { continue }
                $aktuell = $mf.FullName
                $s = New-BibliothekenLeseStrom -Pfad $mf.FullName
                try { $texte.Add((Read-BibliothekenText -Strom $s)) } finally { $s.Dispose() }
            }
        } finally { $en.Dispose() }
    } catch {
        Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: ClickOnce-Manifeste' -Fehler $_ -Pfad $aktuell
    }
    $Lauf.ManifestCache[$Ordner] = $texte
    return ,$texte
}

function Test-BibliothekenClickOnceBeleg {
    param([Parameter(Mandatory = $true)]$Datei, [Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [string]$Wurzel)
    $m = $script:BibliothekenMuster
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $ohne = $Datei.FullName.Substring(0, $Datei.FullName.Length - 7)
    $groesse = [string]$Datei.Length
    $pruef = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    $ordner = $Datei.Directory
    try {
        for ($ebene = 0; $ebene -lt 4 -and $null -ne $ordner; $ebene++) {
            $basis = $ordner.FullName.TrimEnd([char]'\') + '\'
            if ($ohne.StartsWith($basis, $oic)) {
                $relativ = $ohne.Substring($basis.Length)
                foreach ($text in (Get-BibliothekenManifeste -Ordner $ordner.FullName -Lauf $Lauf)) {
                    foreach ($el in $m.ManifestElement.Matches($text)) {
                        $attr = $el.Groups[2].Value
                        $cb = $m.CodebaseAttribut.Match($attr)
                        if (-not $cb.Success -or -not [string]::Equals($cb.Groups[1].Value.Replace([char]'/', [char]'\'), $relativ, $oic)) { continue }
                        $sz = $m.SizeAttribut.Match($attr)
                        if (-not $sz.Success -or -not [string]::Equals($sz.Groups[1].Value, $groesse, [System.StringComparison]::Ordinal)) { continue }
                        $alg = $m.DigestMethode.Match($el.Groups[3].Value)
                        $dv = $m.DigestWert.Match($el.Groups[3].Value)
                        if (-not $alg.Success -or -not $dv.Success) { continue }
                        $art = $alg.Groups[1].Value.ToLowerInvariant()
                        $wert = $null
                        if (-not $pruef.TryGetValue($art, [ref]$wert)) {
                            $h = $null
                            if ([string]::Equals($art, 'sha256', [System.StringComparison]::Ordinal)) { $h = [System.Security.Cryptography.SHA256]::Create() } else { $h = [System.Security.Cryptography.SHA1]::Create() }
                            try { [void]$Strom.Seek(0, [System.IO.SeekOrigin]::Begin); $wert = [Convert]::ToBase64String($h.ComputeHash($Strom)) } finally { $h.Dispose() }
                            $pruef[$art] = $wert
                        }
                        if ([string]::Equals($dv.Groups[1].Value, $wert, [System.StringComparison]::Ordinal)) { return $true }
                    }
                }
            }
            if (-not [string]::IsNullOrEmpty($Wurzel) -and [string]::Equals($ordner.FullName.TrimEnd([char]'\'), $Wurzel.TrimEnd([char]'\'), $oic)) { break }
            $ordner = $ordner.Parent
        }
    } catch {
        if (-not (Test-WaechterZeitlimitFehler $_)) { throw }
        Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: ClickOnce-Manifeste' -Fehler $_ -Pfad $Datei.FullName
        return $false
    }
    return $false
}

function Test-BibliothekenMappe {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)]$Lauf)
    $ja = $false
    if ($Lauf.MappenCache.TryGetValue($Ordner, [ref]$ja)) { return $ja }
    $ja = $false
    $sperre = [int]$script:WaechterNurOnlineMaske -bor 0x400
    try {
        $en = ([System.IO.DirectoryInfo]::new($Ordner)).EnumerateFiles('*.sln').GetEnumerator()
        try {
            while ($en.MoveNext()) {
                if ((([int]$en.Current.Attributes) -band $sperre) -eq 0 -and [string]::Equals($en.Current.Extension, '.sln', [System.StringComparison]::OrdinalIgnoreCase)) { $ja = $true; break }
            }
        } finally { $en.Dispose() }
    } catch {
        Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: Treiberprojekte' -Fehler $_ -Pfad $Ordner
        $ja = $false
    }
    $Lauf.MappenCache[$Ordner] = $ja
    return $ja
}

function Get-BibliothekenTreiberProjekte {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)]$Lauf, [string]$Wurzel)
    $liste = $null
    if ($Lauf.TreiberCache.TryGetValue($Ordner, [ref]$liste)) { return ,$liste }
    $liste = [System.Collections.Generic.List[object]]::new()
    $sperre = [int]$script:WaechterNurOnlineMaske -bor 0x400
    $orte = [System.Collections.Generic.List[System.IO.DirectoryInfo]]::new()
    $aktuell = $Ordner
    try {
        $di = [System.IO.DirectoryInfo]::new($Ordner)
        $orte.Add($di)
        $en = $di.EnumerateDirectories().GetEnumerator()
        try { while ($orte.Count -lt 200 -and $en.MoveNext()) { if ((([int]$en.Current.Attributes) -band $sperre) -eq 0) { $orte.Add($en.Current) } } } finally { $en.Dispose() }
        foreach ($o in $orte) {
            $aktuell = $o.FullName
            $ef = $o.EnumerateFiles('*.vcxproj').GetEnumerator()
            try {
                while ($ef.MoveNext()) {
                    $vf = $ef.Current
                    if ((([int]$vf.Attributes) -band $sperre) -ne 0 -or -not [string]::Equals($vf.Extension, '.vcxproj', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                    $aktuell = $vf.FullName
                    $s = New-BibliothekenLeseStrom -Pfad $vf.FullName
                    $text = $null
                    try { $text = Read-BibliothekenText -Strom $s } finally { $s.Dispose() }
                    if (-not $script:BibliothekenMuster.WdkTreiber.IsMatch($text)) { continue }
                    $ziel = [System.IO.Path]::GetFileNameWithoutExtension($vf.Name)
                    $tn = $script:BibliothekenMuster.TargetName.Match($text)
                    if ($tn.Success -and $tn.Groups[1].Value.IndexOf([char]'$') -lt 0) { $ziel = $tn.Groups[1].Value }
                    $mappe = $null
                    $eltern = $o.Parent
                    if ($null -ne $eltern -and -not [string]::IsNullOrEmpty($Wurzel) -and (Test-BibliothekenUnterPfad -Pfad $eltern.FullName -Wurzeln @($Wurzel)) -and
                        (Test-BibliothekenMappe -Ordner $eltern.FullName -Lauf $Lauf)) { $mappe = $eltern.FullName }
                    $liste.Add([pscustomobject]@{ Pfad = $vf.FullName; Ziel = $ziel; Ordner = $o.FullName; Mappe = $mappe })
                }
            } finally { $ef.Dispose() }
        }
    } catch {
        Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: Treiberprojekte' -Fehler $_ -Pfad $aktuell
    }
    $Lauf.TreiberCache[$Ordner] = $liste
    return ,$liste
}

function Test-BibliothekenWdkBeleg {
    param([Parameter(Mandatory = $true)]$Datei, $Signatur, [Parameter(Mandatory = $true)]$Lauf, [string]$Wurzel)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    if (-not [string]::Equals($Datei.Extension, '.sys', $oic) -or $null -eq $Signatur) { return $false }
    $cn = [string]$Signatur.SigniererCN
    if ([string]::IsNullOrEmpty($cn) -or -not $cn.StartsWith('WDKTestCert ', [System.StringComparison]::Ordinal)) { return $false }
    $ziel = [System.IO.Path]::GetFileNameWithoutExtension($Datei.Name)
    $ordner = $Datei.Directory
    for ($ebene = 0; $ebene -lt 8 -and $null -ne $ordner; $ebene++) {
        foreach ($p in (Get-BibliothekenTreiberProjekte -Ordner $ordner.FullName -Lauf $Lauf -Wurzel $Wurzel)) {
            if (-not [string]::Equals($p.Ziel, $ziel, $oic)) { continue }
            if (Test-BibliothekenUnterPfad -Pfad $Datei.FullName -Wurzeln @($p.Ordner)) { return $true }
            if ($null -ne $p.Mappe -and (Test-BibliothekenUnterPfad -Pfad $Datei.FullName -Wurzeln @($p.Mappe))) { return $true }
        }
        if (-not [string]::IsNullOrEmpty($Wurzel) -and [string]::Equals($ordner.FullName.TrimEnd([char]'\'), $Wurzel.TrimEnd([char]'\'), $oic)) { break }
        $ordner = $ordner.Parent
    }
    return $false
}

function Get-BibliothekenPeBefund {
    param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom,
          [Parameter(Mandatory = $true)]$Pe)
    $f = $Eintrag.Datei; $m = $script:BibliothekenMuster
    $o = [System.StringComparison]::Ordinal; $oic = [System.StringComparison]::OrdinalIgnoreCase
    $projekt = (($Eintrag.Zone -band 32) -ne 0)
    $regeln = [System.Collections.Generic.List[object]]::new()
    $code = $null
    foreach ($s in $Pe.Sektionen) {
        if ((($s.Merkmale -band 0x20) -ne 0 -or ($s.Merkmale -band 0x20000000) -ne 0) -and $s.RohGroesse -gt 0) {
            if ($null -eq $code -or $s.RohGroesse -gt $code.RohGroesse) { $code = $s }
        }
    }
    $probeOffset = [long]-1; $probeLaenge = 0
    if ($null -ne $code -and $code.RohGroesse -ge 4096 -and ($code.RohOffset + $code.RohGroesse) -le $Strom.Length) {
        $probeLaenge = [int][Math]::Min([long]$script:BibliothekenEntropieProbe, $code.RohGroesse)
        $probeOffset = $code.RohOffset + [long][Math]::Floor(($code.RohGroesse - $probeLaenge) / 2)
    }
    $z = Find-BibliothekenZeichenketten -Strom $Strom -Lauf $Lauf -ProbeOffset $probeOffset -ProbeLaenge $probeLaenge
    $entropie = 0.0
    if ($probeOffset -ge 0) {
        $probe = $z.Probe
        if ($null -eq $probe) { $probe = Read-BibliothekenBereich -Strom $Strom -Offset $probeOffset -Laenge $probeLaenge }
        $entropie = Get-BibliothekenEntropie -Daten $probe
    }
    $hochEntropie = ($entropie -gt $script:BibliothekenEntropieGrenze)
    $bew = Get-BibliothekenBewertung -Zeichen $z
    $referenziert = ($null -ne $Lauf.Referenzen -and $Lauf.Referenzen.Contains($f.Name))

    $endung = $f.Extension
    $clickOnce = $false
    if ([string]::Equals($endung, '.deploy', $oic) -and $f.Name.Length -gt 7) {
        $innen = [System.IO.Path]::GetExtension($f.Name.Substring(0, $f.Name.Length - 7))
        if ($m.PeEndungen.Contains($innen) -and (Test-BibliothekenClickOnceBeleg -Datei $f -Lauf $Lauf -Strom $Strom -Wurzel $Eintrag.Wurzel.Pfad)) { $endung = $innen; $clickOnce = $true }
    }
    $programmEndung = $m.PeEndungen.Contains($endung)
    $regel1 = $null
    if (-not $programmEndung) {
        $anzeige = $endung; if ([string]::IsNullOrEmpty($anzeige)) { $anzeige = '(keine)' }
        $schwere = 'Hoch'
        $text = 'Die Datei ist ein Windows-Programm (MZ/PE-Kopf), traegt aber die Endung "' + $anzeige + '". So tarnt Schadsoftware Programme als harmlose Daten, die ein Lader spaeter startet.'
        if ($referenziert) { $schwere = 'Kritisch'; $text = $text + ' Ein Build-Befehl oder Skript in diesem Projekt verwendet diese Datei.' }
        elseif ($projekt -and ($bew.Stark -or $hochEntropie)) { $schwere = 'Kritisch'; $text = $text + ' Ausserdem enthaelt sie verdaechtige Befehle oder verschluesselten Code und liegt in einem Projektordner.' }
        Add-BibliothekenRegel -Liste $regeln -Kategorie 'Getarnte-Programmdatei' -Schwere $schwere -Text $text -Indikatoren @('getarnte-programmdatei') -Abschwaechbar $false -Rang 2
        $regel1 = $regeln[$regeln.Count - 1]
    }
    if ($bew.Melden) {
        Add-BibliothekenRegel -Liste $regeln -Kategorie 'Verdaechtige-Zeichenketten' -Schwere $bew.Schwere -Text ('Die Datei enthaelt Befehle, wie sie Schadsoftware benutzt: ' + ($bew.Texte -join '; ') + '.') `
            -Indikatoren $bew.Indikatoren -Abschwaechbar $true -Rang 5 -Punkte $bew.Punkte
    }
    $packer = [System.Collections.Generic.List[string]]::new()
    foreach ($s in $Pe.Sektionen) { if ($m.PackerSektionen.Contains($s.Name)) { $packer.Add($s.Name) } }
    if ($packer.Count -gt 0 -or $hochEntropie) {
        $text = 'Der Programmcode ist gepackt oder verschluesselt'
        if ($packer.Count -gt 0) { $text = $text + ' (Abschnitte ' + ($packer.ToArray() -join ', ') + ')' }
        if ($hochEntropie) { $text = $text + ' (Zufallsanteil ' + [Math]::Round($entropie, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture) + ' von 8 Bit je Byte)' }
        $text = $text + '. So laesst sich nicht hineinsehen; Schadsoftware nutzt das, aber auch mancher Kopierschutz.'
        Add-BibliothekenRegel -Liste $regeln -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Text $text -Indikatoren @('gepackt') -Abschwaechbar $true -Rang 6
    }
    if (-not $Pe.IstNet -and $z.Flaggen.Contains(('virtualalloc' + 'ex')) -and $z.Flaggen.Contains(('writeprocess' + 'memory'))) {
        $imp = Get-BibliothekenImportNamen -Pe $Pe -Strom $Strom
        $thread = $false
        foreach ($t in $m.ThreadStart) { if ($imp.Contains($t)) { $thread = $true; break } }
        $alle = $true
        foreach ($t in $m.InjektionsImporte) { if (-not $imp.Contains($t)) { $alle = $false; break } }
        if ($thread -and $alle) {
            Add-BibliothekenRegel -Liste $regeln -Kategorie 'Injektions-Importe' -Schwere 'Hoch' -Indikatoren @('injektions-importe') -Abschwaechbar $true -Rang 4 `
                -Text 'Die Datei bringt alle Werkzeuge mit, um eigenen Code in andere laufende Programme einzuschleusen: fremdes Programm oeffnen, dort Speicher anlegen, beschreiben und starten. Das brauchen nur wenige Programme, etwa Debugger.'
        }
    }
    $regel6 = $false
    if ($projekt -and $programmEndung) {
        $beleg = $null
        if ($clickOnce) { $beleg = 'ClickOnce-Manifest' }
        else {
            $pdb = Get-BibliothekenPdbPfad -Pe $Pe -Strom $Strom
            $beleg = Test-BibliothekenEigenerBuild -Datei $f -Pe $Pe -Pdb $pdb -Zeichen $z -Lauf $Lauf
        }
        if ($null -eq $beleg) { $regel6 = $true }
    }
    if ($regeln.Count -eq 0 -and -not $regel6) { return $null }
    $cm = Get-BibliothekenCMakeStufe -Datei $f -Lauf $Lauf
    if ($regeln.Count -eq 0) {
        if ($Eintrag.Wurzel.Signaturen -ge $script:BibliothekenMaxSignaturPruefungen) {
            return (New-BibliothekenBefund -Kategorie 'Vorkompilierte-Binaerdatei' -Schwere 'Info' -Titel (Get-BibliothekenTitel -Kategorie 'Vorkompilierte-Binaerdatei' -Name $f.Name) `
                -Beschreibung 'Signatur nicht einzeln geprueft (Obergrenze erreicht).' -Ort $f.FullName -Name $f.Name -Dateityp $Pe.Dateityp -AktionDatei $false -Sammeln 'Ungeprueft')
        }
        $Eintrag.Wurzel.Signaturen++
    }
    $sig = Get-WaechterSignatur -Pfad $f.FullName
    $Lauf.Statistik.Signaturen++
    if ($regel6 -and $sig.IstGueltig) { $regel6 = $false }
    if ($null -ne $cm) {
        $stufe = [string]$cm.Stufe
        $hindernis = Get-BibliothekenCMakeHindernis -Datei $f -Signatur $sig -Referenziert $referenziert -Merkmale ($bew.Stark -or $hochEntropie)
        if ($null -eq $hindernis -and [string]::Equals($stufe, 'Still', $o)) {
            $regel6 = $false
            if ($null -ne $regel1) { [void]$regeln.Remove($regel1) }
        } elseif ($null -eq $hindernis -and ([string]::Equals($stufe, 'Info', $o) -or [string]::Equals($stufe, 'Niedrig', $o))) {
            if ($null -ne $regel1) {
                $regel1.Schwere = $stufe
                $regel1.Text = 'Kleines Testprogramm, das CMake beim Einrichten eines Builds erzeugt (Programmkopf unter der Endung "' + $f.Extension + '"). Einordnung: ' +
                    [string]$cm.Grund + ' (Build-Ordner laut CMakeCache.txt: ' + [string]$cm.CacheOrdner + ').'
                $regel1.Indikatoren = [string[]]@('cmake-testprogramm')
                $regel1.Titel = 'CMake-Testprogramm aus einem anderen Build-Ordner'
                $regel1.Empfehlung = 'Meist harmlos: CMake legt solche Testprogramme beim Einrichten eines Builds an und fuehrt sie danach nicht mehr aus. Brauchen Sie den Build-Ordner nicht mehr, koennen Sie ihn loeschen; CMake legt ihn beim naechsten Build neu an.'
            }
        } elseif ($null -ne $regel1 -and -not $referenziert) {
            if ($null -ne $hindernis) { $regel1.Text = $regel1.Text + ' Die Einstufung als CMake-Testprogramm gilt hier nicht: ' + $hindernis + '.' }
            elseif (-not [string]::IsNullOrEmpty([string]$cm.Grund)) { $regel1.Text = $regel1.Text + ' CMake-Pruefung: ' + [string]$cm.Grund + '.' }
        }
    }
    if ($regel6) {
        Add-BibliothekenRegel -Liste $regeln -Kategorie 'Vorkompilierte-Binaerdatei' -Schwere 'Info' -Indikatoren @('vorkompiliert') -Abschwaechbar $true -Rang 7 `
            -Text 'Fertig uebersetzte Programmdatei ohne gueltige Signatur und ohne Hinweis, dass sie in diesem Projekt gebaut wurde. Meist stammt sie aus einem Paket oder SDK; Schadcode in Lieferketten versteckt sich aber genau so.'
    }
    if ($regeln.Count -eq 0) { return $null }
    $signierer = [string]$sig.SigniererCN
    if ([string]::IsNullOrEmpty($signierer)) { $signierer = [string](Get-WaechterSigniererName $sig.Signierer) }
    $vertraut = ($sig.IstGueltig -and ($sig.IstMicrosoft -or $sig.IstBekannt))
    $wdk = $false
    if (-not $vertraut) { $wdk = Test-BibliothekenWdkBeleg -Datei $f -Signatur $sig -Lauf $Lauf -Wurzel $Eintrag.Wurzel.Pfad }
    $manipuliert = [string]::Equals([string]$sig.Status, 'Manipuliert', $o)
    foreach ($r in $regeln) {
        $rang = Get-WaechterSchwereRang $r.Schwere
        if ($vertraut -and $r.Abschwaechbar -and $rang -gt 0) { $r.Schwere = 'Info'; $r.Text = $r.Text + ' Die Datei ist gueltig signiert (' + $signierer + '), deshalb nur zur Information.' }
        elseif ($wdk -and $rang -gt 0) { $r.Schwere = 'Info'; $r.Text = $r.Text + ' Testsignierter Treiber aus einem eigenen Treiberprojekt (WDK-Testzertifikat), deshalb nur zur Information.' }
        if ($manipuliert -and (Get-WaechterSchwereRang $r.Schwere) -lt (Get-WaechterSchwereRang 'Mittel')) { $r.Schwere = 'Mittel' }
    }
    if ($manipuliert) { $regeln[0].Text = $regeln[0].Text + ' Die Signatur passt nicht mehr zum Inhalt: Die Datei wurde nach dem Signieren veraendert.'; $regeln[0].Indikatoren = [string[]](@($regeln[0].Indikatoren) + 'signatur-manipuliert') }
    $daten = @{ Entropie = [Math]::Round($entropie, 3); Zone = $Eintrag.Zone }
    return (Get-BibliothekenBefundAusRegeln -Regeln $regeln -Datei $f -Lauf $Lauf -Strom $Strom -Dateityp $Pe.Dateityp -Signatur $sig -Signierer $signierer -Daten $daten)
}

function Resolve-BibliothekenArchivName {
    param([string]$Name, [AllowNull()][byte[]]$LangeNamen)
    $n = $Name
    if ($n.Length -gt 1 -and $n.StartsWith('/', [System.StringComparison]::Ordinal) -and $null -ne $LangeNamen) {
        $off = 0
        if ([int]::TryParse($n.Substring(1), [ref]$off) -and $off -ge 0 -and $off -lt $LangeNamen.Length) {
            $ende = $off
            while ($ende -lt $LangeNamen.Length -and $ende -lt ($off + 512) -and $LangeNamen[$ende] -ne 0 -and $LangeNamen[$ende] -ne 0x0A) { $ende++ }
            $n = [System.Text.Encoding]::UTF8.GetString($LangeNamen, $off, $ende - $off)
        }
    }
    return $n.TrimEnd([char]'/')
}

function Get-BibliothekenArchivBefund {
    param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    $f = $Eintrag.Datei
    $laenge = $Strom.Length
    $kopf = New-Object byte[] 184
    $programme = [System.Collections.Generic.List[object]]::new()
    $langeNamen = $null
    $pos = [long]8; $anzahl = 0
    $Lauf.Statistik.Archive++
    while (($pos + 60) -le $laenge -and $anzahl -lt $script:BibliothekenMaxArchivMitglieder) {
        [void]$Strom.Seek($pos, [System.IO.SeekOrigin]::Begin)
        $g = 0
        while ($g -lt 184) { $r = $Strom.Read($kopf, $g, 184 - $g); if ($r -le 0) { break }; $g += $r }
        if ($g -lt 60 -or $kopf[58] -ne 0x60 -or $kopf[59] -ne 0x0A) { break }
        $groesse = [long]0
        $feld = [System.Text.Encoding]::ASCII.GetString($kopf, 48, 10).TrimStart([char]32)
        $ziffern = 0
        while ($ziffern -lt $feld.Length -and [int]$feld[$ziffern] -ge 48 -and [int]$feld[$ziffern] -le 57) { $ziffern++ }
        if ($ziffern -eq 0 -or -not [long]::TryParse($feld.Substring(0, $ziffern), [System.Globalization.NumberStyles]::None,
            [System.Globalization.CultureInfo]::InvariantCulture, [ref]$groesse)) { break }
        $name = [System.Text.Encoding]::ASCII.GetString($kopf, 0, 16).TrimEnd([char]32)
        $daten = $pos + 60
        if ([string]::Equals($name, '//', [System.StringComparison]::Ordinal)) {
            $langeNamen = Read-BibliothekenBereich -Strom $Strom -Offset $daten -Laenge ([Math]::Min($groesse, [long]1MB))
        } elseif ($g -ge 124 -and $groesse -ge 64 -and $kopf[60] -eq 0x4D -and $kopf[61] -eq 0x5A) {
            $lfa = [long][BitConverter]::ToInt32($kopf, 120)
            if ($lfa -ge 4 -and ($lfa + 4) -le $groesse) {
                $sig = Read-BibliothekenBereich -Strom $Strom -Offset ($daten + $lfa) -Laenge 4
                if ($sig.Length -eq 4 -and $sig[0] -eq 0x50 -and $sig[1] -eq 0x45 -and $sig[2] -eq 0 -and $sig[3] -eq 0) {
                    $programme.Add([pscustomobject]@{ Name = (Resolve-BibliothekenArchivName -Name $name -LangeNamen $langeNamen); Offset = $daten; Groesse = $groesse })
                }
            }
        }
        $anzahl++
        $pos = $daten + $groesse
        if (($pos % 2) -ne 0) { $pos++ }
    }
    if ($programme.Count -eq 0) { return $null }
    $z = $null
    $namen = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $programme.Count; $i++) {
        if ($namen.Count -lt 10) { $namen.Add($programme[$i].Name) }
        if ($i -lt 5) { $z = Find-BibliothekenZeichenketten -Strom $Strom -Lauf $Lauf -Start $programme[$i].Offset -Laenge $programme[$i].Groesse -Ergebnis $z }
    }
    $bew = Get-BibliothekenBewertung -Zeichen $z
    $regeln = [System.Collections.Generic.List[object]]::new()
    $text = 'Das Bibliotheksarchiv enthaelt ' + $programme.Count + ' vollstaendige Programmdatei(en) (' + ($namen.ToArray() -join ', ') + '). Normale Bibliotheken enthalten nur Objektcode; ein eingebettetes Programm kann beim Bauen in die eigene Anwendung gelangen oder von einem Lader herausgeholt werden.'
    $schwere = 'Hoch'
    if ($bew.Melden) {
        $text = $text + ' Darin stehen ausserdem Befehle, wie sie Schadsoftware benutzt: ' + ($bew.Texte -join '; ') + '.'
        if ((Get-WaechterSchwereRang $bew.Schwere) -gt (Get-WaechterSchwereRang $schwere)) { $schwere = $bew.Schwere }
    }
    $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('lib-archiv-programm')
    foreach ($i in $bew.Indikatoren) { $ind.Add($i) }
    Add-BibliothekenRegel -Liste $regeln -Kategorie 'Lib-Archiv-mit-Programm' -Schwere $schwere -Text $text -Indikatoren ([string[]]$ind.ToArray()) -Abschwaechbar $false -Rang 3 -Punkte $bew.Punkte
    return (Get-BibliothekenBefundAusRegeln -Regeln $regeln -Datei $f -Lauf $Lauf -Strom $Strom -Dateityp 'COFF-Archiv' -Signatur $null -Signierer $null -Daten @{ Mitglieder = $anzahl })
}

function Get-BibliothekenPaketName {
    param([Parameter(Mandatory = $true)]$Datei)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $d = $Datei.Directory; $kind = $null
    for ($i = 0; $i -lt 12 -and $null -ne $d; $i++) {
        $p = $d.Parent
        if ($null -ne $p -and [string]::Equals($p.Name, 'packages', $oic)) {
            if ($null -ne $p.Parent -and [string]::Equals($p.Parent.Name, '.nuget', $oic) -and $null -ne $kind) { return ($d.Name + ' ' + $kind.Name) }
            return $d.Name
        }
        $kind = $d; $d = $p
    }
    return $Datei.Directory.Name
}

function Get-BibliothekenErweiterungName {
    param([Parameter(Mandatory = $true)]$Datei)
    $d = $Datei.Directory; $kind = $null
    for ($i = 0; $i -lt 16 -and $null -ne $d; $i++) {
        if ([string]::Equals($d.Name, 'extensions', [System.StringComparison]::OrdinalIgnoreCase) -and $null -ne $kind) { return $kind.Name }
        if ([string]::Equals($d.Name, 'packages', [System.StringComparison]::OrdinalIgnoreCase) -and $null -ne $kind) { return (Get-BibliothekenPaketName -Datei $Datei) }
        $kind = $d; $d = $d.Parent
    }
    return $Datei.Directory.Name
}

function Get-BibliothekenNuGetDateiArt {
    param([Parameter(Mandatory = $true)]$Datei)
    $m = $script:BibliothekenMuster
    if ($m.NuGetSkripte.Contains($Datei.Name)) {
        if ([string]::Equals($Datei.Directory.Name, 'tools', [System.StringComparison]::OrdinalIgnoreCase)) { return 'Skript' }
        return $null
    }
    if ($m.BuildEndungen.Contains($Datei.Extension)) {
        $d = $Datei.Directory
        for ($i = 0; $i -lt 3 -and $null -ne $d; $i++) { if ($m.BuildOrdner.Contains($d.Name)) { return 'Build' }; $d = $d.Parent }
    }
    return $null
}

function Get-BibliothekenNuGetSkriptBefund {
    param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    $f = $Eintrag.Datei
    $z = Find-BibliothekenZeichenketten -Strom $Strom -Lauf $Lauf
    $bew = Get-BibliothekenBewertung -Zeichen $z
    $befehl = Test-WaechterBefehl -Text (Read-BibliothekenText -Strom $Strom)
    $paket = Get-BibliothekenPaketName -Datei $f
    $ind = [System.Collections.Generic.List[string]]::new()
    foreach ($i in $bew.Indikatoren) { $ind.Add($i) }
    foreach ($i in $befehl.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
    $schwere = 'Info'
    if ($bew.Melden) { $schwere = 'Kritisch' }
    elseif ($befehl.Punkte -ge 50) { $schwere = 'Hoch' }
    elseif ($befehl.Punkte -ge 25) { $schwere = 'Mittel' }
    elseif ([string]::Equals($f.Name, 'uninstall.ps1', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    $text = 'Das NuGet-Paket "' + $paket + '" bringt das Skript ' + $f.Name + ' mit. Visual Studio fuehrt solche Skripte beim Installieren bzw. beim Oeffnen der Projektmappe automatisch aus.'
    if ($bew.Melden) { $text = $text + ' Es enthaelt Befehle, wie sie Schadsoftware benutzt: ' + ($bew.Texte -join '; ') + '.' }
    elseif ((Get-WaechterSchwereRang $schwere) -gt 0) { $text = $text + ' Auffaellig: ' + $befehl.Beschreibung + '.' }
    else { $text = $text + ' Ohne auffaellige Befehle; nur zur Information.' }
    $sammeln = $null; if ([string]::Equals($schwere, 'Info', [System.StringComparison]::Ordinal)) { $sammeln = 'NuGetSkript' }
    $ind.Insert(0, 'nuget-skript')
    return (New-BibliothekenBefund -Kategorie 'NuGet-Skript' -Schwere $schwere -Titel (Get-BibliothekenTitel -Kategorie 'NuGet-Skript' -Name $paket) -Beschreibung $text `
        -Ort $f.FullName -Wert $befehl.Beschreibung -Name $f.Name -Indikatoren ([string[]]$ind.ToArray()) -Punkte ([Math]::Max($bew.Punkte, $befehl.Punkte)) `
        -Sha256 (Get-BibliothekenSha256 -Strom $Strom -Lauf $Lauf) -Dateityp 'Skript' -AktionDatei $true -Sammeln $sammeln -Daten @{ Paket = $paket })
}

function Get-BibliothekenNuGetBuildBefund {
    param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    $f = $Eintrag.Datei; $m = $script:BibliothekenMuster
    $text = Read-BibliothekenText -Strom $Strom
    $gruende = [System.Collections.Generic.List[string]]::new()
    $ind = [System.Collections.Generic.List[string]]::new()
    $werte = [System.Collections.Generic.List[string]]::new()
    $kritisch = $false; $hoch = $false; $punkte = 0
    foreach ($mt in $m.ExecRegex.Matches($text)) {
        $befehl = $mt.Groups[1].Value; if (-not $mt.Groups[1].Success) { $befehl = $mt.Groups[2].Value }
        $befehl = [System.Net.WebUtility]::HtmlDecode($befehl)
        $lesarten = Get-BibliothekenLesarten -Text $befehl -Ersetzen 'Unklar'
        $bew = $null
        foreach ($t in $lesarten.Texte) {
            $b = Test-WaechterBefehl -Text $t
            if ($null -eq $bew -or $b.Punkte -gt $bew.Punkte) { $bew = $b }
        }
        if ($lesarten.Verschachtelt) {
            $gruende.Add('Exec-Befehl mit verschachtelter Umgebungsvariable (nach einmal Ersetzen bleibt %...% stehen; was cmd wirklich startet, ist unklar)')
            $werte.Add((Get-WaechterKurztext $befehl 300))
            if (-not $ind.Contains('verschachtelte-variable')) { $ind.Add('verschachtelte-variable') }
        }
        $art = [System.Collections.Generic.List[string]]::new()
        foreach ($i in $bew.Indikatoren) {
            if ($m.GruppeVersteckt.Contains($i) -and -not $art.Contains('versteckt')) { $art.Add('versteckt') }
            if ($m.GruppeKodiert.Contains($i) -and -not $art.Contains('kodiert')) { $art.Add('kodiert') }
            if ($m.GruppeDownload.Contains($i) -and -not $art.Contains('Download')) { $art.Add('Download') }
        }
        if ($art.Count -eq 0) { continue }
        $hoch = $true
        $gruende.Add('Exec-Befehl (' + ($art.ToArray() -join ', ') + '): ' + $bew.Beschreibung)
        if (-not $lesarten.Verschachtelt) { $werte.Add((Get-WaechterKurztext $befehl 300)) }
        foreach ($i in $bew.Indikatoren) {
            if (-not $ind.Contains($i)) { $ind.Add($i) }
            if ([string]::Equals($i, 'conhost-headless', [System.StringComparison]::Ordinal)) { $kritisch = $true }
        }
        if ($bew.Punkte -gt $punkte) { $punkte = $bew.Punkte }
        if ($bew.Punkte -ge 80) { $kritisch = $true }
    }
    if ($m.DownloadAufgabe.IsMatch($text)) { $hoch = $true; $gruende.Add(('Down' + 'loadFile-Aufgabe laedt beim Bauen eine Datei aus dem Internet')); $ind.Add(('msbuild-down' + 'loadfile')) }
    foreach ($mt in $m.InlineAufgabe.Matches($text)) {
        if ($m.InlineGefahr.IsMatch($mt.Value)) {
            $hoch = $true
            $gruende.Add(('Inline-Aufgabe (Code' + 'TaskFactory) startet Programme, laedt aus dem Internet oder laedt Code aus Bytes'))
            if (-not $ind.Contains('msbuild-inline-task')) { $ind.Add('msbuild-inline-task') }
        }
    }
    if ($gruende.Count -eq 0) { return $null }
    $schwere = 'Mittel'; if ($hoch) { $schwere = 'Hoch' }; if ($kritisch) { $schwere = 'Kritisch' }
    $paket = Get-BibliothekenPaketName -Datei $f
    $beschreibung = 'Die Datei ' + $f.Name + ' des NuGet-Pakets "' + $paket + '" laeuft bei jedem Bauen des Projekts mit und enthaelt: ' + ($gruende.ToArray() -join '; ') + '.'
    return (New-BibliothekenBefund -Kategorie 'NuGet-Build-Befehl' -Schwere $schwere -Titel (Get-BibliothekenTitel -Kategorie 'NuGet-Build-Befehl' -Name $paket) `
        -Beschreibung $beschreibung -Ort $f.FullName -Wert ($werte.ToArray() -join ' | ') -Name $f.Name -Indikatoren ([string[]]$ind.ToArray()) -Punkte $punkte `
        -Sha256 (Get-BibliothekenSha256 -Strom $Strom -Lauf $Lauf) -Dateityp 'MSBuild' -AktionDatei $true -Daten @{ Paket = $paket })
}

function Get-BibliothekenNuGetConfigBefunde {
    param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    $f = $Eintrag.Datei; $m = $script:BibliothekenMuster
    $o = [System.StringComparison]::Ordinal
    $liste = [System.Collections.Generic.List[object]]::new()
    $text = Read-BibliothekenText -Strom $Strom
    $abgeschaltet = Get-WaechterNuGetAbgeschaltet -Text $text
    $fremd = [System.Collections.Generic.List[string]]::new()
    $fremdAnzahl = 0; $fremdAus = 0
    foreach ($bereich in $m.QuellenBereich.Matches($text)) {
        foreach ($el in $m.AddElement.Matches($bereich.Groups[1].Value)) {
            $k = $m.KeyAttribut.Match($el.Value); $v = $m.ValueAttribut.Match($el.Value)
            if (-not $v.Success) { continue }
            $schluessel = ''
            if ($k.Success) { $schluessel = $k.Groups[1].Value; if (-not $k.Groups[1].Success) { $schluessel = $k.Groups[2].Value } }
            $wert = $v.Groups[1].Value; if (-not $v.Groups[1].Success) { $wert = $v.Groups[2].Value }
            $schluessel = [System.Net.WebUtility]::HtmlDecode($schluessel); $wert = [System.Net.WebUtility]::HtmlDecode($wert)
            $aus = $abgeschaltet.Contains($schluessel)
            $urteil = Get-WaechterPaketQuelleUrteil -Wert $wert -Abgeschaltet:$aus
            $stufe = [string]$urteil.Schwere
            if ($stufe.Length -eq 0) { continue }
            $anzeige = [string]$urteil.Anzeige
            if (-not [string]::Equals($stufe, 'Mittel', $o)) {
                $fremdAnzahl++
                $zeile = $schluessel + ' = ' + $anzeige
                if ($aus) { $zeile += ' (abgeschaltet)'; $fremdAus++ }
                if ($fremd.Count -lt 20) { $fremd.Add($zeile) }
                continue
            }
            $art = [string]$urteil.Art
            $ind = [System.Collections.Generic.List[string]]::new()
            $grund = $null
            if ([string]::Equals($art, 'http', $o)) { $grund = 'Die Paketquelle nutzt unverschluesseltes http. Jeder im Netz dazwischen kann Pakete beim Herunterladen austauschen.' }
            elseif ([string]::Equals($art, 'ip', $o)) { $grund = 'Die Paketquelle ist eine nackte IP-Adresse im Internet statt eines bekannten Anbieters. So werden manipulierte Paketquellen oft eingeschleust.' }
            elseif ([string]::Equals($art, 'netzwerk', $o)) { $grund = 'Die Paketquelle zeigt auf eine Netzwerkfreigabe bzw. einen fremden Rechner. Schon das Lesen der Quelle kann eine Windows-Anmeldung an diesen Rechner senden, und jeder mit Zugriff darauf kann Pakete unterschieben.' }
            if ($null -ne $grund) { $ind.Add(('nuget-quelle-' + $art)) }
            if ([bool]$urteil.Verschachtelt -or $null -eq $grund) {
                $ind.Add('verschachtelte-variable')
                if ($null -eq $grund) { $grund = 'Die Paketquelle enthaelt nach einmal Ersetzen noch eine Umgebungsvariable (%...%). Welche Quelle NuGet wirklich benutzt, laesst sich so nicht sicher sagen.'; $art = 'verschachtelt' }
                else { $grund = $grund + ' Ausserdem bleibt nach einmal Ersetzen eine Umgebungsvariable (%...%) stehen.' }
            }
            $liste.Add((New-BibliothekenBefund -Kategorie 'NuGet-Quelle' -Schwere 'Mittel' -Titel (Get-BibliothekenTitel -Kategorie 'NuGet-Quelle' -Name $schluessel) `
                -Beschreibung ('nuget.config, Quelle "' + $schluessel + '": ' + $grund) -Ort $f.FullName -Wert $anzeige -Name $schluessel `
                -Indikatoren ([string[]]$ind.ToArray()) -Dateityp 'Konfiguration' -AktionDatei $false -Daten @{ Art = $art }))
        }
    }
    foreach ($pw in $m.KlartextPasswort.Matches($text)) {
        $v = $m.ValueAttribut.Match($pw.Value)
        $wert = ''; if ($v.Success) { $wert = $v.Groups[1].Value; if (-not $v.Groups[1].Success) { $wert = $v.Groups[2].Value } }
        $wert = [System.Net.WebUtility]::HtmlDecode($wert)
        if (-not (Test-WaechterKlartextPasswort -Wert $wert)) { continue }
        $feed = 'Zugangsdaten'
        $vorher = $m.ElementVorher.Match($text.Substring(0, $pw.Index))
        if ($vorher.Success) { $feed = [System.Net.WebUtility]::HtmlDecode($vorher.Groups[1].Value.Replace('_x0020_', ' ')) }
        $liste.Add((New-BibliothekenBefund -Kategorie 'NuGet-Quelle' -Schwere 'Mittel' -Titel (Get-BibliothekenTitel -Kategorie 'NuGet-Quelle' -Name $feed) `
            -Beschreibung ('nuget.config speichert das Passwort fuer die Paketquelle "' + $feed + '" im Klartext (ClearTextPassword). Jedes Programm und jeder, der die Datei lesen kann, kennt damit das Passwort.') `
            -Ort $f.FullName -Wert 'ClearTextPassword (Wert wird nicht angezeigt)' -Name ($feed + ' ClearTextPassword') -Indikatoren @('nuget-klartext-passwort') `
            -Dateityp 'Konfiguration' -AktionDatei $false))
    }
    if ($fremdAnzahl -gt 0) {
        $beschr = 'In dieser nuget.config stehen ' + $fremdAnzahl + ' Paketquelle(n) ausserhalb von nuget.org. Das ist bei Firmen- oder Projekt-Feeds ueblich; NuGet laedt Pakete dann auch von dort.'
        if ($fremdAus -gt 0) { $beschr += ' ' + $fremdAus + ' davon sind unter disabledPackageSources abgeschaltet; NuGet nutzt sie erst, wenn jemand sie wieder einschaltet.' }
        $wertText = $fremd.ToArray() -join '; '
        if ($fremdAnzahl -gt $fremd.Count) { $wertText += '; ...' }
        $liste.Add((New-BibliothekenBefund -Kategorie 'NuGet-Quelle' -Schwere 'Info' -Titel 'nuget.config nennt fremde Paketquellen' -Beschreibung $beschr `
            -Ort $f.FullName -Wert $wertText -Name 'packageSources' -Indikatoren @('nuget-quelle-fremd') -Dateityp 'Konfiguration' -AktionDatei $false `
            -Sammeln 'NuGetQuelle' -Empfehlung 'Pruef, ob du diese Paketquellen kennst und ihnen vertraust. Kennst du eine nicht, entferne ihren Eintrag aus der nuget.config.' `
            -Daten @{ Anzahl = $fremdAnzahl; Abgeschaltet = $fremdAus }))
    }
    return ,$liste
}

function Get-BibliothekenSkriptBefund {
    param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom)
    $f = $Eintrag.Datei
    $z = Find-BibliothekenZeichenketten -Strom $Strom -Lauf $Lauf
    $bew = Get-BibliothekenBewertung -Zeichen $z
    if (-not $bew.Melden) { return $null }
    $name = Get-BibliothekenErweiterungName -Datei $f
    $text = 'Das Skript ' + $f.Name + ' (Erweiterung bzw. Paket "' + $name + '") enthaelt Befehle, wie sie Schadsoftware benutzt: ' + ($bew.Texte -join '; ') + '. Erweiterungen laufen mit Ihren Rechten, sobald der Editor sie laedt.'
    return (New-BibliothekenBefund -Kategorie 'Erweiterung-Skript' -Schwere $bew.Schwere -Titel (Get-BibliothekenTitel -Kategorie 'Erweiterung-Skript' -Name $name) `
        -Beschreibung $text -Ort $f.FullName -Wert ($bew.Texte -join '; ') -Name $f.Name -Indikatoren $bew.Indikatoren -Punkte $bew.Punkte `
        -Sha256 (Get-BibliothekenSha256 -Strom $Strom -Lauf $Lauf) -Dateityp 'Skript' -AktionDatei $true -Daten @{ Erweiterung = $name })
}

function Test-BibliothekenPthOrt {
    param([Parameter(Mandatory = $true)]$Datei)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    if (-not ([string]$Datei.Name).EndsWith('.pth', $oic)) { return $false }
    $d = [string]$Datei.DirectoryName
    return ($d.EndsWith('\site-packages', $oic) -or $d.EndsWith('\dist-packages', $oic))
}

function Get-BibliothekenPthBefunde {
    param([Parameter(Mandatory = $true)]$Datei, [Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [Parameter(Mandatory = $true)]$Lauf, [string]$Herkunft)
    $liste = [System.Collections.Generic.List[object]]::new()
    $f = $Datei
    $Lauf.Statistik.PthDateien++
    $max = [long]$script:BibliothekenMaxPthBytes
    $mb = [string][int]($max / 1MB)
    $zuGross = ($Strom.Length -gt $max)
    $ordner = [string]$f.DirectoryName
    $bew = Get-WaechterPthBewertung -Pfad ([string]$f.FullName) -Bytes (Read-BibliothekenBereich -Strom $Strom -Offset 0 -Laenge $max)
    foreach ($e in $bew.Fehler) { Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: Python-Pfaddateien' -Fehler $e.Fehler -Pfad ([string]$e.Pfad) }
    foreach ($fd in $bew.Finder) {
        $text = 'Die Datei ' + $f.Name + ' in ' + $ordner + ' laedt bei jedem Python-Start das Modul ' + $fd.Name + ' (Editable-Installation). Darin stehen Merkmale, wie sie Schadcode nutzt: ' + ($fd.Texte -join '; ') + '.'
        if (-not [string]::IsNullOrEmpty([string]$fd.Sha256)) { $Lauf.Statistik.Hashes++ }
        $liste.Add((New-BibliothekenBefund -Kategorie 'Python-Pfaddatei' -Schwere $fd.Schwere -Titel (Get-BibliothekenTitel -Kategorie 'Python-Pfaddatei' -Name $fd.Name) `
            -Beschreibung $text -Ort $fd.Pfad -Wert ($fd.Texte -join '; ') -Name $fd.Name -Indikatoren $fd.Indikatoren -Punkte $fd.Punkte `
            -Sha256 $fd.Sha256 -Dateityp 'Python' -AktionDatei $true -Daten @{ Ordner = $ordner; Herkunft = $Herkunft; Pth = [string]$f.Name }))
    }
    if ($null -eq $bew.Schwere -and -not $zuGross) { return ,$liste }
    $ind = [System.Collections.Generic.List[string]]::new()
    $ind.Add('python-pth')
    foreach ($i in $bew.Indikatoren) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
    if ($zuGross) { $ind.Add('pth-gross') }
    $schwere = $bew.Schwere
    if ($null -eq $schwere) { $schwere = 'Niedrig' }
    $n = [int]$bew.Unbekannt
    $wo = $ordner; if (-not [string]::IsNullOrEmpty($Herkunft)) { $wo = $ordner + ' (' + $Herkunft + ')' }
    $teile = [System.Collections.Generic.List[string]]::new()
    if ($n -gt 0) {
        $anzahl = 'eine Zeile'; if ($n -gt 1) { $anzahl = [string]$n + ' Zeilen' }
        $teile.Add('Die Datei ' + $f.Name + ' in ' + $wo + ' enthaelt ' + $anzahl + ', die Python bei jedem Start ausfuehrt (Beginn "import"), und passt zu keiner bekannten Vorlage (setuptools, Namespace-Pakete, virtualenv, Editable-Installation, easy-install, pywin32).')
        if ($bew.Texte.Length -gt 0) { $teile.Add('Merkmale, wie sie Schadcode nutzt: ' + ($bew.Texte -join '; ') + '.') }
        else { $teile.Add('Typische Merkmale von Schadcode (exec, base64, subprocess, os.system, Netzzugriff) stehen nicht darin.') }
        if ($bew.Versteckt) { $teile.Add('Mindestens eine dieser Zeilen steht hinter einem unueblichen Zeilenende (z.B. U+2028): Im Editor wirkt sie wie ein Teil der Zeile davor, neuere Python-Versionen fuehren sie aber aus.') }
        if ($zuGross) { $teile.Add('Die Datei ist groesser als ' + $mb + ' MB; geprueft wurden nur die ersten ' + $mb + ' MB.') }
    } else {
        $teile.Add('Die Datei ' + $f.Name + ' in ' + $wo + ' ist groesser als ' + $mb + ' MB (fuer eine .pth-Datei unueblich); Python liest sie bei jedem Start ganz, geprueft wurden nur die ersten ' + $mb + ' MB.')
    }
    foreach ($g in $bew.Gruende) { $teile.Add($g) }
    $werte = [System.Collections.Generic.List[string]]::new()
    foreach ($u in $bew.Zeilen) { $werte.Add((Get-WaechterKurztext ([string]$u.Text) 300)) }
    if ($n -gt $werte.Count) { $werte.Add('...') }
    $wert = $werte.ToArray() -join ' | '
    if ($n -eq 0) { $wert = 'groesser als ' + $mb + ' MB, ' + $Strom.Length + ' Bytes' }
    $liste.Add((New-BibliothekenBefund -Kategorie 'Python-Pfaddatei' -Schwere $schwere -Titel (Get-BibliothekenTitel -Kategorie 'Python-Pfaddatei' -Name $f.Name) `
        -Beschreibung ($teile.ToArray() -join ' ') -Ort $f.FullName -Wert $wert -Name $f.Name -Indikatoren ([string[]]$ind.ToArray()) -Punkte $bew.Punkte `
        -Sha256 (Get-BibliothekenSha256 -Strom $Strom -Lauf $Lauf) -Dateityp 'Python-Pfaddatei' -AktionDatei $true `
        -Daten @{ Ordner = $ordner; Herkunft = $Herkunft; Ausgefuehrt = $bew.Ausgefuehrt; Unbekannt = $n; Versteckt = $bew.Versteckt; Nummer = $bew.Nummer; Kodierung = $bew.Kodierung }))
    return ,$liste
}

function Get-BibliothekenDateiBefunde {
    param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf)
    $f = $Eintrag.Datei
    $istPth = (($Eintrag.Zone -band 64) -ne 0 -and (Test-BibliothekenPthOrt -Datei $f))
    $schluessel = $f.FullName + '|' + $f.Length + '|' + $f.LastWriteTimeUtc.Ticks
    $gemerkt = $null
    if (-not $istPth -and $Lauf.Cache.TryGetValue($schluessel, [ref]$gemerkt)) { $Lauf.Statistik.AusCache++; return ,$gemerkt }
    $m = $script:BibliothekenMuster
    $erg = [System.Collections.Generic.List[object]]::new()
    $fs = New-BibliothekenLeseStrom -Pfad $f.FullName
    try {
        $Lauf.Statistik.Geoeffnet++
        $kopf = $Lauf.Kopf
        $n = 0
        while ($n -lt $kopf.Length) { $g = $fs.Read($kopf, $n, $kopf.Length - $n); if ($g -le 0) { break }; $n += $g }
        $istMz = ($n -ge 64 -and $kopf[0] -eq 0x4D -and $kopf[1] -eq 0x5A)
        $istArchiv = ($n -ge 8 -and $kopf[0] -eq 0x21 -and $kopf[1] -eq 0x3C -and $kopf[2] -eq 0x61 -and $kopf[3] -eq 0x72 -and $kopf[4] -eq 0x63 -and
            $kopf[5] -eq 0x68 -and $kopf[6] -eq 0x3E -and $kopf[7] -eq 0x0A)
        if ($Lauf.SchadHashes.Count -gt 0 -and ($Lauf.HashAlle -or $Lauf.HashGroessen.Contains($f.Length))) {
            $sha = Get-BibliothekenSha256 -Strom $fs -Lauf $Lauf
            $bekannt = $null
            if ($null -ne $sha -and $Lauf.SchadHashes.TryGetValue($sha, [ref]$bekannt)) {
                $typ = 'Datei'; if ($istMz) { $typ = 'PE' } elseif ($istArchiv) { $typ = 'COFF-Archiv' }
                $bez = [string]$bekannt.Name; if ([string]::IsNullOrEmpty($bez)) { $bez = 'ohne Namen' }
                $quelle = [string]$bekannt.Quelle
                $text = 'Die Pruefsumme (SHA-256) dieser Datei steht in der Liste bekannter Schadsoftware: ' + $bez + '.'
                if (-not [string]::IsNullOrEmpty($quelle)) { $text = $text + ' Quelle: ' + $quelle + '.' }
                $erg.Add((New-BibliothekenBefund -Kategorie 'Bekannter-Schadcode-Hash' -Schwere 'Kritisch' -Titel (Get-BibliothekenTitel -Kategorie 'Bekannter-Schadcode-Hash' -Name $f.Name) `
                    -Beschreibung $text -Ort $f.FullName -Wert $sha -Name $bez -Indikatoren @('bekannter-hash') -Punkte 100 -Sha256 $sha -Dateityp $typ -AktionDatei $true -Immer $true))
                $Lauf.Cache[$schluessel] = $erg
                return ,$erg
            }
        }
        $b = $null
        $pe = $null
        if ($istMz) { $pe = Get-BibliothekenPeKopf -Kopf $kopf -KopfLaenge $n -Strom $fs }
        if ($null -ne $pe) {
            $Lauf.Statistik.PeDateien++
            $b = Get-BibliothekenPeBefund -Eintrag $Eintrag -Lauf $Lauf -Strom $fs -Pe $pe
        } elseif ($istArchiv) {
            $b = Get-BibliothekenArchivBefund -Eintrag $Eintrag -Lauf $Lauf -Strom $fs
        } elseif ($istPth) {
            foreach ($x in (Get-BibliothekenPthBefunde -Datei $f -Strom $fs -Lauf $Lauf -Herkunft 'Bibliotheksbereich')) { $erg.Add($x) }
        } elseif ([string]::Equals($f.Name, 'nuget.config', [System.StringComparison]::OrdinalIgnoreCase)) {
            foreach ($x in (Get-BibliothekenNuGetConfigBefunde -Eintrag $Eintrag -Lauf $Lauf -Strom $fs)) { $erg.Add($x) }
        } else {
            $art = $null
            if (($Eintrag.Zone -band 4) -ne 0) { $art = Get-BibliothekenNuGetDateiArt -Datei $f }
            if ([string]::Equals($art, 'Skript', [System.StringComparison]::Ordinal)) { $b = Get-BibliothekenNuGetSkriptBefund -Eintrag $Eintrag -Lauf $Lauf -Strom $fs }
            elseif ([string]::Equals($art, 'Build', [System.StringComparison]::Ordinal)) { $b = Get-BibliothekenNuGetBuildBefund -Eintrag $Eintrag -Lauf $Lauf -Strom $fs }
            elseif (($Eintrag.Zone -band 72) -ne 0 -and $m.SkriptEndungen.Contains($f.Extension)) { $b = Get-BibliothekenSkriptBefund -Eintrag $Eintrag -Lauf $Lauf -Strom $fs }
        }
        if ($null -ne $b) { $erg.Add($b) }
    } finally { $fs.Dispose() }
    if (-not $istPth) { $Lauf.Cache[$schluessel] = $erg }
    return ,$erg
}

function New-BibliothekenLauf {
    param([Parameter(Mandatory = $true)]$Kontext)
    $oic = [System.StringComparer]::OrdinalIgnoreCase
    $mitGemeldet = $false
    $cache = $null
    $kc = Get-BibliothekenKontextWert -Kontext $Kontext -Name 'Cache'
    if ($kc -is [System.Collections.IDictionary]) {
        $mitGemeldet = $true
        $gemerkt = Get-WaechterCache -Kontext $Kontext -Schluessel 'Bibliotheken.Dateien' -Erzeuger { [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal) }
        if ($null -ne $gemerkt -and $gemerkt.Count -gt 0) { $cache = $gemerkt[0] }
    }
    if ($cache -isnot [System.Collections.Generic.Dictionary[string, object]]) { $cache = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal) }
    $md = Get-BibliothekenKontextWert -Kontext $Kontext -Name 'MitDefender'
    $mitDefender = $false
    if ($md -is [bool]) { $mitDefender = $md }
    elseif ($md -is [string]) { $mitDefender = [string]::Equals($md.Trim([char[]]@([char]32, [char]9)), 'True', [System.StringComparison]::OrdinalIgnoreCase) }
    elseif ($null -ne $md) { $mitDefender = [bool]$md }
    $referenzen = $null
    if ($kc -is [System.Collections.IDictionary] -and $kc.Contains('Projekte.Referenzen')) {
        $roh = $kc['Projekte.Referenzen']
        $referenzen = [System.Collections.Generic.HashSet[string]]::new($oic)
        $werte = @()
        if ($roh -is [string]) { $werte = @($roh) } elseif ($null -ne $roh) { $werte = $roh }
        foreach ($r in $werte) {
            if ($r -isnot [string] -or $r.Length -eq 0) { continue }
            $name = $r.Substring($r.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
            if ($name.Length -gt 0) { [void]$referenzen.Add($name) }
        }
    }
    $lauf = [pscustomobject]@{
        Kontext = $Kontext; MitGemeldet = $mitGemeldet; MitDefender = $mitDefender
        Referenzen = $referenzen
        ElementFehler = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
        Uhr = [System.Diagnostics.Stopwatch]::StartNew(); LetzterFortschritt = [long]-100000
        Cache = $cache
        Kopf = (New-Object byte[] $script:BibliothekenKopfBytes); Block = (New-Object byte[] $script:BibliothekenBlockBytes)
        Sha = [System.Security.Cryptography.SHA256]::Create()
        SchadHashes = [System.Collections.Generic.Dictionary[string, object]]::new($oic)
        HashGroessen = [System.Collections.Generic.HashSet[long]]::new(); HashAlle = $false
        ProjektWurzeln = [System.Collections.Generic.List[string]]::new()
        ManifestCache = [System.Collections.Generic.Dictionary[string, object]]::new($oic)
        TreiberCache = [System.Collections.Generic.Dictionary[string, object]]::new($oic)
        MappenCache = [System.Collections.Generic.Dictionary[string, bool]]::new($oic)
        ZonenCache = [System.Collections.Generic.Dictionary[string, int]]::new($oic)
        Massen = [System.Collections.Generic.HashSet[string]]::new($oic)
        Sammel = [System.Collections.Generic.Dictionary[string, object]]::new($oic)
        Einzeln = [System.Collections.Generic.Dictionary[string, int]]::new($oic)
        EigeneOrte = [System.Collections.Generic.HashSet[string]]::new($oic)
        Warnungen = [System.Collections.Generic.List[string]]::new()
        LinkWarnungen = [System.Collections.Generic.List[string]]::new()
        LeseFehler = [System.Collections.Generic.List[string]]::new()
        PruefFehler = [System.Collections.Generic.List[string]]::new()
        Statistik = [pscustomobject]@{ Wurzeln = 0; Dateien = 0; Ordner = 0; OrdnerFehler = 0; NurOnline = 0; Links = 0; NetzLinks = 0
            Geoeffnet = 0; Leer = 0; PeDateien = 0; Archive = 0; Bytes = [long]0; AusCache = 0; Signaturen = 0; Hashes = 0; DateiFehler = 0
            PruefFehler = 0; ElementFehler = 0; Massenordner = 0; Zwischendateien = 0; Funde = 0; SchonGemeldet = 0; Gesammelt = 0; Mehrdeutig = 0
            DefenderWurzeln = 0; DefenderTreffer = 0; PythonOrte = 0; PthDateien = 0; DauerMs = [long]0; AnalyseMs = [long]0; SucheMs = [long]0
            PythonMs = [long]0; DefenderMs = [long]0 }
    }
    foreach ($e in $script:BibliothekenSchadHashes) {
        if ($null -eq $e) { continue }
        $h = ([string]$e.Sha256).Trim([char[]]@([char]32, [char]9)).ToLowerInvariant()
        if (-not $script:BibliothekenMuster.Hex64.IsMatch($h)) { continue }
        $lauf.SchadHashes[$h] = $e
        $g = [long]0
        if ($null -ne $e.Groesse -and [long]::TryParse([string]$e.Groesse, [ref]$g) -and $g -gt 0) { [void]$lauf.HashGroessen.Add($g) } else { $lauf.HashAlle = $true }
    }
    return $lauf
}

function Write-BibliothekenFortschritt {
    param([Parameter(Mandatory = $true)]$Lauf, [string]$Text, [Nullable[int]]$Prozent = $null, [switch]$Erzwingen)
    $jetzt = $Lauf.Uhr.ElapsedMilliseconds
    if (-not $Erzwingen -and ($jetzt - $Lauf.LetzterFortschritt) -lt $script:BibliothekenFortschrittMs) { return }
    $Lauf.LetzterFortschritt = $jetzt
    Write-WaechterStatus -Typ Fortschritt -Text $Text -Prozent $Prozent -Erzwingen:$Erzwingen
}

function Get-BibliothekenZone {
    param($Ordner, $Wurzel, $Lauf)
    $z = 0
    if ($Lauf.ZonenCache.TryGetValue($Ordner, [ref]$z)) { return $z }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $z = [int]$Wurzel.Zone
    if (($z -band 32) -ne 0 -and [string]::Equals((Get-BibliothekenWurzelArt -Pfad $Ordner), 'Bibliothek', [System.StringComparison]::Ordinal)) { $z = 64 }
    $p = $Ordner + '\'
    if ($p.IndexOf('\packages\', $oic) -ge 0) { $z = $z -bor 4 }
    if ($p.IndexOf('\.vscode\extensions\', $oic) -ge 0 -or $p.IndexOf('\.vscode-insiders\extensions\', $oic) -ge 0 -or
        $script:BibliothekenMuster.VsErweiterung.IsMatch($p)) { $z = $z -bor 8 }
    $basis = ([string]$Wurzel.Pfad).TrimEnd([char]'\')
    if ($Ordner.Length -gt ($basis.Length + 1) -and $Ordner.StartsWith($basis + '\', $oic)) {
        $akku = $basis
        foreach ($t in $Ordner.Substring($basis.Length + 1).Split([char]'\')) {
            $akku = $akku + '\' + $t
            if ($script:BibliothekenMuster.Massenordner.Contains($t)) { [void]$Lauf.Massen.Add($akku) }
        }
    }
    $Lauf.ZonenCache[$Ordner] = $z
    return $z
}

function New-BibliothekenWurzel {
    param([Parameter(Mandatory = $true)][string]$Pfad, [int]$Zone = 0, [string]$Art = 'Projekt')
    return [pscustomobject]@{ Pfad = $Pfad; Zone = $Zone; Art = $Art; DefenderGesperrt = $false; SperrGrund = $null; Signaturen = 0
        Dateien = $null; Abgebrochen = $false }
}

function Add-BibliothekenLinkBefunde {
    param([Parameter(Mandatory = $true)]$Wurzel, [AllowNull()]$Links, [Parameter(Mandatory = $true)]$Lauf)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $Links) { return ,$liste }
    foreach ($l in $Links) {
        $Lauf.Statistik.Links++
        $lp = [string]$l.Pfad
        $ziel = [string]$l.NetzZiel; if ([string]::IsNullOrEmpty($ziel)) { $ziel = [string]$l.Ziel }
        if ([string]::IsNullOrEmpty($ziel)) { $ziel = '(Ziel unbekannt)' }
        elseif ($ziel.StartsWith('UNC\', [System.StringComparison]::OrdinalIgnoreCase)) { $ziel = '\\' + $ziel.Substring(4) }
        $sperre = $null
        if ($l.IstNetzwerk) {
            $Lauf.Statistik.NetzLinks++
            $name = $lp.Substring($lp.LastIndexOf([char]'\') + 1)
            $art = 'Datei-Link'; if ($l.IstOrdner) { $art = 'Ordner-Link' }
            $typ = [string]$l.Typ; if ([string]::IsNullOrEmpty($typ)) { $typ = 'Link' }
            $text = 'Der ' + $art + ' "' + $name + '" in ' + $Wurzel.Pfad + ' zeigt ins Netzwerk: ' + $ziel + '. Die Pruefung folgt ihm nicht. Schon das Oeffnen kann eine Windows-Anmeldung an den fremden Rechner senden; so werden Zugangsdaten abgegriffen.'
            $liste.Add((New-BibliothekenBefund -Kategorie 'Netzwerk-Link' -Schwere 'Mittel' -Titel (Get-BibliothekenTitel -Kategorie 'Netzwerk-Link' -Name $name) `
                -Beschreibung $text -Ort $lp -Wert $ziel -Name $name -Indikatoren @('netzwerk-link') -Dateityp $typ -AktionDatei $false `
                -Daten @{ IstOrdner = [bool]$l.IstOrdner; Typ = $typ }))
            $sperre = 'der Link ' + $lp + ' zeigt ins Netz (' + $ziel + '), und Defender koennte ihm folgen'
        } elseif (-not $l.Pruefbar) {
            $Lauf.LinkWarnungen.Add($lp + ' (' + [string]$l.Grund + ')')
            $sperre = 'der Link ' + $lp + ' ist nicht pruefbar (Ziel: ' + $ziel + '), und Defender koennte ihm folgen'
        } elseif ($l.IstOrdner -and $Lauf.MitDefender) {
            $zp = Get-WaechterLinkZielPruefung -LinkPfad $lp -Ziel ([string]$l.Ziel) -Typ ([string]$l.Typ)
            $innen = ($zp.Ok -and -not [string]::IsNullOrEmpty([string]$zp.Normiert) -and (Test-BibliothekenUnterPfad -Pfad ([string]$zp.Normiert) -Wurzeln @($Wurzel.Pfad)))
            if (-not $innen) { $sperre = 'der Ordner-Link ' + $lp + ' zeigt auf ' + $ziel + ' ausserhalb der Wurzel; Defender koennte ihm folgen, die eigene Pruefung hat den Inhalt dort nicht gesehen' }
        }
        if ($null -ne $sperre) {
            $Wurzel.DefenderGesperrt = $true
            if ($null -eq $Wurzel.SperrGrund) { $Wurzel.SperrGrund = $sperre }
        }
    }
    return ,$liste
}

function Get-BibliothekenMehrdeutigBefunde {
    param([Parameter(Mandatory = $true)]$Wurzel, [AllowNull()]$Eintraege, [Parameter(Mandatory = $true)]$Lauf)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $Eintraege) { return ,$liste }
    $o = [System.StringComparison]::Ordinal
    $ende = [char[]]@([char]0x2E, [char]0x20, [char]0x85, [char]0xA0)
    foreach ($e in $Eintraege) {
        if ($null -eq $e) { continue }
        $pfad = [string]$e.Pfad
        if ($pfad.Length -eq 0) { continue }
        $Lauf.Statistik.Mehrdeutig++
        $istOrdner = [bool]$e.IstOrdner
        $s = $pfad.LastIndexOf([char]'\')
        $name = [string]$e.Name
        if ($name.Length -eq 0) { $name = $pfad.Substring($s + 1) }
        $ordner = ''; if ($s -gt 0) { $ordner = $pfad.Substring(0, $s) }
        $zone = [int]$Wurzel.Zone
        if ($ordner.Length -gt 0) { $zone = Get-BibliothekenZone $ordner $Wurzel $Lauf }
        $grund = [string]$e.Grund
        if ($grund.Length -eq 0) { $grund = 'Weg nicht pruefbar, nicht geprueft (Name nicht eindeutig)' }
        $exakt = [string]$e.ExaktPfad
        $anzeigePfad = ConvertTo-WaechterAnzeigeText $pfad
        $anzeigeName = ConvertTo-WaechterAnzeigeText $name
        $nachbar = $name.TrimEnd($ende)
        $zusatz = ''
        if ($nachbar.Length -gt 0 -and -not [string]::Equals($nachbar, $name, $o)) { $zusatz = ' (hier "' + (ConvertTo-WaechterAnzeigeText $nachbar) + '")' }
        if ($istOrdner) {
            $titel = 'Ordner mit mehrdeutigem Namen (nicht durchsucht): ' + $anzeigeName
            $text = 'Der Ordner "' + $anzeigeName + '" in ' + (ConvertTo-WaechterAnzeigeText $ordner) + ' wurde nicht durchsucht: ' + $grund +
                '. Windows und .NET lassen dieses Zeichen am Namensende beim Oeffnen weg und wuerden ueber den Namen einen anderen Ordner oeffnen' + $zusatz +
                '. Pruefprogramme und viele Werkzeuge uebersehen solche Eintraege; so lassen sich Dateien verstecken. Der Inhalt des Ordners ist ungeprueft.'
        } else {
            $titel = 'Datei mit mehrdeutigem Namen (nicht geprueft): ' + $anzeigeName
            $text = 'Die Datei "' + $anzeigeName + '" in ' + (ConvertTo-WaechterAnzeigeText $ordner) + ' wurde nicht geoeffnet: ' + $grund +
                '. Windows und .NET lassen dieses Zeichen am Namensende beim Oeffnen weg und wuerden ueber den Namen eine andere Datei oeffnen' + $zusatz +
                '. Pruefprogramme und viele Werkzeuge uebersehen solche Eintraege; so lassen sich Dateien verstecken.'
        }
        $link = $null
        if ($null -ne $e.PSObject.Properties['IstLink'] -and $null -ne $e.IstLink) { $link = [bool]$e.IstLink }
        if ($true -eq $link) { $text += ' Der Eintrag ist ein Link; sein Ziel wurde nicht geprueft.' }
        if ($e.NurOnline) { $text += ' Der Eintrag liegt nur online.' }
        $typ = $null; if ($istOrdner) { $typ = 'Ordner' }
        $schluessel = $pfad
        $daten = @{ ExaktPfad = $exakt; IstOrdner = $istOrdner; Grund = $grund; Zone = $zone; NurOnline = [bool]$e.NurOnline }
        if ($null -ne $link) { $daten.IstLink = $link }
        $liste.Add((New-BibliothekenBefund -Kategorie 'Mehrdeutiger-Name' -Schwere 'Hoch' -Titel $titel -Beschreibung $text -Ort $anzeigePfad `
            -Wert $grund -Name $anzeigeName -Indikatoren @('mehrdeutiger-name') -Dateityp $typ -AktionDatei $false -Schluessel $schluessel -Daten $daten))
        $sperre = $null
        if ($istOrdner) { $sperre = 'der Ordner ' + $anzeigePfad + ' hat einen mehrdeutigen Namen und wurde nicht durchsucht; Links darin sind nicht geprueft, und Defender koennte ihnen folgen' }
        elseif ($true -eq $link) { $sperre = 'der Link ' + $anzeigePfad + ' hat einen mehrdeutigen Namen und wurde nicht geprueft, und Defender koennte ihm folgen' }
        elseif ($null -eq $link) { $sperre = 'der Name ' + $anzeigePfad + ' ist nicht eindeutig; ob dahinter ein Link liegt, ist ungeprueft, und Defender koennte ihm folgen' }
        if ($null -ne $sperre) {
            $Wurzel.DefenderGesperrt = $true
            if ($null -eq $Wurzel.SperrGrund) { $Wurzel.SperrGrund = $sperre }
        }
    }
    return ,$liste
}

function New-BibliothekenFund {
    param([Parameter(Mandatory = $true)]$Befund)
    $b = $Befund
    $aktion = @{ Typ = 'Keine' }
    if ($b.AktionDatei -and (Get-WaechterSchwereRang $b.Schwere) -ge (Get-WaechterSchwereRang 'Niedrig')) { $aktion = New-WaechterAktion -Typ Datei -Pfad $b.Ort }
    $p = @{ Modul = 'Bibliotheken'; Kategorie = $b.Kategorie; Schwere = $b.Schwere; Titel = $b.Titel; Beschreibung = $b.Beschreibung; Ort = $b.Ort
        Wert = $b.Wert; Empfehlung = $b.Empfehlung; Aktion = $aktion; Name = $b.Name; Indikatoren = [string[]]$b.Indikatoren; Punkte = [int]$b.Punkte
        Daten = $b.Daten }
    if (-not [string]::IsNullOrEmpty($b.Sha256)) { $p['Sha256'] = $b.Sha256 }
    if (-not [string]::IsNullOrEmpty($b.Signatur)) { $p['Signatur'] = $b.Signatur }
    if (-not [string]::IsNullOrEmpty($b.Signierer)) { $p['Signierer'] = $b.Signierer }
    if (-not [string]::IsNullOrEmpty($b.Dateityp)) { $p['Dateityp'] = $b.Dateityp }
    if ($b.Immer) { $p['OhneWhitelist'] = $true }
    return (New-WaechterFund @p)
}

function Add-BibliothekenSammel {
    param([Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)]$Wurzel, [Parameter(Mandatory = $true)]$Befund)
    $schluessel = [string]$Wurzel.Pfad + '|' + $Befund.Sammeln + '|' + $Befund.Kategorie
    $s = $null
    if (-not $Lauf.Sammel.TryGetValue($schluessel, [ref]$s)) {
        $s = [pscustomobject]@{ Wurzel = [string]$Wurzel.Pfad; Art = $Befund.Sammeln; Kategorie = $Befund.Kategorie; Anzahl = 0
            Pfade = [System.Collections.Generic.List[string]]::new() }
        $Lauf.Sammel[$schluessel] = $s
    }
    $s.Anzahl++
    $Lauf.Statistik.Gesammelt++
    if ($s.Pfade.Count -lt $script:BibliothekenMaxSammelPfade) {
        $p = [string]$Befund.Ort
        $basis = $s.Wurzel.TrimEnd([char]'\') + '\'
        if ($p.StartsWith($basis, [System.StringComparison]::OrdinalIgnoreCase)) { $p = $p.Substring($basis.Length) }
        $s.Pfade.Add($p)
    }
}

function Write-BibliothekenBefunde {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()]$Befunde, [Parameter(Mandatory = $true)]$Wurzel, [Parameter(Mandatory = $true)]$Lauf)
    $funde = [System.Collections.Generic.List[object]]::new()
    foreach ($b in $Befunde) {
        if ($null -eq $b) { continue }
        $gs = [string]$b.Schluessel; if ([string]::IsNullOrEmpty($gs)) { $gs = [string]$b.Ort }
        $schwere = [string]$b.Schwere
        if (-not $b.Immer -and $Lauf.MitGemeldet -and -not $Lauf.EigeneOrte.Contains($gs) -and
            (Test-WaechterGemeldet -Kontext $Lauf.Kontext -Art Datei -Schluessel $gs -Schwere $schwere)) { $Lauf.Statistik.SchonGemeldet++; continue }
        if (-not [string]::IsNullOrEmpty($b.Sammeln)) {
            $schluessel = [string]$Wurzel.Pfad + '|' + $b.Sammeln + '|' + $b.Kategorie
            $n = 0
            [void]$Lauf.Einzeln.TryGetValue($schluessel, [ref]$n)
            if ([string]::Equals($b.Sammeln, 'Ungeprueft', [System.StringComparison]::Ordinal) -or $n -ge $script:BibliothekenMaxInfoEinzeln) {
                Add-BibliothekenSammel -Lauf $Lauf -Wurzel $Wurzel -Befund $b
                if ($Lauf.MitGemeldet) {
                    [void]$Lauf.EigeneOrte.Add($gs)
                    [void](Register-WaechterGemeldet -Kontext $Lauf.Kontext -Art Datei -Schluessel $gs -Schwere $schwere)
                }
                continue
            }
            $Lauf.Einzeln[$schluessel] = $n + 1
        }
        $funde.Add((New-BibliothekenFund -Befund $b))
        $Lauf.Statistik.Funde++
        if ($Lauf.MitGemeldet) {
            [void]$Lauf.EigeneOrte.Add($gs)
            [void](Register-WaechterGemeldet -Kontext $Lauf.Kontext -Art Datei -Schluessel $gs -Schwere $schwere)
        }
    }
    return ,$funde
}

function Get-BibliothekenSammelBefunde {
    param([Parameter(Mandatory = $true)]$Lauf)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $Lauf.Sammel.Values) {
        $o = [System.StringComparison]::Ordinal
        $text = 'Weitere ' + $s.Anzahl + ' Dateien dieser Art in ' + $s.Wurzel + ' (nur zur Information).'
        if ([string]::Equals($s.Art, 'Vorkompiliert', $o)) {
            $text = 'Weitere ' + $s.Anzahl + ' fertig uebersetzte Programmdateien ohne gueltige Signatur und ohne Hinweis auf einen eigenen Build in ' + $s.Wurzel + ' (nur zur Information).'
        } elseif ([string]::Equals($s.Art, 'Ungeprueft', $o)) {
            $text = [string]$s.Anzahl + ' weitere fertig uebersetzte Programmdateien in ' + $s.Wurzel + ' wurden nicht einzeln auf ihre Signatur geprueft (Obergrenze von ' + $script:BibliothekenMaxSignaturPruefungen + ' Pruefungen je Wurzel). Die uebrigen Regeln (getarnte Programme, Zeichenketten, Packer, Importe) haben bei ihnen nichts gefunden.'
        } elseif ([string]::Equals($s.Art, 'NuGetSkript', $o)) {
            $text = 'Weitere ' + $s.Anzahl + ' NuGet-Pakete in ' + $s.Wurzel + ' bringen Skripte (init.ps1/install.ps1) ohne auffaellige Befehle mit (nur zur Information).'
        }
        $pfade = $s.Pfade.ToArray() -join '; '
        if ($s.Anzahl -gt $s.Pfade.Count) { $pfade = $pfade + '; ...' }
        $liste.Add((New-BibliothekenBefund -Kategorie $s.Kategorie -Schwere 'Info' -Titel (Get-BibliothekenTitel -Kategorie $s.Kategorie -Name ('weitere ' + $s.Anzahl + ' Dateien')) `
            -Beschreibung ($text + ' Dateien: ' + $pfade) -Ort $s.Wurzel -Wert ([string]$s.Anzahl + ' Dateien') -Name ('Sammelfund ' + $s.Art) `
            -Indikatoren @('sammelfund') -AktionDatei $false -Daten @{ Anzahl = $s.Anzahl; Art = $s.Art; Pfade = [string[]]$s.Pfade.ToArray() }))
    }
    return ,$liste
}

function Get-BibliothekenFehlerText {
    param([AllowNull()]$Fehler, [string]$Pfad)
    $meldung = ''; $stelle = ''
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) {
        $ex = Get-WaechterInnererFehler $Fehler.Exception
        if ($null -ne $ex) { $meldung = [string]$ex.Message }
        $ii = $Fehler.InvocationInfo
        if ($null -ne $ii -and $ii.ScriptLineNumber -gt 0) {
            $datei = ''
            if (-not [string]::IsNullOrEmpty([string]$ii.ScriptName)) { $datei = [string]$ii.ScriptName; $datei = $datei.Substring($datei.LastIndexOf([char]'\') + 1) + ', ' }
            $stelle = ' (' + $datei + 'Zeile ' + $ii.ScriptLineNumber + ')'
        }
    } elseif ($Fehler -is [System.Exception]) {
        $meldung = [string](Get-WaechterInnererFehler $Fehler).Message
    } elseif ($null -ne $Fehler) { $meldung = [string]$Fehler }
    if (([string]$meldung).Trim($script:WaechterAsciiLeerraum).Length -eq 0) { $meldung = 'unbekannter Fehler' }
    $text = $meldung
    if (-not [string]::IsNullOrEmpty($Pfad) -and $meldung.IndexOf($Pfad, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { $text = $Pfad + ': ' + $meldung }
    return ($text + $stelle)
}

function Write-BibliothekenElementFehler {
    param([Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][string]$Pruefung, [AllowNull()]$Fehler, [string]$Pfad)
    $text = Get-BibliothekenFehlerText -Fehler $Fehler -Pfad $Pfad
    $Lauf.Statistik.ElementFehler++
    try { Write-WaechterElementFehler -Kontext $Lauf.Kontext -Pruefung $Pruefung -Fehler $text -ErrorAction Stop }
    catch {
        if ($Lauf.ElementFehler.Add($Pruefung)) {
            Write-WaechterStatus -Typ Warnung ($Pruefung + ': Ein Eintrag liess sich nicht auswerten und wurde uebersprungen: ' + $text +
                ' [Write-WaechterElementFehler: ' + (Get-BibliothekenFehlerText -Fehler $_) + '].')
        }
    }
}

function Add-BibliothekenDateiFehler {
    param([Parameter(Mandatory = $true)]$Lauf, [string]$Pfad, $Fehler)
    $ex = $Fehler
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) { $ex = $Fehler.Exception }
    $e = $null
    if ($ex -is [System.Exception]) { $e = Get-WaechterInnererFehler $ex }
    $text = Get-BibliothekenFehlerText -Fehler $Fehler -Pfad $Pfad
    if ($e -is [System.IO.IOException] -or $e -is [System.UnauthorizedAccessException] -or $e -is [System.Security.SecurityException]) {
        $Lauf.Statistik.DateiFehler++
        if ($Lauf.LeseFehler.Count -lt 5) { $Lauf.LeseFehler.Add($text) }
        Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: Dateien lesen' -Fehler $Fehler -Pfad $Pfad
    } else {
        $Lauf.Statistik.PruefFehler++
        $meldung = $Fehler
        if (Test-WaechterZeitlimitFehler $Fehler) {
            $text = 'Zeitlimit der Mustersuche abgelaufen, Datei nicht vollstaendig geprueft: ' + $text
            $meldung = $text
        }
        if ($Lauf.PruefFehler.Count -lt 5) { $Lauf.PruefFehler.Add($text) }
        Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: Dateien pruefen' -Fehler $meldung -Pfad $Pfad
    }
}

function Add-BibliothekenOrdnerHinweise {
    param([Parameter(Mandatory = $true)]$Lauf, [AllowNull()][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise)
    if ($null -eq $Hinweise) { return }
    foreach ($h in $Hinweise) {
        if (-not $Lauf.Warnungen.Contains($h) -and -not $script:BibliothekenWurzelHinweise.Contains($h)) { $Lauf.Warnungen.Add($h) }
    }
}

function Get-BibliothekenBenutzerNuGetBefunde {
    param([Parameter(Mandatory = $true)]$Lauf, $Wurzeln)
    $liste = [System.Collections.Generic.List[object]]::new()
    $pfade = [System.Collections.Generic.List[string]]::new()
    if ($null -eq $script:BibliothekenNuGetBenutzerPfadTest) {
        $hinweise = [System.Collections.Generic.List[string]]::new()
        foreach ($ad in (Get-BibliothekenBenutzerOrdner -Art 'ApplicationData' -Hinweise $hinweise)) { $pfade.Add([System.IO.Path]::Combine($ad, 'NuGet', 'NuGet.Config')) }
        Add-BibliothekenOrdnerHinweise -Lauf $Lauf -Hinweise $hinweise
    } elseif (([string]$script:BibliothekenNuGetBenutzerPfadTest).Length -gt 0) { $pfade.Add([string]$script:BibliothekenNuGetBenutzerPfadTest) }
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($pfad in $pfade) {
        $pr = Get-WaechterNetzwerkPruefung -Pfad $pfad
        if (-not $pr.Ok) { $Lauf.Warnungen.Add('Benutzerweite NuGet.Config ' + (ConvertTo-WaechterAnzeigeText $pfad) + ' nicht geprueft: ' + [string]$pr.Grund); continue }
        if (-not $pr.Existiert) { continue }
        if ($pr.NurOnline) { $Lauf.Statistik.NurOnline++; continue }
        $n = [string]$pr.Normiert
        if (-not $gesehen.Add($n)) { continue }
        if ($null -ne $Wurzeln -and (Test-BibliothekenUnterPfad -Pfad $n -Wurzeln $Wurzeln)) { continue }
        try {
            $fi = [System.IO.FileInfo]::new($n)
            if ($fi.Exists) {
                $eintrag = [pscustomobject]@{ Datei = $fi; Zone = 0; Wurzel = (New-BibliothekenWurzel -Pfad $fi.DirectoryName) }
                $s = New-BibliothekenLeseStrom -Pfad $n
                try { foreach ($b in (Get-BibliothekenNuGetConfigBefunde -Eintrag $eintrag -Lauf $Lauf -Strom $s -ErrorAction Stop)) { $liste.Add($b) } } finally { $s.Dispose() }
            }
        } catch { Add-BibliothekenDateiFehler -Lauf $Lauf -Pfad $n -Fehler $_ }
    }
    return ,$liste
}

function Get-BibliothekenPythonBasis {
    param([AllowNull()][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise,
          [AllowNull()][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Ordnerhinweise)
    $sf = [System.Environment+SpecialFolder]
    $windows = [Environment]::GetFolderPath($sf::Windows)
    $laufwerk = $null
    if (-not [string]::IsNullOrEmpty($windows)) { $laufwerk = [System.IO.Path]::GetPathRoot($windows) }
    $gemeinsam = Get-WaechterGemeinsamerOrdner -Art 'ProgramData'
    if ([string]::IsNullOrEmpty($gemeinsam)) {
        $gemeinsam = $null
        if ($null -ne $Hinweise) { $Hinweise.Add('ProgramData (in ProfileList nicht ermittelbar, dort nicht gesucht)') }
    }
    $oh = $Ordnerhinweise
    if ($null -eq $oh) { $oh = [System.Collections.Generic.List[string]]::new() }
    $lokal = Get-BibliothekenBenutzerOrdner -Art 'LocalApplicationData' -Hinweise $oh
    $roaming = Get-BibliothekenBenutzerOrdner -Art 'ApplicationData' -Hinweise $oh
    return @{
        Profil = [Environment]::GetFolderPath($sf::UserProfile); Lokal = [string[]]$lokal.ToArray()
        Roaming = [string[]]$roaming.ToArray(); Programme = [Environment]::GetFolderPath($sf::ProgramFiles)
        Programme86 = [Environment]::GetFolderPath($sf::ProgramFilesX86); Gemeinsam = $gemeinsam
        Laufwerk = $laufwerk
    }
}

function Get-BibliothekenPythonRegistryPfade {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise,
          [AllowNull()][System.Collections.Generic.List[string]]$Notizen,
          [ValidateNotNullOrEmpty()][string]$Unterschluessel = 'Software\Python', [switch]$NurBenutzer)
    $liste = [System.Collections.Generic.List[string]]::new()
    $ansichten = @(
        @([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Default),
        @([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64),
        @([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry32))
    if ($NurBenutzer) { $ansichten = @(, @([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Default)) }
    $roh = [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
    $kuerzen = [char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32, [char]34)
    foreach ($a in $ansichten) {
        $basis = $null; $python = $null
        try {
            $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey($a[0], $a[1])
            $python = $basis.OpenSubKey($Unterschluessel, $false)
            if ($null -eq $python) { continue }
            foreach ($firma in $python.GetSubKeyNames()) {
                $fk = $python.OpenSubKey($firma, $false)
                if ($null -eq $fk) { continue }
                try {
                    foreach ($tag in $fk.GetSubKeyNames()) {
                        $ik = $fk.OpenSubKey($tag + '\InstallPath', $false)
                        if ($null -eq $ik) { continue }
                        try {
                            $w = $ik.GetValue('', $null, $roh)
                            if ($w -isnot [string]) { continue }
                            $art = 'Unknown'
                            try { $art = [string]$ik.GetValueKind('') } catch { $art = 'Unknown' }
                            $w = $w.Trim($kuerzen)
                            if ($w.Length -eq 0) { continue }
                            $modus = 'Unklar'; if ([string]::Equals($art, 'ExpandString', [System.StringComparison]::Ordinal)) { $modus = 'Ja' }
                            $lesarten = Get-BibliothekenLesarten -Text $w -Ersetzen $modus
                            if ($lesarten.Rest -and $null -ne $Notizen) { $Notizen.Add('Registry ' + $firma + '\' + $tag + '\InstallPath (' + $w + ')') }
                            foreach ($t in $lesarten.Texte) {
                                $t = $t.Trim($kuerzen)
                                if ($t.Length -gt 0 -and -not $liste.Contains($t)) { $liste.Add($t) }
                            }
                        } finally { $ik.Dispose() }
                    }
                } finally { $fk.Dispose() }
            }
        } catch {
            $Hinweise.Add('Registry ' + [string]$a[0] + '\' + $Unterschluessel + ' nicht lesbar: ' + [string](Get-WaechterInnererFehler $_.Exception).Message)
        } finally {
            if ($null -ne $python) { $python.Dispose() }
            if ($null -ne $basis) { $basis.Dispose() }
        }
    }
    return ,$liste
}

function Find-BibliothekenPythonOrte {
    param([Parameter(Mandatory = $true)][hashtable]$Basis, [AllowNull()][string[]]$Installationen,
          [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise)
    $liste = [System.Collections.Generic.List[object]]::new()
    $ort = {
        param([string]$Pfad, [string]$Herkunft)
        if (-not [string]::IsNullOrEmpty($Pfad)) { $liste.Add([pscustomobject]@{ Pfad = $Pfad; Herkunft = $Herkunft }) }
    }
    $wurzel = {
        param([string]$Ordner, [string]$Herkunft)
        if ([string]::IsNullOrEmpty($Ordner)) { return }
        & $ort $Ordner $Herkunft
        & $ort ([System.IO.Path]::Combine($Ordner, 'Lib', 'site-packages')) $Herkunft
    }
    $unter = {
        param([string]$Ordner, [string]$Muster)
        if ([string]::IsNullOrEmpty($Ordner)) { return ,([string[]]@()) }
        return ,([string[]](Get-BibliothekenUnterordner -Pfad $Ordner -Muster $Muster -Hinweise $Hinweise).ToArray())
    }
    $pfad = {
        param($A, [string]$B)
        foreach ($x in $A) { if (-not [string]::IsNullOrEmpty([string]$x)) { [System.IO.Path]::Combine([string]$x, $B) } }
    }
    $profil = [string]$Basis['Profil']; $lokal = $Basis['Lokal']; $roaming = $Basis['Roaming']
    $pf = [string]$Basis['Programme']; $pf86 = [string]$Basis['Programme86']; $gemeinsam = [string]$Basis['Gemeinsam']; $lw = [string]$Basis['Laufwerk']
    foreach ($i in @($Installationen)) { if (([string]$i).Trim($script:WaechterAsciiLeerraum).Length -gt 0) { & $wurzel $i 'Python-Installation' } }
    foreach ($b in @((& $pfad $lokal 'Programs\Python'); $pf; $pf86; $lw)) { foreach ($d in (& $unter $b 'Python*')) { & $wurzel $d 'Python-Installation' } }
    $vs = & $pfad $pf86 'Microsoft Visual Studio\Shared'
    foreach ($muster in @('Python*', 'Anaconda*', 'Miniconda*')) { foreach ($d in (& $unter $vs $muster)) { & $wurzel $d 'Python-Installation' } }
    foreach ($d in (& $unter (& $pfad $profil '.pyenv\pyenv-win\versions') '*')) { & $wurzel $d 'Python-Installation' }
    foreach ($b in @(& $pfad $roaming 'uv\python')) { foreach ($d in (& $unter $b '*')) { & $wurzel $d 'Python-Installation' } }
    foreach ($b in @($profil; $lokal; $gemeinsam; $lw)) {
        foreach ($muster in @('anaconda*', 'miniconda*', 'miniforge*', 'mambaforge*')) {
            foreach ($d in (& $unter $b $muster)) {
                & $wurzel $d 'conda'
                foreach ($e in (& $unter ([System.IO.Path]::Combine($d, 'envs')) '*')) { & $wurzel $e 'conda' }
            }
        }
    }
    foreach ($e in (& $unter (& $pfad $profil '.conda\envs') '*')) { & $wurzel $e 'conda' }
    foreach ($b in @(& $pfad $roaming 'Python')) { foreach ($d in (& $unter $b 'Python*')) { & $ort ([System.IO.Path]::Combine($d, 'site-packages')) 'Benutzer-site' } }
    foreach ($b in @(& $pfad $lokal 'Packages')) {
        foreach ($p in (& $unter $b 'PythonSoftwareFoundation.Python.*')) {
            foreach ($d in (& $unter ([System.IO.Path]::Combine($p, 'LocalCache', 'local-packages')) 'Python*')) { & $ort ([System.IO.Path]::Combine($d, 'site-packages')) 'Benutzer-site' }
        }
    }
    foreach ($b in @((& $pfad $profil '.virtualenvs'); (& $pfad $profil 'Envs'); (& $pfad $lokal 'pypoetry\Cache\virtualenvs'); (& $pfad $profil 'pipx\venvs');
            (& $pfad $profil '.local\pipx\venvs'); (& $pfad $lokal 'pipx\pipx\venvs'); (& $pfad $lokal 'pdm\pdm\venvs'); (& $pfad $roaming 'uv\tools'))) {
        foreach ($d in (& $unter $b '*')) { & $wurzel $d 'venv' }
    }
    foreach ($b in @((& $pfad $profil 'pipx\shared'); (& $pfad $profil '.local\pipx\shared'); (& $pfad $lokal 'pipx\pipx\shared'))) { & $wurzel $b 'venv' }
    foreach ($b in @(& $pfad $lokal 'hatch\env\virtual')) { foreach ($h in (& $unter $b '*')) { foreach ($d in (& $unter $h '*')) { & $wurzel $d 'venv' } } }
    return ,$liste
}

function Get-BibliothekenPythonFunde {
    param([Parameter(Mandatory = $true)]$Lauf, $Wurzeln, [Nullable[int]]$Prozent = $null)
    $funde = [System.Collections.Generic.List[object]]::new()
    $hinweise = [System.Collections.Generic.List[string]]::new()
    $notizen = [System.Collections.Generic.List[string]]::new()
    $kandidaten = [System.Collections.Generic.List[object]]::new()
    if ($null -ne $script:BibliothekenPythonOrteTest) {
        foreach ($k in @($script:BibliothekenPythonOrteTest)) {
            if (([string]$k).Trim($script:WaechterAsciiLeerraum).Length -gt 0) { $kandidaten.Add([pscustomobject]@{ Pfad = [string]$k; Herkunft = 'vorgegeben' }) }
        }
    } else {
        $installationen = Get-BibliothekenPythonRegistryPfade -Hinweise $hinweise -Notizen $notizen
        $ordnerhinweise = [System.Collections.Generic.List[string]]::new()
        $basis = Get-BibliothekenPythonBasis -Hinweise $hinweise -Ordnerhinweise $ordnerhinweise
        Add-BibliothekenOrdnerHinweise -Lauf $Lauf -Hinweise $ordnerhinweise
        foreach ($k in (Find-BibliothekenPythonOrte -Basis $basis -Installationen ([string[]]$installationen.ToArray()) -Hinweise $hinweise)) { $kandidaten.Add($k) }
    }
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($k in $kandidaten) {
        $p = [string]$k.Pfad
        $pr = Get-WaechterNetzwerkPruefung -Pfad $p
        if (-not $pr.Ok) { $hinweise.Add((ConvertTo-WaechterAnzeigeText $p) + ' (' + [string]$pr.Grund + ')'); continue }
        if (-not $pr.Existiert) { continue }
        $n = [string]$pr.Normiert
        if ($n.Length -gt 3 -and $n.EndsWith('\', [System.StringComparison]::Ordinal)) { $n = $n.TrimEnd([char]'\') }
        if (-not [System.IO.Directory]::Exists($n)) { continue }
        if (-not $gesehen.Add($n)) { continue }
        if ($null -ne $Wurzeln -and (Test-BibliothekenUnterPfad -Pfad $n -Wurzeln $Wurzeln)) { continue }
        $Lauf.Statistik.PythonOrte++
        Write-BibliothekenFortschritt -Lauf $Lauf -Text ('Bibliotheken: Python-Ort ' + $n) -Prozent $Prozent
        $erg = $null
        try { $erg = Get-WaechterDateien -Wurzeln @($n) -Erweiterungen @('.pth') -MaxTiefe 0 -ErrorAction Stop }
        catch { Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: Python-Pfaddateien' -Fehler $_ -Pfad $n; continue }
        if ($null -eq $erg -or $null -eq $erg.PSObject.Properties['Dateien']) { continue }
        $w = New-BibliothekenWurzel -Pfad $n -Zone 64 -Art 'Python'
        $Lauf.Statistik.NurOnline += $erg.NurOnline
        $Lauf.Statistik.OrdnerFehler += $erg.OrdnerFehler
        foreach ($x in (Write-BibliothekenBefunde -Befunde (Add-BibliothekenLinkBefunde -Wurzel $w -Links $erg.Links -Lauf $Lauf) -Wurzel $w -Lauf $Lauf)) { $funde.Add($x) }
        $mehr = $null; if ($null -ne $erg.PSObject.Properties['Mehrdeutig']) { $mehr = $erg.Mehrdeutig }
        foreach ($x in (Write-BibliothekenBefunde -Befunde (Get-BibliothekenMehrdeutigBefunde -Wurzel $w -Eintraege $mehr -Lauf $Lauf) -Wurzel $w -Lauf $Lauf)) { $funde.Add($x) }
        foreach ($fi in $erg.Dateien) {
            if (-not $fi.Name.EndsWith('.pth', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            if ($fi.Length -le 0) { $Lauf.Statistik.Leer++; continue }
            $befunde = $null
            try {
                $s = New-BibliothekenLeseStrom -Pfad $fi.FullName
                try { $befunde = Get-BibliothekenPthBefunde -Datei $fi -Strom $s -Lauf $Lauf -Herkunft ([string]$k.Herkunft) -ErrorAction Stop } finally { $s.Dispose() }
            } catch { Add-BibliothekenDateiFehler -Lauf $Lauf -Pfad $fi.FullName -Fehler $_ }
            if ($null -ne $befunde -and $befunde.Count -gt 0) {
                foreach ($x in (Write-BibliothekenBefunde -Befunde $befunde -Wurzel $w -Lauf $Lauf)) { $funde.Add($x) }
            }
        }
    }
    if ($hinweise.Count -gt 0) {
        $bsp = [System.Collections.Generic.List[string]]::new()
        foreach ($h in $hinweise) { if ($bsp.Count -ge 3) { break }; $bsp.Add($h) }
        $mehrText = ''; if ($hinweise.Count -gt $bsp.Count) { $mehrText = '; ...' }
        $Lauf.Warnungen.Add('Python-Orte: ' + $hinweise.Count + ' Ordner bzw. Eintraege nicht geprueft: ' + ($bsp.ToArray() -join '; ') + $mehrText + '.')
    }
    if ($notizen.Count -gt 0) {
        $bsp = [System.Collections.Generic.List[string]]::new()
        foreach ($h in $notizen) { if ($bsp.Count -ge 3) { break }; $bsp.Add($h) }
        $mehrText = ''; if ($notizen.Count -gt $bsp.Count) { $mehrText = '; ...' }
        $Lauf.Warnungen.Add('Python-Orte: In ' + $notizen.Count + ' Registry-Werten steht nach einmal Ersetzen noch ein Prozentzeichen (verschachtelte oder nicht gesetzte Umgebungsvariable); gesucht wurde der Ordner so, wie er dann dasteht: ' + ($bsp.ToArray() -join '; ') + $mehrText + '.')
    }
    return ,$funde
}

function Get-BibliothekenMpCmdRunPfad {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Hinweise)
    if ($null -ne $script:BibliothekenDefenderPfadTest) {
        if ([string]::IsNullOrEmpty([string]$script:BibliothekenDefenderPfadTest)) { return $null }
        return [string]$script:BibliothekenDefenderPfadTest
    }
    $kandidaten = [System.Collections.Generic.List[string]]::new()
    $daten = Get-WaechterGemeinsamerOrdner -Art 'ProgramData'
    if ([string]::IsNullOrEmpty($daten)) { $Hinweise.Add('Der ProgramData-Ordner ist in ProfileList nicht ermittelbar; die Plattformordner wurden nicht durchsucht.') }
    else {
        $versionen = [System.Collections.Generic.List[object]]::new()
        $rx = New-BibliothekenRegex -Muster '^([0-9]{1,9})\.([0-9]{1,9})\.([0-9]{1,9})\.([0-9]{1,9})(?:-([0-9]{1,9}))?$'
        foreach ($d in (Get-BibliothekenUnterordner -Pfad ([System.IO.Path]::Combine($daten, 'Microsoft', 'Windows Defender', 'Platform')) -Muster '*' -Hinweise $Hinweise)) {
            $mt = $rx.Match($d.Substring($d.LastIndexOf([char]'\') + 1))
            if (-not $mt.Success) { continue }
            $teile = New-Object long[] 5
            for ($i = 0; $i -lt 5; $i++) { if ($mt.Groups[$i + 1].Success) { $teile[$i] = [long]::Parse($mt.Groups[$i + 1].Value, [System.Globalization.CultureInfo]::InvariantCulture) } }
            $versionen.Add([pscustomobject]@{ Pfad = $d; Teile = $teile })
        }
        $versionen.Sort([System.Comparison[object]]{
            param($a, $b)
            for ($i = 0; $i -lt 5; $i++) { $c = $b.Teile[$i].CompareTo($a.Teile[$i]); if ($c -ne 0) { return $c } }
            return 0
        })
        foreach ($v in $versionen) { $kandidaten.Add([System.IO.Path]::Combine($v.Pfad, 'MpCmdRun.exe')) }
    }
    $pf = [Environment]::GetFolderPath([System.Environment+SpecialFolder]::ProgramFiles)
    if (-not [string]::IsNullOrEmpty($pf)) { $kandidaten.Add([System.IO.Path]::Combine($pf, 'Windows Defender', 'MpCmdRun.exe')) }
    foreach ($k in $kandidaten) {
        $pr = Get-WaechterNetzwerkPruefung -Pfad $k
        if (-not $pr.Ok) { $Hinweise.Add('MpCmdRun.exe unter ' + $k + ' nicht verwendet: ' + [string]$pr.Grund); continue }
        if (-not $pr.Existiert -or $pr.NurOnline) { continue }
        if ([System.IO.File]::Exists([string]$pr.Normiert)) { return [string]$pr.Normiert }
    }
    return $null
}

function Get-BibliothekenDefenderArgumente {
    param([Parameter(Mandatory = $true)][string]$Wurzel)
    if ($Wurzel.IndexOf([char]'"') -ge 0) { return $null }
    $p = $Wurzel
    if ($p.EndsWith('\', [System.StringComparison]::Ordinal)) { $p = $p + '\' }
    return ('-Scan -ScanType 3 -File "' + $p + '" -DisableRemediation')
}

function Invoke-BibliothekenDefenderLauf {
    param([Parameter(Mandatory = $true)][string]$Programm, [Parameter(Mandatory = $true)][string]$Argumente, [string]$Text, [Parameter(Mandatory = $true)]$Lauf)
    $script:BibliothekenDefenderAufrufe.Add($Argumente)
    $erg = [pscustomobject]@{ ExitCode = $null; Ausgabe = ''; Zeitueberschreitung = $false; Fehler = $null; AbbruchFehler = $null }
    if ($null -ne $script:BibliothekenDefenderAusgabeTest) {
        $erg.ExitCode = [int]$script:BibliothekenDefenderExitTest
        $erg.Ausgabe = [string]$script:BibliothekenDefenderAusgabeTest
        return $erg
    }
    $si = New-Object System.Diagnostics.ProcessStartInfo
    $si.FileName = $Programm
    $si.Arguments = $Argumente
    $si.UseShellExecute = $false
    $si.CreateNoWindow = $true
    $si.RedirectStandardOutput = $true
    $si.RedirectStandardError = $true
    $si.WorkingDirectory = [Environment]::SystemDirectory
    $p = $null
    try {
        $p = [System.Diagnostics.Process]::Start($si)
        $aus = $p.StandardOutput.ReadToEndAsync()
        $fehl = $p.StandardError.ReadToEndAsync()
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        while (-not $p.WaitForExit(1000)) {
            Write-BibliothekenFortschritt -Lauf $Lauf -Text $Text -Prozent $null
            if ($uhr.Elapsed.TotalSeconds -ge $script:BibliothekenDefenderZeitlimitSek) {
                $erg.Zeitueberschreitung = $true
                try { $p.Kill() } catch { if (-not $p.HasExited) { $erg.AbbruchFehler = $_ } }
                break
            }
        }
        [void]$p.WaitForExit(5000)
        $ausgabe = ''
        if ($aus.Wait(5000)) { $ausgabe = [string]$aus.Result }
        if ($fehl.Wait(2000)) { $ausgabe = $ausgabe + "`n" + [string]$fehl.Result }
        $erg.Ausgabe = $ausgabe
        if ($p.HasExited -and -not $erg.Zeitueberschreitung) { $erg.ExitCode = $p.ExitCode }
    } catch {
        $erg.Fehler = (Get-WaechterInnererFehler $_.Exception).Message
    } finally {
        if ($null -ne $p) {
            try { if (-not $p.HasExited) { $p.Kill() } } catch { if ($null -eq $erg.AbbruchFehler) { $erg.AbbruchFehler = $_ } }
            $p.Dispose()
        }
    }
    return $erg
}

function ConvertFrom-BibliothekenDefenderAusgabe {
    param([AllowNull()][string]$Ausgabe)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ([string]::IsNullOrEmpty($Ausgabe)) { return ,$liste }
    $m = $script:BibliothekenMuster
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $bedrohung = $null; $mitDatei = $false
    foreach ($zeile in $Ausgabe.Split([char[]]@([char]13, [char]10), [System.StringSplitOptions]::RemoveEmptyEntries)) {
        $t = $m.DefenderBedrohung.Match($zeile)
        if ($t.Success) {
            if ($null -ne $bedrohung -and -not $mitDatei -and $gesehen.Add($bedrohung + '|')) { $liste.Add([pscustomobject]@{ Name = $bedrohung; Pfad = $null; Innen = $null }) }
            $bedrohung = $t.Groups[1].Value; $mitDatei = $false
            continue
        }
        if ($null -eq $bedrohung) { continue }
        $d = $m.DefenderDatei.Match($zeile)
        if (-not $d.Success) { continue }
        $pfad = $d.Groups[1].Value; $innen = $null
        $pfeil = $pfad.IndexOf('->', [System.StringComparison]::Ordinal)
        if ($pfeil -gt 0) { $innen = $pfad.Substring($pfeil + 2); $pfad = $pfad.Substring(0, $pfeil) }
        $pfad = $pfad.Trim([char[]]@([char]32, [char]9, [char]34))
        $mitDatei = $true
        if ($gesehen.Add($bedrohung + '|' + $pfad)) { $liste.Add([pscustomobject]@{ Name = $bedrohung; Pfad = $pfad; Innen = $innen }) }
    }
    if ($null -ne $bedrohung -and -not $mitDatei -and $gesehen.Add($bedrohung + '|')) { $liste.Add([pscustomobject]@{ Name = $bedrohung; Pfad = $null; Innen = $null }) }
    return ,$liste
}

function Get-BibliothekenDefenderBefunde {
    param([Parameter(Mandatory = $true)]$Wurzel, [Parameter(Mandatory = $true)][AllowEmptyCollection()]$Treffer)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($t in $Treffer) {
        $ort = [string]$Wurzel.Pfad; $aktion = $false
        $pfad = [string]$t.Pfad
        $mitPfad = ($pfad.Trim($script:WaechterAsciiLeerraum).Length -gt 0)
        if ($mitPfad) {
            $ort = $pfad
            $pr = Get-WaechterNetzwerkPruefung -Pfad $pfad
            if ($pr.Ok -and $pr.Existiert -and -not $pr.NurOnline) {
                if ([System.IO.File]::Exists([string]$pr.Normiert)) { $ort = [string]$pr.Normiert; $aktion = $true }
            }
        }
        $text = 'Windows Defender meldet in ' + $Wurzel.Pfad + ' die Bedrohung "' + $t.Name + '"'
        if ($mitPfad) { $text = $text + ' in der Datei ' + (ConvertTo-WaechterAnzeigeText $pfad) }
        if (-not [string]::IsNullOrEmpty([string]$t.Innen)) { $text = $text + ' (im Archiv: ' + [string]$t.Innen + ')' }
        $text = $text + '. Defender hat nur geprueft und nichts veraendert.'
        $wert = [string]$t.Name; if (-not [string]::IsNullOrEmpty([string]$t.Innen)) { $wert = $wert + ' (' + [string]$t.Innen + ')' }
        $liste.Add((New-BibliothekenBefund -Kategorie 'Defender-Treffer' -Schwere 'Kritisch' -Titel (Get-BibliothekenTitel -Kategorie 'Defender-Treffer' -Name ([string]$t.Name)) `
            -Beschreibung $text -Ort $ort -Wert $wert -Name ([string]$t.Name) -Indikatoren @('defender') -Punkte 100 -AktionDatei $aktion -Immer $true `
            -Daten @{ Wurzel = [string]$Wurzel.Pfad; Innen = [string]$t.Innen }))
    }
    return ,$liste
}

function Invoke-BibliothekenDefender {
    param([Parameter(Mandatory = $true)]$Wurzeln, [Parameter(Mandatory = $true)]$Lauf)
    $funde = [System.Collections.Generic.List[object]]::new()
    $hinweise = [System.Collections.Generic.List[string]]::new()
    $programm = Get-BibliothekenMpCmdRunPfad -Hinweise $hinweise
    foreach ($h in $hinweise) { Write-WaechterStatus -Typ Warnung ('Windows Defender: ' + $h) }
    if ([string]::IsNullOrEmpty($programm)) {
        Write-WaechterStatus -Typ Warnung 'Windows Defender (MpCmdRun.exe) wurde nicht gefunden; die Defender-Pruefung entfaellt.'
        return ,$funde
    }
    if ($null -eq $script:BibliothekenDefenderAusgabeTest) {
        $sig = Get-WaechterSignatur -Pfad $programm
        if (-not ($sig.IstGueltig -and $sig.IstMicrosoft)) {
            Write-WaechterStatus -Typ Warnung ('MpCmdRun.exe (' + $programm + ') ist nicht gueltig von Microsoft signiert (' + [string]$sig.Status + '); die Defender-Pruefung entfaellt.')
            return ,$funde
        }
    }
    foreach ($w in $Wurzeln) {
        if ($w.DefenderGesperrt) {
            Write-WaechterStatus -Typ Warnung ('Windows Defender prueft ' + $w.Pfad + ' nicht: ' + [string]$w.SperrGrund + '.')
            continue
        }
        $argumente = Get-BibliothekenDefenderArgumente -Wurzel $w.Pfad
        if ($null -eq $argumente) { Write-WaechterStatus -Typ Warnung ('Windows Defender prueft ' + $w.Pfad + ' nicht: der Pfad enthaelt ein Anfuehrungszeichen.'); continue }
        $Lauf.Statistik.DefenderWurzeln++
        $text = 'Windows Defender prueft ' + $w.Pfad + ' (nur pruefen, nichts veraendern) ...'
        Write-BibliothekenFortschritt -Lauf $Lauf -Text $text -Prozent $null -Erzwingen
        $r = Invoke-BibliothekenDefenderLauf -Programm $programm -Argumente $argumente -Text $text -Lauf $Lauf
        if ($null -ne $r.AbbruchFehler) {
            Write-BibliothekenElementFehler -Lauf $Lauf -Pruefung 'Bibliotheken: Windows Defender beenden' -Fehler $r.AbbruchFehler -Pfad $w.Pfad
        }
        if ($null -ne $r.Fehler) { Write-WaechterStatus -Typ Warnung ('Windows Defender konnte ' + $w.Pfad + ' nicht pruefen: ' + $r.Fehler); continue }
        $treffer = ConvertFrom-BibliothekenDefenderAusgabe -Ausgabe $r.Ausgabe
        $Lauf.Statistik.DefenderTreffer += $treffer.Count
        if ($r.Zeitueberschreitung) {
            Write-WaechterStatus -Typ Warnung ('Windows Defender hat ' + $w.Pfad + ' nicht innerhalb von ' + [int]($script:BibliothekenDefenderZeitlimitSek / 60) + ' Minuten geprueft; die Pruefung wurde abgebrochen.')
        } elseif ($r.ExitCode -ne 0 -and $treffer.Count -eq 0) {
            $zeilen = $r.Ausgabe.Split([char[]]@([char]13, [char]10), [System.StringSplitOptions]::RemoveEmptyEntries)
            $letzte = ''; if ($zeilen.Length -gt 0) { $letzte = $zeilen[$zeilen.Length - 1].Trim([char[]]@([char]32, [char]9)) }
            Write-WaechterStatus -Typ Warnung ('Windows Defender ist nicht verfuegbar, ausgeschaltet oder meldet einen Fehler (Code ' + [string]$r.ExitCode + ') fuer ' + $w.Pfad + ': ' + (Get-WaechterKurztext $letzte 200))
        }
        foreach ($f in (Write-BibliothekenBefunde -Befunde (Get-BibliothekenDefenderBefunde -Wurzel $w -Treffer $treffer) -Wurzel $w -Lauf $Lauf)) { $funde.Add($f) }
    }
    return ,$funde
}

function Invoke-WaechterBibliotheken {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Kontext)
    New-BibliothekenMuster
    $m = $script:BibliothekenMuster
    $o = [System.StringComparison]::Ordinal
    $lauf = New-BibliothekenLauf -Kontext $Kontext
    try {
        $kandidaten = [System.Collections.Generic.List[string]]::new()
        foreach ($p in (Get-BibliothekenKontextListe -Kontext $Kontext -Name 'BibliotheksWurzeln')) { $kandidaten.Add($p) }
        $projektPfade = Get-BibliothekenKontextListe -Kontext $Kontext -Name 'ProjektPfade'
        if ([string]::Equals([string](Get-BibliothekenKontextWert -Kontext $Kontext -Name 'Modus'), 'KomplettScan', $o)) {
            foreach ($p in $projektPfade) { $kandidaten.Add($p) }
        }
        $hinweise = [System.Collections.Generic.List[string]]::new()
        $eintraege = Resolve-BibliothekenWurzeln -Kandidaten $kandidaten -Hinweise $hinweise
        foreach ($h in $hinweise) {
            if (-not $script:BibliothekenWurzelHinweise.Contains($h)) { Write-WaechterStatus -Typ Warnung $h }
        }
        $wurzeln = [System.Collections.Generic.List[object]]::new()
        $pfade = [System.Collections.Generic.List[string]]::new()
        foreach ($e in $eintraege) {
            if (Test-BibliothekenUnterPfad -Pfad $e.Pfad -Wurzeln $pfade) { continue }
            $pfade.Add($e.Pfad)
            $zone = 64
            if ([string]::Equals([string]$e.Art, 'Projekt', $o)) { $zone = 32; $lauf.ProjektWurzeln.Add($e.Pfad) }
            $wurzeln.Add((New-BibliothekenWurzel -Pfad $e.Pfad -Zone $zone -Art ([string]$e.Art)))
        }
        foreach ($p in $projektPfade) { if (-not $lauf.ProjektWurzeln.Contains($p)) { $lauf.ProjektWurzeln.Add($p) } }
        $lauf.Statistik.Wurzeln = $wurzeln.Count
        if ($wurzeln.Count -eq 0) { Write-WaechterStatus -Typ Info 'Bibliotheken: keine vorhandene Wurzel zu pruefen.' }

        $suche = [System.Diagnostics.Stopwatch]::StartNew()
        for ($i = 0; $i -lt $wurzeln.Count; $i++) {
            $w = $wurzeln[$i]
            Write-BibliothekenFortschritt -Lauf $lauf -Text ('Bibliotheken: suche Dateien in ' + $w.Pfad) -Prozent ([int][Math]::Floor(5 * $i / $wurzeln.Count)) -Erzwingen
            if ($lauf.MitDefender -and (Expand-WaechterUmgebung -Text $w.Pfad).Geaendert) {
                $w.DefenderGesperrt = $true
                $w.SperrGrund = 'der Ordnername enthaelt %...% als Text; ob Windows Defender das als Umgebungsvariable ersetzt und dann einen anderen Ordner prueft, ist unklar'
            }
            $erg = Invoke-WaechterPruefung -Pruefung ('Bibliotheken: Dateisuche ' + $w.Pfad) -Block {
                Get-WaechterDateien -Wurzeln @($w.Pfad) -MaxTiefe $script:BibliothekenMaxTiefe -FortschrittText 'Bibliotheken: suche Dateien in'
            }
            if ($null -eq $erg -or $null -eq $erg.PSObject.Properties['Dateien']) { $w.DefenderGesperrt = $true; $w.SperrGrund = 'die eigene Dateisuche ist fehlgeschlagen, Links darin sind nicht geprueft'; continue }
            $w.Dateien = $erg.Dateien
            $lauf.Statistik.Ordner += $erg.OrdnerGeprueft
            $lauf.Statistik.OrdnerFehler += $erg.OrdnerFehler
            $lauf.Statistik.NurOnline += $erg.NurOnline
            if ($erg.Abgebrochen) { $w.Abgebrochen = $true; $lauf.Warnungen.Add('Dateisuche in ' + $w.Pfad + ' abgebrochen (' + [string]$erg.Grund + '); nicht alle Dateien wurden geprueft.') }
            if ($erg.UebersprungeneWurzeln.Count -gt 0) { $w.DefenderGesperrt = $true; if ($null -eq $w.SperrGrund) { $w.SperrGrund = 'die eigene Dateisuche hat die Wurzel uebersprungen (Netzwerk- oder Link-Pruefung)' } }
            $links = $erg.Links
            $mehr = $null; if ($null -ne $erg.PSObject.Properties['Mehrdeutig']) { $mehr = $erg.Mehrdeutig }
            $geschafft = [pscustomobject]@{ Links = $false; Mehrdeutig = $false }
            Invoke-WaechterPruefung -Pruefung ('Bibliotheken: Links in ' + $w.Pfad) -Block {
                foreach ($f in (Write-BibliothekenBefunde -Befunde (Add-BibliothekenLinkBefunde -Wurzel $w -Links $links -Lauf $lauf) -Wurzel $w -Lauf $lauf)) { $f }
                $geschafft.Links = $true
            }
            Invoke-WaechterPruefung -Pruefung ('Bibliotheken: mehrdeutige Namen in ' + $w.Pfad) -Block {
                foreach ($f in (Write-BibliothekenBefunde -Befunde (Get-BibliothekenMehrdeutigBefunde -Wurzel $w -Eintraege $mehr -Lauf $lauf) -Wurzel $w -Lauf $lauf)) { $f }
                $geschafft.Mehrdeutig = $true
            }
            if (-not ($geschafft.Links -and $geschafft.Mehrdeutig)) {
                $w.DefenderGesperrt = $true
                if ($null -eq $w.SperrGrund) { $w.SperrGrund = 'die Pruefung der Links bzw. mehrdeutigen Namen der Wurzel ist fehlgeschlagen; wohin diese Eintraege fuehren, ist ungeprueft, und Defender koennte ihnen folgen' }
            }
        }
        $lauf.Statistik.SucheMs = $suche.ElapsedMilliseconds

        $analyse = [System.Diagnostics.Stopwatch]::StartNew()
        $gesamt = 0
        foreach ($w in $wurzeln) { if ($null -ne $w.Dateien) { $gesamt += $w.Dateien.Count } }
        $lauf.Statistik.Dateien = $gesamt
        $spanne = 90.0; if ($lauf.MitDefender) { $spanne = 70.0 }
        $nr = 0
        $fortschrittMs = $script:BibliothekenFortschrittMs
        foreach ($w in $wurzeln) {
            if ($null -eq $w.Dateien) { continue }
            $eintrag = [pscustomobject]@{ Datei = $null; Zone = 0; Wurzel = $w }
            $letzterOrdner = $null; $zone = 0
            foreach ($f in $w.Dateien) {
                $nr++
                if (($lauf.Uhr.ElapsedMilliseconds - $lauf.LetzterFortschritt) -ge $fortschrittMs) {
                    Write-BibliothekenFortschritt -Lauf $lauf -Text ('Bibliotheken: ' + $f.FullName) -Prozent (5 + [int][Math]::Floor($spanne * $nr / $gesamt))
                }
                try {
                    $ordner = $f.DirectoryName
                    if (-not [string]::Equals($ordner, $letzterOrdner, $o)) { $zone = Get-BibliothekenZone $ordner $w $lauf; $letzterOrdner = $ordner }
                    if ($f.Length -le 0) { $lauf.Statistik.Leer++; continue }
                    if ($m.ZwischenEndungen.Contains($f.Extension)) { $lauf.Statistik.Zwischendateien++; continue }
                    $eintrag.Datei = $f
                    $eintrag.Zone = $zone
                    $befunde = Get-BibliothekenDateiBefunde -Eintrag $eintrag -Lauf $lauf -ErrorAction Stop
                    if ($null -ne $befunde -and $befunde.Count -gt 0) {
                        foreach ($x in (Write-BibliothekenBefunde -Befunde $befunde -Wurzel $w -Lauf $lauf)) { $x }
                    }
                } catch { Add-BibliothekenDateiFehler -Lauf $lauf -Pfad $f.FullName -Fehler $_ }
            }
        }
        $wurzelPfade = [string[]]$pfade.ToArray()
        Invoke-WaechterPruefung -Pruefung 'Bibliotheken: benutzerweite NuGet.Config' -Block {
            foreach ($x in (Write-BibliothekenBefunde -Befunde (Get-BibliothekenBenutzerNuGetBefunde -Lauf $lauf -Wurzeln $wurzelPfade) -Wurzel (New-BibliothekenWurzel -Pfad 'NuGet') -Lauf $lauf)) { $x }
        }
        $lauf.Statistik.AnalyseMs = $analyse.ElapsedMilliseconds

        $python = [System.Diagnostics.Stopwatch]::StartNew()
        Invoke-WaechterPruefung -Pruefung 'Bibliotheken: Python-Orte' -Block {
            foreach ($x in (Get-BibliothekenPythonFunde -Lauf $lauf -Wurzeln $wurzelPfade -Prozent ([int](5 + $spanne)))) { $x }
        }
        $lauf.Statistik.PythonMs = $python.ElapsedMilliseconds

        if ($lauf.MitDefender) {
            $dauer = [System.Diagnostics.Stopwatch]::StartNew()
            Invoke-WaechterPruefung -Pruefung 'Bibliotheken: Windows Defender' -Block {
                foreach ($x in (Invoke-BibliothekenDefender -Wurzeln $wurzeln -Lauf $lauf)) { $x }
            }
            $lauf.Statistik.DefenderMs = $dauer.ElapsedMilliseconds
        }

        Invoke-WaechterPruefung -Pruefung 'Bibliotheken: Sammelfunde' -Block {
            foreach ($b in (Get-BibliothekenSammelBefunde -Lauf $lauf)) {
                New-BibliothekenFund -Befund $b
                $lauf.Statistik.Funde++
            }
        }

        $lauf.Statistik.Massenordner = $lauf.Massen.Count
        if ($lauf.Statistik.NurOnline -gt 0) { Write-WaechterStatus -Typ Info ([string]$lauf.Statistik.NurOnline + ' Dateien liegen nur online und wurden nicht geprueft.') }
        Write-WaechterStatus -Typ Info ([string]$lauf.Massen.Count + ' Ordner gezielt geprueft (node_modules, packages, Build-Ausgaben).')
        if ($lauf.Statistik.Mehrdeutig -gt 0) {
            Write-WaechterStatus -Typ Warnung ([string]$lauf.Statistik.Mehrdeutig + ' Dateien oder Ordner mit mehrdeutigem Namen (Punkt, Leerzeichen oder besonderes Leerzeichen am Ende) wurden nicht geoeffnet; sie sind einzeln als Fund gemeldet.')
        }
        if ($lauf.LinkWarnungen.Count -gt 0) {
            $bsp = [System.Collections.Generic.List[string]]::new()
            foreach ($lw in $lauf.LinkWarnungen) { if ($bsp.Count -ge 5) { break }; $bsp.Add($lw) }
            Write-WaechterStatus -Typ Warnung ([string]$lauf.LinkWarnungen.Count + ' Links konnten nicht geprueft werden und wurden nicht verfolgt: ' + ($bsp.ToArray() -join '; '))
        }
        if ($lauf.Statistik.OrdnerFehler -gt 0) { Write-WaechterStatus -Typ Warnung ([string]$lauf.Statistik.OrdnerFehler + ' Ordner konnten nicht gelesen werden (z.B. Zugriff verweigert); ihr Inhalt wurde nicht geprueft.') }
        foreach ($wt in $lauf.Warnungen) { Write-WaechterStatus -Typ Warnung $wt }
        $st = $lauf.Statistik
        Write-WaechterStatus -Typ Detail ('Bibliotheken: ' + $st.Dateien + ' Dateien in ' + $st.Wurzeln + ' Wurzeln, ' + $st.PeDateien + ' Programmdateien, ' + $st.Archive + ' Archive, ' +
            $st.Signaturen + ' Signaturpruefungen, ' + $st.AusCache + ' aus dem Zwischenspeicher, ' + $st.Funde + ' Funde, ' + $lauf.Uhr.ElapsedMilliseconds + ' ms.')
        Write-WaechterStatus -Typ Detail ('Bibliotheken: ' + $st.PthDateien + ' .pth-Dateien geprueft; ausserhalb der Wurzeln ' + $st.PythonOrte + ' Python-Ordner (Installationen, Benutzer-site, conda, venvs) durchsucht, ' + $st.PythonMs + ' ms.')
        Write-BibliothekenFortschritt -Lauf $lauf -Text 'Bibliotheken: fertig' -Prozent 100 -Erzwingen
    } finally {
        $lauf.Statistik.DauerMs = $lauf.Uhr.ElapsedMilliseconds
        $script:BibliothekenLetzterLauf = $lauf.Statistik
        if ($null -ne $lauf.Sha) { $lauf.Sha.Dispose() }
    }
}
