$script:TestQBAntworten = $null
$script:TestQBFragen = $null
$script:TestQBMeldungen = $null
$script:TestQBInteraktiv = $true
$script:TestQBAufgaben = $null
$script:TestQBDienste = $null
$script:TestQBAufrufe = $null
$script:TestQBBereinigungModus = 'ok'
$script:TestQBAufgabeAktionen = $null
$script:TestQBAusgabe = $null
$script:TestQBRlo = [string][char]0x202E
$script:TestQBZwj = [string][char]0x200D
$script:TestQBZwsp = [string][char]0x200B
$script:TestQBQidMuster = '^q-[0-9]{8}-[0-9]{4}\z'
$script:TestQBStubForm = $null
$script:TestQBStubLink = $null
$script:TestQBStubLinkZiel = $null
$script:TestQBStubLaufwerk = $false
$script:TestQBStubOnline = $null
$script:TestQBOrigNetzPfad = $null
$script:TestQBOrigLaufwerk = $null
$script:TestQBOrigAttribute = $null
$script:TestQBOrigLinkDaten = $null
$script:TestQBOrigNormPfad = $null
$script:TestQBNeuSha = $null
$script:TestQBNeuLaenge = 0
$script:TestQBOrigVerlauf = $null
$script:TestQBOrigEintragSchreiben = $null
$script:TestQBOrigOrdnerEntfernen = $null
$script:TestQBVerlaufWirft = $false
$script:TestQBSchreibWerfenAb = 0
$script:TestQBSchreibZaehler = 0
$script:TestQBOhneAufraeumen = $false

function New-TestQBUmgebung {
    param([Parameter(Mandatory = $true)][string]$Name, [switch]$Admin)
    $ordner = New-WaechterTestOrdner -Name ('qb-' + $Name)
    $daten = Join-Path $ordner 'daten'
    [void][System.IO.Directory]::CreateDirectory($daten)
    $kontext = New-WaechterKontext -Modus 'Quarantaene' -DatenOrdner $daten -KeineFragen -ProjektPfade @($ordner)
    Invoke-QuarantaeneFeldSetzen -Objekt $kontext -Name 'IstAdmin' -Wert ([bool]$Admin)
    return [pscustomobject]@{ Ordner = $ordner; Daten = $daten; Kontext = $kontext }
}

function Remove-TestQBUmgebung {
    param([AllowNull()][object]$Umgebung)
    $script:QuarantaeneAufgabenAdapter = $null
    $script:QuarantaeneDienstAdapter = $null
    $script:QuarantaeneProjektVorschauFunktion = 'Get-WaechterProjektBereinigungVorschau'
    $script:QuarantaeneProjektBereinigungFunktion = 'Invoke-WaechterProjektBereinigung'
    $script:QuarantaeneLetzteZusammenfassung = $null
    $script:TestQBBereinigungModus = 'ok'
    Set-WaechterTestModus
    [void](Set-WaechterAusschluesse -Pfade $null)
    Clear-WaechterNetzwerkCache
    if ($null -ne $Umgebung -and -not [string]::IsNullOrEmpty([string]$Umgebung.Ordner)) { Remove-WaechterTestOrdner -Pfad $Umgebung.Ordner }
}

function New-TestQBSchluessel {
    param([Parameter(Mandatory = $true)][string]$Name)
    return (New-WaechterTestRegistrySchluessel -Name ('qb-' + $Name + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)))
}

function Get-TestQBUnterpfad {
    param([Parameter(Mandatory = $true)][string]$Schluessel)
    $praefix = 'HKCU:\' + $script:TestRegistryWurzel + '\'
    if (-not $Schluessel.StartsWith($praefix, [System.StringComparison]::OrdinalIgnoreCase) -or $Schluessel -match '\\\.\.?(?:\\|\z)') {
        throw ('Testschluessel ausserhalb der Testwurzel: ' + $Schluessel)
    }
    return $Schluessel.Substring(6)
}

function Set-TestQBWert {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name,
          [Parameter(Mandatory = $true)][AllowNull()][AllowEmptyString()][AllowEmptyCollection()][object]$Wert, [string]$Art = 'String')
    $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey((Get-TestQBUnterpfad $Schluessel))
    try { $k.SetValue($Name, $Wert, [Microsoft.Win32.RegistryValueKind]$Art) } finally { $k.Close() }
}

function Remove-TestQBWert {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey((Get-TestQBUnterpfad $Schluessel), $true)
    if ($null -ne $k) { try { $k.DeleteValue($Name, $false) } finally { $k.Close() } }
}

function Remove-TestQBSchluessel {
    param([Parameter(Mandatory = $true)][string]$Schluessel)
    try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree((Get-TestQBUnterpfad $Schluessel), $false) } catch { Write-Warning ('Testschluessel nicht entfernt: ' + $Schluessel) }
}

function Test-TestQBSchluesselDa {
    param([Parameter(Mandatory = $true)][string]$Schluessel)
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey((Get-TestQBUnterpfad $Schluessel), $false)
    if ($null -eq $k) { return $false }
    $k.Close()
    return $true
}

function ConvertTo-TestQBText {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '<null>' }
    $sb = [System.Text.StringBuilder]::new($Text.Length * 4 + 2)
    foreach ($c in $Text.ToCharArray()) { [void]$sb.Append(([int]$c).ToString('x4')) }
    return $sb.ToString()
}

function ConvertTo-TestQBBild {
    param([AllowNull()][object]$Wert)
    if ($null -eq $Wert) { return '<null>' }
    if ($Wert -is [byte[]]) { return ('B:' + [Convert]::ToBase64String($Wert)) }
    if ($Wert -is [string[]]) {
        $sb = [System.Text.StringBuilder]::new()
        [void]$sb.Append('M').Append($Wert.Length).Append(':')
        foreach ($s in $Wert) { [void]$sb.Append((ConvertTo-TestQBText $s)).Append(';') }
        return $sb.ToString()
    }
    if ($Wert -is [string]) { return ('S:' + (ConvertTo-TestQBText $Wert)) }
    return ('Z:' + $Wert.GetType().Name + ':' + [string]$Wert)
}

function Get-TestQBWertBild {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey((Get-TestQBUnterpfad $Schluessel), $false)
    if ($null -eq $k) { return $null }
    try {
        foreach ($n in $k.GetValueNames()) {
            if (-not [string]::Equals($n, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            $w = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            return ((ConvertTo-TestQBText $n) + '|' + [string]$k.GetValueKind($n) + '|' + (ConvertTo-TestQBBild $w))
        }
    } finally { $k.Close() }
    return $null
}

function Add-TestQBBaumBild {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel, [AllowEmptyString()][string]$Relativ, [Parameter(Mandatory = $true)][System.Text.StringBuilder]$Sb)
    [void]$Sb.Append('K:').Append((ConvertTo-TestQBText $Relativ)).Append("`n")
    $namen = [string[]]$Schluessel.GetValueNames(); [System.Array]::Sort($namen, [System.StringComparer]::Ordinal)
    foreach ($n in $namen) {
        $w = $Schluessel.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        [void]$Sb.Append('V:').Append((ConvertTo-TestQBText $n)).Append('|').Append([string]$Schluessel.GetValueKind($n)).Append('|').Append((ConvertTo-TestQBBild $w)).Append("`n")
    }
    $unter = [string[]]$Schluessel.GetSubKeyNames(); [System.Array]::Sort($unter, [System.StringComparer]::Ordinal)
    foreach ($u in $unter) {
        $uk = $Schluessel.OpenSubKey($u, $false)
        try { Add-TestQBBaumBild -Schluessel $uk -Relativ ($Relativ + '\' + $u) -Sb $Sb } finally { $uk.Close() }
    }
}

function Get-TestQBBaumBild {
    param([Parameter(Mandatory = $true)][string]$Schluessel)
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey((Get-TestQBUnterpfad $Schluessel), $false)
    if ($null -eq $k) { return $null }
    $sb = [System.Text.StringBuilder]::new()
    try { Add-TestQBBaumBild -Schluessel $k -Relativ '' -Sb $sb } finally { $k.Close() }
    return $sb.ToString()
}

function Get-TestQBWertText {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey((Get-TestQBUnterpfad $Schluessel), $false)
    try { return [string](ConvertTo-WaechterRegText ($k.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames))) } finally { $k.Close() }
}

function New-TestQBFund {
    param([Parameter(Mandatory = $true)][hashtable]$Aktion, [string]$Titel = 'Testfund Quarantaene', [Parameter(Mandatory = $true)][string]$Ort,
          [AllowNull()][object]$Text, [switch]$OhneHash, [AllowNull()][hashtable]$Daten, [string]$Modul = 'System', [string]$Schwere = 'Hoch',
          [AllowNull()][string]$Name, [AllowNull()][string]$Sha256, [AllowNull()][string[]]$Indikatoren)
    $d = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ($null -ne $Daten) { foreach ($k in @($Daten.Keys)) { $d[[string]$k] = $Daten[$k] } }
    $p = @{ Modul = $Modul; Kategorie = 'Test'; Schwere = $Schwere; Titel = $Titel; Beschreibung = 'Harmloser Testfund.'; Ort = $Ort
            Empfehlung = 'Nur Test.'; Aktion = $Aktion; OhneWhitelist = $true; OhneEreignis = $true }
    if ($null -ne $Text) { $p['Wert'] = [string]$Text; if (-not $OhneHash) { $d['WertHash'] = Get-WaechterHash ([string]$Text) } }
    if (-not [string]::IsNullOrEmpty($Name)) { $p['Name'] = $Name }
    if (-not [string]::IsNullOrEmpty($Sha256)) { $p['Sha256'] = $Sha256 }
    if ($null -ne $Indikatoren) { $p['Indikatoren'] = $Indikatoren }
    $p['Daten'] = $d
    return (New-WaechterFund @p)
}

function New-TestQBRegWertFund {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name,
          [switch]$OhneVergleich, [switch]$OhneHash, [AllowNull()][object]$Text, [AllowNull()][object]$Sollwert, [string]$SollwertArt = 'String')
    $ap = @{ Typ = 'RegistryWert'; Schluessel = $Schluessel; Name = $Name }
    if ($PSBoundParameters.ContainsKey('Sollwert')) { $ap['Sollwert'] = $Sollwert; $ap['SollwertArt'] = $SollwertArt }
    $aktion = New-WaechterAktion @ap
    $t = $null
    if ($PSBoundParameters.ContainsKey('Text')) { $t = $Text }
    elseif (-not $OhneVergleich) { $t = Get-TestQBWertText -Schluessel $Schluessel -Name $Name }
    return (New-TestQBFund -Aktion $aktion -Ort $Schluessel -Name $Name -Text $t -OhneHash:$OhneHash -Titel ('Registry-Wert ' + $Name))
}

function New-TestQBDatei {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Name, [string]$Zusatz = '')
    $p = Join-Path $Ordner $Name
    [System.IO.File]::WriteAllText($p, ('Write-Output test' + "`r`n" + $Zusatz), [System.Text.UTF8Encoding]::new($false))
    return $p
}

function Get-TestQBDateiHash {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try { $b = $sha.ComputeHash($fs) } finally { $fs.Dispose() }
    } finally { $sha.Dispose() }
    return ([System.BitConverter]::ToString($b).Replace('-', '').ToLowerInvariant())
}

function New-TestQBDateiFund {
    param([Parameter(Mandatory = $true)][string]$Pfad, [switch]$OhneHash, [switch]$NurSha256, [string]$Modul = 'System', [string]$Titel = 'Testdatei', [string]$Schwere = 'Hoch')
    $d = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase); $sha = $null
    if (-not $OhneHash) {
        $h = Get-TestQBDateiHash -Pfad $Pfad
        if ($NurSha256) { $sha = $h } else { $d['DateiHash'] = $h }
    }
    return (New-TestQBFund -Aktion (New-WaechterAktion -Typ Datei -Pfad $Pfad) -Titel $Titel -Ort $Pfad -Daten $d -Modul $Modul -Schwere $Schwere -Sha256 $sha)
}

function Get-TestQBEintraege {
    param([Parameter(Mandatory = $true)][string]$Daten)
    $q = Join-Path $Daten 'Quarantaene'
    $l = [System.Collections.Generic.List[string]]::new()
    if ([System.IO.Directory]::Exists($q)) { foreach ($d in [System.IO.Directory]::GetDirectories($q, 'q-*')) { $l.Add([System.IO.Path]::GetFileName($d)) } }
    $a = $l.ToArray()
    [System.Array]::Sort($a, [System.StringComparer]::Ordinal)
    return , $a
}

function Get-TestQBEintragPfad {
    param([Parameter(Mandatory = $true)][string]$Daten, [Parameter(Mandatory = $true)][string]$Id, [string]$Datei = 'eintrag.json')
    return (Join-Path (Join-Path (Join-Path $Daten 'Quarantaene') $Id) $Datei)
}

function Get-TestQBEintrag {
    param([Parameter(Mandatory = $true)][string]$Daten, [Parameter(Mandatory = $true)][string]$Id)
    return (ConvertFrom-Json ([System.IO.File]::ReadAllText((Get-TestQBEintragPfad $Daten $Id), [System.Text.Encoding]::UTF8)))
}

function Get-TestQBListenEintrag {
    param([AllowNull()][AllowEmptyCollection()][object[]]$Liste, [Parameter(Mandatory = $true)][string]$Id)
    if ($null -eq $Liste) { return $null }
    foreach ($e in $Liste) { if ($null -ne $e -and [string]::Equals([string]$e.QuarantaeneId, $Id, [System.StringComparison]::Ordinal)) { return $e } }
    return $null
}

function Get-TestQBNeueId {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$Vorher, [Parameter(Mandatory = $true)][string]$Daten)
    $neu = [System.Collections.Generic.List[string]]::new()
    foreach ($id in (Get-TestQBEintraege -Daten $Daten)) { if ([System.Array]::IndexOf($Vorher, $id) -lt 0) { $neu.Add($id) } }
    if ($neu.Count -ne 1) { throw ('Erwartet genau einen neuen q-Ordner, gefunden ' + $neu.Count + ' (' + ($neu.ToArray() -join ', ') + ')') }
    return $neu[0]
}

function Set-TestQBJson {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][scriptblock]$Aendern)
    $o = ConvertFrom-Json ([System.IO.File]::ReadAllText($Pfad, [System.Text.Encoding]::UTF8))
    $null = & $Aendern $o
    [System.IO.File]::WriteAllText($Pfad, (ConvertTo-Json -InputObject $o -Depth 12), [System.Text.UTF8Encoding]::new($false))
}

function Get-TestQBProtokoll {
    param([Parameter(Mandatory = $true)][string]$Daten)
    $p = Join-Path $Daten 'Quarantaene\protokoll.log'
    if (-not [System.IO.File]::Exists($p)) { return '' }
    return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)
}

function ConvertFrom-TestQBXor {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $k = $script:WaechterXorSchluessel
    $aus = [byte[]]::new($Bytes.Length)
    for ($i = 0; $i -lt $Bytes.Length; $i++) { $aus[$i] = [byte]([int]$Bytes[$i] -bxor [int]$k[$i % 16]) }
    return , $aus
}

function Get-TestQBBytesHash {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $h = $sha.ComputeHash($Bytes) } finally { $sha.Dispose() }
    return ([System.BitConverter]::ToString($h).Replace('-', '').ToLowerInvariant())
}

function Get-TestQBSicherung {
    param([Parameter(Mandatory = $true)][string]$Daten, [Parameter(Mandatory = $true)][string]$Id)
    $e = Get-TestQBEintrag $Daten $Id
    $klar = ConvertFrom-TestQBXor ([System.IO.File]::ReadAllBytes((Get-TestQBEintragPfad $Daten $Id 'original.quarantaene')))
    if (-not [string]::Equals((Get-TestQBBytesHash $klar), [string]$e.Inhalt.Sha256, [System.StringComparison]::Ordinal) -or [long]$e.Inhalt.Laenge -ne $klar.Length) {
        throw ('original.quarantaene passt nicht zu eintrag.json (Inhalt.Sha256/Laenge): ' + $Id)
    }
    return (ConvertFrom-Json ([System.Text.Encoding]::Unicode.GetString($klar)))
}

function Set-TestQBSicherung {
    param([Parameter(Mandatory = $true)][string]$Daten, [Parameter(Mandatory = $true)][string]$Id,
          [Parameter(Mandatory = $true)][scriptblock]$Aendern, [switch]$PruefsummeLassen)
    $huelle = Get-TestQBSicherung $Daten $Id
    $null = & $Aendern $huelle
    $klar = [System.Text.Encoding]::Unicode.GetBytes((ConvertTo-Json -InputObject $huelle -Depth 16 -Compress))
    [System.IO.File]::WriteAllBytes((Get-TestQBEintragPfad $Daten $Id 'original.quarantaene'), (ConvertFrom-TestQBXor $klar))
    if ($PruefsummeLassen) { return }
    $script:TestQBNeuSha = Get-TestQBBytesHash $klar
    $script:TestQBNeuLaenge = [long]$klar.Length
    Set-TestQBJson -Pfad (Get-TestQBEintragPfad $Daten $Id) -Aendern { param($x) $x.Inhalt.Sha256 = $script:TestQBNeuSha; $x.Inhalt.Laenge = $script:TestQBNeuLaenge }
}

function Get-TestQBInhaltPfad {
    param([Parameter(Mandatory = $true)][string]$Daten, [Parameter(Mandatory = $true)][string]$Id)
    $sid = [string](Get-TestQBSicherung $Daten $Id).Original.SicherungsId
    if ($sid -cnotmatch '^s-[0-9]{8}-[0-9]{6}-[0-9a-f]{4}\z' -or -not [string]::Equals($sid, [string](Get-TestQBEintrag $Daten $Id).SicherungsId, [System.StringComparison]::Ordinal)) {
        throw ('SicherungsId fehlt oder passt nicht zu eintrag.json: ' + $Id)
    }
    return [System.IO.Path]::Combine([System.IO.Path]::Combine($Daten, 'Quarantaene', 'Sicherungen', $sid), 'inhalt.sicherung')
}

function Get-TestQBKopieText {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $klar = ConvertFrom-TestQBXor ([System.IO.File]::ReadAllBytes($Pfad))
    if ($klar.Length -lt 2 -or $klar[0] -ne 0xFF -or $klar[1] -ne 0xFE) { throw ('Kopie ohne UTF-16-BOM: ' + $Pfad) }
    return [System.Text.Encoding]::Unicode.GetString($klar, 2, $klar.Length - 2)
}

function Assert-TestQBKeinKlartext {
    param([Parameter(Mandatory = $true)][string]$Daten, [Parameter(Mandatory = $true)][string]$Id,
          [Parameter(Mandatory = $true)][string[]]$Teile, [string]$Nachricht = 'Klartext')
    $dateien = [System.Collections.Generic.List[string]]::new()
    foreach ($f in [System.IO.Directory]::GetFiles((Join-Path (Join-Path $Daten 'Quarantaene') $Id))) { $dateien.Add($f) }
    $log = Join-Path $Daten 'Quarantaene\protokoll.log'
    if ([System.IO.File]::Exists($log)) { $dateien.Add($log) }
    if ($dateien.Count -lt 3) { throw ($Nachricht + ': zu wenige Dateien (' + $dateien.Count + ')') }
    foreach ($f in $dateien) {
        $roh = [System.IO.File]::ReadAllBytes($f)
        $sichten = [System.Collections.Generic.List[string]]::new()
        $sichten.Add([System.Text.Encoding]::UTF8.GetString($roh))
        $sichten.Add([System.Text.Encoding]::Unicode.GetString($roh))
        if ($roh.Length -gt 1) { $sichten.Add([System.Text.Encoding]::Unicode.GetString($roh, 1, $roh.Length - 1)) }
        foreach ($sicht in $sichten) {
            foreach ($t in $Teile) {
                if ($sicht.IndexOf($t, [System.StringComparison]::Ordinal) -ge 0) { throw ('{0}: Klartext in {1}' -f $Nachricht, [System.IO.Path]::GetFileName($f)) }
            }
        }
    }
}

