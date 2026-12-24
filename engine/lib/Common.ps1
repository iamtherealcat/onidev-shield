$script:WaechterVersion        = '1.0.0'
$script:WaechterProdukt        = 'ONIDEV Shield'
$script:WaechterTitel          = 'ONIDEV Shield - Waechter-Engine'
$script:WaechterCreator        = 'Entwickelt von Oni'
$script:WaechterBerichtProdukte = @($script:WaechterTitel)
$script:WaechterGitHub         = 'https://github.com/iamtherealcat'
$script:WaechterEmail          = 'iamtherealcat@web.de'

$script:WaechterBasis          = [System.IO.Path]::GetDirectoryName($PSScriptRoot)
$script:WaechterDatenOrdner    = $script:WaechterBasis
$script:WaechterAusgabe        = 'Konsole'
$script:WaechterLeise          = $false
$script:WaechterAktuellesModul = 'Engine'
$script:WaechterGesendeteFundIds = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterSignaturCache  = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterEreignisWriter = $null
$script:WaechterUhr            = [System.Diagnostics.Stopwatch]::StartNew()
$script:WaechterLetzterFortschrittMs = [long]-100000
$script:WaechterPruefFehler    = [System.Collections.Generic.List[object]]::new()
$script:WaechterIdMaterial     = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterAktiverKontext = $null
$script:WaechterBenutzerAusschluesse = @()
$script:WaechterTestModusAktiv = $false
$script:WaechterEigeneDateienSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterWlCache        = $null

$script:WaechterEigeneEngineDateien = @(
    'Waechter.ps1', 'Start-Waechter.cmd', 'lib\Common.ps1', 'lib\Schutz.ps1', 'lib\Nativ.ps1',
    'modules\Persistenz.ps1', 'modules\System.ps1', 'modules\Projekte.ps1', 'modules\Bibliotheken.ps1',
    'modules\QuarantaeneBericht.ps1', 'modules\Bericht.ps1', 'tools\Fix-Encoding.ps1'
)
$script:WaechterEigeneAppDateien = @(
    'OnidevShield.exe', 'OnidevShield.dll', 'OnidevShield.pdb', 'OnidevShield.deps.json',
    'OnidevShield.runtimeconfig.json', 'Onidev.Shield.Core.dll', 'Onidev.Shield.Core.pdb', 'tools\MockEngine.ps1'
)
$script:WaechterModulDateien = @('Persistenz', 'System', 'Projekte', 'Bibliotheken', 'QuarantaeneBericht', 'Bericht')

$script:WaechterSidSystem      = 'S-1-5-18'
$script:WaechterSidAdmins      = 'S-1-5-32-544'
$script:WaechterSidBenutzer    = 'S-1-5-32-545'
$script:WaechterSidTrustedInstaller = 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'
$script:WaechterVertrauteBesitzer = @($script:WaechterSidSystem, $script:WaechterSidAdmins, $script:WaechterSidTrustedInstaller)
$script:WaechterVertrauteAceSids = @($script:WaechterVertrauteBesitzer + @('S-1-3-0', 'S-1-3-4'))
$script:WaechterVertrauteBesitzerSet = [System.Collections.Generic.HashSet[string]]::new([string[]]$script:WaechterVertrauteBesitzer, [System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterVertrauteAceSidSet = [System.Collections.Generic.HashSet[string]]::new([string[]]$script:WaechterVertrauteAceSids, [System.StringComparer]::OrdinalIgnoreCase)

$script:WaechterMaxTextDateiBytes   = 2MB
$script:WaechterMaxWertLaenge       = 1048576
$script:WaechterKurzAnzeigeLaenge   = 400
$script:WaechterFortschrittAbstandMs = 100

$script:WaechterSchwereRang = [System.Collections.Generic.Dictionary[string,int]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterSchwereRang['Info'] = 0; $script:WaechterSchwereRang['Niedrig'] = 1; $script:WaechterSchwereRang['Mittel'] = 2
$script:WaechterSchwereRang['Hoch'] = 3; $script:WaechterSchwereRang['Kritisch'] = 4
$script:WaechterSchwereNamen = @('Info', 'Niedrig', 'Mittel', 'Hoch', 'Kritisch')
$script:WaechterModulPraefix = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterModulPraefix['Persistenz'] = 'PERS'; $script:WaechterModulPraefix['System'] = 'SYS'; $script:WaechterModulPraefix['Projekte'] = 'PROJ'
$script:WaechterModulPraefix['Bibliotheken'] = 'BIB'; $script:WaechterModulPraefix['Engine'] = 'ENG'
$script:WaechterSignaturFeldWerte = @('Gueltig', 'Ungueltig', 'Fehlt', 'Unbekannt')
$script:WaechterAktionTypen = @('Keine', 'RegistryWert', 'RegistrySchluessel', 'Datei', 'GeplanteAufgabe', 'Dienst', 'DateiBereinigen')
$script:WaechterBereinigenMethoden = @('XmlElement', 'JsonSchluessel', 'Zeilen')
$script:WaechterModi = @('Scan', 'ProjektScan', 'KomplettScan', 'Status', 'Vorschau', 'Quarantaene', 'QuarantaeneListe', 'Wiederherstellen')

function ConvertTo-WaechterReinText {
    param([AllowNull()][object]$Text)
    if ($null -eq $Text) { return $null }
    $s = [string]$Text
    if ($s.Length -eq 0) { return '' }
    return [string]::new($s.ToCharArray())
}

function ConvertTo-WaechterAnzeigeText {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return $null }
    $s = $Text
    if ($s.IndexOf([char]13) -ge 0) { $s = $s.Replace([string][char]13, '') }
    if ($s.IndexOf([char]10) -ge 0) { $s = $s.Replace([string][char]10, ' | ') }
    if ($s.IndexOf([char]9) -ge 0) { $s = $s.Replace([char]9, [char]32) }
    $treffer = Get-WaechterUnsichtbarTreffer -Text $s
    if ($treffer.Count -eq 0) { return $s }
    $sb = New-Object System.Text.StringBuilder ($s.Length + 9 * $treffer.Count)
    $pos = 0
    foreach ($tr in $treffer) {
        if ($tr.Index -gt $pos) { [void]$sb.Append($s, $pos, $tr.Index - $pos) }
        [void]$sb.Append('<').Append($tr.Code).Append('>')
        $pos = $tr.Index + $tr.Breite
    }
    if ($pos -lt $s.Length) { [void]$sb.Append($s, $pos, $s.Length - $pos) }
    return $sb.ToString()
}

function Get-WaechterKurzform {
    param([AllowNull()][object]$Text, [int]$Max = $script:WaechterMaxWertLaenge)
    if ($null -eq $Text) { return $null }
    if ($Max -lt 1) { $Max = 1 }
    $s = [string]$Text
    $gesamt = $s.Length
    $grob = [long]$Max * 4
    $vorgekappt = ($gesamt -gt $grob)
    if ($vorgekappt) { $s = $s.Substring(0, [int]$grob) }
    $s = ConvertTo-WaechterAnzeigeText -Text $s
    $gekuerzt = ($vorgekappt -or $s.Length -gt $Max)
    if ($gekuerzt) {
        $schnitt = [Math]::Min($Max, $s.Length)
        if ($schnitt -gt 0 -and $schnitt -lt $s.Length -and [char]::IsHighSurrogate($s[$schnitt - 1])) { $schnitt-- }
        $kleiner = $s.LastIndexOf([char]'<', [Math]::Max(0, $schnitt - 1), [Math]::Min($schnitt, 10))
        if ($kleiner -ge 0 -and $s.IndexOf([char]'>', $kleiner) -ge $schnitt -and
            [string]::CompareOrdinal($s, $kleiner, '<U+', 0, 3) -eq 0) { $schnitt = $kleiner }
        $s = $s.Substring(0, $schnitt) + (' ... [gekuerzt, {0} Zeichen gesamt]' -f $gesamt)
    }
    return [pscustomobject]@{ Text = (ConvertTo-WaechterReinText $s); Gekuerzt = [bool]$gekuerzt; Laenge = $gesamt }
}

function Get-WaechterKurztext {
    param([AllowNull()][object]$Text, [int]$Max = $script:WaechterMaxWertLaenge)
    if ($null -eq $Text) { return $null }
    return (Get-WaechterKurzform -Text $Text -Max $Max).Text
}

function Get-WaechterHash {
    param([AllowNull()][AllowEmptyString()][string]$Text)
    if ($null -eq $Text) { $Text = '' }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Text))
        $sb = New-Object System.Text.StringBuilder 64
        foreach ($b in $bytes) { [void]$sb.Append($b.ToString('x2')) }
        return $sb.ToString()
    } finally { $sha.Dispose() }
}

function Get-WaechterDateiHash {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad
    if ($null -ne (Get-WaechterSperrGrund $pr) -or -not $pr.Existiert) { return $null }
    return (Get-WaechterDateiHashDirekt -Pfad $pr.Normiert)
}

function Get-WaechterDateiHashDirekt {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    try {
        $fs = [System.IO.File]::Open($Pfad, 'Open', 'Read', 'ReadWrite, Delete')
        try {
            $sha = [System.Security.Cryptography.SHA256]::Create()
            try {
                $bytes = $sha.ComputeHash($fs)
                $sb = New-Object System.Text.StringBuilder 64
                foreach ($b in $bytes) { [void]$sb.Append($b.ToString('x2')) }
                return $sb.ToString()
            } finally { $sha.Dispose() }
        } finally { $fs.Dispose() }
    } catch { return $null }
}

function Get-WaechterZeitText {
    param([AllowNull()][object]$Zeit)
    if ($null -eq $Zeit) { $Zeit = Get-Date }
    try { return ([datetime]$Zeit).ToString('yyyy-MM-ddTHH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture) }
    catch { return $null }
}

$script:WaechterRegexZeitlimit = [TimeSpan]::FromSeconds(2)

function New-WaechterRegex {
    param([Parameter(Mandatory = $true)][string]$Muster, [switch]$MitGrossKlein, [Nullable[TimeSpan]]$Zeitlimit = $null)
    $opt = [System.Text.RegularExpressions.RegexOptions]::Compiled -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant
    if (-not $MitGrossKlein) { $opt = $opt -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase }
    $grenze = $script:WaechterRegexZeitlimit
    if ($null -ne $Zeitlimit) { $grenze = [TimeSpan]$Zeitlimit }
    if ($null -eq $grenze) { $grenze = [TimeSpan]::FromSeconds(2) }
    return New-Object System.Text.RegularExpressions.Regex($Muster, $opt, $grenze)
}

function Test-WaechterZeitlimitFehler {
    param([AllowNull()][object]$Fehler)
    $e = $Fehler
    if ($e -is [System.Management.Automation.ErrorRecord]) { $e = $e.Exception }
    for ($i = 0; $i -lt 16 -and $null -ne $e; $i++) {
        if ($e -is [System.Text.RegularExpressions.RegexMatchTimeoutException]) { return $true }
        $e = $e.InnerException
    }
    return $false
}

function Test-WaechterEnthaeltWort {
    param([AllowNull()][string]$Text, [Parameter(Mandatory = $true)][string[]]$Woerter)
    if ([string]::IsNullOrEmpty($Text)) { return $false }
    foreach ($w in $Woerter) {
        if ($Text.IndexOf($w, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true }
    }
    return $false
}

function Get-WaechterKanonischerWert {
    param([AllowNull()][string]$Wert, [Parameter(Mandatory = $true)][string[]]$Erlaubt)
    if ($null -eq $Wert) { return $null }
    foreach ($e in $Erlaubt) { if ([string]::Equals($e, $Wert, [System.StringComparison]::OrdinalIgnoreCase)) { return $e } }
    return $null
}

$script:WaechterPsLiteralSperrZeichen = [char[]]@(foreach ($paar in @(@(0x0000, 0x001F), @(0x007F, 0x009F), @(0x2028, 0x2029), @(0x061C, 0x061C),
            @(0x200E, 0x200F), @(0x202A, 0x202E), @(0x2066, 0x2069))) {
        for ($c = [int]$paar[0]; $c -le [int]$paar[1]; $c++) { [char]$c }
    })

function ConvertTo-WaechterPsLiteral {
    param([AllowNull()][AllowEmptyString()][object]$Text)
    if ($null -eq $Text) { return $null }
    $Text = [string]$Text
    if ($Text.IndexOfAny($script:WaechterPsLiteralSperrZeichen) -ge 0) { return $null }
    $sb = New-Object System.Text.StringBuilder ($Text.Length + 8)
    [void]$sb.Append([char]39)
    foreach ($c in $Text.ToCharArray()) {
        $code = [int]$c
        if ($code -eq 39 -or ($code -ge 0x2018 -and $code -le 0x201B)) { [void]$sb.Append($c) }
        [void]$sb.Append($c)
    }
    [void]$sb.Append([char]39)
    return $sb.ToString()
}

$script:WaechterStichwort = @{}
foreach ($eintrag in @(
        @('PS', 'Power', 'Shell'), @('PSKern', 'pw', 'sh'), @('SkriptW', 'w', 'script'), @('SkriptC', 'c', 'script'),
        @('KonsHost', 'con', 'host'), @('KonsKopflos', 'head', 'less'), @('HtmlHost', 'ms', 'hta'),
        @('DllStart', 'run', 'dll32'), @('DllReg', 'reg', 'svr32'), @('DllScr', 'scr', 'obj'), @('Msi', 'msi', 'exec'),
        @('ForF', 'for', 'files'), @('SchemaJ', 'java', 'script'), @('SchemaV', 'vb', 'script'), @('WmiKurz', 'wm', 'ic'),
        @('WmiProzess', 'Win32_', 'Process'), @('TextAusfKurz', 'i', 'ex'), @('TextAusfLang', 'Invoke-', 'Expression'),
        @('FernBefehl', 'Invoke-', 'Command'), @('Skriptblock', 'Script', 'Block'), @('ProzStart', 'Start-', 'Process'),
        @('JsAusf', 'ev', 'al'), @('ZeichenCode', 'fromChar', 'Code'), @('KodiertBefehl', 'Encoded', 'Command'),
        @('B64Text', 'FromBase64', 'String'), @('B64Js', 'at', 'ob'), @('B64Py', 'b64de', 'code'), @('Dekod', 'de', 'code'),
        @('Xor', 'bx', 'or'), @('MzB64', 'TV', 'qQ'), @('ScanSchnitt', 'am', 'si'), @('FensterStil', 'Window', 'Style'),
        @('FensterVersteckt', 'Hid', 'den'), @('RichtlinieAusf', 'Execution', 'Policy'), @('RichtlinieUmg', 'By', 'pass'),
        @('OhneProf', 'No', 'Profile'), @('OhneProfKurz', 'n', 'op'), @('Masch', 'Machine', 'Guid'),
        @('DefHinzu', 'Add-Mp', 'Preference'), @('DefSetzen', 'Set-Mp', 'Preference'),
        @('DlText', 'Download', 'String'), @('DlDatei', 'Download', 'File'), @('DlDaten', 'Download', 'Data'),
        @('WebKl', 'Web', 'Client'), @('HttpKl', 'Http', 'Client'), @('XmlAnfrage', 'xml', 'http'), @('WinHttpAnf', 'winhttp', 'request'),
        @('WebAnf', 'Invoke-Web', 'Request'), @('WebAnfKurz', 'i', 'wr'), @('RestAnf', 'Invoke-Rest', 'Method'), @('RestAnfKurz', 'i', 'rm'),
        @('BitsPs', 'Start-Bits', 'Transfer'), @('BitsCmd', 'bits', 'admin'), @('ZertWerkz', 'cert', 'util'), @('ZertZwischen', 'url', 'cache'),
        @('LaderC', 'cu', 'rl'), @('LaderW', 'wg', 'et'), @('AufgCmd', 'sch', 'tasks'), @('AufgReg', 'Register-Scheduled', 'Task'),
        @('AufgNeu', 'New-Scheduled', 'Task'), @('AnmSkript', 'UserInitMpr', 'LogonScript'), @('AnmHost', 'Win', 'logon'),
        @('SpeicherRes', 'Virtual', 'Alloc'), @('SpeicherSchutz', 'Virtual', 'Protect'), @('ThreadNeu', 'Create', 'Thread'),
        @('ThreadFern', 'CreateRemote', 'Thread'), @('SpeicherSchreib', 'WriteProcess', 'Memory'), @('MaschCode', 'shell', 'code'),
        @('UnterProz', 'sub', 'process')
    )) { $script:WaechterStichwort[$eintrag[0]] = -join $eintrag[1..($eintrag.Count - 1)] }
$script:WaechterPlatzhalterRegex = New-WaechterRegex -MitGrossKlein -Muster '\{\{(?<s>[A-Za-z][A-Za-z0-9]*)(?:\|(?<m>[kg]))?\}\}'
$script:WaechterPlatzhalterRestRegex = New-WaechterRegex -MitGrossKlein -Muster '\{\{[A-Za-z]'

function ConvertFrom-WaechterPlatzhalter {
    param([AllowNull()][AllowEmptyString()][string]$Text)
    if ([string]::IsNullOrEmpty($Text) -or $Text.IndexOf('{{', [System.StringComparison]::Ordinal) -lt 0) { return $Text }
    $sb = [System.Text.StringBuilder]::new($Text.Length + 32)
    $pos = 0
    foreach ($m in $script:WaechterPlatzhalterRegex.Matches($Text)) {
        [void]$sb.Append($Text, $pos, $m.Index - $pos)
        $wort = $script:WaechterStichwort[$m.Groups['s'].Value]
        if ($null -eq $wort) { throw ('Unbekanntes Stichwort im Platzhalter ' + $m.Groups['s'].Value) }
        if ([string]::Equals($m.Groups['m'].Value, 'k', [System.StringComparison]::Ordinal)) { $wort = $wort.ToLowerInvariant() }
        elseif ([string]::Equals($m.Groups['m'].Value, 'g', [System.StringComparison]::Ordinal)) { $wort = $wort.ToUpperInvariant() }
        [void]$sb.Append($wort)
        $pos = $m.Index + $m.Length
    }
    [void]$sb.Append($Text, $pos, $Text.Length - $pos)
    $erg = $sb.ToString()
    $rest = $script:WaechterPlatzhalterRestRegex.Match($erg)
    if ($rest.Success) { throw ('Unvollstaendiger Platzhalter an Stelle ' + $rest.Index) }
    return $erg
}

function ConvertTo-WaechterRegexKlasse {
    param([Parameter(Mandatory = $true)][int[]]$Bereiche)
    $sb = New-Object System.Text.StringBuilder
    $esc = [string][char]92 + 'u'
    for ($i = 0; $i + 1 -lt $Bereiche.Length; $i += 2) {
        [void]$sb.Append($esc).Append($Bereiche[$i].ToString('X4'))
        if ($Bereiche[$i + 1] -ne $Bereiche[$i]) { [void]$sb.Append('-').Append($esc).Append($Bereiche[$i + 1].ToString('X4')) }
    }
    return $sb.ToString()
}

$script:WaechterUnsichtbarMuster = '(?:[' + (ConvertTo-WaechterRegexKlasse @(0x00, 0x08, 0x0B, 0x0C, 0x0E, 0x1F, 0x7F, 0xA0, 0xAD, 0xAD,
        0x034F, 0x034F, 0x061C, 0x061C, 0x115F, 0x1160, 0x17B4, 0x17B5, 0x180B, 0x180F, 0x2060, 0x206F, 0x2800, 0x2800,
        0x3164, 0x3164, 0xFE00, 0xFE0F, 0xFFA0, 0xFFA0, 0xFFF0, 0xFFFB, 0xD82F, 0xD82F, 0xD834, 0xD834, 0xDB40, 0xDB43)) +
    '\p{Cf}\p{Zs}\p{Zl}\p{Zp}-[' + (ConvertTo-WaechterRegexKlasse @(0x20, 0x20, 0x1680, 0x1680, 0x3000, 0x3000)) + ']]' +
    '|[' + (ConvertTo-WaechterRegexKlasse @(0xD800, 0xDBFF)) + '](?![' + (ConvertTo-WaechterRegexKlasse @(0xDC00, 0xDFFF)) + '])' +
    '|(?<![' + (ConvertTo-WaechterRegexKlasse @(0xD800, 0xDBFF)) + '])[' + (ConvertTo-WaechterRegexKlasse @(0xDC00, 0xDFFF)) + '])'
$script:WaechterUnsichtbarRegex = New-WaechterRegex -Muster $script:WaechterUnsichtbarMuster -MitGrossKlein

function Get-WaechterUnsichtbarTreffer {
    param([AllowNull()][string]$Text, [int]$Max = 0)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ([string]::IsNullOrEmpty($Text)) { return , $liste }
    $n = $Text.Length
    $m = $script:WaechterUnsichtbarRegex.Match($Text)
    while ($m.Success) {
        $i = $m.Index
        $cp = [int]$Text[$i]; $breite = 1; $verdacht = $true
        if ($cp -ge 0xD800 -and $cp -le 0xDBFF -and ($i + 1) -lt $n) {
            $lo = [int]$Text[$i + 1]
            if ($lo -ge 0xDC00 -and $lo -le 0xDFFF) {
                $cp = 0x10000 + (($cp - 0xD800) * 0x400) + ($lo - 0xDC00); $breite = 2
                $verdacht = (($cp -ge 0xE0000 -and $cp -le 0xE0FFF) -or ($cp -ge 0x1D173 -and $cp -le 0x1D17A) -or ($cp -ge 0x1BCA0 -and $cp -le 0x1BCA3))
            }
        } elseif ($cp -eq 0x200C -or $cp -eq 0x200D -or $cp -eq 0xFE0E -or $cp -eq 0xFE0F) {
            $vor = $true; if ($i -gt 0) { $v = [int]$Text[$i - 1]; $vor = ($v -ge 0x20 -and $v -lt 0x7F) }
            $nach = $true; if (($i + 1) -lt $n) { $w = [int]$Text[$i + 1]; $nach = ($w -ge 0x20 -and $w -lt 0x7F) }
            $verdacht = ($vor -and $nach)
        }
        if ($verdacht) {
            $liste.Add([pscustomobject]@{ Index = $i; Breite = $breite; Code = ('U+{0:X4}' -f $cp) })
            if ($Max -gt 0 -and $liste.Count -ge $Max) { break }
        }
        $m = $script:WaechterUnsichtbarRegex.Match($Text, $i + $breite)
    }
    return , $liste
}

function Get-WaechterUnsichtbar {
    param([AllowNull()][string]$Text)
    $erg = [pscustomobject]@{ Codes = [string[]]@(); Anzahl = 0; ErsterIndex = -1; Anzeige = [string]$Text; Bereinigt = [string]$Text }
    if ([string]::IsNullOrEmpty($Text)) { return $erg }
    $t = $Text.TrimEnd([char]0)
    $treffer = Get-WaechterUnsichtbarTreffer -Text $t
    if ($treffer.Count -eq 0) { return $erg }
    $codes = [System.Collections.Generic.List[string]]::new()
    $anzeige = New-Object System.Text.StringBuilder ($t.Length + 9 * $treffer.Count)
    $rein = New-Object System.Text.StringBuilder ($t.Length)
    $pos = 0
    foreach ($tr in $treffer) {
        if ($tr.Index -gt $pos) { [void]$anzeige.Append($t, $pos, $tr.Index - $pos); [void]$rein.Append($t, $pos, $tr.Index - $pos) }
        if (-not $codes.Contains([string]$tr.Code)) { $codes.Add([string]$tr.Code) }
        [void]$anzeige.Append('<').Append($tr.Code).Append('>')
        $pos = $tr.Index + $tr.Breite
    }
    if ($pos -lt $t.Length) { [void]$anzeige.Append($t, $pos, $t.Length - $pos); [void]$rein.Append($t, $pos, $t.Length - $pos) }
    $erg.Codes = [string[]]$codes.ToArray(); $erg.Anzahl = $treffer.Count; $erg.ErsterIndex = [int]$treffer[0].Index
    $erg.Anzeige = $anzeige.ToString(); $erg.Bereinigt = $rein.ToString()
    return $erg
}

function Set-WaechterAusgabe {
    param([Parameter(Mandatory = $true)][ValidateSet('Konsole', 'JsonStream')][string]$Ausgabe)
    $script:WaechterAusgabe = $Ausgabe
    if ($Ausgabe -eq 'JsonStream') {
        try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }
    }
}

function Write-WaechterStdout {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Zeile)
    if ($null -eq $script:WaechterEreignisWriter) {
        $enc = New-Object System.Text.UTF8Encoding($false)
        try {
            $stream = [Console]::OpenStandardOutput()
            $w = New-Object System.IO.StreamWriter($stream, $enc)
            $w.AutoFlush = $true
            $w.NewLine = "`r`n"
            $script:WaechterEreignisWriter = $w
        } catch {
            $script:WaechterEreignisWriter = [Console]::Out
        }
    }
    $script:WaechterEreignisWriter.WriteLine($Zeile)
}

function Send-WaechterEreignis {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Typ,
        [System.Collections.IDictionary]$Daten
    )
    if ($script:WaechterAusgabe -ne 'JsonStream') { return }
    $obj = [ordered]@{ typ = $Typ }
    if ($null -ne $Daten) { foreach ($k in $Daten.Keys) { $obj[[string]$k] = $Daten[$k] } }
    $json = $null
    try {
        $json = ConvertTo-Json -InputObject $obj -Compress -Depth 12
    } catch {
        $ersatz = [ordered]@{ typ = 'log'; stufe = 'fehler'; text = ('Ereignis "' + $Typ + '" nicht serialisierbar: ' + $_.Exception.Message) }
        $json = ConvertTo-Json -InputObject $ersatz -Compress
    }
    $json = $json.Replace("`r", '\r').Replace("`n", '\n')
    Write-WaechterStdout -Zeile ('@@AF@@' + $json)
}

function Write-WaechterStatus {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)][AllowEmptyString()][string]$Text,
        [Parameter(Position = 1)][ValidateSet('Info', 'Ok', 'Warnung', 'Fehler', 'Schritt', 'Detail', 'Fortschritt')][string]$Typ = 'Info',
        [Nullable[int]]$Prozent = $null,
        [switch]$Erzwingen
    )
    if ($Typ -eq 'Fortschritt') {
        $jetzt = $script:WaechterUhr.ElapsedMilliseconds
        $randwert = ($null -ne $Prozent -and ($Prozent -le 0 -or $Prozent -ge 100))
        if (-not $Erzwingen -and -not $randwert -and ($jetzt - $script:WaechterLetzterFortschrittMs) -lt $script:WaechterFortschrittAbstandMs) { return }
        $script:WaechterLetzterFortschrittMs = $jetzt
        $p = $null
        if ($null -ne $Prozent) { $p = [Math]::Max(0, [Math]::Min(100, [int]$Prozent)) }
        if ($script:WaechterAusgabe -eq 'JsonStream') {
            Send-WaechterEreignis -Typ 'fortschritt' -Daten ([ordered]@{ modul = $script:WaechterAktuellesModul; text = (ConvertTo-WaechterReinText $Text); prozent = $p })
            return
        }
        if ($script:WaechterLeise) { return }
        try {
            $pp = -1; if ($null -ne $p) { $pp = $p }
            $anzeige = $Text; if ([string]::IsNullOrEmpty($anzeige)) { $anzeige = '...' }
            Write-Progress -Id 1 -Activity ($script:WaechterProdukt + ' - ' + $script:WaechterAktuellesModul) -Status $anzeige -PercentComplete $pp
        } catch { }
        return
    }
    if ($script:WaechterAusgabe -eq 'JsonStream') {
        if ($Typ -eq 'Detail') { return }
        $stufe = 'info'
        if ($Typ -eq 'Warnung') { $stufe = 'warnung' } elseif ($Typ -eq 'Fehler') { $stufe = 'fehler' }
        Send-WaechterEreignis -Typ 'log' -Daten ([ordered]@{ stufe = $stufe; text = (ConvertTo-WaechterReinText $Text) })
        return
    }
    if ($script:WaechterLeise) { return }
    $farbe = 'Gray'; $praefix = '[INFO]'
    switch ($Typ) {
        'Ok'      { $farbe = 'Green';    $praefix = '[ OK ]' }
        'Warnung' { $farbe = 'Yellow';   $praefix = '[WARN]' }
        'Fehler'  { $farbe = 'Red';      $praefix = '[FEHL]' }
        'Schritt' { $farbe = 'Cyan';     $praefix = '[ >> ]' }
        'Detail'  { $farbe = 'DarkGray'; $praefix = '      ' }
    }
    Microsoft.PowerShell.Utility\Write-Host ($praefix + ' ' + $Text) -ForegroundColor $farbe
}

function Complete-WaechterFortschritt {
    if ($script:WaechterAusgabe -eq 'JsonStream' -or $script:WaechterLeise) { return }
    try { Write-Progress -Id 1 -Activity $script:WaechterProdukt -Completed } catch { }
}

function Test-WaechterInteraktiv {
    if ($script:WaechterAusgabe -eq 'JsonStream') { return $false }
    try { if ([Console]::IsInputRedirected) { return $false } } catch { }
    return [Environment]::UserInteractive
}

function Read-WaechterEingabe {
    param([Parameter(Mandatory = $true)][string]$Frage)
    if (-not (Test-WaechterInteraktiv)) { return $null }
    return (Read-Host $Frage)
}

function Read-WaechterJaNein {
    param([Parameter(Mandatory = $true)][string]$Frage)
    $a = Read-WaechterEingabe -Frage ($Frage + ' (j/n)')
    if ($null -eq $a) { return $false }
    return ($a -match '^(?i)\s*(j|ja|y|yes)\s*$')
}

function Test-WaechterAdmin {
    try {
        $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object System.Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function Get-WaechterProzessUmgebungRisiken {
    $liste = [System.Collections.Generic.List[object]]::new()
    $alle = $null
    try { $alle = [Environment]::GetEnvironmentVariables() } catch { return , $liste.ToArray() }
    $namen = [string[]]@($alle.Keys | ForEach-Object { [string]$_ })
    [System.Array]::Sort($namen, [System.StringComparer]::OrdinalIgnoreCase)
    foreach ($n in $namen) {
        $w = [string]$alle[$n]
        $t = $w.Trim()
        $treffer = $false
        if ($n -match '^(?i)(?:COR|CORECLR)_ENABLE_PROFILING\z') { $treffer = ($t.Length -gt 0 -and -not [string]::Equals($t, '0', [System.StringComparison]::Ordinal)) }
        elseif ($n -match '^(?i)(?:COR|CORECLR)_PROFILER(?:_PATH(?:_32|_64)?)?\z') { $treffer = ($t.Length -gt 0) }
        elseif ($n -match '^(?i)DOTNET_(?:STARTUP_HOOKS|ADDITIONAL_DEPS|SHARED_STORE)\z') { $treffer = ($t.Length -gt 0) }
        elseif ($n -match '^(?i)COMPlus_') { $treffer = $true }
        if ($treffer) { $liste.Add([pscustomobject]@{ Name = $n; Wert = $w }) }
    }
    return , $liste.ToArray()
}

$script:WaechterAsciiLeerraum = [char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32)
$script:WaechterNetEndZeichen = [char[]]@([char]0x85, [char]0xA0)

function Expand-WaechterUmgebung {
    param([AllowNull()][AllowEmptyString()][object]$Text, [switch]$Systemkonto, [switch]$Cmd, [switch]$Verzoegert)
    $lesart = 'Prozess'
    if ($Systemkonto) { $lesart = 'Systemkonto' }
    if ($null -eq $Text) { return [pscustomobject]@{ Text = $null; Verschachtelt = $false; Geaendert = $false; Lesart = $lesart } }
    $roh = [string]$Text
    if ($roh.IndexOf([char]'%') -lt 0 -and -not ($Verzoegert -and $roh.IndexOf([char]'!') -ge 0)) { return [pscustomobject]@{ Text = $roh; Verschachtelt = $false; Geaendert = $false; Lesart = $lesart } }
    $tabelle = $null
    if ($Systemkonto) { $tabelle = (Get-WaechterSystemUmgebungStand).Werte }
    else { $tabelle = Get-WaechterProzessUmgebungTabelle }
    $alsCmd = ($Cmd -or $Verzoegert)
    $ersetze = {
        param([string]$t)
        $t = Expand-WaechterUmgebungText -Text $t -Tabelle $tabelle -Cmd:$alsCmd
        if ($Verzoegert) { $t = Expand-WaechterUmgebungText -Text $t -Tabelle $tabelle -Cmd -Zeichen '!' }
        return $t
    }
    $eins = [string](& $ersetze $roh)
    $verschachtelt = $false
    if ($eins.IndexOf([char]'%') -ge 0 -or ($Verzoegert -and $eins.IndexOf([char]'!') -ge 0)) {
        $zwei = [string](& $ersetze $eins)
        $verschachtelt = -not [string]::Equals($zwei, $eins, [System.StringComparison]::Ordinal)
    }
    return [pscustomobject]@{
        Text          = $eins
        Verschachtelt = $verschachtelt
        Geaendert     = (-not [string]::Equals($eins, $roh, [System.StringComparison]::Ordinal))
        Lesart        = $lesart
    }
}

function Expand-WaechterUmgebungText {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][System.Collections.Generic.Dictionary[string,string]]$Tabelle, [switch]$Cmd, [ValidateSet('%', '!')][string]$Zeichen = '%')
    $z = [char]$Zeichen
    if ($Text.IndexOf($z) -lt 0) { return $Text }
    $sb = [System.Text.StringBuilder]::new($Text.Length + 32)
    $i = 0
    while ($i -lt $Text.Length) {
        $a = $Text.IndexOf($z, $i)
        if ($a -lt 0) { [void]$sb.Append($Text, $i, $Text.Length - $i); break }
        if ($a -gt $i) { [void]$sb.Append($Text, $i, $a - $i) }
        $e = $Text.IndexOf($z, $a + 1)
        if ($e -lt 0) { [void]$sb.Append($Text, $a, $Text.Length - $a); break }
        $wert = $null
        $ersatz = $null
        if ($e -gt $a + 1) {
            $innen = $Text.Substring($a + 1, $e - $a - 1)
            if ($Tabelle.TryGetValue($innen, [ref]$wert)) { $ersatz = [string]$wert }
            elseif ($Cmd -and $innen.IndexOf([char]58) -gt 0) {
                $m = $script:WaechterCmdInnenRegex.Match($innen)
                if ($m.Success -and $Tabelle.TryGetValue($m.Groups['n'].Value, [ref]$wert)) { $ersatz = Resolve-WaechterCmdAusdruck -Match $m -Wert ([string]$wert) }
            }
        }
        if ($null -ne $ersatz) {
            [void]$sb.Append($ersatz)
            $i = $e + 1
        } else {
            [void]$sb.Append($Text, $a, $e - $a)
            $i = $e
        }
    }
    return $sb.ToString()
}

function Get-WaechterUmgebungLesarten {
    param([AllowNull()][AllowEmptyString()][object]$Text, [switch]$Cmd, [switch]$Verzoegert)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($e in @((Expand-WaechterUmgebung -Text $Text -Systemkonto -Cmd:$Cmd -Verzoegert:$Verzoegert), (Expand-WaechterUmgebung -Text $Text -Cmd:$Cmd -Verzoegert:$Verzoegert))) {
        $gleich = $null
        foreach ($x in $liste) {
            if (($null -eq $x.Text) -eq ($null -eq $e.Text) -and [string]::Equals([string]$x.Text, [string]$e.Text, [System.StringComparison]::Ordinal)) { $gleich = $x }
        }
        if ($null -eq $gleich) { $liste.Add($e) }
        elseif ($e.Verschachtelt) { $gleich.Verschachtelt = $true }
    }
    return , $liste.ToArray()
}

$script:WaechterSystemUmgebung = $null

function Get-WaechterSystemUmgebungStand {
    if ($null -eq $script:WaechterSystemUmgebung) { $script:WaechterSystemUmgebung = New-WaechterSystemUmgebung }
    return $script:WaechterSystemUmgebung
}

function Get-WaechterSystemUmgebung {
    $stand = Get-WaechterSystemUmgebungStand
    $kopie = [System.Collections.Generic.Dictionary[string,string]]::new($stand.Werte, [System.StringComparer]::OrdinalIgnoreCase)
    return [pscustomobject]@{ Werte = $kopie; Fehler = [string[]]@($stand.Fehler) }
}

function New-WaechterSystemUmgebung {
    param([switch]$NurMaschine)
    $werte = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $fehler = [System.Collections.Generic.List[string]]::new()
    $ord = [System.StringComparison]::Ordinal
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $lies = {
        param([string]$Pfad, [string]$Quelle)
        $liste = [System.Collections.Generic.List[object]]::new()
        try {
            if (-not (Test-WaechterRegistrySchluessel -Pfad $Pfad)) { $fehler.Add($Quelle + ': nicht vorhanden oder nicht lesbar'); return , $liste }
            foreach ($w in @(Get-WaechterRegistryWerte -Pfad $Pfad)) {
                $n = [string]$w.Name
                if ($n.Length -eq 0 -or $n.IndexOf([char]'=') -ge 0) { continue }
                if ([string]::Equals([string]$w.Art, 'String', $ord) -or [string]::Equals([string]$w.Art, 'ExpandString', $ord)) { $liste.Add($w) }
            }
        } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $fehler.Add($Quelle + ': ' + $_.Exception.Message) }
        return , $liste
    }
    $text = {
        param($w)
        if ([string]::Equals([string]$w.Art, 'ExpandString', $ord)) { return (Expand-WaechterUmgebungText -Text ([string]$w.Wert) -Tabelle $werte) }
        return [string]$w.Wert
    }
    $einzeln = {
        param($liste, [string]$Name)
        foreach ($w in $liste) { if ([string]::Equals([string]$w.Name, $Name, $oi)) { return $w } }
        return $null
    }
    try {
        $win = [string][Environment]::GetFolderPath([Environment+SpecialFolder]::Windows, [Environment+SpecialFolderOption]::DoNotVerify)
        if ($win.Length -gt 0) {
            $werte['SystemRoot'] = $win
            if ($script:WaechterLaufwerkPfadRegex.IsMatch($win)) { $werte['SystemDrive'] = $win.Substring(0, 2) }
        } else { $fehler.Add('Windows-Ordner: nicht ermittelbar') }
    } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $fehler.Add('Windows-Ordner: ' + $_.Exception.Message) }
    try { $werte['COMPUTERNAME'] = [string][Environment]::MachineName } catch { $fehler.Add('Rechnername: ' + $_.Exception.Message) }
    $cv = & $lies 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion' 'HKLM CurrentVersion'
    foreach ($z in @(@('ProgramFilesDir', 'ProgramFiles'), @('ProgramFilesDir (x86)', 'ProgramFiles(x86)'), @('ProgramW6432Dir', 'ProgramW6432'),
            @('CommonFilesDir', 'CommonProgramFiles'), @('CommonFilesDir (x86)', 'CommonProgramFiles(x86)'), @('CommonW6432Dir', 'CommonProgramW6432'))) {
        $w = & $einzeln $cv $z[0]
        if ($null -ne $w) { $werte[$z[1]] = & $text $w }
    }
    $pl = & $lies 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' 'ProfileList'
    $w = & $einzeln $pl 'ProgramData'
    if ($null -ne $w) { $t = & $text $w; $werte['ALLUSERSPROFILE'] = $t; $werte['ProgramData'] = $t }
    $w = & $einzeln $pl 'Public'
    if ($null -ne $w) { $werte['PUBLIC'] = & $text $w }
    $sm = & $lies 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' 'Session Manager\Environment'
    foreach ($art in @('String', 'ExpandString')) {
        foreach ($w in $sm) { if ([string]::Equals([string]$w.Art, $art, $ord)) { $werte[[string]$w.Name] = & $text $w } }
    }
    if ($NurMaschine) { return [pscustomobject]@{ Werte = $werte; Fehler = [string[]]$fehler.ToArray() } }
    $sp = & $lies ('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\' + $script:WaechterSidSystem) ('ProfileList\' + $script:WaechterSidSystem)
    $w = & $einzeln $sp 'ProfileImagePath'
    if ($null -ne $w) { $werte['USERPROFILE'] = & $text $w }
    $ue = & $lies ('HKU:\' + $script:WaechterSidSystem + '\Environment') ('HKU\' + $script:WaechterSidSystem + '\Environment')
    foreach ($art in @('String', 'ExpandString')) {
        foreach ($w in $ue) {
            if (-not [string]::Equals([string]$w.Art, $art, $ord)) { continue }
            $n = [string]$w.Name
            $t = & $text $w
            $alt = $null
            if (([string]::Equals($n, 'Path', $oi) -or [string]::Equals($n, 'LibPath', $oi) -or [string]::Equals($n, 'Os2LibPath', $oi)) -and
                $werte.TryGetValue($n, [ref]$alt) -and -not [string]::IsNullOrEmpty($alt)) { $t = $alt + ';' + $t }
            $werte[$n] = $t
        }
    }
    $usf = & $lies ('HKU:\' + $script:WaechterSidSystem + '\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders') ('HKU\' + $script:WaechterSidSystem + ' User Shell Folders')
    foreach ($z in @(@('AppData', 'APPDATA'), @('Local AppData', 'LOCALAPPDATA'))) {
        $w = & $einzeln $usf $z[0]
        if ($null -ne $w) { $werte[$z[1]] = & $text $w }
    }
    return [pscustomobject]@{ Werte = $werte; Fehler = [string[]]$fehler.ToArray() }
}

$script:WaechterGemeinsameOrdnerNamen = @(
    @('CommonStartup', 'Common Startup'), @('CommonPrograms', 'Common Programs'), @('CommonStartMenu', 'Common Start Menu'),
    @('CommonDesktopDirectory', 'Common Desktop'), @('CommonDocuments', 'Common Documents'))

function Get-WaechterGemeinsamerOrdner {
    param([Parameter(Mandatory = $true)][ValidateSet('ProgramData', 'Public', 'CommonStartup', 'CommonPrograms', 'CommonStartMenu', 'CommonDesktopDirectory', 'CommonDocuments')][string]$Art)
    foreach ($p in $script:WaechterGemeinsameOrdnerNamen) {
        if ([string]::Equals([string]$p[0], $Art, [System.StringComparison]::OrdinalIgnoreCase)) {
            return (Resolve-WaechterShellOrdnerWert -Wurzel 'HKLM:' -Name ([string]$p[1]) -Tabelle (Get-WaechterSystemUmgebungStand).Werte)
        }
    }
    $w = $null
    try {
        foreach ($x in @(Get-WaechterRegistryWerte -Pfad 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList')) {
            if ([string]::Equals([string]$x.Name, $Art, [System.StringComparison]::OrdinalIgnoreCase)) { $w = $x; break }
        }
    } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; return $null }
    if ($null -eq $w) { return $null }
    $t = [string]$w.Wert
    if ([string]::Equals([string]$w.Art, 'ExpandString', [System.StringComparison]::Ordinal)) {
        $t = Expand-WaechterUmgebungText -Text $t -Tabelle (Get-WaechterSystemUmgebungStand).Werte
    } elseif (-not [string]::Equals([string]$w.Art, 'String', [System.StringComparison]::Ordinal)) { return $null }
    if ($t.Length -eq 0 -or $t.IndexOf([char]'%') -ge 0) { return $null }
    return $t
}

$script:WaechterBenutzerUmgebung = $null
$script:WaechterBenutzerOrdnerNamen = @(
    @('LocalApplicationData', 'Local AppData'), @('ApplicationData', 'AppData'), @('Desktop', 'Desktop'),
    @('MyDocuments', 'Personal'), @('Downloads', '{374DE290-123F-4565-9164-39C4925E467B}'), @('Startup', 'Startup'),
    @('Programs', 'Programs'), @('StartMenu', 'Start Menu'))

function Get-WaechterBenutzerOrdner {
    param([Parameter(Mandatory = $true)][ValidateSet('LocalApplicationData', 'ApplicationData', 'Desktop', 'MyDocuments', 'Downloads', 'Startup', 'Programs', 'StartMenu')][string]$Art)
    $name = $null
    foreach ($p in $script:WaechterBenutzerOrdnerNamen) { if ([string]::Equals([string]$p[0], $Art, [System.StringComparison]::OrdinalIgnoreCase)) { $name = [string]$p[1] } }
    if ($null -eq $name) { return $null }
    return (Resolve-WaechterShellOrdnerWert -Wurzel 'HKCU:' -Name $name -Tabelle (Get-WaechterBenutzerUmgebungStand).Werte)
}

function Resolve-WaechterShellOrdnerWert {
    param([Parameter(Mandatory = $true)][ValidateSet('HKCU:', 'HKLM:')][string]$Wurzel, [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][System.Collections.Generic.Dictionary[string,string]]$Tabelle)
    $ord = [System.StringComparison]::Ordinal
    $basis = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\'
    if ([string]::Equals($Wurzel, 'HKLM:', [System.StringComparison]::OrdinalIgnoreCase)) { $basis = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\' }
    foreach ($schluessel in @('User Shell Folders', 'Shell Folders')) {
        $w = $null
        try {
            foreach ($x in @(Get-WaechterRegistryWerte -Pfad ($basis + $schluessel))) {
                if ([string]::Equals([string]$x.Name, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { $w = $x; break }
            }
        } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $w = $null }
        if ($null -eq $w) { continue }
        $t = [string]$w.Wert
        if ([string]::Equals([string]$w.Art, 'ExpandString', $ord) -and [string]::Equals($schluessel, 'User Shell Folders', $ord)) {
            $t = Expand-WaechterUmgebungText -Text $t -Tabelle $Tabelle
        } elseif (-not [string]::Equals([string]$w.Art, 'String', $ord)) { continue }
        if ($t.Length -gt 0 -and $t.IndexOf([char]'%') -lt 0) { return $t }
    }
    return $null
}

function Get-WaechterBenutzerUmgebungStand {
    if ($null -eq $script:WaechterBenutzerUmgebung) { $script:WaechterBenutzerUmgebung = New-WaechterBenutzerUmgebung }
    return $script:WaechterBenutzerUmgebung
}

function New-WaechterBenutzerUmgebung {
    $m = New-WaechterSystemUmgebung -NurMaschine
    $werte = $m.Werte
    $fehler = [System.Collections.Generic.List[string]]::new([string[]]@($m.Fehler))
    $profil = $null
    try { $profil = [string][Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, [Environment+SpecialFolderOption]::DoNotVerify) } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $profil = $null }
    if ([string]::IsNullOrEmpty($profil)) {
        try {
            $sid = [string][System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            foreach ($x in @(Get-WaechterRegistryWerte -Pfad ('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\' + $sid))) {
                if (-not [string]::Equals([string]$x.Name, 'ProfileImagePath', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                if ([string]::Equals([string]$x.Art, 'ExpandString', [System.StringComparison]::Ordinal)) { $profil = Expand-WaechterUmgebungText -Text ([string]$x.Wert) -Tabelle $werte }
                elseif ([string]::Equals([string]$x.Art, 'String', [System.StringComparison]::Ordinal)) { $profil = [string]$x.Wert }
            }
        } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $fehler.Add('ProfileList (eigene SID): ' + $_.Exception.Message) }
    }
    if (-not [string]::IsNullOrEmpty($profil) -and $profil.IndexOf([char]'%') -lt 0) { $werte['USERPROFILE'] = $profil }
    else { $fehler.Add('Benutzerprofil: nicht ermittelbar') }
    try { $werte['USERNAME'] = [string][Environment]::UserName; $werte['USERDOMAIN'] = [string][Environment]::UserDomainName } catch { $fehler.Add('Konto: ' + $_.Exception.Message) }
    foreach ($z in @(@('AppData', 'APPDATA'), @('Local AppData', 'LOCALAPPDATA'))) {
        $o = Resolve-WaechterShellOrdnerWert -Wurzel 'HKCU:' -Name $z[0] -Tabelle $werte
        if ($null -ne $o) { $werte[$z[1]] = $o } else { $fehler.Add($z[1] + ': nicht ermittelbar') }
    }
    return [pscustomobject]@{ Werte = $werte; Fehler = [string[]]$fehler.ToArray() }
}

function Get-WaechterProzessUmgebungTabelle {
    $tabelle = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $alle = $null
    try { $alle = [Environment]::GetEnvironmentVariables() } catch { $alle = $null }
    if ($null -ne $alle) { foreach ($e in $alle.GetEnumerator()) { $tabelle[[string]$e.Key] = [string]$e.Value } }
    $benutzer = (Get-WaechterBenutzerUmgebungStand).Werte
    foreach ($n in @('USERPROFILE', 'APPDATA', 'LOCALAPPDATA')) {
        $v = $null
        if ($benutzer.TryGetValue($n, [ref]$v) -and -not [string]::IsNullOrEmpty($v)) { $tabelle[$n] = $v } else { [void]$tabelle.Remove($n) }
    }
    return $tabelle
}

$script:WaechterNetzwerkPfadGrund = 'Netzwerkpfad, nicht geprueft'
$script:WaechterNichtPruefbarGrund = 'Weg nicht pruefbar, nicht geprueft'
$script:WaechterNurOnlineGrund = 'Datei liegt nur online, nicht geprueft'
$script:WaechterMaxLinkTiefe = 8
$script:WaechterNurOnlineMaske = 0x440000
$script:WaechterUrlSchemaRegex = New-WaechterRegex -Muster '^[a-z][a-z0-9+.\-]+:'
$script:WaechterNtPraefixRegex = New-WaechterRegex -Muster '^\\(?:GLOBAL\?\?|DosDevices)\\'
$script:WaechterNetzGeraetRegex = New-WaechterRegex -Muster '^\\Device\\(?:Mup|LanmanRedirector|WebDavRedirector|RdpDr|CscRedirector|P9Rdr|MailslotRedirector)(?:\\|\z)'
$script:WaechterVolumeRegex = New-WaechterRegex -Muster '^Volume\{[0-9a-f\-]+\}(?:\\|\z)'
$script:WaechterLaufwerkRegex = New-WaechterRegex -Muster '^([A-Za-z]):' -MitGrossKlein
$script:WaechterLaufwerkPfadRegex = New-WaechterRegex -Muster '^[A-Za-z]:\\' -MitGrossKlein
$script:WaechterLinkNtRegex = New-WaechterRegex -Muster '^(?:UNC|GLOBALROOT|Global|Volume\{[0-9a-f\-]+\})(?:\\|\z)'
$script:WaechterLinkRelativRegex = New-WaechterRegex -Muster '^\.{1,2}(?:\\|\z)'
$script:WaechterNetzLaufwerkTyp = [System.Collections.Generic.Dictionary[string,bool]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterNetzPruefCache = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterNetzOkMarke = [pscustomobject]@{ Ok = $true }

function Test-WaechterNetzwerkPfad {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    $anf = [char[]]@([char]34, [char]39)
    $rand = $script:WaechterAsciiLeerraum
    $p = $Pfad.Trim($rand).Trim($anf).Trim($rand)
    if ($p.IndexOf([char]'%') -lt 0) { return (Test-WaechterNetzwerkPfadText $p) }
    foreach ($e in @((Expand-WaechterUmgebung -Text $p), (Expand-WaechterUmgebung -Text $p -Systemkonto))) {
        if (Test-WaechterNetzwerkPfadText (([string]$e.Text).Trim($rand).Trim($anf).Trim($rand))) { return $true }
    }
    return $false
}

function Test-WaechterNetzwerkPfadText {
    param([AllowEmptyString()][string]$Pfad)
    $p = $Pfad.Replace([char]'/', [char]'\')
    if ($script:WaechterUrlSchemaRegex.IsMatch($p)) { return $true }
    $geraet = $false; $mitVolume = $false
    if ($p.StartsWith('\\', [System.StringComparison]::Ordinal)) {
        if ($p.Length -lt 4 -or $p[3] -ne [char]'\' -or -not ($p[2] -eq [char]'?' -or $p[2] -eq [char]'.')) { return $true }
        $mitVolume = ($p[2] -eq [char]'?'); $p = $p.Substring(4); $geraet = $true
    } elseif ($p.StartsWith('\??\', [System.StringComparison]::Ordinal)) {
        $p = $p.Substring(4); $geraet = $true; $mitVolume = $true
    } elseif ($p.StartsWith('\', [System.StringComparison]::Ordinal)) {
        if ($script:WaechterNetzGeraetRegex.IsMatch($p)) { return $true }
        $m = $script:WaechterNtPraefixRegex.Match($p)
        if (-not $m.Success) { return $false }
        $p = $p.Substring($m.Length); $geraet = $true; $mitVolume = $true
    }
    $l = $script:WaechterLaufwerkRegex.Match($p)
    if ($l.Success) { return (Test-WaechterNetzLaufwerk -Buchstabe $l.Groups[1].Value) }
    if (-not $geraet) { return $false }
    return (-not ($mitVolume -and $script:WaechterVolumeRegex.IsMatch($p)))
}

function Test-WaechterNetzLaufwerk {
    param([Parameter(Mandatory = $true)][string]$Buchstabe)
    $b = $Buchstabe.Substring(0, 1).ToUpperInvariant()
    $netz = $false
    if ($script:WaechterNetzLaufwerkTyp.TryGetValue($b, [ref]$netz)) { return $netz }
    $netz = $false
    try { $netz = ((New-Object System.IO.DriveInfo($b)).DriveType -eq [System.IO.DriveType]::Network) } catch { $netz = $false }
    $script:WaechterNetzLaufwerkTyp[$b] = $netz
    return $netz
}

function Clear-WaechterNetzwerkCache {
    $script:WaechterNetzLaufwerkTyp.Clear()
    $script:WaechterNetzPruefCache.Clear()
}

function Get-WaechterInnererFehler {
    param([AllowNull()][System.Exception]$Fehler)
    $e = $Fehler
    while ($e -is [System.Management.Automation.MethodException] -and $null -ne $e.InnerException) { $e = $e.InnerException }
    return $e
}

function ConvertTo-WaechterWin32Form {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $ersatz = [char]0xF8FF
    if ($Pfad.IndexOf($ersatz) -ge 0) { return $null }
    $n = $null
    try { $n = [System.IO.Path]::GetFullPath($Pfad.Replace([char]'~', $ersatz)) } catch { return $null }
    return $n.Replace($ersatz, [char]'~')
}

function ConvertTo-WaechterExaktPfad {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    if ($script:WaechterLaufwerkPfadRegex.IsMatch($Pfad)) { return ('\\?\' + $Pfad) }
    return $Pfad
}

$script:WaechterMehrdeutigGrund = 'Name nicht eindeutig'
$script:WaechterKeinPfadText = 'Datei nicht gefunden (kein absoluter lokaler Pfad)'

function Get-WaechterZeichenText {
    param([Parameter(Mandatory = $true)][char]$Zeichen)
    $code = 'U+{0:X4}' -f [int]$Zeichen
    $name = $null
    switch ([int]$Zeichen) {
        0x20 { $name = 'Leerzeichen' }
        0x22 { $name = 'Anfuehrungszeichen' }
        0x2A { $name = 'Stern' }
        0x2E { $name = 'Punkt' }
        0x2F { $name = 'Schraegstrich' }
        0x3A { $name = 'Doppelpunkt' }
        0x3F { $name = 'Fragezeichen' }
        0x85 { $name = 'Zeilenende NEL' }
        0xA0 { $name = 'geschuetztes Leerzeichen' }
        0xF8FF { $name = 'privates Zeichen' }
    }
    if ($null -eq $name) { return $code }
    return ($code + ' (' + $name + ')')
}

function Get-WaechterNamenGrund {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name, [switch]$Letzter)
    if ($Name.Length -eq 0) { return $null }
    $c = $Name[$Name.Length - 1]
    $i = [int]$c
    if (-not ($i -eq 0x2E -or $i -eq 0x20 -or $i -eq 0x85 -or $i -eq 0xA0)) { return $null }
    if ($Letzter) { return ('endet auf ' + (Get-WaechterZeichenText $c)) }
    return ('ein Ordner auf dem Weg endet auf ' + (Get-WaechterZeichenText $c))
}

function Get-WaechterMehrdeutigText {
    param([Parameter(Mandatory = $true)][string]$Grund)
    return ($script:WaechterNichtPruefbarGrund + ' (' + $script:WaechterMehrdeutigGrund + ': ' + $Grund + ')')
}

function Get-WaechterPfadMehrdeutigGrund {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Rest, [AllowNull()][string[]]$Teile, [bool]$Exakt)
    $roh = $Rest.Split([char]'\')
    $letzter = -1
    for ($i = $roh.Length - 1; $i -ge 0; $i--) { if ($roh[$i].Length -gt 0) { $letzter = $i; break } }
    $erwartet = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -le $letzter; $i++) {
        $t = $roh[$i]
        $punkte = ($t.Length -eq 1 -and [int]$t[0] -eq 0x2E) -or ($t.Length -eq 2 -and [int]$t[0] -eq 0x2E -and [int]$t[1] -eq 0x2E)
        if ($t.Length -eq 0 -or $punkte) {
            if ($Exakt) { return 'exakte Schreibweise mit leerem Bestandteil, . oder ..' }
            if ($t.Length -eq 2 -and $erwartet.Count -gt 0) { $erwartet.RemoveAt($erwartet.Count - 1) }
            continue
        }
        $c = [int]$t[$t.Length - 1]
        if ($c -eq 0x2E -or $c -eq 0x20 -or $c -eq 0x85 -or $c -eq 0xA0) {
            $g = Get-WaechterNamenGrund -Name $t -Letzter:($i -eq $letzter)
            if ($null -ne $g) { return $g }
        }
        $erwartet.Add($t)
    }
    $n = 0; if ($null -ne $Teile) { $n = $Teile.Length }
    $anders = ($n -ne $erwartet.Count)
    for ($i = 0; -not $anders -and $i -lt $n; $i++) { $anders = -not [string]::Equals($Teile[$i], $erwartet[$i], [System.StringComparison]::Ordinal) }
    if ($anders) { return 'Windows wuerde den Pfad anders aufloesen' }
    return $null
}

function Get-WaechterNormFehlerGrund {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Rest)
    foreach ($c in $Rest.ToCharArray()) {
        $i = [int]$c
        if ($i -lt 32 -or $i -eq 0x22 -or $i -eq 0x2A -or $i -eq 0x3A -or $i -eq 0x3C -or $i -eq 0x3E -or $i -eq 0x3F -or $i -eq 0x7C -or $i -eq 0xF8FF) {
            return ('enthaelt ' + (Get-WaechterZeichenText $c))
        }
    }
    return 'Windows kann den Pfad nicht normalisieren'
}

function Split-WaechterLokalPfad {
    param([AllowNull()][string]$Pfad, [switch]$MitGrund, [switch]$Roh)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $o = [System.StringComparison]::Ordinal
    $p = $Pfad.TrimStart([char[]]@([char]32, [char]9))
    $zitat = ($p.Length -gt 0 -and [int]$p[0] -eq 34)
    if ($zitat) { $p = $p.Substring(1) }
    $exakt = $false; $geraet = $false; $punktGeraet = $false
    if ($p.StartsWith('\\?\', $o) -or $p.StartsWith('\??\', $o)) {
        $p = $p.Substring(4); $exakt = $true; $geraet = $true
    } else {
        $m = $script:WaechterNtPraefixRegex.Match($p)
        if ($m.Success) { $p = $p.Substring($m.Length); $exakt = $true; $geraet = $true }
    }
    if ($exakt) {
        if ($zitat) { $t = $p.TrimEnd($script:WaechterAsciiLeerraum); if ($t.EndsWith('"', $o)) { $p = $t.Substring(0, $t.Length - 1) } }
    } else {
        if ($Roh) {
            $p = $p.TrimStart([char[]]@([char]32, [char]9, [char]34))
            if ($zitat) { $t = $p.TrimEnd($script:WaechterAsciiLeerraum); if ($t.EndsWith('"', $o)) { $p = $t.Substring(0, $t.Length - 1) } }
        } else { $p = $p.Trim([char[]]@([char]32, [char]9, [char]34)) }
        $p = $p.Replace([char]'/', [char]'\')
        if ($p.StartsWith('\\?\', $o)) { $p = $p.Substring(4); $geraet = $true }
        elseif ($p.StartsWith('\\.\', $o)) { $p = $p.Substring(4); $geraet = $true; $punktGeraet = $true }
    }
    $wurzel = $null; $rest = $null
    $v = $null
    if ($geraet -and -not $punktGeraet) { $v = $script:WaechterVolumeRegex.Match($p) }
    if ($null -ne $v -and $v.Success) {
        $wurzel = '\\?\' + $p.Substring(0, $v.Length).TrimEnd([char]'\') + '\'
        $rest = $p.Substring($v.Length)
    } elseif ($script:WaechterLaufwerkPfadRegex.IsMatch($p)) {
        $wurzel = $p.Substring(0, 3); $rest = $p.Substring(3)
    } else { return $null }
    $grund = $null; $teile = [string[]]@(); $text = ''
    if ($exakt -and $rest.IndexOf([char]'/') -ge 0) { $grund = 'exakte Schreibweise mit ' + (Get-WaechterZeichenText ([char]'/')) }
    else {
        $norm = ConvertTo-WaechterWin32Form ('C:\' + $rest)
        if ($null -eq $norm -or -not $norm.StartsWith('C:\', [System.StringComparison]::OrdinalIgnoreCase)) { $grund = Get-WaechterNormFehlerGrund -Rest $rest }
        else {
            $teile = [string[]]@($norm.Substring(3).Split([char[]]@([char]'\'), [System.StringSplitOptions]::RemoveEmptyEntries))
            $text = $teile -join '\'
            $grund = Get-WaechterPfadMehrdeutigGrund -Rest $rest -Teile $teile -Exakt $exakt
            if ($null -eq $grund) {
                $fix = ConvertTo-WaechterWin32Form ('C:\' + $text)
                if ($null -eq $fix -or -not [string]::Equals($fix, ('C:\' + $text), $o)) { $grund = 'Windows wuerde den Pfad anders aufloesen' }
            }
        }
    }
    if ($null -ne $grund) {
        if ($MitGrund) { return [pscustomobject]@{ Wurzel = $wurzel; Teile = $null; Pfad = $null; Mehrdeutig = $grund; Exakt = $exakt; Rest = $rest } }
        return $null
    }
    return [pscustomobject]@{ Wurzel = $wurzel; Teile = $teile; Pfad = ($wurzel + $text); Mehrdeutig = $null; Exakt = $exakt; Rest = $rest }
}

function Get-WaechterPfadAttribute {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    try { return [System.IO.File]::GetAttributes((ConvertTo-WaechterExaktPfad $Pfad)) }
    catch {
        $e = Get-WaechterInnererFehler $_.Exception
        if ($e -is [System.IO.FileNotFoundException] -or $e -is [System.IO.DirectoryNotFoundException]) { return $null }
        throw $e
    }
}

function Get-WaechterLinkDaten {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $erg = [pscustomobject]@{ Pfad = $Pfad; IstLink = $true; Typ = $null; Ziel = $null; Fehler = $null; Tag = $null; TagName = $null }
    $nativ = Get-WaechterLinkTagNativ -Pfad $Pfad
    if ($null -ne $nativ) { $erg.Tag = $nativ.Tag; $erg.TagName = Get-WaechterReparseTagName -Tag $nativ.Tag }
    $info = $null; $typ = $null
    try {
        $info = [psobject]::AsPSObject([System.IO.FileInfo]::new((ConvertTo-WaechterExaktPfad $Pfad)))
        $typ = [string][Microsoft.PowerShell.Commands.InternalSymbolicLinkLinkCodeMethods]::GetLinkType($info)
    } catch {
        $fehler = Get-WaechterInnererFehler $_.Exception
        $erg.Fehler = $fehler.Message
        if ($null -ne $nativ) {
            if ($erg.Tag -eq $script:WaechterReparseTagSymlink) { $erg.Typ = 'SymbolicLink' }
            elseif ($erg.Tag -eq $script:WaechterReparseTagMountPoint) { $erg.Typ = 'Junction' }
            if (Test-WaechterZugriffVerweigert $fehler) { $erg.Fehler = $script:WaechterLinkGesperrtText + ' (' + $erg.TagName + ')' }
        }
        return $erg
    }
    if (-not ([string]::Equals($typ, 'SymbolicLink', [System.StringComparison]::Ordinal) -or [string]::Equals($typ, 'Junction', [System.StringComparison]::Ordinal))) {
        if ($null -ne $nativ -and $nativ.IstNamensErsatz) {
            if ($erg.Tag -eq $script:WaechterReparseTagSymlink) { $erg.Typ = 'SymbolicLink' }
            elseif ($erg.Tag -eq $script:WaechterReparseTagMountPoint) { $erg.Typ = 'Junction' }
            $erg.Fehler = 'Reparse-Punkt mit Namensersatz (' + $erg.TagName + '), PowerShell liest kein Ziel'
            return $erg
        }
        $erg.IstLink = $false
        return $erg
    }
    $erg.Typ = $typ
    try {
        foreach ($z in [Microsoft.PowerShell.Commands.InternalSymbolicLinkLinkCodeMethods]::GetTarget($info)) {
            if (-not [string]::IsNullOrWhiteSpace([string]$z)) { $erg.Ziel = ([string]$z).TrimEnd([char]0); break }
        }
    } catch { $erg.Fehler = (Get-WaechterInnererFehler $_.Exception).Message }
    return $erg
}

function New-WaechterNetzErgebnis {
    param($Pfad, $Ok = $false, $IstNetzwerk = $false, $Pruefbar = $true, $Art, $Grund, $LinkPfad, $Ziel, $NetzZiel,
          $Normiert, $Existiert = $false, $NurOnline = $false)
    return [pscustomobject]@{ Pfad = $Pfad; Ok = [bool]$Ok; IstNetzwerk = [bool]$IstNetzwerk; Pruefbar = [bool]$Pruefbar; Art = $Art
        Grund = $Grund; LinkPfad = $LinkPfad; Ziel = $Ziel; NetzZiel = $NetzZiel; Normiert = $Normiert; Existiert = [bool]$Existiert
        NurOnline = [bool]$NurOnline }
}

function Get-WaechterNetzwerkPruefung {
    param([AllowNull()][string]$Pfad, [int]$Tiefe = 0)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return (New-WaechterNetzErgebnis -Pfad $Pfad -Pruefbar $false -Art 'Ungueltig' -Grund 'Kein Pfad angegeben.') }
    if (Test-WaechterNetzwerkPfad $Pfad) {
        return (New-WaechterNetzErgebnis -Pfad $Pfad -IstNetzwerk $true -Art 'Netzwerkpfad' -Grund $script:WaechterNetzwerkPfadGrund -NetzZiel $Pfad)
    }
    $z = Split-WaechterLokalPfad $Pfad -MitGrund
    if ($null -eq $z) {
        return (New-WaechterNetzErgebnis -Pfad $Pfad -Pruefbar $false -Art 'Ungueltig' -Grund ($script:WaechterNichtPruefbarGrund + ' (kein absoluter lokaler Pfad)'))
    }
    if ($null -ne $z.Mehrdeutig) {
        return (New-WaechterNetzErgebnis -Pfad $Pfad -Pruefbar $false -Art 'Mehrdeutig' -Grund (Get-WaechterMehrdeutigText $z.Mehrdeutig))
    }
    $aktuell = $z.Wurzel
    $existiert = $true; $nurOnline = $false
    $teile = $z.Teile
    for ($i = 0; $i -lt $teile.Length; $i++) {
        if ($aktuell.EndsWith('\', [System.StringComparison]::Ordinal)) { $aktuell = $aktuell + $teile[$i] } else { $aktuell = $aktuell + '\' + $teile[$i] }
        $gemerkt = $null
        if ($i -lt $teile.Length - 1 -and $script:WaechterNetzPruefCache.TryGetValue($aktuell, [ref]$gemerkt)) {
            if ($gemerkt.Ok) { continue }
            return (New-WaechterNetzErgebnis -Pfad $Pfad -IstNetzwerk $gemerkt.IstNetzwerk -Pruefbar $gemerkt.Pruefbar -Art $gemerkt.Art -Grund $gemerkt.Grund `
                -LinkPfad $gemerkt.LinkPfad -Ziel $gemerkt.Ziel -NetzZiel $gemerkt.NetzZiel -Normiert $z.Pfad)
        }
        $attr = $null
        try { $attr = Get-WaechterPfadAttribute -Pfad $aktuell }
        catch {
            $text = (Get-WaechterInnererFehler $_.Exception).Message
            return (New-WaechterNetzErgebnis -Pfad $Pfad -Pruefbar $false -Art 'Unlesbar' -LinkPfad $aktuell -Normiert $z.Pfad `
                -Grund ($script:WaechterNichtPruefbarGrund + ' (Attribute von ' + $aktuell + ' nicht lesbar: ' + $text + ')'))
        }
        if ($null -eq $attr) { $existiert = $false; break }
        $a = [int]$attr
        $letzter = ($i -eq $teile.Length - 1)
        $linkOk = $false
        $hierNurOnline = Test-WaechterNurOnline $a
        if (($a -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0 -and (-not $hierNurOnline -or -not $letzter)) {
            $link = Get-WaechterLinkDaten -Pfad $aktuell
            if ($link.IstLink) {
                $zp = Get-WaechterLinkZielPruefung -LinkPfad $aktuell -Ziel $link.Ziel -Typ $link.Typ -Fehler $link.Fehler -Tiefe $Tiefe
                if (-not $zp.Ok) {
                    if (-not [string]::Equals([string]$zp.Art, 'Tiefe', [System.StringComparison]::Ordinal)) { $script:WaechterNetzPruefCache[$aktuell] = $zp }
                    return (New-WaechterNetzErgebnis -Pfad $Pfad -IstNetzwerk $zp.IstNetzwerk -Pruefbar $zp.Pruefbar -Art $zp.Art -Grund $zp.Grund `
                        -LinkPfad $zp.LinkPfad -Ziel $zp.Ziel -NetzZiel $zp.NetzZiel -Normiert $z.Pfad)
                }
                if ($letzter) { $linkOk = $true; $existiert = [bool]$zp.Existiert; $nurOnline = [bool]$zp.NurOnline }
            }
        }
        if (($a -band [int][System.IO.FileAttributes]::Directory) -ne 0) {
            if (-not $hierNurOnline -or ($a -band [int][System.IO.FileAttributes]::ReparsePoint) -eq 0 -or -not $letzter) {
                $script:WaechterNetzPruefCache[$aktuell] = $script:WaechterNetzOkMarke
            }
            if ($letzter -and -not $linkOk) { $nurOnline = $hierNurOnline }
        }
        elseif ($letzter -and -not $linkOk) { $nurOnline = $hierNurOnline }
    }
    return (New-WaechterNetzErgebnis -Pfad $Pfad -Ok $true -Normiert $z.Pfad -Existiert $existiert -NurOnline $nurOnline)
}

function Get-WaechterLinkZielPruefung {
    param([Parameter(Mandatory = $true)][string]$LinkPfad, [AllowNull()][string]$Ziel, [AllowNull()][string]$Typ,
          [AllowNull()][string]$Fehler, [int]$Tiefe = 0)
    if ([string]::IsNullOrWhiteSpace($Ziel)) {
        $text = 'Ziel des Links ' + $LinkPfad + ' nicht lesbar'
        if (-not [string]::IsNullOrEmpty($Fehler)) { $text = $text + ': ' + $Fehler }
        return (New-WaechterNetzErgebnis -Pfad $LinkPfad -Pruefbar $false -Art 'Unlesbar' -LinkPfad $LinkPfad -Grund ($script:WaechterNichtPruefbarGrund + ' (' + $text + ')'))
    }
    $zt = $Ziel.TrimEnd([char]0)
    $nt = $zt
    $istJunction = [string]::Equals($Typ, 'Junction', [System.StringComparison]::Ordinal)
    $ntForm = ($script:WaechterLinkNtRegex.IsMatch($zt) -or $script:WaechterLaufwerkRegex.IsMatch($zt) -or
            ($istJunction -and -not $zt.StartsWith('\', [System.StringComparison]::Ordinal)))
    if ($ntForm) { $nt = '\??\' + $zt }
    if (Test-WaechterNetzwerkPfad $nt) {
        return (New-WaechterNetzErgebnis -Pfad $LinkPfad -IstNetzwerk $true -Art 'Link' -LinkPfad $LinkPfad -Ziel $zt -NetzZiel $zt `
            -Grund ($script:WaechterNetzwerkPfadGrund + ' (Link ' + $LinkPfad + ' zeigt ins Netz: ' + $zt + ')'))
    }
    $absolut = $null
    $lokal = Split-WaechterLokalPfad $nt -MitGrund
    if ($null -ne $lokal -and $null -ne $lokal.Mehrdeutig) {
        return (New-WaechterNetzErgebnis -Pfad $LinkPfad -Pruefbar $false -Art 'Mehrdeutig' -LinkPfad $LinkPfad -Ziel $zt `
            -Grund ($script:WaechterNichtPruefbarGrund + ' (Ziel des Links ' + $LinkPfad + ' nicht eindeutig: ' + $lokal.Mehrdeutig + ')'))
    }
    if ($null -ne $lokal) {
        if ($lokal.Teile.Length -eq 0 -and $lokal.Wurzel.StartsWith('\\?\', [System.StringComparison]::Ordinal)) {
            return (New-WaechterNetzErgebnis -Pfad $LinkPfad -Ok $true -LinkPfad $LinkPfad -Ziel $zt -Existiert $true)
        }
        $absolut = $lokal.Pfad
    } elseif (-not $istJunction -and -not $ntForm) {
        $eindeutig = $true
        foreach ($t in $zt.Split([char]'\')) {
            if ([string]::Equals($t, '.', [System.StringComparison]::Ordinal) -or [string]::Equals($t, '..', [System.StringComparison]::Ordinal)) { continue }
            if ($t.EndsWith('.', [System.StringComparison]::Ordinal) -or $t.EndsWith(' ', [System.StringComparison]::Ordinal)) { $eindeutig = $false; break }
        }
        $trenner = $LinkPfad.LastIndexOf([char]'\')
        if (-not $eindeutig -or $zt.IndexOf([char]'/') -ge 0) { $absolut = $null }
        elseif ($script:WaechterLinkRelativRegex.IsMatch($zt) -and $trenner -gt 0) {
            $absolut = $LinkPfad.Substring(0, $trenner) + '\' + $zt
        } elseif ($zt.StartsWith('\', [System.StringComparison]::Ordinal) -and -not $zt.StartsWith('\\', [System.StringComparison]::Ordinal) -and
                  -not $zt.StartsWith('\Device\', [System.StringComparison]::OrdinalIgnoreCase)) {
            $wl = Split-WaechterLokalPfad $LinkPfad
            if ($null -ne $wl) { $absolut = $wl.Wurzel.TrimEnd([char]'\') + $zt }
        }
    }
    if ($null -eq $absolut) {
        return (New-WaechterNetzErgebnis -Pfad $LinkPfad -Pruefbar $false -Art 'Unlesbar' -LinkPfad $LinkPfad -Ziel $zt `
            -Grund ($script:WaechterNichtPruefbarGrund + ' (Ziel des Links ' + $LinkPfad + ' nicht eindeutig: ' + $zt + ')'))
    }
    if ($Tiefe + 1 -gt $script:WaechterMaxLinkTiefe) {
        return (New-WaechterNetzErgebnis -Pfad $LinkPfad -Pruefbar $false -Art 'Tiefe' -LinkPfad $LinkPfad -Ziel $zt `
            -Grund ($script:WaechterNichtPruefbarGrund + ' (mehr als ' + $script:WaechterMaxLinkTiefe + ' Link-Ebenen ab ' + $LinkPfad + ')'))
    }
    $unter = Get-WaechterNetzwerkPruefung -Pfad $absolut -Tiefe ($Tiefe + 1)
    if ($unter.Ok) { return (New-WaechterNetzErgebnis -Pfad $LinkPfad -Ok $true -LinkPfad $LinkPfad -Ziel $zt -Normiert $unter.Normiert -Existiert $unter.Existiert -NurOnline $unter.NurOnline) }
    if ($unter.IstNetzwerk) {
        $netz = $unter.NetzZiel; if ($null -eq $netz) { $netz = $absolut }
        return (New-WaechterNetzErgebnis -Pfad $LinkPfad -IstNetzwerk $true -Art 'Link' -LinkPfad $LinkPfad -Ziel $zt -NetzZiel $netz `
            -Grund ($script:WaechterNetzwerkPfadGrund + ' (Link ' + $LinkPfad + ' -> ' + $zt + ' fuehrt ins Netz: ' + $netz + ')'))
    }
    $art = $unter.Art; if ($null -eq $art) { $art = 'Unlesbar' }
    return (New-WaechterNetzErgebnis -Pfad $LinkPfad -Pruefbar $false -Art $art -LinkPfad $LinkPfad -Ziel $zt `
        -Grund ($script:WaechterNichtPruefbarGrund + ' (Link ' + $LinkPfad + ' -> ' + $zt + ': ' + $unter.Grund + ')'))
}

function Get-WaechterSperrGrund {
    param([Parameter(Mandatory = $true)][psobject]$Pruefung)
    if (-not $Pruefung.Ok) { return [string]$Pruefung.Grund }
    if ($Pruefung.NurOnline) { return $script:WaechterNurOnlineGrund }
    return $null
}

function Get-WaechterPfadRand {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $o = [System.StringComparison]::Ordinal
    $k = $Text.TrimStart($script:WaechterAsciiLeerraum)
    $zitat = ($k.Length -gt 0 -and [int]$k[0] -eq 34)
    if ($zitat) { $k = $k.Substring(1) }
    if ($k.StartsWith('\\?\', $o) -or $k.StartsWith('\??\', $o)) {
        if ($zitat) { $t = $k.TrimEnd($script:WaechterAsciiLeerraum); if ($t.EndsWith('"', $o)) { $k = $t.Substring(0, $t.Length - 1) } }
        return $k
    }
    return $Text.Trim($script:WaechterAsciiLeerraum).Trim([char]34)
}

function ConvertTo-WaechterNormPfad {
    param([AllowNull()][string]$Pfad, [switch]$OhneUmgebung)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $o = [System.StringComparison]::Ordinal
    $p = Get-WaechterPfadRand $Pfad
    $exakt = ($p.StartsWith('\\?\', $o) -or $p.StartsWith('\??\', $o))
    if (-not $exakt) {
        $p = $p.Replace([char]'/', [char]'\')
        if ($p.StartsWith('\\.\', $o) -and $script:WaechterLaufwerkPfadRegex.IsMatch($p.Substring(4))) { $p = $p.Substring(4) }
    }
    if ($exakt -or $p.EndsWith('.', $o) -or $p.IndexOf('.\', $o) -ge 0 -or $p.IndexOf(' \', $o) -ge 0 -or $p.IndexOfAny($script:WaechterNetEndZeichen) -ge 0) {
        $z = Split-WaechterLokalPfad $p -MitGrund
        if ($null -ne $z -and $null -ne $z.Mehrdeutig) { return $p }
    }
    $netz = Test-WaechterNetzwerkPfad $p
    if ($p.StartsWith('\\?\', $o) -or $p.StartsWith('\??\', $o)) {
        $rest = $p.Substring(4)
        if ($script:WaechterVolumeRegex.IsMatch($rest)) {
            if (-not $netz) { $z = Split-WaechterLokalPfad $p; if ($null -ne $z) { return $z.Pfad } }
            return $p
        }
        if ($script:WaechterLaufwerkPfadRegex.IsMatch($rest) -or $rest.StartsWith('UNC\', [System.StringComparison]::OrdinalIgnoreCase)) { $p = $rest }
    }
    if ($p.StartsWith('UNC\', [System.StringComparison]::OrdinalIgnoreCase)) { $p = '\' + $p.Substring(3) }
    if (-not $netz -and $script:WaechterLaufwerkPfadRegex.IsMatch($p) -and $p.IndexOfAny($script:WaechterNetEndZeichen, $p.Length - 1) -lt 0) {
        $darf = ($p.IndexOf([char]'~') -lt 0)
        if (-not $darf) { $darf = (Get-WaechterNetzwerkPruefung -Pfad $p).Ok }
        if ($darf) { try { $p = [System.IO.Path]::GetFullPath($p) } catch { } }
    }
    if ($p.Length -gt 3) { $p = $p.TrimEnd('\') }
    return $p
}

function Update-WaechterAusschluesse {
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($k in @($script:WaechterBenutzerAusschluesse)) {
        $n = ConvertTo-WaechterNormPfad $k -OhneUmgebung
        if ($n -and -not $liste.Contains($n)) { $liste.Add($n) }
    }
    if ($script:WaechterTestModusAktiv) {
        $n = ConvertTo-WaechterNormPfad ([System.IO.Path]::Combine($script:WaechterBasis, 'tests')) -OhneUmgebung
        if ($n -and -not $liste.Contains($n)) { $liste.Add($n) }
    }
    $script:WaechterAusschluesse = $liste.ToArray()

    $eigene = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($rel in $script:WaechterEigeneEngineDateien) {
        $n = ConvertTo-WaechterNormPfad ([System.IO.Path]::Combine($script:WaechterBasis, $rel)) -OhneUmgebung
        if ($n) { [void]$eigene.Add($n) }
    }
    if ([string]::Equals([System.IO.Path]::GetFileName($script:WaechterBasis), 'engine', [System.StringComparison]::OrdinalIgnoreCase)) {
        $app = [System.IO.Path]::GetDirectoryName($script:WaechterBasis)
        if (-not [string]::IsNullOrEmpty($app)) {
            foreach ($rel in $script:WaechterEigeneAppDateien) {
                $n = ConvertTo-WaechterNormPfad ([System.IO.Path]::Combine($app, $rel)) -OhneUmgebung
                if ($n) { [void]$eigene.Add($n) }
            }
        }
    }
    $script:WaechterEigeneDateienSet = $eigene
    $script:WaechterWlCache = $null
}

$script:WaechterAusschlussAbsolutRegex = New-WaechterRegex -Muster '^(?:[A-Za-z]:\\|\\\\[^\\])' -MitGrossKlein

function Set-WaechterAusschluesse {
    param([AllowNull()][AllowEmptyCollection()][string[]]$Pfade)
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($p in (Split-WaechterListe $Pfade)) {
        if (-not $script:WaechterAusschlussAbsolutRegex.IsMatch($p)) {
            Write-WaechterStatus -Typ Warnung ('Ausschluss ist kein absoluter Pfad und wird ignoriert: ' + $p)
            continue
        }
        $n = ConvertTo-WaechterNormPfad $p -OhneUmgebung
        if ($n -and -not $liste.Contains($n)) { $liste.Add($n) }
    }
    $script:WaechterBenutzerAusschluesse = [string[]]$liste.ToArray()
    Update-WaechterAusschluesse
    return [string[]]$liste.ToArray()
}

function Get-WaechterEigeneDateien {
    return [string[]]@($script:WaechterEigeneDateienSet)
}

function Get-WaechterUmleitung {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    if (Test-WaechterNetzwerkPfad $Pfad) { return $Pfad }
    $z = Split-WaechterLokalPfad $Pfad
    if ($null -eq $z) { return $Pfad }
    return (Get-WaechterUmleitungTeile -Wurzel $z.Wurzel -Teile $z.Teile)
}

function Get-WaechterUmleitungTeile {
    param([Parameter(Mandatory = $true)][string]$Wurzel, [AllowNull()][string[]]$Teile)
    $aktuell = $Wurzel
    if ($null -eq $Teile) { return $null }
    foreach ($t in $Teile) {
        if ($aktuell.EndsWith('\', [System.StringComparison]::Ordinal)) { $aktuell = $aktuell + $t } else { $aktuell = $aktuell + '\' + $t }
        $attr = $null
        try { $attr = Get-WaechterPfadAttribute -Pfad $aktuell } catch { return $aktuell }
        if ($null -eq $attr) { return $null }
        if ((([int]$attr -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) -and (Get-WaechterLinkDaten -Pfad $aktuell).IstLink) { return $aktuell }
    }
    return $null
}

function ConvertTo-WaechterSicheresZiel {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $p = $Pfad.Trim($script:WaechterAsciiLeerraum)
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($p)) { return $null }
    if ($p.IndexOfAny($script:WaechterNetEndZeichen, $p.Length - 1) -ge 0) { return $null }
    if (Test-WaechterNetzwerkPfad $p) { return $null }
    $zerlegt = Split-WaechterLokalPfad $p -MitGrund
    if ($null -eq $zerlegt -or $null -ne $zerlegt.Mehrdeutig) { return $null }
    foreach ($t in @($zerlegt.Teile)) { if (Test-WaechterKurznameForm ([string]$t)) { return $null } }
    if ($p.IndexOf([char]':', 2) -ge 0) { return $null }
    if ($p.IndexOfAny([char[]]@('*', '?', '"', '<', '>', '|')) -ge 0) { return $null }
    foreach ($c in $p.ToCharArray()) { if ([int]$c -lt 32) { return $null } }
    $voll = ConvertTo-WaechterWin32Form $p
    if ($null -eq $voll) { return $null }
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($voll) -or $voll.Length -lt 4 -or [int]$voll[3] -eq 92) { return $null }
    return $voll.TrimEnd('\')
}

function Get-WaechterSchreibZiel {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $o = [System.StringComparison]::Ordinal
    $z = Split-WaechterLokalPfad $Pfad -MitGrund -Roh
    if ($null -eq $z -or -not $script:WaechterLaufwerkPfadRegex.IsMatch([string]$z.Wurzel)) { return $null }
    if ($null -eq $z.Mehrdeutig) {
        if ($z.Exakt) { return $null }
        $voll = ConvertTo-WaechterSicheresZiel $z.Pfad
        if ($null -eq $voll) { return $null }
        $n = Split-WaechterLokalPfad $voll
        if ($null -eq $n -or $n.Teile.Length -eq 0) { return $null }
        return [pscustomobject]@{ Pfad = $voll; Exakt = ('\\?\' + $voll); Wurzel = [string]$n.Wurzel; Teile = [string[]]$n.Teile; Mehrdeutig = $null }
    }
    if (Test-WaechterNetzwerkPfad ([string]$z.Wurzel)) { return $null }
    $teile = ([string]$z.Rest).Split([char]'\')
    foreach ($t in $teile) {
        if ($t.Length -eq 0 -or [string]::Equals($t, '.', $o) -or [string]::Equals($t, '..', $o)) { return $null }
        if (Test-WaechterKurznameForm $t) { return $null }
        foreach ($c in $t.ToCharArray()) {
            $i = [int]$c
            if ($i -lt 32 -or $i -eq 0x22 -or $i -eq 0x2A -or $i -eq 0x2F -or $i -eq 0x3A -or $i -eq 0x3C -or $i -eq 0x3E -or $i -eq 0x3F -or $i -eq 0x7C -or $i -eq 0xF8FF) { return $null }
        }
    }
    $text = [string]$z.Wurzel + ($teile -join '\')
    return [pscustomobject]@{ Pfad = $text; Exakt = ('\\?\' + $text); Wurzel = [string]$z.Wurzel; Teile = [string[]]$teile; Mehrdeutig = [string]$z.Mehrdeutig }
}

function Set-WaechterDatenOrdner {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $script:WaechterDatenOrdner = ConvertTo-WaechterNormPfad $Pfad -OhneUmgebung
    Update-WaechterAusschluesse
}

$script:WaechterPfadArten = @('Basis', 'Daten', 'Berichte', 'Quarantaene', 'Sicherungen', 'Protokoll', 'Lib', 'Module', 'Tests', 'Fixtures')

function Get-WaechterPfad {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('Basis', 'Daten', 'Berichte', 'Quarantaene', 'Sicherungen', 'Protokoll', 'Lib', 'Module', 'Tests', 'Fixtures')]
        [string]$Art,
        [switch]$Erstellen
    )
    $kanon = Get-WaechterKanonischerWert -Wert $Art -Erlaubt $script:WaechterPfadArten
    if ($null -eq $kanon) { throw ('Get-WaechterPfad: unbekannte Art "' + (ConvertTo-WaechterAnzeigeText $Art) + '"') }
    $Art = $kanon
    $wurzel = $script:WaechterBasis; $teil = ''
    switch -CaseSensitive ($Art) {
        'Basis'       { $teil = '' }
        'Daten'       { $wurzel = $script:WaechterDatenOrdner }
        'Berichte'    { $wurzel = $script:WaechterDatenOrdner; $teil = 'Berichte' }
        'Quarantaene' { $wurzel = $script:WaechterDatenOrdner; $teil = 'Quarantaene' }
        'Sicherungen' { $wurzel = $script:WaechterDatenOrdner; $teil = 'Quarantaene\Sicherungen' }
        'Protokoll'   { $wurzel = $script:WaechterDatenOrdner; $teil = 'Quarantaene\protokoll.log' }
        'Lib'         { $teil = 'lib' }
        'Module'      { $teil = 'modules' }
        'Tests'       { $teil = 'tests' }
        'Fixtures'    { $teil = 'tests\fixtures' }
    }
    $p = $wurzel
    if ($teil.Length -gt 0) {
        if ([string]::IsNullOrWhiteSpace($wurzel)) { throw ('Get-WaechterPfad: kein Ordner fuer ' + $Art + ' (Datenordner nicht gesetzt).') }
        $p = [System.IO.Path]::Combine($wurzel, $teil)
    }
    if ($Erstellen) {
        $ordner = $p
        if ([string]::Equals($Art, 'Protokoll', [System.StringComparison]::Ordinal)) { $ordner = [System.IO.Path]::GetDirectoryName($p) }
        if (-not [System.IO.Directory]::Exists($ordner)) { [void][System.IO.Directory]::CreateDirectory($ordner) }
    }
    return $p
}

function Get-WaechterStandardAusschluesse {
    return [string[]]$script:WaechterAusschluesse
}

function Test-WaechterAusgeschlossen {
    param([AllowNull()][string]$Pfad, [string[]]$Ausschlusspfade)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    if ($null -eq $Ausschlusspfade) { $Ausschlusspfade = $script:WaechterAusschluesse }
    $p = $Pfad.Trim($script:WaechterAsciiLeerraum).Trim([char]34).Replace('/', '\')
    if ($p.StartsWith('\\?\', [System.StringComparison]::Ordinal) -or $p.StartsWith('\??\', [System.StringComparison]::Ordinal)) { $p = $p.Substring(4) }
    elseif ($p.StartsWith('\\.\', [System.StringComparison]::Ordinal) -and $script:WaechterLaufwerkPfadRegex.IsMatch($p.Substring(4))) { $p = $p.Substring(4) }
    $ohne = $p.TrimEnd('\')
    if ($script:WaechterEigeneDateienSet.Count -gt 0) {
        if ($script:WaechterEigeneDateienSet.Contains($ohne)) { return $true }
        if ($ohne.IndexOf('\..', [System.StringComparison]::Ordinal) -ge 0 -or $ohne.IndexOf('\.\', [System.StringComparison]::Ordinal) -ge 0) {
            $n = ConvertTo-WaechterNormPfad $ohne
            if ($n -and $script:WaechterEigeneDateienSet.Contains($n)) { return $true }
        }
    }
    $p = $ohne + '\'
    if ($script:WaechterDatenOrdner) {
        $d = $script:WaechterDatenOrdner.TrimEnd('\')
        if ($p.StartsWith($d + '\Berichte\', [System.StringComparison]::OrdinalIgnoreCase) -or $p.StartsWith($d + '\Quarantaene\', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    foreach ($ausnahme in $script:WaechterAusschlussAusnahmen) {
        if ($p.StartsWith($ausnahme.TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    }
    foreach ($a in $Ausschlusspfade) {
        if ([string]::IsNullOrEmpty($a)) { continue }
        if ($p.StartsWith($a.TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Set-WaechterTestModus {
    param([switch]$Aus)
    if ($Aus) {
        $script:WaechterTestModusAktiv = $false
        $script:WaechterAusschlussAusnahmen = @()
    } else {
        $script:WaechterTestModusAktiv = $true
        $script:WaechterAusschlussAusnahmen = @(ConvertTo-WaechterNormPfad ([System.IO.Path]::Combine($script:WaechterBasis, 'tests\fixtures')) -OhneUmgebung)
    }
    Update-WaechterAusschluesse
}

function Get-WaechterStandardDatenOrdner {
    param([switch]$Admin)
    $wurzel = $null
    try {
        if ($Admin) { $wurzel = Get-WaechterGemeinsamerOrdner -Art ProgramData }
        else { $wurzel = Get-WaechterBenutzerOrdner -Art LocalApplicationData }
    } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $wurzel = $null }
    if ([string]::IsNullOrEmpty($wurzel) -or (Test-WaechterNetzwerkPfad $wurzel)) { return $null }
    if ($Admin -and -not $script:WaechterLaufwerkPfadRegex.IsMatch($wurzel)) { return $null }
    return ($wurzel.TrimEnd([char]'\') + '\ONIDEV\Shield')
}

function New-WaechterGeschuetzteAcl {
    $sec = New-Object System.Security.AccessControl.DirectorySecurity
    $sec.SetAccessRuleProtection($true, $false)
    $vererbung = [System.Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    $keine = [System.Security.AccessControl.PropagationFlags]::None
    $erlauben = [System.Security.AccessControl.AccessControlType]::Allow
    $system = New-Object System.Security.Principal.SecurityIdentifier($script:WaechterSidSystem)
    $admins = New-Object System.Security.Principal.SecurityIdentifier($script:WaechterSidAdmins)
    $benutzer = New-Object System.Security.Principal.SecurityIdentifier($script:WaechterSidBenutzer)
    $voll = [System.Security.AccessControl.FileSystemRights]::FullControl
    $lesen = [System.Security.AccessControl.FileSystemRights]::ReadAndExecute
    $sec.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($system, $voll, $vererbung, $keine, $erlauben)))
    $sec.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($admins, $voll, $vererbung, $keine, $erlauben)))
    $sec.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($benutzer, $lesen, $vererbung, $keine, $erlauben)))
    $sec.SetOwner($admins)
    return , $sec
}

function Get-WaechterOrdnerSchutz {
    param([Parameter(Mandatory = $true)][string]$Pfad, [switch]$Vorfahr, [switch]$MitEltern)
    $erg = [pscustomobject]@{ Pfad = $Pfad; Existiert = $false; IstOrdner = $false; Umleitung = $null; Besitzer = $null
        BesitzerOk = $false; Geschuetzt = $false; Schreibende = [string[]]@(); Ok = $false; Grund = $null }
    $voll = $null
    if (Test-WaechterNetzwerkPfad $Pfad) { $erg.Grund = $script:WaechterNetzwerkPfadGrund + ' (nur lokale Laufwerkspfade koennen geschuetzt sein).'; return $erg }
    $zerlegt = Split-WaechterLokalPfad $Pfad -MitGrund -Roh
    if ($null -ne $zerlegt -and $null -ne $zerlegt.Mehrdeutig) { $erg.Grund = (Get-WaechterMehrdeutigText $zerlegt.Mehrdeutig) + '.'; return $erg }
    if ($null -eq $zerlegt -or -not $script:WaechterLaufwerkPfadRegex.IsMatch($zerlegt.Wurzel)) { $erg.Grund = 'Nur lokale Laufwerkspfade (C:\...) koennen geschuetzt sein.'; return $erg }
    $voll = $zerlegt.Pfad
    if ($voll.Length -gt 3) { $voll = $voll.TrimEnd('\') }
    $erg.Pfad = $voll
    $umleitung = Get-WaechterUmleitung -Pfad $voll
    if ($null -ne $umleitung) {
        if ([string]::Equals($umleitung, $voll, [System.StringComparison]::OrdinalIgnoreCase)) {
            $erg.Existiert = $true
            try { $erg.IstOrdner = (([int](Get-WaechterPfadAttribute -Pfad $voll) -band [int][System.IO.FileAttributes]::Directory) -ne 0) } catch { }
        }
        $erg.Umleitung = $umleitung; $erg.Grund = ('Umleitung (Junction/symbolischer Link): ' + $umleitung); return $erg
    }
    try { $voll = [System.IO.Path]::GetFullPath($voll) } catch { $erg.Grund = 'Ungueltiger Pfad.'; return $erg }
    if ($voll.Length -gt 3) { $voll = $voll.TrimEnd('\') }
    $erg.Pfad = $voll
    $lang = Split-WaechterLokalPfad $voll -MitGrund -Roh
    if ($null -eq $lang) { $erg.Grund = 'Ungueltiger Pfad.'; return $erg }
    if ($null -ne $lang.Mehrdeutig) { $erg.Grund = (Get-WaechterMehrdeutigText $lang.Mehrdeutig) + '.'; return $erg }
    if (-not [System.IO.Directory]::Exists($voll)) {
        if ([System.IO.File]::Exists($voll)) { $erg.Existiert = $true; $erg.Grund = 'Ist eine Datei, kein Ordner.' }
        else { $erg.Grund = 'Ordner existiert nicht.' }
        return $erg
    }
    $erg.Existiert = $true; $erg.IstOrdner = $true
    $sec = $null
    try { $sec = New-Object System.Security.AccessControl.DirectorySecurity($voll, [System.Security.AccessControl.AccessControlSections]'Access, Owner') }
    catch { $erg.Grund = ('Berechtigungen nicht lesbar: ' + $_.Exception.Message); return $erg }
    $besitzer = $null
    try { $besitzer = $sec.GetOwner([System.Security.Principal.SecurityIdentifier]).Value } catch { $besitzer = $null }
    $erg.Besitzer = $besitzer
    $erg.BesitzerOk = ($null -ne $besitzer -and $script:WaechterVertrauteBesitzerSet.Contains($besitzer))
    $erg.Geschuetzt = [bool]$sec.AreAccessRulesProtected
    $maske = 0x500D0046
    if ($Vorfahr) {
        $maske = 0x100D0040
        if ([string]::IsNullOrEmpty([System.IO.Path]::GetDirectoryName($voll))) { $maske = $maske -band (-bnot 0x10000) }
    }
    $schreibende = [System.Collections.Generic.List[string]]::new()
    try {
        foreach ($r in $sec.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])) {
            if ($r.AccessControlType -ne [System.Security.AccessControl.AccessControlType]::Allow) { continue }
            $sid = $r.IdentityReference.Value
            if ($script:WaechterVertrauteAceSidSet.Contains([string]$sid)) { continue }
            if ($Vorfahr -and (($r.PropagationFlags -band [System.Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0)) { continue }
            $recht = [int]$r.FileSystemRights
            if (($recht -band $maske) -ne 0) { $schreibende.Add(('{0}: 0x{1:X8}' -f $sid, $recht)) }
        }
    } catch { $erg.Grund = ('Berechtigungen nicht auswertbar: ' + $_.Exception.Message); return $erg }
    $erg.Schreibende = [string[]]$schreibende.ToArray()
    if (-not $erg.BesitzerOk) { $erg.Grund = ('Besitzer ist nicht SYSTEM/Administratoren/TrustedInstaller: ' + $besitzer); return $erg }
    if ($schreibende.Count -gt 0) { $erg.Grund = ('Andere Konten duerfen schreiben oder Rechte aendern: ' + ($schreibende -join '; ')); return $erg }
    if ($MitEltern) {
        $eltern = [System.IO.Path]::GetDirectoryName($voll)
        while (-not [string]::IsNullOrEmpty($eltern)) {
            $e = Get-WaechterOrdnerSchutz -Pfad $eltern -Vorfahr
            if (-not $e.Ok) { $erg.Grund = ('Uebergeordneter Ordner ' + $e.Pfad + ' ist nicht geschuetzt: ' + $e.Grund); return $erg }
            $naechster = [System.IO.Path]::GetDirectoryName($eltern)
            if ([string]::IsNullOrEmpty($naechster) -or [string]::Equals($naechster, $eltern, [System.StringComparison]::Ordinal)) { break }
            $eltern = $naechster
        }
    }
    $erg.Ok = $true
    return $erg
}

function Test-WaechterGeschuetzterOrdner {
    param([Parameter(Mandatory = $true)][string]$Pfad, [switch]$MitEltern)
    return [bool](Get-WaechterOrdnerSchutz -Pfad $Pfad -MitEltern:$MitEltern).Ok
}

function Move-WaechterBeiseite {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Ziel, [switch]$IstOrdner)
    if ($IstOrdner) { [System.IO.Directory]::Move($Pfad, $Ziel) } else { [System.IO.File]::Move($Pfad, $Ziel) }
}

function New-WaechterGeschuetzterOrdner {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    [void][System.IO.Directory]::CreateDirectory($Pfad, (New-WaechterGeschuetzteAcl))
}

function Get-WaechterZufallHex {
    param([int]$Bytes = 8)
    $b = New-Object byte[] $Bytes
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($b) } finally { $rng.Dispose() }
    $sb = New-Object System.Text.StringBuilder ($Bytes * 2)
    foreach ($x in $b) { [void]$sb.Append($x.ToString('x2')) }
    return $sb.ToString()
}

function Test-WaechterGeschuetztOk {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $s = Get-WaechterOrdnerSchutz -Pfad $Pfad
    return [bool]($s.Ok -and $s.Geschuetzt)
}

function Initialize-WaechterAdminDatenOrdner {
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Basis, [Nullable[bool]]$IstAdmin = $null)
    $meldungen = [System.Collections.Generic.List[string]]::new()
    $erg = [pscustomobject]@{ Ok = $false; Pfad = $null; Grund = $null; Meldungen = [string[]]@(); IstErsatz = $false }
    $admin = $false
    if ($null -ne $IstAdmin) { $admin = [bool]$IstAdmin } else { $admin = [bool](Test-WaechterAdmin) }
    if (-not $admin) { $erg.Grund = 'Nur im Admin-Lauf moeglich.'; return $erg }
    $wurzel = $Basis
    if ([string]::IsNullOrWhiteSpace($wurzel)) {
        try { $wurzel = Get-WaechterGemeinsamerOrdner -Art ProgramData } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $wurzel = $null }
    }
    if ([string]::IsNullOrEmpty($wurzel) -or -not $script:WaechterLaufwerkPfadRegex.IsMatch($wurzel) -or (Test-WaechterNetzwerkPfad $wurzel)) {
        $erg.Grund = 'ProgramData-Ordner nicht ermittelbar (nur ein lokaler Laufwerkspfad ist erlaubt).'; return $erg
    }
    $wurzelSchutz = Get-WaechterOrdnerSchutz -Pfad $wurzel -Vorfahr -MitEltern
    if (-not $wurzelSchutz.Ok) { $erg.Grund = ('ProgramData ist nicht geschuetzt: ' + $wurzelSchutz.Grund); return $erg }
    $wurzel = ([string]$wurzelSchutz.Pfad).TrimEnd([char]'\')
    $zeit = { (Get-Date).ToString('yyyyMMddHHmmss', [System.Globalization.CultureInfo]::InvariantCulture) }

    $pfad = $wurzel
    $blockiert = $null
    foreach ($teil in @('ONIDEV', 'Shield')) {
        $pfad = $pfad + '\' + $teil
        $fertig = $false
        for ($runde = 1; $runde -le 3 -and -not $fertig -and $null -eq $blockiert; $runde++) {
            $attr = $null; $attrFehler = $null
            try { $attr = Get-WaechterPfadAttribute -Pfad $pfad } catch { $attrFehler = (Get-WaechterInnererFehler $_.Exception).Message }
            if ($null -ne $attrFehler) { $blockiert = ('{0} (Attribute nicht lesbar: {1})' -f $pfad, $attrFehler); break }
            if ($null -ne $attr) {
                if (Test-WaechterGeschuetztOk -Pfad $pfad) { $fertig = $true; break }
                $schutz = Get-WaechterOrdnerSchutz -Pfad $pfad
                $grund = $schutz.Grund
                if ($schutz.Ok) { $grund = 'Vererbung ist eingeschaltet (ACL nicht geschuetzt).' }
                $istOrdner = ((([int]$attr -band [int][System.IO.FileAttributes]::Directory) -ne 0))
                $verschoben = $null; $letzterFehler = $null
                for ($versuch = 1; $versuch -le 5 -and $null -eq $verschoben; $versuch++) {
                    $beiseite = $pfad + '.unsicher-' + (& $zeit) + '-' + (Get-WaechterZufallHex -Bytes 4)
                    try { Move-WaechterBeiseite -Pfad $pfad -Ziel $beiseite -IstOrdner:$istOrdner; $verschoben = $beiseite }
                    catch { $letzterFehler = (Get-WaechterInnererFehler $_.Exception).Message }
                }
                if ($null -eq $verschoben) {
                    $blockiert = ('{0} ({1}; beiseite legen fehlgeschlagen: {2})' -f $pfad, $grund, $letzterFehler)
                    break
                }
                $meldungen.Add(('Unsicherer Datenordner wurde NICHT uebernommen, sondern beiseite gelegt: {0} -> {1}. Grund: {2}' -f $pfad, $verschoben, $grund))
                continue
            }
            try { New-WaechterGeschuetzterOrdner -Pfad $pfad }
            catch { $meldungen.Add(('Datenordner {0} liess sich nicht anlegen: {1}' -f $pfad, (Get-WaechterInnererFehler $_.Exception).Message)); continue }
            if (Test-WaechterGeschuetztOk -Pfad $pfad) {
                $meldungen.Add(('Datenordner mit geschuetzter ACL angelegt: ' + $pfad))
                $fertig = $true
            }
        }
        if ($null -ne $blockiert) { break }
        if (-not $fertig) { $blockiert = ('{0} (nach 3 Versuchen nicht sicher anlegbar)' -f $pfad); break }
    }
    if ($null -eq $blockiert) {
        $erg.Ok = $true; $erg.Pfad = $pfad; $erg.Meldungen = [string[]]$meldungen.ToArray()
        return $erg
    }

    $ersatz = $null
    $namen = [System.Collections.Generic.List[string]]::new()
    try {
        foreach ($d in [System.IO.Directory]::EnumerateDirectories($wurzel, 'ONIDEV-*')) {
            $n = [System.IO.Path]::GetFileName($d)
            if ($n -cmatch '^ONIDEV-[0-9a-f]{16}\z') { $namen.Add($n) }
        }
    } catch { }
    $namen.Sort([System.StringComparer]::Ordinal)
    foreach ($n in $namen) {
        $kandidat = $wurzel + '\' + $n
        if ((Test-WaechterGeschuetztOk -Pfad $kandidat) -and (Test-WaechterGeschuetztOk -Pfad ($kandidat + '\Shield'))) { $ersatz = $kandidat + '\Shield'; break }
    }
    if ($null -eq $ersatz) {
        for ($versuch = 1; $versuch -le 3 -and $null -eq $ersatz; $versuch++) {
            $eltern = $wurzel + '\ONIDEV-' + (Get-WaechterZufallHex -Bytes 8)
            try {
                if ($null -ne (Get-WaechterPfadAttribute -Pfad $eltern)) { continue }
                New-WaechterGeschuetzterOrdner -Pfad $eltern
                if (-not (Test-WaechterGeschuetztOk -Pfad $eltern)) { continue }
                New-WaechterGeschuetzterOrdner -Pfad ($eltern + '\Shield')
                if (Test-WaechterGeschuetztOk -Pfad ($eltern + '\Shield')) { $ersatz = $eltern + '\Shield' }
            } catch { $meldungen.Add(('Ersatzordner {0} liess sich nicht anlegen: {1}' -f $eltern, (Get-WaechterInnererFehler $_.Exception).Message)) }
        }
    }
    if ($null -eq $ersatz) {
        $erg.Grund = ('Unsicherer Datenordner {0} wurde NICHT uebernommen, und es liess sich kein geschuetzter Ersatzordner anlegen.' -f $blockiert)
        $erg.Meldungen = [string[]]$meldungen.ToArray()
        return $erg
    }
    $meldungen.Add(('Unsicherer Datenordner {0} wurde NICHT uebernommen. Ein Programm ohne Adminrechte blockiert ihn vermutlich (z.B. als Arbeitsordner) - bitte pruefen. Dieser Lauf nutzt den geschuetzten Ersatzordner {1}.' -f $blockiert, $ersatz))
    $erg.Ok = $true; $erg.Pfad = $ersatz; $erg.IstErsatz = $true; $erg.Meldungen = [string[]]$meldungen.ToArray()
    return $erg
}

function Get-WaechterStandardProjektPfade {
    param([AllowNull()][System.Collections.Generic.List[string]]$Hinweise)
    $liste = [System.Collections.Generic.List[string]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $kandidaten = [System.Collections.Generic.List[string]]::new()
    $ohnePruefung = [Environment+SpecialFolderOption]::DoNotVerify
    $hinweis = {
        param([string]$Was, $Fehler)
        if ($null -ne $Hinweise) { $Hinweise.Add('Standard-Projektordner ' + $Was + ' nicht ermittelbar: ' + (Get-WaechterInnererFehler $Fehler.Exception).Message) }
    }
    $profil = ''
    try { $profil = [string][Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, $ohnePruefung) } catch { & $hinweis 'Benutzerprofil' $_ }
    foreach ($z in @(@('Desktop', 'Desktop'), @('Downloads', 'Downloads'), @('MyDocuments', 'Dokumente'))) {
        $o = $null
        try { $o = Get-WaechterBenutzerOrdner -Art $z[0] } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; & $hinweis $z[1] $_; continue }
        if ([string]::IsNullOrWhiteSpace($o) -and [string]::Equals($z[0], 'Downloads', [System.StringComparison]::Ordinal) -and $profil.Length -gt 0) { $o = [System.IO.Path]::Combine($profil, 'Downloads') }
        if ([string]::IsNullOrWhiteSpace($o)) { if ($null -ne $Hinweise) { $Hinweise.Add('Standard-Projektordner ' + $z[1] + ' nicht ermittelbar: kein Eintrag in den Shell-Ordnern') }; continue }
        $kandidaten.Add($o)
    }
    if ($profil.Length -gt 0) { $kandidaten.Add([System.IO.Path]::Combine($profil, 'source\repos')) }
    foreach ($k in $kandidaten) {
        if ([string]::IsNullOrWhiteSpace($k) -or (Test-WaechterNetzwerkPfad $k)) { continue }
        $n = ConvertTo-WaechterNormPfad $k
        if ($n -and [System.IO.Directory]::Exists($n) -and $gesehen.Add($n)) { $liste.Add($n) }
    }
    return [string[]]$liste.ToArray()
}

function Split-WaechterListe {
    param([AllowNull()][string[]]$Werte)
    $liste = [System.Collections.Generic.List[string]]::new()
    if ($null -eq $Werte) { return [string[]]@() }
    foreach ($w in $Werte) {
        if ($null -eq $w) { continue }
        foreach ($teil in ([string]$w).Split('|')) {
            $t = $teil.Trim($script:WaechterAsciiLeerraum).Trim([char]34).Trim($script:WaechterAsciiLeerraum)
            if ($t.Length -gt 0) { $liste.Add($t) }
        }
    }
    return [string[]]$liste.ToArray()
}

function Get-WaechterWindowsVersion {
    try {
        $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion')
        try {
            return ('{0} {1} (Build {2}.{3})' -f $k.GetValue('ProductName'), $k.GetValue('DisplayVersion'), $k.GetValue('CurrentBuild'), $k.GetValue('UBR'))
        } finally { $k.Close() }
    } catch { return [string][Environment]::OSVersion.VersionString }
}

function New-WaechterKontext {
    [CmdletBinding()]
    param(
        [string]$Modus = 'Scan',
        [int]$Tage = 30,
        [string[]]$ProjektPfade,
        [switch]$Schnell,
        [string]$DatenOrdner,
        [ValidateSet('Konsole', 'JsonStream')][string]$Ausgabe = 'Konsole',
        [switch]$KeineFragen,
        [switch]$Bestaetigt,
        [string[]]$Ausschluesse,
        [string[]]$BibliotheksWurzeln,
        [switch]$MitDefender,
        [switch]$OhneStandardProjekte
    )
    if ([string]::IsNullOrWhiteSpace($DatenOrdner)) { $DatenOrdner = $script:WaechterBasis }
    $modusKanonisch = Get-WaechterKanonischerWert -Wert $Modus -Erlaubt $script:WaechterModi
    if ($null -ne $modusKanonisch) { $Modus = $modusKanonisch }
    [void](Set-WaechterAusschluesse -Pfade $Ausschluesse)
    Set-WaechterDatenOrdner -Pfad $DatenOrdner
    Set-WaechterAusgabe -Ausgabe $Ausgabe
    $script:WaechterIdMaterial.Clear()
    $script:WaechterGesendeteFundIds.Clear()
    Clear-WaechterNetzwerkCache
    $script:WaechterSystemUmgebung = $null
    $script:WaechterBenutzerUmgebung = $null
    $hinweise = [System.Collections.Generic.List[string]]::new()
    $start = Get-Date
    $netzwerk = [System.Collections.Generic.List[string]]::new()
    $netzGesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $explizit = $false
    $pfade = [System.Collections.Generic.List[string]]::new()
    $pfadGesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($p in (Split-WaechterListe $ProjektPfade)) {
        $explizit = $true
        $n = ConvertTo-WaechterNormPfad $p
        if (-not $n) { continue }
        if (Test-WaechterNetzwerkPfad $n) { if ($netzGesehen.Add($n)) { $netzwerk.Add($n) }; continue }
        if ($pfadGesehen.Add($n)) { $pfade.Add($n) }
    }
    if (-not $explizit -and -not $OhneStandardProjekte -and -not [string]::Equals($Modus, 'KomplettScan', [System.StringComparison]::Ordinal)) {
        foreach ($p in (Get-WaechterStandardProjektPfade -Hinweise $hinweise)) { if ($pfadGesehen.Add($p)) { $pfade.Add($p) } }
    }
    $bibliotheken = [System.Collections.Generic.List[string]]::new()
    $bibGesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($p in (Split-WaechterListe $BibliotheksWurzeln)) {
        $n = ConvertTo-WaechterNormPfad $p
        if (-not $n) { continue }
        if (Test-WaechterNetzwerkPfad $n) { if ($netzGesehen.Add($n)) { $netzwerk.Add($n) }; continue }
        if ($bibGesehen.Add($n)) { $bibliotheken.Add($n) }
    }
    $zeitlimit = 0
    if ([string]::Equals($Modus, 'Scan', [System.StringComparison]::Ordinal)) { if ($Schnell) { $zeitlimit = 90 } else { $zeitlimit = 240 } }
    $maxBytes = $script:WaechterMaxTextDateiBytes
    if ($Schnell) { $maxBytes = 1MB }
    $fragen = (-not $KeineFragen) -and ($Ausgabe -ne 'JsonStream')
    if ($fragen) { try { if ([Console]::IsInputRedirected) { $fragen = $false } } catch { } }
    $rechner = $null; $konto = $null; $profil = $null
    try { $rechner = [Environment]::MachineName } catch { $hinweise.Add('Rechnername nicht ermittelbar: ' + (Get-WaechterInnererFehler $_.Exception).Message) }
    try { $konto = [Environment]::UserName } catch { $hinweise.Add('Benutzername nicht ermittelbar: ' + (Get-WaechterInnererFehler $_.Exception).Message) }
    try { $profil = [Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, [Environment+SpecialFolderOption]::DoNotVerify) } catch { $hinweise.Add('Benutzerprofil nicht ermittelbar: ' + (Get-WaechterInnererFehler $_.Exception).Message) }
    $kontext = [pscustomobject]@{
        PSTypeName          = 'Waechter.Kontext'
        Version             = $script:WaechterVersion
        Modus               = $Modus
        Ausgabe             = $Ausgabe
        IstAdmin            = [bool](Test-WaechterAdmin)
        Tage                = $Tage
        Stichtag            = $start.AddDays(-1 * $Tage)
        Schnell             = [bool]$Schnell
        ProjektPfade        = [string[]]$pfade.ToArray()
        ProjektPfadeExplizit = $explizit
        ProjektZeitlimitSek = $zeitlimit
        BibliotheksWurzeln  = [string[]]$bibliotheken.ToArray()
        NetzwerkPfade       = [string[]]$netzwerk.ToArray()
        MitDefender         = [bool]$MitDefender
        MaxTextDateiBytes   = $maxBytes
        Basisordner         = $script:WaechterBasis
        DatenOrdner         = $script:WaechterDatenOrdner
        BerichtOrdner       = (Get-WaechterPfad -Art Berichte)
        QuarantaeneOrdner   = (Get-WaechterPfad -Art Quarantaene)
        Ausschlusspfade     = [string[]]$script:WaechterAusschluesse
        Startzeit           = $start
        Computername        = $rechner
        Benutzername        = $konto
        Benutzerprofil      = $profil
        Windows             = (Get-WaechterWindowsVersion)
        Fragen              = [bool]$fragen
        Bestaetigt          = [bool]$Bestaetigt
        Cache               = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
        Hinweise            = [string[]]$hinweise.ToArray()
    }
    $script:WaechterAktiverKontext = $kontext
    return $kontext
}

function Get-WaechterSchwereRang {
    param([AllowNull()][string]$Schwere)
    if ($null -ne $Schwere -and $script:WaechterSchwereRang.ContainsKey($Schwere)) { return [int]$script:WaechterSchwereRang[$Schwere] }
    return -1
}

function Get-WaechterSchwereAusRang {
    param([int]$Rang)
    $r = [Math]::Max(0, [Math]::Min(4, $Rang))
    return $script:WaechterSchwereNamen[$r]
}

function Get-WaechterMaxSchwere {
    param([string[]]$Schwere)
    $max = 0
    foreach ($s in $Schwere) { $r = Get-WaechterSchwereRang $s; if ($r -gt $max) { $max = $r } }
    return (Get-WaechterSchwereAusRang $max)
}

function Step-WaechterSchwere {
    param([Parameter(Mandatory = $true)][string]$Schwere, [int]$Stufen = -1, [string]$Minimum = 'Info', [string]$Maximum = 'Kritisch')
    $r = (Get-WaechterSchwereRang $Schwere) + $Stufen
    $r = [Math]::Max((Get-WaechterSchwereRang $Minimum), [Math]::Min((Get-WaechterSchwereRang $Maximum), $r))
    return (Get-WaechterSchwereAusRang $r)
}

function Get-WaechterSchwereAusPunkten {
    param([int]$Punkte)
    if ($Punkte -ge 80) { return 'Kritisch' }
    if ($Punkte -ge 50) { return 'Hoch' }
    if ($Punkte -ge 25) { return 'Mittel' }
    if ($Punkte -ge 10) { return 'Niedrig' }
    return 'Info'
}

function New-WaechterAktion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('Keine', 'RegistryWert', 'RegistrySchluessel', 'Datei', 'GeplanteAufgabe', 'Dienst', 'DateiBereinigen')]
        [string]$Typ,
        [string]$Schluessel,
        [AllowEmptyString()][string]$Name,
        [string]$Pfad,
        [ValidateSet('XmlElement', 'JsonSchluessel', 'Zeilen')][string]$Methode,
        [hashtable]$Details,
        [AllowNull()][object]$Sollwert,
        [ValidateSet('String', 'ExpandString', 'DWord', 'QWord', 'MultiString')][string]$SollwertArt = 'String'
    )
    $kanon = Get-WaechterKanonischerWert -Wert $Typ -Erlaubt $script:WaechterAktionTypen
    if ($null -eq $kanon) { throw ('Ungueltige Aktion: unbekannter Typ "' + (ConvertTo-WaechterAnzeigeText $Typ) + '"') }
    $Typ = $kanon
    if ($PSBoundParameters.ContainsKey('Methode')) {
        $kanon = Get-WaechterKanonischerWert -Wert $Methode -Erlaubt $script:WaechterBereinigenMethoden
        if ($null -eq $kanon) { throw ('Ungueltige Aktion: unbekannte Methode "' + (ConvertTo-WaechterAnzeigeText $Methode) + '"') }
        $Methode = $kanon
    }
    $kanon = Get-WaechterKanonischerWert -Wert $SollwertArt -Erlaubt @('String', 'ExpandString', 'DWord', 'QWord', 'MultiString')
    if ($null -eq $kanon) { throw ('Ungueltige Aktion: unbekannte SollwertArt "' + (ConvertTo-WaechterAnzeigeText $SollwertArt) + '"') }
    $SollwertArt = $kanon
    $a = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    $a['Typ'] = $Typ
    switch -CaseSensitive ($Typ) {
        'RegistryWert'       { $a.Schluessel = $Schluessel; $a.Name = $Name; if ($PSBoundParameters.ContainsKey('Sollwert')) { $a.Sollwert = $Sollwert; $a.SollwertArt = $SollwertArt } }
        'RegistrySchluessel' { $a.Schluessel = $Schluessel }
        'Datei'              { $a.Pfad = $Pfad }
        'GeplanteAufgabe'    { $a.Pfad = $Pfad; $a.Name = $Name }
        'Dienst'             { $a.Name = $Name }
        'DateiBereinigen'    { $a.Pfad = $Pfad; $a.Methode = $Methode; $a.Details = $Details }
    }
    $fehler = Test-WaechterAktion -Aktion $a
    if ($fehler) { throw ('Ungueltige Aktion: ' + $fehler) }
    return $a
}

function Get-WaechterMehrdeutigerSchluessel {
    param([AllowNull()][object]$Tabelle)
    if (-not ($Tabelle -is [System.Collections.IDictionary])) { return $null }
    $schluessel = [System.Collections.Generic.List[string]]::new()
    foreach ($k in $Tabelle.Keys) { $schluessel.Add([string]$k) }
    foreach ($k in $schluessel) { if ((Get-WaechterUnsichtbarTreffer -Text $k -Max 1).Count -gt 0) { return $k } }
    for ($i = 0; $i -lt $schluessel.Count; $i++) {
        for ($j = $i + 1; $j -lt $schluessel.Count; $j++) {
            if ([string]::Compare($schluessel[$i], $schluessel[$j], [System.StringComparison]::CurrentCultureIgnoreCase) -eq 0 -or
                [string]::Compare($schluessel[$i], $schluessel[$j], [System.StringComparison]::InvariantCultureIgnoreCase) -eq 0) { return $schluessel[$j] }
        }
    }
    return $null
}

function Test-WaechterAktion {
    param([AllowNull()][object]$Aktion)
    if ($null -eq $Aktion) { return 'Aktion fehlt' }
    $a = ConvertTo-WaechterHashtable $Aktion
    if (-not ($a -is [hashtable])) { return 'Aktion ist keine Hashtable' }
    $mehrdeutig = Get-WaechterMehrdeutigerSchluessel $a
    if ($null -ne $mehrdeutig) { return ('Aktion: mehrdeutiger Schluessel "' + (ConvertTo-WaechterAnzeigeText $mehrdeutig) + '"') }
    foreach ($feld in $script:WaechterAktionTextFelder) {
        if ($a.ContainsKey($feld) -and $null -ne $a[$feld] -and -not ($a[$feld] -is [string])) { return ('Aktion: ' + $feld + ' muss Text sein') }
    }
    $typ = Get-WaechterKanonischerWert -Wert ([string]$a['Typ']) -Erlaubt $script:WaechterAktionTypen
    if ($null -eq $typ) { return ('Unbekannter Aktion-Typ: ' + (ConvertTo-WaechterAnzeigeText ([string]$a['Typ']))) }
    $leer = { param($v) return ($null -eq $v -or [string]::IsNullOrWhiteSpace([string]$v)) }
    switch -CaseSensitive ($typ) {
        'RegistryWert' {
            if (& $leer $a['Schluessel']) { return 'RegistryWert: Schluessel fehlt' }
            if (-not $a.ContainsKey('Name') -or $null -eq $a['Name']) { return 'RegistryWert: Name fehlt (leerer String = Standardwert)' }
            if (-not (Test-WaechterAktionRegPfad $a['Schluessel'])) { return 'RegistryWert: Schluessel muss mit HKCU:\, HKLM:\, HKU:\ oder HKCR:\ beginnen' }
            if ($a.ContainsKey('SollwertArt') -and $null -ne $a['SollwertArt'] -and
                $null -eq (Get-WaechterKanonischerWert -Wert ([string]$a['SollwertArt']) -Erlaubt $script:WaechterAktionSollwertArten)) {
                return ('RegistryWert: unbekannte SollwertArt "' + (ConvertTo-WaechterAnzeigeText ([string]$a['SollwertArt'])) + '"')
            }
        }
        'RegistrySchluessel' {
            if (& $leer $a['Schluessel']) { return 'RegistrySchluessel: Schluessel fehlt' }
            if (-not (Test-WaechterAktionRegPfad $a['Schluessel'])) { return 'RegistrySchluessel: Schluessel muss mit HKCU:\, HKLM:\, HKU:\ oder HKCR:\ beginnen' }
        }
        'Datei' { if (& $leer $a['Pfad']) { return 'Datei: Pfad fehlt' } }
        'GeplanteAufgabe' {
            if (& $leer $a['Pfad']) { return 'GeplanteAufgabe: Pfad (Aufgabenordner, z.B. "\" oder "\Microsoft\Windows\X\") fehlt' }
            if (& $leer $a['Name']) { return 'GeplanteAufgabe: Name fehlt' }
            $tp = [string]$a['Pfad']
            if (-not ($tp.StartsWith('\', [System.StringComparison]::Ordinal) -and $tp.EndsWith('\', [System.StringComparison]::Ordinal))) { return 'GeplanteAufgabe: Pfad muss mit "\" beginnen und enden' }
        }
        'Dienst' { if (& $leer $a['Name']) { return 'Dienst: Name fehlt' } }
        'DateiBereinigen' {
            if (& $leer $a['Pfad']) { return 'DateiBereinigen: Pfad fehlt' }
            $m = Get-WaechterKanonischerWert -Wert ([string]$a['Methode']) -Erlaubt $script:WaechterBereinigenMethoden
            if ($null -eq $m) { return 'DateiBereinigen: Methode muss XmlElement, JsonSchluessel oder Zeilen sein' }
            $d = $a['Details']
            if (-not ($d -is [hashtable])) { return 'DateiBereinigen: Details (Hashtable) fehlt' }
            $mehrdeutig = Get-WaechterMehrdeutigerSchluessel $d
            if ($null -ne $mehrdeutig) { return ('DateiBereinigen: mehrdeutiger Schluessel in Details "' + (ConvertTo-WaechterAnzeigeText $mehrdeutig) + '"') }
            if (& $leer $d['DateiHash']) { return 'DateiBereinigen: Details.DateiHash (SHA256 beim Scan) fehlt' }
            if ($null -eq $d['Zeile']) { return 'DateiBereinigen: Details.Zeile fehlt' }
            if ($null -eq $d['Ausschnitt']) { return 'DateiBereinigen: Details.Ausschnitt fehlt' }
            if ([string]::Equals($m, 'XmlElement', [System.StringComparison]::Ordinal) -and (& $leer $d['XPath'])) { return 'DateiBereinigen/XmlElement: Details.XPath fehlt' }
            if ([string]::Equals($m, 'JsonSchluessel', [System.StringComparison]::Ordinal) -and (& $leer $d['JsonPfad'])) { return 'DateiBereinigen/JsonSchluessel: Details.JsonPfad fehlt' }
            if ([string]::Equals($m, 'Zeilen', [System.StringComparison]::Ordinal) -and ($null -eq $d['Zeilen'] -or @($d['Zeilen']).Count -eq 0)) { return 'DateiBereinigen/Zeilen: Details.Zeilen (int[]) fehlt' }
        }
    }
    return $null
}

function ConvertTo-WaechterAktionKanonisch {
    param([AllowNull()][object]$Aktion)
    if ($null -ne (Test-WaechterAktion -Aktion $Aktion)) { return $null }
    $a = ConvertTo-WaechterHashtable $Aktion
    $typ = Get-WaechterKanonischerWert -Wert ([string]$a['Typ']) -Erlaubt $script:WaechterAktionTypen
    $a.Remove('Typ'); $a['Typ'] = $typ
    if ($a.ContainsKey('Methode') -and $null -ne $a['Methode']) {
        $m = Get-WaechterKanonischerWert -Wert ([string]$a['Methode']) -Erlaubt $script:WaechterBereinigenMethoden
        if ($null -ne $m) { $a.Remove('Methode'); $a['Methode'] = $m }
    }
    return $a
}

function Test-WaechterRegPfadFormat {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    return ($Pfad -cmatch '^[Hh][Kk](?:[Cc][Uu]|[Ll][Mm]|[Uu]|[Cc][Rr]):\\')
}

function ConvertTo-WaechterHashtable {
    param([AllowNull()][object]$Objekt)
    if ($null -eq $Objekt) { return $null }
    if ($Objekt -is [hashtable]) {
        $h = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($k in $Objekt.Keys) { $h[$k] = ConvertTo-WaechterHashtable $Objekt[$k] }
        return $h
    }
    if ($Objekt -is [System.Collections.IDictionary]) {
        $h = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($k in $Objekt.Keys) { $h[[string]$k] = ConvertTo-WaechterHashtable $Objekt[$k] }
        return $h
    }
    if ($Objekt -is [string] -or $Objekt -is [ValueType]) { return $Objekt }
    if ($Objekt -is [System.Collections.IEnumerable]) {
        $liste = [System.Collections.Generic.List[object]]::new()
        foreach ($e in $Objekt) { $liste.Add((ConvertTo-WaechterHashtable $e)) }
        return , ($liste.ToArray())
    }
    if ($Objekt -is [System.Management.Automation.PSCustomObject]) {
        $h = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($p in $Objekt.PSObject.Properties) { $h[$p.Name] = ConvertTo-WaechterHashtable $p.Value }
        return $h
    }
    return $Objekt
}

$script:WaechterWlGefahr = ConvertFrom-WaechterPlatzhalter '(?:https?|ftp)://|{{B64Text|k}}|\s[-/]e(?:c|nc|ncodedcommand)?\s+[a-z0-9+/=]{16,}|{{DlText|k}}|{{DlDatei|k}}|{{DlDaten|k}}|net\.{{WebKl|k}}|{{WebAnf|k}}|{{RestAnf|k}}|\b{{WebAnfKurz}}\b|\b{{RestAnfKurz}}\b|{{BitsPs|k}}|{{BitsCmd}}|{{ZertWerkz}}|{{HtmlHost}}|{{DllReg}}|{{DllStart}}|{{SpeicherRes|k}}|{{ThreadNeu|k}}|-{{Xor}}|\b{{TextAusfKurz}}\b|{{TextAusfLang|k}}|{{FernBefehl|k}}|{{ProzStart|k}}|\bsaps\b|\s[-/]w[a-z]*\s+["'']?(?:h|1\b)|\bcmd(?:\.exe)?"?\s+(?:/[a-z]\s+)*/[ck]\b|{{SkriptW}}|{{SkriptC}}|\\appdata\\|\\temp\\|\\users\\public\\|(?:^|[\s"''=(])\\\\[a-z0-9.]'
$script:WaechterWlVerkettung = New-WaechterRegex -Muster '[;&|#`<>\r\n\x00^]|\brem\b'

$script:WaechterWlPlatzhalter = @{
    PS       = (ConvertFrom-WaechterPlatzhalter '(?:"?[a-z]:\\Windows\\(?:System32|SysWOW64|Sysnative)\\Windows{{PS}}\\v1\.0\\{{PS|k}}\.exe"?|{{PS|k}}(?:\.exe)?)')
    PSOPT    = (ConvertFrom-WaechterPlatzhalter '(?: +-(?:{{OhneProf}}|NonInteractive|NoLogo|{{FensterStil}} +{{FensterVersteckt}}|{{RichtlinieAusf}} +(?:{{RichtlinieUmg}}|RemoteSigned|Unrestricted)))*')
    CMD      = '"?(?:[a-z]:\\Windows|%windir%|%SystemRoot%)\\(?:System32|SysWOW64)\\cmd\.exe"?'
    PF       = '[a-z]:\\Program Files(?: \(x86\))?'
    SYS32    = '(?:[a-z]:\\Windows|%windir%|%SystemRoot%)\\(?:System32|SysWOW64)'
    VER      = '[0-9]{1,6}(?:\.[0-9]{1,6}){1,3}'
    NAME     = '[a-z0-9][a-z0-9 ]{0,40}'
    SCHALTER = '(?: +--[a-z0-9][a-z0-9-]{0,60}(?:=[a-z0-9._-]{1,60})?)*'
    AUSGABE  = '[a-z]:\\[^"<>|&;%^`\r\n]{1,400}\.output'
    PSARGS   = '(?: +(?:"[^"\r\n&;<>^`]*"|[^\s"&|;<>^`]+))*'
}

$script:WaechterWlRunOnceOrt = '(?:HKCU:?|HKEY_CURRENT_USER|HKLM:?|HKEY_LOCAL_MACHINE)\\Software\\(?:WOW6432Node\\)?Microsoft\\Windows\\CurrentVersion\\RunOnce'
$script:WaechterClaudeAppOrt = '[a-z]:\\Program Files\\WindowsApps\\Claude_[0-9.]+_(?:x64|arm64|x86|neutral)__[a-z0-9]+\\app\\claude\.exe|[a-z]:\\Users\\[^\\]+\\AppData\\Roaming\\Claude\\claude-code\\[0-9.]+\\[0-9a-f]+\\claude\.exe|[a-z]:\\Users\\[^\\]+\\AppData\\Local\\AnthropicClaude\\app-[0-9.]+\\claude\.exe|[a-z]:\\Users\\[^\\]+\\\.local\\bin\\claude\.exe'
$script:WaechterClaudeAppOrtRegex = New-WaechterRegex -Muster ('^(?:' + $script:WaechterClaudeAppOrt + ')\z')
$script:WaechterClaudeSigniererRegex = New-WaechterRegex -Muster '^Anthropic, PBC\z'
$script:WaechterWlProzessWarnsignale = 'eltern-office-browser|getarnte-endung|dll-im-benutzerpfad|skript-im-benutzerpfad|namensimitation|tippfehler-name|miner-name|datei-fehlt|unsigniert-benutzerpfad|lauscht-alle-schnittstellen|miner-port|tor-port|defender-name'
$script:WaechterWlElectronMissbrauch = ConvertFrom-WaechterPlatzhalter '--(?:inspect(?:-brk|-port|-publish-uid)?|remote-debugging-(?:port|pipe|address)|js-flags|renderer-cmd-prefix|gpu-launcher|utility-cmd-prefix|browser-{{UnterProz}}-path|load-extension|ppapi-plugin-launcher|plugin-launcher)\b|ELECTRON_RUN_AS_NODE|NODE_OPTIONS'

$script:WaechterWlClaudeSkript = ConvertFrom-WaechterPlatzhalter '-{{OhneProf}} -NonInteractive -{{RichtlinieAusf}} {{RichtlinieUmg}} -Command "$__claudeCodeScript = $env:CLAUDE_CODE_SHELL_LAUNCHER_SCRIPT; $env:CLAUDE_CODE_SHELL_LAUNCHER_SCRIPT = $null; {{TextAusfLang}} -Command $__claudeCodeScript"'
$script:WaechterWlClaudeTerminal = ConvertFrom-WaechterPlatzhalter -Text @'
{PS} -{{OhneProf}} -NoExit -Command "try { if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') { throw 'ConstrainedLanguage' }; . ([{{Skriptblock}}]::Create([System.IO.File]::ReadAllText($env:CLAUDE_DESKTOP_TERMINAL_HOOKS))) } catch { if ($_.FullyQualifiedErrorId -ne 'ConstrainedLanguage') { Write-Warning ('Claude terminal integration did not load: ' + $_) }; if ($env:CLAUDE_DESKTOP_TERMINAL_NONCE_FILE) { Clear-Content -LiteralPath $env:CLAUDE_DESKTOP_TERMINAL_NONCE_FILE -ErrorAction Ignore }; $env:CLAUDE_DESKTOP_TERMINAL_NONCE_FILE = $null; $env:CLAUDE_DESKTOP_TERMINAL_HOOKS = $null; foreach ($__p in $PROFILE.AllUsersAllHosts, $PROFILE.AllUsersCurrentHost, $PROFILE.CurrentUserAllHosts, $PROFILE.CurrentUserCurrentHost) { if (Test-Path -LiteralPath $__p -PathType Leaf) { try { . $__p } catch { Write-Error -ErrorRecord $_ -ErrorAction Continue } } }; Remove-Variable __p -ErrorAction SilentlyContinue }"
'@

$script:WaechterWhitelist = @(
    @{ Id = 'npp-shell'; MaxSchwere = 'Info'; Module = @('Persistenz', 'System')
       Grund = 'Notepad++ registriert einmalig seine Kontextmenue-Erweiterung (NppShell.msix). Bekannt und harmlos.'
       OrtMuster = $script:WaechterWlRunOnceOrt; NameMuster = 'RegisterNppShell'
       WertVorlagen = @(
           '{PS}{PSOPT} -Command "Add-AppxPackage -Path ''{PF}\Notepad++\contextMenu\NppShell.msix'' -ExternalLocation ''{PF}\Notepad++\contextMenu\''"'
           '{PS}{PSOPT} -Command "$p = (Get-ItemProperty -LiteralPath ''HKLM:\SOFTWARE\Notepad++'' -Name ContextMenuFolder).ContextMenuFolder.TrimEnd(''\''); Add-AppxPackage -Path (Join-Path $p ''NppShell.msix'') -ExternalLocation $p; Remove-ItemProperty -LiteralPath ''HKLM:\SOFTWARE\Notepad++'' -Name ContextMenuFolder -ErrorAction SilentlyContinue"'
       ) }
    @{ Id = 'msedge-cleanup'; MaxSchwere = 'Info'; Module = @('Persistenz')
       Grund = 'Microsoft Edge / WebView2 / Copilot raeumt beim naechsten Anmelden alte Versionen auf.'
       OrtMuster = $script:WaechterWlRunOnceOrt; NameMuster = 'msedge_cleanup_\{[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\}'
       WertVorlagen = @('"{PF}\Microsoft\{NAME}\Application\{VER}\Installer\setup.exe"{SCHALTER} --delete-old-versions{SCHALTER}') }
    @{ Id = 'nettrace-gathernetworkinfo'; MaxSchwere = 'Info'; Module = @('Persistenz')
       Grund = 'Windows-eigene Aufgabe zur Netzwerkdiagnose (gatherNetworkInfo.vbs).'
       OrtMuster = '\\Microsoft\\Windows\\NetTrace\\GatherNetworkInfo'; NameMuster = 'GatherNetworkInfo'
       WertVorlagen = @('{SYS32}\gatherNetworkInfo.vbs') }
    @{ Id = 'wmi-scm-eventlog-filter'; MaxSchwere = 'Info'; Module = @('Persistenz'); Kategorien = 'WMI-Abonnement'
       Grund = 'Standard-WMI-Ereignisfilter von Windows (SCM Event Log).'
       OrtMuster = 'WMI:root\\subscription\\__EventFilter\\SCM Event Log Filter'; NameMuster = 'SCM Event Log Filter'
       WertVorlagen = @('select * from MSFT_SCMEventLogEvent') }
    @{ Id = 'wmi-scm-eventlog-consumer'; MaxSchwere = 'Info'; Module = @('Persistenz'); Kategorien = 'WMI-Abonnement'
       Grund = 'Standard-WMI-Ereignisempfaenger von Windows (schreibt nur ins Ereignisprotokoll, startet nichts).'
       OrtMuster = 'WMI:root\\subscription\\NTEventLogEventConsumer\\SCM Event Log Consumer'; NameMuster = 'SCM Event Log Consumer'
       AusserWenn = $script:WaechterWlGefahr }
    @{ Id = 'wmi-scm-eventlog-binding'; MaxSchwere = 'Info'; Module = @('Persistenz'); Kategorien = 'WMI-Abonnement'
       Grund = 'Standard-Verknuepfung von Windows zwischen SCM-Ereignisfilter und Ereignisprotokoll-Empfaenger.'
       OrtMuster = 'WMI:root\\subscription\\__FilterToConsumerBinding\\SCM Event Log Consumer'; NameMuster = 'SCM Event Log Consumer'
       WertVorlagen = @('__EventFilter.Name="SCM Event Log Filter" -> NTEventLogEventConsumer.Name="SCM Event Log Consumer"') }
    @{ Id = 'acpimof'; MaxSchwere = 'Info'; Module = @('System', 'Persistenz')
       Grund = 'ACPI-WMI-Treiberbaustein des Mainboard-Herstellers (MSI), gueltig signiert.'
       OrtMuster = '[a-z]:\\Windows\\(?:System32\\|SysWOW64\\)?acpimof\.dll'
       Signierer = 'MICRO-STAR INTERNATIONAL CO\., LTD\.|Microsoft Windows|Microsoft Windows Hardware Compatibility Publisher|Microsoft Corporation' }
    @{ Id = 'claude-app'; MaxSchwere = 'Info'; Module = @('System', 'Persistenz')
       Grund = 'Claude-Anwendung von Anthropic (gueltig signiert, bekannter Installationsort).'
       OrtMuster = $script:WaechterClaudeAppOrt; Signierer = 'Anthropic, PBC'
       AusserWenn = $script:WaechterWlElectronMissbrauch; AusserIndikatoren = $script:WaechterWlProzessWarnsignale }
    @{ Id = 'claude-shell'; MaxSchwere = 'Info'; Module = @('System'); Kategorien = 'Prozess'
       Grund = 'Hilfs-Shell der Claude-Anwendung (Terminal/Code-Werkzeug), gestartet von der echten, signierten claude.exe.'
       OrtMuster = '[a-z]:\\Windows\\(?:System32|SysWOW64)\\(?:WindowsPowerShell\\v1\.0\\powershell|cmd)\.exe'
       WertVorlagen = @(
           ('{PS} ' + $script:WaechterWlClaudeSkript)
           ('{CMD} /d /s /c ""{SYS32}\chcp.com" 65001 >nul & "{SYS32}\WindowsPowerShell\v1.0\powershell.exe" ' + $script:WaechterWlClaudeSkript + ' > "{AUSGABE}" 2>&1"')
           ('{CMD} /d /s /c ""{SYS32}\chcp.com" 65001 >nul & "{SYS32}\WindowsPowerShell\v1.0\powershell.exe" ' + $script:WaechterWlClaudeSkript + '"')
           $script:WaechterWlClaudeTerminal
       )
       Vorfahr = 'claude'; AusserIndikatoren = $script:WaechterWlProzessWarnsignale }
)

function Get-WaechterWhitelist {
    $p = $script:WaechterWlPlatzhalter
    $basisMuster = [regex]::Escape($script:WaechterBasis)
    $selbst = @(
        @{ Id = 'waechter-selbst'; MaxSchwere = 'Info'; Grund = 'Bestandteil dieser Scan-Engine (ONIDEV Shield / Waechter).'
           OrtListe = [string[]]@($script:WaechterEigeneDateienSet) }
        @{ Id = 'waechter-selbst-aufruf'; MaxSchwere = 'Info'; Grund = 'Aufruf dieser Scan-Engine (ONIDEV Shield / Waechter).'
           WertMuster = ($p.PS + $p.PSOPT + ' +-File +(?:"' + $basisMuster + '\\Waechter\.ps1"|' + $basisMuster + '\\Waechter\.ps1)' + $p.PSARGS)
           OhneVerkettungsPruefung = $true; OhneAusserWenn = $true }
    )
    return @($script:WaechterWhitelist + $selbst)
}

function ConvertTo-WaechterWlVorlage {
    param([Parameter(Mandatory = $true)][string]$Vorlage)
    $sb = New-Object System.Text.StringBuilder
    foreach ($teil in [regex]::Split($Vorlage, '(\{[A-Z0-9]+\})')) {
        if ($teil.Length -eq 0) { continue }
        $m = [regex]::Match($teil, '^\{([A-Z0-9]+)\}\z')
        if ($m.Success -and $script:WaechterWlPlatzhalter.ContainsKey($m.Groups[1].Value)) {
            [void]$sb.Append($script:WaechterWlPlatzhalter[$m.Groups[1].Value])
        } else {
            [void]$sb.Append(([regex]::Escape($teil)).Replace('\ ', ' +'))
        }
    }
    return ('^(?:' + $sb.ToString() + ')\z')
}

function Get-WaechterWhitelistKompiliert {
    if ($null -ne $script:WaechterWlCache) { return , $script:WaechterWlCache }
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($r in (Get-WaechterWhitelist)) {
        $k = @{ Regel = $r; Module = $r.Module; Vorfahr = [string]$r.Vorfahr; Kategorien = $null; Ort = $null; OrtMenge = $null
                Name = $null; Werte = ([System.Collections.Generic.List[regex]]::new()); Verkettung = $false
                AusserWenn = $null; AusserIndikatoren = $null; Signierer = $null; Daten = @{} }
        if ($r.Kategorien) { $k.Kategorien = New-WaechterRegex -Muster ('^(?:' + $r.Kategorien + ')\z') }
        if ($r.OrtMuster) { $k.Ort = New-WaechterRegex -Muster ('^(?:' + $r.OrtMuster + ')\z') }
        if ($r.ContainsKey('OrtListe')) {
            $k.OrtMenge = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
            foreach ($o in @($r.OrtListe)) { if ($o) { [void]$k.OrtMenge.Add([string]$o) } }
        }
        if ($r.NameMuster) { $k.Name = New-WaechterRegex -Muster ('^(?:' + $r.NameMuster + ')\z') }
        foreach ($v in @($r.WertVorlagen)) { if ($v) { $k.Werte.Add((New-WaechterRegex -Muster (ConvertTo-WaechterWlVorlage -Vorlage $v))) } }
        if ($r.WertMuster) {
            $k.Werte.Add((New-WaechterRegex -Muster ('^(?:' + $r.WertMuster + ')\z')))
            $k.Verkettung = (-not $r.OhneVerkettungsPruefung)
        }
        $ausser = $r.AusserWenn
        if (-not $ausser -and $r.WertMuster -and -not $r.OhneAusserWenn) { $ausser = $script:WaechterWlGefahr }
        if ($ausser) { $k.AusserWenn = New-WaechterRegex -Muster $ausser }
        if ($r.AusserIndikatoren) { $k.AusserIndikatoren = New-WaechterRegex -Muster ('^(?:' + $r.AusserIndikatoren + ')\z') }
        if ($r.Signierer) { $k.Signierer = New-WaechterRegex -Muster ('^(?:' + $r.Signierer + ')\z') }
        if ($r.DatenMuster) { foreach ($feld in @($r.DatenMuster.Keys)) { $k.Daten[$feld] = New-WaechterRegex -Muster ('^(?:' + $r.DatenMuster[$feld] + ')\z') } }
        $liste.Add($k)
    }
    $script:WaechterWlCache = $liste.ToArray()
    return , $script:WaechterWlCache
}

function Test-WaechterWhitelist {
    [CmdletBinding()]
    param(
        [string]$Modul, [string]$Kategorie, [AllowNull()][string]$Ort, [AllowNull()][string]$Name,
        [AllowNull()][string]$Wert, [AllowNull()][hashtable]$Daten, [AllowNull()][string[]]$Indikatoren
    )
    $o = ([string]$Ort).Trim($script:WaechterAsciiLeerraum)
    $n = [string]$Name
    $w = ([string]$Wert).Trim([char[]]@([char]' ', [char]"`t"))
    $oNorm = $null
    foreach ($k in (Get-WaechterWhitelistKompiliert)) {
        if ($k.Module -and $Modul -and ($k.Module -notcontains $Modul)) { continue }
        if ($null -ne $k.Kategorien -and -not $k.Kategorien.IsMatch([string]$Kategorie)) { continue }
        if ($null -ne $k.Ort -and -not $k.Ort.IsMatch($o)) { continue }
        if ($null -ne $k.OrtMenge) {
            if ($null -eq $oNorm) { $oNorm = [string](ConvertTo-WaechterNormPfad $o) }
            if ([string]::IsNullOrEmpty($oNorm) -or -not $k.OrtMenge.Contains($oNorm)) { continue }
        }
        if ($null -ne $k.Name -and -not $k.Name.IsMatch($n)) { continue }
        if ($k.Werte.Count -gt 0) {
            $treffer = $false
            foreach ($rx in $k.Werte) { if ($rx.IsMatch($w)) { $treffer = $true; break } }
            if (-not $treffer) { continue }
            if ($k.Verkettung -and $script:WaechterWlVerkettung.IsMatch($w)) { continue }
        }
        if ($null -ne $k.AusserWenn -and $k.AusserWenn.IsMatch($w)) { continue }
        if ($null -ne $k.AusserIndikatoren -and $null -ne $Indikatoren) {
            $warn = $false
            foreach ($i in $Indikatoren) { if ($i -and $k.AusserIndikatoren.IsMatch([string]$i)) { $warn = $true; break } }
            if ($warn) { continue }
        }
        if ($k.Daten.Count -gt 0) {
            $ok = $true
            foreach ($feld in @($k.Daten.Keys)) {
                $v = $null; if ($null -ne $Daten) { $v = $Daten[$feld] }
                if ($null -eq $v -or -not $k.Daten[$feld].IsMatch([string]$v)) { $ok = $false; break }
            }
            if (-not $ok) { continue }
        }
        if ($null -ne $k.Signierer -and -not (Test-WaechterWlSignatur -Signierer $k.Signierer -Ort $o -Daten $Daten)) { continue }
        if ($k.Vorfahr -eq 'claude' -and -not (Test-WaechterClaudeVorfahr -Daten $Daten)) { continue }
        return $k.Regel
    }
    return $null
}

function Test-WaechterWlSignatur {
    param([Parameter(Mandatory = $true)][regex]$Signierer, [AllowNull()][string]$Ort, [AllowNull()][hashtable]$Daten)
    if ($null -ne $Daten -and $Daten.ContainsKey('SignaturStatus')) {
        $st = [string]$Daten['SignaturStatus']
        if (-not [string]::IsNullOrEmpty($st) -and $st -ne 'Gueltig' -and $st -ne 'NichtGeprueft') { return $false }
    }
    $p = ConvertTo-WaechterNormPfad $Ort
    if (-not $p -or $p -notmatch '^[a-zA-Z]:\\') { return $false }
    $s = Get-WaechterSignatur -Pfad $p
    if ($s.Status -ne 'Gueltig') { return $false }
    $cn = [string]$s.SigniererCN
    if ([string]::IsNullOrEmpty($cn)) { $cn = [string](Get-WaechterZertifikatCN $s.Signierer) }
    if ([string]::IsNullOrEmpty($cn)) { return $false }
    return $Signierer.IsMatch($cn)
}

function Test-WaechterClaudeApp {
    param([AllowNull()][string]$Pfad)
    $p = ConvertTo-WaechterNormPfad $Pfad
    if (-not $p -or -not $script:WaechterClaudeAppOrtRegex.IsMatch($p)) { return $false }
    return (Test-WaechterWlSignatur -Signierer $script:WaechterClaudeSigniererRegex -Ort $p -Daten $null)
}

function Test-WaechterClaudeVorfahr {
    param([AllowNull()][hashtable]$Daten)
    if ($null -eq $Daten -or -not $Daten.ContainsKey('Pid')) { return $false }
    $prozId = 0
    if (-not [int]::TryParse([string]$Daten['Pid'], [ref]$prozId) -or $prozId -le 0) { return $false }
    $zwischen = 0
    foreach ($v in (Get-WaechterProzessVorfahrenPfade -ProzessId $prozId)) {
        if ($null -eq $v) { continue }
        if ([string]$v.Name -ieq 'claude.exe') { return (Test-WaechterClaudeApp -Pfad ([string]$v.Pfad)) }
        if ([string]$v.Pfad -notmatch '^[a-zA-Z]:\\Windows\\(?:System32|SysWOW64)\\(?:cmd\.exe|WindowsPowerShell\\v1\.0\\powershell\.exe)\z') { return $false }
        $zwischen++
        if ($zwischen -gt 3) { return $false }
    }
    return $false
}

function Get-WaechterStandardEmpfehlung {
    param([string]$Schwere)
    switch ($Schwere) {
        'Kritisch' { return 'Sofort handeln: Eintrag in Quarantaene verschieben (Aktion ausfuehren) und danach erneut scannen.' }
        'Hoch'     { return 'In Quarantaene verschieben bzw. Schutz wieder einschalten und danach erneut scannen.' }
        'Mittel'   { return 'Pruefen: Kennen Sie diesen Eintrag und brauchen Sie ihn? Wenn nicht, in Quarantaene verschieben.' }
        'Niedrig'  { return 'Nur zur Kenntnis nehmen; bei Unsicherheit genauer ansehen.' }
        default    { return 'Keine Aktion noetig, nur zur Information.' }
    }
}

$script:WaechterFundIdRegex = New-WaechterRegex -Muster '^[A-Za-z0-9-]{1,80}\z' -MitGrossKlein

function Test-WaechterFundId {
    param([AllowNull()][AllowEmptyString()][string]$Id)
    if ([string]::IsNullOrEmpty($Id)) { return $false }
    return $script:WaechterFundIdRegex.IsMatch($Id)
}

function Register-WaechterFundId {
    param([Parameter(Mandatory = $true)][string]$Id, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Material)
    $hash = Get-WaechterHash $Material
    $bekannt = $null
    if ($script:WaechterIdMaterial.TryGetValue($Id, [ref]$bekannt)) { return [string]::Equals([string]$bekannt, $hash, [System.StringComparison]::Ordinal) }
    $script:WaechterIdMaterial[$Id] = $hash
    return $true
}

function Send-WaechterFundEreignis {
    param([Parameter(Mandatory = $true)][psobject]$Fund)
    if ($script:WaechterAusgabe -ne 'JsonStream') { return $false }
    $id = [string]$Fund.Id
    if (-not (Test-WaechterFundId $id)) { return $false }
    if (-not $script:WaechterGesendeteFundIds.Add($id)) { return $false }
    Send-WaechterEreignis -Typ 'fund' -Daten ([ordered]@{ fund = (ConvertTo-WaechterFundEreignis -Fund $Fund) })
    return $true
}

function New-WaechterFund {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet('Persistenz', 'System', 'Projekte', 'Bibliotheken', 'Engine')][string]$Modul,
        [Parameter(Mandatory = $true)][string]$Kategorie,
        [Parameter(Mandatory = $true)][ValidateSet('Kritisch', 'Hoch', 'Mittel', 'Niedrig', 'Info')][string]$Schwere,
        [Parameter(Mandatory = $true)][string]$Titel,
        [Parameter(Mandatory = $true)][string]$Beschreibung,
        [Parameter(Mandatory = $true)][string]$Ort,
        [AllowNull()][AllowEmptyString()][string]$Wert,
        [AllowNull()][AllowEmptyString()][string]$Empfehlung,
        [AllowNull()][hashtable]$Aktion,
        [AllowNull()][AllowEmptyString()][string]$Name,
        [Nullable[int]]$Zeile = $null,
        [AllowNull()][string[]]$Indikatoren,
        [int]$Punkte = 0,
        [AllowNull()][hashtable]$Daten,
        [switch]$OhneWhitelist,
        [switch]$OhneEreignis,
        [AllowNull()][AllowEmptyString()][string]$Sha256,
        [AllowNull()][AllowEmptyString()][string]$Signatur,
        [AllowNull()][AllowEmptyString()][string]$Signierer,
        [AllowNull()][AllowEmptyString()][string]$Dateityp
    )
    $modulKanon = Get-WaechterKanonischerWert -Wert $Modul -Erlaubt @($script:WaechterModulPraefix.Keys)
    if ($null -eq $modulKanon) { throw ('New-WaechterFund (' + $Titel + '): unbekanntes Modul "' + (ConvertTo-WaechterAnzeigeText $Modul) + '".') }
    $Modul = $modulKanon
    $schwereKanon = Get-WaechterKanonischerWert -Wert $Schwere -Erlaubt $script:WaechterSchwereNamen
    if ($null -eq $schwereKanon) { throw ('New-WaechterFund (' + $Titel + '): unbekannte Schwere "' + (ConvertTo-WaechterAnzeigeText $Schwere) + '".') }
    $Schwere = $schwereKanon
    if ($null -eq $Aktion) { $Aktion = @{ Typ = 'Keine' } }
    $fehler = Test-WaechterAktion -Aktion $Aktion
    if ($fehler) { throw ('New-WaechterFund (' + $Titel + '): ' + $fehler) }
    if ($null -eq $Daten) { $Daten = @{} }
    $zusatzFelder = [ordered]@{}
    if (-not [string]::IsNullOrWhiteSpace($Sha256)) {
        if ($Sha256.Trim() -cnotmatch '^[0-9a-fA-F]{64}\z') { throw ('New-WaechterFund (' + $Titel + '): -Sha256 braucht genau 64 Hex-Zeichen.') }
        $zusatzFelder['Sha256'] = $Sha256.Trim().ToLowerInvariant()
    }
    if (-not [string]::IsNullOrWhiteSpace($Signatur)) {
        $sigWert = Get-WaechterKanonischerWert -Wert $Signatur.Trim() -Erlaubt $script:WaechterSignaturFeldWerte
        if ($null -eq $sigWert) { throw ('New-WaechterFund (' + $Titel + '): -Signatur muss ' + ($script:WaechterSignaturFeldWerte -join '|') + ' sein (ConvertTo-WaechterSignaturFeld).') }
        $zusatzFelder['Signatur'] = $sigWert
    }
    if (-not [string]::IsNullOrWhiteSpace($Signierer)) { $zusatzFelder['Signierer'] = ConvertTo-WaechterAnzeigeText $Signierer.Trim() }
    if (-not [string]::IsNullOrWhiteSpace($Dateityp)) { $zusatzFelder['Dateityp'] = ConvertTo-WaechterAnzeigeText $Dateityp.Trim() }
    $wertForm = Get-WaechterKurzform -Text $Wert -Max $script:WaechterMaxWertLaenge
    $wertText = $null
    if ($null -ne $wertForm) {
        $wertText = $wertForm.Text
        if ($wertForm.Gekuerzt) { $zusatzFelder['Gekuerzt'] = $true; $zusatzFelder['WertLaenge'] = [int]$wertForm.Laenge }
    }

    $zeileText = ''; if ($null -ne $Zeile) { $zeileText = [string]$Zeile }
    $material = ($Kategorie + '|' + $Ort.ToLowerInvariant() + '|' + [string]$Name + '|' + $zeileText + '|' + [string]$Wert)
    $praefix = $script:WaechterModulPraefix[$Modul]
    $materialHash = Get-WaechterHash $material
    $basisId = $praefix + '-' + $materialHash.Substring(0, 16)
    $id = $basisId
    $nummer = 1
    while ($true) {
        $bekannt = $null
        if (-not $script:WaechterIdMaterial.TryGetValue($id, [ref]$bekannt)) {
            $script:WaechterIdMaterial[$id] = $materialHash
            if ($nummer -gt 1) { Write-WaechterStatus -Typ Warnung ('Fund-Id-Kollision bei ' + $basisId + ' (anderer Inhalt) - Fund erhaelt die Id ' + $id + '.') }
            break
        }
        if ([string]::Equals([string]$bekannt, $materialHash, [System.StringComparison]::Ordinal)) { break }
        $nummer++
        $id = $basisId + '-' + $nummer
    }

    $whitelistId = $null
    if (-not $OhneWhitelist -and -not [string]::Equals($Modul, 'Engine', [System.StringComparison]::Ordinal)) {
        $regel = Test-WaechterWhitelist -Modul $Modul -Kategorie $Kategorie -Ort $Ort -Name $Name -Wert $Wert -Daten $Daten -Indikatoren $Indikatoren
        if ($null -ne $regel) {
            $whitelistId = $regel.Id
            if ((Get-WaechterSchwereRang $Schwere) -gt (Get-WaechterSchwereRang $regel.MaxSchwere)) { $Schwere = $regel.MaxSchwere }
            $Beschreibung = $Beschreibung + ' Bekannt legitim: ' + $regel.Grund
            $Empfehlung = 'Keine Aktion noetig (bekannter, legitimer Eintrag).'
            $Aktion = @{ Typ = 'Keine' }
        }
    }
    if ([string]::IsNullOrWhiteSpace($Empfehlung)) { $Empfehlung = Get-WaechterStandardEmpfehlung $Schwere }

    $ind = [System.Collections.Generic.List[string]]::new()
    if ($null -ne $Indikatoren) { foreach ($i in $Indikatoren) { if ($i -and -not $ind.Contains([string]$i)) { $ind.Add((ConvertTo-WaechterReinText $i)) } } }

    $fund = [pscustomobject]@{
        PSTypeName   = 'Waechter.Fund'
        Id           = $id
        Modul        = $Modul
        Kategorie    = (ConvertTo-WaechterReinText $Kategorie)
        Schwere      = $Schwere
        Titel        = (ConvertTo-WaechterReinText $Titel)
        Beschreibung = (ConvertTo-WaechterReinText $Beschreibung)
        Ort          = (ConvertTo-WaechterReinText $Ort)
        Name         = (ConvertTo-WaechterReinText $Name)
        Wert         = $wertText
        Empfehlung   = (ConvertTo-WaechterReinText $Empfehlung)
        Zeile        = $Zeile
        Indikatoren  = [string[]]$ind.ToArray()
        Aktion       = $Aktion
        Zeit         = (Get-WaechterZeitText (Get-Date))
        SchwereRang  = (Get-WaechterSchwereRang $Schwere)
        Punkte       = $Punkte
        Whitelist    = $whitelistId
        Daten        = $Daten
    }
    foreach ($feld in $zusatzFelder.Keys) { Add-Member -InputObject $fund -MemberType NoteProperty -Name $feld -Value $zusatzFelder[$feld] }
    if (-not $OhneEreignis) { [void](Send-WaechterFundEreignis -Fund $fund) }
    return $fund
}

$script:WaechterEreignisGrenzen = [ordered]@{ Titel = 200; Name = 500; Ort = 2000; Beschreibung = 2000; Empfehlung = 2000; Wert = 8000
    Sha256 = 64; Signatur = 20; Signierer = 500; Dateityp = 50 }
$script:WaechterEreignisMaxIndikatoren      = 30
$script:WaechterEreignisMaxIndikatorLaenge  = 300
$script:WaechterEreignisMaxStruktur         = 8000

function Limit-WaechterText {
    param([AllowNull()][string]$Text, [Parameter(Mandatory = $true)][int]$Max)
    if ($null -eq $Text -or $Text.Length -le $Max) { return $Text }
    if ($Max -le 3) { return $Text.Substring(0, [Math]::Max(0, $Max)) }
    $n = $Max - 3
    if ([char]::IsHighSurrogate($Text[$n - 1])) { $n-- }
    return ($Text.Substring(0, $n) + '...')
}

function Get-WaechterTextUmfang {
    param([AllowNull()][object]$Objekt, [Parameter(Mandatory = $true)][int]$Grenze, [int]$Tiefe = 0)
    if ($null -eq $Objekt) { return 4 }
    if ($Tiefe -gt 10) { return ($Grenze + 1) }
    if ($Objekt -is [string]) { return ($Objekt.Length + 2) }
    if ($Objekt -is [ValueType]) { return 24 }
    $summe = 2
    if ($Objekt -is [System.Collections.IDictionary]) {
        foreach ($k in @($Objekt.Keys)) {
            $summe += ([string]$k).Length + 4 + (Get-WaechterTextUmfang -Objekt $Objekt[$k] -Grenze $Grenze -Tiefe ($Tiefe + 1))
            if ($summe -gt $Grenze) { break }
        }
        return $summe
    }
    if ($Objekt -is [System.Management.Automation.PSCustomObject]) {
        foreach ($p in $Objekt.PSObject.Properties) {
            $summe += $p.Name.Length + 4 + (Get-WaechterTextUmfang -Objekt $p.Value -Grenze $Grenze -Tiefe ($Tiefe + 1))
            if ($summe -gt $Grenze) { break }
        }
        return $summe
    }
    if ($Objekt -is [array] -or $Objekt -is [System.Collections.IList]) {
        foreach ($e in $Objekt) {
            $summe += 1 + (Get-WaechterTextUmfang -Objekt $e -Grenze $Grenze -Tiefe ($Tiefe + 1))
            if ($summe -gt $Grenze) { break }
        }
        return $summe
    }
    return ($Grenze + 1)
}

function ConvertTo-WaechterFundEreignis {
    param([Parameter(Mandatory = $true)][psobject]$Fund)
    $gekuerzt = $false
    $kopie = [ordered]@{}
    foreach ($p in $Fund.PSObject.Properties) { $kopie[$p.Name] = $p.Value }
    foreach ($feld in @($script:WaechterEreignisGrenzen.Keys)) {
        if (-not $kopie.Contains($feld) -or $null -eq $kopie[$feld]) { continue }
        $t = [string]$kopie[$feld]
        $max = [int]$script:WaechterEreignisGrenzen[$feld]
        if ($t.Length -gt $max) { $kopie[$feld] = (Limit-WaechterText -Text $t -Max $max); $gekuerzt = $true }
    }
    if ($kopie.Contains('Indikatoren') -and $null -ne $kopie['Indikatoren']) {
        $neu = [System.Collections.Generic.List[string]]::new()
        foreach ($i in $kopie['Indikatoren']) {
            if ($neu.Count -ge $script:WaechterEreignisMaxIndikatoren) { $gekuerzt = $true; break }
            $s = [string]$i
            if ($s.Length -gt $script:WaechterEreignisMaxIndikatorLaenge) { $s = Limit-WaechterText -Text $s -Max $script:WaechterEreignisMaxIndikatorLaenge; $gekuerzt = $true }
            $neu.Add($s)
        }
        $kopie['Indikatoren'] = [string[]]$neu.ToArray()
    }
    $grenze = $script:WaechterEreignisMaxStruktur
    if ($kopie.Contains('Aktion') -and (Get-WaechterTextUmfang -Objekt $kopie['Aktion'] -Grenze $grenze) -gt $grenze) {
        $typ = $null
        if ($kopie['Aktion'] -is [System.Collections.IDictionary]) { $typ = [string]$kopie['Aktion']['Typ'] }
        $kopie['Aktion'] = @{ Typ = $typ }
        $gekuerzt = $true
    }
    if ($kopie.Contains('Daten') -and (Get-WaechterTextUmfang -Objekt $kopie['Daten'] -Grenze $grenze) -gt $grenze) {
        $kopie['Daten'] = $null
        $gekuerzt = $true
    }
    if ($kopie.Contains('Gekuerzt') -and $kopie['Gekuerzt'] -eq $true) { $gekuerzt = $true }
    $kopie['Gekuerzt'] = $gekuerzt
    return [pscustomobject]$kopie
}

function Test-WaechterFund {
    param([AllowNull()][object]$Fund)
    if ($null -eq $Fund) { return $false }
    foreach ($feld in @('Id', 'Modul', 'Kategorie', 'Schwere', 'Titel', 'Beschreibung', 'Ort', 'Aktion')) {
        if ($null -eq $Fund.PSObject.Properties[$feld]) { return $false }
    }
    if (-not $script:WaechterSchwereRang.ContainsKey([string]$Fund.Schwere)) { return $false }
    if (-not $script:WaechterModulPraefix.ContainsKey([string]$Fund.Modul)) { return $false }
    if (-not (Test-WaechterFundId ([string]$Fund.Id))) { return $false }
    if (Test-WaechterAktion -Aktion $Fund.Aktion) { return $false }
    return $true
}

function Initialize-WaechterIndikatoren {
    $liste = [System.Collections.Generic.List[object]]::new()
    $add = {
        param([string]$Name, [int]$Gewicht, [string]$Muster, [string[]]$Vorfilter, [string]$Beschreibung, [switch]$GrossKlein, [string[]]$NurMit)
        $Muster = ConvertFrom-WaechterPlatzhalter $Muster
        $rx = $null
        if ($GrossKlein) { $rx = New-WaechterRegex -Muster $Muster -MitGrossKlein } else { $rx = New-WaechterRegex -Muster $Muster }
        if ($null -ne $Vorfilter) { $Vorfilter = [string[]]@(foreach ($v in $Vorfilter) { ConvertFrom-WaechterPlatzhalter $v }) }
        $liste.Add([pscustomobject]@{ Name = (ConvertFrom-WaechterPlatzhalter $Name); Gewicht = $Gewicht; Regex = $rx; Vorfilter = $Vorfilter; Beschreibung = (ConvertFrom-WaechterPlatzhalter $Beschreibung); NurMit = $NurMit })
    }
    & $add '{{KodiertBefehl|k}}' 35 '(?:^|[\s"''])[-/]e(?:c|n|nc|nco|ncod|ncode|ncoded|ncodedc|ncodedco|ncodedcom|ncodedcomm|ncodedcomma|ncodedcomman|ncodedcommand)?\s+["'']?[A-Za-z0-9+/]{20,}={0,2}' @('-e', '/e') 'kodierter {{PS}}-Befehl (-{{KodiertBefehl}})'
    & $add '{{B64Text}}' 25 '{{B64Text|k}}' @('frombase64') 'Base64-Dekodierung ({{B64Text}})'
    & $add 'base64-dekodieren' 15 '\b{{B64Js}}\s*\(|{{B64Py}}\s*\(|base64\.decodebytes|buffer\.from\s*\([^)]{0,200}[''"]base64[''"]|\bbase64\s+(?:-d|--{{Dekod}})\b' @('{{B64Js}}', '{{B64Py}}', 'decodebytes', 'base64') 'Base64-Dekodierung (Skriptsprache)'
    $lz = '(?:[^\S\r\n]|[`^]\r?\n)+'
    $schalter = '(?:no[a-z]*|sta|mta)(?=[\s"'']|$)'
    $befehlTeil = '(?:c(?:wa|o(?:m(?:m(?:a(?:n(?:d(?:withargs)?)?)?)?)?)?)?|f(?:i(?:l(?:e)?)?)?|e(?:c|n[a-z]*)?)(?=[\s"'':]|$)'
    $wert = '(?!["'']?[-/])(?:"[^"\r\n]*"|''[^''\r\n]*''|[^\s;&|"'']+)'
    $param = '["'']?[-/](?!' + $befehlTeil + ')(?:' + $schalter + '|(?!' + $schalter + ')[a-z?][^\s;&|"'':]*(?::[^\s;&|]*)?(?:' + $lz + $wert + ')?)["'']?'
    $fenster = '[-/]w(?:i|in|ind|indo|indow|indows|indowst|indowsty|indowstyl|indowstyle)?'
    & $add '{{FensterVersteckt|k}}' 15 ('(?:^|[\s"''])' + $fenster + '\s+["'']?h(?:i(?:d(?:d(?:e(?:n)?)?)?)?)?\b|\b(?:{{PS|k}}|{{PSKern}})(?:\.exe)?["'']?(?:' + $lz + $param + ')*?' + $lz + '["'']?' + $fenster + $lz + '["'']?1\b') @('-w', '/w') 'verstecktes Fenster (-{{FensterStil}} {{FensterVersteckt}})'
    & $add 'vbs-versteckt' 10 '\.run\s*\(?\s*[^,\r\n]{1,400},\s*0\s*(?:,|\)|$)' @('.run') 'Skript startet Programm unsichtbar (.Run ..., 0)'
    & $add '{{RichtlinieUmg|k}}' 10 '(?:^|[\s"''])[-/]e(?:p|x[a-z]{0,13})\s+["'']?(?:{{RichtlinieUmg|k}}|unrestricted)\b' @('{{RichtlinieUmg|k}}', 'unrestricted') 'Ausfuehrungsrichtlinie umgangen (-{{RichtlinieAusf}} {{RichtlinieUmg}})'
    & $add '{{OhneProf|k}}' 5 '(?:^|[\s"''])[-/]{{OhneProfKurz}}(?:r|ro|rof|rofi|rofil|rofile)?\b' @('-{{OhneProfKurz}}', '/{{OhneProfKurz}}') 'ohne Profil (-{{OhneProf}})'
    & $add '{{TextAusfKurz}}' 25 '\b(?:{{TextAusfKurz}}|{{TextAusfLang|k}})\b' @('{{TextAusfKurz}}', '{{TextAusfLang|k}}') 'fuehrt Text als Code aus ({{TextAusfLang}})'
    & $add '{{Skriptblock|k}}-create' 25 '\[{{Skriptblock|k}}\]::create' @('{{Skriptblock|k}}') 'erzeugt Code aus Text ([{{Skriptblock}}]::Create)'
    & $add 'download' 25 '\b(?:{{DlText|k}}|{{DlDaten|k}}|{{DlDatei|k}}|{{DlDatei|k}}async|{{DlText|k}}async|{{DlDaten|k}}async)\b' @('download') 'laedt Daten/Code aus dem Internet'
    & $add '{{WebKl|k}}' 15 'net\.{{WebKl|k}}|net\.http\.{{HttpKl|k}}|msxml2\.(?:server)?{{XmlAnfrage}}|winhttp\.{{WinHttpAnf}}|microsoft\.{{XmlAnfrage}}' @('{{WebKl|k}}', '{{HttpKl|k}}', '{{XmlAnfrage}}', 'winhttp') 'Internet-Zugriff per {{WebKl}}/{{XmlAnfrage|g}}'
    & $add 'webrequest' 15 '\b(?:{{WebAnf|k}}|{{RestAnf|k}}|{{WebAnfKurz}}|{{RestAnfKurz}})\b' @('{{WebAnf|k}}', '{{RestAnf|k}}', '{{WebAnfKurz}}', '{{RestAnfKurz}}') 'Internet-Zugriff ({{WebAnf}}/RestMethod)'
    & $add 'bits' 25 '\b{{BitsPs|k}}\b|\b{{BitsCmd}}(?:\.exe)?\b.{0,200}\s/(?:transfer|addfile|create)\b' @('bits') 'Download per BITS'
    & $add '{{ZertWerkz}}' 35 '\b{{ZertWerkz}}(?:\.exe)?\b.{0,300}\s[-/](?:{{Dekod}}|decodehex|{{ZertZwischen}}|encode|verifyctl)\b' @('{{ZertWerkz}}') '{{ZertWerkz}} als Download-/Dekodier-Werkzeug missbraucht'
    & $add '{{HtmlHost}}' 30 '\b{{HtmlHost}}(?:\.exe)?\b' @('{{HtmlHost}}') '{{HtmlHost}} (HTML-Anwendung) startet Skriptcode'
    & $add '{{DllReg}}-remote' 50 '\b{{DllReg}}(?:\.exe)?\b.{0,300}(?:/i:\s*["'']?(?:https?|ftp)|{{DllScr}}\.dll)' @('{{DllReg}}') '{{DllReg}} laedt Skript aus dem Netz (Squiblydoo)'
    & $add '{{DllStart}}-skript' 50 '\b{{DllStart}}(?:\.exe)?\b.{0,300}(?:{{SchemaJ}}:|{{SchemaV}}:|mshtml,\s*runhtmlapplication)' @('{{DllStart}}') '{{DllStart}} fuehrt Skriptcode aus'
    & $add 'skripthost' 10 '\b(?:{{SkriptW}}|{{SkriptC}})(?:\.exe)?\b' @('script') 'Windows Script Host ({{SkriptW}}/{{SkriptC}})'
    & $add '{{KonsHost}}-{{KonsKopflos}}' 35 '{{KonsHost}}(?:\.exe)?["'']?\s+--{{KonsKopflos}}\s+(?!--)\S' @('{{KonsKopflos}}') 'unsichtbare Konsole startet ein Programm ({{KonsHost}} --{{KonsKopflos}})'
    & $add 'speicher-injektion' 25 '\b(?:{{SpeicherRes|k}}(?:ex)?|{{SpeicherSchutz|k}}(?:ex)?|ntallocatevirtualmemory)\b' @('virtual', 'ntallocate') 'reserviert ausfuehrbaren Speicher ({{SpeicherRes}}/{{SpeicherSchutz}})'
    & $add 'thread-start' 20 '\b(?:{{ThreadNeu|k}}|{{ThreadFern|k}}|nt{{ThreadNeu|k}}ex|queueuserapc)\b' @('thread', 'queueuserapc') 'startet Code in neuem Thread ({{ThreadNeu}})'
    & $add '{{SpeicherSchreib|k}}' 30 '\b{{SpeicherSchreib|k}}\b' @('{{SpeicherSchreib|k}}') 'schreibt in fremden Prozessspeicher'
    & $add 'funktionszeiger' 20 'getdelegateforfunctionpointer' @('getdelegateforfunctionpointer') 'ruft Speicheradresse als Funktion auf'
    & $add 'xor' 10 '-{{Xor}}\b' @('-{{Xor}}') 'XOR-Entschluesselung (-{{Xor}})'
    & $add '{{Masch|k}}' 15 '{{Masch|k}}' @('{{Masch|k}}') 'liest die {{Masch}} (oft Schluessel fuer verschluesselte Nutzlast)'
    & $add 'defender-ausnahme' 50 '{{DefHinzu|k}}\b.{0,300}-exclusion(?:path|process|extension|ipaddress)|\\windows defender\\exclusions\\(?:paths|processes|extensions)' @('mppreference', 'exclusions') 'fuegt Defender-Ausnahme hinzu'
    & $add 'defender-abschalten' 50 '{{DefSetzen|k}}\b.{0,300}-(?:disable[a-z]+\s+(?:\$true|1|true)|mapsreporting\s+(?:0|disabled)|submitsamplesconsent\s+(?:2|neversend)|puaprotection\s+(?:0|disabled))|\\windows defender\\.{0,80}disable(?:antispyware|realtimemonitoring|behaviormonitoring)' @('mppreference', 'disable') 'schaltet Defender-Schutz ab'
    & $add 'aufgabe-anlegen' 15 '\b{{AufgCmd}}(?:\.exe)?\b.{0,300}\s/create\b|\b{{AufgReg|k}}\b|\b{{AufgNeu|k}}action\b' @('{{AufgCmd}}', 'scheduledtask') 'legt geplante Aufgabe an'
    & $add 'autostart-run' 30 '(?:\breg(?:\.exe)?\s+add\b|(?:set|new)-itemproperty\b|\.regwrite\b|setvalue\s*\().{0,300}[\\/]currentversion[\\/](?:run|runonce|policies[\\/]explorer[\\/]run)\b' @('currentversion') 'traegt Autostart (Run/RunOnce) ein'
    & $add 'logon-skript' 40 '{{AnmSkript|k}}' @('userinitmpr') 'Anmeldeskript-Persistenz ({{AnmSkript}})'
    & $add '{{AnmHost|k}}-shell' 30 '{{AnmHost|k}}.{0,200}\b(?:shell|userinit|taskman)\b|\b(?:shell|userinit|taskman)\b.{0,200}{{AnmHost|k}}' @('{{AnmHost|k}}') 'manipuliert {{AnmHost}} Shell/Userinit'
    & $add 'discord-webhook' 40 'discord(?:app)?\.com/api/webhooks/' @('webhooks') 'sendet Daten an Discord-Webhook'
    & $add 'telegram-bot' 40 'api\.telegram\.org/bot' @('telegram') 'sendet Daten an Telegram-Bot'
    & $add 'paste-dienst' 25 '(?:pastebin\.com/raw|paste\.ee/r/|hastebin\.com/raw|rentry\.co/[^/\s]+/raw|ghostbin\.|transfer\.sh/|temp\.sh/|0x0\.st/|bashupload\.com|cdn\.discordapp\.com/attachments/|anonfiles\.com|gofile\.io/d)' @('paste', 'hastebin', 'rentry', 'ghostbin', 'transfer.sh', 'temp.sh', '0x0.st', 'bashupload', 'discordapp', 'anonfiles', 'gofile') 'laedt von Paste-/Filehoster-Seite'
    & $add 'github-raw' 8 'raw\.githubusercontent\.com|gist\.githubusercontent\.com|github\.com/[^/\s]+/[^/\s]+/releases/download/' @('githubusercontent', 'releases/download') 'laedt Rohdatei von GitHub'
    & $add 'ip-url' 25 '\b(?:https?|ftp)://(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})' @('://') 'URL auf nackte IP-Adresse'
    & $add 'pipe-shell' 25 '\b(?:{{LaderC}}|{{LaderW}})\b[^|\r\n]{0,300}\|\s*(?:sudo\s+)?(?:(?:ba|z|da)?sh\b|["'']?(?:[^\s|"'']*[\\/])?(?:{{PS|k}}|{{PSKern}})(?:\.exe)?["'']?(?:\s+(?:[^|&;\r\n]*?\s)?-(?=\s|$|[;&|)"''])|\s*(?=$|[\r\n;&|)]))|["'']?(?:(?:(?!(?<!/)(?://)*/(?-i:[CcKkRr]))[^\s|"''])*\\)?cmd(?:\.exe)?["'']?(?=[\s/,;=]|$|[\r\n;&|)])(?:(?!(?<!/)(?://)*/(?-i:[CcKkRr]))[^\r\n;&|)])*(?=$|[\r\n;&|)]))' @('{{LaderC}}', '{{LaderW}}') 'Download direkt in eine Shell ({{LaderC}} | sh, {{PS}} oder cmd)'
    & $add 'pipe-{{TextAusfKurz}}' 15 '\|\s*(?:{{TextAusfKurz}}|{{TextAusfLang|k}})\b' @('{{TextAusfKurz}}', '{{TextAusfLang|k}}') 'Download/Text direkt in {{TextAusfLang}}'
    & $add 'base64-blob' 15 '[A-Za-z0-9+/]{200,}={0,2}' $null 'langer Base64-Block' -GrossKlein
    & $add 'pe-base64' 50 '{{MzB64}}[A-Za-z0-9+/]{20,}|TVpQ[A-Za-z0-9+/]{40,}' @('{{MzB64}}', 'TVpQ') 'eingebettete Programmdatei (Base64, beginnt mit {{MzB64}} = MZ)' -GrossKlein
    & $add 'pe-hex' 50 '4d5a90000300000004000000|0x4d\s*,\s*0x5a\s*,\s*0x90\s*,\s*0x00' @('4d5a', '0x4d') 'eingebettete Programmdatei (Hex, MZ-Kopf)'
    & $add 'registry-lesen' 10 '(?:get-itemproperty(?:value)?|\bgp\b|\.regread\b|\breg(?:\.exe)?\s+query)\b.{0,120}(?:hk(?:cu|lm|ey_current_user|ey_local_machine)|registry::)' @('hk', 'registry::') 'liest Daten aus der Registry'
    & $add 'environment-lesen' 10 'hkcu:[\\/]?environment|getenvironmentvariable\s*\([^)]{0,80}[''"]user[''"]' @('environment') 'liest Benutzer-Umgebungsvariablen (HKCU\Environment)'
    & $add 'assembly-laden' 30 '\[(?:system\.)?reflection\.assembly\]::load(?:file|from|withpartialname)?\s*\(|\bassembly\.load\s*\(' @('assembly') 'laedt .NET-Programm direkt in den Speicher'
    & $add '{{ScanSchnitt}}-umgehung' 50 '{{ScanSchnitt}}(?:utils|initfailed|scanbuffer|context)' @('{{ScanSchnitt}}') 'versucht den Virenscanner-Zugriff ({{ScanSchnitt|g}}) auszuschalten'
    & $add 'char-obfuskation' 15 '(?:\[char\]\s*\d{2,3}\s*[+,)]\s*){6,}' @('[char]') 'verschleierter Text aus Zeichencodes'
    & $add 'schattenkopie-loeschen' 40 'vssadmin(?:\.exe)?\s+delete\s+shadows|{{WmiKurz}}(?:\.exe)?\s+shadowcopy\s+delete|bcdedit(?:\.exe)?\s+/set\s+.{0,80}recoveryenabled\s+no|wbadmin(?:\.exe)?\s+delete\s+catalog' @('vssadmin', 'shadowcopy', 'bcdedit', 'wbadmin') 'loescht Wiederherstellungspunkte/Sicherungen'
    & $add 'protokoll-loeschen' 30 'wevtutil(?:\.exe)?\s+(?:cl|clear-log)\b|clear-eventlog\b' @('wevtutil', 'clear-eventlog') 'loescht Ereignisprotokolle'
    & $add 'firewall-aus' 30 'netsh(?:\.exe)?\s+(?:advfirewall\s+set\s+\w+\s+state\s+off|firewall\s+set\s+opmode\s+disable)|set-netfirewallprofile\b.{0,200}-enabled\s+(?:false|0)' @('netsh', 'netfirewallprofile') 'schaltet die Firewall ab'
    & $add 'prozess-wmi' 20 '\b{{WmiKurz}}(?:\.exe)?\b.{0,200}\bprocess\s+call\s+create\b|invoke-(?:wmi|cim)method\b.{0,200}{{WmiProzess|k}}' @('{{WmiKurz}}', '{{WmiProzess|k}}') 'startet Prozess ueber WMI'
    & $add 'miner' 40 'stratum\+(?:tcp|ssl|tls)://|\bxmrig\b|--donate-level|\bnicehash\b|minexmr|nanopool\.org|moneroocean|c3pool|supportxmr|2miners\.com|\bcpuminer\b|--cpu-max-threads-hint|\brandomx\b' @('stratum', 'xmrig', 'donate-level', 'nicehash', 'minexmr', 'nanopool', 'moneroocean', 'c3pool', 'supportxmr', '2miners', 'cpuminer', 'max-threads-hint', 'randomx') 'Krypto-Miner-Merkmal'
    & $add 'tor' 20 '\.onion\b|\btor\.exe\b|socks5h?://127\.0\.0\.1:9050' @('.onion', 'tor.exe', '9050') 'Tor-Netzwerk'
    & $add 'browserdaten' 15 '\\(?:login data|web data|cookies|local state)\b|\\local storage\\leveldb' @('login data', 'web data', 'cookies', 'local state', 'leveldb') 'greift auf Browser-Passwoerter/Cookies zu'
    & $add 'discord-token' 25 'discord[^\r\n]{0,80}(?:local storage|leveldb)|dqw4w9wgxcq' @('leveldb', 'dqw4w9wgxcq') 'sucht Discord-Zugangsdaten (Token-Diebstahl)'
    & $add 'uac-umgehung' 35 '\\ms-settings\\shell\\open\\command|\\exefile\\shell\\open\\command|\bfodhelper(?:\.exe)?\b|\bcomputerdefaults(?:\.exe)?\b|\\mscfile\\shell\\open\\command' @('ms-settings', 'exefile', 'fodhelper', 'computerdefaults', 'mscfile') 'Umgehung der Benutzerkontensteuerung (UAC)'
    & $add 'unsichtbare-zeichen' 10 $script:WaechterUnsichtbarMuster $null 'unsichtbare Zeichen (Steuer-, Format- oder Sonder-Leerzeichen, Trojan Source)' -GrossKlein
    & $add 'defender-richtlinie' 50 '(?:\breg(?:\.exe)?\s+(?:add|import)\b|\b(?:set|new)-itemproperty\b|\bnew-item\b|\.regwrite\b|\bsetvalue\s*\()[^\r\n]{0,300}?\\policies\\microsoft\\windows defender\b|\\policies\\microsoft\\windows defender\b[^\r\n]{0,300}?(?:\b(?:set|new)-itemproperty\b|\bnew-item\b|\.regwrite\b|\bsetvalue\s*\()' @('defender') 'schreibt Defender-Richtlinien in die Registry (Policies\Microsoft\Windows Defender)'
    & $add '{{HtmlHost}}-skript' 25 '\b{{HtmlHost}}(?:\.exe)?["'']?\s+["'']?(?:{{SchemaJ}}:|{{SchemaV}}:|about:|(?:https?|ftp)://|\\\\[a-z0-9.])' @('{{HtmlHost}}') '{{HtmlHost}} startet Skriptcode direkt oder aus dem Netz (Skript-Schema, URL oder Netzwerkpfad)'
    & $add '{{Msi}}-remote' 30 '\b{{Msi}}(?:\.exe)?\b[^\r\n|&;]{0,200}?\s[-/](?:i|a|j[mu]|package|update|y|z)\s*["'']?(?:(?:https?|ftp)://|\\\\[a-z0-9.])' @('{{Msi}}') '{{Msi}} installiert ein Paket direkt aus dem Netz (URL oder Netzwerkpfad)'
    & $add 'dll-tarnung' 25 '\b(?:{{DllStart}}|{{DllReg}})(?:\.exe)?["'']?\s+(?:[-/][a-z]{1,2}(?::[^\s"'']*)?\s+)*["'']?(?<pfad>(?![-/])[^"'',\r\n]{1,400}?\.(?<endung>[a-z0-9_]{1,10}))["'']?(?=\s*,|\s|$)' @('{{DllStart}}', '{{DllReg}}') 'laedt eine Datei ohne DLL-Endung aus einem Benutzerordner als DLL ({{DllStart}}/{{DllReg}})'
    & $add '{{ForF}}-ausfuehren' 15 '\b{{ForF}}(?:\.exe)?\b(?:"[^"\r\n]*"|[^"\r\n]){0,300}?\s[-/]c\s+(?:"[^"@\r\n]*"(?=\s|$|[&|;])|[^\s"@]+(?=\s|$|[&|;])|["'']?[^\r\n]{0,60}?(?:(?<![\w-])(?:{{PS|k}}|{{PSKern}}|{{HtmlHost}}|{{DllStart}}|{{DllReg}}|{{SkriptW}}|{{SkriptC}}|{{Msi}}|{{ZertWerkz}}|{{BitsCmd}}|start)(?![\w-])|(?:https?|ftp)://|\\\\[a-z0-9.]))' @('{{ForF}}') '{{ForF}} startet ueber /c ein Programm oder Skript (verschleierter Start)'
    & $add 'start-minimiert' 20 '(?<![\w-])start(?![\w-])(?:\s+(?:"[^"\r\n]*"|/d\s*(?:"[^"\r\n]*"|[^\s"]+)|/[a-z0-9]+(?![\w:-])))*?\s+/min\b(?:\s+(?:"[^"\r\n]*"|/d\s*(?:"[^"\r\n]*"|[^\s"]+)|/[a-z0-9]+(?![\w:-])))*\s+(?:"(?:[^"\r\n]*[\\/])?(?:{{PS|k}}|{{PSKern}}|cmd|{{SkriptW}}|{{SkriptC}}|{{HtmlHost}})(?:\.exe)?"|(?:[^\s"|&<>]*[\\/])?(?:{{PS|k}}|{{PSKern}}|cmd|{{SkriptW}}|{{SkriptC}}|{{HtmlHost}})(?:\.exe)?)(?=\s|$|[&|;)])' @('/min') 'startet eine Shell oder einen Skript-Host minimiert (start /min, die Shell ist das gestartete Programm)'
    & $add 'aufgabe-verdaechtig' 15 '(?<cmd>\b{{AufgCmd}}(?:\.exe)?\b[^\r\n]{0,2000})|(?<ps>\b{{AufgNeu|k}}action\b[^\r\n]{0,2000})' @('{{AufgCmd}}', '{{AufgNeu|k}}action') 'geplante Aufgabe laeuft jede Minute oder startet ein Programm aus einem Ablageort (AppData, Temp, Downloads ...)'
    & $add 'download-starten' 30 '(?:\b(?:{{LaderC}}|{{LaderW}}|{{WebAnfKurz}}|{{RestAnfKurz}}|{{WebAnf|k}}|{{RestAnf|k}})(?:\.exe)?\b[^|;&\r\n]{0,400}?\s(?:-[a-z]*o|--output(?:-document)?|-ou(?:t(?:f(?:i(?:l(?:e)?)?)?)?)?)(?:\s+|[=:])|\b{{LaderW}}(?:\.exe)?\b(?:\s+-[a-z-]+)*\s+(?=["'']?(?:https?|ftp)://)|\.{{DlDatei|k}}(?:task)?(?:async)?\s*\(\s*(?:"[^"\r\n]*"|''[^''\r\n]*''|[^,()\r\n]{1,400})\s*,\s*|\b{{BitsCmd}}(?:\.exe)?\b[^\r\n|&]{0,300}?\s/transfer\b[^\r\n|&]{0,300}?["'']?(?:https?|ftp)://[^\s"'']+["'']?\s+|\b{{BitsPs|k}}\b[^\r\n|;]{0,300}?(?:\s-dest[a-z]*(?:\s+|:)|["'']?(?:https?|ftp)://[^\s"'']+["'']?\s+(?![-/]))|\b{{ZertWerkz}}(?:\.exe)?\b[^\r\n|&]{0,300}?[-/]{{ZertZwischen}}\b[^\r\n|&]{0,300}?["'']?(?:https?|ftp)://[^\s"'']+["'']?\s+)(?<ziel>"[^"\r\n]+"|''[^''\r\n]+''|[^\s"'';&|)]+)' @('{{LaderC}}', '{{LaderW}}', '{{WebAnfKurz}}', '{{RestAnfKurz}}', '{{WebAnf|k}}', '{{RestAnf|k}}', '{{DlDatei|k}}', '{{BitsCmd}}', '{{BitsPs|k}}', '{{ZertWerkz}}') 'laedt eine Datei herunter UND startet sie'
    & $add 'zeichencode-kette' 20 '\b{{ZeichenCode}}\s*(?:\.\s*(?:apply|call)\s*\(\s*[^,()\r\n]{1,40},\s*|\(\s*(?:\.\.\.\s*)?)\[?\s*(?<z>(?:0x[0-9a-f]{1,4}|\d{1,6})(?:\s*,\s*(?:0x[0-9a-f]{1,4}|\d{1,6})){10,})' @('{{ZeichenCode|k}}') 'setzt Text aus vielen Zeichencodes zusammen ({{ZeichenCode}})'
    & $add 'hex-zeichenkette' 20 '(?:\\x[0-9a-f]{2}|\\u00[0-9a-f]{2}|\\u\{0*[0-9a-f]{1,2}\}){10,}' @('\x', '\u') 'lange Zeichenkette aus Hex-Codes (\x..)'
    & $add '{{JsAusf}}-aufruf' 5 '(?<![\w$.])(?:{{JsAusf}}\s*\(|(?:new\s+)?Function\s*\()' @('{{JsAusf}}', 'Function') 'fuehrt zusammengesetzten Text als Programmcode aus ({{JsAusf}}/Function)' -GrossKlein -NurMit @('zeichencode-kette', 'hex-zeichenkette', 'char-obfuskation')
    & $add 'aufruf-zusammengesetzt' 20 '(?:^|[\s;|({=])[&.]\s*\$?\(\s*(?:["''][^"''\r\n]{0,40}["'']\s*(?:\+|-f\b|-join\b)|-join\b|\[string\]::(?:join|concat)\s*\(|\(?\s*(?:gcm|get-command|get-alias|gal)\b[^)\r\n]{0,60}[*?])' @('(') 'ruft einen Befehl ueber einen zusammengesetzten Namen auf (Verschleierung)'
    & $add 'cmd-caret' 15 '[A-Za-z0-9]+(?:\^[A-Za-z0-9]+)+' @('^') 'mit ^ zerhackte Woerter (Verschleierung fuer cmd.exe)'
    & $add 'cmd-teilstring' 20 $script:WaechterCmdAusdruckMuster @('%', '!') 'setzt Befehle Zeichen fuer Zeichen aus Teilen von Variablen zusammen (%NAME:~n,m%, Verschleierung fuer cmd.exe)'
    & $add '{{PS|k}}' 2 '\b(?:{{PS|k}}|{{PSKern}})(?:\.exe)?\b' @('{{PS|k}}', '{{PSKern}}') '{{PS}}-Aufruf'
    $script:WaechterIndikatoren = $liste.ToArray()

    $script:WaechterKombis = @(
        @{ Name = 'kombi-versteckt-kodiert'; Bonus = 20; Alle = @(@('{{FensterVersteckt|k}}', 'vbs-versteckt', '{{KonsHost}}-{{KonsKopflos}}'), @('{{KodiertBefehl|k}}', '{{B64Text}}', 'base64-blob', 'base64-dekodieren')); Beschreibung = 'unsichtbar UND kodiert' }
        @{ Name = 'kombi-download-ausfuehren'; Bonus = 25; Alle = @(@('download', '{{WebKl|k}}', 'webrequest', 'bits', 'pipe-shell', 'paste-dienst', 'ip-url', 'github-raw', '{{ZertWerkz}}', 'download-starten'), @('{{TextAusfKurz}}', '{{Skriptblock|k}}-create', 'pipe-{{TextAusfKurz}}', 'assembly-laden', '{{HtmlHost}}', 'pipe-shell', 'download-starten', 'aufruf-zusammengesetzt')); Beschreibung = 'laedt Code herunter UND fuehrt ihn aus' }
        @{ Name = 'kombi-kodiert-ausfuehren'; Bonus = 20; Alle = @(@('{{B64Text}}', '{{KodiertBefehl|k}}', 'base64-dekodieren'), @('{{TextAusfKurz}}', '{{Skriptblock|k}}-create', 'assembly-laden', 'aufruf-zusammengesetzt')); Beschreibung = 'dekodiert Text UND fuehrt ihn aus' }
        @{ Name = 'kombi-{{MaschCode}}'; Bonus = 30; Alle = @(@('speicher-injektion'), @('thread-start', '{{SpeicherSchreib|k}}', 'funktionszeiger')); Beschreibung = 'startet Maschinencode direkt im Speicher' }
        @{ Name = 'kombi-xor-{{Masch|k}}'; Bonus = 20; Alle = @(@('xor'), @('{{Masch|k}}')); Beschreibung = 'entschluesselt Nutzlast mit der {{Masch}}' }
        @{ Name = 'kombi-registry-payload'; Bonus = 25; Alle = @(@('registry-lesen', 'environment-lesen'), @('{{B64Text}}', 'base64-dekodieren'), @('{{TextAusfKurz}}', '{{Skriptblock|k}}-create')); Beschreibung = 'liest versteckten Code aus der Registry und fuehrt ihn aus (dateilos)' }
        @{ Name = 'kombi-{{KonsHost}}-shell'; Bonus = 15; Alle = @(@('{{KonsHost}}-{{KonsKopflos}}'), @('{{PS|k}}', 'skripthost', '{{HtmlHost}}')); Beschreibung = 'unsichtbare Konsole startet Skript-Interpreter' }
        @{ Name = 'kombi-exfiltration'; Bonus = 30; Alle = @(@('discord-webhook', 'telegram-bot'), @('browserdaten', 'discord-token')); Beschreibung = 'stiehlt Zugangsdaten und sendet sie weg' }
        @{ Name = 'kombi-wmi-skript'; Bonus = 15; Alle = @(@('prozess-wmi'), @('{{FensterVersteckt|k}}', '{{KodiertBefehl|k}}', '{{PS|k}}', 'skripthost', '{{HtmlHost}}', 'vbs-versteckt')); Beschreibung = 'startet ueber WMI einen Skript-Interpreter oder einen versteckten/kodierten Befehl' }
        @{ Name = 'kombi-kette-ausfuehren'; Bonus = 15; Alle = @(@('zeichencode-kette', 'hex-zeichenkette', 'char-obfuskation'), @('{{JsAusf}}-aufruf', '{{TextAusfKurz}}', '{{Skriptblock|k}}-create', 'aufruf-zusammengesetzt')); Beschreibung = 'setzt Code aus Zeichencodes zusammen UND fuehrt ihn aus' }
    )
    foreach ($k in $script:WaechterKombis) {
        $k.Name = ConvertFrom-WaechterPlatzhalter $k.Name
        $k.Beschreibung = ConvertFrom-WaechterPlatzhalter $k.Beschreibung
        $k.Alle = @(foreach ($gruppe in $k.Alle) { , [string[]]@(foreach ($n in $gruppe) { ConvertFrom-WaechterPlatzhalter $n }) })
    }
    $script:WaechterBase64Ausnahme = New-WaechterRegex -Muster '(?:data:(?:image|font|application/(?:x-)?font[a-z-]*|application/octet-stream)[^,]{0,40},|--(?:gpu-preferences|field-trial-handle|mojo-platform-channel-handle|variations-seed-version|metrics-shmem-handle|enable-features|disable-features|force-fieldtrials|force-fieldtrial-params)=|integrity["'']?\s*[:=]\s*["'']?sha(?:256|384|512)-)$'
    $script:WaechterUnsichtbarRegex = New-WaechterRegex -Muster $script:WaechterUnsichtbarMuster -MitGrossKlein
    $script:WaechterStarterRegex = New-WaechterRegex -Muster (ConvertFrom-WaechterPlatzhalter '^(?:[&.]|(?:[&.]\s*)?(?:start|call|saps|ii|invoke-item|{{ProzStart|k}}|["'']?(?:[^\s"'']*[\\/])?(?:{{DllStart}}|{{DllReg}}|{{Msi}}|{{SkriptW}}|{{SkriptC}}|{{HtmlHost}}|{{PS|k}}|{{PSKern}}|explorer|(?:ba|z|da)?sh)(?:\.exe)?["'']?)(?:\s+(?:"[^"]*"|''[^'']*''|[^\s"'']+))*)$')
    $script:WaechterAufgabeCreateRegex = New-WaechterRegex -Muster '\s[-/]create\b'
    $script:WaechterAufgabeMinuteRegex = New-WaechterRegex -Muster '\s[-/]sc\s+["'']?minute\b'
    $script:WaechterAufgabeTrRegex = New-WaechterRegex -Muster '\s[-/]tr\s+(?<w>"(?:\\"|[^"\r\n])*"|''[^''\r\n]*''|[^\s"'']+)'
    $script:WaechterAufgabeAktionRegex = New-WaechterRegex -Muster '\s-(?:e(?:x(?:e(?:c(?:u(?:t(?:e)?)?)?)?)?)?|a(?:r(?:g(?:u(?:m(?:e(?:n(?:t)?)?)?)?)?)?)?)(?:\s+|:)(?<w>"[^"\r\n]*"|''[^''\r\n]*''|[^\s"'';)]+)'
    $script:WaechterPfadTokenRegex = New-WaechterRegex -Muster '"(?<p>[^"\r\n]*)"|''(?<p>[^''\r\n]*)''|(?<p>[^\s"'']+)'
    $script:WaechterHexCodeRegex = New-WaechterRegex -Muster '\\(?:x|u00|u\{0*)(?<h>[0-9a-f]{1,2})'
}

function Test-WaechterPrivateIp {
    param([int[]]$Oktette)
    if ($Oktette.Count -ne 4) { return $false }
    $a = $Oktette[0]; $b = $Oktette[1]
    if ($a -eq 127 -or $a -eq 10 -or $a -eq 0) { return $true }
    if ($a -eq 192 -and $b -eq 168) { return $true }
    if ($a -eq 172 -and $b -ge 16 -and $b -le 31) { return $true }
    if ($a -eq 169 -and $b -eq 254) { return $true }
    return $false
}

$script:WaechterCmdNameMuster = '[A-Za-z0-9_#$@.\-]{1,64}(?:\(x86\))?'
$script:WaechterCmdAusdruckMuster = '%%|%~[A-Za-z]*(?:\$[^:%\r\n]*:)?[0-9]|%[0-9*]|%(?<n>' + $script:WaechterCmdNameMuster + ')(?::~(?<a>-?[0-9]{1,9})(?:,(?<b>-?[0-9]{1,9}))?|:(?<s>[^%=\r\n]*)=(?<r>[^%\r\n]*)|:[^%\r\n]*)?%|!(?<n>' + $script:WaechterCmdNameMuster + ')(?::~(?<a>-?[0-9]{1,9})(?:,(?<b>-?[0-9]{1,9}))?|:(?<s>[^!=\r\n]*)=(?<r>[^!\r\n]*)|:[^!\r\n]*)?!'
$script:WaechterCmdInnenRegex = New-WaechterRegex -MitGrossKlein -Muster '\A(?<n>[^:]+)(?::~(?<a>-?[0-9]{1,9})(?:,(?<b>-?[0-9]{1,9}))?|:(?<s>[^=]*)=(?<r>[^\r\n]*))\z'
$script:WaechterCmdFesteWerte = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterCmdFesteWerte['COMSPEC'] = 'C:\WINDOWS\system32\cmd.exe'
$script:WaechterCmdFesteWerte['SystemRoot'] = 'C:\WINDOWS'
$script:WaechterCmdFesteWerte['windir'] = 'C:\WINDOWS'
$script:WaechterCmdFesteWerte['ProgramFiles'] = 'C:\Program Files'
$script:WaechterCmdFesteWerte['PUBLIC'] = 'C:\Users\Public'
$script:WaechterCmdDynamisch = [System.Collections.Generic.HashSet[string]]::new([string[]]@('DATE', 'TIME', 'CD', 'RANDOM', 'ERRORLEVEL', 'CMDCMDLINE', 'CMDEXTVERSION'), [System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterCmdStandardNamen = [System.Collections.Generic.HashSet[string]]::new([string[]]@('COMSPEC', 'SystemRoot', 'windir', 'SystemDrive', 'ProgramData', 'ALLUSERSPROFILE', 'PUBLIC', 'ProgramFiles', 'ProgramFiles(x86)', 'ProgramW6432', 'CommonProgramFiles', 'CommonProgramFiles(x86)', 'CommonProgramW6432', 'PATHEXT', 'PATH', 'OS', 'PROCESSOR_ARCHITECTURE', 'APPDATA', 'LOCALAPPDATA', 'USERPROFILE', 'TEMP', 'TMP', 'HOMEDRIVE', 'HOMEPATH', 'PSModulePath'), [System.StringComparer]::OrdinalIgnoreCase)
$script:WaechterAlnumRegex = New-WaechterRegex -Muster '[A-Za-z0-9]'
$script:WaechterCmdSetKetteRegex = New-WaechterRegex -Muster '(?<![\w.$-])set\s[^\r\n&|]*[&|]+\s*[@(]*\s*set\s'
$script:WaechterCmdCallRegex = New-WaechterRegex -Muster '(?<![\w.$-])call\s+(?:set\s|%(?![~%0-9*])|!)'
$script:WaechterCmdAusdruckRegex = New-WaechterRegex -Muster $script:WaechterCmdAusdruckMuster

$script:WaechterBewertungRegex = New-WaechterRegex -Muster ('`(?=[A-Za-z])|[''"]\s*\+\s*[''"]|&(?<e>quot|apos|amp|lt|gt|#[0-9]{1,7}|#x[0-9a-f]{1,6});|\^\^|\^(?=[A-Za-z0-9])|\^\r?\n|' + $script:WaechterCmdAusdruckMuster)
$script:WaechterBewertungZeichen = [char[]]@([char]96, [char]43, [char]38, [char]94)
$script:WaechterXmlZeichen = @{ quot = [char]34; apos = [char]39; amp = [char]38; lt = [char]60; gt = [char]62 }
$script:WaechterImOriginal = [System.Collections.Generic.HashSet[string]]::new([string[]]@('aufruf-zusammengesetzt', 'unsichtbare-zeichen', 'cmd-caret', 'cmd-teilstring'), [System.StringComparer]::Ordinal)
$script:WaechterBerechnet = [System.Collections.Generic.HashSet[string]]::new([string[]]@('dll-tarnung', 'aufgabe-verdaechtig', 'download-starten', 'zeichencode-kette', 'hex-zeichenkette'), [System.StringComparer]::Ordinal)
$script:WaechterAnweisungTrenner = [char[]]@([char]59, [char]38, [char]124, [char]13, [char]10, [char]123, [char]125)
$script:WaechterVariableRegex = New-WaechterRegex -Muster '^\$(?:\{[^{}]+\}|[\w:]+)$'
$script:WaechterLetztesWortRegex = New-WaechterRegex -Muster '\S*$'
$script:WaechterUrlAnfangRegex = New-WaechterRegex -Muster '^(?:https?|ftp)://'
$script:WaechterCmdSchalterMuster = '(?<!/)(?://)*/[CcKkRr]'
$script:WaechterCmdSchalterRegex = New-WaechterRegex -Muster $script:WaechterCmdSchalterMuster -MitGrossKlein
$script:WaechterCmdWortRegex = New-WaechterRegex -Muster '(?:^|[\x20\t\r\n"''({&|;,=@\\/])[Cc][Mm][Dd](?:\.[Ee][Xx][Ee])?(?=["''\x20\t/,;=]|\z)' -MitGrossKlein
$script:WaechterCmdAnfangRegex = New-WaechterRegex -Muster '^(?:[&.]\s*)?["'']?(?:[^\s"'']*[\\/])?[Cc][Mm][Dd](?:\.[Ee][Xx][Ee])?["'']?(?=[\s"''/,;=]|\z)' -MitGrossKlein
$script:WaechterBefehlBenutzerVarRegex = New-WaechterRegex -Muster '^(?:%(?:appdata|localappdata|temp|tmp|userprofile|public|programdata|onedrive|(?:homedrive%%)?homepath)%|\$env:(?:appdata|localappdata|temp|tmp|userprofile|public|programdata|onedrive|homepath)\b|\$\{env:(?:appdata|localappdata|temp|tmp|userprofile|public|programdata|onedrive|homepath)\}|~[\\/])'
$script:WaechterBefehlAblageVarRegex = New-WaechterRegex -Muster '^(?:%(?:appdata|localappdata|temp|tmp|public)%|%(?:userprofile|(?:homedrive%%)?homepath)%[\\/](?:appdata|downloads)(?:[\\/]|$)|\$env:(?:appdata|localappdata|temp|tmp|public)\b|\$\{env:(?:appdata|localappdata|temp|tmp|public)\}|\$env:userprofile[\\/](?:appdata|downloads)(?:[\\/]|$)|~[\\/](?:appdata|downloads)(?:[\\/]|$))'
$script:WaechterPeEndungen = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.exe', '.dll', '.sys', '.ocx', '.cpl', '.scr', '.com', '.pif', '.drv', '.efi', '.mui', '.ax', '.acm', '.tsp', '.node', '.pyd', '.winmd', '.xll', '.wll', '.ime', '.tlb', '.mun', '.api', '.bpl', '.fon', '.msstyles'), [System.StringComparer]::OrdinalIgnoreCase)

function Resolve-WaechterCmdAusdruck {
    param([Parameter(Mandatory = $true)][System.Text.RegularExpressions.Match]$Match, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Wert)
    $stil = [System.Globalization.NumberStyles]::AllowLeadingSign
    $kultur = [System.Globalization.CultureInfo]::InvariantCulture
    $a = $Match.Groups['a']
    if ($a.Success) {
        $n = [long]$Wert.Length
        $s = [long]0
        if (-not [long]::TryParse($a.Value, $stil, $kultur, [ref]$s)) { return $null }
        if ($s -lt 0) { $s = $n + $s; if ($s -lt 0) { $s = [long]0 } }
        if ($s -gt $n) { $s = $n }
        $ende = $n
        $b = $Match.Groups['b']
        if ($b.Success) {
            $l = [long]0
            if (-not [long]::TryParse($b.Value, $stil, $kultur, [ref]$l)) { return $null }
            if ($l -lt 0) { $ende = $n + $l } elseif (($s + $l) -lt $n) { $ende = $s + $l }
        }
        if ($ende -le $s) { return '' }
        return $Wert.Substring([int]$s, [int]($ende - $s))
    }
    $such = $Match.Groups['s']
    if ($such.Success) {
        $alt = $such.Value
        $neu = $Match.Groups['r'].Value
        $bisZuerst = $false
        if ($alt.Length -gt 0 -and [int]$alt[0] -eq 42) { $bisZuerst = $true; $alt = $alt.Substring(1) }
        if ($alt.Length -eq 0) { return $null }
        $oi = [System.StringComparison]::OrdinalIgnoreCase
        $i = $Wert.IndexOf($alt, $oi)
        if ($bisZuerst) {
            if ($i -lt 0) { return $Wert }
            return ($neu + $Wert.Substring($i + $alt.Length))
        }
        $sb = [System.Text.StringBuilder]::new($Wert.Length)
        $pos = 0
        while ($i -ge 0) {
            [void]$sb.Append($Wert, $pos, $i - $pos).Append($neu)
            $pos = $i + $alt.Length
            $i = $Wert.IndexOf($alt, $pos, $oi)
        }
        [void]$sb.Append($Wert, $pos, $Wert.Length - $pos)
        return $sb.ToString()
    }
    if ($Match.Value.IndexOf([char]58) -ge 0) { return $null }
    return $Wert
}

function Get-WaechterBewertungsKopie {
    param([AllowNull()][AllowEmptyString()][string]$Text)
    $erg = [pscustomobject]@{ Text = $Text; Geaendert = $false; KopieStart = $null; OrigStart = $null; OrigLaenge = $null; Ersatz = $null }
    if ([string]::IsNullOrEmpty($Text)) { return $erg }
    if ($Text.IndexOfAny($script:WaechterBewertungZeichen) -lt 0 -and ($Text.IndexOf([char]58) -lt 0 -or ($Text.IndexOf([char]37) -lt 0 -and $Text.IndexOf([char]33) -lt 0))) { return $erg }
    $treffer = $script:WaechterBewertungRegex.Matches($Text)
    if ($treffer.Count -eq 0) { return $erg }
    $sb = [System.Text.StringBuilder]::new($Text.Length)
    $ks = [System.Collections.Generic.List[int]]::new()
    $os = [System.Collections.Generic.List[int]]::new()
    $ol = [System.Collections.Generic.List[int]]::new()
    $er = [System.Collections.Generic.List[bool]]::new()
    $pos = 0
    $geaendert = $false
    foreach ($m in $treffer) {
        $ersatz = ''
        $erstes = [int]$m.Value[0]
        $e = $m.Groups['e']
        if ($e.Success) {
            $zeichen = $null
            $name = $e.Value.ToLowerInvariant()
            if ($script:WaechterXmlZeichen.ContainsKey($name)) { $zeichen = [char]$script:WaechterXmlZeichen[$name] }
            else {
                $wert = -1
                try {
                    if ($name.StartsWith('#x', [System.StringComparison]::Ordinal)) { $wert = [Convert]::ToInt32($name.Substring(2), 16) }
                    else { $wert = [int]::Parse($name.Substring(1), [System.Globalization.CultureInfo]::InvariantCulture) }
                } catch { $wert = -1 }
                if (($wert -ge 32 -and $wert -le 126) -or $wert -eq 9 -or $wert -eq 10 -or $wert -eq 13) { $zeichen = [char]$wert }
            }
            if ($null -eq $zeichen) { continue }
            $ersatz = [string]$zeichen
        } elseif ($erstes -eq 37 -or $erstes -eq 33) {
            $ersatz = $null
            $n = $m.Groups['n']
            $fest = $null
            if ($n.Success -and ($m.Groups['a'].Success -or $m.Groups['s'].Success) -and $script:WaechterCmdFesteWerte.TryGetValue($n.Value, [ref]$fest)) {
                $ersatz = Resolve-WaechterCmdAusdruck -Match $m -Wert $fest
            }
            if ($null -eq $ersatz) { continue }
        } elseif ($m.Length -eq 2 -and [int]$m.Value[1] -eq 94) {
            $ersatz = '^'
        }
        if ($m.Index -gt $pos) { $ks.Add($sb.Length); $os.Add($pos); $ol.Add($m.Index - $pos); $er.Add($false); [void]$sb.Append($Text, $pos, $m.Index - $pos) }
        if ($ersatz.Length -gt 0) { $ks.Add($sb.Length); $os.Add($m.Index); $ol.Add($m.Length); $er.Add($true); [void]$sb.Append($ersatz) }
        $pos = $m.Index + $m.Length
        $geaendert = $true
    }
    if (-not $geaendert) { return $erg }
    if ($pos -lt $Text.Length) { $ks.Add($sb.Length); $os.Add($pos); $ol.Add($Text.Length - $pos); $er.Add($false); [void]$sb.Append($Text, $pos, $Text.Length - $pos) }
    $erg.Text = $sb.ToString()
    $erg.Geaendert = $true
    $erg.KopieStart = [int[]]$ks.ToArray()
    $erg.OrigStart = [int[]]$os.ToArray()
    $erg.OrigLaenge = [int[]]$ol.ToArray()
    $erg.Ersatz = [bool[]]$er.ToArray()
    return $erg
}

function Get-WaechterOriginalAusschnitt {
    param([Parameter(Mandatory = $true)][psobject]$Kopie, [AllowEmptyString()][string]$Original, [int]$Index, [int]$Laenge)
    if (-not $Kopie.Geaendert) { return $Original.Substring($Index, $Laenge) }
    $abschnitt = {
        param([int]$k)
        $i = [Array]::BinarySearch([int[]]$Kopie.KopieStart, $k)
        if ($i -lt 0) { $i = (-bnot $i) - 1 }
        if ($i -lt 0) { $i = 0 }
        return $i
    }
    $i = & $abschnitt $Index
    $von = [int]$Kopie.OrigStart[$i]
    if (-not $Kopie.Ersatz[$i]) { $von += $Index - [int]$Kopie.KopieStart[$i] }
    $bis = $von
    if ($Laenge -gt 0) {
        $j = & $abschnitt ($Index + $Laenge - 1)
        if ($Kopie.Ersatz[$j]) { $bis = [int]$Kopie.OrigStart[$j] + [int]$Kopie.OrigLaenge[$j] }
        else { $bis = [int]$Kopie.OrigStart[$j] + ($Index + $Laenge - 1 - [int]$Kopie.KopieStart[$j]) + 1 }
    }
    if ($bis -gt $Original.Length) { $bis = $Original.Length }
    if ($bis -lt $von) { $bis = $von }
    return $Original.Substring($von, $bis - $von)
}

function Test-WaechterBefehlOrt {
    param([AllowNull()][string]$Pfad, [switch]$Ablage)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    $p = $Pfad.Trim($script:WaechterAsciiLeerraum).Trim([char]34, [char]39)
    if ($p.Length -eq 0) { return $false }
    if ($Ablage) { if ($script:WaechterBefehlAblageVarRegex.IsMatch($p)) { return $true } }
    elseif ($script:WaechterBefehlBenutzerVarRegex.IsMatch($p)) { return $true }
    if ($p.IndexOf([char]'%') -ge 0 -or $p.IndexOf([char]'$') -ge 0) { return $false }
    try {
        if ($Ablage) { return [bool](Test-WaechterAblagePfad -Pfad $p -Datei) }
        return [bool](Test-WaechterBenutzerPfad $p)
    } catch {
        if (Test-WaechterZeitlimitFehler $_) { throw }
        return $false
    }
}

function Test-WaechterBefehlAblageInhalt {
    param([AllowNull()][string]$Wert)
    if ([string]::IsNullOrWhiteSpace($Wert)) { return $false }
    $n = 0
    foreach ($m in $script:WaechterPfadTokenRegex.Matches($Wert)) {
        $n++
        if ($n -gt 20) { break }
        $p = $m.Groups['p'].Value
        if ($p.Length -lt 3) { continue }
        if ($p.IndexOf([char]'\') -lt 0 -and $p.IndexOf([char]'/') -lt 0 -and $p[0] -ne [char]'%' -and $p[0] -ne [char]'$' -and $p[0] -ne [char]'~') { continue }
        if (Test-WaechterBefehlOrt -Pfad $p -Ablage) { return $true }
    }
    return $false
}

function Find-WaechterAufgabeStelle {
    param([Parameter(Mandatory = $true)][System.Text.RegularExpressions.Match]$Match)
    $teil = $Match.Value
    $ohneHuelle = {
        param([string]$w)
        if ($w.Length -ge 2 -and ($w[0] -ceq [char]34 -or $w[0] -ceq [char]39) -and $w[$w.Length - 1] -ceq $w[0]) { $w = $w.Substring(1, $w.Length - 2) }
        return $w
    }
    if ($Match.Groups['cmd'].Success) {
        if (-not $script:WaechterAufgabeCreateRegex.IsMatch($teil)) { return $null }
        $mm = $script:WaechterAufgabeMinuteRegex.Match($teil)
        if ($mm.Success) { return [pscustomobject]@{ Index = $Match.Index + $mm.Index; Length = $mm.Length } }
        $tr = $script:WaechterAufgabeTrRegex.Match($teil)
        if ($tr.Success) {
            $w = ([string](& $ohneHuelle $tr.Groups['w'].Value)).Replace('\"', '"')
            if (Test-WaechterBefehlAblageInhalt -Wert $w) { return [pscustomobject]@{ Index = $Match.Index + $tr.Index; Length = $tr.Length } }
        }
        return $null
    }
    foreach ($a in $script:WaechterAufgabeAktionRegex.Matches($teil)) {
        if (Test-WaechterBefehlAblageInhalt -Wert ([string](& $ohneHuelle $a.Groups['w'].Value))) { return [pscustomobject]@{ Index = $Match.Index + $a.Index; Length = $a.Length } }
    }
    return $null
}

function Test-WaechterCmdBefehl {
    param([AllowNull()][string]$Befehl, [AllowNull()][string]$Programm)
    if ([string]::IsNullOrWhiteSpace($Befehl)) { return $false }
    $start = -1
    if (-not [string]::IsNullOrEmpty($Programm)) {
        $name = $Programm.Substring($Programm.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
        if ([string]::Equals($name, 'cmd.exe', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($name, 'cmd', [System.StringComparison]::OrdinalIgnoreCase)) { $start = 0 }
    }
    if ($start -lt 0) {
        $m = $script:WaechterCmdWortRegex.Match($Befehl)
        if (-not $m.Success) { return $false }
        $start = $m.Index + $m.Length
        if ($start -ge $Befehl.Length -or $Befehl[$start] -ne [char]'/') { $start = $m.Index }
    }
    return $script:WaechterCmdSchalterRegex.Match($Befehl, $start).Success
}

function Find-WaechterDownloadStart {
    param([AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][System.Text.RegularExpressions.Match]$Match)
    $ziel = $Match.Groups['ziel'].Value.Trim([char]34, [char]39)
    if ($ziel.Length -eq 0 -or [string]::Equals($ziel, '-', [System.StringComparison]::Ordinal)) { return $null }
    $istVariable = $script:WaechterVariableRegex.IsMatch($ziel)
    $muster = $null
    if ($istVariable) {
        $muster = '(?<![\w$])' + [regex]::Escape($ziel) + '(?![\w:])'
    } else {
        if ($script:WaechterUrlAnfangRegex.IsMatch($ziel)) {
            $q = $ziel.IndexOfAny([char[]]@([char]'?', [char]'#'))
            if ($q -ge 0) { $ziel = $ziel.Substring(0, $q) }
        }
        $blatt = $ziel.Substring($ziel.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
        if ($blatt.Length -lt 2) { return $null }
        $muster = '(?<![^\\/\s"''=(:])' + [regex]::Escape($blatt) + '(?![^\s"'',;&|)}<>])'
    }
    $rx = [System.Text.RegularExpressions.Regex]::new($muster, ([System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant), $script:WaechterRegexZeitlimit)
    $n = 0
    foreach ($s in $rx.Matches($Text, $Match.Index + $Match.Length)) {
        $n++
        if ($n -gt 20) { break }
        $t = -1
        if ($s.Index -gt 0) { $t = $Text.LastIndexOfAny($script:WaechterAnweisungTrenner, $s.Index - 1) }
        $stueck = $Text.Substring($t + 1, $s.Index - $t - 1)
        if ((($stueck.Length - $stueck.Replace([string][char]34, '').Length) % 2) -eq 1) { $stueck = $stueck.Substring(0, $stueck.LastIndexOf([char]34)) }
        elseif ((($stueck.Length - $stueck.Replace([string][char]39, '').Length) % 2) -eq 1) { $stueck = $stueck.Substring(0, $stueck.LastIndexOf([char]39)) }
        else { $stueck = $script:WaechterLetztesWortRegex.Replace($stueck, '', 1) }
        $stueck = $stueck.Trim($script:WaechterAsciiLeerraum)
        $start = $false
        if ($stueck.Length -eq 0) { $start = ((-not $istVariable) -or ($t -ge 0 -and $Text[$t] -ceq [char]'&')) }
        elseif ($script:WaechterStarterRegex.IsMatch($stueck)) { $start = $true }
        else { $start = ($script:WaechterCmdAnfangRegex.IsMatch($stueck) -and (Test-WaechterCmdBefehl -Befehl $stueck)) }
        if ($start) { return [pscustomobject]@{ Index = $Match.Index; Length = $s.Index + $s.Length - $Match.Index } }
    }
    return $null
}

function Find-WaechterBefehlFund {
    param([Parameter(Mandatory = $true)][string]$Name, [AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][System.Text.RegularExpressions.Regex]$Regex)
    $ord = [System.StringComparison]::Ordinal
    $anzahl = 0
    foreach ($m in $Regex.Matches($Text)) {
        $anzahl++
        if ($anzahl -gt 20) { break }
        if ([string]::Equals($Name, 'dll-tarnung', $ord)) {
            if ($script:WaechterPeEndungen.Contains('.' + $m.Groups['endung'].Value)) { continue }
            if (Test-WaechterBefehlOrt -Pfad $m.Groups['pfad'].Value) { return $m }
        } elseif ([string]::Equals($Name, 'aufgabe-verdaechtig', $ord)) {
            $f = Find-WaechterAufgabeStelle -Match $m
            if ($null -ne $f) { return $f }
        } elseif ([string]::Equals($Name, 'download-starten', $ord)) {
            $f = Find-WaechterDownloadStart -Text $Text -Match $m
            if ($null -ne $f) { return $f }
        } elseif ([string]::Equals($Name, 'zeichencode-kette', $ord)) {
            $ok = $true
            foreach ($teil in $m.Groups['z'].Value.Split([char]',')) {
                $s = $teil.Trim($script:WaechterAsciiLeerraum)
                $wert = 0
                if ($s.StartsWith('0x', [System.StringComparison]::OrdinalIgnoreCase)) { $wert = [Convert]::ToInt32($s.Substring(2), 16) }
                else { $wert = [int]::Parse($s, [System.Globalization.CultureInfo]::InvariantCulture) }
                if ($wert -lt 9 -or $wert -gt 126) { $ok = $false; break }
            }
            if ($ok) { return $m }
        } elseif ([string]::Equals($Name, 'hex-zeichenkette', $ord)) {
            $ok = $true
            foreach ($h in $script:WaechterHexCodeRegex.Matches($m.Value)) {
                $wert = [Convert]::ToInt32($h.Groups['h'].Value, 16)
                if (-not (($wert -ge 32 -and $wert -le 126) -or $wert -eq 9 -or $wert -eq 10 -or $wert -eq 13)) { $ok = $false; break }
            }
            if ($ok) { return $m }
        }
    }
    return $null
}

function Find-WaechterCmdCaret {
    param([AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][System.Text.RegularExpressions.Regex]$Regex)
    if ($Text.IndexOf([char]94) -lt 0) { return $null }
    $summe = 0
    $erstes = $null
    foreach ($m in $Regex.Matches($Text)) {
        $teile = $m.Value.Split([char]94)
        $buchstaben = 0
        $lang = $false
        foreach ($teil in $teile) {
            if ($teil.Length -ge 2) { $lang = $true }
            foreach ($c in $teil.ToCharArray()) { $v = [int]$c; if (($v -ge 65 -and $v -le 90) -or ($v -ge 97 -and $v -le 122)) { $buchstaben++ } }
        }
        $carets = $teile.Length - 1
        if ($buchstaben -lt 3 -or (-not $lang -and $carets -lt 3)) { continue }
        if ($null -eq $erstes) { $erstes = $m }
        $summe += $carets
        if ($summe -ge 3) { return $erstes }
    }
    return $null
}

function Find-WaechterCmdTeilstring {
    param([AllowEmptyString()][string]$Text, [AllowEmptyString()][string]$Kopie, [Parameter(Mandatory = $true)][System.Text.RegularExpressions.Regex]$Regex)
    if ($Text.IndexOf([char]58) -lt 0) { return $null }
    $ord = [System.StringComparison]::Ordinal
    $stil = [System.Globalization.NumberStyles]::AllowLeadingSign
    $kultur = [System.Globalization.CultureInfo]::InvariantCulture
    $anzahl = 0
    $erster = -1
    $bis = 0
    foreach ($m in $Regex.Matches($Text)) {
        $n = $m.Groups['n']
        if (-not $n.Success) { continue }
        $a = $m.Groups['a']
        $s = $m.Groups['s']
        if ((-not $a.Success -and -not $s.Success) -or $script:WaechterCmdDynamisch.Contains($n.Value)) { continue }
        $zaehlt = $false
        if ($a.Success) {
            if ($script:WaechterCmdStandardNamen.Contains($n.Value)) { $zaehlt = $true }
            else {
                $zahl = [long]0
                $b = $m.Groups['b']
                if ($b.Success) { $zaehlt = ([long]::TryParse($b.Value, $stil, $kultur, [ref]$zahl) -and $zahl -eq 1) }
                else { $zaehlt = ([long]::TryParse($a.Value, $stil, $kultur, [ref]$zahl) -and $zahl -eq -1) }
            }
        } else {
            $alt = $s.Value
            if ($alt.Length -gt 0 -and [int]$alt[0] -eq 42) { $alt = $alt.Substring(1) }
            $zaehlt = ($script:WaechterAlnumRegex.IsMatch($alt) -and -not [string]::Equals($alt, $m.Groups['r'].Value, [System.StringComparison]::OrdinalIgnoreCase))
        }
        if (-not $zaehlt) { continue }
        if ($anzahl -gt 0) {
            $i = $Text.IndexOf([char]10, $bis, $m.Index - $bis)
            while ($i -ge 0) {
                $j = $i - 1
                if ($j -ge $bis -and [int]$Text[$j] -eq 13) { $j-- }
                if ($j -lt $bis -or [int]$Text[$j] -ne 94) { $anzahl = 0; break }
                $i = $Text.IndexOf([char]10, $i + 1, $m.Index - $i - 1)
            }
        }
        if ($anzahl -eq 0) { $erster = $m.Index }
        $anzahl++
        $bis = $m.Index + $m.Length
        if ($anzahl -ge 3) {
            $mittel = ($script:WaechterCmdSetKetteRegex.IsMatch($Kopie) -or $script:WaechterCmdCallRegex.IsMatch($Kopie))
            return [pscustomobject]@{ Index = $erster; Length = ($bis - $erster); Mittel = $mittel }
        }
    }
    return $null
}

function Test-WaechterBefehl {
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Text, [int]$MaxLaenge = 1000000)
    $treffer = [System.Collections.Generic.List[object]]::new()
    $namen = [System.Collections.Generic.HashSet[string]]::new()
    $punkte = 0
    if (-not [string]::IsNullOrEmpty($Text)) {
        $orig = $Text
        if ($orig.Length -gt $MaxLaenge) { $orig = $orig.Substring(0, $MaxLaenge) }
        $kopie = Get-WaechterBewertungsKopie -Text $orig
        $t = [string]$kopie.Text
        $ord = [System.StringComparison]::Ordinal
        foreach ($ind in $script:WaechterIndikatoren) {
            $name = [string]$ind.Name
            $imOriginal = $script:WaechterImOriginal.Contains($name)
            $quelle = $t
            if ($imOriginal) { $quelle = $orig }
            if ($null -ne $ind.Vorfilter) {
                $vorhanden = $false
                foreach ($v in $ind.Vorfilter) { if ($quelle.IndexOf($v, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $vorhanden = $true; break } }
                if (-not $vorhanden) { continue }
            }
            if ($null -ne $ind.NurMit) {
                $mit = $false
                foreach ($v in $ind.NurMit) { if ($namen.Contains($v)) { $mit = $true; break } }
                if (-not $mit) { continue }
            }
            $gewicht = $ind.Gewicht
            $ausschnitt = $null
            $fund = $null
            if ([string]::Equals($name, 'ip-url', $ord)) {
                foreach ($m in $ind.Regex.Matches($t)) {
                    $okt = @([int]$m.Groups[1].Value, [int]$m.Groups[2].Value, [int]$m.Groups[3].Value, [int]$m.Groups[4].Value)
                    if (-not (Test-WaechterPrivateIp $okt)) { $fund = $m; break }
                }
            } elseif ([string]::Equals($name, 'base64-blob', $ord)) {
                if ($t.Length -lt 200) { continue }
                $laengster = 0
                foreach ($m in $ind.Regex.Matches($t)) {
                    $vorStart = [Math]::Max(0, $m.Index - 80)
                    $davor = $t.Substring($vorStart, $m.Index - $vorStart)
                    if ($script:WaechterBase64Ausnahme.IsMatch($davor)) { continue }
                    $wert = $m.Value
                    if ($wert -cmatch '^[0-9A-Fa-f]+$') { continue }
                    if (-not ($wert -cmatch '[0-9]' -and $wert -cmatch '[a-z]' -and $wert -cmatch '[A-Z]')) { continue }
                    if ($wert.Length -gt $laengster) { $laengster = $wert.Length; $fund = $m }
                }
                if ($laengster -ge 1000) { $gewicht = 25 }
            } elseif ([string]::Equals($name, 'unsichtbare-zeichen', $ord)) {
                $u = Get-WaechterUnsichtbarTreffer -Text ($orig.TrimEnd([char]0)) -Max 1
                if ($u.Count -eq 0) { continue }
                $von = [Math]::Max(0, [int]$u[0].Index - 30)
                $ausschnitt = $orig.Substring($von, [Math]::Min($orig.Length - $von, 60))
            } elseif ($script:WaechterBerechnet.Contains($name)) {
                $fund = Find-WaechterBefehlFund -Name $name -Text $t -Regex $ind.Regex
            } elseif ([string]::Equals($name, 'cmd-caret', $ord)) {
                $fund = Find-WaechterCmdCaret -Text $orig -Regex $ind.Regex
            } elseif ([string]::Equals($name, 'cmd-teilstring', $ord)) {
                $fund = Find-WaechterCmdTeilstring -Text $orig -Kopie $t -Regex $ind.Regex
                if ($null -ne $fund -and $fund.Mittel -and $gewicht -lt 25) { $gewicht = 25 }
            } else {
                $m = $ind.Regex.Match($quelle)
                if ($m.Success) { $fund = $m }
            }
            if ($null -eq $ausschnitt) {
                if ($null -eq $fund) { continue }
                if ($imOriginal -or -not $kopie.Geaendert) { $ausschnitt = $quelle.Substring($fund.Index, $fund.Length) }
                else { $ausschnitt = Get-WaechterOriginalAusschnitt -Kopie $kopie -Original $orig -Index $fund.Index -Laenge $fund.Length }
            }
            if ($namen.Add($name)) {
                $punkte += $gewicht
                $treffer.Add([pscustomobject]@{ Name = $name; Gewicht = $gewicht; Beschreibung = $ind.Beschreibung; Ausschnitt = (Get-WaechterKurztext $ausschnitt 80) })
            }
        }
        foreach ($k in $script:WaechterKombis) {
            $alleErfuellt = $true
            foreach ($gruppe in $k.Alle) {
                $eine = $false
                foreach ($n in $gruppe) { if ($namen.Contains($n)) { $eine = $true; break } }
                if (-not $eine) { $alleErfuellt = $false; break }
            }
            if ($alleErfuellt -and $namen.Add($k.Name)) {
                $punkte += $k.Bonus
                $treffer.Add([pscustomobject]@{ Name = $k.Name; Gewicht = $k.Bonus; Beschreibung = $k.Beschreibung; Ausschnitt = $null })
            }
        }
    }
    $beschreibungen = [System.Collections.Generic.List[string]]::new()
    $indikatoren = [System.Collections.Generic.List[string]]::new()
    foreach ($tr in $treffer) { $indikatoren.Add($tr.Name); $beschreibungen.Add($tr.Beschreibung) }
    return [pscustomobject]@{
        PSTypeName     = 'Waechter.Befehlsbewertung'
        Punkte         = $punkte
        Schwere        = (Get-WaechterSchwereAusPunkten $punkte)
        IstVerdaechtig = ($punkte -ge 25)
        Indikatoren    = [string[]]$indikatoren.ToArray()
        Treffer        = $treffer.ToArray()
        Beschreibung   = ($beschreibungen -join ', ')
    }
}

function Find-WaechterUnsichtbareZeichen {
    param([AllowNull()][string]$Text, [int]$Max = 50)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ([string]::IsNullOrEmpty($Text)) { return $liste.ToArray() }
    $zeile = 1; $zeilenStart = 0; $pos = 0
    $grenze = $Max; if ($grenze -gt 0) { $grenze++ }
    foreach ($tr in (Get-WaechterUnsichtbarTreffer -Text $Text -Max $grenze)) {
        $idx = [int]$tr.Index
        if ($idx -eq 0 -and [int]$Text[0] -eq 0xFEFF) { continue }
        while ($pos -lt $idx) {
            $nl = $Text.IndexOf([char]10, $pos, $idx - $pos)
            if ($nl -lt 0) { $pos = $idx; break }
            $zeile++; $zeilenStart = $nl + 1; $pos = $nl + 1
        }
        $liste.Add([pscustomobject]@{ Index = $idx; Zeile = $zeile; Spalte = ($idx - $zeilenStart + 1); Code = [string]$tr.Code })
        if ($Max -gt 0 -and $liste.Count -ge $Max) { break }
    }
    return $liste.ToArray()
}

function Get-WaechterEntropie {
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return 0.0 }
    $zaehler = New-Object 'int[]' 256
    foreach ($b in $Bytes) { $zaehler[$b]++ }
    $e = 0.0; $n = [double]$Bytes.Length
    foreach ($z in $zaehler) { if ($z -gt 0) { $p = $z / $n; $e -= $p * [Math]::Log($p, 2) } }
    return [Math]::Round($e, 2)
}

function Test-WaechterKodierterBlob {
    param([AllowNull()][string]$Text, [int]$MinLaenge = 64, [int]$MaxBytes = 16384, [switch]$Volltext)
    $erg = [pscustomobject]@{ IstKodiert = $false; Art = 'Keine'; Laenge = 0; DekodiertIstPE = $false; DekodiertText = $null; DekodiertVolltext = $null; Entropie = 0.0 }
    if ([string]::IsNullOrEmpty($Text)) { return $erg }
    if ($MaxBytes -lt 16) { $MaxBytes = 16 }
    if ($MaxBytes -gt 4194304) { $MaxBytes = 4194304 }
    $t = [regex]::Replace($Text, '\s+', '')
    if ($t.StartsWith('0x', [System.StringComparison]::OrdinalIgnoreCase)) { $t = $t.Substring(2) }
    $erg.Laenge = $t.Length
    if ($t.Length -lt $MinLaenge) { return $erg }
    $bytes = $null
    if (($t.Length % 2 -eq 0) -and ($t -match '^[0-9A-Fa-f]+$')) {
        $erg.Art = 'Hex'
        $n = [int][Math]::Min($t.Length / 2, $MaxBytes)
        try {
            $bytes = [System.Runtime.Remoting.Metadata.W3cXsd2001.SoapHexBinary]::Parse($t.Substring(0, $n * 2)).Value
        } catch {
            $bytes = New-Object byte[] $n
            for ($i = 0; $i -lt $n; $i++) { $bytes[$i] = [Convert]::ToByte($t.Substring($i * 2, 2), 16) }
        }
    } elseif (($t.Length % 4 -eq 0) -and ($t -match '^[A-Za-z0-9+/]+={0,2}$')) {
        $erg.Art = 'Base64'
        $teil = $t
        $maxZeichen = [int]([Math]::Ceiling($MaxBytes / 3.0) * 4)
        if ($teil.Length -gt $maxZeichen) { $teil = $teil.Substring(0, $maxZeichen) }
        try { $bytes = [Convert]::FromBase64CharArray($teil.ToCharArray(), 0, $teil.Length) } catch { $erg.Art = 'Keine'; return $erg }
    } else { return $erg }
    $erg.IstKodiert = $true
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0x4D -and $bytes[1] -eq 0x5A) { $erg.DekodiertIstPE = $true }
    $erg.Entropie = Get-WaechterEntropie $bytes
    $probe = [Math]::Min($bytes.Length, 2000)
    $nullen = 0; $druckbar = 0
    for ($i = 0; $i -lt $probe; $i++) {
        $b = $bytes[$i]
        if ($b -eq 0) { $nullen++ } elseif (($b -ge 32 -and $b -lt 127) -or $b -eq 9 -or $b -eq 10 -or $b -eq 13 -or $b -ge 0xC2) { $druckbar++ }
    }
    $dekodiert = $null
    if ($probe -gt 0 -and $nullen -ge ($probe * 0.4) -and ($druckbar + $nullen) -ge ($probe * 0.9)) { $dekodiert = [System.Text.Encoding]::Unicode.GetString($bytes) }
    elseif ($probe -gt 0 -and $druckbar -ge ($probe * 0.9)) { $dekodiert = [System.Text.Encoding]::UTF8.GetString($bytes) }
    if ($null -ne $dekodiert) {
        $erg.DekodiertText = Get-WaechterKurztext $dekodiert 300
        if ($Volltext) { $erg.DekodiertVolltext = $dekodiert }
    }
    return $erg
}

function Get-WaechterPEInfo {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $erg = [pscustomobject]@{ Pfad = $Pfad; IstPE = $false; HatMZ = $false; IstDll = $false; Ist64Bit = $false; Groesse = [long]0; Fehler = $null
        NichtGeprueft = $false; Grund = $null }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad
    if (-not $pr.Ok -and [string]::Equals([string]$pr.Art, 'Ungueltig', [System.StringComparison]::Ordinal)) { $erg.Fehler = $script:WaechterKeinPfadText; return $erg }
    $sperre = Get-WaechterSperrGrund $pr
    if ($null -ne $sperre) { $erg.NichtGeprueft = $true; $erg.Grund = $sperre; $erg.Fehler = $sperre; return $erg }
    try {
        $fs = [System.IO.File]::Open($pr.Normiert, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        try {
            $erg.Groesse = $fs.Length
            if ($fs.Length -lt 64) { return $erg }
            $kopf = New-Object byte[] 64
            $gelesen = $fs.Read($kopf, 0, 64)
            if ($gelesen -lt 64 -or $kopf[0] -ne 0x4D -or $kopf[1] -ne 0x5A) { return $erg }
            $erg.HatMZ = $true
            $lfanew = [BitConverter]::ToInt32($kopf, 0x3C)
            if ($lfanew -lt 64 -or $lfanew -gt 65536 -or ($lfanew + 24) -gt $fs.Length) { return $erg }
            [void]$fs.Seek($lfanew, [System.IO.SeekOrigin]::Begin)
            $pe = New-Object byte[] 24
            if ($fs.Read($pe, 0, 24) -lt 24) { return $erg }
            if ($pe[0] -eq 0x50 -and $pe[1] -eq 0x45 -and $pe[2] -eq 0 -and $pe[3] -eq 0) {
                $erg.IstPE = $true
                $maschine = [BitConverter]::ToUInt16($pe, 4)
                $erg.Ist64Bit = ($maschine -eq 0x8664 -or $maschine -eq 0xAA64)
                $merkmale = [BitConverter]::ToUInt16($pe, 22)
                $erg.IstDll = (($merkmale -band 0x2000) -ne 0)
            }
        } finally { $fs.Dispose() }
    } catch { $erg.Fehler = $_.Exception.Message }
    return $erg
}

function Test-WaechterPEDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    return [bool](Get-WaechterPEInfo -Pfad $Pfad).IstPE
}

$script:WaechterBekannteHersteller = New-WaechterRegex -Muster '(?:CN|O)="?(?:Microsoft|Google|Mozilla|Discord|Valve|NVIDIA|Advanced Micro Devices|Intel|Realtek|Logitech|Anthropic|Notepad\+\+|Don HO|Oracle|Adobe|Apple|Brave Software|Opera Norway|Spotify|Epic Games|Riot Games|Razer|Corsair|Micro-Star|ASUSTeK|Dropbox|GitHub|JetBrains|Python Software Foundation|OpenJS Foundation|Node\.js Foundation|Electronic Arts|Ubisoft|Blizzard|Zoom Video|Cisco|Dell|HP Inc|Lenovo|Samsung|Malwarebytes|ESET|Bitdefender|VideoLAN|Docker|Johannes Schindelin|Mullvad|Proton|Bitwarden|AgileBits|SteelSeries|OBS Project|Rockstar Games|Overwolf|Igor Pavlov|WinRAR|win\.rar|Mozilla Corporation|AnyDesk Software GmbH)\b'

function Test-WaechterBekannterHersteller {
    param([AllowNull()][string]$Signierer)
    if ([string]::IsNullOrWhiteSpace($Signierer)) { return $false }
    $s = $Signierer
    if ($s -notmatch '(?:CN|O)=') { $s = 'CN=' + $s }
    return $script:WaechterBekannteHersteller.IsMatch($s)
}

$script:WaechterSkriptSignaturEndungen = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.ps1', '.psm1', '.psd1', '.ps1xml', '.vbs', '.js', '.wsf', '.msi', '.cat'), [System.StringComparer]::OrdinalIgnoreCase)

function Get-WaechterSignatur {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [switch]$AuchSkripte)
    $leer = [pscustomobject]@{ Pfad = $Pfad; Status = 'NichtGefunden'; StatusRoh = $null; Signierer = $null; SigniererCN = $null; Aussteller = $null; Typ = $null; IstMicrosoft = $false; IstBekannt = $false; IstGueltig = $false
        NichtGeprueft = $false; Grund = $null }
    $p = ConvertTo-WaechterNormPfad $Pfad
    if (-not $p) { return $leer }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $p
    if (-not $pr.Ok -and [string]::Equals([string]$pr.Art, 'Ungueltig', [System.StringComparison]::Ordinal)) { $leer.Pfad = $p; return $leer }
    $sperre = Get-WaechterSperrGrund $pr
    if ($null -ne $sperre) {
        $leer.Pfad = $p; $leer.Status = 'NichtGeprueft'; $leer.StatusRoh = $sperre; $leer.NichtGeprueft = $true; $leer.Grund = $sperre
        return $leer
    }
    $p = $pr.Normiert
    $fi = $null
    try { $fi = New-Object System.IO.FileInfo($p) } catch { return $leer }
    if (-not $fi.Exists) { $leer.Pfad = $p; return $leer }
    $schluessel = $p + '|' + $fi.Length + '|' + $fi.LastWriteTimeUtc.Ticks + '|' + [bool]$AuchSkripte
    if ($script:WaechterSignaturCache.ContainsKey($schluessel)) { return $script:WaechterSignaturCache[$schluessel] }
    $erg = [pscustomobject]@{ Pfad = $p; Status = 'Fehler'; StatusRoh = $null; Signierer = $null; SigniererCN = $null; Aussteller = $null; Typ = $null; IstMicrosoft = $false; IstBekannt = $false; IstGueltig = $false
        NichtGeprueft = $false; Grund = $null }
    $istSkript = $script:WaechterSkriptSignaturEndungen.Contains($fi.Extension)
    if (-not ($AuchSkripte -and $istSkript)) {
        if (-not (Test-WaechterPEDatei -Pfad $p)) {
            $erg.Status = 'KeinPE'
            $script:WaechterSignaturCache[$schluessel] = $erg
            return $erg
        }
    }
    try {
        $sig = Get-AuthenticodeSignature -LiteralPath $p -ErrorAction Stop
        $erg.StatusRoh = [string]$sig.Status
        switch ([string]$sig.Status) {
            'Valid'                  { $erg.Status = 'Gueltig' }
            'NotSigned'              { $erg.Status = 'Unsigniert' }
            'HashMismatch'           { $erg.Status = 'Manipuliert' }
            'NotTrusted'             { $erg.Status = 'NichtVertrauenswuerdig' }
            'NotSupportedFileFormat' { $erg.Status = 'KeinPE' }
            default                  { $erg.Status = 'Ungueltig' }
        }
        if ($null -ne $sig.SignerCertificate) {
            $erg.Signierer = [string]$sig.SignerCertificate.Subject
            $erg.Aussteller = [string]$sig.SignerCertificate.Issuer
            try { $erg.SigniererCN = [string]$sig.SignerCertificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false) }
            catch { $erg.SigniererCN = Get-WaechterZertifikatCN $erg.Signierer }
        }
        $typProp = $sig.PSObject.Properties['SignatureType']
        if ($null -ne $typProp) { $erg.Typ = [string]$typProp.Value }
    } catch {
        $erg.Status = 'Fehler'
        $erg.StatusRoh = $_.Exception.Message
    }
    $erg.IstGueltig = [string]::Equals($erg.Status, 'Gueltig', [System.StringComparison]::Ordinal)
    if ($erg.IstGueltig -and $erg.Signierer) {
        $erg.IstMicrosoft = ($erg.Signierer -match '(?i)(O|CN)="?Microsoft (Corporation|Windows)')
        $erg.IstBekannt = ($erg.IstMicrosoft -or (Test-WaechterBekannterHersteller $erg.Signierer))
    }
    $script:WaechterSignaturCache[$schluessel] = $erg
    return $erg
}

function Get-WaechterZertifikatCN {
    param([AllowNull()][string]$Subject)
    if ([string]::IsNullOrWhiteSpace($Subject)) { return $null }
    $m = [regex]::Match($Subject, '(?:^|,)\s*CN=(?:"((?:[^"]|"")*)"|([^,]*))', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $m.Success) { return $Subject.Trim() }
    if ($m.Groups[1].Success) { return $m.Groups[1].Value.Replace('""', '"').Trim() }
    return $m.Groups[2].Value.Trim()
}

function Get-WaechterSigniererName {
    param([AllowNull()][string]$Signierer)
    if ([string]::IsNullOrEmpty($Signierer)) { return $null }
    return (Get-WaechterZertifikatCN $Signierer)
}

function ConvertTo-WaechterSignaturFeld {
    param([AllowNull()][string]$Status)
    $o = [System.StringComparison]::Ordinal
    if ([string]::Equals($Status, 'Gueltig', $o)) { return 'Gueltig' }
    if ([string]::Equals($Status, 'Unsigniert', $o)) { return 'Fehlt' }
    if ([string]::Equals($Status, 'Ungueltig', $o) -or [string]::Equals($Status, 'Manipuliert', $o) -or [string]::Equals($Status, 'NichtVertrauenswuerdig', $o)) { return 'Ungueltig' }
    return 'Unbekannt'
}

$script:WaechterGeschuetzteWurzeln = $null
$script:WaechterWindowsBeschreibbar = @('Temp', 'Tasks', 'tracing', 'Registration\CRMLog', 'debug\WIA', 'PLA\Reports', 'PLA\Rules', 'PLA\Templates',
    'System32\Tasks', 'System32\Tasks_Migrated', 'System32\spool\PRINTERS', 'System32\spool\SERVERS', 'System32\spool\drivers\color',
    'System32\Microsoft\Crypto\RSA\MachineKeys', 'System32\FxsTmp', 'System32\com\dmp', 'SysWOW64\Tasks', 'SysWOW64\FxsTmp', 'SysWOW64\com\dmp')
$script:WaechterWindowsSystemOrdner = @('System32', 'SysWOW64', 'WinSxS', 'SystemApps', 'ImmersiveControlPanel', 'servicing', 'Microsoft.NET', 'assembly')

function Get-WaechterGeschuetzteWurzeln {
    if ($null -ne $script:WaechterGeschuetzteWurzeln) { return $script:WaechterGeschuetzteWurzeln }
    $ohnePruefung = [Environment+SpecialFolderOption]::DoNotVerify
    $lokal = {
        param([AllowNull()][string]$p)
        if ([string]::IsNullOrWhiteSpace($p) -or -not $script:WaechterLaufwerkPfadRegex.IsMatch($p) -or (Test-WaechterNetzwerkPfad $p)) { return $null }
        $p = $p.TrimEnd([char]'\')
        if ($p.Length -lt 3) { return $null }
        return $p
    }
    $windows = $null
    try { $windows = & $lokal ([Environment]::GetFolderPath([Environment+SpecialFolder]::Windows, $ohnePruefung)) } catch { $windows = $null }
    $programme = [System.Collections.Generic.List[string]]::new()
    $quellen = [System.Collections.Generic.List[string]]::new()
    foreach ($art in @([Environment+SpecialFolder]::ProgramFiles, [Environment+SpecialFolder]::ProgramFilesX86)) {
        try { $quellen.Add([Environment]::GetFolderPath($art, $ohnePruefung)) } catch { }
    }
    try {
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
        try {
            $sch = $basis.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion', $false)
            if ($null -ne $sch) { try { $quellen.Add([string]$sch.GetValue('ProgramW6432Dir', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)) } finally { $sch.Dispose() } }
        } finally { $basis.Dispose() }
    } catch { }
    foreach ($q in $quellen) {
        $p = & $lokal $q
        if ($null -eq $p) { continue }
        $doppelt = $false
        foreach ($v in $programme) { if ([string]::Equals($v, $p, [System.StringComparison]::OrdinalIgnoreCase)) { $doppelt = $true } }
        if (-not $doppelt) { $programme.Add($p) }
    }
    $geschuetzt = [System.Collections.Generic.List[string]]::new()
    $system = [System.Collections.Generic.List[string]]::new()
    $beschreibbar = [System.Collections.Generic.List[string]]::new()
    if ($null -ne $windows) {
        $geschuetzt.Add($windows)
        foreach ($s in $script:WaechterWindowsSystemOrdner) { $system.Add($windows + '\' + $s) }
        foreach ($b in $script:WaechterWindowsBeschreibbar) { $beschreibbar.Add($windows + '\' + $b) }
    }
    foreach ($p in $programme) { $geschuetzt.Add($p); $system.Add($p) }
    $script:WaechterGeschuetzteWurzeln = [pscustomobject]@{ Windows = $windows; Programme = [string[]]$programme.ToArray()
        Geschuetzt = [string[]]$geschuetzt.ToArray(); System = [string[]]$system.ToArray(); Beschreibbar = [string[]]$beschreibbar.ToArray() }
    return $script:WaechterGeschuetzteWurzeln
}

function Test-WaechterUnterOrdner {
    param([Parameter(Mandatory = $true)][string]$Pfad, [AllowNull()][string[]]$Wurzeln)
    $mitTrenner = $Pfad + '\'
    foreach ($w in $Wurzeln) {
        if ([string]::IsNullOrEmpty($w)) { continue }
        if ($mitTrenner.StartsWith($w + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Test-WaechterBenutzerPfad {
    param([AllowNull()][string]$Pfad)
    $p = ConvertTo-WaechterNormPfad $Pfad
    if (-not $p) { return $false }
    if (Test-WaechterNetzwerkPfad $p) { return $true }
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($p)) { return $false }
    $p = $p.TrimEnd([char]'\')
    $w = Get-WaechterGeschuetzteWurzeln
    if (Test-WaechterUnterOrdner -Pfad $p -Wurzeln $w.Beschreibbar) { return $true }
    return (-not (Test-WaechterUnterOrdner -Pfad $p -Wurzeln $w.Geschuetzt))
}

function Test-WaechterSystemPfad {
    param([AllowNull()][string]$Pfad)
    $p = ConvertTo-WaechterNormPfad $Pfad
    if (-not $p -or -not $script:WaechterLaufwerkPfadRegex.IsMatch($p) -or (Test-WaechterNetzwerkPfad $p)) { return $false }
    $p = $p.TrimEnd([char]'\')
    $w = Get-WaechterGeschuetzteWurzeln
    if (Test-WaechterUnterOrdner -Pfad $p -Wurzeln $w.Beschreibbar) { return $false }
    return (Test-WaechterUnterOrdner -Pfad $p -Wurzeln $w.System)
}

$script:WaechterAblageWurzeln = $null
$script:WaechterAblageNameRegex = New-WaechterRegex -Muster '\\(?:temp|tmp)(?:\\|$)|^[a-z]:\\users\\(?:public|[^\\]+\\(?:appdata|downloads))(?:\\|$)'

function Get-WaechterAblageWurzeln {
    if ($null -ne $script:WaechterAblageWurzeln) { return $script:WaechterAblageWurzeln }
    $ohnePruefung = [Environment+SpecialFolderOption]::DoNotVerify
    $kandidaten = [System.Collections.Generic.List[string]]::new()
    foreach ($art in @([Environment+SpecialFolder]::ApplicationData, [Environment+SpecialFolder]::LocalApplicationData, [Environment+SpecialFolder]::CommonDocuments, [Environment+SpecialFolder]::UserProfile)) {
        $o = $null
        try { $o = [string][Environment]::GetFolderPath($art, $ohnePruefung) } catch { $o = $null }
        if ([string]::IsNullOrEmpty($o)) { continue }
        $o = $o.TrimEnd([char]'\')
        $eltern = $null
        try { $eltern = [System.IO.Path]::GetDirectoryName($o) } catch { $eltern = $null }
        if ($art -eq [Environment+SpecialFolder]::UserProfile) { $kandidaten.Add($o + '\Downloads') }
        elseif ($art -eq [Environment+SpecialFolder]::CommonDocuments) { if ($eltern) { $kandidaten.Add($eltern) } }
        else {
            $kandidaten.Add($o)
            if ($art -eq [Environment+SpecialFolder]::LocalApplicationData -and $eltern) { $kandidaten.Add($eltern.TrimEnd([char]'\') + '\LocalLow') }
        }
    }
    $oeffentlich = $null
    try { $oeffentlich = Get-WaechterGemeinsamerOrdner -Art Public } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $oeffentlich = $null }
    if (-not [string]::IsNullOrEmpty($oeffentlich)) { $kandidaten.Add($oeffentlich) }
    $profil = $null
    try { $profil = [string][Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, $ohnePruefung) } catch { $profil = $null }
    if (-not [string]::IsNullOrEmpty($profil)) {
        foreach ($rel in @('\AppData\Roaming', '\AppData\Local', '\AppData\LocalLow')) { $kandidaten.Add($profil.TrimEnd([char]'\') + $rel) }
    }
    foreach ($art in @('ApplicationData', 'LocalApplicationData', 'Downloads')) {
        $o = $null
        try { $o = Get-WaechterBenutzerOrdner -Art $art } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $o = $null }
        if ([string]::IsNullOrWhiteSpace($o)) { continue }
        $kandidaten.Add($o)
        if ([string]::Equals($art, 'LocalApplicationData', [System.StringComparison]::Ordinal)) {
            $eltern = $null
            try { $eltern = [System.IO.Path]::GetDirectoryName($o.TrimEnd([char]'\')) } catch { $eltern = $null }
            if ($eltern) { $kandidaten.Add($eltern.TrimEnd([char]'\') + '\LocalLow') }
        }
    }
    $liste = [System.Collections.Generic.List[string]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($kand in $kandidaten) {
        if ([string]::IsNullOrWhiteSpace($kand) -or (Test-WaechterNetzwerkPfad $kand)) { continue }
        $n = $null
        try { $n = ConvertTo-WaechterNormPfad $kand } catch { $n = $null }
        if ([string]::IsNullOrEmpty($n)) { continue }
        $n = $n.TrimEnd([char]'\')
        if ($n.Length -le 3 -or -not $script:WaechterLaufwerkPfadRegex.IsMatch($n)) { continue }
        if ($gesehen.Add($n)) { $liste.Add($n) }
    }
    $script:WaechterAblageWurzeln = [string[]]$liste.ToArray()
    return $script:WaechterAblageWurzeln
}

function Test-WaechterAblagePfad {
    param([AllowNull()][string]$Pfad, [switch]$Datei)
    $p = $null
    try { $p = ConvertTo-WaechterNormPfad $Pfad } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $p = $null }
    if ([string]::IsNullOrEmpty($p) -or -not $script:WaechterLaufwerkPfadRegex.IsMatch($p) -or (Test-WaechterNetzwerkPfad $p)) { return $false }
    $p = $p.TrimEnd([char]'\')
    if ($Datei) {
        $i = $p.LastIndexOf([char]'\')
        if ($i -lt 2) { return $false }
        $p = $p.Substring(0, $i).TrimEnd([char]'\')
    }
    if ($p.Length -le 3) { return $false }
    if ($script:WaechterAblageNameRegex.IsMatch($p)) { return $true }
    if (Test-WaechterUnterOrdner -Pfad $p -Wurzeln (Get-WaechterAblageWurzeln)) { return $true }
    $win = (Get-WaechterGeschuetzteWurzeln).Windows
    if (-not [string]::IsNullOrEmpty($win) -and $p.Length -gt $win.Length -and $p.StartsWith($win + '\', [System.StringComparison]::OrdinalIgnoreCase) -and -not (Test-WaechterSystemPfad $p)) { return $true }
    return $false
}

function Resolve-WaechterProgrammPfad {
    param([AllowNull()][string]$Pfad, [switch]$NurWennExistiert)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $o = [System.StringComparison]::Ordinal
    $trimm = [char[]]@([char]32, [char]9, [char]34)
    $p = Get-WaechterPfadRand $Pfad
    $exaktRoh = ($p.StartsWith('\\?\', $o) -or $p.StartsWith('\??\', $o))
    if (-not $exaktRoh) { $p = $p.Trim($trimm) }
    if ($p.Length -eq 0) { return $null }
    if (Test-WaechterNetzwerkPfad $p) {
        if ($NurWennExistiert) { return $null }
        return (ConvertTo-WaechterNormPfad $p)
    }
    if (($p.StartsWith('\??\', $o) -or $p.StartsWith('\\?\', $o)) -and $script:WaechterLaufwerkPfadRegex.IsMatch($p.Substring(4))) {
        $z = Split-WaechterLokalPfad $p -MitGrund
        if ($null -ne $z -and $null -ne $z.Mehrdeutig) {
            if ($NurWennExistiert) { return $null }
            return $p
        }
        $p = $p.Substring(4)
    }
    $windows = $null
    try { $windows = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows) } catch { $windows = $null }
    if ([string]::IsNullOrEmpty($windows)) { $windows = 'C:\Windows' }
    if ($p.StartsWith('\SystemRoot\', [System.StringComparison]::OrdinalIgnoreCase)) { $p = $windows + $p.Substring(11) }
    if ($p.StartsWith('system32\', [System.StringComparison]::OrdinalIgnoreCase)) { $p = $windows + '\' + $p }
    $mitEndung = $true
    try { $mitEndung = [System.IO.Path]::HasExtension($p) } catch { $mitEndung = $true }
    if ($p.EndsWith('.', $o)) { $mitEndung = $true }
    $kandidaten = [System.Collections.Generic.List[string]]::new()
    if ($p.IndexOf([char]'\') -ge 0 -or $p.IndexOf([char]':') -ge 0) {
        $kandidaten.Add($p)
        if (-not $mitEndung) { $kandidaten.Add($p + '.exe') }
    } else {
        $namen = @($p); if (-not $mitEndung) { $namen = @(($p + '.exe'), $p) }
        foreach ($n in $namen) {
            foreach ($d in @(($windows + '\System32'), $windows, ($windows + '\System32\WindowsPowerShell\v1.0'), ($windows + '\System32\wbem'))) {
                $kandidaten.Add($d + '\' + $n)
            }
        }
    }
    foreach ($k in $kandidaten) {
        $pr = Get-WaechterNetzwerkPruefung -Pfad $k
        if (-not $pr.Ok -or -not $pr.Existiert) { continue }
        try { if ([System.IO.File]::Exists($pr.Normiert)) { return (ConvertTo-WaechterNormPfad $pr.Normiert) } } catch { if (Test-WaechterZeitlimitFehler $_) { throw } }
    }
    if ($NurWennExistiert) { return $null }
    return $kandidaten[0]
}

function Get-WaechterPfadAusBefehl {
    param([AllowNull()][string]$Befehl)
    if ([string]::IsNullOrWhiteSpace($Befehl)) { return $null }
    $o = [System.StringComparison]::Ordinal
    $trimm = [char[]]@([char]32, [char]9)
    $b = $Befehl.Trim($trimm)
    if ($b.Length -eq 0) { return $null }
    if ([int]$b[0] -eq 34) {
        $ende = $b.IndexOf([char]34, 1)
        if ($ende -gt 1) { return (Resolve-WaechterProgrammPfad $b.Substring(1, $ende - 1)) }
        return (Resolve-WaechterProgrammPfad $b.Trim([char]34))
    }
    $grenzen = [System.Collections.Generic.List[int]]::new()
    for ($k = 1; $k -lt $b.Length; $k++) {
        $c = [int]$b[$k]; $v = [int]$b[$k - 1]
        if (($c -eq 32 -or $c -eq 9) -and -not ($v -eq 32 -or $v -eq 9)) { $grenzen.Add($k) }
    }
    $grenzen.Add($b.Length)
    for ($i = 0; $i -lt $grenzen.Count -and $i -lt 12; $i++) {
        $akku = $b.Substring(0, $grenzen[$i])
        $gefunden = Resolve-WaechterProgrammPfad $akku -NurWennExistiert
        if (-not $gefunden -and $akku.EndsWith(',', $o)) { $gefunden = Resolve-WaechterProgrammPfad $akku.TrimEnd(',') -NurWennExistiert }
        if ($gefunden) { return $gefunden }
    }
    return (Resolve-WaechterProgrammPfad ($b.Substring(0, $grenzen[0]).TrimEnd(',')))
}

$script:WaechterPfadInBefehlRegex = New-WaechterRegex -MitGrossKlein -Muster '(?:[A-Za-z]:\\|\\\\)[^"<>|*?\x00-\x1f,;]*?\.(?i:exe|dll|bat|cmd|ps1|psm1|vbs|vbe|js|jse|wsf|wsh|hta|scr|com|pif|cpl|msi|jar|lnk|sys|ocx|jpg|jpeg|png|dat|txt|tmp|bin)\b'
$script:WaechterBefehlTrenner = [char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32, [char]',', [char]';', [char]'&', [char]'|', [char]'<', [char]'>', [char]34)
$script:WaechterApostrophZeichen = [char[]]@([char]39, [char]0x2018, [char]0x2019, [char]0x201A, [char]0x201B)

function Get-WaechterPfadeAusBefehl {
    param([AllowNull()][string]$Befehl)
    $liste = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrWhiteSpace($Befehl)) { return [string[]]@() }
    $o = [System.StringComparison]::Ordinal
    $b = $Befehl
    foreach ($m in $script:WaechterPfadInBefehlRegex.Matches($b)) {
        $start = $m.Index
        $ende = $m.Index + $m.Length
        if ($start -ge 4) {
            $vorn = $b.Substring($start - 4, 4)
            if ([string]::Equals($vorn, '\\?\', $o) -or [string]::Equals($vorn, '\??\', $o)) { $start -= 4 }
        }
        $exakt = ($start -lt $m.Index)
        $zitat = $null
        if ($start -gt 0) {
            $v = $b[$start - 1]
            if ([int]$v -eq 34) { $zitat = [char[]]@([char]34) }
            elseif ([Array]::IndexOf($script:WaechterApostrophZeichen, $v) -ge 0) { $zitat = $script:WaechterApostrophZeichen }
        }
        $kandidaten = [System.Collections.Generic.List[string]]::new()
        $trenner = $script:WaechterBefehlTrenner
        if ($null -ne $zitat) {
            $zu = $b.IndexOfAny($zitat, $ende)
            if ($zu -lt 0) { $zu = $b.Length }
            $kandidaten.Add($b.Substring($start, $zu - $start))
            $trenner = [char[]]($script:WaechterBefehlTrenner + $zitat)
        }
        $t = $b.IndexOfAny($trenner, $ende)
        if ($t -lt 0) { $t = $b.Length }
        $bisTrenner = $b.Substring($start, $t - $start)
        if ($kandidaten.Count -eq 0 -or -not [string]::Equals($bisTrenner, $kandidaten[0].TrimEnd($script:WaechterAsciiLeerraum), $o)) { $kandidaten.Add($bisTrenner) }
        if (-not $exakt) {
            foreach ($k in $kandidaten.ToArray()) {
                for ($i = $ende - $start; $i -lt $k.Length; $i++) {
                    $c = $k[$i]
                    if ([int]$c -gt 127 -and [char]::IsWhiteSpace($c)) { $kandidaten.Add($k.Substring(0, $i)); break }
                }
            }
        }
        foreach ($k in $kandidaten) {
            $n = ConvertTo-WaechterNormPfad $k
            if ($n -and -not $liste.Contains($n)) { $liste.Add($n) }
        }
    }
    return [string[]]$liste.ToArray()
}

function New-WaechterLinkEintrag {
    param([Parameter(Mandatory = $true)][string]$Pfad, [bool]$IstOrdner, [Parameter(Mandatory = $true)][psobject]$LinkDaten)
    $zp = Get-WaechterLinkZielPruefung -LinkPfad $Pfad -Ziel $LinkDaten.Ziel -Typ $LinkDaten.Typ -Fehler $LinkDaten.Fehler
    return [pscustomobject]@{ Pfad = $Pfad; IstOrdner = $IstOrdner; Typ = $LinkDaten.Typ; Ziel = $LinkDaten.Ziel
        IstNetzwerk = [bool]$zp.IstNetzwerk; Pruefbar = [bool]$zp.Pruefbar; NetzZiel = $zp.NetzZiel; Grund = $zp.Grund }
}

function Test-WaechterNameMehrdeutig {
    param([AllowNull()][string]$Name)
    if ([string]::IsNullOrEmpty($Name)) { return $false }
    $c = [int]$Name[$Name.Length - 1]
    return ($c -eq 0x2E -or $c -eq 0x20 -or $c -eq 0x85 -or $c -eq 0xA0)
}

function New-WaechterMehrdeutigEintrag {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Name, [bool]$IstOrdner, [int]$Attribute)
    $grund = Get-WaechterNamenGrund -Name $Name -Letzter
    if ($null -eq $grund) { $grund = 'Windows wuerde den Pfad anders aufloesen' }
    return [pscustomobject]@{ Pfad = $Pfad; Ok = $false; IstNetzwerk = $false; Pruefbar = $false; Art = 'Mehrdeutig'
        Grund = (Get-WaechterMehrdeutigText $grund); LinkPfad = $null; Ziel = $null; NetzZiel = $null; Normiert = $null
        Existiert = $true; NurOnline = (Test-WaechterNurOnline $Attribute)
        Name = $Name; IstOrdner = [bool]$IstOrdner; ExaktPfad = (ConvertTo-WaechterExaktPfad $Pfad); NichtGeprueft = $true
        Attribute = [int]$Attribute; IstLink = (($Attribute -band 0x400) -ne 0) }
}

function Get-WaechterDateien {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string[]]$Wurzeln,
        [string[]]$Erweiterungen,
        [string[]]$Dateinamen,
        [int]$MaxTiefe = 64,
        [string[]]$OrdnerAuslassen,
        [string[]]$UnterpfadeAuslassen,
        [Nullable[datetime]]$GeaendertSeit = $null,
        [long]$MaxGroesse = 0,
        [int]$MaxDateien = 0,
        [int]$ZeitlimitSek = 0,
        [string]$FortschrittText,
        [switch]$OhneAusschluesse
    )
    $vergleich = [System.StringComparer]::OrdinalIgnoreCase
    $ext = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    foreach ($e in @($Erweiterungen)) { if ($e) { if (-not $e.StartsWith('.', [System.StringComparison]::Ordinal)) { $e = '.' + $e }; [void]$ext.Add($e) } }
    $namen = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    foreach ($n in @($Dateinamen)) { if ($n) { [void]$namen.Add($n) } }
    $auslassen = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    foreach ($o in @($OrdnerAuslassen)) { if ($o) { [void]$auslassen.Add($o) } }
    $paare = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    foreach ($u in @($UnterpfadeAuslassen)) { if ($u) { [void]$paare.Add($u.Trim('\')) } }
    $alleDateien = ($ext.Count -eq 0 -and $namen.Count -eq 0)
    $stichtag = $null; if ($null -ne $GeaendertSeit) { $stichtag = ([datetime]$GeaendertSeit).ToUniversalTime() }
    $eigene = $null
    if (-not $OhneAusschluesse -and $script:WaechterEigeneDateienSet.Count -gt 0) { $eigene = $script:WaechterEigeneDateienSet }

    $erg = [pscustomobject]@{ Dateien = ([System.Collections.Generic.List[System.IO.FileInfo]]::new()); OrdnerGeprueft = 0; OrdnerFehler = 0; Abgebrochen = $false; Grund = $null
        Links = ([System.Collections.Generic.List[object]]::new()); NurOnline = 0; UebersprungeneWurzeln = ([System.Collections.Generic.List[object]]::new())
        NichtEindeutig = ([System.Collections.Generic.List[string]]::new()); Mehrdeutig = ([System.Collections.Generic.List[object]]::new())
        NichtDurchsucht = ([System.Collections.Generic.List[object]]::new()) }
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $stapelDir = [System.Collections.Generic.Stack[System.IO.DirectoryInfo]]::new()
    $stapelTiefe = [System.Collections.Generic.Stack[int]]::new()
    $reparse = [int][System.IO.FileAttributes]::ReparsePoint
    foreach ($w in $Wurzeln) {
        if ([string]::IsNullOrWhiteSpace($w)) { continue }
        $pr = Get-WaechterNetzwerkPruefung -Pfad $w
        if (-not $pr.Ok) {
            $erg.UebersprungeneWurzeln.Add($pr)
            Write-WaechterStatus -Typ Warnung ($pr.Grund + ' - Ordner wird nicht durchsucht: ' + $w)
            continue
        }
        if ($pr.NurOnline) {
            $erg.UebersprungeneWurzeln.Add((New-WaechterNetzErgebnis -Pfad $w -Art 'NurOnline' -Grund $script:WaechterNichtDurchsuchtNurOnlineText `
                -Normiert $pr.Normiert -Existiert $pr.Existiert -NurOnline $true))
            Write-WaechterStatus -Typ Warnung ($script:WaechterNichtDurchsuchtNurOnlineText + ': ' + $w)
            continue
        }
        $wn = ConvertTo-WaechterNormPfad $w
        if (-not $wn) { continue }
        if (-not $OhneAusschluesse -and (Test-WaechterAusgeschlossen -Pfad $wn)) { continue }
        try { $di = New-Object System.IO.DirectoryInfo($wn); if ($di.Exists) { $stapelDir.Push($di); $stapelTiefe.Push(0) } } catch { }
    }
    while ($stapelDir.Count -gt 0) {
        $dir = $stapelDir.Pop(); $tiefe = $stapelTiefe.Pop()
        if ($ZeitlimitSek -gt 0 -and $uhr.Elapsed.TotalSeconds -ge $ZeitlimitSek) { $erg.Abgebrochen = $true; $erg.Grund = 'Zeitlimit'; break }
        $erg.OrdnerGeprueft++
        if ($FortschrittText) { Write-WaechterStatus -Typ Fortschritt -Text ($FortschrittText + ' ' + $dir.FullName) }
        try {
            $en = $dir.EnumerateFiles().GetEnumerator()
            try {
                while ($en.MoveNext()) {
                    $f = $en.Current
                    if ($null -ne $eigene -and $eigene.Contains($f.FullName)) { continue }
                    $fa = [int]$f.Attributes
                    if (Test-WaechterNameMehrdeutig $f.Name) {
                        $erg.NichtEindeutig.Add($f.FullName)
                        $erg.Mehrdeutig.Add((New-WaechterMehrdeutigEintrag -Pfad $f.FullName -Name $f.Name -IstOrdner $false -Attribute $fa))
                        continue
                    }
                    $passt = ($alleDateien -or $ext.Contains($f.Extension) -or $namen.Contains($f.Name))
                    if (Test-WaechterNurOnline $fa) { if ($passt) { $erg.NurOnline++ }; continue }
                    if (($fa -band $reparse) -ne 0) {
                        $ld = Get-WaechterLinkDaten -Pfad $f.FullName
                        if ($ld.IstLink) { $erg.Links.Add((New-WaechterLinkEintrag -Pfad $f.FullName -IstOrdner $false -LinkDaten $ld)); continue }
                    }
                    if (-not $passt) { continue }
                    if ($MaxGroesse -gt 0 -and $f.Length -gt $MaxGroesse) { continue }
                    if ($null -ne $stichtag -and $f.LastWriteTimeUtc -lt $stichtag -and $f.CreationTimeUtc -lt $stichtag) { continue }
                    $erg.Dateien.Add($f)
                    if ($MaxDateien -gt 0 -and $erg.Dateien.Count -ge $MaxDateien) { $erg.Abgebrochen = $true; $erg.Grund = 'MaxDateien'; break }
                }
            } finally { $en.Dispose() }
            if ($erg.Abgebrochen) { break }
            if ($tiefe -lt $MaxTiefe) {
                $kinder = [System.Collections.Generic.List[System.IO.DirectoryInfo]]::new()
                $en = $dir.EnumerateDirectories().GetEnumerator()
                try {
                    while ($en.MoveNext()) {
                        $d = $en.Current
                        $da = [int]$d.Attributes
                        if (Test-WaechterNameMehrdeutig $d.Name) {
                            $erg.NichtEindeutig.Add($d.FullName)
                            $erg.Mehrdeutig.Add((New-WaechterMehrdeutigEintrag -Pfad $d.FullName -Name $d.Name -IstOrdner $true -Attribute $da))
                            continue
                        }
                        $dNurOnline = Test-WaechterNurOnline $da
                        if (($da -band $reparse) -ne 0 -or $dNurOnline) {
                            if (-not $OhneAusschluesse -and (Test-WaechterAusgeschlossen -Pfad $d.FullName)) { continue }
                            $ausgelassen = ($auslassen.Contains($d.Name) -or ($paare.Count -gt 0 -and $paare.Contains($dir.Name + '\' + $d.Name)))
                            if ($dNurOnline) {
                                if (-not $ausgelassen) { $erg.NichtDurchsucht.Add((New-WaechterNichtDurchsuchtEintrag -Pfad $d.FullName -Attribute $da -LinkDaten $null)) }
                                continue
                            }
                            $ld = Get-WaechterLinkDaten -Pfad $d.FullName
                            if ($ld.IstLink) { $erg.Links.Add((New-WaechterLinkEintrag -Pfad $d.FullName -IstOrdner $true -LinkDaten $ld)); continue }
                            if ($ausgelassen) { continue }
                            if (-not (Test-WaechterCloudOrdner -LinkDaten $ld -Attribute $da)) {
                                $erg.NichtDurchsucht.Add((New-WaechterNichtDurchsuchtEintrag -Pfad $d.FullName -Attribute $da -LinkDaten $ld))
                                continue
                            }
                            $kinder.Add($d)
                            continue
                        }
                        if ($auslassen.Contains($d.Name)) { continue }
                        if ($paare.Count -gt 0 -and $paare.Contains($dir.Name + '\' + $d.Name)) { continue }
                        if (-not $OhneAusschluesse -and (Test-WaechterAusgeschlossen -Pfad $d.FullName)) { continue }
                        $kinder.Add($d)
                    }
                } finally { $en.Dispose() }
                for ($i = $kinder.Count - 1; $i -ge 0; $i--) { $stapelDir.Push($kinder[$i]); $stapelTiefe.Push($tiefe + 1) }
            }
        } catch {
            $erg.OrdnerFehler++
        }
    }
    return $erg
}

function Read-WaechterTextDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad, [long]$MaxBytes = $script:WaechterMaxTextDateiBytes)
    $erg = [pscustomobject]@{ Pfad = $Pfad; Text = $null; Kodierung = $null; ZeilenEnde = "`r`n"; IstBinaer = $false; ZuGross = $false; Groesse = [long]0; Fehler = $null
        NichtGeprueft = $false; Grund = $null }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad
    if (-not $pr.Ok -and [string]::Equals([string]$pr.Art, 'Ungueltig', [System.StringComparison]::Ordinal)) { $erg.Fehler = $script:WaechterKeinPfadText; return $erg }
    $sperre = Get-WaechterSperrGrund $pr
    if ($null -ne $sperre) { $erg.NichtGeprueft = $true; $erg.Grund = $sperre; $erg.Fehler = $sperre; return $erg }
    try {
        $fi = New-Object System.IO.FileInfo($pr.Normiert)
        if (-not $fi.Exists) { $erg.Fehler = 'Datei nicht gefunden'; return $erg }
        $erg.Groesse = $fi.Length
        if ($MaxBytes -gt 0 -and $fi.Length -gt $MaxBytes) { $erg.ZuGross = $true; return $erg }
        $fs = [System.IO.File]::Open($pr.Normiert, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        try {
            $bytes = New-Object byte[] $fs.Length
            $pos = 0
            while ($pos -lt $bytes.Length) { $n = $fs.Read($bytes, $pos, $bytes.Length - $pos); if ($n -le 0) { break }; $pos += $n }
        } finally { $fs.Dispose() }
        $start = 0
        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
            $erg.Kodierung = 'UTF8BOM'; $erg.Text = (New-Object System.Text.UTF8Encoding($false)).GetString($bytes, 3, $bytes.Length - 3)
        } elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
            $erg.Kodierung = 'UTF16LE'; $erg.Text = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
        } elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
            $erg.Kodierung = 'UTF16BE'; $erg.Text = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
        } else {
            $probe = [Math]::Min($bytes.Length, 8000)
            for ($i = $start; $i -lt $probe; $i++) { if ($bytes[$i] -eq 0) { $erg.IstBinaer = $true; return $erg } }
            try { $erg.Text = (New-Object System.Text.UTF8Encoding($false, $true)).GetString($bytes); $erg.Kodierung = 'UTF8' }
            catch { $erg.Text = [System.Text.Encoding]::GetEncoding(1252).GetString($bytes); $erg.Kodierung = 'ANSI' }
        }
        if ($erg.Text.IndexOf("`r`n", [System.StringComparison]::Ordinal) -ge 0) { $erg.ZeilenEnde = "`r`n" }
        elseif ($erg.Text.IndexOf([char]10) -ge 0) { $erg.ZeilenEnde = "`n" }
        elseif ($erg.Text.IndexOf([char]13) -ge 0) { $erg.ZeilenEnde = "`r" }
    } catch { $erg.Fehler = $_.Exception.Message }
    return $erg
}

function Write-WaechterTextDatei {
    param(
        [Parameter(Mandatory = $true)][string]$Pfad,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory = $true)][ValidateSet('UTF8BOM', 'UTF8', 'UTF16LE', 'UTF16BE', 'ANSI')][string]$Kodierung
    )
    $enc = $null
    switch ($Kodierung) {
        'UTF8BOM' { $enc = New-Object System.Text.UTF8Encoding($true) }
        'UTF8'    { $enc = New-Object System.Text.UTF8Encoding($false) }
        'UTF16LE' { $enc = New-Object System.Text.UnicodeEncoding($false, $true) }
        'UTF16BE' { $enc = New-Object System.Text.UnicodeEncoding($true, $true) }
        'ANSI'    { $enc = [System.Text.Encoding]::GetEncoding(1252) }
    }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad
    $sperre = Get-WaechterSperrGrund $pr
    if ($null -ne $sperre) { throw ('Schreiben abgelehnt (' + $sperre + '): ' + $Pfad) }
    [System.IO.File]::WriteAllText($pr.Normiert, $Text, $enc)
}

$script:WaechterRegWurzeln = @(
    @('HKEY_CURRENT_USER', 'HKCU'), @('HKEY_LOCAL_MACHINE', 'HKLM'), @('HKEY_USERS', 'HKU'), @('HKEY_CLASSES_ROOT', 'HKCR'),
    @('HKCU', 'HKCU'), @('HKLM', 'HKLM'), @('HKU', 'HKU'), @('HKCR', 'HKCR'))

function Get-WaechterRegPfadWurzel {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad)
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $p = $Pfad
    $anbieter = $false
    foreach ($vorsatz in @('Microsoft.PowerShell.Core\Registry::', 'Registry::')) {
        if ($p.StartsWith($vorsatz, $oi)) {
            $p = $p.Substring($vorsatz.Length); $anbieter = $true
            if ($p.Length -gt 0 -and [int]$p[0] -eq 92) { $p = $p.Substring(1) }
            break
        }
    }
    foreach ($w in $script:WaechterRegWurzeln) {
        if (-not $p.StartsWith($w[0], $oi)) { continue }
        $rest = $p.Substring($w[0].Length)
        $laufwerk = $false; $relativ = $false
        if ($rest.Length -gt 0 -and [int]$rest[0] -eq 58) {
            $rest = $rest.Substring(1)
            $laufwerk = -not $anbieter
            if ($laufwerk -and $rest.Length -gt 0) {
                if ([int]$rest[0] -eq 47) { $rest = '\' + $rest.Substring(1) }
                elseif ([int]$rest[0] -ne 92) { $rest = '\' + $rest; $relativ = $true }
            }
        }
        if ($rest.Length -gt 0 -and [int]$rest[0] -ne 92) { continue }
        return @{ Hive = $w[1]; Rest = $rest; Laufwerk = $laufwerk; Relativ = $relativ }
    }
    return $null
}

function ConvertTo-WaechterRegLesart {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Rest, [switch]$Nachsichtig, [switch]$BisNul, [switch]$PowerShell)
    $u = $Rest
    if ($PowerShell) {
        $i = $u.IndexOf([char]0); if ($i -ge 0) { $u = $u.Substring(0, $i) }
        $teile = [System.Collections.Generic.List[string]]::new()
        foreach ($teil in $u.Replace([char]'/', [char]'\').Split([char]'\')) { if ($teil.Length -gt 0) { $teile.Add($teil) } }
        return ($teile.ToArray() -join '\')
    }
    if ($BisNul) { $i = $u.IndexOf([char]0); if ($i -ge 0) { $u = $u.Substring(0, $i) } }
    if ($Nachsichtig) {
        while ($u.IndexOf('\\', [System.StringComparison]::Ordinal) -ge 0) { $u = $u.Replace('\\', '\') }
        return $u.Trim([char]'\')
    }
    if ($u.Length -eq 0) { return '' }
    $u = $u.Substring(1)
    if ($u.Length -ge 2 -and [int]$u[$u.Length - 1] -eq 92 -and [int]$u[$u.Length - 2] -ne 92) { $u = $u.Substring(0, $u.Length - 1) }
    return $u
}

function Split-WaechterRegPfad {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $roh = Get-WaechterRegPfadWurzel $Pfad
    $rand = $Pfad.Trim($script:WaechterAsciiLeerraum)
    $ohneRand = $null
    if ($rand.Length -ne $Pfad.Length) { $ohneRand = Get-WaechterRegPfadWurzel $rand }
    $basis = $roh; if ($null -eq $basis) { $basis = $ohneRand }
    if ($null -eq $basis) { return $null }
    $lesarten = [System.Collections.Generic.List[string]]::new()
    $relativ = $false
    foreach ($q in @($roh, $ohneRand)) {
        if ($null -eq $q) { continue }
        if ([bool]$q.Relativ) { $relativ = $true }
        $liste = @((ConvertTo-WaechterRegLesart $q.Rest), (ConvertTo-WaechterRegLesart $q.Rest -Nachsichtig), (ConvertTo-WaechterRegLesart $q.Rest -Nachsichtig -BisNul))
        if ([bool]$q.Laufwerk) { $liste += (ConvertTo-WaechterRegLesart $q.Rest -PowerShell) }
        foreach ($l in $liste) {
            if (-not $lesarten.Contains($l)) { $lesarten.Add($l) }
        }
    }
    return @{
        Hive = $basis.Hive; Unterpfad = $lesarten[0]; Lesarten = $lesarten.ToArray()
        Exakt = ($null -ne $roh -and $lesarten.Count -eq 1 -and -not $relativ); Gekuerzt = ($null -eq $roh); Relativ = $relativ
    }
}

function ConvertTo-WaechterPsRegPfad {
    param([AllowNull()][string]$Pfad)
    $t = Split-WaechterRegPfad $Pfad
    if ($null -eq $t) { return $null }
    if ([string]::IsNullOrEmpty($t.Unterpfad)) { return ($t.Hive + ':\') }
    $ps = $t.Hive + ':\' + $t.Unterpfad
    if ($t.Unterpfad.TrimEnd($script:WaechterAsciiLeerraum).Length -ne $t.Unterpfad.Length) { $ps += '\' }
    return $ps
}

function ConvertTo-WaechterRegExePfad {
    param([AllowNull()][string]$Pfad)
    $t = Split-WaechterRegPfad $Pfad
    if ($null -eq $t) { return $null }
    if ([string]::IsNullOrEmpty($t.Unterpfad)) { return $t.Hive }
    return ($t.Hive + '\' + $t.Unterpfad)
}

function ConvertTo-WaechterProviderPfad {
    param([AllowNull()][string]$Pfad)
    $t = Split-WaechterRegPfad $Pfad
    if ($null -eq $t) { return $null }
    $lang = @{ 'HKCU' = 'HKEY_CURRENT_USER'; 'HKLM' = 'HKEY_LOCAL_MACHINE'; 'HKU' = 'HKEY_USERS'; 'HKCR' = 'HKEY_CLASSES_ROOT' }[$t.Hive]
    if ([string]::IsNullOrEmpty($t.Unterpfad)) { return ('Registry::' + $lang) }
    return ('Registry::' + $lang + '\' + $t.Unterpfad)
}

function Open-WaechterRegistrySchluessel {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $t = Split-WaechterRegPfad $Pfad
    if ($null -eq $t -or $t.Gekuerzt) { return $null }
    if ($t.Unterpfad.IndexOf([char]0) -ge 0 -or $t.Unterpfad.IndexOf('\\', [System.StringComparison]::Ordinal) -ge 0) { return $null }
    $hive = $null
    switch ($t.Hive) {
        'HKCU' { $hive = [Microsoft.Win32.RegistryHive]::CurrentUser }
        'HKLM' { $hive = [Microsoft.Win32.RegistryHive]::LocalMachine }
        'HKU'  { $hive = [Microsoft.Win32.RegistryHive]::Users }
        'HKCR' { $hive = [Microsoft.Win32.RegistryHive]::ClassesRoot }
    }
    try {
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, [Microsoft.Win32.RegistryView]::Registry64)
        if ([string]::IsNullOrEmpty($t.Unterpfad)) { return $basis }
        try { return $basis.OpenSubKey($t.Unterpfad, $false) } finally { $basis.Close() }
    } catch { return $null }
}

function Test-WaechterRegistrySchluessel {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $k = Open-WaechterRegistrySchluessel -Pfad $Pfad
    if ($null -eq $k) { return $false }
    $k.Close(); return $true
}

function ConvertTo-WaechterRegText {
    param([AllowNull()][object]$Daten)
    if ($null -eq $Daten) { return $null }
    if ($Daten -is [byte[]]) {
        return [System.BitConverter]::ToString($Daten).Replace('-', '').ToLowerInvariant()
    }
    if ($Daten -is [string[]]) { return ($Daten -join "`n") }
    return [string]$Daten
}

function Get-WaechterRegistryWerte {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $liste = [System.Collections.Generic.List[object]]::new()
    $k = Open-WaechterRegistrySchluessel -Pfad $Pfad
    if ($null -eq $k) { return $liste.ToArray() }
    try {
        $ps = ConvertTo-WaechterPsRegPfad $Pfad
        foreach ($n in $k.GetValueNames()) {
            try {
                $roh = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                $art = [string]$k.GetValueKind($n)
                $text = ConvertTo-WaechterRegText $roh
                $laenge = 0; if ($null -ne $text) { $laenge = $text.Length }
                $liste.Add([pscustomobject]@{ Schluessel = $ps; Name = $n; Art = $art; Wert = $text; Laenge = $laenge })
            } catch { }
        }
    } finally { $k.Close() }
    return $liste.ToArray()
}

function Get-WaechterRegistryWert {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    $k = Open-WaechterRegistrySchluessel -Pfad $Pfad
    if ($null -eq $k) { return $null }
    try { return (ConvertTo-WaechterRegText ($k.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames))) }
    catch { return $null }
    finally { $k.Close() }
}

function Get-WaechterRegistryUnterschluessel {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $k = Open-WaechterRegistrySchluessel -Pfad $Pfad
    if ($null -eq $k) { return [string[]]@() }
    try { return [string[]]$k.GetSubKeyNames() } catch { return [string[]]@() } finally { $k.Close() }
}

function Get-WaechterCache {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][scriptblock]$Erzeuger)
    if ($Kontext.Cache.ContainsKey($Schluessel)) { return , $Kontext.Cache[$Schluessel] }
    $wert = @(& $Erzeuger)
    $Kontext.Cache[$Schluessel] = $wert
    return , $wert
}

function Get-WaechterProzessListe {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    return , (Get-WaechterCache -Kontext $Kontext -Schluessel $script:WaechterStichwort['WmiProzess'] -Erzeuger {
        Get-CimInstance -ClassName $script:WaechterStichwort['WmiProzess'] -Property ProcessId, ParentProcessId, Name, ExecutablePath, CommandLine, CreationDate -ErrorAction Stop
    })
}

function Get-WaechterDienstListe {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    return , (Get-WaechterCache -Kontext $Kontext -Schluessel 'Win32_Service' -Erzeuger {
        Get-CimInstance -ClassName Win32_Service -Property Name, DisplayName, PathName, StartMode, State, StartName, ServiceType -ErrorAction Stop
    })
}

function Get-WaechterAufgabenListe {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    return , (Get-WaechterCache -Kontext $Kontext -Schluessel 'Waechter.Aufgaben' -Erzeuger {
        Get-ScheduledTask -ErrorAction Stop
    })
}

function Get-WaechterProzessVorfahren {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][int]$ProzessId)
    $idx = Get-WaechterProzessIndex -Kontext $Kontext
    $namen = [System.Collections.Generic.List[string]]::new()
    $aktuell = $idx[$ProzessId]
    $schritte = 0
    while ($null -ne $aktuell -and $schritte -lt 8) {
        $eltern = $idx[[int]$aktuell.ParentProcessId]
        if ($null -eq $eltern -or [int]$eltern.ProcessId -eq [int]$aktuell.ProcessId) { break }
        if ($null -ne $eltern.CreationDate -and $null -ne $aktuell.CreationDate -and $eltern.CreationDate -gt $aktuell.CreationDate) { break }
        $namen.Add([string]$eltern.Name)
        $aktuell = $eltern; $schritte++
    }
    return ($namen -join ' > ')
}

function Get-WaechterProzessIndex {
    param([AllowNull()][psobject]$Kontext)
    if ($null -ne $Kontext) {
        $index = Get-WaechterCache -Kontext $Kontext -Schluessel 'ProzessIndex' -Erzeuger {
            $h = @{}
            foreach ($p in (Get-WaechterProzessListe -Kontext $Kontext)) { $h[[int]$p.ProcessId] = $p }
            $h
        }
        return $index[0]
    }
    $h = @{}
    try {
        foreach ($p in (Get-CimInstance -ClassName $script:WaechterStichwort['WmiProzess'] -Property ProcessId, ParentProcessId, Name, ExecutablePath, CreationDate -ErrorAction Stop)) { $h[[int]$p.ProcessId] = $p }
    } catch { }
    return $h
}

function Get-WaechterProzessVorfahrenPfade {
    param([Parameter(Mandatory = $true)][int]$ProzessId, [psobject]$Kontext)
    if ($null -eq $Kontext) { $Kontext = $script:WaechterAktiverKontext }
    $idx = Get-WaechterProzessIndex -Kontext $Kontext
    $kette = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $idx) { return , $kette.ToArray() }
    $aktuell = $idx[$ProzessId]
    $schritte = 0
    while ($null -ne $aktuell -and $schritte -lt 8) {
        $eltern = $idx[[int]$aktuell.ParentProcessId]
        if ($null -eq $eltern -or [int]$eltern.ProcessId -eq [int]$aktuell.ProcessId) { break }
        if ($null -ne $eltern.CreationDate -and $null -ne $aktuell.CreationDate -and $eltern.CreationDate -gt $aktuell.CreationDate) { break }
        $kette.Add([pscustomobject]@{ Pid = [int]$eltern.ProcessId; Name = [string]$eltern.Name; Pfad = [string]$eltern.ExecutablePath })
        $aktuell = $eltern; $schritte++
    }
    return , $kette.ToArray()
}

$script:WaechterGemeldetArten = @('Datei', 'Registry', 'Aufgabe', 'Dienst', 'Prozess')

function Get-WaechterMehrdeutigExakt {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $null }
    $z = Split-WaechterLokalPfad $Text -MitGrund -Roh
    if ($null -eq $z -or $null -eq $z.Mehrdeutig) { return $null }
    $o = [System.StringComparison]::Ordinal
    $w = [string]$z.Wurzel
    if (-not $w.StartsWith('\\?\', $o)) { $w = '\\?\' + $w }
    if ($z.Exakt) { return ($w + [string]$z.Rest) }
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($s in ([string]$z.Rest).Split([char]'\')) {
        if ($s.Length -eq 0 -or [string]::Equals($s, '.', $o)) { continue }
        if ([string]::Equals($s, '..', $o)) { if ($teile.Count -gt 0) { $teile.RemoveAt($teile.Count - 1) }; continue }
        $teile.Add($s)
    }
    return ($w + ($teile.ToArray() -join '\'))
}

function Get-WaechterMehrdeutigSchluessel {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $null }
    $e = Get-WaechterMehrdeutigExakt $Text
    if ($null -ne $e) { return $e }
    $o = [System.StringComparison]::Ordinal
    $t = $Text.TrimStart($script:WaechterAsciiLeerraum)
    if ($t.Length -gt 0 -and [int]$t[0] -eq 34) {
        $t = $t.Substring(1); $u = $t.TrimEnd($script:WaechterAsciiLeerraum)
        if ($u.EndsWith('"', $o)) { $t = $u.Substring(0, $u.Length - 1) }
    }
    if ($t.StartsWith('\\?\', $o) -or $t.StartsWith('\??\', $o)) {
        $t = $t.Substring(4)
        if ($t.StartsWith('UNC\', [System.StringComparison]::OrdinalIgnoreCase)) { $t = '\' + $t.Substring(3) }
    } else { $t = $t.Replace([char]'/', [char]'\') }
    $ende = $t.TrimEnd([char]'\')
    if ($ende.Length -eq 0) { return $null }
    $c = [int]$ende[$ende.Length - 1]
    if ($c -eq 0x2E -or $c -eq 0x20 -or $c -eq 0x85 -or $c -eq 0xA0) { return ('\\?\' + $t) }
    return $null
}

function Get-WaechterGemeldetSchluessel {
    param([string]$Art, [string]$Schluessel)
    $kanon = Get-WaechterKanonischerWert -Wert $Art -Erlaubt $script:WaechterGemeldetArten
    if ($null -eq $kanon) { throw ('Gemeldet: unbekannte Art "' + (ConvertTo-WaechterAnzeigeText $Art) + '"') }
    $o = [System.StringComparison]::Ordinal
    $s = [string]$Schluessel
    if ([string]::Equals($kanon, 'Registry', $o)) { $s = ConvertTo-WaechterPsRegPfad $s }
    elseif (-not ([string]::Equals($kanon, 'Aufgabe', $o) -or [string]::Equals($kanon, 'Dienst', $o))) {
        $exakt = Get-WaechterMehrdeutigSchluessel $s
        if ($null -ne $exakt) { $s = $exakt } else { $s = ConvertTo-WaechterNormPfad $s }
    }
    return ($kanon + '|' + ([string]$s).TrimEnd('\'))
}

function Get-WaechterGemeldetRang {
    param([AllowNull()][AllowEmptyString()][string]$Schwere)
    if ([string]::IsNullOrEmpty($Schwere)) { return 4 }
    $rang = Get-WaechterSchwereRang $Schwere
    if ($rang -lt 0 -or -not [string]::Equals((Get-WaechterSchwereAusRang $rang), $Schwere, [System.StringComparison]::Ordinal)) {
        throw ('Ungueltige Schwere fuer Register-/Test-WaechterGemeldet: ' + (ConvertTo-WaechterAnzeigeText $Schwere))
    }
    return $rang
}

function Register-WaechterGemeldet {
    param(
        [Parameter(Mandatory = $true)][psobject]$Kontext,
        [Parameter(Mandatory = $true)][ValidateSet('Datei', 'Registry', 'Aufgabe', 'Dienst', 'Prozess')][string]$Art,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Schluessel,
        [AllowNull()][AllowEmptyString()][string]$Schwere
    )
    $rang = Get-WaechterGemeldetRang $Schwere
    if ([string]::IsNullOrWhiteSpace($Schluessel)) { return $true }
    if (-not $Kontext.Cache.ContainsKey('Waechter.Gemeldet')) {
        $Kontext.Cache['Waechter.Gemeldet'] = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    }
    if (-not $Kontext.Cache.ContainsKey('Waechter.GemeldetRang')) {
        $Kontext.Cache['Waechter.GemeldetRang'] = [System.Collections.Generic.Dictionary[string,int]]::new([System.StringComparer]::OrdinalIgnoreCase)
    }
    $menge = $Kontext.Cache['Waechter.Gemeldet']
    $raenge = $Kontext.Cache['Waechter.GemeldetRang']
    $k = Get-WaechterGemeldetSchluessel -Art $Art -Schluessel $Schluessel
    if ($menge.Add($k)) { $raenge[$k] = $rang; return $true }
    $alt = 4
    if ($raenge.ContainsKey($k)) { $alt = $raenge[$k] }
    if ($rang -gt $alt) { $raenge[$k] = $rang; return $true }
    return $false
}

function Test-WaechterGemeldet {
    param(
        [Parameter(Mandatory = $true)][psobject]$Kontext,
        [Parameter(Mandatory = $true)][ValidateSet('Datei', 'Registry', 'Aufgabe', 'Dienst', 'Prozess')][string]$Art,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Schluessel,
        [AllowNull()][AllowEmptyString()][string]$Schwere
    )
    $rang = Get-WaechterGemeldetRang $Schwere
    if ([string]::IsNullOrWhiteSpace($Schluessel)) { return $false }
    if (-not $Kontext.Cache.ContainsKey('Waechter.Gemeldet')) { return $false }
    $k = Get-WaechterGemeldetSchluessel -Art $Art -Schluessel $Schluessel
    if (-not $Kontext.Cache['Waechter.Gemeldet'].Contains($k)) { return $false }
    $alt = 4
    if ($Kontext.Cache.ContainsKey('Waechter.GemeldetRang') -and $Kontext.Cache['Waechter.GemeldetRang'].ContainsKey($k)) { $alt = $Kontext.Cache['Waechter.GemeldetRang'][$k] }
    return ($alt -ge $rang)
}

function Export-WaechterJson {
    param([Parameter(Mandatory = $true)][AllowNull()][object]$Objekt, [Parameter(Mandatory = $true)][string]$Pfad, [int]$Tiefe = 12)
    $ordner = [System.IO.Path]::GetDirectoryName($Pfad)
    if ($ordner -and -not [System.IO.Directory]::Exists($ordner)) { [void][System.IO.Directory]::CreateDirectory($ordner) }
    $json = ConvertTo-Json -InputObject $Objekt -Depth $Tiefe
    [System.IO.File]::WriteAllText($Pfad, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Import-WaechterJson {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $text = [System.IO.File]::ReadAllText($Pfad, [System.Text.Encoding]::UTF8)
    return (ConvertFrom-Json -InputObject $text)
}

$script:WaechterKonto = $null

function Get-WaechterKonto {
    if ($null -eq $script:WaechterKonto) {
        $d = ''; $n = ''
        try { $d = [string][Environment]::UserDomainName } catch { $d = '' }
        try { $n = [string][Environment]::UserName } catch { $n = '' }
        $script:WaechterKonto = [pscustomobject]@{ Domaene = $d; Name = $n }
    }
    return $script:WaechterKonto
}

function Write-WaechterProtokoll {
    param([Parameter(Mandatory = $true)][string]$Text, [string]$Aktion = 'Info')
    try {
        $pfad = Get-WaechterPfad -Art Protokoll -Erstellen
        $konto = Get-WaechterKonto
        $zeile = '{0} | {1}\{2} | {3} | {4}' -f (Get-WaechterZeitText (Get-Date)), $konto.Domaene, $konto.Name, $Aktion, ($Text.Replace("`r", ' ').Replace("`n", ' '))
        [System.IO.File]::AppendAllText($pfad, $zeile + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
    } catch {
        Write-WaechterStatus -Typ Warnung ('Protokoll konnte nicht geschrieben werden: ' + $_.Exception.Message)
    }
}

function New-WaechterKennung {
    param([string]$Praefix = 's')
    $zufall = [guid]::NewGuid().ToString('N').Substring(0, 4)
    return ('{0}-{1}-{2}' -f $Praefix, (Get-Date).ToString('yyyyMMdd-HHmmss', [System.Globalization.CultureInfo]::InvariantCulture), $zufall)
}

$script:WaechterXorVerfahren = 'xor16'
$script:WaechterXorSchluessel = [byte[]](0x5A, 0xC3, 0x91, 0x2E, 0x7B, 0xE4, 0x08, 0xB6, 0x3D, 0xF1, 0x66, 0x9A, 0x14, 0xCF, 0x53, 0xA8)
$script:WaechterXorBlockGroesse = 65536
$script:WaechterXorBlock = $null
$script:WaechterSicherungInhaltName = 'inhalt.sicherung'

function Get-WaechterXorBlockSchluessel {
    if ($null -ne $script:WaechterXorBlock) { return $script:WaechterXorBlock }
    $n = $script:WaechterXorBlockGroesse
    $k = $script:WaechterXorSchluessel
    $puffer = New-Object byte[] ($n + 1)
    for ($i = 0; $i -lt $n; $i += $k.Length) { [System.Array]::Copy($k, 0, $puffer, $i, $k.Length) }
    $puffer[$n] = 0
    $script:WaechterXorBlock = [System.Numerics.BigInteger]::new($puffer)
    return $script:WaechterXorBlock
}

function Invoke-WaechterXorStrom {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Quelle, [AllowNull()][System.IO.Stream]$Ziel, [switch]$KlartextIstQuelle)
    $n = $script:WaechterXorBlockGroesse
    $schluessel = Get-WaechterXorBlockSchluessel
    $ein = New-Object byte[] ($n + 1)
    $aus = New-Object byte[] $n
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $laenge = [long]0
    try {
        while ($true) {
            $gelesen = 0
            while ($gelesen -lt $n) {
                $r = $Quelle.Read($ein, $gelesen, $n - $gelesen)
                if ($r -le 0) { break }
                $gelesen += $r
            }
            if ($gelesen -le 0) { break }
            if ($gelesen -lt $n) { [System.Array]::Clear($ein, $gelesen, $n - $gelesen) }
            $ein[$n] = 0
            $x = [System.Numerics.BigInteger]::op_ExclusiveOr([System.Numerics.BigInteger]::new($ein), $schluessel)
            $erg = $x.ToByteArray()
            [System.Array]::Clear($aus, 0, $n)
            [System.Array]::Copy($erg, 0, $aus, 0, [Math]::Min($erg.Length, $gelesen))
            if ($KlartextIstQuelle) { [void]$sha.TransformBlock($ein, 0, $gelesen, $null, 0) }
            else { [void]$sha.TransformBlock($aus, 0, $gelesen, $null, 0) }
            if ($null -ne $Ziel) { $Ziel.Write($aus, 0, $gelesen) }
            $laenge += $gelesen
            if ($gelesen -lt $n) { break }
        }
        [void]$sha.TransformFinalBlock((New-Object byte[] 0), 0, 0)
        $sb = New-Object System.Text.StringBuilder 64
        foreach ($b in $sha.Hash) { [void]$sb.Append($b.ToString('x2')) }
        return [pscustomobject]@{ Sha256 = $sb.ToString(); Laenge = $laenge }
    } finally { $sha.Dispose() }
}

function Test-WaechterVerschleiertInhalt {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Sha256, [long]$Laenge = -1)
    if ([string]::IsNullOrEmpty($Pfad) -or [string]::IsNullOrEmpty($Sha256) -or $Sha256 -cnotmatch '^[0-9a-fA-F]{64}\z' -or $Laenge -lt 0) { return $false }
    $r = $null
    try {
        $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        try {
            if ($fs.Length -ne $Laenge) { return $false }
            $r = Invoke-WaechterXorStrom -Quelle $fs
        } finally { $fs.Dispose() }
    } catch { return $false }
    return ($r.Laenge -eq $Laenge -and [string]::Equals($r.Sha256, $Sha256.ToLowerInvariant(), [System.StringComparison]::Ordinal))
}

function Save-WaechterVerschleiert {
    param([Parameter(Mandatory = $true)][string]$Quelle, [Parameter(Mandatory = $true)][string]$Ziel)
    $erg = $null
    $angelegt = $false
    try {
        $ein = [System.IO.File]::Open($Quelle, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        try {
            $aus = New-Object System.IO.FileStream($Ziel, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            $angelegt = $true
            try {
                $erg = Invoke-WaechterXorStrom -Quelle $ein -Ziel $aus -KlartextIstQuelle
                $aus.Flush()
            } finally { $aus.Dispose() }
        } finally { $ein.Dispose() }
        if (-not (Test-WaechterVerschleiertInhalt -Pfad $Ziel -Sha256 $erg.Sha256 -Laenge $erg.Laenge)) { throw 'Die verschleierte Kopie stimmt nach dem Schreiben nicht mit dem Original ueberein.' }
    } catch {
        if ($angelegt) { try { [System.IO.File]::Delete($Ziel) } catch { } }
        throw
    }
    return [pscustomobject]@{ Sha256 = $erg.Sha256; Laenge = $erg.Laenge; Verfahren = $script:WaechterXorVerfahren }
}

function Restore-WaechterVerschleiert {
    param([Parameter(Mandatory = $true)][string]$Quelle, [Parameter(Mandatory = $true)][string]$Ziel,
          [Parameter(Mandatory = $true)][string]$Sha256, [Parameter(Mandatory = $true)][long]$Laenge)
    if (-not (Test-WaechterVerschleiertInhalt -Pfad $Quelle -Sha256 $Sha256 -Laenge $Laenge)) {
        throw 'Die verschleierte Sicherung wurde veraendert (Laenge oder Pruefsumme passt nicht). Nichts geschrieben.'
    }
    $soll = $Sha256.ToLowerInvariant()
    $angelegt = $false
    try {
        $r = $null
        $ein = [System.IO.File]::Open($Quelle, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        try {
            $aus = New-Object System.IO.FileStream($Ziel, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            $angelegt = $true
            try {
                $r = Invoke-WaechterXorStrom -Quelle $ein -Ziel $aus
                $aus.Flush()
            } finally { $aus.Dispose() }
        } finally { $ein.Dispose() }
        if ($r.Laenge -ne $Laenge -or -not [string]::Equals($r.Sha256, $soll, [System.StringComparison]::Ordinal)) { throw 'Die Sicherung hat sich waehrend der Wiederherstellung veraendert.' }
        if ((Get-WaechterDateiHashDirekt -Pfad $Ziel) -ne $soll) { throw 'Die Pruefsumme der wiederhergestellten Datei passt nicht.' }
    } catch {
        if ($angelegt) { try { [System.IO.File]::Delete($Ziel) } catch { } }
        throw
    }
}

function Save-WaechterSicherung {
    param([Parameter(Mandatory = $true)][string]$Pfad, [string]$Grund, [string]$FundId, [switch]$Klartext, [AllowNull()][System.IO.Stream]$Strom)
    if ($null -ne $Strom -and (-not $Strom.CanRead -or -not $Strom.CanSeek)) { throw 'Save-WaechterSicherung: -Strom muss offen, lesbar und suchbar sein.' }
    $quelle = $null
    if ($null -ne (Get-WaechterMehrdeutigExakt $Pfad)) {
        $zi = Get-WaechterSchreibZiel -Pfad $Pfad
        if ($null -eq $zi -or $null -eq $zi.Mehrdeutig) { throw ('Datei fuer Sicherung nicht eindeutig lesbar: ' + (ConvertTo-WaechterAnzeigeText $Pfad)) }
        $quelle = $zi.Exakt
    } else { $quelle = ConvertTo-WaechterNormPfad $Pfad }
    if (-not [System.IO.File]::Exists($quelle)) { throw ('Datei fuer Sicherung nicht gefunden: ' + (ConvertTo-WaechterAnzeigeText $quelle)) }
    $basis = Get-WaechterPfad -Art Sicherungen -Erstellen
    $id = $null; $ordner = $null
    for ($versuch = 0; $versuch -lt 50 -and $null -eq $id; $versuch++) {
        $kandidat = New-WaechterKennung -Praefix 's'
        $o = [System.IO.Path]::Combine($basis, $kandidat)
        if (-not [System.IO.Directory]::Exists($o) -and -not [System.IO.File]::Exists($o)) { $id = $kandidat; $ordner = $o }
    }
    if ($null -eq $id) { throw 'Keine freie Sicherungs-Id gefunden.' }
    [void][System.IO.Directory]::CreateDirectory($ordner)
    $verschleiert = -not $Klartext
    $name = $script:WaechterSicherungInhaltName
    if (-not $verschleiert) {
        $name = [System.IO.Path]::GetFileName($quelle)
        if (Test-WaechterNameMehrdeutig $name) {
            $name = $name.TrimEnd([char[]]@([char]0x2E, [char]0x20, [char]0x85, [char]0xA0))
            if ($name.Length -eq 0) { $name = 'datei' }
            $name = $name + '.sicherung'
        }
        if ($name -ieq 'meta.json') { $name = 'meta.json.sicherung' }
    }
    $kopie = [System.IO.Path]::Combine($ordner, $name)
    $fi = New-Object System.IO.FileInfo($quelle)
    $hash = $null
    $groesse = [long]0
    if ($verschleiert) {
        $v = $null
        if ($null -ne $Strom) { $v = Save-WaechterVerschleiertAusStrom -Strom $Strom -Ziel $kopie }
        else { $v = Save-WaechterVerschleiert -Quelle $quelle -Ziel $kopie }
        $hash = [string]$v.Sha256
        $groesse = [long]$v.Laenge
    } elseif ($null -ne $Strom) {
        $groesse = [long](Copy-WaechterStromInDatei -Strom $Strom -Ziel $kopie)
        $hash = Get-WaechterDateiHash -Pfad $kopie
    } else {
        [System.IO.File]::Copy($quelle, $kopie, $false)
        $hash = Get-WaechterDateiHash -Pfad $kopie
        $groesse = [long]$fi.Length
    }
    $verfahren = 'keine'
    if ($verschleiert) { $verfahren = $script:WaechterXorVerfahren }
    $meta = [ordered]@{
        Id = $id; OriginalPfad = $quelle; Dateiname = $name; Groesse = $groesse; Sha256 = $hash
        Verschleiert = $verschleiert; Verfahren = $verfahren
        Aenderungszeit = (Get-WaechterZeitText $fi.LastWriteTime); Zeit = (Get-WaechterZeitText (Get-Date))
        Grund = $Grund; FundId = $FundId; Benutzer = (Get-WaechterKonto).Name; Engine = ($script:WaechterTitel + ' ' + $script:WaechterVersion)
    }
    $metaPfad = [System.IO.Path]::Combine($ordner, 'meta.json')
    Export-WaechterJson -Objekt $meta -Pfad $metaPfad
    Write-WaechterProtokoll -Aktion 'Sicherung' -Text ('{0} -> {1} (SHA256 {2})' -f $quelle, $kopie, $hash)
    return [pscustomobject]@{ Id = $id; Ordner = $ordner; KopiePfad = $kopie; MetaPfad = $metaPfad; Sha256 = $hash; OriginalPfad = $quelle
        Verschleiert = $verschleiert; Groesse = $groesse }
}

function Test-WaechterSicherungId {
    param([AllowNull()][string]$Id)
    if ([string]::IsNullOrEmpty($Id)) { return $false }
    return ($Id -cmatch '^s-[0-9]{8}-[0-9]{6}-[0-9a-f]{4}\z')
}

function Get-WaechterSicherungOrdner {
    param([AllowNull()][string]$Id)
    if (-not (Test-WaechterSicherungId $Id)) { return $null }
    try {
        $basis = [System.IO.Path]::GetFullPath((Get-WaechterPfad -Art Sicherungen)).TrimEnd('\') + '\'
        $ordner = [System.IO.Path]::GetFullPath($basis + $Id)
    } catch { return $null }
    if (-not $ordner.StartsWith($basis, [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    if ($ordner.Substring($basis.Length).IndexOf([char]'\') -ge 0) { return $null }
    return $ordner
}

function Get-WaechterSicherung {
    param([Parameter(Mandatory = $true)][string]$Id)
    $ordner = Get-WaechterSicherungOrdner -Id $Id
    if ($null -eq $ordner -or -not [System.IO.Directory]::Exists($ordner)) { return $null }
    $metaPfad = [System.IO.Path]::Combine($ordner, 'meta.json')
    if (-not [System.IO.File]::Exists($metaPfad)) { return $null }
    if ($null -ne (Get-WaechterUmleitung -Pfad $metaPfad)) { return $null }
    try { return (Import-WaechterJson -Pfad $metaPfad) } catch { return $null }
}

function Restore-WaechterSicherung {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Id, [string]$Ziel, [string]$ErwarteterZielHash)
    $ergebnis = {
        param([bool]$Erfolg, [string]$Text, $ZielPfad)
        return [pscustomobject]@{ Erfolg = $Erfolg; Text = $Text; Ziel = $ZielPfad }
    }
    if (-not (Test-WaechterSicherungId $Id)) {
        return (& $ergebnis $false ('Ungueltige Sicherungs-Id "' + (Get-WaechterKurztext $Id 80) + '" (erwartet: s-yyyyMMdd-HHmmss-xxxx). Nichts wiederhergestellt.') $null)
    }
    $ordner = Get-WaechterSicherungOrdner -Id $Id
    if ($null -eq $ordner -or -not [System.IO.Directory]::Exists($ordner)) { return (& $ergebnis $false ('Sicherung ' + $Id + ' nicht gefunden.') $null) }
    $umleitung = Get-WaechterUmleitung -Pfad $ordner
    if ($null -ne $umleitung) {
        Write-WaechterProtokoll -Aktion 'Wiederherstellung-abgelehnt' -Text ('Sicherung ' + $Id + ': Sicherungsordner ist umgeleitet (' + $umleitung + ')')
        return (& $ergebnis $false ('Sicherungsordner ist umgeleitet (Junction/Link): ' + $umleitung + '. Aus Sicherheitsgruenden nichts wiederhergestellt.') $null)
    }
    $meta = Get-WaechterSicherung -Id $Id
    if ($null -eq $meta) { return (& $ergebnis $false ('Sicherung ' + $Id + ': meta.json fehlt oder ist unlesbar.') $null) }
    if ([string]$meta.Id -cne $Id) {
        Write-WaechterProtokoll -Aktion 'Wiederherstellung-abgelehnt' -Text ('Sicherung ' + $Id + ': meta.json gehoert zu einer anderen Id')
        return (& $ergebnis $false ('meta.json passt nicht zur Sicherung ' + $Id + '. Aus Sicherheitsgruenden nichts wiederhergestellt.') $null)
    }
    $name = [string]$meta.Dateiname
    $ungueltigeZeichen = [System.IO.Path]::GetInvalidFileNameChars()
    if ([string]::IsNullOrWhiteSpace($name) -or $name -eq '.' -or $name -eq '..' -or $name -ieq 'meta.json' -or
        $name.IndexOfAny($ungueltigeZeichen) -ge 0 -or $name.IndexOf([char]':') -ge 0 -or
        -not [string]::Equals($name.Trim(), $name, [System.StringComparison]::Ordinal) -or
        $name.EndsWith('.', [System.StringComparison]::CurrentCulture)) {
        return (& $ergebnis $false ('Ungueltiger Dateiname in meta.json der Sicherung ' + $Id + '. Nichts wiederhergestellt.') $null)
    }
    $kopie = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($ordner, $name))
    if (-not [string]::Equals([System.IO.Path]::GetDirectoryName($kopie), $ordner, [System.StringComparison]::OrdinalIgnoreCase)) {
        return (& $ergebnis $false ('Ungueltiger Dateiname in meta.json der Sicherung ' + $Id + '. Nichts wiederhergestellt.') $null)
    }
    if (-not [System.IO.File]::Exists($kopie)) { return (& $ergebnis $false ('Sicherungsdatei fehlt: ' + $kopie) $null) }
    if (([System.IO.File]::GetAttributes($kopie) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        return (& $ergebnis $false 'Sicherungsdatei ist ein Link. Aus Sicherheitsgruenden nichts wiederhergestellt.' $null)
    }
    $soll = [string]$meta.Sha256
    if ($soll -notmatch '^[0-9a-fA-F]{64}\z') { return (& $ergebnis $false ('Pruefsumme in meta.json der Sicherung ' + $Id + ' fehlt oder ist ungueltig.') $null) }
    $soll = $soll.ToLowerInvariant()
    $verschleiert = $false
    $groesse = [long]-1
    $feld = $meta.PSObject.Properties['Verschleiert']
    if ($null -ne $feld) {
        if (-not ($feld.Value -is [bool])) { return (& $ergebnis $false ('Ungueltige Angabe "Verschleiert" in meta.json der Sicherung ' + $Id + '. Nichts wiederhergestellt.') $null) }
        $verschleiert = [bool]$feld.Value
    }
    if ($verschleiert) {
        if (-not [string]::Equals([string]$meta.Verfahren, $script:WaechterXorVerfahren, [System.StringComparison]::Ordinal)) {
            return (& $ergebnis $false ('Unbekanntes Verfahren in meta.json der Sicherung ' + $Id + '. Nichts wiederhergestellt.') $null)
        }
        $g = $meta.Groesse
        if (-not ($g -is [int] -or $g -is [long]) -or [long]$g -lt 0) { return (& $ergebnis $false ('Laenge in meta.json der Sicherung ' + $Id + ' fehlt oder ist ungueltig.') $null) }
        $groesse = [long]$g
        if (-not (Test-WaechterVerschleiertInhalt -Pfad $kopie -Sha256 $soll -Laenge $groesse)) { return (& $ergebnis $false 'Sicherungsdatei wurde veraendert (Laenge oder Pruefsumme passt nicht). Nichts wiederhergestellt.' $null) }
    } elseif ((Get-WaechterDateiHash -Pfad $kopie) -ne $soll) { return (& $ergebnis $false 'Sicherungsdatei wurde veraendert (Pruefsumme passt nicht). Nichts wiederhergestellt.' $null) }
    $inhaltNach = {
        if ($verschleiert) { Restore-WaechterVerschleiert -Quelle $kopie -Ziel $args[0] -Sha256 $soll -Laenge $groesse }
        else { [System.IO.File]::Copy($kopie, $args[0], $false) }
    }

    $ausSicherung = [string]::IsNullOrWhiteSpace($Ziel)
    $rohZiel = $Ziel
    if ($ausSicherung) { $rohZiel = [string]$meta.OriginalPfad }
    $zi = Get-WaechterSchreibZiel -Pfad $rohZiel
    if ($null -eq $zi) {
        return (& $ergebnis $false ('Ziel ist kein lokaler, absoluter Dateipfad (Netzwerk-/Geraetepfade und Datenstroeme sind nicht erlaubt): ' + (Get-WaechterKurztext $rohZiel 200)) $null)
    }
    if (-not $ausSicherung) {
        $orig = Get-WaechterSchreibZiel -Pfad ([string]$meta.OriginalPfad)
        $ausSicherung = ($null -ne $orig -and [string]::Equals($orig.Exakt, $zi.Exakt, [System.StringComparison]::OrdinalIgnoreCase))
    }
    $zielExakt = $zi.Exakt
    $zielVoll = $zi.Pfad
    if ($null -ne $zi.Mehrdeutig) {
        $zielVoll = $zielExakt
        if (-not $ausSicherung) {
            Write-WaechterProtokoll -Aktion 'Wiederherstellung-abgelehnt' -Text ('Sicherung ' + $Id + ': Ziel nicht eindeutig (' + $zi.Mehrdeutig + ') ' + (ConvertTo-WaechterAnzeigeText $zielExakt))
            return (& $ergebnis $false ('Ziel nicht eindeutig (' + $zi.Mehrdeutig + '): Windows wuerde dort einen anderen Ordner oder eine andere Datei treffen. Nichts wiederhergestellt: ' + (Get-WaechterKurztext $zielExakt 200)) $null)
        }
    }
    $umleitung = Get-WaechterUmleitungTeile -Wurzel $zi.Wurzel -Teile $zi.Teile
    if ($null -ne $umleitung) {
        Write-WaechterProtokoll -Aktion 'Wiederherstellung-abgelehnt' -Text ('Sicherung ' + $Id + ': Umleitung im Zielpfad ' + $umleitung)
        return (& $ergebnis $false ('Ziel oder Zielordner ist eine Umleitung (Junction/symbolischer Link): ' + $umleitung + '. Aus Sicherheitsgruenden nichts wiederhergestellt.') $zielVoll)
    }
    $zielHash = {
        if ($null -eq $zi.Mehrdeutig) { return (Get-WaechterDateiHash -Pfad $zi.Pfad) }
        $a = $null
        try { $a = Get-WaechterPfadAttribute -Pfad $zi.Pfad } catch { return $null }
        if ($null -eq $a -or (Test-WaechterNurOnline ([int]$a))) { return $null }
        return (Get-WaechterDateiHashDirekt -Pfad $zielExakt)
    }
    $erwartet = $null
    if (-not [string]::IsNullOrWhiteSpace($ErwarteterZielHash)) {
        if ($ErwarteterZielHash -notmatch '^[0-9a-fA-F]{64}\z') { return (& $ergebnis $false 'Ungueltiger -ErwarteterZielHash (SHA256, 64 Hex-Zeichen).' $zielVoll) }
        $erwartet = $ErwarteterZielHash.ToLowerInvariant()
    }
    try {
        if ([System.IO.Directory]::Exists($zielExakt)) { return (& $ergebnis $false ('Am Ziel liegt ein Ordner: ' + $zielVoll + '. Nichts wurde ueberschrieben.') $zielVoll) }
        if ([System.IO.File]::Exists($zielExakt)) {
            if ($null -eq $erwartet) {
                Write-WaechterProtokoll -Aktion 'Wiederherstellung-abgelehnt' -Text ('Sicherung ' + $Id + ': Ziel existiert bereits ' + $zielVoll)
                return (& $ergebnis $false ('Ziel existiert bereits: ' + $zielVoll + '. Nichts wurde ueberschrieben. Bitte die vorhandene Datei pruefen und bei Bedarf umbenennen, dann erneut wiederherstellen.') $zielVoll)
            }
            if ((& $zielHash) -ne $erwartet) {
                return (& $ergebnis $false ('Ziel wurde seit der Aenderung durch Waechter veraendert: ' + $zielVoll + '. Nichts wurde ueberschrieben.') $zielVoll)
            }
            $temp = $zielExakt + '.waechter-' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.tmp'
            try {
                & $inhaltNach $temp
                if ((Get-WaechterDateiHashDirekt -Pfad $temp) -ne $soll) { throw 'Kopie der Sicherung ist fehlerhaft.' }
                if ((& $zielHash) -ne $erwartet) { throw 'Ziel wurde waehrend der Wiederherstellung veraendert.' }
                [System.IO.File]::Replace($temp, $zielExakt, [NullString]::Value)
            } catch {
                if ([System.IO.File]::Exists($temp)) { try { [System.IO.File]::Delete($temp) } catch { } }
                throw
            }
        } else {
            $ordner = $zi.Wurzel
            $angelegt = $false
            for ($i = 0; $i -lt $zi.Teile.Length - 1; $i++) {
                if ($ordner.EndsWith('\', [System.StringComparison]::Ordinal)) { $ordner = $ordner + $zi.Teile[$i] } else { $ordner = $ordner + '\' + $zi.Teile[$i] }
                $ordnerExakt = '\\?\' + $ordner
                if ([System.IO.Directory]::Exists($ordnerExakt)) { continue }
                if ([System.IO.File]::Exists($ordnerExakt)) {
                    return (& $ergebnis $false ('Im Zielweg liegt eine Datei statt eines Ordners: ' + (Get-WaechterKurztext $ordnerExakt 200) + '. Nichts wiederhergestellt.') $zielVoll)
                }
                if (-not $ausSicherung) {
                    return (& $ergebnis $false ('Zielordner fehlt: ' + (Get-WaechterKurztext $ordnerExakt 200) + '. Fehlende Ordner legt Waechter nur am Originalort der Sicherung an. Nichts wiederhergestellt.') $zielVoll)
                }
                [void][System.IO.Directory]::CreateDirectory($ordnerExakt)
                $angelegt = $true
                $a = $null
                try { $a = Get-WaechterPfadAttribute -Pfad $ordner } catch { $a = $null }
                if ($null -eq $a -or (([int]$a -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) -or (([int]$a -band [int][System.IO.FileAttributes]::Directory) -eq 0)) {
                    return (& $ergebnis $false ('Angelegter Zielordner ist kein einfacher Ordner: ' + (Get-WaechterKurztext $ordnerExakt 200) + '. Nichts wiederhergestellt.') $zielVoll)
                }
            }
            if ($angelegt) {
                $umleitung = Get-WaechterUmleitungTeile -Wurzel $zi.Wurzel -Teile $zi.Teile
                if ($null -ne $umleitung) { return (& $ergebnis $false ('Zielordner ist eine Umleitung: ' + $umleitung + '. Nichts wiederhergestellt.') $zielVoll) }
            }
            & $inhaltNach $zielExakt
        }
        if ((& $zielHash) -ne $soll) {
            return (& $ergebnis $false ('Wiederhergestellt, aber die Pruefsumme am Ziel passt nicht: ' + $zielVoll) $zielVoll)
        }
        Write-WaechterProtokoll -Aktion 'Wiederherstellung' -Text ('{0} -> {1} (SHA256 {2})' -f $kopie, (ConvertTo-WaechterAnzeigeText $zielVoll), $soll)
        return (& $ergebnis $true ('Wiederhergestellt: ' + $zielVoll) $zielVoll)
    } catch {
        return (& $ergebnis $false ('Wiederherstellung fehlgeschlagen: ' + $_.Exception.Message) $zielVoll)
    }
}

function Get-WaechterZaehlung {
    param([AllowNull()][object[]]$Funde)
    $z = [ordered]@{ Kritisch = 0; Hoch = 0; Mittel = 0; Niedrig = 0; Info = 0 }
    foreach ($f in @($Funde)) { if ($null -ne $f -and $z.Contains([string]$f.Schwere)) { $z[[string]$f.Schwere]++ } }
    return $z
}

function Export-WaechterBerichtJson {
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][AllowNull()][object[]]$Funde,
        [Parameter(Mandatory = $true)][psobject]$Kontext,
        [AllowNull()][object[]]$Module,
        [long]$DauerMs = 0,
        [string]$Pfad
    )
    if ([string]::IsNullOrWhiteSpace($Pfad)) {
        $ordner = Get-WaechterPfad -Art Berichte -Erstellen
        $stamm = 'Bericht_' + $Kontext.Startzeit.ToString('yyyyMMdd_HHmmss', [System.Globalization.CultureInfo]::InvariantCulture)
        $Pfad = [System.IO.Path]::Combine($ordner, ($stamm + '.json'))
        $nummer = 1
        while ([System.IO.File]::Exists($Pfad) -or [System.IO.File]::Exists([System.IO.Path]::ChangeExtension($Pfad, '.html'))) {
            $nummer++
            if ($nummer -gt 999) { throw ('Kein freier Berichtsname fuer ' + $stamm + ' gefunden.') }
            $Pfad = [System.IO.Path]::Combine($ordner, ($stamm + '_' + $nummer + '.json'))
        }
    }
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($f in @($Funde)) { if ($null -ne $f) { $liste.Add($f) } }
    $bericht = [ordered]@{
        Format        = 'Waechter-Bericht'
        FormatVersion = 1
        Produkt       = $script:WaechterTitel
        EngineVersion = $script:WaechterVersion
        Erstellt      = (Get-WaechterZeitText (Get-Date))
        Startzeit     = (Get-WaechterZeitText $Kontext.Startzeit)
        Modus         = $Kontext.Modus
        Computer      = $Kontext.Computername
        Benutzer      = $Kontext.Benutzername
        IstAdmin      = $Kontext.IstAdmin
        Windows       = $Kontext.Windows
        Tage          = $Kontext.Tage
        Schnell       = $Kontext.Schnell
        ProjektPfade  = [string[]]$Kontext.ProjektPfade
        BibliotheksWurzeln = [string[]]$Kontext.BibliotheksWurzeln
        MitDefender   = [bool]$Kontext.MitDefender
        DauerMs       = $DauerMs
        Zaehlung      = (Get-WaechterZaehlung $liste.ToArray())
        Module        = @($Module)
        Funde         = $liste.ToArray()
    }
    Export-WaechterJson -Objekt $bericht -Pfad $Pfad -Tiefe 12
    return $Pfad
}

function Get-WaechterNeuesterBericht {
    param([string]$Modus)
    $ordner = Get-WaechterPfad -Art Berichte
    $np = Get-WaechterNetzwerkPruefung -Pfad $ordner
    if (-not $np.Ok) { Write-WaechterStatus -Typ Warnung ('Berichtsordner nicht gelesen: ' + $np.Grund); return $null }
    if (-not $np.Existiert -or $np.NurOnline) { return $null }
    $ordner = $np.Normiert
    if (-not [System.IO.Directory]::Exists($ordner)) { return $null }
    $reparse = [int][System.IO.FileAttributes]::ReparsePoint
    $bester = $null; $besterName = $null; $besteZeit = [datetime]::MinValue
    foreach ($f in (New-Object System.IO.DirectoryInfo($ordner)).EnumerateFiles('Bericht_*.json')) {
        if ($f.Name -notmatch '^Bericht_.+\.json\z') { continue }
        $fa = [int]$f.Attributes
        if (($fa -band $reparse) -ne 0 -or (Test-WaechterNurOnline $fa)) { continue }
        $kopf = Get-WaechterBerichtKopf -Pfad $f.FullName
        if ($null -eq $kopf -or -not $kopf.Gueltig) { continue }
        if (-not [string]::IsNullOrWhiteSpace($Modus) -and -not [string]::Equals([string]$kopf.Modus, $Modus, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        $zeit = $kopf.StartzeitUtc
        if ($null -eq $zeit) { $zeit = $f.LastWriteTimeUtc }
        if ($null -eq $bester -or $zeit -gt $besteZeit -or ($zeit -eq $besteZeit -and [string]::Compare($f.Name, $besterName, [System.StringComparison]::OrdinalIgnoreCase) -gt 0)) {
            $bester = $f.FullName; $besterName = $f.Name; $besteZeit = $zeit
        }
    }
    return $bester
}

function Get-WaechterBerichtKopf {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $text = $null
    try {
        $fs = [System.IO.File]::Open($Pfad, 'Open', 'Read', 'ReadWrite, Delete')
        try {
            $puffer = New-Object byte[] 8192
            $n = $fs.Read($puffer, 0, $puffer.Length)
            $text = [System.Text.Encoding]::UTF8.GetString($puffer, 0, $n)
        } finally { $fs.Dispose() }
    } catch { return $null }
    $kopf = [ordered]@{ Format = $null; FormatVersion = $null; Produkt = $null; Modus = $null; Startzeit = $null }
    $schnell = $false
    $anfang = [regex]::Match($text, ('\A' + [string][char]0xFEFF + '?\s*\{\s*"Format"\s*:\s*"([^"\\]*)"'))
    $ende = [regex]::Match($text, '"(?:Zaehlung|Module|Funde)"\s*:')
    if ($anfang.Success -and $ende.Success -and $ende.Index -gt $anfang.Index) {
        $bereich = $text.Substring(0, $ende.Index)
        $kopf.Format = $anfang.Groups[1].Value
        $m = [regex]::Match($bereich, '"FormatVersion"\s*:\s*([0-9]{1,6})\b');  if ($m.Success) { $kopf.FormatVersion = [int]$m.Groups[1].Value }
        $m = [regex]::Match($bereich, '"Produkt"\s*:\s*"([^"\\]*)"');           if ($m.Success) { $kopf.Produkt = $m.Groups[1].Value }
        $m = [regex]::Match($bereich, '"Modus"\s*:\s*"([A-Za-z]+)"');           if ($m.Success) { $kopf.Modus = $m.Groups[1].Value }
        $m = [regex]::Match($bereich, '"Startzeit"\s*:\s*"([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})"'); if ($m.Success) { $kopf.Startzeit = $m.Groups[1].Value }
        $schnell = ($null -ne $kopf.FormatVersion -and $null -ne $kopf.Produkt -and $null -ne $kopf.Modus -and $null -ne $kopf.Startzeit)
    }
    if (-not $schnell) {
        $kopf = [ordered]@{ Format = $null; FormatVersion = $null; Produkt = $null; Modus = $null; Startzeit = $null }
        try {
            $b = Import-WaechterJson -Pfad $Pfad
            if ($null -eq $b -or -not ($b -is [System.Management.Automation.PSCustomObject])) { return $null }
            foreach ($feld in @('Format', 'FormatVersion', 'Produkt', 'Modus', 'Startzeit')) {
                if ($null -ne $b.PSObject.Properties[$feld] -and $null -ne $b.$feld) { $kopf[$feld] = $b.$feld }
            }
        } catch { return $null }
    }
    if (-not [string]::Equals([string]$kopf.Format, 'Waechter-Bericht', [System.StringComparison]::Ordinal)) { return $null }
    $version = 0
    $gueltig = ([int]::TryParse([string]$kopf.FormatVersion, [System.Globalization.NumberStyles]::None, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$version) -and
        $version -eq 1 -and (Test-WaechterBerichtProdukt ([string]$kopf.Produkt)))
    $utc = $null
    $zeit = [datetime]::MinValue
    if ($null -ne $kopf.Startzeit -and [datetime]::TryParseExact([string]$kopf.Startzeit, 'yyyy-MM-ddTHH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::AssumeLocal, [ref]$zeit)) { $utc = $zeit.ToUniversalTime() }
    return [pscustomobject]@{ Format = [string]$kopf.Format; FormatVersion = $kopf.FormatVersion; Produkt = $kopf.Produkt
        Modus = $kopf.Modus; Startzeit = $kopf.Startzeit; StartzeitUtc = $utc; Gueltig = [bool]$gueltig }
}

function Get-WaechterBerichtModus {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $kopf = Get-WaechterBerichtKopf -Pfad $Pfad
    if ($null -eq $kopf) { return $null }
    return $kopf.Modus
}

function Import-WaechterBerichtJson {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $roh = Import-WaechterJson -Pfad $Pfad
    if ($null -eq $roh -or -not ($roh -is [System.Management.Automation.PSCustomObject]) -or
        -not [string]::Equals([string]$roh.Format, 'Waechter-Bericht', [System.StringComparison]::Ordinal)) {
        throw ('Kein gueltiger Waechter-Bericht: ' + $Pfad)
    }
    $version = 0
    if (-not [int]::TryParse([string]$roh.FormatVersion, [System.Globalization.NumberStyles]::None, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$version) -or $version -ne 1) {
        throw ('Nicht unterstuetzte Bericht-Version "' + (ConvertTo-WaechterAnzeigeText ([string]$roh.FormatVersion)) + '" (erwartet 1): ' + $Pfad)
    }
    if (-not (Test-WaechterBerichtProdukt ([string]$roh.Produkt))) {
        throw ('Bericht stammt nicht von ' + $script:WaechterTitel + ': ' + $Pfad)
    }
    $funde = [System.Collections.Generic.List[object]]::new()
    $verworfen = 0
    if ($null -ne $roh.PSObject.Properties['Funde']) {
        foreach ($f in @($roh.Funde)) {
            if ($null -eq $f) { continue }
            if (-not ($f -is [System.Management.Automation.PSCustomObject]) -or $null -eq $f.PSObject.Properties['Aktion']) { $verworfen++; continue }
            $aktion = ConvertTo-WaechterAktionKanonisch -Aktion $f.Aktion
            if ($null -eq $aktion) { $verworfen++; continue }
            $f.Aktion = $aktion
            if ($null -ne $f.PSObject.Properties['Daten']) { $f.Daten = ConvertTo-WaechterHashtable $f.Daten }
            if ($null -eq $f.PSObject.Properties['Indikatoren'] -or $null -eq $f.Indikatoren) { $f | Add-Member -NotePropertyName Indikatoren -NotePropertyValue ([string[]]@()) -Force }
            else { $f.Indikatoren = [string[]]@($f.Indikatoren) }
            if (-not (Test-WaechterFund $f)) { $verworfen++; continue }
            $f.Modul = Get-WaechterKanonischerWert -Wert ([string]$f.Modul) -Erlaubt @($script:WaechterModulPraefix.Keys)
            $f.Schwere = Get-WaechterKanonischerWert -Wert ([string]$f.Schwere) -Erlaubt $script:WaechterSchwereNamen
            $funde.Add($f)
        }
        $roh.Funde = $funde.ToArray()
    } else {
        $roh | Add-Member -NotePropertyName Funde -NotePropertyValue $funde.ToArray() -Force
    }
    if ($verworfen -gt 0) {
        Write-WaechterStatus -Typ Warnung ('Bericht ' + [System.IO.Path]::GetFileName($Pfad) + ': ' + $verworfen + ' Fund(e) ohne Pflichtfelder, mit ungueltiger Id oder mit ungueltiger/unbekannter Aktion verworfen.')
    }
    return $roh
}

function Test-WaechterBerichtProdukt {
    param([AllowNull()][AllowEmptyString()][string]$Produkt)
    if ($null -eq $Produkt) { return $false }
    foreach ($p in $script:WaechterBerichtProdukte) { if ([string]::Equals($p, $Produkt, [System.StringComparison]::Ordinal)) { return $true } }
    return $false
}

function Find-WaechterFund {
    param([AllowNull()][AllowEmptyCollection()][object[]]$Funde, [AllowNull()][AllowEmptyCollection()][string[]]$Ids)
    $index = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $mehrfach = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($f in $Funde) {
        if ($null -eq $f) { continue }
        $fid = [string]$f.Id
        if (-not (Test-WaechterFundId $fid)) { continue }
        if ($index.ContainsKey($fid)) { [void]$mehrfach.Add($fid) } else { $index.Add($fid, $f) }
    }
    $erg = [System.Collections.Hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($id in $Ids) {
        if (-not (Test-WaechterFundId $id)) { continue }
        if ($mehrfach.Contains($id)) {
            Write-WaechterStatus -Typ Warnung ('Id ' + $id + ' kommt im Bericht mehrfach vor - fuer diese Id gibt es keine Vorschau und keine Aktion.')
            continue
        }
        $treffer = $null
        if ($index.TryGetValue($id, [ref]$treffer)) { $erg[$id] = $treffer }
    }
    return $erg
}

$script:WaechterElementFehlerSchluessel = 'Waechter.ElementFehler'
$script:WaechterElementFehlerOhneKontext = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::Ordinal)

function Get-WaechterElementFehlerTabelle {
    param([AllowNull()][object]$Kontext)
    $k = $Kontext
    if ($null -eq $k) { $k = $script:WaechterAktiverKontext }
    $cache = $null
    if ($null -ne $k) { try { $cache = $k.Cache } catch { $cache = $null } }
    if ($cache -isnot [System.Collections.IDictionary]) { return , $script:WaechterElementFehlerOhneKontext }
    $tab = $null
    if ($cache.Contains($script:WaechterElementFehlerSchluessel)) { $tab = $cache[$script:WaechterElementFehlerSchluessel] }
    if ($tab -isnot [System.Collections.Generic.Dictionary[string,object]]) {
        $tab = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::Ordinal)
        $cache[$script:WaechterElementFehlerSchluessel] = $tab
    }
    return , $tab
}

$script:WaechterStapelZeileRegex = New-WaechterRegex -Muster '^\s*\S+\s+.*?, (?<datei>[a-z]:\\.+|\\\\.+):\s*\S+\s+(?<zeile>[0-9]{1,9})\s*\z'

function Get-WaechterFehlerBeschreibung {
    param([AllowNull()][object]$Fehler)
    $text = ''; $stelle = ''
    $rec = $null
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) { $rec = $Fehler }
    elseif ($Fehler -is [System.Management.Automation.IContainsErrorRecord]) { try { $rec = $Fehler.ErrorRecord } catch { $rec = $null } }
    if ($null -ne $rec) {
        try { $text = [string]$rec.Exception.Message } catch { $text = '' }
        if ([string]::IsNullOrWhiteSpace($text)) { try { $text = [string]$rec } catch { $text = '' } }
        try {
            $stapel = [string]$rec.ScriptStackTrace
            if (-not [string]::IsNullOrEmpty($stapel)) {
                $m = $script:WaechterStapelZeileRegex.Match($stapel.Split([char]10)[0].TrimEnd([char]13))
                if ($m.Success) { $stelle = ' (' + [System.IO.Path]::GetFileName($m.Groups['datei'].Value) + ', Zeile ' + $m.Groups['zeile'].Value + ')' }
            }
        } catch { $stelle = '' }
        if ($stelle.Length -eq 0) {
            try {
                $ii = $rec.InvocationInfo
                if ($null -ne $ii -and $ii.ScriptLineNumber -gt 0) {
                    $datei = ''
                    if (-not [string]::IsNullOrEmpty([string]$ii.ScriptName)) { $datei = [System.IO.Path]::GetFileName([string]$ii.ScriptName) + ', ' }
                    $stelle = ' (' + $datei + 'Zeile ' + $ii.ScriptLineNumber + ')'
                }
            } catch { $stelle = '' }
        }
    } elseif ($Fehler -is [System.Exception]) { $text = [string]$Fehler.Message }
    elseif ($null -ne $Fehler) { $text = [string]$Fehler }
    if ($null -eq $text) { $text = '' }
    $text = $text.Trim($script:WaechterAsciiLeerraum)
    if ($text.Length -eq 0) { $text = 'unbekannter Fehler' }
    return [pscustomobject]@{ Text = $text; Stelle = $stelle }
}

function Write-WaechterElementFehler {
    param([AllowNull()][object]$Kontext, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pruefung, [AllowNull()][object]$Fehler)
    $name = $Pruefung
    if ([string]::IsNullOrWhiteSpace($name)) { $name = '(ohne Namen)' }
    $beschreibung = Get-WaechterFehlerBeschreibung -Fehler $Fehler
    $tab = Get-WaechterElementFehlerTabelle -Kontext $Kontext
    $modul = [string]$script:WaechterAktuellesModul
    $schluessel = $modul + '|' + $name
    $eintrag = $null
    if ($tab.TryGetValue($schluessel, [ref]$eintrag)) { $eintrag.Anzahl = [int]$eintrag.Anzahl + 1; return }
    $tab[$schluessel] = [pscustomobject]@{ Modul = $modul; Pruefung = $name; Anzahl = 1; Gemeldet = 1; Erster = ($beschreibung.Text + $beschreibung.Stelle) }
    Write-WaechterStatus -Typ Warnung ($name + ': Ein Eintrag liess sich nicht auswerten und wurde uebersprungen: ' + (ConvertTo-WaechterAnzeigeText $beschreibung.Text) + $beschreibung.Stelle + '.')
}

function Write-WaechterElementFehlerSumme {
    param([AllowNull()][object]$Kontext)
    $tabellen = [System.Collections.Generic.List[object]]::new()
    $erste = Get-WaechterElementFehlerTabelle -Kontext $Kontext
    $tabellen.Add($erste)
    if (-not [object]::ReferenceEquals($erste, $script:WaechterElementFehlerOhneKontext)) { $tabellen.Add($script:WaechterElementFehlerOhneKontext) }
    foreach ($tab in $tabellen) {
        foreach ($eintrag in $tab.Values) {
            $anzahl = [int]$eintrag.Anzahl
            if ($anzahl -le 1 -or $anzahl -le [int]$eintrag.Gemeldet) { continue }
            $eintrag.Gemeldet = $anzahl
            Write-WaechterStatus -Typ Warnung ($eintrag.Pruefung + ': insgesamt ' + $anzahl + ' Eintraege nicht ausgewertet (erster Fehler: ' + (ConvertTo-WaechterAnzeigeText ([string]$eintrag.Erster)) + ').')
        }
    }
}

function Invoke-WaechterPruefung {
    param([Parameter(Mandatory = $true)][string]$Pruefung, [Parameter(Mandatory = $true)][scriptblock]$Block)
    $__wpUhr = [System.Diagnostics.Stopwatch]::StartNew()
    $__wpStand = [pscustomobject]@{ Fehler = 0; Erster = $null; Nativ = 0; NativErster = $null; Abbruch = $false }
    try {
        & $Block 2>&1 | & {
            process {
                if ($_ -is [System.Management.Automation.ErrorRecord]) {
                    if (([string]$_.FullyQualifiedErrorId).StartsWith('NativeCommandError', [System.StringComparison]::Ordinal)) {
                        $__wpStand.Nativ++
                        if ($null -eq $__wpStand.NativErster) { $__wpStand.NativErster = $_ }
                    } else {
                        $__wpStand.Fehler++
                        if ($null -eq $__wpStand.Erster) { $__wpStand.Erster = $_ }
                        Write-WaechterElementFehler -Kontext $null -Pruefung $Pruefung -Fehler $_
                    }
                } else { $_ }
            }
        }
    } catch {
        $__wpStand.Abbruch = $true
        $__wpB = Get-WaechterFehlerBeschreibung -Fehler $_
        $script:WaechterPruefFehler.Add([pscustomobject]@{ Modul = $script:WaechterAktuellesModul; Pruefung = $Pruefung; Fehler = $__wpB.Text })
        Write-WaechterStatus -Typ Warnung ("Pruefung '{0}' fehlgeschlagen: {1}{2}" -f $Pruefung, (ConvertTo-WaechterAnzeigeText $__wpB.Text), $__wpB.Stelle)
    }
    if ($__wpStand.Nativ -gt 0) {
        $__wpB = Get-WaechterFehlerBeschreibung -Fehler $__wpStand.NativErster
        Write-WaechterElementFehler -Kontext $null -Pruefung $Pruefung -Fehler ('Ein externes Programm schrieb ' + $__wpStand.Nativ + ' Zeile(n) auf stderr, erste: ' + $__wpB.Text + $__wpB.Stelle)
    }
    $__wpAnzahl = $__wpStand.Fehler + $__wpStand.Nativ
    if (-not $__wpStand.Abbruch -and $__wpAnzahl -gt 0) {
        $__wpText = $null
        if ($null -ne $__wpStand.Erster) { $__wpText = (Get-WaechterFehlerBeschreibung -Fehler $__wpStand.Erster).Text }
        else { $__wpText = 'stderr eines externen Programms: ' + (Get-WaechterFehlerBeschreibung -Fehler $__wpStand.NativErster).Text }
        if ($__wpAnzahl -gt 1) { $__wpText = $__wpText + ' (insgesamt ' + $__wpAnzahl + ' Fehler)' }
        $script:WaechterPruefFehler.Add([pscustomobject]@{ Modul = $script:WaechterAktuellesModul; Pruefung = $Pruefung; Fehler = $__wpText })
    }
    Write-WaechterStatus -Typ Detail ("Pruefung '{0}': {1} ms" -f $Pruefung, $__wpUhr.ElapsedMilliseconds)
}

$script:WaechterReparseTagMountPoint = [uint32]2684354563
$script:WaechterReparseTagSymlink = [uint32]2684354572
$script:WaechterReparseTagNamen = $null

function Get-WaechterReparseTagName {
    param([AllowNull()][object]$Tag)
    if ($null -eq $Tag) { return $null }
    $t = $null
    if ($Tag -is [uint32]) { $t = [uint32]$Tag }
    elseif ($Tag -is [int]) { $t = [BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$Tag), 0) }
    elseif ($Tag -is [long] -and [long]$Tag -ge 0 -and [long]$Tag -le [long][uint32]::MaxValue) { $t = [uint32][long]$Tag }
    if ($null -eq $t) { return $null }
    if ($null -eq $script:WaechterReparseTagNamen) {
        $d = [System.Collections.Generic.Dictionary[uint32,string]]::new()
        foreach ($paar in @(@('A0000003', 'MOUNT_POINT'), @('A000000C', 'SYMLINK'), @('A000001D', 'LX_SYMLINK'), @('8000001B', 'APPEXECLINK'),
                @('9000001A', 'CLOUD'), @('80000021', 'ONEDRIVE'), @('80000017', 'WOF'), @('80000013', 'DEDUP'), @('9000001C', 'PROJFS'),
                @('80000023', 'AF_UNIX'), @('80000014', 'NFS'), @('80000018', 'WCI'), @('A0000027', 'WCI_LINK'), @('A0000019', 'GLOBAL_REPARSE'),
                @('C0000004', 'HSM'), @('80000006', 'HSM2'), @('80000007', 'SIS'), @('8000000A', 'DFS'), @('80000012', 'DFSR'), @('8000001E', 'STORAGE_SYNC'))) {
            $d[[Convert]::ToUInt32([string]$paar[0], 16)] = [string]$paar[1]
        }
        $script:WaechterReparseTagNamen = $d
    }
    $name = $null
    if ($script:WaechterReparseTagNamen.TryGetValue($t, [ref]$name)) { return $name }
    if (([uint32]($t -band [uint32]4294905855)) -eq [uint32]2415919130) { return 'CLOUD' }
    return ('0x' + $t.ToString('X8', [System.Globalization.CultureInfo]::InvariantCulture))
}

function Get-WaechterLinkTagNativ {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    if ($null -eq $ExecutionContext.InvokeCommand.GetCommand('Get-WaechterReparseTag', [System.Management.Automation.CommandTypes]::Function)) { return $null }
    $r = $null
    try { $r = Get-WaechterReparseTag -Pfad $Pfad } catch { $r = $null }
    if ($null -eq $r -or -not [bool]$r.NameExakt -or -not [bool]$r.IstReparse -or -not ($r.Tag -is [uint32])) { return $null }
    return $r
}

$script:WaechterAktionTextFelder = [string[]]@('Typ', 'Methode', 'SollwertArt', 'Schluessel', 'Name', 'Pfad')
$script:WaechterAktionSollwertArten = [string[]]@('String', 'ExpandString', 'DWord', 'QWord', 'MultiString')
$script:WaechterAktionRegPfadRegex = New-WaechterRegex -MitGrossKlein -Muster '^[Hh][Kk](?:[Cc][Uu]|[Ll][Mm]|[Uu]|[Cc][Rr]):\\'

function Test-WaechterAktionRegPfad {
    param([AllowNull()][object]$Pfad)
    if (-not ($Pfad -is [string])) { return $false }
    return $script:WaechterAktionRegPfadRegex.IsMatch([string]$Pfad)
}

$script:WaechterKurznameRegex = New-WaechterRegex -MitGrossKlein -Muster '^(?=[^.]{2,8}(?:\.[^.]{0,3})?\z)[^.]*~[0-9]+(?:\.[^.]{0,3})?\z'

function Test-WaechterKurznameForm {
    param([AllowNull()][string]$Name)
    if ([string]::IsNullOrEmpty($Name)) { return $false }
    return $script:WaechterKurznameRegex.IsMatch($Name)
}

$script:WaechterNuGetOffiziell = [string[]]@('api.nuget.org', 'www.nuget.org', 'nuget.org')
$script:WaechterQuelleRand = [char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32, [char]34)
$script:WaechterQuelleHttpRegex = New-WaechterRegex -MitGrossKlein -Muster '^[Hh][Tt][Tt][Pp]([Ss]?)://'
$script:WaechterQuelleDateiRegex = New-WaechterRegex -MitGrossKlein -Muster '^[Ff][Ii][Ll][Ee]:'
$script:WaechterQuelleLocalhostRegex = New-WaechterRegex -MitGrossKlein -Muster '^[Ll][Oo][Cc][Aa][Ll][Hh][Oo][Ss][Tt]\z'
$script:WaechterQuelleWirtRegex = New-WaechterRegex -MitGrossKlein -Muster '^[A-Za-z0-9.\-]+\z'
$script:WaechterQuelleNurVerweiseRegex = New-WaechterRegex -MitGrossKlein -Muster '^(?:%[^%]+%)+\z'
$script:WaechterQuelleVerweisRegex = New-WaechterRegex -MitGrossKlein -Muster '%[^%]+%'

function Get-WaechterQuelleAnzeige {
    param([AllowNull()][AllowEmptyString()][string]$Quelle)
    if ([string]::IsNullOrEmpty($Quelle)) { return $Quelle }
    $o = [System.StringComparison]::Ordinal
    $grenzen = [char[]]@([char]'/', [char]'?', [char]'#', [char]'\')
    $text = $Quelle
    $ab = 0
    while ($ab -lt $text.Length) {
        $i = $text.IndexOf('://', $ab, $o)
        if ($i -lt 0) { break }
        $start = $i + 3
        $ende = $text.IndexOfAny($grenzen, $start)
        if ($ende -lt 0) { $ende = $text.Length }
        if ($ende -gt $start) {
            $at = $text.LastIndexOf([char]'@', $ende - 1, $ende - $start)
            if ($at -ge $start) { $text = $text.Substring(0, $start) + '***' + $text.Substring($at) }
        }
        $ab = $start
    }
    return $text
}

function Get-WaechterQuelleDateiArt {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Rest)
    $o = [System.StringComparison]::Ordinal
    $r = $Rest.Replace([char]'\', [char]'/')
    $pfad = $r
    if ($r.StartsWith('//', $o)) {
        if ($r.StartsWith('///', $o)) { $pfad = $r.Substring(3) }
        else {
            $nach = $r.Substring(2)
            $s = $nach.IndexOf([char]'/')
            $wirt = $nach; if ($s -ge 0) { $wirt = $nach.Substring(0, $s) }
            if (-not $script:WaechterQuelleLocalhostRegex.IsMatch($wirt)) { return 'netzwerk' }
            $pfad = ''; if ($s -ge 0) { $pfad = $nach.Substring($s + 1) }
        }
        if ($pfad.StartsWith('/', $o)) { return 'netzwerk' }
    }
    if ($pfad.Length -eq 0) { return $null }
    if (Test-WaechterNetzwerkPfad ($pfad.Replace([char]'%', [char]'_').Replace([char]'/', [char]'\'))) { return 'netzwerk' }
    return $null
}

function Get-WaechterPaketQuelleArt {
    param([AllowNull()][AllowEmptyString()][string]$Quelle, [AllowNull()][string[]]$Offiziell = $script:WaechterNuGetOffiziell)
    if ([string]::IsNullOrEmpty($Quelle)) { return $null }
    $q = $Quelle.Trim($script:WaechterQuelleRand)
    if ($q.Length -eq 0) { return $null }
    $o = [System.StringComparison]::Ordinal
    $h = $script:WaechterQuelleHttpRegex.Match($q)
    if ($h.Success) {
        $https = ($h.Groups[1].Length -gt 0)
        $u = $null
        if (-not [System.Uri]::TryCreate($q, [System.UriKind]::Absolute, [ref]$u) -or $null -eq $u) {
            if ($https) { return 'fremd' }
            return 'http'
        }
        if ($u.IsLoopback) { return $null }
        if (-not $https) { return 'http' }
        $typ = $u.HostNameType
        if ($typ -eq [System.UriHostNameType]::IPv4 -or $typ -eq [System.UriHostNameType]::IPv6) {
            $ip = $null
            if ([System.Net.IPAddress]::TryParse([string]$u.DnsSafeHost, [ref]$ip)) {
                $b = $ip.GetAddressBytes()
                if ($b.Length -eq 4) {
                    if (Test-WaechterPrivateIp ([int[]]@([int]$b[0], [int]$b[1], [int]$b[2], [int]$b[3]))) { return $null }
                } elseif ($ip.IsIPv6LinkLocal -or $ip.IsIPv6SiteLocal -or ([int]$b[0] -band 254) -eq 252) { return $null }
            }
            return 'ip'
        }
        $wirt = [string]$u.DnsSafeHost
        if ($script:WaechterQuelleWirtRegex.IsMatch($wirt)) {
            $klein = $wirt.ToLowerInvariant()
            foreach ($of in @($Offiziell)) {
                if ($null -ne $of -and [string]::Equals($klein, ([string]$of).ToLowerInvariant(), $o)) { return $null }
            }
        }
        return 'fremd'
    }
    if ($script:WaechterQuelleDateiRegex.IsMatch($q)) {
        $rest = $q.Substring(5)
        $art = Get-WaechterQuelleDateiArt -Rest $rest
        if ($null -eq $art -and $rest.IndexOf([char]'%') -ge 0) {
            $aufgeloest = $null
            try { $aufgeloest = [System.Uri]::UnescapeDataString($rest) } catch { $aufgeloest = $null }
            if ($null -ne $aufgeloest -and -not [string]::Equals($aufgeloest, $rest, $o)) { $art = Get-WaechterQuelleDateiArt -Rest $aufgeloest }
        }
        return $art
    }
    if (Test-WaechterNetzwerkPfad ($q.Replace([char]'%', [char]'_'))) { return 'netzwerk' }
    return $null
}

function Get-WaechterPaketQuelleUrteil {
    param([AllowNull()][AllowEmptyString()][string]$Wert, [AllowNull()][string[]]$Offiziell = $script:WaechterNuGetOffiziell, [switch]$Abgeschaltet)
    $erg = [pscustomobject]@{ Art = $null; Verschachtelt = $false; Abgeschaltet = [bool]$Abgeschaltet; Schwere = $null; Anzeige = (Get-WaechterQuelleAnzeige -Quelle $Wert) }
    if ([string]::IsNullOrEmpty($Wert)) { return $erg }
    $o = [System.StringComparison]::Ordinal
    $lesarten = [System.Collections.Generic.List[string]]::new()
    $ex = Expand-WaechterUmgebung -Text $Wert
    $erg.Verschachtelt = [bool]$ex.Verschachtelt
    if ([bool]$ex.Geaendert) { $lesarten.Add([string]$ex.Text) }
    $lesarten.Add($Wert)
    $rang = 0
    foreach ($l in $lesarten) {
        $formen = [System.Collections.Generic.List[string]]::new()
        $formen.Add($l)
        $ohne = $l.Trim()
        if ($ohne.Length -gt 0 -and -not [string]::Equals($ohne, $l, $o)) { $formen.Add($ohne) }
        foreach ($f in $formen) {
            $art = Get-WaechterPaketQuelleArt -Quelle $f -Offiziell $Offiziell
            $r = 0
            if ([string]::Equals($art, 'fremd', $o)) { $r = 1 } elseif ($null -ne $art) { $r = 2 }
            if ($r -gt $rang) { $rang = $r; $erg.Art = $art }
        }
    }
    if ($rang -ge 2 -or $erg.Verschachtelt) { $erg.Schwere = 'Mittel' } elseif ($rang -eq 1) { $erg.Schwere = 'Info' }
    if ($Abgeschaltet -and $null -ne $erg.Schwere) { $erg.Schwere = 'Info' }
    return $erg
}

function Test-WaechterKlartextPasswort {
    param([AllowNull()][AllowEmptyString()][string]$Wert)
    if ([string]::IsNullOrEmpty($Wert) -or $Wert.Trim($script:WaechterAsciiLeerraum).Length -eq 0) { return $false }
    if (-not $script:WaechterQuelleNurVerweiseRegex.IsMatch($Wert)) { return $true }
    foreach ($m in $script:WaechterQuelleVerweisRegex.Matches($Wert)) {
        if (-not [bool](Expand-WaechterUmgebung -Text $m.Value).Geaendert) { return $true }
    }
    return $false
}

function Get-WaechterNuGetAbgeschaltet {
    param([AllowNull()][AllowEmptyString()][string]$Text, [AllowNull()][System.Xml.XmlDocument]$Dokument)
    $erg = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    $o = [System.StringComparison]::Ordinal
    $doc = $Dokument
    if ($null -eq $doc) {
        if ([string]::IsNullOrEmpty($Text)) { return ,$erg }
        try {
            $einst = [System.Xml.XmlReaderSettings]::new()
            $einst.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
            $einst.XmlResolver = $null
            $neu = [System.Xml.XmlDocument]::new()
            $neu.XmlResolver = $null
            $sr = [System.IO.StringReader]::new($Text)
            $xr = [System.Xml.XmlReader]::Create($sr, $einst)
            try { $neu.Load($xr) } finally { $xr.Dispose(); $sr.Dispose() }
            $doc = $neu
        } catch { return ,$erg }
    }
    $wurzel = $doc.DocumentElement
    if ($null -eq $wurzel -or -not [string]::Equals([string]$wurzel.Name, 'configuration', $o) -or ([string]$wurzel.NamespaceURI).Length -ne 0) { return ,$erg }
    $abschnitt = $null
    $anzahl = 0
    foreach ($k in $wurzel.ChildNodes) {
        if ($k.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
        if ([string]::Equals([string]$k.Name, 'disabledPackageSources', $o)) { $abschnitt = $k; $anzahl++ }
    }
    if ($anzahl -ne 1 -or ([string]$abschnitt.NamespaceURI).Length -ne 0) { return ,$erg }
    foreach ($e in $abschnitt.ChildNodes) {
        if ($e.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
        if ([string]::Equals([string]$e.Name, 'clear', $o)) { $erg.Clear(); continue }
        if (-not [string]::Equals([string]$e.Name, 'add', $o) -or -not $e.HasAttribute('key') -or -not $e.HasAttribute('value')) { continue }
        if ([string]::Equals([string]$e.GetAttribute('value'), 'true', $o)) { [void]$erg.Add([string]$e.GetAttribute('key')) }
    }
    return ,$erg
}

$script:WaechterNichtDurchsuchtNurOnlineText = 'Ordner liegt nur online (Cloud-Platzhalter), nicht durchsucht - schon die Suche darin laedt aus dem Netz'
$script:WaechterNichtDurchsuchtReparseText = 'Ordner mit Reparse-Punkt, weder Link noch lokaler Cloud-Ordner, nicht durchsucht'

function Test-WaechterNurOnline {
    param([int]$Attribute)
    return (($Attribute -band [int]$script:WaechterNurOnlineMaske) -ne 0)
}

function Test-WaechterCloudOrdner {
    param([AllowNull()][object]$LinkDaten, [int]$Attribute)
    if ($null -eq $LinkDaten) { return $false }
    if (Test-WaechterNurOnline $Attribute) { return $false }
    if (-not ($LinkDaten.IstLink -is [bool]) -or [bool]$LinkDaten.IstLink) { return $false }
    if ($null -ne $LinkDaten.Fehler) { return $false }
    return [string]::Equals([string](Get-WaechterReparseTagName -Tag $LinkDaten.Tag), 'CLOUD', [System.StringComparison]::Ordinal)
}

function New-WaechterNichtDurchsuchtEintrag {
    param([Parameter(Mandatory = $true)][string]$Pfad, [int]$Attribute, [AllowNull()][object]$LinkDaten)
    $nurOnline = Test-WaechterNurOnline $Attribute
    $tag = $null; $tagName = $null
    if ($null -ne $LinkDaten) { $tagName = Get-WaechterReparseTagName -Tag $LinkDaten.Tag; if ($null -ne $tagName) { $tag = $LinkDaten.Tag } }
    $grund = $script:WaechterNichtDurchsuchtReparseText + ' (Art nicht lesbar)'
    if ($nurOnline) { $grund = $script:WaechterNichtDurchsuchtNurOnlineText }
    elseif ($null -ne $tagName) { $grund = $script:WaechterNichtDurchsuchtReparseText + ' (' + $tagName + ')' }
    return [pscustomobject]@{ Pfad = $Pfad; Attribute = [int]$Attribute; NurOnline = $nurOnline; Tag = $tag; TagName = $tagName; Grund = $grund }
}

$script:WaechterLinkGesperrtText = 'Link-Daten gesperrt (Zugriff verweigert), Ziel unbekannt - Art laut Verzeichniseintrag'

function Test-WaechterZugriffVerweigert {
    param([AllowNull()][object]$Fehler)
    if ($Fehler -is [System.UnauthorizedAccessException]) { return $true }
    if ($Fehler -is [System.ComponentModel.Win32Exception]) { return ([int]$Fehler.NativeErrorCode -eq 5) }
    return $false
}

$script:WaechterPthMuster = $null
$script:WaechterPthMaxFinderBytes = 1MB
$script:WaechterPthPytestCovHinweis = 'Sieht aus wie die Startdatei von pytest-cov (Testabdeckung fuer Python). Wenn du pytest-cov selbst installiert hast und die Datei unveraendert ist, kannst du sie auf die Ausnahmeliste setzen.'

function Initialize-WaechterPthMuster {
    if ($null -ne $script:WaechterPthMuster) { return }
    $py = [System.Collections.Generic.List[object]]::new()
    $neu = {
        param([string]$Name, [string]$Muster, [string]$Text)
        $py.Add([pscustomobject]@{ Name = (ConvertFrom-WaechterPlatzhalter $Name); Regex = (New-WaechterRegex -MitGrossKlein -Muster (ConvertFrom-WaechterPlatzhalter $Muster))
            Text = (ConvertFrom-WaechterPlatzhalter $Text) })
    }
    $ausf = '(?:exec|{{JsAusf|k}}|compile|execfile)'
    & $neu 'py-exec' ('(?<![\w.])' + $ausf + '\s*\(|\b(?:builtins|__builtins__)\b[^;\r\n]{0,40}\b' + $ausf + '\b|[''"]' + $ausf + '[''"]') 'fuehrt Text als Python-Code aus (exec, {{JsAusf|k}}, compile)'
    & $neu 'py-base64' '\b(?:base64|binascii|{{B64Py|k}}|b32decode|b16decode|b85decode|a85decode|a2b_base64|decodebytes|decodestring)\b' 'dekodiert Base64-Text (base64)'
    & $neu 'py-dekodieren' '\b(?:zlib|marshal|lzma|bz2|gzip|zipimport|pickle|codecs)\b|\bbytes\s*\.\s*fromhex\b' 'entpackt oder dekodiert Daten (zlib, marshal, codecs ...)'
    & $neu 'py-{{UnterProz|k}}' '\b(?:{{UnterProz|k}}|popen2|pty)\b|\bos\s*\.\s*(?:popen\d?|spawn[lv]p?e?|exec[lv]p?e?|startfile|posix_spawnp?)\b|\bfrom\s+os\s+import\b[^;\r\n]*\b(?:popen|spawn\w*|exec[lv]\w*|startfile)\b' 'startet andere Programme ({{UnterProz|k}}, os.popen, os.startfile ...)'
    & $neu 'py-os-system' '\b(?:os|nt|posix)\s*\.\s*system\b|\bfrom\s+(?:os|nt|posix)\s+import\b[^;\r\n]*\bsystem\b' 'startet Befehle ueber die Konsole (os.system)'
    & $neu 'py-netz' '\b(?:urllib\d?|urllib3|socket|http\.client|httplib\d?|requests|httpx|aiohttp|ftplib|smtplib|telnetlib|xmlrpc|websockets?|paramiko)\b|\burl(?:open|retrieve)\b' 'greift auf das Netz zu (urllib, socket, requests ...)'
    & $neu 'py-ctypes' '\b(?:ctypes|_ctypes|cffi|windll|oledll|WinDLL)\b' 'ruft Windows-Funktionen direkt auf (ctypes)'
    $id = '[A-Za-z_][A-Za-z0-9_]*'
    $pkg = '''' + $id + '(?:\.' + $id + ')*'''
    $nm = '''' + $id + ''''
    $tupel = '\(''' + $id + ''',\)|\(''' + $id + '''(?:, ''' + $id + ''')+\)'
    $str = '''(?:[^''\\\r\n]|\\[^\r\n])*''|"(?:[^"\\\r\n]|\\[^\r\n])*"'
    $wurzel = 'sys\._getframe\(1\)\.f_locals\[''sitedir''\]|' + $str
    $mfs = '(?:has_mfs and )?'
    $nspkg = @(
        'has_mfs = sys\.version_info > \(3, 5\)',
        'pep420 = sys\.version_info > \(3, 3\)',
        ('p = os\.path\.join\((?:' + $wurzel + '), \*(?:' + $tupel + ')\)'),
        ('importlib = ' + $mfs + '__import__\(''importlib\.util''\)'),
        ($mfs + '__import__\(''importlib\.machinery''\)'),
        ('m = ' + $mfs + 'sys\.modules\.setdefault\(' + $pkg + ', importlib\.util\.module_from_spec\(importlib\.machinery\.PathFinder\.find_spec\(' + $pkg + ', \[os\.path\.dirname\(p\)\]\)\)\)'),
        ('m = m or sys\.modules\.setdefault\(' + $pkg + ', types\.ModuleType\(' + $pkg + '\)\)'),
        'mp = \(m or \[\]\) and m\.__dict__\.setdefault\(''__path__'',\[\]\)',
        '\(p not in mp\) and mp\.append\(p\)',
        'ie = os\.path\.exists\(os\.path\.join\(p,''__init__\.py''\)\)',
        ('m = not ie and (?:not pep420 and )?sys\.modules\.setdefault\(' + $pkg + ', types\.ModuleType\(' + $pkg + '\)\)'),
        ('m and setattr\(sys\.modules\[' + $pkg + '\], ' + $nm + ', m\)'))
    $script:WaechterPthMuster = [pscustomobject]@{
        PyMerkmale        = $py.ToArray()
        KonsolenIndikator = (ConvertFrom-WaechterPlatzhalter '{{KonsHost}}-{{KonsKopflos}}')
        PthZeilenAlt      = (New-WaechterRegex -MitGrossKlein -Muster '\r\n|\r|\n')
        PthZeilenNeu      = (New-WaechterRegex -MitGrossKlein -Muster '\r\n|[\r\n\x0B\x0C\x1C\x1D\x1E\x85\u2028\u2029]')
        PthDistutils      = (New-WaechterRegex -MitGrossKlein -Muster '^import os; var = ''SETUPTOOLS_USE_DISTUTILS''; enabled = os\.environ\.get\(var, ''(?:local|stdlib)''\) == ''local''; enabled and __import__\(''_distutils_hack''\)\.add_shim\(\);?\z')
        PthEditable       = (New-WaechterRegex -MitGrossKlein -Muster '^import (__editable___[A-Za-z0-9_]+_finder); ?\1\.install\(\)\z')
        PthEasyInstall    = [string[]]@('import sys; sys.__plen = len(sys.path)',
                                'import sys; new = sys.path[sys.__plen:]; del sys.path[sys.__plen:]; p = getattr(sys, ''__egginsert'', 0); sys.path[p:p] = new; sys.__egginsert = p + len(new)',
                                'import sys; new=sys.path[sys.__plen:]; del sys.path[sys.__plen:]; p=getattr(sys,''__egginsert'',0); sys.path[p:p]=new; sys.__egginsert = p+len(new)')
        PthAnweisung      = (New-WaechterRegex -MitGrossKlein -Muster '(?:''(?:[^''\\\r\n]|\\.)*''|"(?:[^"\\\r\n]|\\.)*"|[^;''"])+')
        NspkgAnweisung    = (New-WaechterRegex -MitGrossKlein -Muster ('^(?:' + ($nspkg -join '|') + ')\z'))
        PyCode            = (New-WaechterRegex -MitGrossKlein -Muster '(?<lit>[rRbBuU]{0,2}(?:''''''[\s\S]*?''''''|"""[\s\S]*?"""|''(?:[^''\\\r\n]|\\.)*''|"(?:[^"\\\r\n]|\\.)*"))|(?<kom>#[^\r\n]*)')
        FinderZuweisung   = (New-WaechterRegex -MitGrossKlein -Muster '^(?:MAPPING|NAMESPACES|PATH_PLACEHOLDER)(?:[ \t]*:[ \t]*[A-Za-z_][\w\[\], .]*)?[ \t]*=(?!=)(.*)\z')
        FinderNurDaten    = (New-WaechterRegex -MitGrossKlein -Muster '^[\s{}\[\](),:+'']*\z')
        ZeichenketteNeu   = (New-WaechterRegex -MitGrossKlein -Muster '[rRbBuU]{0,2}(?:''(?:[^''\\\r\n]|\\.)*''|"(?:[^"\\\r\n]|\\.)*")')
        KeinBezeichner    = (New-WaechterRegex -MitGrossKlein -Muster '[^A-Za-z0-9_]')
        PytestCovMerkmale = [System.Collections.Generic.HashSet[string]]::new([string[]]@('python-pth', 'py-exec', (ConvertFrom-WaechterPlatzhalter 'py-{{UnterProz|k}}')), [System.StringComparer]::Ordinal)
    }
}

function ConvertFrom-WaechterPthBytes {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $n = $Bytes.Length
    $start = 0
    if ($n -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { $start = 3 }
    $text = $null
    try { $text = [System.Text.UTF8Encoding]::new($false, $true).GetString($Bytes, $start, $n - $start) }
    catch {
        if (-not ((Get-WaechterInnererFehler $_.Exception) -is [System.Text.DecoderFallbackException])) { throw }
        return [pscustomobject]@{ Text = [System.Text.Encoding]::Default.GetString($Bytes); Kodierung = 'ANSI' }
    }
    return [pscustomobject]@{ Text = $text; Kodierung = 'UTF-8' }
}

function Test-WaechterPthImport {
    param([AllowEmptyString()][string]$Zeile)
    return ($Zeile.StartsWith('import ', [System.StringComparison]::Ordinal) -or $Zeile.StartsWith('import' + [char]9, [System.StringComparison]::Ordinal))
}

function Test-WaechterNspkgZeile {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Zeile)
    $m = $script:WaechterPthMuster
    $pos = 0; $nr = 0
    foreach ($mt in $m.PthAnweisung.Matches($Zeile)) {
        if ($mt.Index -ne $pos) { return $false }
        $a = $mt.Value.Trim([char[]]@([char]32, [char]9))
        if ($nr -eq 0) { if (-not [string]::Equals($a, 'import sys, types, os', [System.StringComparison]::Ordinal)) { return $false } }
        elseif (-not $m.NspkgAnweisung.IsMatch($a)) { return $false }
        $nr++
        $pos = $mt.Index + $mt.Length
        if ($pos -lt $Zeile.Length) {
            if ([int]$Zeile[$pos] -ne 59) { return $false }
            $pos++
        }
    }
    return ($nr -ge 2 -and $pos -ge $Zeile.Length)
}

function Get-WaechterPthVorlage {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Zeile, [Parameter(Mandatory = $true)][string]$Name)
    $m = $script:WaechterPthMuster
    $o = [System.StringComparison]::Ordinal; $oic = [System.StringComparison]::OrdinalIgnoreCase
    $z = $Zeile.TrimEnd([char[]]@([char]32, [char]9))
    if ([string]::Equals($Name, 'distutils-precedence.pth', $oic) -and $m.PthDistutils.IsMatch($z)) { return [pscustomobject]@{ Art = 'setuptools'; Finder = $null } }
    if ([string]::Equals($Name, '_virtualenv.pth', $oic) -and [string]::Equals($z, 'import _virtualenv', $o)) { return [pscustomobject]@{ Art = 'virtualenv'; Finder = $null } }
    if ([string]::Equals($Name, 'pywin32.pth', $oic) -and [string]::Equals($z, 'import pywin32_bootstrap', $o)) { return [pscustomobject]@{ Art = 'pywin32'; Finder = $null } }
    if ([string]::Equals($Name, 'easy-install.pth', $oic)) {
        $ohne = $z.TrimEnd([char[]]@([char]59, [char]32, [char]9))
        foreach ($v in $m.PthEasyInstall) { if ([string]::Equals($ohne, $v, $o)) { return [pscustomobject]@{ Art = 'easy-install'; Finder = $null } } }
    }
    if ($Name.EndsWith('-nspkg.pth', $oic) -and (Test-WaechterNspkgZeile -Zeile $z)) { return [pscustomobject]@{ Art = 'nspkg'; Finder = $null } }
    if ($Name.Length -gt 16 -and $Name.StartsWith('__editable__', $oic) -and $Name.EndsWith('.pth', $oic)) {
        $mt = $m.PthEditable.Match($z)
        if ($mt.Success) {
            $erwartet = $m.KeinBezeichner.Replace($Name.Substring(0, $Name.Length - 4) + '.finder', '_')
            if ([string]::Equals($mt.Groups[1].Value, $erwartet, $o)) { return [pscustomobject]@{ Art = 'editable'; Finder = $erwartet } }
        }
    }
    return $null
}

function Get-WaechterPthAnalyse {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][string]$Name)
    $m = $script:WaechterPthMuster
    $liste = [System.Collections.Generic.List[object]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    $anfaenge = [System.Collections.Generic.List[int]]::new()
    $anfaenge.Add(0)
    foreach ($t in $m.PthZeilenAlt.Matches($Text)) { $anfaenge.Add($t.Index + $t.Length) }
    for ($runde = 0; $runde -lt 2; $runde++) {
        $trenner = $m.PthZeilenAlt
        if ($runde -eq 1) { $trenner = $m.PthZeilenNeu }
        $anfang = 0
        $treffer = $trenner.Matches($Text)
        for ($i = 0; $i -le $treffer.Count; $i++) {
            $ende = $Text.Length
            if ($i -lt $treffer.Count) { $ende = $treffer[$i].Index }
            $z = $Text.Substring($anfang, $ende - $anfang)
            if ((Test-WaechterPthImport $z) -and $gesehen.Add($z)) {
                $versteckt = ($anfang -gt 0 -and [int]$Text[$anfang - 1] -ne 10 -and [int]$Text[$anfang - 1] -ne 13)
                $nr = $anfaenge.BinarySearch($anfang)
                if ($nr -lt 0) { $nr = (-bnot $nr) - 1 }
                $v = Get-WaechterPthVorlage -Zeile $z -Name $Name
                $art = $null; $finder = $null
                if ($null -ne $v) { $art = $v.Art; $finder = $v.Finder }
                $liste.Add([pscustomobject]@{ Text = $z; Nummer = ($nr + 1); Versteckt = $versteckt; Vorlage = $art; Finder = $finder })
            }
            if ($i -lt $treffer.Count) { $anfang = $treffer[$i].Index + $treffer[$i].Length }
        }
    }
    return ,$liste
}

function ConvertTo-WaechterPyOhneKommentar {
    param([AllowEmptyString()][string]$Text)
    if ([string]::IsNullOrEmpty($Text) -or -not $Text.Contains('#')) { return $Text }
    $sb = [System.Text.StringBuilder]::new($Text.Length)
    $pos = 0
    foreach ($mt in $script:WaechterPthMuster.PyCode.Matches($Text)) {
        if (-not $mt.Groups['kom'].Success) { continue }
        [void]$sb.Append($Text, $pos, $mt.Index - $pos)
        $pos = $mt.Index + $mt.Length
    }
    [void]$sb.Append($Text, $pos, $Text.Length - $pos)
    return $sb.ToString()
}

function Get-WaechterPyBewertung {
    param([AllowEmptyString()][string]$Text)
    $m = $script:WaechterPthMuster
    $t = ConvertTo-WaechterPyOhneKommentar -Text $Text
    $ind = [System.Collections.Generic.List[string]]::new()
    $texte = [System.Collections.Generic.List[string]]::new()
    foreach ($p in $m.PyMerkmale) { if ($p.Regex.IsMatch($t)) { $ind.Add($p.Name); $texte.Add($p.Text) } }
    $befehl = Test-WaechterBefehl -Text $t
    foreach ($tr in $befehl.Treffer) {
        $n = [string]$tr.Name
        if (-not $ind.Contains($n)) { $ind.Add($n); $texte.Add([string]$tr.Beschreibung) }
    }
    $schwere = 'Niedrig'
    if ($ind.Count -gt 0) { $schwere = 'Hoch' }
    $kritisch = ($befehl.Punkte -ge 80)
    foreach ($x in $befehl.Indikatoren) { if ([string]::Equals([string]$x, $m.KonsolenIndikator, [System.StringComparison]::Ordinal)) { $kritisch = $true } }
    if ($kritisch) { $schwere = 'Kritisch' }
    return [pscustomobject]@{ Indikatoren = [string[]]$ind.ToArray(); Texte = [string[]]$texte.ToArray(); Punkte = [int]$befehl.Punkte; Schwere = $schwere }
}

function Get-WaechterFinderPruefText {
    param([AllowEmptyString()][string]$Text)
    $m = $script:WaechterPthMuster
    $sb = [System.Text.StringBuilder]::new($Text.Length + 16)
    foreach ($z in $m.PthZeilenAlt.Split($Text)) {
        $mt = $m.FinderZuweisung.Match($z)
        if ($mt.Success -and $m.FinderNurDaten.IsMatch($m.ZeichenketteNeu.Replace($mt.Groups[1].Value, ''''''))) { [void]$sb.Append([char]10); continue }
        [void]$sb.Append($z).Append([char]10)
    }
    return $sb.ToString()
}

function ConvertFrom-WaechterFinderBytes {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes, [int]$Anzahl)
    $n = $Anzahl
    if ($n -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { return [System.Text.Encoding]::UTF8.GetString($Bytes, 3, $n - 3) }
    if ($n -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) { return [System.Text.Encoding]::Unicode.GetString($Bytes, 2, $n - 2) }
    if ($n -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) { return [System.Text.Encoding]::BigEndianUnicode.GetString($Bytes, 2, $n - 2) }
    return [System.Text.Encoding]::UTF8.GetString($Bytes, 0, $n)
}

function Get-WaechterFinderPruefung {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Finder)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $pyPfad = $Ordner + '\' + $Finder + '.py'
    if ($Ordner.EndsWith('\', [System.StringComparison]::Ordinal)) { $pyPfad = $Ordner + $Finder + '.py' }
    $erg = [pscustomobject]@{ Ok = $false; Grund = $null; Indikatoren = [string[]]@(); Pfad = $pyPfad; Bewertung = $null; Sha256 = $null; Fehler = $null }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $pyPfad
    $sperre = Get-WaechterSperrGrund $pr
    $voll = [string]$pr.Normiert
    if ($null -eq $sperre -and $voll.LastIndexOf([char]'\') -lt 2) { $sperre = $script:WaechterKeinPfadText }
    if ($null -ne $sperre) { $erg.Grund = 'Das Finder-Modul ' + $Finder + '.py wurde nicht geprueft: ' + $sperre; return $erg }
    $basis = $voll.Substring(0, $voll.LastIndexOf([char]'\') + 1)
    try {
        $vorrang = $null
        if ([System.IO.Directory]::Exists($basis + $Finder)) { $vorrang = 'der Ordner ' + $Finder }
        else {
            $en = [System.IO.DirectoryInfo]::new($basis).EnumerateFiles($Finder + '.*').GetEnumerator()
            try {
                while ($en.MoveNext()) {
                    $n = $en.Current.Name
                    if ($n.StartsWith($Finder + '.', $oic) -and $n.EndsWith('.pyd', $oic)) { $vorrang = 'die Programmbibliothek ' + $n; break }
                }
            } finally { $en.Dispose() }
        }
        if ($null -ne $vorrang) {
            $erg.Grund = 'Neben dem Finder liegt ' + $vorrang + '; Python laedt sie beim Import statt ' + $Finder + '.py (bei Editable-Installationen unueblich).'
            $erg.Indikatoren = [string[]]@('python-finder-vorrang')
            return $erg
        }
        $fi = [System.IO.FileInfo]::new($voll)
        if (-not $fi.Exists) { $erg.Grund = 'Das Finder-Modul ' + $Finder + '.py fehlt; Python sucht es dann an anderen Orten.'; return $erg }
        $a = [int]$fi.Attributes
        if (($a -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0 -or (Test-WaechterNurOnline $a)) {
            $erg.Grund = 'Das Finder-Modul ' + $fi.Name + ' ist ein Link oder liegt nur online und wurde nicht geoeffnet.'
            return $erg
        }
        if ($fi.Length -gt $script:WaechterPthMaxFinderBytes) {
            $erg.Grund = 'Das Finder-Modul ' + $fi.Name + ' ist groesser als 1 MB (bei Editable-Installationen unueblich) und wurde nicht geprueft.'
            return $erg
        }
        $s = [System.IO.FileStream]::new($voll, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read,
            ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete), 4096, [System.IO.FileOptions]::None)
        try {
            $laenge = [int][Math]::Min([long]$s.Length, [long]$script:WaechterPthMaxFinderBytes)
            $puffer = New-Object byte[] $laenge
            $gesamt = 0
            while ($gesamt -lt $laenge) {
                $g = $s.Read($puffer, $gesamt, $laenge - $gesamt)
                if ($g -le 0) { break }
                $gesamt += $g
            }
            $bew = Get-WaechterPyBewertung -Text (Get-WaechterFinderPruefText -Text (ConvertFrom-WaechterFinderBytes -Bytes $puffer -Anzahl $gesamt))
            $erg.Ok = $true
            if ($bew.Indikatoren.Length -gt 0) {
                $erg.Bewertung = $bew
                $sha = [System.Security.Cryptography.SHA256]::Create()
                try { [void]$s.Seek(0, [System.IO.SeekOrigin]::Begin); $erg.Sha256 = [System.BitConverter]::ToString($sha.ComputeHash($s)).Replace('-', '').ToLowerInvariant() }
                finally { $sha.Dispose() }
            }
        } finally { $s.Dispose() }
    } catch {
        $erg.Ok = $false; $erg.Bewertung = $null; $erg.Sha256 = $null; $erg.Fehler = $_
        $erg.Grund = 'Das Finder-Modul ' + $Finder + '.py liess sich nicht pruefen.'
    }
    return $erg
}

function Get-WaechterPthBewertung {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Pfad, [AllowNull()][AllowEmptyString()][string]$Text, [AllowNull()][byte[]]$Bytes, [switch]$OhneFinder)
    Initialize-WaechterPthMuster
    $kodierung = 'Text'
    if ($PSBoundParameters.ContainsKey('Bytes') -and $null -ne $Bytes) {
        $d = ConvertFrom-WaechterPthBytes -Bytes $Bytes
        $Text = $d.Text; $kodierung = $d.Kodierung
    } elseif (-not $PSBoundParameters.ContainsKey('Text')) { throw 'Get-WaechterPthBewertung: -Text oder -Bytes fehlt.' }
    if ($null -eq $Text) { $Text = '' }
    $p = $Pfad.Replace([char]'/', [char]'\')
    $k = $p.LastIndexOf([char]'\')
    $name = $p.Substring($k + 1)
    $ordner = ''
    if ($k -gt 0) { $ordner = $p.Substring(0, $k) }
    $zeilen = Get-WaechterPthAnalyse -Text $Text -Name $name
    $unbekannt = [System.Collections.Generic.List[object]]::new()
    $vorlagen = [System.Collections.Generic.List[string]]::new()
    $gruende = [System.Collections.Generic.List[string]]::new()
    $fehler = [System.Collections.Generic.List[object]]::new()
    $finderListe = [System.Collections.Generic.List[object]]::new()
    $vorrangInd = [System.Collections.Generic.List[string]]::new()
    $versteckt = $false
    foreach ($z in $zeilen) {
        $bekannt = (-not [string]::IsNullOrEmpty([string]$z.Vorlage))
        if ($bekannt -and -not [string]::IsNullOrEmpty([string]$z.Finder)) {
            if ($OhneFinder -or $ordner.Length -eq 0) {
                $bekannt = $false
                $g = 'Das Finder-Modul ' + [string]$z.Finder + '.py wurde nicht geprueft.'
                if (-not $gruende.Contains($g)) { $gruende.Add($g) }
            } else {
                $fp = Get-WaechterFinderPruefung -Ordner $ordner -Finder ([string]$z.Finder)
                if ($null -ne $fp.Fehler) { $fehler.Add([pscustomobject]@{ Pfad = [string]$fp.Pfad; Fehler = $fp.Fehler }) }
                if ($null -ne $fp.Bewertung) {
                    $fi = [System.Collections.Generic.List[string]]::new(); $fi.Add('python-pth-finder')
                    foreach ($x in $fp.Bewertung.Indikatoren) { if (-not $fi.Contains($x)) { $fi.Add($x) } }
                    $finderListe.Add([pscustomobject]@{ Pfad = [string]$fp.Pfad; Name = ([string]$z.Finder + '.py'); Schwere = $fp.Bewertung.Schwere
                        Indikatoren = [string[]]$fi.ToArray(); Texte = [string[]]$fp.Bewertung.Texte; Punkte = [int]$fp.Bewertung.Punkte; Sha256 = $fp.Sha256 })
                }
                if (-not $fp.Ok) {
                    $bekannt = $false
                    $g = [string]$fp.Grund
                    if ($g.Length -gt 0 -and -not $gruende.Contains($g)) { $gruende.Add($g) }
                    foreach ($x in $fp.Indikatoren) { if (-not $vorrangInd.Contains($x)) { $vorrangInd.Add($x) } }
                }
            }
        }
        if ($bekannt) {
            if (-not $vorlagen.Contains([string]$z.Vorlage)) { $vorlagen.Add([string]$z.Vorlage) }
            continue
        }
        $unbekannt.Add($z)
        if ($z.Versteckt) { $versteckt = $true }
    }
    $schwere = $null; $zeile = $null; $nummer = 0; $punkte = 0
    $texte = [string[]]@()
    $ind = [System.Collections.Generic.List[string]]::new()
    $liste = [System.Collections.Generic.List[object]]::new()
    if ($unbekannt.Count -gt 0) {
        $alle = [System.Collections.Generic.List[string]]::new()
        foreach ($u in $unbekannt) { $alle.Add([string]$u.Text) }
        $bew = Get-WaechterPyBewertung -Text ($alle.ToArray() -join [string][char]10)
        $schwere = $bew.Schwere; $punkte = [int]$bew.Punkte; $texte = [string[]]$bew.Texte
        $ind.Add('python-pth')
        foreach ($x in $bew.Indikatoren) { if (-not $ind.Contains($x)) { $ind.Add($x) } }
        foreach ($x in $vorrangInd) { if (-not $ind.Contains($x)) { $ind.Add($x) } }
        if ($versteckt) { $ind.Add('pth-versteckte-zeile') }
        if (($versteckt -or $vorrangInd.Count -gt 0) -and (Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Hoch')) { $schwere = 'Hoch' }
        $beste = $null; $besteRang = -1; $bestePunkte = -1
        foreach ($u in $unbekannt) {
            if ($liste.Count -ge 20) { break }
            $liste.Add([pscustomobject]@{ Text = [string]$u.Text; Nummer = [int]$u.Nummer; Versteckt = [bool]$u.Versteckt })
            $e = $bew
            if ($unbekannt.Count -gt 1) { $e = Get-WaechterPyBewertung -Text ([string]$u.Text) }
            $rang = 2 * (Get-WaechterSchwereRang $e.Schwere)
            if ($u.Versteckt) { $rang++ }
            if ($rang -gt $besteRang -or ($rang -eq $besteRang -and $e.Punkte -gt $bestePunkte)) { $beste = $u; $besteRang = $rang; $bestePunkte = [int]$e.Punkte }
        }
        $zeile = [string]$beste.Text; $nummer = [int]$beste.Nummer
    }
    if ($null -ne $schwere -and $punkte -eq 0 -and -not $versteckt -and $vorrangInd.Count -eq 0 -and
        (Get-WaechterSchwereRang $schwere) -le (Get-WaechterSchwereRang 'Hoch')) {
        $wieCov = [string]::Equals($name, 'pytest-cov.pth', [System.StringComparison]::OrdinalIgnoreCase)
        foreach ($u in $unbekannt) {
            if ($wieCov) { break }
            $t = [string](ConvertTo-WaechterPyOhneKommentar -Text ([string]$u.Text))
            if ($t.IndexOf('pytest_cov', [System.StringComparison]::Ordinal) -ge 0 -or $t.IndexOf('COV_CORE_SOURCE', [System.StringComparison]::Ordinal) -ge 0) { $wieCov = $true }
        }
        foreach ($x in $ind) { if (-not $script:WaechterPthMuster.PytestCovMerkmale.Contains($x)) { $wieCov = $false } }
        if ($wieCov) { $gruende.Add($script:WaechterPthPytestCovHinweis) }
    }
    return [pscustomobject]@{ Schwere = $schwere; Indikatoren = [string[]]$ind.ToArray(); Zeile = $zeile; Nummer = $nummer; Zeilen = $liste.ToArray()
        Unbekannt = $unbekannt.Count; Versteckt = $versteckt; Ausgefuehrt = $zeilen.Count; Vorlagen = [string[]]$vorlagen.ToArray(); Texte = $texte
        Punkte = $punkte; Gruende = [string[]]$gruende.ToArray(); Finder = $finderListe.ToArray(); Fehler = $fehler.ToArray(); Kodierung = $kodierung }
}

function Save-WaechterVerschleiertAusStrom {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [Parameter(Mandatory = $true)][string]$Ziel)
    $erg = $null
    $angelegt = $false
    try {
        $Strom.Position = 0
        $aus = [System.IO.FileStream]::new($Ziel, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        $angelegt = $true
        try {
            $erg = Invoke-WaechterXorStrom -Quelle $Strom -Ziel $aus -KlartextIstQuelle
            $aus.Flush()
        } finally { $aus.Dispose() }
        if (-not (Test-WaechterVerschleiertInhalt -Pfad $Ziel -Sha256 $erg.Sha256 -Laenge $erg.Laenge)) { throw 'Die verschleierte Kopie stimmt nach dem Schreiben nicht mit dem Original ueberein.' }
    } catch {
        if ($angelegt) { try { [System.IO.File]::Delete($Ziel) } catch { } }
        throw
    }
    return [pscustomobject]@{ Sha256 = $erg.Sha256; Laenge = $erg.Laenge; Verfahren = $script:WaechterXorVerfahren }
}

function Copy-WaechterStromInDatei {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [Parameter(Mandatory = $true)][string]$Ziel)
    $laenge = [long]0
    $angelegt = $false
    try {
        $Strom.Position = 0
        $aus = [System.IO.FileStream]::new($Ziel, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        $angelegt = $true
        try {
            $Strom.CopyTo($aus)
            $aus.Flush()
            $laenge = [long]$aus.Length
        } finally { $aus.Dispose() }
    } catch {
        if ($angelegt) { try { [System.IO.File]::Delete($Ziel) } catch { } }
        throw
    }
    return $laenge
}

$script:WaechterGeschuetzteWurzeln = $null
$script:WaechterAblageWurzeln = $null
$script:WaechterAusschluesse = @()
$script:WaechterAusschlussAusnahmen = @()
Initialize-WaechterIndikatoren
Update-WaechterAusschluesse
if ($env:WAECHTER_TESTMODUS -eq '1') { Set-WaechterTestModus }