function Remove-TestQBExaktDateien {
    param([AllowNull()][string]$Ordner)
    if ([string]::IsNullOrEmpty($Ordner) -or -not [System.IO.Directory]::Exists($Ordner)) { return }
    $fixtures = (Join-Path $script:TestOrdner 'fixtures').TrimEnd('\') + '\'
    if (-not ([System.IO.Path]::GetFullPath($Ordner)).StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)) { throw ('Remove-TestQBExaktDateien: nur unter tests\fixtures: ' + $Ordner) }
    foreach ($f in [System.IO.Directory]::GetFiles('\\?\' + [System.IO.Path]::GetFullPath($Ordner))) {
        [System.IO.File]::SetAttributes($f, [System.IO.FileAttributes]::Normal)
        [System.IO.File]::Delete($f)
    }
}

function Assert-TestQBText {
    param([AllowNull()][string]$Text, [Parameter(Mandatory = $true)][string]$Teil, [string]$Nachricht = 'Text')
    if ($null -eq $Text -or $Text.IndexOf($Teil, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { throw ("{0}: '{1}' fehlt in '{2}'" -f $Nachricht, $Teil, $Text) }
}

function Assert-TestQBErgebnis {
    param([Parameter(Mandatory = $true)][AllowNull()][object]$R, [Parameter(Mandatory = $true)][string]$Ergebnis, [string]$TextTeil, [string]$Nachricht = 'Ergebnis')
    if ($null -eq $R) { throw ($Nachricht + ': kein Ergebnisobjekt') }
    foreach ($f in @('Id', 'Ergebnis', 'Text', 'Sicherung', 'QuarantaeneId')) { if ($null -eq $R.PSObject.Properties[$f]) { throw ($Nachricht + ': Feld ' + $f + ' fehlt') } }
    if (-not [string]::Equals([string]$R.Ergebnis, $Ergebnis, [System.StringComparison]::Ordinal)) { throw ('{0}: erwartet {1}, erhalten {2} ({3})' -f $Nachricht, $Ergebnis, $R.Ergebnis, $R.Text) }
    if ($TextTeil) { Assert-TestQBText ([string]$R.Text) $TextTeil $Nachricht }
}

function Assert-TestQBVorschau {
    param([Parameter(Mandatory = $true)][object]$V, [Parameter(Mandatory = $true)][bool]$Machbar, [string]$Teil, [string]$Nachricht = 'Vorschau')
    if ([bool]$V.Machbar -ne $Machbar) { throw ('{0}: Machbar erwartet {1}, erhalten {2} ({3})' -f $Nachricht, $Machbar, $V.Machbar, $V.Fehler) }
    if ($Teil) { if ($Machbar) { Assert-TestQBText ([string]$V.Text) $Teil $Nachricht } else { Assert-TestQBText ([string]$V.Fehler) $Teil $Nachricht } }
}

function Assert-TestQBMeldung {
    param([Parameter(Mandatory = $true)][string]$Teil, [string]$Nachricht = 'Meldung')
    foreach ($m in $script:TestQBMeldungen) { if ($m.IndexOf($Teil, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return } }
    throw ("{0}: '{1}' fehlt in [{2}]" -f $Nachricht, $Teil, ($script:TestQBMeldungen.ToArray() -join ' / '))
}

function Invoke-TestQBInteraktiv {
    param([Parameter(Mandatory = $true)][scriptblock]$Skript, [AllowEmptyCollection()][object[]]$Antworten, [bool]$Interaktiv = $true)
    $script:TestQBAntworten = [System.Collections.Generic.Queue[object]]::new()
    if ($null -ne $Antworten) { foreach ($a in $Antworten) { $script:TestQBAntworten.Enqueue($a) } }
    $script:TestQBFragen = [System.Collections.Generic.List[string]]::new()
    $script:TestQBMeldungen = [System.Collections.Generic.List[string]]::new()
    $script:TestQBInteraktiv = $Interaktiv
    function Test-WaechterInteraktiv { return [bool]$script:TestQBInteraktiv }
    function Read-WaechterEingabe {
        param([string]$Frage)
        $script:TestQBFragen.Add($Frage)
        if ($script:TestQBAntworten.Count -eq 0) { return $null }
        return $script:TestQBAntworten.Dequeue()
    }
    function Write-WaechterStatus {
        param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', $Prozent, [switch]$Erzwingen)
        $script:TestQBMeldungen.Add($Typ + ': ' + $Text)
    }
    $null = & $Skript
}

function New-TestQBAufgabenAttrappe {
    $script:TestQBAufgaben = [hashtable]::new([System.StringComparer]::Ordinal)
    $script:TestQBAufrufe = [System.Collections.Generic.List[string]]::new()
    $script:QuarantaeneAufgabenAdapter = @{
        Lesen = {
            param($Pfad, $Name)
            $script:TestQBAufrufe.Add('Lesen ' + $Pfad + $Name)
            $a = $script:TestQBAufgaben[[string]$Pfad + [string]$Name]
            if ($null -eq $a) { return $null }
            return [pscustomobject]@{ Pfad = $Pfad; Name = $Name; Aktiv = [bool]$a.Aktiv; Xml = [string]$a.Xml; Aktionen = $a.Aktionen; Benutzer = [string]$a.Benutzer }
        }
        Setzen = {
            param($Pfad, $Name, $Aktiv)
            $script:TestQBAufrufe.Add('Setzen ' + $Pfad + $Name + ' ' + [bool]$Aktiv)
            $a = $script:TestQBAufgaben[[string]$Pfad + [string]$Name]
            if ($null -eq $a) { throw 'Aufgabe fehlt (Attrappe).' }
            if (-not $a.Klemmt) { $a.Aktiv = [bool]$Aktiv }
        }
        Registrieren = {
            param($Pfad, $Name, $Xml)
            $script:TestQBAufrufe.Add('Registrieren ' + $Pfad + $Name)
            $script:TestQBAufgaben[[string]$Pfad + [string]$Name] = @{ Aktiv = $true; Xml = [string]$Xml; Aktionen = $script:TestQBAufgabeAktionen; Benutzer = $env:USERNAME; Klemmt = $false }
        }
    }
}

function New-TestQBDienstAttrappe {
    $script:TestQBDienste = [hashtable]::new([System.StringComparer]::Ordinal)
    $script:TestQBAufrufe = [System.Collections.Generic.List[string]]::new()
    $script:QuarantaeneDienstAdapter = @{
        Lesen = {
            param($Name)
            $script:TestQBAufrufe.Add('Lesen ' + $Name)
            $d = $script:TestQBDienste[[string]$Name]
            if ($null -eq $d) { return $null }
            return [pscustomobject]@{ Name = [string]$Name; Anzeigename = [string]$d.Anzeigename; StartTyp = [int]$d.StartTyp; Verzoegert = [bool]$d.Verzoegert
                                      Zustand = [string]$d.Zustand; ImagePath = [string]$d.ImagePath; ServiceDll = [string]$d.ServiceDll }
        }
        Deaktivieren = { param($Name) $script:TestQBAufrufe.Add('Deaktivieren ' + $Name); $d = $script:TestQBDienste[[string]$Name]; if (-not $d.Klemmt) { $d.StartTyp = 4 } }
        Stoppen = { param($Name) $script:TestQBAufrufe.Add('Stoppen ' + $Name); $d = $script:TestQBDienste[[string]$Name]; if ($d.StoppFehler) { throw 'Stoppen fehlgeschlagen (Attrappe).' }; $d.Zustand = 'Stopped' }
        StartTypSetzen = {
            param($Name, $StartTyp, $Verzoegert)
            $script:TestQBAufrufe.Add('StartTypSetzen ' + $Name + ' ' + $StartTyp + ' ' + [bool]$Verzoegert)
            $d = $script:TestQBDienste[[string]$Name]; $d.StartTyp = [int]$StartTyp; $d.Verzoegert = [bool]$Verzoegert
        }
        RegKopie = {
            param($Name)
            $script:TestQBAufrufe.Add('RegKopie ' + $Name)
            $sb = [System.Text.StringBuilder]::new()
            [void]$sb.Append('[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\').Append([string]$Name).Append(']')
            return , $sb
        }
    }
}

function Get-TestQBBereinigungVorschau {
    param($Fund, $Kontext)
    return [pscustomobject]@{ Machbar = $true; Text = 'Zeile 2 wird entfernt (Attrappe).'; Fehler = $null }
}

function Invoke-TestQBBereinigung {
    param($Fund, $Kontext, [switch]$Bestaetigt)
    $pfad = [string]$Fund.Aktion.Pfad
    if ([string]::Equals($script:TestQBBereinigungModus, 'fehler', [System.StringComparison]::Ordinal)) {
        return [pscustomobject]@{ Id = $Fund.Id; Ergebnis = 'fehler'; Text = 'Attrappe: nicht bereinigt.'; Sicherung = $null; SicherungsId = $null }
    }
    $s = Save-WaechterSicherung -Pfad $pfad -Grund 'Test' -FundId ([string]$Fund.Id)
    $zeilen = [System.IO.File]::ReadAllLines($pfad)
    $neu = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $zeilen.Length; $i++) { if ($i -ne 1) { $neu.Add($zeilen[$i]) } }
    [System.IO.File]::WriteAllLines($pfad, $neu.ToArray())
    $erg = 'ok'
    if ([string]::Equals($script:TestQBBereinigungModus, 'okUnsichtbar', [System.StringComparison]::Ordinal)) { $erg = 'ok' + $script:TestQBRlo }
    return [pscustomobject]@{ Id = $Fund.Id; Ergebnis = $erg; Text = 'Attrappe: Zeile 2 entfernt.'; Sicherung = $s.KopiePfad; SicherungsId = $s.Id }
}

function Assert-TestQBQid {
    param([AllowNull()][object]$R, [string]$Nachricht = 'QuarantaeneId')
    if ($null -eq $R -or -not [regex]::IsMatch([string]$R.QuarantaeneId, $script:TestQBQidMuster)) { throw ($Nachricht + ': keine gueltige Quarantaene-Id (' + [string]$R.QuarantaeneId + ')') }
    $s = [string]$R.Sicherung
    if ($s.Length -eq 0 -or -not ([System.IO.Directory]::Exists($s) -or [System.IO.File]::Exists($s))) { throw ($Nachricht + ': Sicherung fehlt (' + $s + ')') }
}

function Assert-TestQBKeineEintraege {
    param([Parameter(Mandatory = $true)][string]$Daten, [int]$Erwartet = 0, [string]$Nachricht = 'q-Ordner')
    $e = Get-TestQBEintraege -Daten $Daten
    if ($e.Length -ne $Erwartet) { throw ('{0}: erwartet {1}, vorhanden {2} ({3})' -f $Nachricht, $Erwartet, $e.Length, ($e -join ', ')) }
}

function New-TestQBJunction {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Ziel)
    $null = New-Item -ItemType Junction -Path $Pfad -Value $Ziel -ErrorAction Stop
}

function Set-TestQBDateiText {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    [System.IO.File]::WriteAllText($Pfad, $Text, [System.Text.UTF8Encoding]::new($false))
}

function New-TestQBUnterschluessel {
    param([Parameter(Mandatory = $true)][string]$Schluessel)
    [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey((Get-TestQBUnterpfad $Schluessel)).Close()
}

function Get-TestQBSchluesselHash {
    param([Parameter(Mandatory = $true)][string]$Schluessel)
    [void](Get-TestQBUnterpfad $Schluessel)
    $z = Get-QuarantaeneRegZiel $Schluessel
    $rk = Get-QuarantaeneRegSchluessel -Ziel $z
    try { return (Get-QuarantaeneRegBaumFingerabdruck (Get-QuarantaeneRegBaum -Schluessel $rk)) } finally { $rk.Close() }
}

function Get-TestQBStubPfad {
    param([AllowNull()][string]$Pfad)
    $t = [string]$Pfad
    if ($t.StartsWith('\\?\', [System.StringComparison]::Ordinal)) { $t = $t.Substring(4) }
    return $t.TrimEnd('\')
}

function Invoke-TestQBMitStubs {
    param([Parameter(Mandatory = $true)][scriptblock]$Skript, [AllowEmptyCollection()][string[]]$Form, [string]$Link,
          [string]$LinkZiel = 'UNC\server.example.invalid\freigabe', [switch]$Laufwerk, [string]$Online)
    $script:TestQBOrigNetzPfad = ${function:Test-WaechterNetzwerkPfad}
    $script:TestQBOrigLaufwerk = ${function:Test-WaechterNetzLaufwerk}
    $script:TestQBOrigAttribute = ${function:Get-WaechterPfadAttribute}
    $script:TestQBOrigLinkDaten = ${function:Get-WaechterLinkDaten}
    $script:TestQBStubForm = $Form
    $script:TestQBStubLink = $null; if ($Link) { $script:TestQBStubLink = Get-TestQBStubPfad $Link }
    $script:TestQBStubLinkZiel = $LinkZiel
    $script:TestQBStubLaufwerk = [bool]$Laufwerk
    $script:TestQBStubOnline = $null; if ($Online) { $script:TestQBStubOnline = Get-TestQBStubPfad $Online }
    function Test-WaechterNetzwerkPfad {
        param([AllowNull()][string]$Pfad)
        if (-not [string]::IsNullOrEmpty($Pfad) -and $null -ne $script:TestQBStubForm) {
            foreach ($stubAnfang in $script:TestQBStubForm) { if ($Pfad.StartsWith($stubAnfang, [System.StringComparison]::OrdinalIgnoreCase)) { return $true } }
        }
        return (& $script:TestQBOrigNetzPfad $Pfad)
    }
    function Test-WaechterNetzLaufwerk {
        param([Parameter(Mandatory = $true)][string]$Buchstabe)
        if ($script:TestQBStubLaufwerk) { return $true }
        return (& $script:TestQBOrigLaufwerk $Buchstabe)
    }
    function Get-WaechterPfadAttribute {
        param([Parameter(Mandatory = $true)][string]$Pfad)
        $stubP = Get-TestQBStubPfad $Pfad
        if ($null -ne $script:TestQBStubLink -and [string]::Equals($stubP, $script:TestQBStubLink, [System.StringComparison]::OrdinalIgnoreCase)) {
            return [System.Enum]::ToObject([System.IO.FileAttributes], ([int][System.IO.FileAttributes]::Directory -bor [int][System.IO.FileAttributes]::ReparsePoint))
        }
        if ($null -ne $script:TestQBStubOnline -and [string]::Equals($stubP, $script:TestQBStubOnline, [System.StringComparison]::OrdinalIgnoreCase)) {
            return [System.Enum]::ToObject([System.IO.FileAttributes], 0x400420)
        }
        return (& $script:TestQBOrigAttribute $Pfad)
    }
    function Get-WaechterLinkDaten {
        param([Parameter(Mandatory = $true)][string]$Pfad)
        if ($null -ne $script:TestQBStubLink -and [string]::Equals((Get-TestQBStubPfad $Pfad), $script:TestQBStubLink, [System.StringComparison]::OrdinalIgnoreCase)) {
            return [pscustomobject]@{ Pfad = $Pfad; IstLink = $true; Typ = 'Junction'; Ziel = $script:TestQBStubLinkZiel; Fehler = $null }
        }
        return (& $script:TestQBOrigLinkDaten $Pfad)
    }
    Clear-WaechterNetzwerkCache
    try { $null = & $Skript }
    finally {
        $script:TestQBStubForm = $null; $script:TestQBStubLink = $null; $script:TestQBStubLaufwerk = $false; $script:TestQBStubOnline = $null
        Clear-WaechterNetzwerkCache
    }
}

function Invoke-TestQBMitAbbruch {
    param([Parameter(Mandatory = $true)][scriptblock]$Skript, [switch]$VerlaufWirft, [int]$SchreibenWirftAb = 0, [switch]$OhneAufraeumen)
    $script:TestQBOrigVerlauf = ${function:Invoke-QuarantaeneVerlauf}
    $script:TestQBOrigEintragSchreiben = ${function:Invoke-QuarantaeneEintragSchreiben}
    $script:TestQBOrigOrdnerEntfernen = ${function:Invoke-QuarantaeneOrdnerEntfernen}
    $script:TestQBVerlaufWirft = [bool]$VerlaufWirft
    $script:TestQBSchreibWerfenAb = $SchreibenWirftAb
    $script:TestQBSchreibZaehler = 0
    $script:TestQBOhneAufraeumen = [bool]$OhneAufraeumen
    function Invoke-QuarantaeneVerlauf {
        param([Parameter(Mandatory = $true)][object]$Eintrag, [Parameter(Mandatory = $true)][string]$Aktion, [string]$Ergebnis, [AllowNull()][string]$Text)
        if ($script:TestQBVerlaufWirft -and [string]::Equals($Aktion, 'Quarantaene', [System.StringComparison]::Ordinal)) { throw 'Test: Abbruch nach der Aenderung' }
        & $script:TestQBOrigVerlauf @PSBoundParameters
    }
    function Invoke-QuarantaeneEintragSchreiben {
        param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][object]$Eintrag)
        $script:TestQBSchreibZaehler++
        if ($script:TestQBSchreibWerfenAb -gt 0 -and $script:TestQBSchreibZaehler -ge $script:TestQBSchreibWerfenAb) { throw 'Test: eintrag.json gesperrt' }
        & $script:TestQBOrigEintragSchreiben @PSBoundParameters
    }
    function Invoke-QuarantaeneOrdnerEntfernen {
        param([AllowNull()][string]$Id)
        if ($script:TestQBOhneAufraeumen) { return }
        & $script:TestQBOrigOrdnerEntfernen @PSBoundParameters
    }
    try { return (& $Skript) }
    finally { $script:TestQBVerlaufWirft = $false; $script:TestQBSchreibWerfenAb = 0; $script:TestQBOhneAufraeumen = $false }
}

function Get-TestQBDateiZahl {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Muster)
    if (-not [System.IO.Directory]::Exists($Ordner)) { return 0 }
    return [System.IO.Directory]::GetFiles($Ordner, $Muster).Length
}

function New-TestQBDienstFund {
    param([Parameter(Mandatory = $true)][string]$Name, [AllowNull()][object]$Text)
    return (New-TestQBFund -Aktion (New-WaechterAktion -Typ Dienst -Name $Name) -Ort ('Dienst ' + $Name) -Name $Name -Text $Text -Titel ('Dienst ' + $Name))
}

function New-TestQBAufgabeFund {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Name, [AllowNull()][object]$Text)
    return (New-TestQBFund -Aktion (New-WaechterAktion -Typ GeplanteAufgabe -Pfad $Pfad -Name $Name) -Ort ($Pfad + $Name) -Name $Name -Text $Text -Titel ('Aufgabe ' + $Name))
}

function New-TestQBBereinigungFund {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $h = Get-TestQBDateiHash -Pfad $Pfad
    $aktion = New-WaechterAktion -Typ DateiBereinigen -Pfad $Pfad -Methode Zeilen -Details @{ DateiHash = $h; Zeile = 2; Ausschnitt = 'BOESE'; Zeilen = @(2) }
    return (New-TestQBFund -Aktion $aktion -Ort $Pfad -Modul 'Projekte' -Titel 'Projektdatei bereinigen (Test)')
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Leere Quarantaene, ungueltige und unbekannte Quarantaene-Ids' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'ids'
        $k = $u.Kontext
        Assert-WaechterGleich 0 @(Get-WaechterQuarantaeneListe -Kontext $k).Count 'leere Quarantaene'
        Assert-WaechterGleich 0 @(Get-WaechterQuarantaeneListe -Kontext $k -Alle).Count 'leere Quarantaene (-Alle)'
        $heute = (Get-Date).ToString('yyyyMMdd', [System.Globalization.CultureInfo]::InvariantCulture)
        $boese = @(
            ('q-' + $heute + '-000' + [char]0x0661),
            ('q-' + $heute + '-0001' + $script:TestQBRlo),
            ($script:TestQBZwj + 'q-' + $heute + '-0001'),
            ('q-' + $heute + '-0001\..\..\x'),
            ('..\q-' + $heute + '-0001'),
            ('Q-' + $heute + '-0001'),
            ('q-' + $heute + '-001'),
            ('q-' + $heute + '-0001 '),
            ('q-' + $heute + "-0001`n")
        )
        foreach ($id in $boese) {
            $r = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $id
            Assert-TestQBErgebnis $r 'fehler' 'Ungueltige Quarantaene-Id' ('Id ' + (ConvertTo-TestQBText $id))
            Assert-WaechterWahr ($null -eq $r.Id) 'keine Fund-Id bei ungueltiger Quarantaene-Id'
        }
        $r = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId 'q-19990101-9999'
        Assert-TestQBErgebnis $r 'fehler' 'nicht gefunden' 'unbekannte Quarantaene-Id'
        Assert-TestQBKeineEintraege -Daten $u.Daten
        $log = Get-TestQBProtokoll $u.Daten
        Assert-TestQBText $log '| Wiederherstellen | fehler | Ungueltige Quarantaene-Id' 'Protokoll'
        Assert-TestQBText $log '<U+202E>' 'unsichtbare Zeichen im Protokoll sichtbar gemacht'
        Assert-WaechterWahr ($log.IndexOf([char]0x202E) -lt 0) 'kein rohes U+202E im Protokoll'
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'RegistryWert: Rundreise aller Werttypen, Liste, Protokoll' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'regwert'
        $k = $u.Kontext
        $s = New-TestQBSchluessel -Name 'werte'
        $rlo = $script:TestQBRlo
        $werte = [System.Collections.Generic.List[object]]::new()
        $werte.Add(@{ Name = 'Updater'; Art = 'String'; Wert = (Join-WaechterTestText -Teile @('C:\Test\', 'harmlos', '.exe -test')) })
        $werte.Add(@{ Name = ''; Art = 'String'; Wert = 'Standardwert-Test' })
        $werte.Add(@{ Name = ('Wert' + $rlo); Art = 'String'; Wert = ('a' + [char]0x2066 + 'b' + $rlo) })
        $werte.Add(@{ Name = 'Erweitert'; Art = 'ExpandString'; Wert = '%TEMP%\harmlos.exe' })
        $werte.Add(@{ Name = 'Liste'; Art = 'MultiString'; Wert = [string[]]@('eins', '', ('zwei' + $rlo)) })
        $werte.Add(@{ Name = 'ListeLeer'; Art = 'MultiString'; Wert = [string[]]@() })
        $werte.Add(@{ Name = 'Zahl'; Art = 'DWord'; Wert = [int]-1 })
        $werte.Add(@{ Name = 'Gross'; Art = 'QWord'; Wert = [long]-2 })
        $werte.Add(@{ Name = 'Roh'; Art = 'Binary'; Wert = [byte[]](0, 1, 2, 255) })
        $werte.Add(@{ Name = 'RohLeer'; Art = 'Binary'; Wert = [byte[]]::new(0) })
        $werte.Add(@{ Name = 'Nichts'; Art = 'None'; Wert = [byte[]](7, 8) })
        $bilder = [System.Collections.Generic.List[string]]::new()
        foreach ($w in $werte) { Set-TestQBWert -Schluessel $s -Name $w.Name -Wert $w.Wert -Art $w.Art }
        foreach ($w in $werte) { $bilder.Add((Get-TestQBWertBild $s $w.Name)) }
        $ids = [System.Collections.Generic.List[string]]::new()
        for ($i = 0; $i -lt $werte.Count; $i++) {
            $w = $werte[$i]
            $f = New-TestQBRegWertFund -Schluessel $s -Name $w.Name
            $v = Get-WaechterVorschau -Fund $f -Kontext $k
            Assert-TestQBVorschau $v $true 'Registry-Wert entfernen' ('Vorschau ' + $w.Art + ' ' + $i)
            $r = Invoke-WaechterAktion -Fund $f -Kontext $k
            Assert-TestQBErgebnis $r 'ok' 'entfernt' ('Aktion ' + $w.Art + ' ' + $i)
            Assert-WaechterGleichExakt ([string]$f.Id) ([string]$r.Id) 'Ergebnis-Id = Fund-Id'
            Assert-TestQBQid $r ('Aktion ' + $i)
            Assert-WaechterWahr ($null -eq (Get-TestQBWertBild $s $w.Name)) ('Wert ' + $i + ' entfernt')
            for ($j = $i + 1; $j -lt $werte.Count; $j++) { Assert-WaechterGleichExakt $bilder[$j] (Get-TestQBWertBild $s $werte[$j].Name) ('Wert ' + $j + ' unberuehrt') }
            $ids.Add([string]$r.QuarantaeneId)
        }
        $liste = @(Get-WaechterQuarantaeneListe -Kontext $k)
        Assert-WaechterGleich $werte.Count $liste.Count 'Anzahl Eintraege'
        Assert-WaechterGleichExakt $ids[$ids.Count - 1] ([string]$liste[0].QuarantaeneId) 'neuester Eintrag zuerst'
        for ($i = 0; $i -lt $liste.Count; $i++) {
            $e = $liste[$i]
            Assert-WaechterGleichExakt 'aktiv' ([string]$e.Status) 'Status'
            Assert-WaechterWahr ([bool]$e.Wiederherstellbar) 'wiederherstellbar'
            Assert-WaechterGleichExakt 'RegistryWert' ([string]$e.AktionTyp) 'AktionTyp'
            Assert-WaechterWahr ([System.IO.Directory]::Exists([string]$e.Sicherung)) 'Sicherungsordner'
            if ($i -gt 0) { Assert-WaechterWahr ([string]::CompareOrdinal([string]$liste[$i - 1].QuarantaeneId, [string]$e.QuarantaeneId) -gt 0) 'neueste zuerst' }
        }
        $e2 = Get-TestQBEintrag $u.Daten $ids[2]
        Assert-WaechterGleichExakt $ids[2] ([string]$e2.QuarantaeneId) 'eintrag.QuarantaeneId'
        Assert-WaechterGleichExakt 'aktiv' ([string]$e2.Status) 'eintrag.Status'
        Assert-WaechterGleichExakt 'Geloescht' ([string]$e2.Original.Vorgang) 'eintrag.Original.Vorgang (Uebersicht)'
        Assert-WaechterGleichExakt 'Wert<U+202E>' ([string]$e2.Original.Name) 'Wertname in eintrag.json nur als Anzeige'
        $sich2 = Get-TestQBSicherung $u.Daten $ids[2]
        Assert-WaechterGleichExakt (ConvertTo-TestQBText ('Wert' + $rlo)) (ConvertTo-TestQBText ([string]$sich2.Original.Name)) 'Wertname roh und exakt gesichert'
        Assert-WaechterGleichExakt 'Geloescht' ([string]$sich2.Original.Vorgang) 'Sicherung: Vorgang'
        Assert-WaechterGleichExakt 'RegistryWert' ([string]$sich2.AktionTyp) 'Sicherung: AktionTyp'
        Assert-WaechterGleichExakt $ids[2] ([string]$sich2.QuarantaeneId) 'Sicherung: QuarantaeneId'
        Assert-WaechterGleichExakt 'original.quarantaene' ([string]$e2.Inhalt.Datei) 'eintrag.Inhalt.Datei'
        Assert-WaechterGleichExakt 'wert.reg.quarantaene' ([string]$e2.Kopie.Datei) 'eintrag.Kopie.Datei'
        $kopie2 = Get-TestQBEintragPfad $u.Daten $ids[2] 'wert.reg.quarantaene'
        Assert-WaechterGleichExakt ([string]$e2.Kopie.Sha256) (Get-TestQBBytesHash (ConvertFrom-TestQBXor ([System.IO.File]::ReadAllBytes($kopie2)))) 'Pruefsumme der Kopie'
        Assert-TestQBText (Get-TestQBKopieText $kopie2) 'NICHT importieren' 'verschleierte Kopie mit Hinweis'
        Assert-WaechterFalsch ([System.IO.File]::Exists((Get-TestQBEintragPfad $u.Daten $ids[2] 'wert.reg.txt'))) 'keine Klartext-Kopie wert.reg.txt mehr'
        for ($i = $werte.Count - 1; $i -ge 0; $i--) {
            $r = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $ids[$i]
            Assert-TestQBErgebnis $r 'ok' 'wiederhergestellt' ('Wiederherstellung ' + $werte[$i].Art + ' ' + $i)
            Assert-WaechterGleichExakt $ids[$i] ([string]$r.QuarantaeneId) 'QuarantaeneId im Ergebnis'
        }
        for ($i = 0; $i -lt $werte.Count; $i++) { Assert-WaechterGleichExakt $bilder[$i] (Get-TestQBWertBild $s $werte[$i].Name) ('Wert ' + $werte[$i].Art + ' ' + $i + ' exakt zurueck') }
        Assert-WaechterGleich 0 @(Get-WaechterQuarantaeneListe -Kontext $k).Count 'ohne -Alle nur aktive Eintraege'
        $alle = @(Get-WaechterQuarantaeneListe -Kontext $k -Alle)
        Assert-WaechterGleich $werte.Count $alle.Count 'mit -Alle'
        foreach ($e in $alle) {
            Assert-WaechterGleichExakt 'wiederhergestellt' ([string]$e.Status) 'Status nach Wiederherstellung'
            Assert-WaechterFalsch ([bool]$e.Wiederherstellbar) 'nicht mehr wiederherstellbar'
        }
        $r = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $ids[0]
        Assert-TestQBErgebnis $r 'uebersprungen' 'bereits wiederhergestellt' 'zweite Wiederherstellung'
        Assert-WaechterGleichExakt $bilder[0] (Get-TestQBWertBild $s $werte[0].Name) 'unveraendert nach zweiter Wiederherstellung'
        $log = Get-TestQBProtokoll $u.Daten
        Assert-TestQBText $log ('| Quarantaene | ok | ') 'Protokoll Quarantaene'
        Assert-TestQBText $log ('| Wiederherstellen | ok | ' + $ids[0]) 'Protokoll Wiederherstellen'
        Assert-TestQBText $log ('| Wiederherstellen | uebersprungen | ' + $ids[0]) 'Protokoll zweite Wiederherstellung'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'RegistryWert: veraendert oder verschwunden, unsichtbare Zeichen zaehlen (ordinal)' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'regaend'
        $k = $u.Kontext
        $s = New-TestQBSchluessel -Name 'aend'
        $rlo = $script:TestQBRlo
        $text = Join-WaechterTestText -Teile @('C:\Test\', 'harmlos', '.exe -test')
        $textUnsichtbar = Join-WaechterTestText -Teile @('C:\Test\harm', $rlo, 'los.exe -test')
        $nameDoppel = 'Up' + $rlo + 'dater'
        Set-TestQBWert -Schluessel $s -Name 'Updater' -Wert $text
        Set-TestQBWert -Schluessel $s -Name $nameDoppel -Wert $text
        Set-TestQBWert -Schluessel $s -Name '' -Wert 'Standard'
        Set-TestQBWert -Schluessel $s -Name $rlo -Wert 'nur-unsichtbar'
        $bildDoppel = Get-TestQBWertBild $s $nameDoppel
        $bildStandard = Get-TestQBWertBild $s ''

        $fHash = New-TestQBRegWertFund -Schluessel $s -Name 'Updater'
        $fText = New-TestQBRegWertFund -Schluessel $s -Name 'Updater' -OhneHash
        Set-TestQBWert -Schluessel $s -Name 'Updater' -Wert $textUnsichtbar
        $bildUnsichtbar = Get-TestQBWertBild $s 'Updater'
        foreach ($f in @($fHash, $fText)) {
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $f -Kontext $k) $false 'seit dem Scan veraendert' 'Vorschau nach unsichtbarer Aenderung'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'uebersprungen' 'veraendert' 'Aktion nach unsichtbarer Aenderung'
            Assert-WaechterGleichExakt $bildUnsichtbar (Get-TestQBWertBild $s 'Updater') 'Wert unberuehrt'
        }
        $fUnsichtbar = New-TestQBRegWertFund -Schluessel $s -Name 'Updater'
        $fUnsichtbarText = New-TestQBRegWertFund -Schluessel $s -Name 'Updater' -OhneHash
        Set-TestQBWert -Schluessel $s -Name 'Updater' -Wert $text
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fUnsichtbar -Kontext $k) 'uebersprungen' 'veraendert' 'Scan mit U+202E (Hash), jetzt ohne'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fUnsichtbarText -Kontext $k) 'uebersprungen' 'veraendert' 'Scan mit U+202E (Fund.Wert), jetzt ohne'
        $fZwj = New-TestQBRegWertFund -Schluessel $s -Name 'Updater' -Text ($text + $script:TestQBZwj)
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fZwj -Kontext $k) 'uebersprungen' 'veraendert' 'Vergleichswert mit U+200D'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Nachricht 'nichts in Quarantaene genommen'

        $fUpdater = New-TestQBRegWertFund -Schluessel $s -Name 'Updater'
        Remove-TestQBWert -Schluessel $s -Name 'Updater'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fUpdater -Kontext $k) $false 'existiert nicht mehr' 'Vorschau Doppelgaenger'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fUpdater -Kontext $k) 'uebersprungen' 'existiert nicht mehr' 'Aktion Doppelgaenger'
        Assert-WaechterGleichExakt $bildDoppel (Get-TestQBWertBild $s $nameDoppel) 'Doppelgaenger unberuehrt'
        Set-TestQBWert -Schluessel $s -Name 'Updater' -Wert $text
        $bildUpdater = Get-TestQBWertBild $s 'Updater'
        $fDoppel = New-TestQBRegWertFund -Schluessel $s -Name $nameDoppel
        $r = Invoke-WaechterAktion -Fund $fDoppel -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'entfernt' 'Doppelgaenger in Quarantaene'
        Assert-WaechterWahr ($null -eq (Get-TestQBWertBild $s $nameDoppel)) 'Doppelgaenger entfernt'
        Assert-WaechterGleichExakt $bildUpdater (Get-TestQBWertBild $s 'Updater') 'Updater unberuehrt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId) 'ok' 'wiederhergestellt' 'Doppelgaenger zurueck'
        Assert-WaechterGleichExakt $bildDoppel (Get-TestQBWertBild $s $nameDoppel) 'Doppelgaenger exakt zurueck'
        Assert-WaechterGleichExakt $bildUpdater (Get-TestQBWertBild $s 'Updater') 'Updater weiter unberuehrt'

        $fNur = New-TestQBRegWertFund -Schluessel $s -Name $rlo
        $r = Invoke-WaechterAktion -Fund $fNur -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'entfernt' 'Wert mit Namen U+202E'
        Assert-WaechterGleichExakt $bildStandard (Get-TestQBWertBild $s '') 'Standardwert unberuehrt'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fNur -Kontext $k) 'uebersprungen' 'existiert nicht mehr' 'zweiter Versuch'
        Assert-WaechterGleichExakt $bildStandard (Get-TestQBWertBild $s '') 'Standardwert weiter unberuehrt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId) 'ok' 'wiederhergestellt' 'U+202E-Wert zurueck'
        Assert-WaechterWahr ($null -ne (Get-TestQBWertBild $s $rlo)) 'U+202E-Wert wieder da'

        Assert-TestQBVorschau (Get-WaechterVorschau -Fund (New-TestQBRegWertFund -Schluessel $s -Name 'Updater' -OhneVergleich) -Kontext $k) $true 'keinen Vergleichswert' 'ohne Vergleichswert'
        $faelle = @(@(($s + '\..\fremd'), 'Ungueltig'), @(($s + ' '), 'nicht eindeutig'), @(($s + "`n"), 'nicht eindeutig'), @(($s + '\\x'), 'nicht eindeutig'))
        foreach ($fall in $faelle) {
            $pfad = [string]$fall[0]
            $f = New-TestQBRegWertFund -Schluessel $s -Name 'Updater'
            $f.Aktion['Schluessel'] = $pfad
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $f -Kontext $k) $false ([string]$fall[1]) ('Pfad ' + (ConvertTo-TestQBText $pfad))
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'fehler' ([string]$fall[1]) ('Aktion Pfad ' + (ConvertTo-TestQBText $pfad))
        }
        $f = New-TestQBRegWertFund -Schluessel $s -Name 'Updater'
        $f.Aktion['Schluessel'] = $s + [char]0x00A0
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'uebersprungen' 'existiert nicht mehr' 'Schluessel mit U+00A0 am Ende'
        Assert-WaechterGleichExakt $bildUpdater (Get-TestQBWertBild $s 'Updater') 'Updater am Ende unberuehrt'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet 2 -Nachricht 'nur die zwei bestaetigten Eintraege'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'RegistryWert: Wiederherstellung ueberschreibt nie, manipulierte Eintraege' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'regkonf'
        $k = $u.Kontext
        $s = New-TestQBSchluessel -Name 'konflikt'
        Set-TestQBWert -Schluessel $s -Name 'Konflikt' -Wert 'alt'
        $bildAlt = Get-TestQBWertBild $s 'Konflikt'
        $r = Invoke-WaechterAktion -Fund (New-TestQBRegWertFund -Schluessel $s -Name 'Konflikt') -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'entfernt' 'Quarantaene'
        $qid = [string]$r.QuarantaeneId
        foreach ($name in @('Konflikt', 'KONFLIKT')) {
            Set-TestQBWert -Schluessel $s -Name $name -Wert 'neu'
            $vorher = Get-TestQBWertBild $s $name
            $r = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid
            Assert-TestQBErgebnis $r 'fehler' 'existiert inzwischen wieder' ('Konflikt ' + $name)
            Assert-WaechterGleichExakt $vorher (Get-TestQBWertBild $s $name) ('vorhandener Wert ' + $name + ' unberuehrt')
            Remove-TestQBWert -Schluessel $s -Name $name
        }
        Assert-WaechterGleich 1 @(Get-WaechterQuarantaeneListe -Kontext $k).Count 'Eintrag bleibt aktiv'
        $eintragPfad = Get-TestQBEintragPfad $u.Daten $qid
        $sicherungPfad = Get-TestQBEintragPfad $u.Daten $qid 'original.quarantaene'
        $original = [System.IO.File]::ReadAllText($eintragPfad, [System.Text.Encoding]::UTF8)
        $originalSicherung = [System.IO.File]::ReadAllBytes($sicherungPfad)
        $faelle = @(
            @{ Text = 'gesicherten Daten sind beschaedigt (Pruefsumme passt nicht)'; Sicherung = { param($x) $x.Original.WertHash = ('0' * 64) } },
            @{ Text = 'gesicherten Daten sind beschaedigt (Pruefsumme passt nicht)'; Sicherung = { param($x) $x.Original.DatenBase64 = [System.Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('anders')) } },
            @{ Text = 'Werttyp/Vorgang unbekannt'; Sicherung = { param($x) $x.Original.Art = ('Str' + [char]0x202E + 'ing') } },
            @{ Text = 'Werttyp/Vorgang unbekannt'; Sicherung = { param($x) $x.Original.Vorgang = ('Geloescht' + [char]0x200B) } },
            @{ Text = 'Ungueltiger Registry-Pfad'; Sicherung = { param($x) $x.Original.Schluessel = ($x.Original.Schluessel + '\..\..\fremd') } },
            @{ Text = 'Adminrechte'; Sicherung = { param($x) $x.Original.Schluessel = 'HKLM:\SOFTWARE\WaechterTest\gibt-es-nicht' } },
            @{ Text = 'original.quarantaene ist beschaedigt (Pruefsumme passt nicht)'; Sicherung = { param($x) $x.Original.Name = 'Anderer' }; PruefsummeLassen = $true },
            @{ Text = 'gehoert zu einem anderen Quarantaene-Eintrag'; Sicherung = { param($x) $x.QuarantaeneId = 'q-19990101-0001' } },
            @{ Text = 'gehoert zu einem anderen Quarantaene-Eintrag'; Sicherung = { param($x) $x.AktionTyp = 'Datei' } },
            @{ Text = 'original.quarantaene ist ungueltig.'; Sicherung = { param($x) $x.Format = ([string]$x.Format + [char]0x202E) } },
            @{ Text = 'ist ungueltig (keine Originaldaten)'; Sicherung = { param($x) $x.PSObject.Properties.Remove('Original') } },
            @{ Text = 'original.quarantaene ist ungueltig: '; Roh = '{kaputt' },
            @{ Text = 'enthaelt keine Sicherung (original.quarantaene)'; Eintrag = { param($x) $x.PSObject.Properties.Remove('Inhalt') } },
            @{ Text = 'enthaelt keine Sicherung (original.quarantaene)'; Eintrag = { param($x) $x.Inhalt.Datei = 'datei.quarantaene' } },
            @{ Text = 'Pruefsumme der Sicherung original.quarantaene fehlt oder ist ungueltig'; Eintrag = { param($x) $x.Inhalt.Sha256 = 'xyz' } },
            @{ Text = 'gehoert zu einem anderen Quarantaene-Eintrag'; Eintrag = { param($x) $x.AktionTyp = 'Datei' } },
            @{ Text = 'Unbekannter Aktionstyp'; Eintrag = { param($x) $x.AktionTyp = ('Registry' + [char]0x202E + 'Wert') } },
            @{ Text = 'Unbekannter Status'; Eintrag = { param($x) $x.Status = ('aktiv' + [char]0x202E) } },
            @{ Text = 'beschaedigt'; Eintrag = { param($x) $x.QuarantaeneId = ($x.QuarantaeneId + [char]0x202E) } }
        )
        foreach ($fall in $faelle) {
            if ($null -ne $fall['Sicherung']) { Set-TestQBSicherung -Daten $u.Daten -Id $qid -Aendern $fall['Sicherung'] -PruefsummeLassen:([bool]$fall['PruefsummeLassen']) }
            if ($null -ne $fall['Roh']) {
                $rohKlar = [System.Text.Encoding]::Unicode.GetBytes([string]$fall['Roh'])
                [System.IO.File]::WriteAllBytes($sicherungPfad, (ConvertFrom-TestQBXor $rohKlar))
                $script:TestQBNeuSha = Get-TestQBBytesHash $rohKlar; $script:TestQBNeuLaenge = [long]$rohKlar.Length
                Set-TestQBJson -Pfad $eintragPfad -Aendern { param($x) $x.Inhalt.Sha256 = $script:TestQBNeuSha; $x.Inhalt.Laenge = $script:TestQBNeuLaenge }
            }
            if ($null -ne $fall['Eintrag']) { Set-TestQBJson -Pfad $eintragPfad -Aendern $fall['Eintrag'] }
            $r = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid
            Assert-TestQBErgebnis $r 'fehler' $fall.Text ('manipuliert: ' + $fall.Text)
            Assert-WaechterWahr ($null -eq (Get-TestQBWertBild $s 'Konflikt')) ('nichts geschrieben: ' + $fall.Text)
            [System.IO.File]::WriteAllText($eintragPfad, $original, [System.Text.UTF8Encoding]::new($false))
            [System.IO.File]::WriteAllBytes($sicherungPfad, $originalSicherung)
        }
        $weg = $sicherungPfad + '.weg'
        [System.IO.File]::Move($sicherungPfad, $weg)
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'original.quarantaene fehlt' 'Sicherung fehlt'
        Assert-WaechterWahr ($null -eq (Get-TestQBWertBild $s 'Konflikt')) 'nichts geschrieben ohne Sicherung'
        [System.IO.File]::Move($weg, $sicherungPfad)
        Assert-WaechterGleich 1 @(Get-WaechterQuarantaeneListe -Kontext $k).Count 'Eintrag nach allen Fehlversuchen weiter aktiv'
        $umweg = $s + '\umweg'
        Set-TestQBJson -Pfad $eintragPfad -Aendern { param($x) $x.Original.Schluessel = $umweg; $x.Original.Name = 'Umweg'; $x.Original.WertHash = ('0' * 64) }
        Set-TestQBWert -Schluessel $s -Name ('Konflikt' + $script:TestQBRlo) -Wert 'doppelgaenger'
        $bildDoppel = Get-TestQBWertBild $s ('Konflikt' + $script:TestQBRlo)
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'ok' 'wiederhergestellt' 'Wiederherstellung'
        Assert-WaechterGleichExakt $bildAlt (Get-TestQBWertBild $s 'Konflikt') 'alter Wert exakt zurueck'
        Assert-WaechterGleichExakt $bildDoppel (Get-TestQBWertBild $s ('Konflikt' + $script:TestQBRlo)) 'Doppelgaenger unberuehrt'
        Assert-WaechterFalsch (Test-TestQBSchluesselDa $umweg) 'Schluessel aus der Uebersicht nicht angelegt'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Netzwerkpfad, Link ins Netz, nur online, Datenordner im Netz (Attrappen, kein Netzzugriff)' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'netz'
        $k = $u.Kontext
        $netzGrund = $script:WaechterNetzwerkPfadGrund
        $netzForm = Join-Path $u.Ordner 'netzform'
        $netzLink = Join-Path $u.Ordner 'netzlink'
        [void][System.IO.Directory]::CreateDirectory($netzForm)
        [void][System.IO.Directory]::CreateDirectory($netzLink)
        $pForm = New-TestQBDatei -Ordner $netzForm -Name 'f.txt'
        $pFormZurueck = New-TestQBDatei -Ordner $netzForm -Name 'r.txt' -Zusatz 'zurueck'
        $pLink = New-TestQBDatei -Ordner $netzLink -Name 'l.txt'
        $pLinkZurueck = New-TestQBDatei -Ordner $netzLink -Name 'r.txt' -Zusatz 'zurueck'
        $pOnline = New-TestQBDatei -Ordner $u.Ordner -Name 'online.txt'
        $pLokal = New-TestQBDatei -Ordner $u.Ordner -Name 'lokal.txt'
        $hForm = Get-TestQBDateiHash $pForm; $hLink = Get-TestQBDateiHash $pLink; $hOnline = Get-TestQBDateiHash $pOnline; $hLokal = Get-TestQBDateiHash $pLokal
        $hFormZurueck = Get-TestQBDateiHash $pFormZurueck; $hLinkZurueck = Get-TestQBDateiHash $pLinkZurueck
        $fForm = New-TestQBDateiFund -Pfad $pForm
        $fFormBer = New-TestQBFund -Aktion (New-WaechterAktion -Typ DateiBereinigen -Pfad $pForm -Methode Zeilen -Details @{ DateiHash = $hForm; Zeile = 2; Ausschnitt = 'x'; Zeilen = @(2) }) -Ort $pForm -Modul 'Projekte'
        $fLink = New-TestQBDateiFund -Pfad $pLink
        $fOnline = New-TestQBDateiFund -Pfad $pOnline
        $fLokal = New-TestQBDateiFund -Pfad $pLokal
        $rFormQ = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad $pFormZurueck) -Kontext $k
        Assert-TestQBErgebnis $rFormQ 'ok' 'Datei in Quarantaene verschoben' 'Vorab-Quarantaene (Form)'
        $rLinkQ = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad $pLinkZurueck) -Kontext $k
        Assert-TestQBErgebnis $rLinkQ 'ok' 'Datei in Quarantaene verschoben' 'Vorab-Quarantaene (Link)'
        $qForm = [string]$rFormQ.QuarantaeneId; $qLink = [string]$rLinkQ.QuarantaeneId

        Invoke-TestQBMitStubs -Form @($netzForm + '\') -Skript {
            foreach ($fNetz in @($fForm, $fFormBer)) {
                $vNetz = Get-WaechterVorschau -Fund $fNetz -Kontext $k
                Assert-TestQBVorschau $vNetz $false $netzGrund 'Vorschau Netzwerkpfad (Form)'
                Assert-TestQBText ([string]$vNetz.Fehler) 'es wird nichts angefasst' 'Vorschau Netzwerkpfad (Form)'
                Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fNetz -Kontext $k) 'fehler' $netzGrund 'Aktion Netzwerkpfad (Form)'
            }
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qForm) 'fehler' $netzGrund 'Wiederherstellung auf Netzwerkpfad (Form)'
        }
        Assert-WaechterGleichExakt $hForm (Get-TestQBDateiHash $pForm) 'Datei (Form) unberuehrt'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pFormZurueck)) 'nichts auf den "Netzwerkpfad" wiederhergestellt'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet 2 -Nachricht 'keine neuen q-Ordner (Form)'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qForm) 'ok' 'Datei wiederhergestellt' 'Wiederherstellung ohne Attrappe (Form)'
        Assert-WaechterGleichExakt $hFormZurueck (Get-TestQBDateiHash $pFormZurueck) 'Datei (Form) exakt zurueck'

        Invoke-TestQBMitStubs -Link $netzLink -Skript {
            $vLink = Get-WaechterVorschau -Fund $fLink -Kontext $k
            Assert-TestQBVorschau $vLink $false 'zeigt ins Netz' 'Vorschau Link ins Netz'
            Assert-TestQBText ([string]$vLink.Fehler) 'UNC\server.example.invalid\freigabe' 'Vorschau Link ins Netz: Ziel'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fLink -Kontext $k) 'fehler' 'zeigt ins Netz' 'Aktion Link ins Netz'
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qLink) 'fehler' 'zeigt ins Netz' 'Wiederherstellung ueber Link ins Netz'
        }
        Assert-WaechterGleichExakt $hLink (Get-TestQBDateiHash $pLink) 'Datei (Link) unberuehrt'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pLinkZurueck)) 'nichts hinter dem "Link ins Netz" wiederhergestellt'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet 2 -Nachricht 'keine neuen q-Ordner (Link)'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qLink) 'ok' 'Datei wiederhergestellt' 'Wiederherstellung ohne Attrappe (Link)'
        Assert-WaechterGleichExakt $hLinkZurueck (Get-TestQBDateiHash $pLinkZurueck) 'Datei (Link) exakt zurueck'

        Invoke-TestQBMitStubs -Online $pOnline -Skript {
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fOnline -Kontext $k) $false $script:WaechterNurOnlineGrund 'Vorschau nur online'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fOnline -Kontext $k) 'fehler' $script:WaechterNurOnlineGrund 'Aktion nur online'
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fLokal -Kontext $k) $true 'Datei in Quarantaene verschieben' 'Vorschau lokale Nachbardatei'
        }
        Assert-WaechterGleichExakt $hOnline (Get-TestQBDateiHash $pOnline) 'Datei (nur online) unberuehrt'

        $s = New-TestQBSchluessel -Name 'netz'
        Set-TestQBWert -Schluessel $s -Name 'Wert' -Wert 'harmlos'
        $bildWert = Get-TestQBWertBild $s 'Wert'
        $fWert = New-TestQBRegWertFund -Schluessel $s -Name 'Wert'
        $protokollVorher = Get-TestQBProtokoll $u.Daten
        Invoke-TestQBInteraktiv -Interaktiv $false -Skript {
            Invoke-TestQBMitStubs -Laufwerk -Skript {
                Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fLokal -Kontext $k) 'fehler' $netzGrund 'Datei auf Netzlaufwerk'
                $rWert = Invoke-WaechterAktion -Fund $fWert -Kontext $k
                Assert-TestQBErgebnis $rWert 'fehler' 'Der Quarantaene-Ordner wird nicht benutzt' 'Registry-Wert, Datenordner auf Netzlaufwerk'
                Assert-WaechterWahr ($null -eq $rWert.QuarantaeneId) 'keine Quarantaene-Id ohne Quarantaene-Ordner'
                Assert-WaechterGleichExakt $bildWert (Get-TestQBWertBild $s 'Wert') 'Registry-Wert unberuehrt (keine Sicherung moeglich)'
                Assert-WaechterFehler { Get-WaechterQuarantaeneListe -Kontext $k } 'Liste mit Datenordner im Netz'
                Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qLink) 'fehler' 'Der Quarantaene-Ordner wird nicht benutzt' 'Wiederherstellung mit Datenordner im Netz'
            }
        }
        Assert-TestQBMeldung 'Aktionsprotokoll nicht geschrieben' 'Warnung statt Protokoll'
        Assert-WaechterGleichExakt $protokollVorher (Get-TestQBProtokoll $u.Daten) 'Aktionsprotokoll unveraendert'
        Assert-WaechterGleichExakt $hLokal (Get-TestQBDateiHash $pLokal) 'Datei (Netzlaufwerk) unberuehrt'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet 2 -Nachricht 'keine neuen q-Ordner (Netzlaufwerk)'

        foreach ($netzText in @('\\server.example.invalid\freigabe\x.ps1', '//server.example.invalid/freigabe/x.ps1', '\\server.example.invalid@SSL\DavWWWRoot\x.ps1',
                                'file://server.example.invalid/freigabe/x.ps1', '\\?\UNC\server.example.invalid\freigabe\x.ps1', '\??\UNC\server.example.invalid\freigabe\x.ps1')) {
            Assert-WaechterWahr ($null -eq (Get-QuarantaeneDateiPfad $netzText)) ('kein lokaler Dateipfad: ' + $netzText)
        }
        Assert-WaechterGleich 0 @(Get-WaechterQuarantaeneListe -Kontext $k).Count 'ohne Attrappen wieder lesbar, nichts aktiv'
        Assert-WaechterGleich 2 @(Get-WaechterQuarantaeneListe -Kontext $k -Alle).Count 'zwei wiederhergestellte Eintraege'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Datei: Rundreise (auch BIB-Fund mit Sha256), Attribute, Zeitstempel, leere und grosse Dateien' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'datei'
        $k = $u.Kontext
        $bibOrdner = Join-Path $u.Ordner 'bib'
        [void][System.IO.Directory]::CreateDirectory($bibOrdner)
        $pNormal = New-TestQBDatei -Ordner $u.Ordner -Name 'normal.ps1' -Zusatz 'Write-Output zwei'
        $pBib = New-TestQBDatei -Ordner $bibOrdner -Name 'paket.bin' -Zusatz 'bibliothek'
        $erstellt = [DateTime]::new(2020, 1, 2, 3, 4, 5, [DateTimeKind]::Utc)
        $geaendert = [DateTime]::new(2021, 6, 7, 8, 9, 10, [DateTimeKind]::Utc)
        [System.IO.File]::SetCreationTimeUtc($pBib, $erstellt)
        [System.IO.File]::SetLastWriteTimeUtc($pBib, $geaendert)
        $attrSoll = [int]([System.IO.FileAttributes]::ReadOnly -bor [System.IO.FileAttributes]::Hidden)
        [System.IO.File]::SetAttributes($pBib, [System.IO.FileAttributes]$attrSoll)
        $pGross = Join-Path $u.Ordner 'gross.bin'
        $zufall = [byte[]]::new(200005); [System.Random]::new(42).NextBytes($zufall); [System.IO.File]::WriteAllBytes($pGross, $zufall)
        $pBlock = Join-Path $u.Ordner 'block.bin'
        $block = [byte[]]::new(65536); [System.Random]::new(7).NextBytes($block); [System.IO.File]::WriteAllBytes($pBlock, $block)
        $pLeer = Join-Path $u.Ordner 'leer.txt'
        [System.IO.File]::WriteAllBytes($pLeer, [byte[]]::new(0))
        $pfade = @($pNormal, $pBib, $pGross, $pBlock, $pLeer)
        $hashes = [System.Collections.Generic.List[string]]::new()
        $inhalte = [System.Collections.Generic.List[object]]::new()
        foreach ($p in $pfade) { $hashes.Add((Get-TestQBDateiHash $p)); $inhalte.Add([System.IO.File]::ReadAllBytes($p)) }

        $fBib = New-TestQBDateiFund -Pfad $pBib -NurSha256 -Modul 'Bibliotheken' -Titel 'Bibliothek (Test)'
        Assert-WaechterFund $fBib 'Bibliotheken'
        Assert-WaechterWahr ([string]$fBib.Id -cmatch '^BIB-[0-9a-f]{16}') ('BIB-Id: ' + $fBib.Id)
        Assert-WaechterGleichExakt $hashes[1] ([string]$fBib.Sha256) 'Fund.Sha256'
        Assert-WaechterWahr ($null -eq (Get-QuarantaeneFeld $fBib.Daten 'DateiHash')) 'BIB-Fund ohne Daten.DateiHash'
        $funde = @((New-TestQBDateiFund -Pfad $pNormal), $fBib, (New-TestQBDateiFund -Pfad $pGross), (New-TestQBDateiFund -Pfad $pBlock), (New-TestQBDateiFund -Pfad $pLeer))
        $v = Get-WaechterVorschau -Fund $funde[0] -Kontext $k
        Assert-TestQBVorschau $v $true 'Datei in Quarantaene verschieben' 'Vorschau Datei'
        foreach ($teil in @('Die Datei wird nicht ausgefuehrt.', ('SHA256 ' + $hashes[0]), 'Signatur: ', 'Adminrechte: nicht noetig')) { Assert-TestQBText ([string]$v.Text) $teil 'Vorschau Datei' }
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fBib -Kontext $k) $true ('SHA256 ' + $hashes[1]) 'Vorschau BIB'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Nachricht 'Vorschau aendert nichts'

        $ids = [System.Collections.Generic.List[string]]::new()
        $schluessel = $script:WaechterXorSchluessel
        for ($i = 0; $i -lt $funde.Length; $i++) {
            $r = Invoke-WaechterAktion -Fund $funde[$i] -Kontext $k
            Assert-TestQBErgebnis $r 'ok' 'Datei in Quarantaene verschoben' ('Aktion ' + $i)
            Assert-TestQBQid $r ('Aktion ' + $i)
            Assert-WaechterGleichExakt ([string]$funde[$i].Id) ([string]$r.Id) 'Ergebnis-Id = Fund-Id'
            Assert-WaechterFalsch ([System.IO.File]::Exists($pfade[$i])) ('Original entfernt ' + $i)
            $qDatei = Get-TestQBInhaltPfad $u.Daten $r.QuarantaeneId
            $meta = Get-WaechterSicherung -Id ([string](Get-TestQBEintrag $u.Daten $r.QuarantaeneId).SicherungsId)
            Assert-WaechterWahr ([bool]$meta.Verschleiert -and [string]::Equals([string]$meta.Verfahren, 'xor16', [System.StringComparison]::Ordinal)) ('meta.json: verschleiert, xor16 ' + $i)
            Assert-WaechterGleichExakt $hashes[$i] ([string]$meta.Sha256) ('meta.json: SHA256 des Klartexts ' + $i)
            Assert-WaechterGleich ([long]([byte[]]$inhalte[$i]).Length) ([long]$meta.Groesse) ('meta.json: Groesse ' + $i)
            $qBytes = [System.IO.File]::ReadAllBytes($qDatei)
            $orig = [byte[]]$inhalte[$i]
            Assert-WaechterGleich $orig.Length $qBytes.Length ('Laenge der Quarantaene-Datei ' + $i)
            if ($orig.Length -gt 0) {
                Assert-WaechterFalsch ([string]::Equals((Get-TestQBDateiHash $qDatei), $hashes[$i], [System.StringComparison]::Ordinal)) ('verschleiert abgelegt ' + $i)
                foreach ($bereich in @(@(0, 48), @(65520, 65552), @(131056, 131088), @(($orig.Length - 24), $orig.Length))) {
                    $von = [Math]::Max(0, [int]$bereich[0]); $bis = [Math]::Min($orig.Length, [int]$bereich[1])
                    for ($j = $von; [int]$j -lt [int]$bis; $j++) {
                        if (([int]$qBytes[$j] -bxor [int]$schluessel[$j % 16]) -ne [int]$orig[$j]) { throw ('XOR-Format falsch bei Byte ' + $j + ' (Datei ' + $i + ')') }
                    }
                }
            }
            $ids.Add([string]$r.QuarantaeneId)
        }
        $klartext = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes((Get-TestQBInhaltPfad $u.Daten $ids[0])))
        Assert-WaechterWahr ($klartext.IndexOf('Write-Output', [System.StringComparison]::Ordinal) -lt 0) 'kein Klartext in der Quarantaene'
        $eBib = Get-TestQBEintrag $u.Daten $ids[1]
        Assert-WaechterGleichExakt 'Bibliotheken' ([string]$eBib.Modul) 'eintrag.Modul'
        Assert-WaechterGleichExakt ([string]$fBib.Id) ([string]$eBib.FundId) 'eintrag.FundId (BIB)'
        Assert-WaechterGleichExakt 'Datei' ([string]$eBib.AktionTyp) 'eintrag.AktionTyp'
        Assert-WaechterGleichExakt 'aktiv' ([string]$eBib.Status) 'eintrag.Status'
        Assert-WaechterGleichExakt $hashes[1] ([string]$eBib.Original.Sha256) 'eintrag.Original.Sha256'
        Assert-WaechterGleichExakt $pBib ([string]$eBib.Original.Pfad) 'eintrag.Original.Pfad (Anzeige eines gewoehnlichen Pfads)'
        Assert-WaechterGleichExakt ([string]$eBib.SicherungsId) ([string]$eBib.Original.SicherungsId) 'eintrag.Original.SicherungsId'
        Assert-WaechterGleichExakt 'xor16' ([string]$eBib.Original.Verschleierung) 'eintrag.Original.Verschleierung'
        Assert-WaechterGleichExakt 'original.quarantaene' ([string]$eBib.Inhalt.Datei) 'eintrag.Inhalt.Datei'
        $sBib = Get-TestQBSicherung $u.Daten $ids[1]
        Assert-WaechterGleichExakt $pBib ([string]$sBib.Original.Pfad) 'Sicherung: Pfad exakt'
        Assert-WaechterGleichExakt $hashes[1] ([string]$sBib.Original.Sha256) 'Sicherung: Sha256'
        Assert-WaechterGleich $attrSoll ([int]$sBib.Original.AttributeWert -band $attrSoll) 'Sicherung: Attribute ReadOnly/Hidden'
        Assert-WaechterGleich $erstellt.ToFileTimeUtc() ([long]$sBib.Original.Erstellt) 'Sicherung: Erstellzeit'
        Assert-WaechterFalsch ([bool]$sBib.Original.NameMehrdeutig) 'Sicherung: Name eindeutig'
        $liste = @(Get-WaechterQuarantaeneListe -Kontext $k)
        Assert-WaechterGleich 5 $liste.Count 'fuenf aktive Eintraege'
        foreach ($e in $liste) { Assert-WaechterGleichExakt 'Datei' ([string]$e.AktionTyp) 'AktionTyp in der Liste' }
        Assert-TestQBText (Get-TestQBProtokoll $u.Daten) ([string]$fBib.Id) 'Protokoll mit BIB-Id'

        [System.IO.Directory]::Delete($bibOrdner, $false)
        for ($i = $ids.Count - 1; $i -ge 0; $i--) {
            $r = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $ids[$i]
            Assert-TestQBErgebnis $r 'ok' 'Datei wiederhergestellt' ('Wiederherstellung ' + $i)
            Assert-WaechterGleichExakt $hashes[$i] (Get-TestQBDateiHash $pfade[$i]) ('Inhalt exakt zurueck ' + $i)
        }
        Assert-WaechterGleich 0 ([System.IO.FileInfo]::new($pLeer)).Length 'leere Datei bleibt leer'
        $attrIst = [int][System.IO.File]::GetAttributes($pBib)
        Assert-WaechterGleich $attrSoll ($attrIst -band $attrSoll) 'Attribute ReadOnly/Hidden zurueck'
        Assert-WaechterGleich $erstellt.Ticks ([System.IO.File]::GetCreationTimeUtc($pBib)).Ticks 'Erstellzeit zurueck'
        Assert-WaechterGleich $geaendert.Ticks ([System.IO.File]::GetLastWriteTimeUtc($pBib)).Ticks 'Aenderungszeit zurueck'
        Assert-WaechterGleich 0 @(Get-WaechterQuarantaeneListe -Kontext $k).Count 'keine aktiven Eintraege mehr'
        $alle = @(Get-WaechterQuarantaeneListe -Kontext $k -Alle)
        Assert-WaechterGleich 5 $alle.Count 'Eintraege mit -Alle'
        foreach ($e in $alle) { Assert-WaechterGleichExakt 'wiederhergestellt' ([string]$e.Status) 'Status nach Wiederherstellung' }
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Datei: seit dem Scan veraendert, Pfad- und Aktionspruefungen (nie das Falsche verschieben)' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'dpruef'
        $k = $u.Kontext
        $o = $u.Ordner
        $rlo = $script:TestQBRlo

        $pA = New-TestQBDatei -Ordner $o -Name 'a.txt'
        $fA = New-TestQBDateiFund -Pfad $pA
        $fAbib = New-TestQBDateiFund -Pfad $pA -NurSha256 -Modul 'Bibliotheken'
        Set-TestQBDateiText -Pfad $pA -Text ('Write-Output test' + "`r`n" + $script:TestQBZwsp)
        $hA = Get-TestQBDateiHash $pA
        foreach ($f in @($fA, $fAbib)) {
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $f -Kontext $k) $false 'seit dem Scan veraendert' ('Vorschau veraendert ' + $f.Modul)
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'uebersprungen' 'seit dem Scan veraendert' ('Aktion veraendert ' + $f.Modul)
            Assert-WaechterGleichExakt $hA (Get-TestQBDateiHash $pA) 'Datei unberuehrt'
        }
        $fBeide = New-TestQBFund -Aktion (New-WaechterAktion -Typ Datei -Pfad $pA) -Ort $pA -Daten @{ DateiHash = $hA } -Sha256 ('0' * 64)
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fBeide -Kontext $k) 'uebersprungen' 'seit dem Scan veraendert' 'DateiHash passt, Sha256 nicht'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund (New-TestQBDateiFund -Pfad $pA -OhneHash) -Kontext $k) $true 'keine Pruefsumme der Datei' 'ohne Pruefsumme'
        Assert-WaechterGleichExakt $hA (Get-TestQBDateiHash $pA) 'Datei weiter unberuehrt'

        $pEcht = New-TestQBDatei -Ordner $o -Name 'datei.txt'
        $pDoppel = New-TestQBDatei -Ordner $o -Name ('dat' + $rlo + 'ei.txt') -Zusatz 'doppel'
        $hDoppel = Get-TestQBDateiHash $pDoppel
        $fEcht = New-TestQBDateiFund -Pfad $pEcht
        [System.IO.File]::Delete($pEcht)
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fEcht -Kontext $k) $false 'existiert nicht mehr' 'Vorschau verschwunden'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fEcht -Kontext $k) 'uebersprungen' 'existiert nicht mehr' 'Aktion verschwunden'
        Assert-WaechterGleichExakt $hDoppel (Get-TestQBDateiHash $pDoppel) 'Doppelgaenger unberuehrt'
        $pEcht = New-TestQBDatei -Ordner $o -Name 'datei.txt'
        $hEcht = Get-TestQBDateiHash $pEcht
        $rDoppel = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad $pDoppel) -Kontext $k
        Assert-TestQBErgebnis $rDoppel 'ok' 'Datei in Quarantaene verschoben' 'Doppelgaenger in Quarantaene'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pDoppel)) 'Doppelgaenger entfernt'
        Assert-WaechterGleichExakt $hEcht (Get-TestQBDateiHash $pEcht) 'echte Datei unberuehrt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $rDoppel.QuarantaeneId) 'ok' 'Datei wiederhergestellt' 'Doppelgaenger zurueck'
        Assert-WaechterGleichExakt $hDoppel (Get-TestQBDateiHash $pDoppel) 'Doppelgaenger exakt zurueck'
        Assert-WaechterGleichExakt $hEcht (Get-TestQBDateiHash $pEcht) 'echte Datei weiter unberuehrt'

        $fOrdner = New-TestQBDateiFund -Pfad $pEcht
        $fOrdner.Aktion['Pfad'] = $o
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fOrdner -Kontext $k) 'fehler' 'Das Ziel ist ein Ordner' 'Ordner'
        foreach ($unter in @('Berichte', 'Quarantaene')) {
            $d = Join-Path $u.Daten $unter
            [void][System.IO.Directory]::CreateDirectory($d)
            $pAus = New-TestQBDatei -Ordner $d -Name 'aus.txt'
            $hAus = Get-TestQBDateiHash $pAus
            $fAus = New-TestQBDateiFund -Pfad $pAus
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fAus -Kontext $k) $false 'ausgeschlossenen Ordner' ('Vorschau ' + $unter)
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fAus -Kontext $k) 'uebersprungen' 'ausgeschlossenen Ordner' ('Aktion ' + $unter)
            Assert-WaechterGleichExakt $hAus (Get-TestQBDateiHash $pAus) ('Datei in ' + $unter + ' unberuehrt')
        }
        $ausOrdner = Join-Path $o 'ausgeschlossen'
        [void][System.IO.Directory]::CreateDirectory($ausOrdner)
        $pAus = New-TestQBDatei -Ordner $ausOrdner -Name 'aus.txt'
        $fAus = New-TestQBDateiFund -Pfad $pAus
        $fNachbar = New-TestQBDateiFund -Pfad (New-TestQBDatei -Ordner $o -Name 'nachbar.txt')
        Set-WaechterTestModus -Aus
        try {
            [void](Set-WaechterAusschluesse -Pfade @($ausOrdner))
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fNachbar -Kontext $k) $true 'Datei in Quarantaene verschieben' 'Gegenprobe: Nachbarordner nicht ausgeschlossen'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fAus -Kontext $k) 'uebersprungen' 'ausgeschlossenen Ordner' 'Ausschlussliste'
        } finally {
            [void](Set-WaechterAusschluesse -Pfade $null)
            Set-WaechterTestModus
        }
        Assert-WaechterWahr ([System.IO.File]::Exists($pAus)) 'Datei in der Ausschlussliste unberuehrt'

        $pBasis = New-TestQBDatei -Ordner $o -Name 'basis.txt'
        $hBasis = Get-TestQBDateiHash $pBasis
        $boesePfade = @(($pBasis + ':strom'), 'basis.txt', (Join-Path $o '*.txt'), ($pBasis + [char]1), ($pBasis + '.'), ($pBasis + ' '),
                        (Join-Path $o 'unter\..\basis.txt'), '%TEMP%\basis.txt', 'C:basis.txt', (' ' + $pBasis),
                        ($pBasis + [char]0x00A0), ($pBasis + [char]0x0085), ($o + [char]0x00A0 + '\basis.txt'), ($o + [char]0x0085 + '\basis.txt'))
        foreach ($bad in $boesePfade) {
            $f = New-TestQBDateiFund -Pfad $pBasis
            $f.Aktion['Pfad'] = $bad
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $f -Kontext $k) $false 'Ungueltiger Dateipfad' ('Vorschau ' + (Get-QuarantaeneKurz $bad))
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'fehler' 'Ungueltiger Dateipfad im Bericht' ('Aktion ' + (Get-QuarantaeneKurz $bad))
        }
        Assert-WaechterGleichExakt $hBasis (Get-TestQBDateiHash $pBasis) 'Basisdatei unberuehrt'
        foreach ($zeichen in @([char]39, [char]0x2019)) {
            $f = New-TestQBDateiFund -Pfad $pBasis
            $f.Aktion['Pfad'] = $pBasis + $zeichen
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'uebersprungen' 'existiert nicht mehr' ('Name mit U+' + ([int]$zeichen).ToString('X4'))
        }
        Assert-WaechterGleichExakt $hBasis (Get-TestQBDateiHash $pBasis) 'Basisdatei unberuehrt (Anfuehrungszeichen)'

        $echt = Join-Path $o 'echt'
        [void][System.IO.Directory]::CreateDirectory($echt)
        $pJ = New-TestQBDatei -Ordner $echt -Name 'j.txt'
        $hJ = Get-TestQBDateiHash $pJ
        $umweg = Join-Path $o 'umweg'
        New-TestQBJunction -Pfad $umweg -Ziel $echt
        $fJ = New-TestQBDateiFund -Pfad (Join-Path $umweg 'j.txt')
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fJ -Kontext $k) $false 'Junction' 'Vorschau Junction'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fJ -Kontext $k) 'fehler' 'Der Pfad fuehrt ueber eine Junction' 'Aktion Junction'
        Assert-WaechterGleichExakt $hJ (Get-TestQBDateiHash $pJ) 'Datei hinter der Junction unberuehrt'

        $pFeldA = New-TestQBDatei -Ordner $o -Name 'feld-a.txt'
        $pFeldB = New-TestQBDatei -Ordner $o -Name 'feld-b.txt' -Zusatz 'b'
        $hFeldA = Get-TestQBDateiHash $pFeldA; $hFeldB = Get-TestQBDateiHash $pFeldB
        $fFeld = New-TestQBDateiFund -Pfad $pFeldA
        $obj = [pscustomobject]@{ Typ = 'Datei'; Pfad = $pFeldA }
        $obj.PSObject.Properties.Add([System.Management.Automation.PSNoteProperty]::new(('Pf' + [char]0x00AD + 'ad'), $pFeldB))
        $fFeld.Aktion = $obj
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fFeld -Kontext $k) $false 'mehrdeutiger Schluessel' 'Vorschau Doppelgaenger-Feld (Objekt)'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fFeld -Kontext $k) 'fehler' 'mehrdeutiger Schluessel' 'Aktion Doppelgaenger-Feld (Objekt)'
        $fFeld2 = New-TestQBDateiFund -Pfad $pFeldA
        $fFeld2.Aktion[('Pf' + [char]0x00AD + 'ad')] = $pFeldB
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fFeld2 -Kontext $k) 'fehler' 'mehrdeutiger Schluessel' 'Aktion Doppelgaenger-Feld (Tabelle)'
        Assert-WaechterGleichExakt $hFeldA (Get-TestQBDateiHash $pFeldA) 'Datei A unberuehrt'
        Assert-WaechterGleichExakt $hFeldB (Get-TestQBDateiHash $pFeldB) 'Datei B unberuehrt'

        $pG = New-TestQBDatei -Ordner $o -Name 'g.txt'
        $hG = Get-TestQBDateiHash $pG
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $pG) -Kontext $k) 'uebersprungen' 'keine Aktion vorgesehen' 'Typ Keine'
        $fWl = New-TestQBDateiFund -Pfad $pG
        Invoke-QuarantaeneFeldSetzen -Objekt $fWl -Name 'Whitelist' -Wert 'Testliste'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fWl -Kontext $k) $false 'Whitelist' 'Vorschau Whitelist'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fWl -Kontext $k) 'uebersprungen' 'Whitelist' 'Aktion Whitelist'
        $fTyp = New-TestQBDateiFund -Pfad $pG
        $fTyp.Aktion['Typ'] = ('Dat' + $rlo + 'ei')
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fTyp -Kontext $k) 'fehler' 'Ungueltige Aktion' 'Typ mit U+202E'
        $fOhne = New-TestQBDateiFund -Pfad $pG
        $fOhne.Aktion.Remove('Pfad')
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fOhne -Kontext $k) 'fehler' 'Ungueltige Aktion' 'Pfad fehlt'
        Assert-WaechterGleichExakt $hG (Get-TestQBDateiHash $pG) 'Datei bei Keine/Whitelist/ungueltig unberuehrt'

        & {
            function Get-WaechterSignatur { param([AllowEmptyString()][string]$Pfad, [switch]$AuchSkripte) return [pscustomobject]@{ Status = 'Gueltig'; IstMicrosoft = $true; Signierer = 'CN=Microsoft Windows, O=Microsoft Corporation' } }
            $fMs = New-TestQBDateiFund -Pfad $pG
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fMs -Kontext $k) $false 'Microsoft-Signatur' 'Vorschau Microsoft-Signatur'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fMs -Kontext $k) 'fehler' 'Geschuetzte Systemdatei mit gueltiger Microsoft-Signatur' 'Aktion Microsoft-Signatur'
        }
        Assert-WaechterGleichExakt $hG (Get-TestQBDateiHash $pG) 'Microsoft-signierte Datei unberuehrt'
        & {
            function Test-WaechterSystemPfad { param([AllowNull()][string]$Pfad) return $true }
            $fSys = New-TestQBDateiFund -Pfad $pG
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fSys -Kontext $k) 'fehler' 'Adminrechte' 'Systemordner ohne Adminrechte'
            Invoke-QuarantaeneFeldSetzen -Objekt $k -Name 'IstAdmin' -Wert $true
            try { Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fSys -Kontext $k) $true 'Adminrechte: noetig (vorhanden)' 'Vorschau Systemordner mit Adminrechten' }
            finally { Invoke-QuarantaeneFeldSetzen -Objekt $k -Name 'IstAdmin' -Wert $false }
        }
        Assert-WaechterGleichExakt $hG (Get-TestQBDateiHash $pG) 'Datei im "Systemordner" unberuehrt'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet 1 -Nachricht 'nur der Doppelgaenger war in Quarantaene'
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Datei: Wiederherstellung ueberschreibt nie, manipulierte Eintraege, Junction im Zielweg' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'dwh'
        $k = $u.Kontext
        $o = $u.Ordner
        $p = New-TestQBDatei -Ordner $o -Name 'w.txt' -Zusatz 'wiederherstellen'
        $h = Get-TestQBDateiHash $p
        $r = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad $p) -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'Datei in Quarantaene verschoben' 'Quarantaene'
        $qid = [string]$r.QuarantaeneId

        Set-TestQBDateiText -Pfad $p -Text 'neu'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'existiert inzwischen wieder eine Datei' 'Datei am Ziel'
        Assert-WaechterGleichExakt 'neu' ([System.IO.File]::ReadAllText($p)) 'vorhandene Datei unberuehrt'
        [System.IO.File]::Delete($p)
        [void][System.IO.Directory]::CreateDirectory($p)
        $rOrdner = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid
        Assert-TestQBErgebnis $rOrdner 'fehler' 'liegt inzwischen ein Ordner mit diesem Namen' 'Ordner am Ziel'
        Assert-WaechterWahr (([string]$rOrdner.Text).IndexOf('eine Datei', [System.StringComparison]::Ordinal) -lt 0) 'Ordner am Ziel heisst nicht Datei'
        Assert-WaechterGleich 0 ([System.IO.Directory]::GetFileSystemEntries($p)).Length 'nichts in den Ordner geschrieben'
        [System.IO.Directory]::Delete($p, $false)
        Assert-WaechterGleich 1 @(Get-WaechterQuarantaeneListe -Kontext $k).Count 'Eintrag bleibt aktiv'

        $eintragPfad = Get-TestQBEintragPfad $u.Daten $qid
        $sicherungPfad = Get-TestQBEintragPfad $u.Daten $qid 'original.quarantaene'
        $eintragText = [System.IO.File]::ReadAllText($eintragPfad, [System.Text.Encoding]::UTF8)
        $sicherungBytes = [System.IO.File]::ReadAllBytes($sicherungPfad)
        $berichtZiel = Join-Path (Join-Path $u.Daten 'Berichte') 'w.txt'
        $faelle = @(
            @{ Text = 'gehoert zu einer anderen Datei (Pfad oder Pruefsumme passt nicht)'; Sicherung = { param($x) $x.Original.Sha256 = ('0' * 64) } },
            @{ Text = 'Pruefsumme im Quarantaene-Eintrag fehlt oder ist ungueltig'; Sicherung = { param($x) $x.Original.Sha256 = 'xyz' } },
            @{ Text = 'Keine gueltige Sicherungs-Id'; Sicherung = { param($x) $x.Original.SicherungsId = '..\s-20261206-120000-abcd' } },
            @{ Text = 'fehlt oder ist unlesbar'; Sicherung = { param($x) $x.Original.SicherungsId = 's-19990101-000000-0000' } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Pfad = 'relativ\w.txt' } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Pfad = ([string]$x.Original.Pfad + ':strom') } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Pfad = ([string]$x.Original.Pfad + '.') } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.NameMehrdeutig = $true } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.NameMehrdeutig = $true; $x.Original.Pfad = ('\\?\' + [string]$x.Original.Pfad) } },
            @{ Text = 'ausgeschlossenen Ordner'; Sicherung = { param($x) $x.Original.Pfad = $berichtZiel } },
            @{ Text = 'original.quarantaene ist beschaedigt (Pruefsumme passt nicht)'; Sicherung = { param($x) $x.Original.Pfad = $berichtZiel }; PruefsummeLassen = $true },
            @{ Text = 'beschaedigt'; Eintrag = { param($x) $x.QuarantaeneId = ([string]$x.QuarantaeneId + [char]0x202E) } },
            @{ Text = 'Unbekannter Aktionstyp'; Eintrag = { param($x) $x.AktionTyp = ('Dat' + [char]0x202E + 'ei') } },
            @{ Text = 'gehoert zu einem anderen Quarantaene-Eintrag'; Eintrag = { param($x) $x.AktionTyp = 'RegistryWert' } },
            @{ Text = 'Unbekannter Status'; Eintrag = { param($x) $x.Status = ('aktiv' + [char]0x202E) } }
        )
        foreach ($fall in $faelle) {
            if ($null -ne $fall['Sicherung']) { Set-TestQBSicherung -Daten $u.Daten -Id $qid -Aendern $fall['Sicherung'] -PruefsummeLassen:([bool]$fall['PruefsummeLassen']) }
            if ($null -ne $fall['Eintrag']) { Set-TestQBJson -Pfad $eintragPfad -Aendern $fall['Eintrag'] }
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' $fall.Text ('manipuliert: ' + $fall.Text)
            Assert-WaechterFalsch ([System.IO.File]::Exists($p)) ('nichts wiederhergestellt: ' + $fall.Text)
            Assert-WaechterGleich 0 (Get-TestQBDateiZahl -Ordner $o -Muster '.waechter-*') ('keine temporaere Datei: ' + $fall.Text)
            [System.IO.File]::WriteAllText($eintragPfad, $eintragText, [System.Text.UTF8Encoding]::new($false))
            [System.IO.File]::WriteAllBytes($sicherungPfad, $sicherungBytes)
        }
        Assert-WaechterFalsch ([System.IO.File]::Exists($berichtZiel)) 'nichts in Berichte geschrieben'
        [System.IO.File]::Move($sicherungPfad, ($sicherungPfad + '.weg'))
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'original.quarantaene fehlt' 'Sicherung fehlt'
        [System.IO.File]::Move(($sicherungPfad + '.weg'), $sicherungPfad)
        Assert-WaechterFalsch ([System.IO.File]::Exists($p)) 'nichts wiederhergestellt ohne Sicherung'

        $qDatei = Get-TestQBInhaltPfad $u.Daten $qid
        $sOrdner = [System.IO.Path]::GetDirectoryName($qDatei)
        $metaPfad = [System.IO.Path]::Combine($sOrdner, 'meta.json')
        $qBytes = [System.IO.File]::ReadAllBytes($qDatei)
        $metaText = [System.IO.File]::ReadAllText($metaPfad, [System.Text.Encoding]::UTF8)
        $kaputt = [byte[]]$qBytes.Clone()
        $kaputt[0] = [byte]([int]$kaputt[0] -bxor 0xFF)
        $laenger = [byte[]]::new($qBytes.Length + 1)
        [System.Array]::Copy($qBytes, $laenger, $qBytes.Length)
        $andererHash = ('ab' * 32)
        $faelleS = @(
            @{ Text = 'Sicherungsdatei wurde veraendert'; Inhalt = $kaputt },
            @{ Text = 'Sicherungsdatei wurde veraendert'; Inhalt = $laenger },
            @{ Text = 'gehoert zu einer anderen Datei'; Meta = { param($x) $x.Sha256 = $andererHash } },
            @{ Text = 'gehoert zu einer anderen Datei'; Meta = { param($x) $x.OriginalPfad = $berichtZiel } }
        )
        foreach ($fall in $faelleS) {
            if ($null -ne $fall['Inhalt']) { [System.IO.File]::WriteAllBytes($qDatei, [byte[]]$fall['Inhalt']) }
            if ($null -ne $fall['Meta']) { Set-TestQBJson -Pfad $metaPfad -Aendern $fall['Meta'] }
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' $fall.Text ('Kern-Sicherung manipuliert: ' + $fall.Text)
            Assert-WaechterFalsch ([System.IO.File]::Exists($p)) ('nichts wiederhergestellt: ' + $fall.Text)
            Assert-WaechterFalsch ([System.IO.File]::Exists($berichtZiel)) ('nichts am Pfad aus meta.json: ' + $fall.Text)
            [System.IO.File]::WriteAllBytes($qDatei, $qBytes)
            [System.IO.File]::WriteAllText($metaPfad, $metaText, [System.Text.UTF8Encoding]::new($false))
        }
        [System.IO.File]::Move($qDatei, ($qDatei + '.weg'))
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'Sicherungsdatei fehlt' 'inhalt.sicherung fehlt'
        [System.IO.File]::Move(($qDatei + '.weg'), $qDatei)
        [System.IO.Directory]::Move($sOrdner, ($sOrdner + '-weg'))
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'fehlt oder ist unlesbar' 'Sicherungsordner fehlt'
        [System.IO.Directory]::Move(($sOrdner + '-weg'), $sOrdner)
        Assert-WaechterFalsch ([System.IO.File]::Exists($p)) 'weiterhin nichts wiederhergestellt'
        Assert-WaechterGleich 0 (Get-TestQBDateiZahl -Ordner $o -Muster '.waechter-*') 'keine temporaere Datei nach Pruefsummenfehlern'

        & {
            function Test-WaechterSystemPfad { param([AllowNull()][string]$Pfad) return $true }
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'Adminrechte' 'Systemordner ohne Adminrechte'
        }

        $anderswo = Join-Path $o 'anderswo'
        [void][System.IO.Directory]::CreateDirectory($anderswo)
        $jz = Join-Path $o 'jz'
        New-TestQBJunction -Pfad $jz -Ziel $anderswo
        $zielUmweg = Join-Path $jz 'w.txt'
        Set-TestQBSicherung -Daten $u.Daten -Id $qid -Aendern { param($x) $x.Original.Pfad = $zielUmweg }
        Set-TestQBJson -Pfad $metaPfad -Aendern { param($x) $x.OriginalPfad = $zielUmweg }
        Set-TestQBJson -Pfad $eintragPfad -Aendern { param($x) $x.Original.Pfad = $berichtZiel }
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'Der Zielpfad fuehrt ueber eine Junction' 'Junction im Zielweg'
        Assert-WaechterGleich 0 ([System.IO.Directory]::GetFileSystemEntries($anderswo)).Length 'nichts hinter der Junction geschrieben'
        [System.IO.Directory]::Delete($jz, $false)
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'ok' 'Datei wiederhergestellt' 'Wiederherstellung in neu angelegten Ordner'
        Assert-WaechterGleichExakt $h (Get-TestQBDateiHash $zielUmweg) 'Inhalt exakt'
        Assert-WaechterFalsch ([System.IO.File]::Exists($berichtZiel)) 'Ziel aus der Uebersicht ignoriert'
        Assert-WaechterGleichExakt 'wiederhergestellt' ([string](Get-TestQBEintrag $u.Daten $qid).Status) 'Status'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'uebersprungen' 'bereits wiederhergestellt' 'zweite Wiederherstellung'
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'RegistryWert: Sollwert-Liste, nie loeschen, Teilmenge, Registry-Ziele (reine Textpruefung), Sollwert-Rundreise' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'soll'
        $k = $u.Kontext
        $rlo = $script:TestQBRlo; $zwsp = $script:TestQBZwsp
        $winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
        $zWin = Get-QuarantaeneRegZiel $winlogon
        Assert-WaechterWahr ($null -ne $zWin -and [bool]$zWin.BrauchtAdmin) 'HKLM-Ziel braucht Adminrechte'

        $sw = Get-QuarantaeneSollwert -Ziel $zWin -Name 'Shell' -Sollwert 'explorer.exe' -SollwertArt 'String'
        Assert-WaechterWahr ([bool]$sw.Erlaubt) 'Shell = explorer.exe erlaubt'
        Assert-WaechterGleichExakt 'Winlogon Shell' ([string]$sw.Regel) 'Regel'
        $win = ([Environment]::GetFolderPath('Windows')).TrimEnd('\')
        $fremdLw = 'D'; if ($win.StartsWith('D', [System.StringComparison]::OrdinalIgnoreCase)) { $fremdLw = 'E' }
        $nein = @(
            @('Userinit', ($fremdLw + $win.Substring(1) + '\system32\userinit.exe,'), 'String', 'nicht freigegeben'),
            @('Userinit', '%SystemRoot%\system32\userinit.exe,', 'String', 'nicht freigegeben'),
            @('Userinit', '%windir%\system32\userinit.exe,', 'ExpandString', 'nicht freigegeben'),
            @('Shell', 'evil.exe', 'String', 'nicht freigegeben'),
            @('Shell', ('explorer.exe' + $zwsp), 'String', 'nicht freigegeben'),
            @('Shell', '1', 'DWord', 'nicht erlaubt'),
            @(('Shell' + $zwsp), 'explorer.exe', 'String', 'kein Sollwert freigegeben'),
            @('Shell', 'explorer.exe', ('Str' + $rlo + 'ing'), 'Ungueltige Sollwert-Art'),
            @('Userinit', 'C:\Windows\system32\userinit.exe,C:\Test\boese.exe', 'String', 'nicht freigegeben'),
            @('Taskman', 'explorer.exe', 'String', 'kein Sollwert freigegeben')
        )
        foreach ($fall in $nein) {
            $x = Get-QuarantaeneSollwert -Ziel $zWin -Name ([string]$fall[0]) -Sollwert ([string]$fall[1]) -SollwertArt ([string]$fall[2])
            Assert-WaechterFalsch ([bool]$x.Erlaubt) ('nicht erlaubt: ' + (Get-QuarantaeneKurz $fall[0]) + ' = ' + (Get-QuarantaeneKurz $fall[1]))
            Assert-TestQBText ([string]$x.Grund) ([string]$fall[3]) ('Grund: ' + (Get-QuarantaeneKurz $fall[0]))
        }
        Assert-TestQBText ([string](Get-QuarantaeneSollwert -Ziel $zWin -Name 'Shell' -Sollwert $null -SollwertArt 'String').Grund) 'Sollwert fehlt' 'Sollwert fehlt'
        Assert-WaechterWahr ([bool](Get-QuarantaeneSollwert -Ziel $zWin -Name 'Userinit' -Sollwert ($win + '\system32\userinit.exe,') -SollwertArt 'String').Erlaubt) 'Userinit Standard'
        Assert-WaechterWahr ([bool](Get-QuarantaeneSollwert -Ziel $zWin -Name 'Userinit' -Sollwert ($win.ToUpperInvariant() + '\System32\userinit.exe') -SollwertArt 'String').Erlaubt) 'Userinit ohne Komma, andere Schreibweise'
        $zUac = Get-QuarantaeneRegZiel 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
        $swUac = Get-QuarantaeneSollwert -Ziel $zUac -Name 'EnableLUA' -Sollwert 1 -SollwertArt 'DWord'
        Assert-WaechterWahr ([bool]$swUac.Erlaubt -and [int]$swUac.Wert -eq 1) 'EnableLUA = 1'
        Assert-WaechterFalsch ([bool](Get-QuarantaeneSollwert -Ziel $zUac -Name 'EnableLUA' -Sollwert 0 -SollwertArt 'DWord').Erlaubt) 'EnableLUA = 0 nie'
        Assert-WaechterWahr ([bool](Get-QuarantaeneSollwert -Ziel (Get-QuarantaeneRegZiel 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows') -Name 'AppInit_DLLs' -Sollwert '' -SollwertArt 'String').Erlaubt) 'AppInit_DLLs leeren'

        $zLsa = Get-QuarantaeneRegZiel 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
        $daten = [pscustomobject]@{ Art = 'MultiString'; Daten = [string[]]@('kerberos', 'msv1_0', 'boese') }
        $swLsa = Get-QuarantaeneSollwert -Ziel $zLsa -Name 'Security Packages' -Sollwert @('kerberos', 'msv1_0') -SollwertArt 'MultiString'
        Assert-WaechterWahr ([bool]$swLsa.Erlaubt -and [bool]$swLsa.Teilmenge) 'LSA-Pakete: Regel Teilmenge'
        Assert-WaechterWahr ($null -eq (Get-QuarantaeneTeilmengeFehler -Soll $swLsa -Daten $daten)) 'nur der fremde Eintrag entfernt'
        $swNeu = Get-QuarantaeneSollwert -Ziel $zLsa -Name 'Security Packages' -Sollwert @('kerberos', 'msv1_0', 'neu') -SollwertArt 'MultiString'
        Assert-TestQBText (Get-QuarantaeneTeilmengeFehler -Soll $swNeu -Daten $daten) 'nur entfernt' 'nichts hinzufuegen'
        $swOhne = Get-QuarantaeneSollwert -Ziel $zLsa -Name 'Security Packages' -Sollwert @('kerberos') -SollwertArt 'MultiString'
        Assert-TestQBText (Get-QuarantaeneTeilmengeFehler -Soll $swOhne -Daten $daten) 'nie entfernt' 'msv1_0 bleibt'
        Assert-TestQBText (Get-QuarantaeneTeilmengeFehler -Soll $swLsa -Daten ([pscustomobject]@{ Art = 'DWord'; Daten = 1 })) 'keine Liste' 'aktueller Wert keine Liste'
        $datenNbsp = [pscustomobject]@{ Art = 'MultiString'; Daten = [string[]]@('kerberos', 'msv1_0', ('boese' + [char]0x00A0)) }
        $swBoese = Get-QuarantaeneSollwert -Ziel $zLsa -Name 'Security Packages' -Sollwert @('kerberos', 'msv1_0', 'boese') -SollwertArt 'MultiString'
        Assert-TestQBText (Get-QuarantaeneTeilmengeFehler -Soll $swBoese -Daten $datenNbsp) 'nur entfernt' 'U+00A0 am Ende wird nicht abgeschnitten'
        Assert-WaechterWahr ($null -eq (Get-QuarantaeneTeilmengeFehler -Soll $swLsa -Daten $datenNbsp)) 'den Eintrag mit U+00A0 entfernen ist erlaubt'
        $datenQuote = [pscustomobject]@{ Art = 'MultiString'; Daten = [string[]]@(' "kerberos" ', ("msv1_0`t"), 'boese') }
        Assert-WaechterWahr ($null -eq (Get-QuarantaeneTeilmengeFehler -Soll $swLsa -Daten $datenQuote)) 'ASCII-Leerraum und " am Rand zaehlen nicht'

        $zTest = Get-QuarantaeneRegZiel 'HKCU:\Software\WaechterTest\a\b'
        Assert-WaechterGleichExakt 'Testbereich' ([string](Get-QuarantaeneSollwert -Ziel $zTest -Name 'X' -Sollwert 'y' -SollwertArt 'String').Regel) 'Testbereich im Testmodus'
        Set-WaechterTestModus -Aus
        try { Assert-TestQBText ([string](Get-QuarantaeneSollwert -Ziel $zTest -Name 'X' -Sollwert 'y' -SollwertArt 'String').Grund) 'kein Sollwert freigegeben' 'ohne Testmodus kein Testbereich' }
        finally { Set-WaechterTestModus }

        $nie = @(
            @($winlogon, 'Shell', $true), @($winlogon, 'userinit', $true), @($winlogon, ('Shell' + $zwsp), $false), @($winlogon, 'Taskman', $false),
            @('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon', 'Shell', $false),
            @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Winlogon', 'Shell', $true),
            @('HKCU:\Environment', 'Path', $true), @('HKCU:\Environment', 'Foo', $false),
            @('HKU:\S-1-5-21-1-2-3-1001\Environment', 'Path', $true),
            @('HKLM:\SYSTEM\ControlSet001\Control\Session Manager\Environment', 'ComSpec', $true),
            @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders', 'Startup', $true)
        )
        foreach ($fall in $nie) {
            $z = Get-QuarantaeneRegZiel ([string]$fall[0])
            Assert-WaechterGleich ([bool]$fall[2]) (Get-QuarantaeneNieLoeschen -Ziel $z -Name ([string]$fall[1])) ('nie loeschen: ' + $fall[0] + ' / ' + (Get-QuarantaeneKurz $fall[1]))
        }

        $sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $zEigen = Get-QuarantaeneRegZiel ('HKU:\' + $sid + '\Software\X')
        Assert-WaechterGleichExakt 'HKCU' ([string]$zEigen.Hive) 'eigene SID -> HKCU'
        Assert-WaechterGleichExakt 'Software\X' ([string]$zEigen.Unterpfad) 'eigene SID: Unterpfad'
        Assert-WaechterFalsch ([bool]$zEigen.BrauchtAdmin) 'eigene SID ohne Adminrechte'
        $guid = '{01234567-89AB-CDEF-0123-456789ABCDEF}'
        $zKlassen = Get-QuarantaeneRegZiel ('HKEY_USERS\' + $sid + '_Classes\CLSID\' + $guid)
        Assert-WaechterGleichExakt 'HKCU' ([string]$zKlassen.Hive) 'SID_Classes -> HKCU'
        Assert-WaechterGleichExakt ('Software\Classes\CLSID\' + $guid) ([string]$zKlassen.Unterpfad) 'SID_Classes: Unterpfad'
        $zFremd = Get-QuarantaeneRegZiel 'HKU:\S-1-5-21-1-2-3-1001\Software\X'
        Assert-WaechterGleichExakt 'HKU' ([string]$zFremd.Hive) 'fremde SID bleibt HKU'
        Assert-WaechterWahr ([bool]$zFremd.BrauchtAdmin) 'fremde SID braucht Adminrechte'
        Assert-WaechterGleichExakt 'HKU' ([string](Get-QuarantaeneRegZiel ('HKU:\' + $sid + $rlo + '\Software\X')).Hive) 'SID mit U+202E wird nicht auf HKCU umgelenkt'
        Assert-WaechterGleichExakt 'HKEY_LOCAL_MACHINE\SOFTWARE\X' ([string](Get-QuarantaeneRegZiel 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\X').RegPfad) 'Registry::-Form'
        $keinZiel = @('', 'HKCU:\', 'HKCU:', 'HKCU:\Software\..\X', 'HKCU:\Software\.\X', 'HKCU:\Software\\X', ' HKCU:\Software\X', ('HKCU:\Software\X' + "`n"),
                      ('HKCU:\Soft' + [char]0 + 'ware'), 'HKXX:\Software\X', ('HK' + [char]0x00AD + 'CU:\Software\X'), 'C:\Windows', 'Software\X', ('HKU:\' + $sid))
        foreach ($bad in $keinZiel) { Assert-WaechterWahr ($null -eq (Get-QuarantaeneRegZiel $bad)) ('kein Registry-Ziel: ' + (ConvertTo-TestQBText $bad)) }
        $rund = @(
            @('HKCU:\Software\X', 'HKCU:\Software\X'), @('HKCU:\Software\X\', 'HKCU:\Software\X'),
            @('HKCU:\Software\Leer \', 'HKCU:\Software\Leer \'), @('HKEY_CURRENT_USER\Software\Leer \', 'HKCU:\Software\Leer \'),
            @(('HKCU:\Software\X' + [char]0x00A0), ('HKCU:\Software\X' + [char]0x00A0)), @('HKLM:\SOFTWARE\ \k', 'HKLM:\SOFTWARE\ \k'),
            @('HKU:\S-1-5-21-1-2-3-1001\Software\Leer \', 'HKU:\S-1-5-21-1-2-3-1001\Software\Leer \'),
            @(('HKU:\' + $sid + '\Software\Leer \'), 'HKCU:\Software\Leer \'), @('Registry::HKEY_LOCAL_MACHINE\SOFTWARE\X\', 'HKLM:\SOFTWARE\X')
        )
        foreach ($fall in $rund) {
            $z = Get-QuarantaeneRegZiel ([string]$fall[0])
            Assert-WaechterWahr ($null -ne $z) ('Registry-Ziel: ' + (ConvertTo-TestQBText $fall[0]))
            Assert-WaechterGleichExakt ([string]$fall[1]) ([string]$z.PsPfad) ('PsPfad: ' + (ConvertTo-TestQBText $fall[0]))
            $z2 = Get-QuarantaeneRegZiel ([string]$z.PsPfad)
            Assert-WaechterWahr ($null -ne $z2 -and [string]::Equals(([string]$z2.Hive + '|' + [string]$z2.Unterpfad), ([string]$z.Hive + '|' + [string]$z.Unterpfad), [System.StringComparison]::Ordinal)) ('Rundlauf PsPfad: ' + (ConvertTo-TestQBText $fall[0]))
        }
        Assert-WaechterWahr ($null -eq (Get-QuarantaeneRegZiel 'HKCU:\Software\Leer ')) 'Leerzeichen am Ende ohne Trenner bleibt nicht eindeutig'

        $zahlen = @(@('1', 32, '1'), @('0x10', 32, '16'), @('4294967295', 32, '4294967295'), @('-1', 32, '4294967295'), @('0xFFFFFFFF', 32, '4294967295'),
                    @('18446744073709551615', 64, '18446744073709551615'), @('-1', 64, '18446744073709551615'), @(' 7 ', 32, '7'), (@(("`t7" + "`r`n"), 32, '7')))
        foreach ($fall in $zahlen) {
            $zahl = Get-QuarantaeneZahl ([string]$fall[0]) ([int]$fall[1])
            Assert-WaechterWahr ($null -ne $zahl) ('Zahl gueltig: ' + $fall[0])
            Assert-WaechterGleichExakt ([string]$fall[2]) ([string]$zahl.Text) ('Zahl ' + $fall[0] + ' (' + $fall[1] + ' Bit)')
        }
        $keineZahl = @(@('4294967296', 32), @('-2147483649', 32), @('0x1FFFFFFFF', 32), @('1.5', 32), @('1e3', 32), @(('1' + [char]0x0661), 32), @('', 32), @('0x', 32),
                       @('18446744073709551616', 64), @(('7' + [char]0x00A0), 32), @(([char]0x3000 + '7'), 32))
        foreach ($fall in $keineZahl) { Assert-WaechterWahr ($null -eq (Get-QuarantaeneZahl ([string]$fall[0]) ([int]$fall[1]))) ('keine Zahl: ' + (ConvertTo-TestQBText ([string]$fall[0]))) }

        $fShell = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $winlogon -Name 'Shell') -Ort $winlogon -Name 'Shell' -Titel 'Winlogon Shell (Test)'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fShell -Kontext $k) $false 'nie geloescht' 'HKLM Shell ohne Sollwert'
        $fShellBoese = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $winlogon -Name 'Shell' -Sollwert 'boese.exe') -Ort $winlogon -Name 'Shell'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fShellBoese -Kontext $k) $false 'nicht freigegeben' 'HKLM Shell = boese.exe'
        $fShellGut = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $winlogon -Name 'Shell' -Sollwert 'explorer.exe') -Ort $winlogon -Name 'Shell'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fShellGut -Kontext $k) $false 'Adminrechte' 'HKLM Shell = explorer.exe ohne Adminrechte'

        $s = New-TestQBSchluessel -Name 'soll'
        Set-TestQBWert -Schluessel $s -Name 'Shell' -Wert 'boese.exe'
        $bildAlt = Get-TestQBWertBild $s 'Shell'
        $fSoll = New-TestQBRegWertFund -Schluessel $s -Name 'Shell' -Sollwert 'explorer.exe'
        $v = Get-WaechterVorschau -Fund $fSoll -Kontext $k
        Assert-TestQBVorschau $v $true 'auf den Windows-Standard setzen' 'Vorschau Sollwert'
        Assert-TestQBText ([string]$v.Text) 'Neuer Inhalt: explorer.exe  (Testbereich)' 'Vorschau neuer Inhalt'
        $r = Invoke-WaechterAktion -Fund $fSoll -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'auf den Windows-Standard gesetzt' 'Sollwert gesetzt'
        Assert-TestQBQid $r 'Sollwert'
        Assert-WaechterGleichExakt 'explorer.exe' (Get-TestQBWertText -Schluessel $s -Name 'Shell') 'Wert = Sollwert'
        $eSoll = Get-TestQBEintrag $u.Daten $r.QuarantaeneId
        Assert-WaechterGleichExakt 'Sollwert' ([string]$eSoll.Original.Vorgang) 'Vorgang im Eintrag'
        Assert-WaechterGleichExakt 'Testbereich' ([string]$eSoll.Original.SollwertRegel) 'Regel im Eintrag'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund (New-TestQBRegWertFund -Schluessel $s -Name 'Shell' -Sollwert 'explorer.exe') -Kontext $k) 'uebersprungen' 'bereits auf dem Windows-Standard' 'zweites Mal'
        Set-TestQBWert -Schluessel $s -Name 'Shell' -Wert ('explorer.exe' + $script:TestQBZwj)
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId) 'fehler' 'inzwischen veraendert - es wird nichts ueberschrieben' 'Sollwert inzwischen veraendert'
        Assert-WaechterGleichExakt ('explorer.exe' + $script:TestQBZwj) (Get-TestQBWertText -Schluessel $s -Name 'Shell') 'nichts ueberschrieben'
        Remove-TestQBWert -Schluessel $s -Name 'Shell'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId) 'fehler' 'fehlt inzwischen' 'Wert fehlt inzwischen'
        Assert-WaechterWahr ($null -eq (Get-TestQBWertBild $s 'Shell')) 'nichts angelegt'
        Set-TestQBWert -Schluessel $s -Name 'Shell' -Wert 'explorer.exe'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId) 'ok' 'wiederhergestellt' 'Sollwert zurueckgenommen'
        Assert-WaechterGleichExakt $bildAlt (Get-TestQBWertBild $s 'Shell') 'alter Wert exakt zurueck'
        Set-TestQBWert -Schluessel $s -Name 'Schalter' -Wert 0 -Art 'DWord'
        $bildSchalter = Get-TestQBWertBild $s 'Schalter'
        $rD = Invoke-WaechterAktion -Fund (New-TestQBRegWertFund -Schluessel $s -Name 'Schalter' -Sollwert 1 -SollwertArt 'DWord') -Kontext $k
        Assert-TestQBErgebnis $rD 'ok' 'auf den Windows-Standard gesetzt' 'DWord-Sollwert'
        Assert-WaechterGleichExakt ((ConvertTo-TestQBText 'Schalter') + '|DWord|Z:Int32:1') (Get-TestQBWertBild $s 'Schalter') 'DWord = 1'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $rD.QuarantaeneId) 'ok' 'wiederhergestellt' 'DWord zurueck'
        Assert-WaechterGleichExakt $bildSchalter (Get-TestQBWertBild $s 'Schalter') 'DWord exakt zurueck'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'RegistrySchluessel: erlaubte Bereiche, ganzer Baum exakt zurueck, manipulierte Sicherung' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'rschl'
        $k = $u.Kontext
        $rlo = $script:TestQBRlo
        $guid = '{01234567-89AB-CDEF-0123-456789ABCDEF}'

        $bereiche = @(
            @(('HKLM:\SOFTWARE\Classes\CLSID\' + $guid), 'COM-Klasse'),
            @(('HKLM:\SOFTWARE\Classes\CLSID\' + $guid + '\InprocServer32'), 'COM-Klasse'),
            @('HKLM:\SOFTWARE\Classes\CLSID', $null),
            @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\waechtertest.exe', 'Image File Execution Options'),
            @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options', $null),
            @('HKLM:\SYSTEM\CurrentControlSet\Control\Print\Monitors\Waechter Testmonitor', 'Druckmonitor'),
            @('HKLM:\SYSTEM\CurrentControlSet\Control\Print\Monitors\Local Port', $null),
            @(('HKCU:\Software\Microsoft\Active Setup\Installed Components\' + $guid), 'Active Setup'),
            @(('HKCU:\Software\Classes\CLSID\' + $guid), 'Benutzer-Klassen'),
            @('HKCU:\Software\Classes\CLSID', $null),
            @(('HKCU:\Software\Classes\CL' + $rlo + 'SID'), 'Benutzer-Klassen'),
            @('HKCU:\Software\Classes\Local Settings\Test', $null),
            @('HKCU:\Software\Classes\WOW6432Node\CLSID', $null),
            @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', $null),
            @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', $null),
            @('HKCU:\Software\WaechterTest\nur-eine-ebene', $null),
            @('HKCU:\Software\WaechterTest\a\b', 'Testbereich')
        )
        foreach ($fall in $bereiche) {
            $b = Get-QuarantaeneSchluesselBereich (Get-QuarantaeneRegZiel ([string]$fall[0]))
            if ($null -eq $fall[1]) { Assert-WaechterWahr ($null -eq $b) ('kein erlaubter Bereich: ' + (Get-QuarantaeneKurz $fall[0])) }
            else { Assert-TestQBText ([string]$b) ([string]$fall[1]) ('Bereich: ' + (Get-QuarantaeneKurz $fall[0])) }
        }
        Set-WaechterTestModus -Aus
        try { Assert-WaechterWahr ($null -eq (Get-QuarantaeneSchluesselBereich (Get-QuarantaeneRegZiel 'HKCU:\Software\WaechterTest\a\b'))) 'Testbereich nur im Testmodus' }
        finally { Set-WaechterTestModus }
        foreach ($echt in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run')) {
            $fEcht = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $echt) -Ort $echt
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fEcht -Kontext $k) $false 'ausserhalb erlaubter Bereiche' ('Vorschau ' + $echt)
        }
        $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\waechtertest-gibt-es-nicht.exe'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund (New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $ifeo) -Ort $ifeo) -Kontext $k) $false 'Adminrechte' 'HKLM-Bereich ohne Adminrechte'

        $s = New-TestQBSchluessel -Name 'baum'
        Set-TestQBWert -Schluessel $s -Name '' -Wert 'Standard'
        Set-TestQBWert -Schluessel $s -Name 'Zahl' -Wert 42 -Art 'DWord'
        Set-TestQBWert -Schluessel ($s + '\unter') -Name 'A' -Wert 'a'
        Set-TestQBWert -Schluessel ($s + '\unter\tief') -Name 'Liste' -Wert ([string[]]@('x', '', 'y')) -Art 'MultiString'
        Set-TestQBWert -Schluessel ($s + '\unter\tief') -Name 'Roh' -Wert ([byte[]]@(0, 1, 255)) -Art 'Binary'
        Set-TestQBWert -Schluessel ($s + '\R' + $rlo + 'LO') -Name ('Name' + $rlo) -Wert 'versteckt'
        New-TestQBUnterschluessel -Schluessel ($s + '\leer')
        $bild = Get-TestQBBaumBild $s
        $f = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $s) -Ort $s -Daten @{ SchluesselHash = (Get-TestQBSchluesselHash $s) } -Titel 'Registry-Schluessel (Test)'
        $v = Get-WaechterVorschau -Fund $f -Kontext $k
        Assert-TestQBVorschau $v $true 'Umfang: 5 Schluessel, 6 Werte' 'Vorschau Schluessel'
        Assert-TestQBText ([string]$v.Text) 'Bereich: Testbereich (HKCU\Software\WaechterTest)' 'Vorschau Bereich'
        Assert-TestQBText ([string]$v.Text) 'Adminrechte: nicht noetig' 'Vorschau ohne Adminrechte'
        Set-TestQBWert -Schluessel ($s + '\unter') -Name 'A' -Wert ('a' + $script:TestQBZwj)
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'uebersprungen' 'seit dem Scan veraendert' 'Baum veraendert (unsichtbares Zeichen tief unten)'
        Assert-WaechterWahr (Test-TestQBSchluesselDa $s) 'Schluessel unberuehrt'
        Set-TestQBWert -Schluessel ($s + '\unter') -Name 'A' -Wert 'a'
        Assert-WaechterGleichExakt $bild (Get-TestQBBaumBild $s) 'Baum wieder wie beim Scan'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Nachricht 'kein q-Ordner bei uebersprungen'
        $r = Invoke-WaechterAktion -Fund $f -Kontext $k
        Assert-TestQBErgebnis $r 'ok' '(5 Schluessel, 6 Werte gesichert' 'Schluessel entfernt'
        Assert-TestQBQid $r 'Schluessel'
        Assert-WaechterFalsch (Test-TestQBSchluesselDa $s) 'Schluessel entfernt'
        $qid = [string]$r.QuarantaeneId
        foreach ($datei in @('original.quarantaene', 'schluessel.reg.quarantaene', 'eintrag.json')) { Assert-WaechterWahr ([System.IO.File]::Exists((Get-TestQBEintragPfad $u.Daten $qid $datei))) ('Ablage ' + $datei) }
        foreach ($datei in @('schluessel.json', 'schluessel.reg.txt')) { Assert-WaechterFalsch ([System.IO.File]::Exists((Get-TestQBEintragPfad $u.Daten $qid $datei))) ('keine Klartext-Ablage ' + $datei) }
        Assert-TestQBText (Get-TestQBKopieText (Get-TestQBEintragPfad $u.Daten $qid 'schluessel.reg.quarantaene')) 'NICHT importieren' 'verschleierte Kopie mit Hinweis'
        $e = Get-TestQBEintrag $u.Daten $qid
        Assert-WaechterGleichExakt 'RegistrySchluessel' ([string]$e.AktionTyp) 'AktionTyp'
        Assert-TestQBText ([string]$e.Original.Bereich) 'Testbereich' 'Bereich im Eintrag'
        Assert-WaechterGleichExakt '5 Schluessel, 6 Werte' ([string]$e.Anzeige) 'Anzeige in eintrag.json'
        $sBaum = Get-TestQBSicherung $u.Daten $qid
        Assert-WaechterGleichExakt 'Waechter-Registry-Baum' ([string]$sBaum.Original.Sicherung.Format) 'Sicherung: Format des Baums'
        Assert-WaechterGleich 5 @($sBaum.Original.Sicherung.Baum).Count 'Sicherung: 5 Schluessel'

        $sicherungPfad = Get-TestQBEintragPfad $u.Daten $qid 'original.quarantaene'
        $sicherungBytes = [System.IO.File]::ReadAllBytes($sicherungPfad)
        $eintragPfad = Get-TestQBEintragPfad $u.Daten $qid
        $eintragText = [System.IO.File]::ReadAllText($eintragPfad, [System.Text.Encoding]::UTF8)
        $andererSchluessel = $s + '-anders'
        $faelle = @(
            @{ Text = 'Pruefsumme passt nicht'; Sicherung = { param($x) $x.Original.Sicherung.Baum[0].Werte[1].DatenBase64 = [Convert]::ToBase64String([System.BitConverter]::GetBytes([int]43)) } },
            @{ Text = 'ist ungueltig (Pfade)'; Sicherung = { param($x) $x.Original.Sicherung.Baum[1].Pfad = '..\fremd' } },
            @{ Text = 'Registry-Schluessels ist ungueltig.'; Sicherung = { param($x) $x.Original.Sicherung.Format = ('Waechter-Registry-Baum' + [char]0x202E) } },
            @{ Text = 'Pruefsumme passt nicht'; Sicherung = { param($x) $x.Original.Fingerabdruck = ('0' * 64) } },
            @{ Text = 'Ungueltiger Registry-Pfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Schluessel = 'HKCU:\Software\..\x' } },
            @{ Text = 'Ungueltiger Registry-Pfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Schluessel = $andererSchluessel } },
            @{ Text = 'original.quarantaene ist beschaedigt (Pruefsumme passt nicht)'; Sicherung = { param($x) $x.Original.Schluessel = $andererSchluessel }; PruefsummeLassen = $true },
            @{ Text = 'gehoert zu einem anderen Quarantaene-Eintrag'; Eintrag = { param($x) $x.AktionTyp = 'RegistryWert' } }
        )
        foreach ($fall in $faelle) {
            if ($null -ne $fall['Sicherung']) { Set-TestQBSicherung -Daten $u.Daten -Id $qid -Aendern $fall['Sicherung'] -PruefsummeLassen:([bool]$fall['PruefsummeLassen']) }
            if ($null -ne $fall['Eintrag']) { Set-TestQBJson -Pfad $eintragPfad -Aendern $fall['Eintrag'] }
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' $fall.Text ('manipuliert: ' + $fall.Text)
            Assert-WaechterFalsch (Test-TestQBSchluesselDa $s) ('nichts angelegt: ' + $fall.Text)
            Assert-WaechterFalsch (Test-TestQBSchluesselDa $andererSchluessel) ('nichts woanders angelegt: ' + $fall.Text)
            [System.IO.File]::WriteAllBytes($sicherungPfad, $sicherungBytes)
            [System.IO.File]::WriteAllText($eintragPfad, $eintragText, [System.Text.UTF8Encoding]::new($false))
        }
        [System.IO.File]::Move($sicherungPfad, ($sicherungPfad + '.weg'))
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'original.quarantaene fehlt' 'Sicherung fehlt'
        [System.IO.File]::Move(($sicherungPfad + '.weg'), $sicherungPfad)
        New-TestQBUnterschluessel -Schluessel $s
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'fehler' 'existiert inzwischen wieder' 'Schluessel existiert wieder'
        Assert-WaechterGleichExakt ('K:' + "`n") (Get-TestQBBaumBild $s) 'vorhandener (leerer) Schluessel unveraendert'
        Remove-TestQBSchluessel $s
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'ok' 'wiederhergestellt (5 Schluessel)' 'Schluessel wiederhergestellt'
        Assert-WaechterGleichExakt $bild (Get-TestQBBaumBild $s) 'Baum exakt zurueck (Namen, Typen, Daten, leere Schluessel, unsichtbare Zeichen)'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'uebersprungen' 'bereits wiederhergestellt' 'zweites Mal'
        $f2 = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $s) -Ort $s
        Set-WaechterTestModus -Aus
        try { Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f2 -Kontext $k) 'fehler' 'ausserhalb erlaubter Bereiche' 'ohne Testmodus' }
        finally { Set-WaechterTestModus }
        Assert-WaechterGleichExakt $bild (Get-TestQBBaumBild $s) 'Schluessel unberuehrt (ohne Testmodus)'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s; Remove-TestQBSchluessel ($s + '-anders') }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Dienst und geplante Aufgabe: nur deaktivieren, Kerndienste nie, Adminrechte (nur Attrappen)' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'dienst'
        $k = $u.Kontext
        $zwsp = $script:TestQBZwsp; $rlo = $script:TestQBRlo

        New-TestQBDienstAttrappe
        $script:TestQBDienste['WaechterTestDienst'] = @{ Anzeigename = 'Waechter Testdienst'; StartTyp = 2; Verzoegert = $true; Zustand = 'Running'
                                                        ImagePath = 'C:\Test\harmlos.exe -dienst'; ServiceDll = ''; Klemmt = $false; StoppFehler = $false }
        $fD = New-TestQBDienstFund -Name 'WaechterTestDienst' -Text 'C:\Test\harmlos.exe -dienst'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fD -Kontext $k) $false 'Adminrechte' 'Vorschau Dienst ohne Adminrechte'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fD -Kontext $k) 'fehler' 'Adminrechte' 'Dienst ohne Adminrechte'
        Assert-WaechterGleich 0 $script:TestQBAufrufe.Count 'ohne Adminrechte kein Adapter-Aufruf'
        Invoke-QuarantaeneFeldSetzen -Objekt $k -Name 'IstAdmin' -Wert $true
        $v = Get-WaechterVorschau -Fund $fD -Kontext $k
        Assert-TestQBVorschau $v $true 'Dienst deaktivieren und anhalten (nicht loeschen)' 'Vorschau Dienst'
        foreach ($teil in @('Waechter Testdienst', 'C:\Test\harmlos.exe -dienst', 'Automatisch (verzoegert)', 'Adminrechte: noetig (vorhanden)')) { Assert-TestQBText ([string]$v.Text) $teil 'Vorschau Dienst' }
        $r = Invoke-WaechterAktion -Fund $fD -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'deaktiviert (vorher: Automatisch (verzoegert))' 'Dienst deaktiviert'
        Assert-TestQBText ([string]$r.Text) 'wurde angehalten' 'Dienst angehalten'
        Assert-TestQBQid $r 'Dienst'
        Assert-WaechterGleich 4 ([int]$script:TestQBDienste['WaechterTestDienst'].StartTyp) 'Starttyp deaktiviert'
        Assert-WaechterGleichExakt 'Stopped' ([string]$script:TestQBDienste['WaechterTestDienst'].Zustand) 'Dienst angehalten'
        $kopieDienst = Get-TestQBEintragPfad $u.Daten $r.QuarantaeneId 'dienst.reg.quarantaene'
        Assert-WaechterWahr ([System.IO.File]::Exists($kopieDienst)) 'dienst.reg.quarantaene (verschleierte Kopie)'
        Assert-TestQBText (Get-TestQBKopieText $kopieDienst) 'Services\WaechterTestDienst]' 'Kopie des Dienst-Schluessels'
        Assert-WaechterFalsch ([System.IO.File]::Exists((Get-TestQBEintragPfad $u.Daten $r.QuarantaeneId 'dienst.reg.txt'))) 'keine Klartext-Kopie dienst.reg.txt mehr'
        Assert-WaechterGleichExakt 'C:\Test\harmlos.exe -dienst' ([string](Get-TestQBSicherung $u.Daten $r.QuarantaeneId).Original.ImagePath) 'Programm exakt in der Sicherung'
        Assert-WaechterEnthaelt $script:TestQBAufrufe 'RegKopie WaechterTestDienst' 'Registry-Kopie ueber den Adapter'
        Assert-WaechterEnthaelt $script:TestQBAufrufe 'Deaktivieren WaechterTestDienst' 'Deaktivieren ueber den Adapter'
        $e = Get-TestQBEintrag $u.Daten $r.QuarantaeneId
        Assert-WaechterGleich 2 ([int]$e.Original.StartTyp) 'alter Starttyp im Eintrag'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fD -Kontext $k) 'uebersprungen' 'bereits deaktiviert' 'zweites Mal'
        $script:TestQBAufrufe.Clear()
        $rw = Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId
        Assert-TestQBErgebnis $rw 'ok' 'Starttyp Automatisch (verzoegert)' 'Dienst wiederhergestellt'
        Assert-TestQBText ([string]$rw.Text) 'nicht automatisch gestartet' 'Dienst wird nicht gestartet'
        Assert-WaechterEnthaelt $script:TestQBAufrufe 'StartTypSetzen WaechterTestDienst 2 True' 'StartTypSetzen'
        Assert-WaechterGleich 2 ([int]$script:TestQBDienste['WaechterTestDienst'].StartTyp) 'Starttyp zurueck'
        Assert-WaechterGleichExakt 'Stopped' ([string]$script:TestQBDienste['WaechterTestDienst'].Zustand) 'Dienst nicht gestartet'
        $script:TestQBDienste['Dienst2'] = @{ Anzeigename = 'Zwei'; StartTyp = 3; Verzoegert = $false; Zustand = 'Running'; ImagePath = 'C:\Test\zwei.exe'; ServiceDll = ''; Klemmt = $false; StoppFehler = $true }
        $r2 = Invoke-WaechterAktion -Fund (New-TestQBDienstFund -Name 'Dienst2' -Text 'C:\Test\zwei.exe') -Kontext $k
        Assert-TestQBErgebnis $r2 'ok' 'konnte nicht angehalten werden' 'Anhalten gescheitert'
        Assert-WaechterGleich 4 ([int]$script:TestQBDienste['Dienst2'].StartTyp) 'Dienst2 deaktiviert'
        $script:TestQBDienste['Dienst3'] = @{ Anzeigename = 'Drei'; StartTyp = 3; Verzoegert = $false; Zustand = 'Stopped'; ImagePath = 'C:\Test\drei.exe'; ServiceDll = ''; Klemmt = $true; StoppFehler = $false }
        $vorher = (Get-TestQBEintraege -Daten $u.Daten).Length
        $r3 = Invoke-WaechterAktion -Fund (New-TestQBDienstFund -Name 'Dienst3' -Text 'C:\Test\drei.exe') -Kontext $k
        Assert-TestQBErgebnis $r3 'fehler' 'konnte nicht deaktiviert werden' 'Deaktivieren klemmt'
        Assert-WaechterWahr ($null -eq $r3.QuarantaeneId) 'kein Eintrag ohne Aenderung'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet $vorher -Nachricht 'kein neuer q-Ordner (klemmt)'
        $script:TestQBDienste['Dienst4'] = @{ Anzeigename = 'Vier'; StartTyp = 3; Verzoegert = $false; Zustand = 'Stopped'; ImagePath = 'C:\Test\vier.exe'; ServiceDll = ''; Klemmt = $false; StoppFehler = $false }
        $f4 = New-TestQBDienstFund -Name 'Dienst4' -Text 'C:\Test\vier.exe'
        $script:TestQBDienste['Dienst4'].ImagePath = 'C:\Test\vier.exe' + $zwsp
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f4 -Kontext $k) 'uebersprungen' 'anderes Programm' 'Programm veraendert'
        Assert-WaechterGleich 3 ([int]$script:TestQBDienste['Dienst4'].StartTyp) 'Dienst4 unberuehrt'
        $script:TestQBDienste['Dienst5'] = @{ Anzeigename = 'Fuenf'; StartTyp = 3; Verzoegert = $false; Zustand = 'Stopped'; ImagePath = 'C:\Test\fuenf.exe'; ServiceDll = ''; Klemmt = $false; StoppFehler = $false }
        $r5 = Invoke-WaechterAktion -Fund (New-TestQBDienstFund -Name 'Dienst5' -Text 'C:\Test\fuenf.exe') -Kontext $k
        Assert-TestQBErgebnis $r5 'ok' 'deaktiviert' 'Dienst5 deaktiviert'
        Assert-TestQBText ([string]$r5.Text) 'war nicht gestartet' 'Dienst5 lief nicht'
        $script:TestQBDienste['Dienst5'].StartTyp = 2
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r5.QuarantaeneId) 'fehler' 'Starttyp wurde inzwischen geaendert' 'Starttyp geaendert'
        Assert-WaechterGleich 2 ([int]$script:TestQBDienste['Dienst5'].StartTyp) 'Starttyp nicht ueberschrieben'
        $script:TestQBDienste['Dienst5'].StartTyp = 4
        $script:TestQBDienste['Dienst5'].ImagePath = 'C:\Test\anders.exe'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r5.QuarantaeneId) 'fehler' 'anderes Programm' 'Programm geaendert'
        Assert-WaechterGleich 4 ([int]$script:TestQBDienste['Dienst5'].StartTyp) 'veraenderter Dienst bleibt deaktiviert'
        [Environment]::SetEnvironmentVariable('WAECHTERQBTEST', '%SystemRoot%', 'Process')
        try {
            $script:TestQBDienste['Dienst6'] = @{ Anzeigename = 'Sechs'; StartTyp = 3; Verzoegert = $false; Zustand = 'Stopped'; ImagePath = '%WAECHTERQBTEST%\Test\sechs.exe'; ServiceDll = ''; Klemmt = $false; StoppFehler = $false }
            $doppelt = [Environment]::GetEnvironmentVariable('SystemRoot') + '\Test\sechs.exe'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund (New-TestQBDienstFund -Name 'Dienst6' -Text $doppelt) -Kontext $k) 'uebersprungen' 'anderes Programm' 'zweite Ersetzung zaehlt nicht'
            Assert-WaechterGleich 3 ([int]$script:TestQBDienste['Dienst6'].StartTyp) 'Dienst6 unberuehrt'
            $r6 = Invoke-WaechterAktion -Fund (New-TestQBDienstFund -Name 'Dienst6' -Text '%SystemRoot%\Test\sechs.exe') -Kontext $k
            Assert-TestQBErgebnis $r6 'ok' 'deaktiviert' 'genau eine Ersetzung'
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r6.QuarantaeneId) 'ok' 'wiederhergestellt' 'Dienst6 zurueck'
            Assert-WaechterGleich 3 ([int]$script:TestQBDienste['Dienst6'].StartTyp) 'Dienst6 Starttyp zurueck'
        } finally { [Environment]::SetEnvironmentVariable('WAECHTERQBTEST', $null, 'Process') }
        $script:TestQBDienste['Dienst7'] = @{ Anzeigename = 'Sieben'; StartTyp = 3; Verzoegert = $false; Zustand = 'Stopped'; ImagePath = ('C:\Test\sieben.exe' + [char]0x00A0); ServiceDll = ''; Klemmt = $false; StoppFehler = $false }
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund (New-TestQBDienstFund -Name 'Dienst7' -Text 'C:\Test\sieben.exe') -Kontext $k) 'uebersprungen' 'anderes Programm' 'U+00A0 am Programmende'
        Assert-WaechterGleich 3 ([int]$script:TestQBDienste['Dienst7'].StartTyp) 'Dienst7 unberuehrt'
        $script:TestQBDienste['Dienst8'] = @{ Anzeigename = 'Acht'; StartTyp = 3; Verzoegert = $false; Zustand = 'Stopped'; ImagePath = '"C:\Test\ACHT.exe"  -x'; ServiceDll = ''; Klemmt = $false; StoppFehler = $false }
        $r8 = Invoke-WaechterAktion -Fund (New-TestQBDienstFund -Name 'Dienst8' -Text 'C:\Test\acht.exe -x') -Kontext $k
        Assert-TestQBErgebnis $r8 'ok' 'deaktiviert' 'nur Anfuehrungszeichen/Leerzeichen/Gross-Klein anders'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r8.QuarantaeneId) 'ok' 'wiederhergestellt' 'Dienst8 zurueck'
        $script:TestQBAufrufe.Clear()
        foreach ($fall in @(@('WinDefend', 'Kerndienst'), @('windefend', 'Kerndienst'), @('RpcSs', 'Kerndienst'), @(('Win' + $zwsp + 'Defend'), 'unsichtbare Zeichen'),
                            @(('Win' + $rlo + 'Defend'), 'unsichtbare Zeichen'), @('a\b', 'Ungueltiger Dienstname'))) {
            $fK = New-TestQBDienstFund -Name ([string]$fall[0]) -Text 'C:\Test\harmlos.exe'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fK -Kontext $k) 'fehler' ([string]$fall[1]) ('Dienst ' + (ConvertTo-TestQBText ([string]$fall[0])))
        }
        Assert-WaechterGleich 0 $script:TestQBAufrufe.Count 'Kerndienste/verdaechtige Namen: kein Adapter-Aufruf'

        Invoke-QuarantaeneFeldSetzen -Objekt $k -Name 'IstAdmin' -Wert $false
        New-TestQBAufgabenAttrappe
        $xml = '<?xml version="1.0" encoding="UTF-16"?><Task><Actions><Exec><Command>C:\Test\harmlos.exe</Command><Arguments>-test</Arguments></Exec></Actions></Task>'
        $aktionen = @([pscustomobject]@{ Art = 'Exec'; Execute = 'C:\Test\harmlos.exe'; Arguments = '-test' })
        $script:TestQBAufgabeAktionen = $aktionen
        $script:TestQBAufgaben['\WaechterTest\Aufgabe1'] = @{ Aktiv = $true; Xml = $xml; Aktionen = $aktionen; Benutzer = $env:USERNAME; Klemmt = $false }
        $fA = New-TestQBAufgabeFund -Pfad '\WaechterTest\' -Name 'Aufgabe1' -Text 'C:\Test\harmlos.exe -test'
        $v = Get-WaechterVorschau -Fund $fA -Kontext $k
        Assert-TestQBVorschau $v $true 'Geplante Aufgabe deaktivieren (nicht loeschen)' 'Vorschau Aufgabe'
        Assert-TestQBText ([string]$v.Text) 'Adminrechte: nicht noetig' 'eigene Aufgabe ohne Adminrechte'
        $rA = Invoke-WaechterAktion -Fund $fA -Kontext $k
        Assert-TestQBErgebnis $rA 'ok' 'Geplante Aufgabe deaktiviert (nicht geloescht)' 'Aufgabe deaktiviert'
        Assert-TestQBQid $rA 'Aufgabe'
        Assert-WaechterFalsch ([bool]$script:TestQBAufgaben['\WaechterTest\Aufgabe1'].Aktiv) 'Aufgabe inaktiv'
        $sA = Get-TestQBSicherung $u.Daten $rA.QuarantaeneId
        Assert-WaechterGleichExakt $xml ([System.Text.Encoding]::Unicode.GetString([System.Convert]::FromBase64String([string]$sA.Original.XmlBase64))) 'Aufgabendefinition exakt gesichert'
        Assert-WaechterFalsch ([System.IO.File]::Exists((Get-TestQBEintragPfad $u.Daten $rA.QuarantaeneId 'aufgabe.xml'))) 'keine Klartext-Ablage aufgabe.xml mehr'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fA -Kontext $k) 'uebersprungen' 'bereits deaktiviert' 'zweites Mal'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $rA.QuarantaeneId) 'ok' 'wieder aktiviert' 'Aufgabe wieder aktiviert'
        Assert-WaechterWahr ([bool]$script:TestQBAufgaben['\WaechterTest\Aufgabe1'].Aktiv) 'Aufgabe aktiv'
        $rA2 = Invoke-WaechterAktion -Fund $fA -Kontext $k
        Assert-TestQBErgebnis $rA2 'ok' 'deaktiviert' 'Aufgabe erneut deaktiviert'
        [void]$script:TestQBAufgaben.Remove('\WaechterTest\Aufgabe1')
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $rA2.QuarantaeneId) 'ok' 'aus der Sicherung neu angelegt' 'Aufgabe neu angelegt'
        Assert-WaechterEnthaelt $script:TestQBAufrufe 'Registrieren \WaechterTest\Aufgabe1' 'Registrieren ueber den Adapter'
        Assert-WaechterGleichExakt $xml ([string]$script:TestQBAufgaben['\WaechterTest\Aufgabe1'].Xml) 'Definition aus der Sicherung'
        $rA3 = Invoke-WaechterAktion -Fund $fA -Kontext $k
        Assert-TestQBErgebnis $rA3 'ok' 'deaktiviert' 'Aufgabe ein drittes Mal deaktiviert'
        $script:TestQBAufgaben['\WaechterTest\Aufgabe1'].Aktionen = @([pscustomobject]@{ Art = 'Exec'; Execute = 'C:\Test\anders.exe'; Arguments = '-test' })
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $rA3.QuarantaeneId) 'fehler' 'andere Aktionen' 'Aufgabe inzwischen veraendert'
        Assert-WaechterFalsch ([bool]$script:TestQBAufgaben['\WaechterTest\Aufgabe1'].Aktiv) 'veraenderte Aufgabe bleibt deaktiviert'
        [void]$script:TestQBAufgaben.Remove('\WaechterTest\Aufgabe1')
        $idA3 = [string]$rA3.QuarantaeneId
        $sicherungA3 = Get-TestQBEintragPfad $u.Daten $idA3 'original.quarantaene'
        $eintragA3 = Get-TestQBEintragPfad $u.Daten $idA3
        $sicherungA3Bytes = [System.IO.File]::ReadAllBytes($sicherungA3)
        $eintragA3Text = [System.IO.File]::ReadAllText($eintragA3, [System.Text.Encoding]::UTF8)
        $xmlAnders = [System.Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($xml.Replace('harmlos', 'anders')))
        foreach ($fallA in @(@($xmlAnders, 'Aufgabendefinition ist beschaedigt (Pruefsumme passt nicht)'), @('', 'enthaelt keine Aufgabendefinition'), @('%%%', 'Aufgabendefinition ist beschaedigt ('))) {
            $xmlNeu = [string]$fallA[0]
            Set-TestQBSicherung -Daten $u.Daten -Id $idA3 -Aendern { param($x) $x.Original.XmlBase64 = $xmlNeu }
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $idA3) 'fehler' ([string]$fallA[1]) ('Aufgabendefinition manipuliert: ' + [string]$fallA[1])
            Assert-WaechterFalsch ($script:TestQBAufgaben.ContainsKey('\WaechterTest\Aufgabe1')) ('nichts registriert: ' + [string]$fallA[1])
            [System.IO.File]::WriteAllBytes($sicherungA3, $sicherungA3Bytes)
            [System.IO.File]::WriteAllText($eintragA3, $eintragA3Text, [System.Text.UTF8Encoding]::new($false))
        }
        $script:TestQBAufgaben['\Microsoft\Windows\WaechterTest\Fremd'] = @{ Aktiv = $true; Xml = $xml; Aktionen = $aktionen; Benutzer = $env:USERNAME; Klemmt = $false }
        $script:TestQBAufgaben['\WaechterTest\System'] = @{ Aktiv = $true; Xml = $xml; Aktionen = $aktionen; Benutzer = 'SYSTEM'; Klemmt = $false }
        $fFremd = New-TestQBAufgabeFund -Pfad '\Microsoft\Windows\WaechterTest\' -Name 'Fremd' -Text 'C:\Test\harmlos.exe -test'
        $fSystem = New-TestQBAufgabeFund -Pfad '\WaechterTest\' -Name 'System' -Text 'C:\Test\harmlos.exe -test'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fFremd -Kontext $k) 'fehler' 'Adminrechte' '\Microsoft\-Aufgabe ohne Adminrechte'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fSystem -Kontext $k) 'fehler' 'Adminrechte' 'SYSTEM-Aufgabe ohne Adminrechte'
        Assert-WaechterWahr ([bool]$script:TestQBAufgaben['\Microsoft\Windows\WaechterTest\Fremd'].Aktiv -and [bool]$script:TestQBAufgaben['\WaechterTest\System'].Aktiv) 'fremde Aufgaben unberuehrt'
        Invoke-QuarantaeneFeldSetzen -Objekt $k -Name 'IstAdmin' -Wert $true
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fFremd -Kontext $k) $true 'Adminrechte: noetig (vorhanden)' 'fremde Aufgabe mit Adminrechten'
        Invoke-QuarantaeneFeldSetzen -Objekt $k -Name 'IstAdmin' -Wert $false
        $script:TestQBAufgaben['\WaechterTest\Klemmt'] = @{ Aktiv = $true; Xml = $xml; Aktionen = $aktionen; Benutzer = $env:USERNAME; Klemmt = $true }
        $vorher = (Get-TestQBEintraege -Daten $u.Daten).Length
        $rK = Invoke-WaechterAktion -Fund (New-TestQBAufgabeFund -Pfad '\WaechterTest\' -Name 'Klemmt' -Text 'C:\Test\harmlos.exe -test') -Kontext $k
        Assert-TestQBErgebnis $rK 'fehler' 'konnte nicht deaktiviert werden' 'Aufgabe klemmt'
        Assert-WaechterWahr ($null -eq $rK.QuarantaeneId) 'kein Eintrag ohne Aenderung (Aufgabe)'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet $vorher -Nachricht 'kein neuer q-Ordner (Aufgabe klemmt)'
        $script:TestQBAufrufe.Clear()
        foreach ($fall in @(@('\WaechterTest\', 'a\b'), @('\WaechterTest\..\', 'x'), @('\Waechter\\Test\', 'x'), @('\WaechterTest\', ('x' + [char]7)), @('\Waechter*\', 'x'))) {
            $fU = New-TestQBAufgabeFund -Pfad ([string]$fall[0]) -Name ([string]$fall[1]) -Text 'C:\Test\harmlos.exe -test'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fU -Kontext $k) 'fehler' 'Ungueltige Aufgabe' ('Aufgabe ' + (ConvertTo-TestQBText ([string]$fall[0] + [string]$fall[1])))
        }
        Assert-WaechterGleich 0 $script:TestQBAufrufe.Count 'ungueltige Aufgaben: kein Adapter-Aufruf'
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'DateiBereinigen: Ausfuehrung durch das Modul Projekte (Attrappe), Sicherung, Wiederherstellung, Rueckmeldung ordinal' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'bereinigen'
        $k = $u.Kontext
        $script:QuarantaeneProjektVorschauFunktion = 'Get-TestQBBereinigungVorschau'
        $script:QuarantaeneProjektBereinigungFunktion = 'Invoke-TestQBBereinigung'
        $projekt = Join-Path $u.Ordner 'projekt'
        [void][System.IO.Directory]::CreateDirectory($projekt)
        $p = Join-Path $projekt 'config.txt'
        [System.IO.File]::WriteAllLines($p, [string[]]@('zeile1', 'BOESE', 'zeile3'))
        $hVorher = Get-TestQBDateiHash $p
        $fB = New-TestQBBereinigungFund -Pfad $p
        $v = Get-WaechterVorschau -Fund $fB -Kontext $k
        Assert-TestQBVorschau $v $true 'Zeile 2 wird entfernt (Attrappe)' 'Vorschau Bereinigung'
        Assert-TestQBText ([string]$v.Text) 'Originaldatei wird vorher gesichert' 'Vorschau Sicherung'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Nachricht 'Vorschau aendert nichts'
        $r = Invoke-WaechterAktion -Fund $fB -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'Zeile 2 entfernt' 'Bereinigung'
        Assert-TestQBText ([string]$r.Text) 'wiederherstellbar' 'Bereinigung wiederherstellbar'
        Assert-TestQBQid $r 'Bereinigung'
        $zeilen = [System.IO.File]::ReadAllLines($p)
        Assert-WaechterGleich 2 $zeilen.Length 'eine Zeile entfernt'
        Assert-WaechterGleichExakt 'zeile3' $zeilen[1] 'Zeile 3 bleibt'
        $e = Get-TestQBEintrag $u.Daten $r.QuarantaeneId
        Assert-WaechterWahr ([string]$e.SicherungsId -cmatch '^s-[0-9]{8}-[0-9]{6}-[0-9a-f]{4}$') ('SicherungsId: ' + $e.SicherungsId)
        Assert-WaechterGleichExakt $hVorher ([string]$e.Original.HashVorher) 'HashVorher'
        Assert-WaechterGleichExakt (Get-TestQBDateiHash $p) ([string]$e.Original.HashNachher) 'HashNachher'
        Assert-WaechterGleichExakt 'DateiBereinigen' ([string]$e.AktionTyp) 'AktionTyp'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId) 'ok' 'Originaldatei wiederhergestellt' 'Original zurueck'
        Assert-WaechterGleichExakt $hVorher (Get-TestQBDateiHash $p) 'Original exakt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r.QuarantaeneId) 'uebersprungen' 'bereits wiederhergestellt' 'zweites Mal'

        $vorher = (Get-TestQBEintraege -Daten $u.Daten).Length
        $script:TestQBBereinigungModus = 'fehler'
        $rF = Invoke-WaechterAktion -Fund (New-TestQBBereinigungFund -Pfad $p) -Kontext $k
        Assert-TestQBErgebnis $rF 'fehler' 'nicht bereinigt' 'Bereinigung meldet fehler'
        Assert-WaechterWahr ($null -eq $rF.QuarantaeneId) 'kein Eintrag ohne Aenderung'
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet $vorher -Nachricht 'kein neuer q-Ordner (fehler)'
        Assert-WaechterGleichExakt $hVorher (Get-TestQBDateiHash $p) 'Datei unveraendert'
        $script:TestQBBereinigungModus = 'okUnsichtbar'
        $rU = Invoke-WaechterAktion -Fund (New-TestQBBereinigungFund -Pfad $p) -Kontext $k
        Assert-TestQBErgebnis $rU 'fehler' 'Die Datei wurde dabei veraendert' 'ok mit U+202E'
        Assert-TestQBText ([string]$rU.Text) 'zurueckholbar' 'Original zurueckholbar'
        Assert-WaechterWahr ([regex]::IsMatch([string]$rU.QuarantaeneId, $script:TestQBQidMuster)) 'Eintrag fuer die veraenderte Datei'
        $eU = Get-TestQBEintrag $u.Daten $rU.QuarantaeneId
        Assert-WaechterGleichExakt 'fehlgeschlagen' ([string]$eU.Status) 'Status fehlgeschlagen'
        Assert-WaechterWahr ([bool]$eU.Wiederherstellbar) 'wiederherstellbar'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $rU.QuarantaeneId) 'ok' 'Originaldatei wiederhergestellt' 'Wiederherstellung nach fehler'
        Assert-WaechterGleichExakt $hVorher (Get-TestQBDateiHash $p) 'Original exakt (nach fehler)'
        $script:TestQBBereinigungModus = 'ok'
        $fAlt = New-TestQBBereinigungFund -Pfad $p
        [System.IO.File]::AppendAllText($p, 'x')
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fAlt -Kontext $k) 'uebersprungen' 'seit dem Scan geaendert' 'Datei veraendert'
        [System.IO.File]::WriteAllLines($p, [string[]]@('zeile1', 'BOESE', 'zeile3'))
        Assert-WaechterGleichExakt $hVorher (Get-TestQBDateiHash $p) 'Ausgangsinhalt'
        $r2 = Invoke-WaechterAktion -Fund (New-TestQBBereinigungFund -Pfad $p) -Kontext $k
        Assert-TestQBErgebnis $r2 'ok' 'Zeile 2 entfernt' 'zweite Bereinigung'
        [System.IO.File]::AppendAllText($p, 'neu')
        $hNeu = Get-TestQBDateiHash $p
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r2.QuarantaeneId) 'fehler' 'erneut veraendert' 'nach der Bereinigung veraendert'
        Assert-WaechterGleichExakt $hNeu (Get-TestQBDateiHash $p) 'nichts ueberschrieben'
        [System.IO.File]::Delete($p)
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r2.QuarantaeneId) 'ok' 'Originaldatei wiederhergestellt' 'geloeschte Datei zurueck'
        Assert-WaechterGleichExakt $hVorher (Get-TestQBDateiHash $p) 'Original exakt (geloescht)'
        $script:QuarantaeneProjektBereinigungFunktion = 'Invoke-TestQBGibtEsNicht'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund (New-TestQBBereinigungFund -Pfad $p) -Kontext $k) 'fehler' 'Modul Projekte fehlt' 'Bereinigung nicht verfuegbar'
        $script:QuarantaeneProjektBereinigungFunktion = 'Invoke-TestQBBereinigung'
        $script:QuarantaeneProjektVorschauFunktion = 'Get-TestQBGibtEsNicht'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund (New-TestQBBereinigungFund -Pfad $p) -Kontext $k) $false 'Vorschau der Bereinigung ist nicht verfuegbar' 'Vorschau nicht verfuegbar'
        $script:QuarantaeneProjektVorschauFunktion = 'Get-TestQBBereinigungVorschau'
        Assert-WaechterGleichExakt $hVorher (Get-TestQBDateiHash $p) 'Datei unberuehrt'
        $r3 = Invoke-WaechterAktion -Fund (New-TestQBBereinigungFund -Pfad $p) -Kontext $k
        Assert-TestQBErgebnis $r3 'ok' 'Zeile 2 entfernt' 'dritte Bereinigung'
        $hBereinigt = Get-TestQBDateiHash $p
        Invoke-TestQBMitStubs -Form @($projekt + '\') -Skript {
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r3.QuarantaeneId) 'fehler' $script:WaechterNetzwerkPfadGrund 'Wiederherstellung auf Netzwerkpfad'
        }
        Assert-WaechterGleichExakt $hBereinigt (Get-TestQBDateiHash $p) 'bereinigte Datei unberuehrt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r3.QuarantaeneId) 'ok' 'Originaldatei wiederhergestellt' 'ohne Attrappe'
        Assert-WaechterGleichExakt $hVorher (Get-TestQBDateiHash $p) 'Original exakt (zuletzt)'
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Quarantaene-Ids: laufende Nummer, Kollisionen, kaputte und fremde Ordner, Junction' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'qid'
        $k = $u.Kontext
        $q = Join-Path $u.Daten 'Quarantaene'
        [void][System.IO.Directory]::CreateDirectory($q)
        $heute = (Get-Date).ToString('yyyyMMdd', [System.Globalization.CultureInfo]::InvariantCulture)
        $praefix = 'q-' + $heute + '-'
        [void][System.IO.Directory]::CreateDirectory((Join-Path $q ($praefix + '0001')))
        $d3 = Join-Path $q ($praefix + '0003'); [void][System.IO.Directory]::CreateDirectory($d3)
        Set-TestQBDateiText -Pfad (Join-Path $d3 'eintrag.json') -Text '{kaputt'
        $d5 = Join-Path $q ($praefix + '0005'); [void][System.IO.Directory]::CreateDirectory($d5)
        Set-TestQBDateiText -Pfad (Join-Path $d5 'eintrag.json') -Text ('{ "QuarantaeneId": "' + $praefix + '0004", "Status": "aktiv" }')
        [void][System.IO.Directory]::CreateDirectory((Join-Path $q ($praefix + '12345')))
        [void][System.IO.Directory]::CreateDirectory((Join-Path $q ('Q-' + $heute + '-0009')))
        Set-TestQBDateiText -Pfad (Join-Path $q ($praefix + '0006')) -Text 'Datei statt Ordner'
        $r = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad (New-TestQBDatei -Ordner $u.Ordner -Name 'a.txt')) -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'Datei in Quarantaene verschoben' 'erste Quarantaene'
        Assert-WaechterGleichExakt ($praefix + '0007') ([string]$r.QuarantaeneId) 'naechste freie Nummer (hoechste + 1, Datei -0006 belegt)'
        Assert-WaechterGleichExakt 'Datei statt Ordner' ([System.IO.File]::ReadAllText((Join-Path $q ($praefix + '0006')))) 'fremde Datei unberuehrt'
        $ziel8 = Join-Path $u.Ordner 'ziel8'
        [void][System.IO.Directory]::CreateDirectory($ziel8)
        $verlockt = Join-Path $u.Ordner 'verlockt.txt'
        $lockEintrag = [ordered]@{ QuarantaeneId = ($praefix + '0008'); Status = 'aktiv'; AktionTyp = 'Datei'; Original = [ordered]@{ Pfad = $verlockt; Sha256 = ('0' * 64) } }
        Set-TestQBDateiText -Pfad (Join-Path $ziel8 'eintrag.json') -Text (ConvertTo-Json -InputObject $lockEintrag -Depth 4)
        New-TestQBJunction -Pfad (Join-Path $q ($praefix + '0008')) -Ziel $ziel8
        $gelistet = [System.Collections.Generic.List[object]]::new()
        Invoke-TestQBInteraktiv -Interaktiv $false -Skript { foreach ($x in @(Get-WaechterQuarantaeneListe -Kontext $k -Alle)) { $gelistet.Add($x) } }
        Assert-WaechterGleich 1 $gelistet.Count 'nur der echte Eintrag wird gelistet'
        Assert-WaechterGleichExakt ($praefix + '0007') ([string]$gelistet[0].QuarantaeneId) 'gelisteter Eintrag'
        foreach ($nr in @('0001', '0003', '0005', '0008')) { Assert-TestQBMeldung ('Quarantaene-Eintrag ' + $praefix + $nr + ' ist beschaedigt und wird uebersprungen') ('Warnung ' + $nr) }
        Assert-TestQBMeldung 'Junction bzw. ein Link' 'Grund Junction'
        foreach ($nr in @('0001', '0003', '0005')) {
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId ($praefix + $nr)) 'fehler' 'ist beschaedigt' ('Wiederherstellung ' + $nr)
        }
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId ($praefix + '0008')) 'fehler' 'Junction bzw. ein Link' 'Wiederherstellung ueber Junction'
        Assert-WaechterFalsch ([System.IO.File]::Exists($verlockt)) 'nichts aus dem Junction-Ziel wiederhergestellt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId ($praefix + '0006')) 'fehler' 'nicht gefunden' 'Datei statt Ordner'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId ($praefix + '12345')) 'fehler' 'Ungueltige Quarantaene-Id' 'fuenfstellige Nummer'
        $r2 = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad (New-TestQBDatei -Ordner $u.Ordner -Name 'b.txt')) -Kontext $k
        Assert-TestQBErgebnis $r2 'ok' 'Datei in Quarantaene verschoben' 'zweite Quarantaene'
        Assert-WaechterGleichExakt ($praefix + '0010') ([string]$r2.QuarantaeneId) 'Junction und Q-Ordner uebersprungen'
        Assert-WaechterGleich 1 ([System.IO.Directory]::GetFileSystemEntries($ziel8)).Length 'Junction-Ziel unberuehrt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r2.QuarantaeneId) 'ok' 'Datei wiederhergestellt' 'zweite Datei zurueck'
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Interaktiv: Auswahl, Einzelbestaetigung, Abbruch, ohne Konsole nichts (Attrappen fuer Eingaben)' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'interaktiv'
        $k = $u.Kontext
        $pX = New-TestQBDatei -Ordner $u.Ordner -Name 'x.txt'
        $fX = New-TestQBDateiFund -Pfad $pX
        Invoke-TestQBInteraktiv -Interaktiv $false -Skript { Invoke-WaechterQuarantaene -Kontext $k -Funde @($fX) }
        Assert-TestQBMeldung 'nur in der Konsole interaktiv moeglich' 'Quarantaene ohne Konsole'
        Assert-WaechterGleich 0 $script:TestQBFragen.Count 'keine Fragen ohne Konsole'
        Invoke-TestQBInteraktiv -Interaktiv $false -Skript { Invoke-WaechterWiederherstellung -Kontext $k }
        Assert-TestQBMeldung 'nur mit Quarantaene-Id moeglich' 'Wiederherstellung ohne Konsole'
        Assert-WaechterWahr ([System.IO.File]::Exists($pX)) 'ohne Konsole nichts geaendert'
        $pK = New-TestQBDatei -Ordner $u.Ordner -Name 'kritisch.txt'
        $pH = New-TestQBDatei -Ordner $u.Ordner -Name 'hoch.txt'
        $pM = New-TestQBDatei -Ordner $u.Ordner -Name 'mittel.txt'
        $fK = New-TestQBDateiFund -Pfad $pK -Schwere 'Kritisch' -Titel 'Kritische Testdatei'
        $fH = New-TestQBDateiFund -Pfad $pH -Schwere 'Hoch' -Titel 'Hohe Testdatei'
        $fM = New-TestQBDateiFund -Pfad $pM -Schwere 'Mittel' -Titel 'Mittlere Testdatei'
        [System.IO.File]::Delete($pM)
        $fKeine = New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $pK -Schwere 'Kritisch' -Titel 'Ohne Aktion'
        $hH = Get-TestQBDateiHash $pH
        Invoke-TestQBInteraktiv -Antworten @('alle', 'j', 'n') -Skript { Invoke-WaechterQuarantaene -Kontext $k -Funde @($fM, $fKeine, $fH, $fK) }
        Assert-TestQBMeldung '1) [Kritisch] Kritische Testdatei' 'Liste: Kritisch zuerst'
        Assert-TestQBMeldung '2) [Hoch] Hohe Testdatei' 'Liste: Hoch'
        Assert-TestQBMeldung '3) [Mittel] Mittlere Testdatei' 'Liste: Mittel'
        foreach ($m in $script:TestQBMeldungen) { if ($m.IndexOf('Ohne Aktion', [System.StringComparison]::Ordinal) -ge 0) { throw 'Fund ohne Aktion darf nicht in der Liste stehen' } }
        $z = $script:QuarantaeneLetzteZusammenfassung
        Assert-WaechterGleich 1 $z.ok 'erledigt'
        Assert-WaechterGleich 1 $z.abgelehnt 'nicht bestaetigt'
        Assert-WaechterGleich 1 $z.uebersprungen 'nicht machbar'
        Assert-WaechterGleich 0 $z.fehler 'Fehler'
        Assert-WaechterGleich 3 $script:TestQBFragen.Count 'eine Auswahl, zwei Einzelbestaetigungen'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pK)) 'bestaetigt -> in Quarantaene'
        Assert-WaechterGleichExakt $hH (Get-TestQBDateiHash $pH) 'nicht bestaetigt -> unberuehrt'
        Invoke-TestQBInteraktiv -Antworten @('x', '0', '9') -Skript { Invoke-WaechterQuarantaene -Kontext $k -Funde @($fH) }
        Assert-TestQBMeldung 'Keine gueltige Auswahl - abgebrochen, nichts geaendert.' 'dreimal ungueltig'
        Assert-WaechterGleich 3 $script:TestQBFragen.Count 'drei Versuche'
        Invoke-TestQBInteraktiv -Antworten @('') -Skript { Invoke-WaechterQuarantaene -Kontext $k -Funde @($fH) }
        Assert-TestQBMeldung 'Abgebrochen - nichts geaendert.' 'Enter = Abbruch'
        Invoke-TestQBInteraktiv -Antworten @() -Skript { Invoke-WaechterQuarantaene -Kontext $k -Funde @($fH) }
        Assert-TestQBMeldung 'Abgebrochen - nichts geaendert.' 'keine Eingabe = Abbruch'
        Assert-WaechterGleichExakt $hH (Get-TestQBDateiHash $pH) 'weiter unberuehrt'
        Invoke-TestQBInteraktiv -Antworten @('1', 'n') -Skript { Invoke-WaechterWiederherstellung -Kontext $k }
        Assert-TestQBMeldung 'Eintraege in der Quarantaene: 1' 'Liste der Eintraege'
        Assert-WaechterGleich 1 $script:QuarantaeneLetzteZusammenfassung.abgelehnt 'Wiederherstellung abgelehnt'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pK)) 'abgelehnt -> bleibt in Quarantaene'
        Invoke-TestQBInteraktiv -Antworten @('1', 'j') -Skript { Invoke-WaechterWiederherstellung -Kontext $k }
        Assert-WaechterGleich 1 $script:QuarantaeneLetzteZusammenfassung.ok 'wiederhergestellt'
        Assert-WaechterWahr ([System.IO.File]::Exists($pK)) 'Datei zurueck'
        Invoke-TestQBInteraktiv -Skript { Invoke-WaechterWiederherstellung -Kontext $k }
        Assert-TestQBMeldung 'Die Quarantaene ist leer - nichts wiederherzustellen.' 'leere Quarantaene'
        $gueltig = @(@('1,3', 3, '1,3'), @('2-3', 3, '2,3'), @('alle', 3, '1,2,3'), @('A', 3, '1,2,3'), @('ALL', 2, '1,2'), @('1 ,1', 3, '1'), @('1;2', 3, '1,2'),
                     @(' 2 ', 3, '2'), @('', 3, ''), @('alle', 0, ''))
        foreach ($fall in $gueltig) {
            $wahl = Get-QuarantaeneAuswahl -Eingabe ([string]$fall[0]) -Anzahl ([int]$fall[1])
            Assert-WaechterWahr ($null -ne $wahl) ('gueltig: ' + $fall[0])
            Assert-WaechterGleichExakt ([string]$fall[2]) (@($wahl) -join ',') ('Auswahl ' + $fall[0] + ' von ' + $fall[1])
        }
        $ungueltig = @(@('0', 3), @('4', 3), @('3-2', 3), @('1-', 3), @('-1', 3), @('x', 3), @(('1' + [char]0x0661), 3), @('1.5', 3), @('1234567', 3), @('alle2', 3), @(',', 3))
        foreach ($fall in $ungueltig) {
            Assert-WaechterWahr ($null -eq (Get-QuarantaeneAuswahl -Eingabe ([string]$fall[0]) -Anzahl ([int]$fall[1]))) ('ungueltig: ' + (ConvertTo-TestQBText ([string]$fall[0])))
        }
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Kein Klartext in der Ablage: Wert, Schluessel und Aufgabe verschleiert, Anzeige entschaerft, Wiederherstellung exakt' -Skript {
    $u = $null; $sWert = $null; $sBaum = $null
    try {
        $u = New-TestQBUmgebung -Name 'klartext'
        $k = $u.Kontext
        $marke = 'QbMarke' + [guid]::NewGuid().ToString('N').Substring(0, 12)
        $b64 = [System.Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('Nur ein harmloser Testsatz ohne jede Bedeutung, Marke ' + $marke))
        Assert-WaechterWahr ($b64.Length -ge 40 -and $b64.IndexOfAny([char[]]'0123456789+/') -ge 0) 'Testdaten: Base64-Folge lang genug und mit Ziffern'
        $schalter = Join-WaechterTestText -Teile @('-', 'e', 'nc')
        $befehl = Join-WaechterTestText -Teile @('C:\Test\harmlos.exe ', $schalter, ' ', $b64)
        $teile = @($b64, $befehl, $marke)

        $sWert = New-TestQBSchluessel -Name 'klarwert'
        Set-TestQBWert -Schluessel $sWert -Name 'Updater' -Wert $befehl
        $bildWert = Get-TestQBWertBild $sWert 'Updater'
        $rW = Invoke-WaechterAktion -Fund (New-TestQBRegWertFund -Schluessel $sWert -Name 'Updater') -Kontext $k
        Assert-TestQBErgebnis $rW 'ok' 'entfernt' 'Wert in Quarantaene'
        $sBaum = New-TestQBSchluessel -Name 'klarbaum'
        Set-TestQBWert -Schluessel ($sBaum + '\unter') -Name 'Befehl' -Wert $befehl
        Set-TestQBWert -Schluessel ($sBaum + '\unter') -Name 'Notiz' -Wert ('Notiz ' + $marke)
        $bildBaum = Get-TestQBBaumBild $sBaum
        $fBaum = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel $sBaum) -Ort $sBaum -Daten @{ SchluesselHash = (Get-TestQBSchluesselHash $sBaum) } -Titel 'Registry-Schluessel (Test)'
        $rS = Invoke-WaechterAktion -Fund $fBaum -Kontext $k
        Assert-TestQBErgebnis $rS 'ok' '(2 Schluessel, 2 Werte gesichert' 'Schluessel in Quarantaene'
        New-TestQBAufgabenAttrappe
        $xml = Join-WaechterTestText -Teile @('<?xml version="1.0" encoding="UTF-16"?><Task><RegistrationInfo><Description>Notiz ', $marke,
            '</Description></RegistrationInfo><Actions><Exec><Command>C:\Test\harmlos.exe</Command><Arguments>', $schalter, ' ', $b64, '</Arguments></Exec></Actions></Task>')
        $aktionen = @([pscustomobject]@{ Art = 'Exec'; Execute = 'C:\Test\harmlos.exe'; Arguments = ($schalter + ' ' + $b64) })
        $script:TestQBAufgabeAktionen = $aktionen
        $script:TestQBAufgaben['\WaechterTest\Klartext'] = @{ Aktiv = $true; Xml = $xml; Aktionen = $aktionen; Benutzer = $env:USERNAME; Klemmt = $false }
        $rA = Invoke-WaechterAktion -Fund (New-TestQBAufgabeFund -Pfad '\WaechterTest\' -Name 'Klartext' -Text $befehl) -Kontext $k
        Assert-TestQBErgebnis $rA 'ok' 'deaktiviert' 'Aufgabe in Quarantaene'

        $ids = @([string]$rW.QuarantaeneId, [string]$rS.QuarantaeneId, [string]$rA.QuarantaeneId)
        foreach ($id in $ids) { Assert-TestQBKeinKlartext -Daten $u.Daten -Id $id -Teile $teile -Nachricht ('Ablage ' + $id) }
        $eW = Get-TestQBEintrag $u.Daten $ids[0]; $eS = Get-TestQBEintrag $u.Daten $ids[1]; $eA = Get-TestQBEintrag $u.Daten $ids[2]
        foreach ($e in @($eW, $eS, $eA)) {
            Assert-WaechterGleich 2 ([int]$e.Format) 'eintrag.Format'
            Assert-WaechterGleichExakt 'original.quarantaene' ([string]$e.Inhalt.Datei) 'eintrag.Inhalt.Datei'
            Assert-WaechterWahr ([string]$e.Inhalt.Sha256 -cmatch '^[0-9a-f]{64}$') 'eintrag.Inhalt.Sha256'
            Assert-TestQBText ([string]$e.Inhalt.Verschleierung) 'XOR' 'eintrag.Inhalt.Verschleierung'
        }
        Assert-WaechterGleichExakt 'wert.reg.quarantaene' ([string]$eW.Kopie.Datei) 'Kopie Wert'
        Assert-WaechterGleichExakt 'schluessel.reg.quarantaene' ([string]$eS.Kopie.Datei) 'Kopie Schluessel'
        $entfernt = '[Daten, ' + $b64.Length + ' Zeichen entfernt]'
        Assert-WaechterWahr (([string]$eW.Anzeige).IndexOf(('harmlos.exe ' + $schalter + ' ' + $entfernt), [System.StringComparison]::Ordinal) -ge 0) ('Anzeige Wert entschaerft: ' + (Get-QuarantaeneAnzeige ([string]$eW.Anzeige) 200))
        Assert-WaechterWahr (([string]$eA.Anzeige).IndexOf($entfernt, [System.StringComparison]::Ordinal) -ge 0) ('Anzeige Aufgabe entschaerft: ' + (Get-QuarantaeneAnzeige ([string]$eA.Anzeige) 200))
        Assert-WaechterGleichExakt '2 Schluessel, 2 Werte' ([string]$eS.Anzeige) 'Anzeige Schluessel'
        foreach ($rx in @($script:QuarantaeneAnzeigeDaten, $script:QuarantaeneAnzeigeHttp)) { Assert-WaechterGleich $script:WaechterRegexZeitlimit $rx.MatchTimeout 'Anzeige-Regex mit Zeitlimit' }
        $rxAlt = $script:QuarantaeneAnzeigeDaten
        try {
            $script:QuarantaeneAnzeigeDaten = New-WaechterRegex -Muster '(\w+\s?)+$' -Zeitlimit ([TimeSpan]::FromMilliseconds(30))
            $fz = $null
            try { [void](Get-QuarantaeneAnzeige ([string]::new([char]'a', 40) + '!') 300) } catch { $fz = $_ }
            Assert-WaechterWahr ($null -ne $fz -and (Test-WaechterZeitlimitFehler $fz)) 'abgelaufenes Zeitlimit der Anzeige wird weitergegeben'
        } finally { $script:QuarantaeneAnzeigeDaten = $rxAlt }
        $sichW = Get-TestQBSicherung $u.Daten $ids[0]
        Assert-WaechterWahr ([string]::Equals($befehl, [string]$sichW.Original.Daten, [System.StringComparison]::Ordinal)) 'Wert exakt in original.quarantaene'
        Assert-WaechterWahr ((Get-TestQBKopieText (Get-TestQBEintragPfad $u.Daten $ids[0] 'wert.reg.quarantaene')).IndexOf($b64, [System.StringComparison]::Ordinal) -ge 0) 'Kopie Wert entschleiert vollstaendig'
        Assert-WaechterWahr ((Get-TestQBKopieText (Get-TestQBEintragPfad $u.Daten $ids[1] 'schluessel.reg.quarantaene')).IndexOf(('Notiz ' + $marke), [System.StringComparison]::Ordinal) -ge 0) 'Kopie Schluessel entschleiert vollstaendig'
        $sichA = Get-TestQBSicherung $u.Daten $ids[2]
        Assert-WaechterWahr ([string]::Equals($xml, [System.Text.Encoding]::Unicode.GetString([System.Convert]::FromBase64String([string]$sichA.Original.XmlBase64)), [System.StringComparison]::Ordinal)) 'Aufgabendefinition exakt in original.quarantaene'

        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $ids[0]) 'ok' 'wiederhergestellt' 'Wert zurueck'
        Assert-WaechterWahr ([string]::Equals($bildWert, (Get-TestQBWertBild $sWert 'Updater'), [System.StringComparison]::Ordinal)) 'Wert exakt zurueck'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $ids[1]) 'ok' 'wiederhergestellt (2 Schluessel)' 'Schluessel zurueck'
        Assert-WaechterWahr ([string]::Equals($bildBaum, (Get-TestQBBaumBild $sBaum), [System.StringComparison]::Ordinal)) 'Baum exakt zurueck'
        [void]$script:TestQBAufgaben.Remove('\WaechterTest\Klartext')
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $ids[2]) 'ok' 'aus der Sicherung neu angelegt' 'Aufgabe neu angelegt'
        Assert-WaechterWahr ([string]::Equals($xml, [string]$script:TestQBAufgaben['\WaechterTest\Klartext'].Xml, [System.StringComparison]::Ordinal)) 'Aufgabendefinition exakt registriert'
        foreach ($id in $ids) { Assert-TestQBKeinKlartext -Daten $u.Daten -Id $id -Teile $teile -Nachricht ('nach der Wiederherstellung ' + $id) }
    } finally {
        if ($null -ne $sWert) { Remove-TestQBSchluessel $sWert }
        if ($null -ne $sBaum) { Remove-TestQBSchluessel $sBaum }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Liste: hoechstens 50 Warnungen fuer kaputte Eintraege, danach eine Summe' -Skript {
    $u = $null
    try {
        $u = New-TestQBUmgebung -Name 'liste50'
        $k = $u.Kontext
        $q = Join-Path $u.Daten 'Quarantaene'
        [void][System.IO.Directory]::CreateDirectory($q)
        $inv = [System.Globalization.CultureInfo]::InvariantCulture
        $kaputt = { param([int]$von, [int]$bis) for ($i = $von; $i -le $bis; $i++) { $d = Join-Path $q ('q-20000101-' + $i.ToString('D4', $inv)); [void][System.IO.Directory]::CreateDirectory($d); Set-TestQBDateiText -Pfad (Join-Path $d 'eintrag.json') -Text '{kaputt' } }
        $zaehle = {
            $gelistet = [System.Collections.Generic.List[object]]::new()
            Invoke-TestQBInteraktiv -Interaktiv $false -Skript { foreach ($x in @(Get-WaechterQuarantaeneListe -Kontext $k -Alle)) { $gelistet.Add($x) } }
            $einzeln = 0; $summe = 0
            foreach ($meldung in $script:TestQBMeldungen) {
                if ($meldung.IndexOf('ist beschaedigt und wird uebersprungen', [System.StringComparison]::Ordinal) -ge 0) { $einzeln++ }
                if ($meldung.IndexOf('weitere defekte Eintraege', [System.StringComparison]::Ordinal) -ge 0) { $summe++ }
            }
            return [pscustomobject]@{ Gelistet = $gelistet.Count; Einzeln = $einzeln; Summe = $summe }
        }
        & $kaputt 1 53
        $z = & $zaehle
        Assert-WaechterGleich 0 $z.Gelistet 'kaputte Eintraege werden nicht gelistet'
        Assert-WaechterGleich 50 $z.Einzeln 'hoechstens 50 Einzelwarnungen'
        Assert-WaechterGleich 1 $z.Summe 'genau eine Summe'
        Assert-TestQBMeldung 'Quarantaene-Liste: und 3 weitere defekte Eintraege (uebersprungen).' 'Summe mit Anzahl'
        for ($i = 51; $i -le 53; $i++) { Remove-WaechterTestOrdner -Pfad (Join-Path $q ('q-20000101-' + $i.ToString('D4', $inv))) }
        $z = & $zaehle
        Assert-WaechterGleich 50 $z.Einzeln '50 kaputte: alle einzeln'
        Assert-WaechterGleich 0 $z.Summe '50 kaputte: keine Summe'
        $r = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad (New-TestQBDatei -Ordner $u.Ordner -Name 'gut.txt')) -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'Datei in Quarantaene verschoben' 'gueltiger Eintrag'
        & $kaputt 51 52
        $z = & $zaehle
        Assert-WaechterGleich 1 $z.Gelistet 'gueltiger Eintrag gelistet'
        Assert-WaechterGleich 50 $z.Einzeln '52 kaputte: 50 einzeln'
        Assert-WaechterGleich 1 $z.Summe '52 kaputte: eine Summe'
        Assert-TestQBMeldung 'und 2 weitere defekte Eintraege' 'Summe mit Anzahl (2)'
    } finally { Remove-TestQBUmgebung $u }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Datei mit mehrdeutigem Namen: nur ueber ExaktPfad, Nachbardatei byte-gleich, exakt zurueck' -Skript {
    $u = $null; $m = $null
    try {
        $u = New-TestQBUmgebung -Name 'exakt'
        $k = $u.Kontext
        $m = Join-Path $u.Ordner 'mehrdeutig'
        [void][System.IO.Directory]::CreateDirectory($m)
        $mehr = $m + '\upd.exe.'
        $exakt = '\\?\' + $mehr
        $nachbar = Join-Path $m 'upd.exe'
        $utf8 = [System.Text.UTF8Encoding]::new($false)
        [System.IO.File]::WriteAllText($exakt, 'Harmloser Testinhalt der Datei mit Punkt am Ende.', $utf8)
        [System.IO.File]::WriteAllText($nachbar, 'Harmlose Nachbardatei ohne Punkt am Ende.', $utf8)
        $inhaltExakt = [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($exakt))
        $inhaltNachbar = [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($nachbar))
        Assert-WaechterFalsch ([string]::Equals($inhaltExakt, $inhaltNachbar, [System.StringComparison]::Ordinal)) 'Testdaten: zwei verschiedene Dateien'
        $hExakt = Get-TestQBDateiHash $exakt
        $nachbarGleich = { [string]::Equals($inhaltNachbar, [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($nachbar)), [System.StringComparison]::Ordinal) }
        $ind = @('mehrdeutiger-name')
        $f = New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Titel 'Datei mit mehrdeutigem Namen (Test)' -Daten @{ ExaktPfad = $exakt; DateiHash = $hExakt } -Indikatoren $ind

        $v = Get-WaechterVorschau -Fund $f -Kontext $k
        Assert-TestQBVorschau $v $true 'Name nicht eindeutig: ' 'Vorschau'
        foreach ($teil in @('U+002E', ('SHA256 ' + $hExakt), 'die Datei ohne dieses Zeichen am Ende bleibt unberuehrt')) { Assert-TestQBText ([string]$v.Text) $teil 'Vorschau' }
        Assert-TestQBKeineEintraege -Daten $u.Daten -Nachricht 'Vorschau aendert nichts'
        $r = Invoke-WaechterAktion -Fund $f -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'mehrdeutigem Namen' 'Quarantaene'
        Assert-TestQBQid $r 'Quarantaene'
        $qid = [string]$r.QuarantaeneId
        Assert-WaechterFalsch ([System.IO.File]::Exists($exakt)) 'mehrdeutige Datei entfernt'
        Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei byte-gleich'
        $sM = Get-TestQBSicherung $u.Daten $qid
        Assert-WaechterGleichExakt $exakt ([string]$sM.Original.Pfad) 'Sicherung: exakter Pfad'
        Assert-WaechterWahr ([bool]$sM.Original.NameMehrdeutig) 'Sicherung: NameMehrdeutig'
        $eM = Get-TestQBEintrag $u.Daten $qid
        Assert-WaechterWahr ([bool]$eM.Original.NameMehrdeutig) 'eintrag: NameMehrdeutig'
        Assert-TestQBText ([string]$eM.Original.NameGrund) 'U+002E' 'eintrag: NameGrund'
        $klarM = ConvertFrom-TestQBXor ([System.IO.File]::ReadAllBytes((Get-TestQBInhaltPfad $u.Daten $qid)))
        Assert-WaechterGleichExakt $inhaltExakt ([System.Convert]::ToBase64String($klarM)) 'inhalt.sicherung: Inhalt exakt (verschleiert)'
        Assert-WaechterGleichExakt $exakt ([string](Get-WaechterSicherung -Id ([string]$eM.SicherungsId)).OriginalPfad) 'meta.json: exakter Pfad'

        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'ok' 'genau unter diesem Namen angelegt' 'Wiederherstellung'
        Assert-WaechterGleichExakt $hExakt (Get-TestQBDateiHash $exakt) 'Inhalt exakt zurueck'
        Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei weiter byte-gleich'
        Assert-WaechterGleich 2 ([System.IO.Directory]::GetFiles('\\?\' + $m)).Length 'genau zwei Dateien (keine temporaeren Reste)'

        $f2 = New-TestQBFund -Aktion (New-WaechterAktion -Typ Datei -Pfad $nachbar) -Ort $mehr -Titel 'Datei mit mehrdeutigem Namen (Test)' -Daten @{ ExaktPfad = $exakt; DateiHash = $hExakt } -Indikatoren $ind
        $r2 = Invoke-WaechterAktion -Fund $f2 -Kontext $k
        Assert-TestQBErgebnis $r2 'ok' 'mehrdeutigem Namen' 'Quarantaene (Aktion.Pfad ignoriert)'
        Assert-WaechterFalsch ([System.IO.File]::Exists($exakt)) 'mehrdeutige Datei entfernt (Aktion Datei)'
        Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei unberuehrt, obwohl Aktion.Pfad auf sie zeigte'
        [System.IO.File]::WriteAllText($exakt, 'Blockade', $utf8)
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r2.QuarantaeneId) 'fehler' 'existiert inzwischen wieder' 'Ziel belegt'
        Assert-WaechterGleichExakt 'Blockade' ([System.IO.File]::ReadAllText($exakt)) 'vorhandene Datei unberuehrt'
        Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei unberuehrt (Ziel belegt)'
        [System.IO.File]::Delete($exakt)
        $weg = Join-Path $m 'nachbar.weg'
        [System.IO.File]::Move($nachbar, $weg)
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $r2.QuarantaeneId) 'ok' 'genau unter diesem Namen angelegt' 'Wiederherstellung ohne Nachbardatei'
        Assert-WaechterFalsch ([System.IO.File]::Exists($nachbar)) 'keine Datei ohne Punkt angelegt'
        Assert-WaechterGleichExakt $hExakt (Get-TestQBDateiHash $exakt) 'Inhalt exakt zurueck (ohne Nachbardatei)'
        [System.IO.File]::Move($weg, $nachbar)
        Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei wieder da'

        Invoke-TestQBInteraktiv -Antworten @('1', 'n') -Skript { Invoke-WaechterQuarantaene -Kontext $k -Funde @($f) }
        Assert-TestQBMeldung '(Datei, Name nicht eindeutig)' 'Liste: mehrdeutiger Fund'
        Assert-TestQBMeldung 'Name nicht eindeutig: ' 'Vorschau in der Konsole'
        Assert-WaechterGleich 1 $script:QuarantaeneLetzteZusammenfassung.abgelehnt 'nicht bestaetigt'
        Assert-WaechterGleichExakt $hExakt (Get-TestQBDateiHash $exakt) 'nicht bestaetigt -> unberuehrt'
        Invoke-TestQBInteraktiv -Antworten @('1', 'j') -Skript { Invoke-WaechterQuarantaene -Kontext $k -Funde @($f) }
        Assert-WaechterGleich 1 $script:QuarantaeneLetzteZusammenfassung.ok 'bestaetigt'
        Assert-WaechterFalsch ([System.IO.File]::Exists($exakt)) 'bestaetigt -> in Quarantaene'
        Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei unberuehrt (Konsole)'
        $aktiv = @(Get-WaechterQuarantaeneListe -Kontext $k)
        Assert-WaechterGleich 1 $aktiv.Count 'ein aktiver Eintrag'
        $q3 = [string]$aktiv[0].QuarantaeneId

        $sicherungPfad = Get-TestQBEintragPfad $u.Daten $q3 'original.quarantaene'
        $eintragPfad = Get-TestQBEintragPfad $u.Daten $q3
        $sicherungBytes = [System.IO.File]::ReadAllBytes($sicherungPfad)
        $eintragText = [System.IO.File]::ReadAllText($eintragPfad, [System.Text.Encoding]::UTF8)
        $faelle = @(
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.NameMehrdeutig = $false; $x.Original.Pfad = $mehr } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Pfad = ('\\?\' + $nachbar) } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Pfad = ('\\?\' + $m + '.\upd.exe.') } },
            @{ Text = 'Ungueltiger Dateipfad im Quarantaene-Eintrag'; Sicherung = { param($x) $x.Original.Pfad = $mehr } }
        )
        foreach ($fall in $faelle) {
            Set-TestQBSicherung -Daten $u.Daten -Id $q3 -Aendern $fall['Sicherung']
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $q3) 'fehler' $fall.Text ('manipuliert: ' + $fall.Text)
            Assert-WaechterFalsch ([System.IO.File]::Exists($exakt)) 'nichts angelegt (manipuliert)'
            Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei unberuehrt (manipuliert)'
            [System.IO.File]::WriteAllBytes($sicherungPfad, $sicherungBytes)
            [System.IO.File]::WriteAllText($eintragPfad, $eintragText, $utf8)
        }

        Invoke-TestQBMitStubs -Link $m -Skript {
            Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $q3) 'fehler' 'zeigt ins Netz' 'Wiederherstellung ueber Link ins Netz'
        }
        Assert-WaechterFalsch ([System.IO.File]::Exists($exakt)) 'nichts hinter dem Link angelegt'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $q3) 'ok' 'genau unter diesem Namen angelegt' 'Wiederherstellung (Konsolen-Eintrag)'
        Assert-WaechterGleichExakt $hExakt (Get-TestQBDateiHash $exakt) 'Inhalt exakt zurueck (Konsolen-Eintrag)'
        Invoke-TestQBMitStubs -Link $m -Skript {
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $f -Kontext $k) $false 'zeigt ins Netz' 'Vorschau Link ins Netz'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'fehler' 'zeigt ins Netz' 'Aktion Link ins Netz'
        }
        Invoke-TestQBMitStubs -Online $mehr -Skript {
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $f -Kontext $k) $false $script:WaechterNurOnlineGrund 'Vorschau nur online'
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $f -Kontext $k) 'fehler' $script:WaechterNurOnlineGrund 'Aktion nur online'
        }
        Assert-WaechterGleichExakt $hExakt (Get-TestQBDateiHash $exakt) 'Datei unberuehrt'
        Assert-WaechterWahr (& $nachbarGleich) 'Nachbardatei unberuehrt'

        $pruefe = {
            param($fund, [string]$erwartet, [string]$teil, [string]$was)
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fund -Kontext $k) $false $teil ('Vorschau: ' + $was)
            Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fund -Kontext $k) $erwartet $teil ('Aktion: ' + $was)
            Assert-WaechterGleichExakt $hExakt (Get-TestQBDateiHash $exakt) ('mehrdeutige Datei unberuehrt: ' + $was)
            Assert-WaechterWahr (& $nachbarGleich) ('Nachbardatei unberuehrt: ' + $was)
        }
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Datei -Pfad $mehr) -Ort $mehr -Daten @{ DateiHash = $hExakt }) 'fehler' 'Ungueltiger Dateipfad im Bericht' 'ohne Indikator lehnt der normale Weg den Namen ab'
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Daten @{ ExaktPfad = ('\\?\' + $nachbar); DateiHash = $hExakt } -Indikatoren $ind) 'fehler' 'Ungueltiger exakter Pfad im Bericht' 'ExaktPfad ohne mehrdeutigen Namen'
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Daten @{ ExaktPfad = ('\\?\' + $m + '.\upd.exe.'); DateiHash = $hExakt } -Indikatoren $ind) 'fehler' 'Ungueltiger exakter Pfad im Bericht' 'mehrdeutiger Elternordner'
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Daten @{ ExaktPfad = $mehr; DateiHash = $hExakt } -Indikatoren $ind) 'fehler' 'Ungueltiger exakter Pfad im Bericht' 'ExaktPfad ohne exakte Form'
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Daten @{ DateiHash = $hExakt } -Indikatoren $ind) 'fehler' 'nennt keinen exakten Pfad (Daten.ExaktPfad)' 'ohne ExaktPfad'
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Daten @{ ExaktPfad = $exakt; IstOrdner = $true } -Indikatoren $ind) 'fehler' 'Ordner mit mehrdeutigem Namen' 'Ordner'
        $regAktion = New-WaechterAktion -Typ RegistryWert -Schluessel ('HKCU:\' + $script:TestRegistryWurzel + '\qb-gibt-es-nicht') -Name 'x'
        & $pruefe (New-TestQBFund -Aktion $regAktion -Ort $mehr -Daten @{ ExaktPfad = $exakt; DateiHash = $hExakt } -Indikatoren $ind) 'fehler' 'Widerspruechlicher Fund' 'Aktion fuer etwas anderes als eine Datei'
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Daten @{ ExaktPfad = ('\\?\' + $m + '\upd2.exe.'); DateiHash = $hExakt } -Indikatoren $ind) 'uebersprungen' 'existiert nicht mehr' 'Datei fehlt'
        & $pruefe (New-TestQBFund -Aktion (New-WaechterAktion -Typ Keine) -Ort $mehr -Daten @{ ExaktPfad = $exakt; DateiHash = ('0' * 64) } -Indikatoren $ind) 'uebersprungen' 'seit dem Scan veraendert' 'Datei veraendert'
        & {
            function Get-AuthenticodeSignature {
                [CmdletBinding()]
                param([string]$LiteralPath)
                return [pscustomobject]@{ Path = $LiteralPath; Status = 'Valid'; SignerCertificate = [pscustomobject]@{ Subject = 'CN=Microsoft Windows, O=Microsoft Corporation, L=Redmond, S=Washington, C=US' } }
            }
            & $pruefe $f 'fehler' 'Microsoft-Signatur' 'Microsoft-signiert (Attrappe)'
        }
        & {
            function Get-AuthenticodeSignature {
                [CmdletBinding()]
                param([string]$LiteralPath)
                return [pscustomobject]@{ Path = $LiteralPath.TrimEnd('.'); Status = 'NotSigned'; SignerCertificate = $null }
            }
            & $pruefe $f 'fehler' 'Signatur der Datei laesst sich nicht pruefen' 'Signatur einer anderen Datei (Attrappe)'
        }
        Assert-TestQBKeineEintraege -Daten $u.Daten -Erwartet 3 -Nachricht 'nur die drei bestaetigten Quarantaenen'
        Assert-TestQBText (Get-TestQBProtokoll $u.Daten) '| Wiederherstellen | ok | ' 'Protokoll'
    } finally {
        try { Remove-TestQBExaktDateien $m } finally { Remove-TestQBUmgebung $u }
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Ordner heisst woertlich %WAECHTER_TEST_QB%: Quarantaene per Id nur dort, Koeder am ersetzten Ort unberuehrt, exakt zurueck' -Skript {
    $u = $null
    $variable = 'WAECHTER_TEST_QB'
    $vorher = [Environment]::GetEnvironmentVariable($variable, 'Process')
    try {
        $u = New-TestQBUmgebung -Name 'prozent'
        $k = $u.Kontext
        $wortName = '%' + $variable + '%'
        $koederName = 'koeder-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
        $wortOrdner = [System.IO.Path]::Combine($u.Ordner, $wortName)
        $koederOrdner = [System.IO.Path]::Combine($u.Ordner, $koederName)
        [void][System.IO.Directory]::CreateDirectory($wortOrdner)
        [void][System.IO.Directory]::CreateDirectory($koederOrdner)
        $wortDatei = [System.IO.Path]::Combine($wortOrdner, 'upd.txt')
        $koederDatei = [System.IO.Path]::Combine($koederOrdner, 'upd.txt')
        $utf8 = [System.Text.UTF8Encoding]::new($false)
        $text = 'Harmlose Testdatei: gleicher Inhalt im woertlichen Ordner und im Koeder.' + "`r`n"
        [System.IO.File]::WriteAllText($wortDatei, $text, $utf8)
        [System.IO.File]::WriteAllText($koederDatei, $text, $utf8)
        [System.IO.File]::SetLastWriteTimeUtc($koederDatei, [DateTime]::new(2001, 2, 3, 4, 5, 6, [DateTimeKind]::Utc))
        $koederZeit = [System.IO.File]::GetLastWriteTimeUtc($koederDatei).Ticks
        $inhalt = [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($wortDatei))
        $hash = Get-TestQBDateiHash $wortDatei
        Assert-WaechterGleichExakt $hash (Get-TestQBDateiHash $koederDatei) 'Testdaten: Koeder mit gleicher Pruefsumme'
        $koederGleich = {
            [System.IO.File]::Exists($koederDatei) -and [System.IO.File]::GetLastWriteTimeUtc($koederDatei).Ticks -eq $koederZeit -and
            [string]::Equals($inhalt, [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($koederDatei)), [System.StringComparison]::Ordinal)
        }
        [Environment]::SetEnvironmentVariable($variable, $koederName, 'Process')
        Assert-WaechterGleichExakt $koederDatei ([string](Expand-WaechterUmgebung -Text $wortDatei).Text) 'Testdaten: ersetzt zeigt der Pfad auf den Koeder'
        $f = New-TestQBDateiFund -Pfad $wortDatei -Titel 'Datei im Ordner mit Prozentzeichen (Test)'

        Assert-WaechterGleichExakt $wortDatei (Get-QuarantaeneDateiPfad $wortDatei) 'woertlicher Pfad gilt unveraendert'
        $bleibtAbgelehnt = @(
            (' ' + $wortDatei), ($wortDatei + ' '), ($wortDatei + [char]0x00A0), ($wortDatei + [char]0x0085),
            [System.IO.Path]::Combine($u.Ordner, ($wortName + '.'), 'upd.txt'), [System.IO.Path]::Combine($u.Ordner, ($wortName + ' '), 'upd.txt'),
            [System.IO.Path]::Combine($u.Ordner, ($wortName + [char]0x00A0), 'upd.txt'), [System.IO.Path]::Combine($u.Ordner, ($wortName + [char]0x0085), 'upd.txt'),
            [System.IO.Path]::Combine('\\server.example.invalid\freigabe', $wortName, 'upd.txt'), [System.IO.Path]::Combine('\\.\pipe', $wortName),
            ($wortDatei + ':strom'), [System.IO.Path]::Combine($wortOrdner, 'upd*.txt'), [System.IO.Path]::Combine($wortOrdner, 'upd?.txt'),
            ($wortDatei + [char]1), [System.IO.Path]::Combine($wortName, 'upd.txt')
        )
        foreach ($bad in $bleibtAbgelehnt) { Assert-WaechterWahr ($null -eq (Get-QuarantaeneDateiPfad $bad)) ('bleibt abgelehnt: ' + (Get-QuarantaeneKurz $bad)) }

        $script:TestQBOrigNormPfad = ${function:ConvertTo-WaechterNormPfad}
        & {
            function ConvertTo-WaechterNormPfad {
                param([AllowNull()][string]$Pfad, [switch]$OhneUmgebung)
                return (& $script:TestQBOrigNormPfad ([string](Expand-WaechterUmgebung -Text $Pfad).Text))
            }
            Clear-WaechterNetzwerkCache
            Assert-WaechterGleichExakt $koederDatei (Get-QuarantaeneDateiPfad $wortDatei) 'Gegenprobe: alte Doppelersetzung traefe den Koeder'
            $alt = Get-QuarantaenePruefung -Fund $f -Kontext $k
            Assert-WaechterWahr ($null -eq $alt.Ergebnis) ('Gegenprobe: Vorpruefung machbar (' + [string]$alt.Text + ')')
            Assert-WaechterGleichExakt $koederDatei ([string]$alt.Pfad) 'Gegenprobe: Ziel der Aktion waere der Koeder'
            Assert-TestQBVorschau (Get-WaechterVorschau -Fund $f -Kontext $k) $true 'Datei in Quarantaene verschieben' 'Gegenprobe: Vorschau'
            [Environment]::SetEnvironmentVariable($variable, $koederOrdner, 'Process')
            try { Assert-WaechterWahr ($null -eq (Get-QuarantaeneDateiPfad $wortDatei)) 'Gegenprobe: absoluter Wert ergibt keinen gueltigen Pfad' }
            finally { [Environment]::SetEnvironmentVariable($variable, $koederName, 'Process') }
        }
        $script:TestQBOrigNormPfad = $null
        Clear-WaechterNetzwerkCache
        Assert-WaechterWahr (& $koederGleich) 'Koeder nach der Gegenprobe unberuehrt'
        Assert-WaechterGleich 1 ([System.IO.Directory]::GetFiles($wortOrdner)).Length 'woertliche Datei nach der Gegenprobe da'

        $berichte = [System.IO.Path]::Combine($u.Daten, 'Berichte')
        [void][System.IO.Directory]::CreateDirectory($berichte)
        $bericht = [System.IO.Path]::Combine($berichte, 'Bericht_prozent.json')
        [void](Export-WaechterBerichtJson -Funde @($f) -Kontext $k -DauerMs 1 -Pfad $bericht)
        $geladen = Import-WaechterBerichtJson -Pfad $bericht
        $fb = (Find-WaechterFundExakt -Funde $geladen.Funde -Ids @([string]$f.Id))[[string]$f.Id]
        Assert-WaechterWahr ($null -ne $fb) 'Fund per Id im Bericht gefunden'
        Assert-WaechterGleichExakt $wortDatei ([string]$fb.Aktion['Pfad']) 'Bericht: Pfad woertlich, nichts ersetzt'
        $neu = Get-QuarantaenePruefung -Fund $fb -Kontext $k
        Assert-WaechterWahr ($null -eq $neu.Ergebnis) ('Vorpruefung machbar (' + [string]$neu.Text + ')')
        Assert-WaechterGleichExakt $wortDatei ([string]$neu.Pfad) 'Vorpruefung: Ziel ist die woertliche Datei'
        Assert-TestQBVorschau (Get-WaechterVorschau -Fund $fb -Kontext $k) $true 'Datei in Quarantaene verschieben' 'Vorschau'
        $r = Invoke-WaechterAktion -Fund $fb -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'Datei in Quarantaene verschoben' 'Quarantaene per Id'
        Assert-TestQBQid $r 'Quarantaene per Id'
        $qid = [string]$r.QuarantaeneId
        Assert-WaechterFalsch ([System.IO.File]::Exists($wortDatei)) 'woertliche Datei verschoben'
        Assert-WaechterGleich 0 ([System.IO.Directory]::GetFiles($wortOrdner)).Length 'woertlicher Ordner leer'
        Assert-WaechterWahr (& $koederGleich) 'Koeder unberuehrt (Quarantaene)'
        Assert-WaechterGleichExakt $wortDatei ([string](Get-TestQBSicherung $u.Daten $qid).Original.Pfad) 'Sicherung: woertlicher Pfad'
        Assert-TestQBText ([string](Get-TestQBEintrag $u.Daten $qid).Original.Pfad) ('\' + $wortName + '\upd.txt') 'eintrag.json: woertlicher Ordnername'
        $klar = ConvertFrom-TestQBXor ([System.IO.File]::ReadAllBytes((Get-TestQBInhaltPfad $u.Daten $qid)))
        Assert-WaechterGleichExakt $inhalt ([System.Convert]::ToBase64String($klar)) 'inhalt.sicherung: Inhalt exakt (verschleiert)'
        Assert-WaechterGleichExakt $wortDatei ([string](Get-WaechterSicherung -Id ([string](Get-TestQBEintrag $u.Daten $qid).SicherungsId)).OriginalPfad) 'meta.json: woertlicher Pfad'

        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qid) 'ok' 'Datei wiederhergestellt' 'Wiederherstellung'
        Assert-WaechterGleichExakt $hash (Get-TestQBDateiHash $wortDatei) 'woertliche Datei mit gleicher Pruefsumme zurueck'
        Assert-WaechterWahr (& $koederGleich) 'Koeder unberuehrt (Wiederherstellung)'
        Assert-WaechterGleich 1 ([System.IO.Directory]::GetFiles($wortOrdner)).Length 'woertlicher Ordner: genau eine Datei'
        Assert-WaechterGleich 1 ([System.IO.Directory]::GetFiles($koederOrdner)).Length 'Koederordner: genau eine Datei'

        [Environment]::SetEnvironmentVariable($variable, $vorher, 'Process')
        $umgebung = Get-WaechterSaubereUmgebung
        $umgebung[$variable] = $koederName
        $basis = @('-Ausgabe', 'JsonStream', '-DatenOrdner', $u.Daten)
        $q = Invoke-WaechterEngineProzess -Argumente ($basis + @('-Modus', 'Quarantaene', '-BerichtPfad', $bericht, '-Ids', [string]$f.Id, '-Bestaetigt')) -Umgebung $umgebung
        Assert-WaechterGleich 0 $q.ExitCode ('Engine: Quarantaene Exitcode: ' + $q.Stderr)
        Assert-WaechterEreignisseGueltig $q 'Quarantaene'
        $qa = @(Get-WaechterTestEreignisse $q 'aktion')
        Assert-WaechterGleich 1 $qa.Count 'Engine: ein aktion-Ereignis (Quarantaene)'
        Assert-WaechterGleichExakt ([string]$f.Id) ([string]$qa[0].id) 'Engine: aktion.id'
        Assert-WaechterGleichExakt 'ok' ([string]$qa[0].ergebnis) ('Engine: Quarantaene ' + [string]$qa[0].text)
        Assert-TestQBText ([string]$qa[0].text) 'Datei in Quarantaene verschoben' 'Engine: Quarantaene'
        $qidE = [string]$qa[0].quarantaeneId
        Assert-WaechterWahr ([regex]::IsMatch($qidE, $script:TestQBQidMuster)) ('Engine: Quarantaene-Id ' + $qidE)
        Assert-WaechterFalsch ([System.IO.File]::Exists($wortDatei)) 'Engine: woertliche Datei verschoben'
        Assert-WaechterWahr (& $koederGleich) 'Engine: Koeder unberuehrt (Quarantaene)'
        Assert-WaechterGleichExakt $wortDatei ([string](Get-TestQBSicherung $u.Daten $qidE).Original.Pfad) 'Engine: Sicherung nennt den woertlichen Pfad'
        $w = Invoke-WaechterEngineProzess -Argumente ($basis + @('-Modus', 'Wiederherstellen', '-Ids', $qidE, '-Bestaetigt')) -Umgebung $umgebung
        Assert-WaechterGleich 0 $w.ExitCode ('Engine: Wiederherstellen Exitcode: ' + $w.Stderr)
        Assert-WaechterEreignisseGueltig $w 'Wiederherstellen'
        $wa = @(Get-WaechterTestEreignisse $w 'aktion')
        Assert-WaechterGleich 1 $wa.Count 'Engine: ein aktion-Ereignis (Wiederherstellen)'
        Assert-WaechterGleichExakt 'ok' ([string]$wa[0].ergebnis) ('Engine: Wiederherstellen ' + [string]$wa[0].text)
        Assert-WaechterGleichExakt $hash (Get-TestQBDateiHash $wortDatei) 'Engine: woertliche Datei mit gleicher Pruefsumme zurueck'
        Assert-WaechterWahr (& $koederGleich) 'Engine: Koeder unberuehrt (Wiederherstellen)'
        Assert-WaechterGleich 1 ([System.IO.Directory]::GetFiles($wortOrdner)).Length 'Engine: woertlicher Ordner mit genau einer Datei'
        Assert-WaechterGleich 1 ([System.IO.Directory]::GetFiles($koederOrdner)).Length 'Engine: Koederordner mit genau einer Datei'
        foreach ($lauf in @($q, $w)) { Assert-WaechterGleich 0 ([string]$lauf.Stderr).Trim().Length ('Engine: nichts auf stderr: ' + $lauf.Stderr) }
        Assert-WaechterWahr ([string]::Equals($vorher, [Environment]::GetEnvironmentVariable($variable, 'Process'), [System.StringComparison]::Ordinal)) 'Umgebung des Testlaufs unveraendert'
    } finally {
        [Environment]::SetEnvironmentVariable($variable, $vorher, 'Process')
        $script:TestQBOrigNormPfad = $null
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Abbruch nach der Aenderung: eintrag.json vorher schon aktiv, Liste zeigt alles Wiederherstellbare, alte Eintraege nicht wiederherstellbar' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'abbruch'
        $k = $u.Kontext
        $o = $u.Ordner

        $pA = New-TestQBDatei -Ordner $o -Name 'a.txt' -Zusatz 'abbruch'
        $hA = Get-TestQBDateiHash $pA
        $fA = New-TestQBDateiFund -Pfad $pA
        $vorher = Get-TestQBEintraege -Daten $u.Daten
        $ausA = Invoke-TestQBMitAbbruch -VerlaufWirft -Skript { try { [void](Invoke-WaechterAktion -Fund $fA -Kontext $k); 'keine Ausnahme' } catch { $_.Exception.Message } }
        Assert-TestQBText ([string]$ausA) 'Test: Abbruch nach der Aenderung' 'a) Abbruch kommt beim Aufrufer an'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pA)) 'a) Datei entfernt (die Aenderung fand statt)'
        $qA = Get-TestQBNeueId -Vorher $vorher -Daten $u.Daten
        $eA = Get-TestQBEintrag $u.Daten $qA
        Assert-WaechterGleichExakt 'aktiv' ([string]$eA.Status) 'a) eintrag.json schon vor dem Loeschen aktiv'
        Assert-WaechterWahr ($eA.Wiederherstellbar -is [bool] -and [bool]$eA.Wiederherstellbar) 'a) eintrag.json wiederherstellbar'
        Assert-TestQBText ([string]$eA.Text) 'nicht mehr eingetragen' 'a) Hinweis im Eintrag'
        $lA = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qA
        Assert-WaechterWahr ($null -ne $lA) 'a) ohne -Alle in der Liste'
        Assert-WaechterWahr ([bool]$lA.Wiederherstellbar) 'a) Liste: wiederherstellbar'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qA) 'ok' 'Datei wiederhergestellt' 'a) Wiederherstellung nach dem Abbruch'
        Assert-WaechterGleichExakt $hA (Get-TestQBDateiHash $pA) 'a) Inhalt exakt zurueck'
        Assert-WaechterWahr ($null -eq (Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qA)) 'a) wiederhergestellt: nur noch mit -Alle'

        $pB = New-TestQBDatei -Ordner $o -Name 'b.txt' -Zusatz 'gesperrt'
        $hB = Get-TestQBDateiHash $pB
        $fB = New-TestQBDateiFund -Pfad $pB
        $rB = Invoke-TestQBMitAbbruch -SchreibenWirftAb 3 -Skript { Invoke-WaechterAktion -Fund $fB -Kontext $k }
        Assert-TestQBErgebnis $rB 'fehler' 'konnte nicht aktualisiert werden' 'b) letztes Schreiben gescheitert'
        Assert-WaechterGleich 3 $script:TestQBSchreibZaehler 'b) drei Schreibversuche'
        Assert-TestQBQid $rB 'b) Quarantaene-Id trotz Fehler'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pB)) 'b) Datei entfernt'
        $qB = [string]$rB.QuarantaeneId
        $eB = Get-TestQBEintrag $u.Daten $qB
        Assert-WaechterGleichExakt 'aktiv' ([string]$eB.Status) 'b) eintrag.json aktiv'
        Assert-WaechterWahr ([bool]$eB.Wiederherstellbar) 'b) eintrag.json wiederherstellbar'
        $lB = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qB
        Assert-WaechterWahr ($null -ne $lB -and [bool]$lB.Wiederherstellbar) 'b) ohne -Alle gelistet und wiederherstellbar'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qB) 'ok' 'Datei wiederhergestellt' 'b) Wiederherstellung'
        Assert-WaechterGleichExakt $hB (Get-TestQBDateiHash $pB) 'b) Inhalt exakt zurueck'

        $pC = New-TestQBDatei -Ordner $o -Name 'c.txt' -Zusatz 'liste'
        $hC = Get-TestQBDateiHash $pC
        $rC = Invoke-WaechterAktion -Fund (New-TestQBDateiFund -Pfad $pC) -Kontext $k
        Assert-TestQBErgebnis $rC 'ok' 'Datei in Quarantaene verschoben' 'c) Quarantaene'
        $qC = [string]$rC.QuarantaeneId
        $eintragPfadC = Get-TestQBEintragPfad $u.Daten $qC
        $eintragTextC = [System.IO.File]::ReadAllText($eintragPfadC, [System.Text.Encoding]::UTF8)
        $faelle = @(
            @{ Name = 'aktiv'; Aendern = { param($x) }; Standard = $true; Wh = $true },
            @{ Name = 'fehlgeschlagen, wiederherstellbar'; Aendern = { param($x) $x.Status = 'fehlgeschlagen' }; Standard = $true; Wh = $true },
            @{ Name = 'fehlgeschlagen ohne Sicherungs-Id'; Aendern = { param($x) $x.Status = 'fehlgeschlagen'; $x.SicherungsId = $null }; Standard = $false; Wh = $false },
            @{ Name = 'fehlgeschlagen, Wiederherstellbar false'; Aendern = { param($x) $x.Status = 'fehlgeschlagen'; $x.Wiederherstellbar = $false }; Standard = $false; Wh = $false },
            @{ Name = 'fehlgeschlagen, Wiederherstellbar als Text'; Aendern = { param($x) $x.Status = 'fehlgeschlagen'; $x.Wiederherstellbar = 'true' }; Standard = $false; Wh = $false },
            @{ Name = 'fehlgeschlagen, alte Ablage'; Aendern = { param($x) $x.Status = 'fehlgeschlagen'; $x.Inhalt.Datei = 'datei.quarantaene' }; Standard = $false; Wh = $false },
            @{ Name = 'aktiv, ungueltige Sicherungs-Id'; Aendern = { param($x) $x.SicherungsId = '..\s-20261206-120000-abcd' }; Standard = $true; Wh = $false },
            @{ Name = 'wiederhergestellt'; Aendern = { param($x) $x.Status = 'wiederhergestellt' }; Standard = $false; Wh = $false },
            @{ Name = 'Status mit U+202E'; Aendern = { param($x) $x.Status = ('fehlgeschlagen' + [char]0x202E) }; Standard = $false; Wh = $false }
        )
        foreach ($fall in $faelle) {
            Set-TestQBJson -Pfad $eintragPfadC -Aendern $fall.Aendern
            $lStd = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qC
            $lAlle = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k -Alle) $qC
            Assert-WaechterGleich ([bool]$fall.Standard) ($null -ne $lStd) ('c) ohne -Alle gelistet: ' + $fall.Name)
            Assert-WaechterWahr ($null -ne $lAlle) ('c) mit -Alle gelistet: ' + $fall.Name)
            Assert-WaechterGleich ([bool]$fall.Wh) ([bool]$lAlle.Wiederherstellbar) ('c) Wiederherstellbar: ' + $fall.Name)
            [System.IO.File]::WriteAllText($eintragPfadC, $eintragTextC, [System.Text.UTF8Encoding]::new($false))
        }
        Set-TestQBJson -Pfad $eintragPfadC -Aendern { param($x) $x.Status = 'fehlgeschlagen' }
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qC) 'ok' 'Datei wiederhergestellt' 'c) Wiederherstellung aus fehlgeschlagen'
        Assert-WaechterGleichExakt $hC (Get-TestQBDateiHash $pC) 'c) Inhalt exakt zurueck'

        $qAlt = 'q-20240101-0001'
        $oAlt = [System.IO.Path]::Combine($u.Daten, 'Quarantaene', $qAlt)
        [void][System.IO.Directory]::CreateDirectory($oAlt)
        $pAlt = [System.IO.Path]::Combine($o, 'alt.txt')
        $altEintrag = [ordered]@{
            QuarantaeneId = $qAlt; FundId = 'SYS-0123456789abcdef'; Titel = 'Alter Eintrag (Test)'; Modul = 'System'; Kategorie = 'Test'; Schwere = 'Hoch'
            AktionTyp = 'Datei'; Aktion = [ordered]@{ Typ = 'Datei'; Pfad = $pAlt }; Ort = $pAlt; Name = $null; Zeitpunkt = '2024-01-01T00:00:00'
            Benutzer = 'Test'; IstAdmin = $false; Status = 'aktiv'; Wiederherstellbar = $true; Sicherung = $oAlt; SicherungsId = $null
            Original = [ordered]@{ Pfad = $pAlt; Groesse = 19; Sha256 = ('0' * 64); Datei = 'datei.quarantaene' }; Text = 'alt'; Verlauf = @(); Wiederherstellung = $null
        }
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($oAlt, 'eintrag.json'), (ConvertTo-Json -InputObject $altEintrag -Depth 6), [System.Text.UTF8Encoding]::new($false))
        [System.IO.File]::WriteAllBytes([System.IO.Path]::Combine($oAlt, 'datei.quarantaene'), [byte[]](1..19))
        $lAlt = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qAlt
        Assert-WaechterWahr ($null -ne $lAlt) 'd) alter aktiver Eintrag ohne -Alle gelistet'
        Assert-WaechterFalsch ([bool]$lAlt.Wiederherstellbar) 'd) alter Eintrag nicht wiederherstellbar'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qAlt) 'fehler' 'enthaelt keine Sicherung' 'd) Wiederherstellung abgelehnt'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pAlt)) 'd) nichts geschrieben'

        $pE = New-TestQBDatei -Ordner $o -Name 'e.txt' -Zusatz 'vorher'
        $hE = Get-TestQBDateiHash $pE
        $fE = New-TestQBDateiFund -Pfad $pE
        $vorher = Get-TestQBEintraege -Daten $u.Daten
        $rE = Invoke-TestQBMitAbbruch -SchreibenWirftAb 2 -Skript { Invoke-WaechterAktion -Fund $fE -Kontext $k }
        Assert-TestQBErgebnis $rE 'fehler' 'eintrag.json gesperrt' 'e) Schreiben vor der Aenderung gescheitert'
        Assert-WaechterWahr ([string]::IsNullOrEmpty([string]$rE.QuarantaeneId)) 'e) keine Quarantaene-Id'
        Assert-WaechterGleichExakt $hE (Get-TestQBDateiHash $pE) 'e) Datei unberuehrt'
        Assert-WaechterGleich $vorher.Length (Get-TestQBEintraege -Daten $u.Daten).Length 'e) kein q-Ordner zurueckgeblieben'

        $rF = Invoke-TestQBMitAbbruch -SchreibenWirftAb 2 -OhneAufraeumen -Skript { Invoke-WaechterAktion -Fund $fE -Kontext $k }
        Assert-TestQBErgebnis $rF 'fehler' 'eintrag.json gesperrt' 'f) Schreiben vor der Aenderung gescheitert'
        Assert-WaechterGleichExakt $hE (Get-TestQBDateiHash $pE) 'f) Datei unberuehrt'
        $qF = Get-TestQBNeueId -Vorher $vorher -Daten $u.Daten
        $eF = Get-TestQBEintrag $u.Daten $qF
        Assert-WaechterGleichExakt 'fehlgeschlagen' ([string]$eF.Status) 'f) liegengebliebener Eintrag fehlgeschlagen'
        Assert-WaechterFalsch ([bool]$eF.Wiederherstellbar) 'f) liegengebliebener Eintrag nicht wiederherstellbar'
        Assert-WaechterWahr ($null -eq (Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qF)) 'f) ohne -Alle nicht gelistet'
        $lF = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k -Alle) $qF
        Assert-WaechterWahr ($null -ne $lF -and -not [bool]$lF.Wiederherstellbar) 'f) mit -Alle gelistet, nicht wiederherstellbar'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qF) 'fehler' 'existiert inzwischen wieder eine Datei' 'f) Wiederherstellung ueberschreibt nichts'
        Assert-WaechterGleichExakt $hE (Get-TestQBDateiHash $pE) 'f) Datei weiter unberuehrt'

        $s = New-TestQBSchluessel -Name 'abbruch'
        Set-TestQBWert -Schluessel $s -Name 'Updater' -Wert (Join-WaechterTestText -Teile @('C:\Test\', 'harmlos', '.exe -abbruch'))
        $bildW = Get-TestQBWertBild $s 'Updater'
        $fW = New-TestQBRegWertFund -Schluessel $s -Name 'Updater'
        $vorher = Get-TestQBEintraege -Daten $u.Daten
        $ausW = Invoke-TestQBMitAbbruch -VerlaufWirft -Skript { try { [void](Invoke-WaechterAktion -Fund $fW -Kontext $k); 'keine Ausnahme' } catch { $_.Exception.Message } }
        Assert-TestQBText ([string]$ausW) 'Test: Abbruch nach der Aenderung' 'g) Abbruch kommt beim Aufrufer an'
        Assert-WaechterWahr ($null -eq (Get-TestQBWertBild $s 'Updater')) 'g) Wert entfernt'
        $qW = Get-TestQBNeueId -Vorher $vorher -Daten $u.Daten
        Assert-WaechterGleichExakt 'aktiv' ([string](Get-TestQBEintrag $u.Daten $qW).Status) 'g) eintrag.json aktiv'
        $lW = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qW
        Assert-WaechterWahr ($null -ne $lW -and [bool]$lW.Wiederherstellbar) 'g) ohne -Alle gelistet und wiederherstellbar'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qW) 'ok' 'wiederhergestellt' 'g) Wiederherstellung'
        Assert-WaechterGleichExakt $bildW (Get-TestQBWertBild $s 'Updater') 'g) Wert exakt zurueck'

        $script:QuarantaeneProjektVorschauFunktion = 'Get-TestQBBereinigungVorschau'
        $script:QuarantaeneProjektBereinigungFunktion = 'Invoke-TestQBBereinigung'
        $projekt = [System.IO.Path]::Combine($o, 'projekt')
        [void][System.IO.Directory]::CreateDirectory($projekt)
        $pH = [System.IO.Path]::Combine($projekt, 'config.txt')
        [System.IO.File]::WriteAllLines($pH, [string[]]@('zeile1', 'BOESE', 'zeile3'))
        $hH = Get-TestQBDateiHash $pH
        $fH = New-TestQBBereinigungFund -Pfad $pH
        $vorher = Get-TestQBEintraege -Daten $u.Daten
        $ausH = Invoke-TestQBMitAbbruch -VerlaufWirft -Skript { try { [void](Invoke-WaechterAktion -Fund $fH -Kontext $k); 'keine Ausnahme' } catch { $_.Exception.Message } }
        Assert-TestQBText ([string]$ausH) 'Test: Abbruch nach der Aenderung' 'h) Abbruch nach der Bereinigung'
        Assert-WaechterGleich 2 ([System.IO.File]::ReadAllLines($pH)).Length 'h) Datei bereinigt'
        $qH = Get-TestQBNeueId -Vorher $vorher -Daten $u.Daten
        $eH = Get-TestQBEintrag $u.Daten $qH
        Assert-WaechterGleichExakt 'aktiv' ([string]$eH.Status) 'h) eintrag.json aktiv'
        Assert-WaechterWahr ([string]$eH.SicherungsId -cmatch '^s-[0-9]{8}-[0-9]{6}-[0-9a-f]{4}\z') 'h) Sicherungs-Id eingetragen'
        $lH = Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qH
        Assert-WaechterWahr ($null -ne $lH -and [bool]$lH.Wiederherstellbar) 'h) ohne -Alle gelistet und wiederherstellbar'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qH) 'ok' 'Originaldatei wiederhergestellt' 'h) Wiederherstellung'
        Assert-WaechterGleichExakt $hH (Get-TestQBDateiHash $pH) 'h) Original exakt'
        $rH2 = Invoke-TestQBMitAbbruch -SchreibenWirftAb 3 -Skript { Invoke-WaechterAktion -Fund (New-TestQBBereinigungFund -Pfad $pH) -Kontext $k }
        Assert-TestQBErgebnis $rH2 'fehler' 'konnte nicht aktualisiert werden' 'h) letztes Schreiben gescheitert'
        Assert-WaechterGleich 3 $script:TestQBSchreibZaehler 'h) drei Schreibversuche'
        $qH2 = [string]$rH2.QuarantaeneId
        Assert-WaechterGleichExakt 'aktiv' ([string](Get-TestQBEintrag $u.Daten $qH2).Status) 'h) eintrag.json aktiv (nach der Bereinigung geschrieben)'
        Assert-WaechterWahr ($null -ne (Get-TestQBListenEintrag @(Get-WaechterQuarantaeneListe -Kontext $k) $qH2)) 'h) ohne -Alle gelistet'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qH2) 'ok' 'Originaldatei wiederhergestellt' 'h) Wiederherstellung nach gescheitertem Schreiben'
        Assert-WaechterGleichExakt $hH (Get-TestQBDateiHash $pH) 'h) Original exakt (2)'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s }
        Remove-TestQBUmgebung $u
    }
}

Register-WaechterTest -Gruppe 'QuarantaeneBericht' -Name 'Schluesselname mit Leerzeichen am Ende: Wert und Schluessel nur mit Trenner am Ende, Ablage rundlauffest, exakt zurueck, Nachbar ohne Leerzeichen unberuehrt' -Skript {
    $u = $null; $s = $null
    try {
        $u = New-TestQBUmgebung -Name 'leer'
        $k = $u.Kontext
        $s = New-TestQBSchluessel -Name 'leer'
        $sLeer = $s + '\Leer '
        $sNachbar = $s + '\Leer'
        $text = Join-WaechterTestText -Teile @('C:\Test\', 'harmlos', '.exe -leer')
        foreach ($schl in @($sLeer, $sNachbar)) { Set-TestQBWert -Schluessel $schl -Name 'Updater' -Wert $text }
        Set-TestQBWert -Schluessel $sLeer -Name 'Bleibt' -Wert 'bleibt'
        $bildLeer = Get-TestQBBaumBild $sLeer
        $bildNachbar = Get-TestQBBaumBild $sNachbar
        Assert-WaechterFalsch ([string]::Equals($bildLeer, $bildNachbar, [System.StringComparison]::Ordinal)) 'zwei verschiedene Schluessel'

        Assert-WaechterWahr ($null -eq (Get-QuarantaeneRegZiel $sLeer)) 'a) ohne Trenner am Ende kein Ziel'
        Assert-TestQBText (Get-QuarantaeneRegPfadFehler $sLeer) 'nicht eindeutig' 'a) Meldung ohne Trenner'
        $z = Get-QuarantaeneRegZiel ($sLeer + '\')
        Assert-WaechterWahr ($null -ne $z) 'a) mit Trenner am Ende eindeutig'
        Assert-WaechterGleichExakt (Get-TestQBUnterpfad $sLeer) ([string]$z.Unterpfad) 'a) Unterpfad mit Leerzeichen am Ende'
        Assert-WaechterGleichExakt ($sLeer + '\') ([string]$z.PsPfad) 'a) PsPfad mit Trenner am Ende'
        $zRund = Get-QuarantaeneRegZiel ([string]$z.PsPfad)
        Assert-WaechterWahr ($null -ne $zRund -and [string]::Equals([string]$zRund.Unterpfad, [string]$z.Unterpfad, [System.StringComparison]::Ordinal)) 'a) Rundlauf ueber PsPfad'

        $fOhne = New-TestQBRegWertFund -Schluessel $sLeer -Name 'Updater'
        Assert-TestQBErgebnis (Invoke-WaechterAktion -Fund $fOhne -Kontext $k) 'fehler' 'nicht eindeutig' 'b) ohne Trenner keine Aktion'
        Assert-WaechterGleichExakt $bildLeer (Get-TestQBBaumBild $sLeer) 'b) ohne Trenner nichts geaendert'
        $r = Invoke-WaechterAktion -Fund (New-TestQBRegWertFund -Schluessel ($sLeer + '\') -Name 'Updater') -Kontext $k
        Assert-TestQBErgebnis $r 'ok' 'entfernt' 'b) Wert entfernt'
        $qW = [string]$r.QuarantaeneId
        Assert-WaechterWahr ($null -eq (Get-TestQBWertBild $sLeer 'Updater')) 'b) Wert in "Leer " entfernt'
        Assert-WaechterGleichExakt 'bleibt' (Get-TestQBWertText -Schluessel $sLeer -Name 'Bleibt') 'b) anderer Wert bleibt'
        Assert-WaechterGleichExakt $bildNachbar (Get-TestQBBaumBild $sNachbar) 'b) Nachbar "Leer" unberuehrt'
        Assert-WaechterGleichExakt ($sLeer + '\') ([string](Get-TestQBSicherung $u.Daten $qW).Original.Schluessel) 'b) Ablage mit Trenner am Ende'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qW) 'ok' 'wiederhergestellt' 'b) Wiederherstellung'
        Assert-WaechterGleichExakt $bildLeer (Get-TestQBBaumBild $sLeer) 'b) Schluessel "Leer " exakt wie vorher'
        Assert-WaechterGleichExakt $bildNachbar (Get-TestQBBaumBild $sNachbar) 'b) Nachbar weiter unberuehrt'

        $sBaum = $s + '\Baum '
        $sBaumNachbar = $s + '\Baum'
        Set-TestQBWert -Schluessel $sBaum -Name '' -Wert 'Standard'
        Set-TestQBWert -Schluessel ($sBaum + '\unter ') -Name 'A' -Wert 'a'
        Set-TestQBWert -Schluessel $sBaumNachbar -Name 'A' -Wert 'koeder'
        $bildBaum = Get-TestQBBaumBild $sBaum
        $bildBaumNachbar = Get-TestQBBaumBild $sBaumNachbar
        $fS = New-TestQBFund -Aktion (New-WaechterAktion -Typ RegistrySchluessel -Schluessel ($sBaum + '\')) -Ort ($sBaum + '\') `
            -Daten @{ SchluesselHash = (Get-TestQBSchluesselHash ($sBaum + '\')) } -Titel 'Registry-Schluessel mit Leerzeichen am Ende (Test)'
        $rS = Invoke-WaechterAktion -Fund $fS -Kontext $k
        Assert-TestQBErgebnis $rS 'ok' '(2 Schluessel, 2 Werte gesichert' 'c) Schluessel entfernt'
        $qS = [string]$rS.QuarantaeneId
        Assert-WaechterFalsch (Test-TestQBSchluesselDa $sBaum) 'c) "Baum " entfernt'
        Assert-WaechterGleichExakt $bildBaumNachbar (Get-TestQBBaumBild $sBaumNachbar) 'c) Koeder "Baum" unberuehrt'
        $sicherungS = Get-TestQBSicherung $u.Daten $qS
        Assert-WaechterGleichExakt ($sBaum + '\') ([string]$sicherungS.Original.Schluessel) 'c) Ablage mit Trenner am Ende'
        Assert-WaechterGleichExakt ($sBaum + '\') ([string]$sicherungS.Original.Sicherung.Schluessel) 'c) Baum-Sicherung mit Trenner am Ende'
        Assert-TestQBErgebnis (Invoke-WaechterWiederherstellung -Kontext $k -QuarantaeneId $qS) 'ok' 'wiederhergestellt (2 Schluessel)' 'c) Wiederherstellung'
        Assert-WaechterGleichExakt $bildBaum (Get-TestQBBaumBild $sBaum) 'c) Baum exakt zurueck'
        Assert-WaechterGleichExakt $bildBaumNachbar (Get-TestQBBaumBild $sBaumNachbar) 'c) Koeder weiter unberuehrt'
    } finally {
        if ($null -ne $s) { Remove-TestQBSchluessel $s }
        Remove-TestQBUmgebung $u
    }
}
