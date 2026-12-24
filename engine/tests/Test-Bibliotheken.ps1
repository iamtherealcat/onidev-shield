function New-TestBibliothekenUmgebung {
    $w = New-WaechterTestOrdner -Name 'B'
    $d = [System.IO.Path]::Combine($w, 'd')
    [void][System.IO.Directory]::CreateDirectory($d)
    return @{ Wurzel = $w; Daten = $d }
}

function Test-TestBibliothekenFixturePfad {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $o = [System.StringComparison]::Ordinal
    $fixtures = [System.IO.Path]::Combine($script:TestOrdner, 'fixtures').TrimEnd('\') + '\'
    if ($Pfad -cnotmatch '^[A-Za-z]:\\') { return $false }
    if ($Pfad.IndexOf('\..\', $o) -ge 0 -or $Pfad.IndexOf('\.\', $o) -ge 0 -or $Pfad.EndsWith('\..', $o) -or $Pfad.EndsWith('\.', $o)) { return $false }
    return $Pfad.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)
}

function Write-TestBibliothekenBytes {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes, [switch]$Exakt)
    $pfad = $Ordner.TrimEnd([char]'\') + '\' + $Name
    if (-not (Test-TestBibliothekenFixturePfad -Pfad $pfad)) { throw ('Testdatei ausserhalb von tests\fixtures: ' + $pfad) }
    $ordnerTeil = $pfad.Substring(0, $pfad.LastIndexOf([char]'\'))
    if ($Exakt) {
        [void][System.IO.Directory]::CreateDirectory('\\?\' + $ordnerTeil)
        [System.IO.File]::WriteAllBytes('\\?\' + $pfad, $Bytes)
    } else {
        if (-not [string]::Equals([System.IO.Path]::GetFullPath($pfad), $pfad, [System.StringComparison]::Ordinal)) { throw ('.NET wuerde den Pfad veraendern (dann -Exakt): ' + $pfad) }
        [void][System.IO.Directory]::CreateDirectory($ordnerTeil)
        [System.IO.File]::WriteAllBytes($pfad, $Bytes)
    }
    return $pfad
}

function ConvertTo-TestBibliothekenBytes {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [ValidateSet('UTF8', 'UTF8BOM', 'UTF16LE')][string]$Kodierung = 'UTF8')
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $enc = New-Object System.Text.UTF8Encoding($false)
    if ([string]::Equals($Kodierung, 'UTF8BOM', $oic)) { $enc = New-Object System.Text.UTF8Encoding($true) }
    elseif ([string]::Equals($Kodierung, 'UTF16LE', $oic)) { $enc = New-Object System.Text.UnicodeEncoding($false, $true) }
    $vor = $enc.GetPreamble()
    $inhalt = $enc.GetBytes($Text)
    $alle = [byte[]]::new($vor.Length + $inhalt.Length)
    [Array]::Copy($vor, 0, $alle, 0, $vor.Length)
    [Array]::Copy($inhalt, 0, $alle, $vor.Length, $inhalt.Length)
    return ,$alle
}

function ConvertTo-TestBibliothekenRohBytes {
    param([Parameter(Mandatory = $true)][object[]]$Teile)
    $l = [System.Collections.Generic.List[byte]]::new()
    foreach ($t in $Teile) {
        if ($t -is [string]) {
            foreach ($c in $t.ToCharArray()) { if ([int]$c -gt 127) { throw 'ConvertTo-TestBibliothekenRohBytes: nur ASCII-Text' }; $l.Add([byte][int]$c) }
        } else { $l.Add([byte][int]$t) }
    }
    return ,$l.ToArray()
}

function Write-TestBibliothekenText {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string[]]$Zeilen, [ValidateSet('UTF8', 'UTF8BOM', 'UTF16LE')][string]$Kodierung = 'UTF8', [switch]$Exakt)
    $text = ($Zeilen -join "`r`n") + "`r`n"
    return (Write-TestBibliothekenBytes -Ordner $Ordner -Name $Name -Bytes (ConvertTo-TestBibliothekenBytes -Text $text -Kodierung $Kodierung) -Exakt:$Exakt)
}

function Get-TestBibliothekenPngBytes {
    $bytes = [byte[]]::new(120)
    $kopf = [byte[]]@(0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52)
    [Array]::Copy($kopf, $bytes, $kopf.Length)
    return ,$bytes
}

function New-TestBibliothekenPeBytes {
    param(
        [string[]]$Sektionen = @('.text', '.rdata'),
        [int]$CodeGroesse = 512,
        [ValidateSet('Null', 'Muster', 'Zufall')][string]$Code = 'Null',
        [string[]]$Importe,
        [string]$Pdb,
        [switch]$Net,
        [switch]$Dll,
        [string[]]$Texte,
        [string[]]$Utf16Texte
    )
    $ascii = [System.Text.Encoding]::ASCII
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $codeRoh = [int]([Math]::Ceiling($CodeGroesse / 512.0) * 512)
    $datenVa = 4096 + [int]([Math]::Ceiling($codeRoh / 4096.0) * 4096)
    $datenOffset = 1024 + $codeRoh
    $importRva = 0; $debugRva = 0; $clrRva = 0
    $ds = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ds)
    $daten = $null
    try {
        $namen = [System.Collections.Generic.List[string]]::new()
        foreach ($x in @($Importe)) { if (-not [string]::IsNullOrEmpty($x)) { $namen.Add($x) } }
        if ($namen.Count -gt 0) {
            $iltOff = 40
            $pos = $iltOff + 8 * ($namen.Count + 1)
            $hn = [System.Collections.Generic.List[int]]::new()
            foreach ($n in $namen) { $hn.Add($pos); $len = 3 + $n.Length; if (($len % 2) -ne 0) { $len++ }; $pos += $len }
            $dllOff = $pos
            $bw.Write([uint32]($datenVa + $iltOff)); $bw.Write([uint32]0); $bw.Write([uint32]0)
            $bw.Write([uint32]($datenVa + $dllOff)); $bw.Write([uint32]($datenVa + $iltOff))
            $bw.Write([byte[]]::new(20))
            foreach ($h in $hn) { $bw.Write([uint64]($datenVa + $h)) }
            $bw.Write([uint64]0)
            foreach ($n in $namen) {
                $bw.Write([uint16]0); $bw.Write($ascii.GetBytes($n)); $bw.Write([byte]0)
                if (((3 + $n.Length) % 2) -ne 0) { $bw.Write([byte]0) }
            }
            $bw.Write($ascii.GetBytes('kernel32.dll')); $bw.Write([byte]0)
            $importRva = $datenVa
        }
        if (-not [string]::IsNullOrEmpty($Pdb)) {
            $bw.Flush()
            while (($ds.Position % 4) -ne 0) { $bw.Write([byte]0); $bw.Flush() }
            $debugOff = [int]$ds.Position
            $pdbBytes = [System.Text.Encoding]::UTF8.GetBytes($Pdb)
            $rsdsOff = $debugOff + 28
            $bw.Write([uint32]0); $bw.Write([uint32]0); $bw.Write([uint32]0)
            $bw.Write([uint32]2); $bw.Write([uint32](24 + $pdbBytes.Length + 1))
            $bw.Write([uint32]($datenVa + $rsdsOff)); $bw.Write([uint32]($datenOffset + $rsdsOff))
            $bw.Write($ascii.GetBytes('RSDS')); $bw.Write([byte[]](1..16)); $bw.Write([uint32]1)
            $bw.Write($pdbBytes); $bw.Write([byte]0)
            $debugRva = $datenVa + $debugOff
        }
        if ($Net) {
            $bw.Flush()
            while (($ds.Position % 4) -ne 0) { $bw.Write([byte]0); $bw.Flush() }
            $clrRva = $datenVa + [int]$ds.Position
            $bw.Write([uint32]72); $bw.Write([byte[]]::new(68))
        }
        foreach ($x in @($Texte)) { if (-not [string]::IsNullOrEmpty($x)) { $bw.Write($ascii.GetBytes($x)); $bw.Write([byte]0) } }
        foreach ($x in @($Utf16Texte)) { if (-not [string]::IsNullOrEmpty($x)) { $bw.Write([System.Text.Encoding]::Unicode.GetBytes($x)); $bw.Write([uint16]0) } }
        $bw.Write([byte[]]::new(16))
        $bw.Flush()
        $daten = $ds.ToArray()
    } finally { $bw.Dispose() }
    $codeBytes = [byte[]]::new($CodeGroesse)
    if ([string]::Equals($Code, 'Muster', $oic)) { for ($i = 0; $i -lt $CodeGroesse; $i++) { $codeBytes[$i] = [byte]($i % 23) } }
    elseif ([string]::Equals($Code, 'Zufall', $oic)) { (New-Object System.Random(4711)).NextBytes($codeBytes) }
    $datenRoh = [int]([Math]::Ceiling($daten.Length / 512.0) * 512)
    $b = [byte[]]::new(1024 + $codeRoh + $datenRoh)
    $b[0] = 0x4D; $b[1] = 0x5A
    [BitConverter]::GetBytes([int]128).CopyTo($b, 60)
    $b[128] = 0x50; $b[129] = 0x45
    [BitConverter]::GetBytes([uint16]34404).CopyTo($b, 132)
    [BitConverter]::GetBytes([uint16]2).CopyTo($b, 134)
    [BitConverter]::GetBytes([uint16]240).CopyTo($b, 148)
    $merkmale = 34; if ($Dll) { $merkmale = $merkmale -bor 8192 }
    [BitConverter]::GetBytes([uint16]$merkmale).CopyTo($b, 150)
    [BitConverter]::GetBytes([uint16]523).CopyTo($b, 152)
    [BitConverter]::GetBytes([uint32]$codeRoh).CopyTo($b, 156)
    [BitConverter]::GetBytes([uint32]4096).CopyTo($b, 168)
    [BitConverter]::GetBytes([uint32]4096).CopyTo($b, 172)
    [BitConverter]::GetBytes([long]5368709120).CopyTo($b, 176)
    [BitConverter]::GetBytes([uint32]4096).CopyTo($b, 184)
    [BitConverter]::GetBytes([uint32]512).CopyTo($b, 188)
    [BitConverter]::GetBytes([uint16]6).CopyTo($b, 192)
    [BitConverter]::GetBytes([uint16]6).CopyTo($b, 200)
    [BitConverter]::GetBytes([uint32]($datenVa + [int]([Math]::Ceiling($daten.Length / 4096.0) * 4096))).CopyTo($b, 208)
    [BitConverter]::GetBytes([uint32]1024).CopyTo($b, 212)
    [BitConverter]::GetBytes([uint16]3).CopyTo($b, 220)
    [BitConverter]::GetBytes([uint32]16).CopyTo($b, 260)
    if ($importRva -gt 0) { [BitConverter]::GetBytes([uint32]$importRva).CopyTo($b, 272); [BitConverter]::GetBytes([uint32]40).CopyTo($b, 276) }
    if ($debugRva -gt 0) { [BitConverter]::GetBytes([uint32]$debugRva).CopyTo($b, 312); [BitConverter]::GetBytes([uint32]28).CopyTo($b, 316) }
    if ($clrRva -gt 0) { [BitConverter]::GetBytes([uint32]$clrRva).CopyTo($b, 376); [BitConverter]::GetBytes([uint32]72).CopyTo($b, 380) }
    for ($s = 0; $s -lt 2; $s++) {
        $name = '.text'; if ($s -eq 1) { $name = '.rdata' }
        if ($s -lt $Sektionen.Length -and -not [string]::IsNullOrEmpty($Sektionen[$s])) { $name = $Sektionen[$s] }
        $nb = $ascii.GetBytes($name)
        [Array]::Copy($nb, 0, $b, 392 + 40 * $s, [Math]::Min(8, $nb.Length))
    }
    [BitConverter]::GetBytes([uint32]$CodeGroesse).CopyTo($b, 400)
    [BitConverter]::GetBytes([uint32]4096).CopyTo($b, 404)
    [BitConverter]::GetBytes([uint32]$codeRoh).CopyTo($b, 408)
    [BitConverter]::GetBytes([uint32]1024).CopyTo($b, 412)
    [BitConverter]::GetBytes([uint32]1610612768).CopyTo($b, 428)
    [BitConverter]::GetBytes([uint32]$daten.Length).CopyTo($b, 440)
    [BitConverter]::GetBytes([uint32]$datenVa).CopyTo($b, 444)
    [BitConverter]::GetBytes([uint32]$datenRoh).CopyTo($b, 448)
    [BitConverter]::GetBytes([uint32]$datenOffset).CopyTo($b, 452)
    [BitConverter]::GetBytes([uint32]1073741888).CopyTo($b, 468)
    [Array]::Copy($codeBytes, 0, $b, 1024, $CodeGroesse)
    [Array]::Copy($daten, 0, $b, $datenOffset, $daten.Length)
    return ,$b
}

function Get-TestBibliothekenArchivKopf {
    param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][long]$Groesse)
    $text = $Name.PadRight(16) + '0'.PadRight(12) + '0'.PadRight(6) + '0'.PadRight(6) + '644'.PadRight(8) + ([string]$Groesse).PadRight(10)
    $k = [System.Text.Encoding]::ASCII.GetBytes($text)
    $erg = [byte[]]::new(60)
    [Array]::Copy($k, $erg, 58)
    $erg[58] = 0x60; $erg[59] = 0x0A
    return ,$erg
}

function New-TestBibliothekenArchivBytes {
    param([Parameter(Mandatory = $true)][object[]]$Mitglieder)
    $ascii = [System.Text.Encoding]::ASCII
    $ms = New-Object System.IO.MemoryStream
    try {
        $sig = $ascii.GetBytes("!<arch>`n")
        $ms.Write($sig, 0, $sig.Length)
        $lang = New-Object System.Text.StringBuilder
        $verweis = @{}
        foreach ($m in $Mitglieder) { if ($m.Name.Length -gt 15) { $verweis[$m.Name] = '/' + $lang.Length; [void]$lang.Append($m.Name + "/`n") } }
        $liste = [System.Collections.Generic.List[object]]::new()
        if ($lang.Length -gt 0) { $liste.Add(@{ Kopf = '//'; Bytes = $ascii.GetBytes($lang.ToString()) }) }
        foreach ($m in $Mitglieder) {
            $kn = $m.Name + '/'
            if ($verweis.ContainsKey($m.Name)) { $kn = $verweis[$m.Name] }
            $liste.Add(@{ Kopf = $kn; Bytes = [byte[]]$m.Bytes })
        }
        foreach ($e in $liste) {
            $k = Get-TestBibliothekenArchivKopf -Name $e.Kopf -Groesse $e.Bytes.Length
            $ms.Write($k, 0, 60)
            $ms.Write($e.Bytes, 0, $e.Bytes.Length)
            if (($e.Bytes.Length % 2) -ne 0) { $ms.WriteByte(0x0A) }
        }
        return ,$ms.ToArray()
    } finally { $ms.Dispose() }
}

function Get-TestBibliothekenTeile {
    $ps = Join-WaechterTestText @('power', 'shell')
    return @{
        Konsole     = (Join-WaechterTestText @('con', 'host.exe --head', 'less ', $ps, '.exe -Command Write-Output test'))
        Versteckt   = (Join-WaechterTestText @($ps, ' -NoProfile -Window', 'Style Hid', 'den -Command "Write-Output test"'))
        Schwach     = (Join-WaechterTestText @('silentprocess', 'exit'))
        Importe     = [string[]]@((Join-WaechterTestText @('Open', 'Process')), (Join-WaechterTestText @('VirtualAlloc', 'Ex')), (Join-WaechterTestText @('WriteProcess', 'Memory')))
        Thread      = (Join-WaechterTestText @('CreateRemote', 'Thread'))
        Download    = (Join-WaechterTestText @('<Down', 'loadFile SourceUrl="$(Quelle)" DestinationFolder="$(Ziel)" />'))
        Inline      = (Join-WaechterTestText @('<UsingTask TaskName="T" TaskFactory="Code', 'TaskFactory" AssemblyFile="$(Pfad)"><Task><Code Type="Fragment" Language="cs">System.Diagnostics.Process.', 'Start("cmd.exe", "/c echo test");</Code></Task></UsingTask>'))
        KindProzess = (Join-WaechterTestText @('child_', 'process'))
    }
}

function Get-TestBibliothekenNuGetConfig {
    param([Parameter(Mandatory = $true)][object[]]$Quellen, [object[]]$Zugaenge, [string[]]$Abgeschaltet)
    $z = [System.Collections.Generic.List[string]]::new()
    $z.Add('<?xml version="1.0" encoding="utf-8"?>'); $z.Add('<configuration>'); $z.Add('  <packageSources>')
    foreach ($q in $Quellen) { $z.Add('    <add key="' + $q.N + '" value="' + $q.W + '" />') }
    $z.Add('  </packageSources>')
    if ($null -ne $Abgeschaltet -and $Abgeschaltet.Count -gt 0) {
        $z.Add('  <disabledPackageSources>')
        foreach ($a in $Abgeschaltet) { $z.Add('    <add key="' + $a + '" value="true" />') }
        $z.Add('  </disabledPackageSources>')
    }
    if ($null -ne $Zugaenge -and $Zugaenge.Count -gt 0) {
        $z.Add('  <packageSourceCredentials>')
        foreach ($c in $Zugaenge) {
            $z.Add('    <' + $c.N + '>'); $z.Add('      <add key="Username" value="tester" />')
            $z.Add('      <add key="ClearTextPassword" value="' + $c.W + '" />'); $z.Add('    </' + $c.N + '>')
        }
        $z.Add('  </packageSourceCredentials>')
    }
    $z.Add('</configuration>')
    return [string[]]$z.ToArray()
}

function Get-TestBibliothekenNetzFormen {
    param([Parameter(Mandatory = $true)][string]$Laufwerk)
    return [string[]]@('\\server.invalid\freigabe\pakete', '//server.invalid/x', '\\?\UNC\server.invalid\x', ($Laufwerk + ':\pakete'),
        ('\\?\' + $Laufwerk + ':\pakete'), '\\server.invalid@SSL\DavWWWRoot\x', 'file://server.invalid/x', '\\203.0.113.7\freigabe')
}

function New-TestBibliothekenJunction {
    param([Parameter(Mandatory = $true)][string]$Link, [Parameter(Mandatory = $true)][string]$Ziel)
    foreach ($x in @($Link, $Ziel)) {
        if (-not (Test-TestBibliothekenFixturePfad -Pfad ([System.IO.Path]::GetFullPath($x)))) { throw ('Junction ausserhalb von tests\fixtures: ' + $x) }
        if ($x.IndexOfAny([char[]]@([char]34, [char]'&', [char]'^', [char]'%', [char]'|', [char]'<', [char]'>')) -ge 0) { throw ('Zeichen im Pfad, das cmd.exe deutet: ' + $x) }
    }
    if ([System.IO.Directory]::Exists($Link) -or [System.IO.File]::Exists($Link)) { throw ('Link gibt es schon: ' + $Link) }
    $ausgabe = & cmd.exe /d /c ('mklink /J "' + $Link + '" "' + $Ziel + '" 2>&1')
    $ok = [System.IO.Directory]::Exists($Link) -and (([int][System.IO.File]::GetAttributes($Link) -band 0x400) -ne 0)
    if (-not $ok) { throw ('mklink /J fehlgeschlagen: ' + (@($ausgabe) -join ' ')) }
}

function Remove-TestBibliothekenJunction {
    param([Parameter(Mandatory = $true)][string]$Link)
    if (-not (Test-TestBibliothekenFixturePfad -Pfad $Link)) { throw ('Junction ausserhalb von tests\fixtures: ' + $Link) }
    if (-not [System.IO.Directory]::Exists($Link)) { return }
    if (([int][System.IO.File]::GetAttributes($Link) -band 0x400) -eq 0) { throw ('Kein Verweis: ' + $Link) }
    [System.IO.Directory]::Delete($Link, $false)
}

function Set-TestBibliothekenUmgebung {
    param([Parameter(Mandatory = $true)][hashtable]$Werte)
    $alt = @{}
    foreach ($n in @($Werte.Keys)) {
        if (-not ([string]$n).StartsWith('WAECHTER_TEST_BIB_', [System.StringComparison]::Ordinal)) { throw ('Nur WAECHTER_TEST_BIB_*: ' + $n) }
        $alt[$n] = [Environment]::GetEnvironmentVariable($n, 'Process')
        [Environment]::SetEnvironmentVariable($n, $Werte[$n], 'Process')
    }
    return $alt
}

function Restore-TestBibliothekenUmgebung {
    param([AllowNull()][hashtable]$Werte)
    if ($null -eq $Werte) { return }
    foreach ($n in @($Werte.Keys)) { [Environment]::SetEnvironmentVariable($n, $Werte[$n], 'Process') }
}

function Restore-TestBibliothekenPruefFehler {
    param([Parameter(Mandatory = $true)][int]$Vorher)
    while ($script:WaechterPruefFehler.Count -gt $Vorher) { $script:WaechterPruefFehler.RemoveAt($script:WaechterPruefFehler.Count - 1) }
}

function Set-TestBibliothekenHaken {
    $script:BibliothekenDefenderPfadTest = ''
    $script:BibliothekenDefenderAusgabeTest = $null
    $script:BibliothekenDefenderExitTest = 2
    $script:BibliothekenDefenderAufrufe.Clear()
    $script:BibliothekenNuGetBenutzerPfadTest = ''
    $script:BibliothekenPythonOrteTest = [string[]]@()
    $script:BibliothekenSchadHashes = @()
    $script:BibliothekenMaxSignaturPruefungen = 100
    $script:BibliothekenMaxPthBytes = 8MB
    $script:BibliothekenWurzelHinweise.Clear()
    Clear-WaechterNetzwerkCache
}

function Reset-TestBibliothekenHaken {
    Set-TestBibliothekenHaken
    $script:BibliothekenDefenderPfadTest = $null
    $script:BibliothekenNuGetBenutzerPfadTest = $null
    $script:BibliothekenPythonOrteTest = $null
}

function New-TestBibliothekenKontext {
    param([Parameter(Mandatory = $true)]$Umgebung, [string[]]$Bibliotheken, [string[]]$Projekte, [switch]$MitDefender)
    $k = New-WaechterKontext -Modus KomplettScan -DatenOrdner $Umgebung.Daten -KeineFragen -OhneStandardProjekte -MitDefender:$MitDefender
    $b = [System.Collections.Generic.List[string]]::new()
    foreach ($x in @($Bibliotheken)) { if (-not [string]::IsNullOrEmpty($x)) { $b.Add($x) } }
    $p = [System.Collections.Generic.List[string]]::new()
    foreach ($x in @($Projekte)) { if (-not [string]::IsNullOrEmpty($x)) { $p.Add($x) } }
    $k.BibliotheksWurzeln = [string[]]$b.ToArray()
    $k.ProjektPfade = [string[]]$p.ToArray()
    return $k
}

function New-TestBibliothekenSignatur {
    param([string]$Pfad = '', [string]$Status = 'Unsigniert', [string]$Cn, [string]$Aussteller, [switch]$Microsoft, [switch]$Bekannt)
    $gueltig = [string]::Equals($Status, 'Gueltig', [System.StringComparison]::Ordinal)
    $signierer = $null; $ausst = $null; $typ = $null
    if (-not [string]::IsNullOrEmpty($Cn)) { $signierer = 'CN=' + $Cn; $ausst = $signierer; $typ = 'Authenticode' }
    if (-not [string]::IsNullOrEmpty($Aussteller)) { $ausst = 'CN=' + $Aussteller }
    return [pscustomobject]@{ Pfad = $Pfad; Status = $Status; StatusRoh = $Status; Signierer = $signierer; SigniererCN = $Cn; Aussteller = $ausst; Typ = $typ
        IstMicrosoft = ($gueltig -and [bool]$Microsoft); IstBekannt = ($gueltig -and ([bool]$Bekannt -or [bool]$Microsoft)); IstGueltig = $gueltig
        NichtGeprueft = $false; Grund = $null }
}

function Invoke-TestBibliothekenLauf {
    param([Parameter(Mandatory = $true)]$Kontext, [hashtable]$Signaturen, [switch]$EchteSignatur)
    if ($null -eq $script:BibliothekenNuGetBenutzerPfadTest -or $null -eq $script:BibliothekenPythonOrteTest -or $null -eq $script:BibliothekenDefenderPfadTest) { throw 'Test-Haken nicht gesetzt (Set-TestBibliothekenHaken).' }
    if ($Kontext.MitDefender -and ([string]$script:BibliothekenDefenderPfadTest).Length -gt 0 -and $null -eq $script:BibliothekenDefenderAusgabeTest) { throw 'Defender-Lauf ohne Beispielausgabe verweigert.' }
    $tbLog = [System.Collections.Generic.List[object]]::new()
    $tbUhr = [System.Diagnostics.Stopwatch]::StartNew()
    $tbGepruefteSignaturen = [System.Collections.Generic.List[string]]::new()
    $tbSigNamen = $Signaturen
    $tbSigEcht = [bool]$EchteSignatur
    $tbOrigSignatur = ${function:Get-WaechterSignatur}
    function Write-WaechterStatus {
        [CmdletBinding()]
        param([Parameter(Mandatory = $true, Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][ValidateSet('Info', 'Ok', 'Warnung', 'Fehler', 'Schritt', 'Detail', 'Fortschritt')][string]$Typ = 'Info', [Nullable[int]]$Prozent = $null, [switch]$Erzwingen)
        $tbLog.Add([pscustomobject]@{ Typ = $Typ; Text = $Text; Prozent = $Prozent; Erzwingen = [bool]$Erzwingen; Ms = $tbUhr.ElapsedMilliseconds })
    }
    function Get-WaechterSignatur {
        param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [switch]$AuchSkripte)
        $tbGepruefteSignaturen.Add($Pfad)
        if ($tbSigEcht) { return (& $tbOrigSignatur -Pfad $Pfad -AuchSkripte:$AuchSkripte) }
        $name = $Pfad.Substring($Pfad.LastIndexOf([char]'\') + 1)
        if ($null -ne $tbSigNamen -and $tbSigNamen.ContainsKey($name)) { return $tbSigNamen[$name] }
        return (New-TestBibliothekenSignatur -Pfad $Pfad -Status 'Unsigniert')
    }
    $vorherModul = $script:WaechterAktuellesModul
    $script:WaechterAktuellesModul = 'Bibliotheken'
    $funde = $null
    try { $funde = @(Invoke-WaechterBibliotheken -Kontext $Kontext) }
    finally { $script:WaechterAktuellesModul = $vorherModul }
    foreach ($f in $funde) {
        Assert-WaechterFund $f 'Bibliotheken'
        Assert-WaechterWahr (([string]$f.Id).StartsWith('BIB-', [System.StringComparison]::Ordinal)) ('Id mit BIB-: ' + $f.Kategorie)
        if ([string]::Equals([string]$f.Schwere, 'Info', [System.StringComparison]::Ordinal)) { Assert-WaechterGleichExakt 'Keine' ([string]$f.Aktion.Typ) ('Info ohne Aktion: ' + $f.Kategorie) }
    }
    return @{ Funde = $funde; Log = $tbLog; Statistik = $script:BibliothekenLetzterLauf; Signaturen = $tbGepruefteSignaturen; Kontext = $Kontext }
}

function New-TestBibliothekenSpeicherDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][long]$Laenge)
    $i = $Pfad.LastIndexOf([char]'\')
    $name = $Pfad.Substring($i + 1)
    $ordner = $Pfad.Substring(0, $i)
    $endung = ''
    $j = $name.LastIndexOf([char]'.')
    if ($j -ge 0) { $endung = $name.Substring($j) }
    return [pscustomobject]@{ FullName = $Pfad; Name = $name; Extension = $endung; Length = $Laenge; DirectoryName = $ordner
        Directory = [System.IO.DirectoryInfo]::new($ordner); Attributes = [System.IO.FileAttributes]::Normal
        LastWriteTimeUtc = [datetime]::new(2026, 1, 1, 0, 0, 0, [System.DateTimeKind]::Utc) }
}

function Get-TestBibliothekenSpeicherBefunde {
    param([Parameter(Mandatory = $true)]$Umgebung, [Parameter(Mandatory = $true)][hashtable]$Dateien, [Parameter(Mandatory = $true)][int]$Zone,
        [Parameter(Mandatory = $true)][string]$Wurzel, [hashtable]$Signaturen, [string[]]$ProjektWurzeln)
    New-BibliothekenMuster
    $tbSpeicher = $Dateien
    $tbSigNamen = $Signaturen
    function New-BibliothekenLeseStrom {
        param([Parameter(Mandatory = $true)][string]$Pfad)
        if (-not $tbSpeicher.ContainsKey($Pfad)) { throw ('Test-Stub: kein Speicherinhalt fuer ' + $Pfad) }
        return [System.IO.MemoryStream]::new([byte[]]$tbSpeicher[$Pfad], $false)
    }
    function Get-WaechterSignatur {
        param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [switch]$AuchSkripte)
        $name = $Pfad.Substring($Pfad.LastIndexOf([char]'\') + 1)
        if ($null -ne $tbSigNamen -and $tbSigNamen.ContainsKey($name)) { return $tbSigNamen[$name] }
        return (New-TestBibliothekenSignatur -Pfad $Pfad -Status 'Unsigniert')
    }
    $k = New-TestBibliothekenKontext -Umgebung $Umgebung
    $lauf = New-BibliothekenLauf -Kontext $k
    try {
        foreach ($p in @($ProjektWurzeln)) { if (-not [string]::IsNullOrEmpty($p)) { $lauf.ProjektWurzeln.Add($p) } }
        $wz = 64; if (($Zone -band 32) -ne 0) { $wz = 32 }
        $w = New-BibliothekenWurzel -Pfad $Wurzel -Zone $wz
        $erg = @{}
        foreach ($p in @($Dateien.Keys)) {
            if (-not (Test-TestBibliothekenFixturePfad -Pfad $p)) { throw ('Pfad ausserhalb von tests\fixtures: ' + $p) }
            [void][System.IO.Directory]::CreateDirectory($p.Substring(0, $p.LastIndexOf([char]'\')))
            $fake = New-TestBibliothekenSpeicherDatei -Pfad $p -Laenge ([byte[]]$Dateien[$p]).Length
            $erg[$p] = Get-BibliothekenDateiBefunde -Eintrag ([pscustomobject]@{ Datei = $fake; Zone = $Zone; Wurzel = $w }) -Lauf $lauf
        }
        return $erg
    } finally { if ($null -ne $lauf.Sha) { $lauf.Sha.Dispose() } }
}

function Get-TestBibliothekenUebersicht {
    param([AllowNull()]$Funde)
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($f in @($Funde)) {
        if ($null -eq $f) { continue }
        $ort = [string]$f.Ort
        $teile.Add($ort.Substring($ort.LastIndexOf([char]'\') + 1) + ':' + [string]$f.Kategorie + '/' + [string]$f.Schwere + '[' + (@($f.Indikatoren) -join ',') + ']')
    }
    if ($teile.Count -eq 0) { return '(keine)' }
    return ($teile.ToArray() -join '; ')
}

function Get-TestBibliothekenFunde {
    param([AllowNull()]$Funde, [string]$Ort, [string]$Kategorie)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($f in @($Funde)) {
        if ($null -eq $f) { continue }
        if (-not [string]::IsNullOrEmpty($Ort) -and -not [string]::Equals([string]$f.Ort, $Ort, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        if (-not [string]::IsNullOrEmpty($Kategorie) -and -not [string]::Equals([string]$f.Kategorie, $Kategorie, [System.StringComparison]::Ordinal)) { continue }
        $liste.Add($f)
    }
    return ,$liste
}

function Get-TestBibliothekenFund {
    param([AllowNull()]$Funde, [Parameter(Mandatory = $true)][string]$Ort, [string]$Kategorie)
    $l = Get-TestBibliothekenFunde -Funde $Funde -Ort $Ort -Kategorie $Kategorie
    if ($l.Count -ne 1) { throw ('Erwartet genau einen Fund fuer ' + $Ort.Substring($Ort.LastIndexOf([char]'\') + 1) + ', erhalten ' + $l.Count + '; alle: ' + (Get-TestBibliothekenUebersicht $Funde)) }
    return $l[0]
}

function Get-TestBibliothekenEinBefund {
    param([Parameter(Mandatory = $true)][hashtable]$Ergebnis, [Parameter(Mandatory = $true)][string]$Pfad)
    $l = $Ergebnis[$Pfad]
    $n = 0; if ($null -ne $l) { $n = $l.Count }
    if ($n -ne 1) { throw ('Erwartet genau einen Befund fuer ' + $Pfad.Substring($Pfad.LastIndexOf([char]'\') + 1) + ', erhalten ' + $n + ': ' + (Get-TestBibliothekenUebersicht $l)) }
    return $l[0]
}

function Get-TestBibliothekenBefundAnzahl {
    param([Parameter(Mandatory = $true)][hashtable]$Ergebnis, [Parameter(Mandatory = $true)][string]$Pfad)
    $l = $Ergebnis[$Pfad]
    if ($null -eq $l) { return 0 }
    return $l.Count
}

function Test-TestBibliothekenIndikator {
    param([Parameter(Mandatory = $true)]$Fund, [Parameter(Mandatory = $true)][string]$Name)
    foreach ($i in @($Fund.Indikatoren)) { if ([string]::Equals([string]$i, $Name, [System.StringComparison]::Ordinal)) { return $true } }
    return $false
}

function Assert-TestBibliothekenFund {
    param([Parameter(Mandatory = $true)]$Fund, [Parameter(Mandatory = $true)][string]$Kategorie, [Parameter(Mandatory = $true)][string]$Schwere,
        [string]$Aktion, [string[]]$Indikatoren, [Parameter(Mandatory = $true)][string]$Fall)
    Assert-WaechterGleichExakt $Kategorie ([string]$Fund.Kategorie) ($Fall + ': Kategorie')
    Assert-WaechterGleichExakt $Schwere ([string]$Fund.Schwere) ($Fall + ': Schwere')
    if (-not [string]::IsNullOrEmpty($Aktion)) {
        $ist = $null
        if ($null -ne $Fund.PSObject.Properties['Aktion']) { $ist = [string]$Fund.Aktion.Typ }
        elseif ($null -ne $Fund.PSObject.Properties['AktionDatei']) { $ist = 'Keine'; if ($Fund.AktionDatei) { $ist = 'Datei' } }
        Assert-WaechterGleichExakt $Aktion $ist ($Fall + ': Aktion')
    }
    foreach ($i in @($Indikatoren)) {
        if ([string]::IsNullOrEmpty($i)) { continue }
        Assert-WaechterWahr (Test-TestBibliothekenIndikator -Fund $Fund -Name $i) ($Fall + ': Indikator ' + $i + ' fehlt in [' + (@($Fund.Indikatoren) -join ',') + ']')
    }
}

function Get-TestBibliothekenLogAnzahl {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()]$Log, [Parameter(Mandatory = $true)][string]$Teil, [string]$Typ)
    $n = 0
    foreach ($e in $Log) {
        if (-not [string]::IsNullOrEmpty($Typ) -and -not [string]::Equals([string]$e.Typ, $Typ, [System.StringComparison]::Ordinal)) { continue }
        if (([string]$e.Text).IndexOf($Teil, [System.StringComparison]::Ordinal) -ge 0) { $n++ }
    }
    return $n
}

function Test-TestBibliothekenLog {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()]$Log, [Parameter(Mandatory = $true)][string]$Teil, [string]$Typ)
    return ((Get-TestBibliothekenLogAnzahl -Log $Log -Teil $Teil -Typ $Typ) -gt 0)
}

function Get-TestBibliothekenMehrdeutig {
    param([AllowNull()]$Funde, [Parameter(Mandatory = $true)][string]$Pfad)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($f in @($Funde)) {
        if ($null -eq $f -or -not [string]::Equals([string]$f.Kategorie, 'Mehrdeutiger-Name', [System.StringComparison]::Ordinal)) { continue }
        if ([string]::Equals([string]$f.Daten.ExaktPfad, ('\\?\' + $Pfad), [System.StringComparison]::Ordinal)) { $liste.Add($f) }
    }
    if ($liste.Count -ne 1) { throw ('Erwartet genau einen Mehrdeutig-Fund, erhalten ' + $liste.Count + '; alle: ' + (Get-TestBibliothekenUebersicht $Funde)) }
    return $liste[0]
}

$script:TestBibliothekenNetzStubs = {
    function Test-WaechterNetzLaufwerk { param([Parameter(Mandatory = $true)][string]$Buchstabe) return [string]::Equals($Buchstabe.Substring(0, 1), $tbNetzLw, [System.StringComparison]::OrdinalIgnoreCase) }
    function Get-WaechterPfadAttribute {
        param([Parameter(Mandatory = $true)][string]$Pfad)
        $tbZugriffe.Add('ATTR:' + $Pfad)
        if (-not (Test-WaechterTestLokalerPfad $Pfad $tbNetzLw)) { throw ('Test-Stub: kein Zugriff auf ' + $Pfad) }
        return (& $tbOrigAttr -Pfad $Pfad)
    }
    function Get-WaechterLinkDaten {
        param([Parameter(Mandatory = $true)][string]$Pfad)
        $tbZugriffe.Add('LINK:' + $Pfad)
        if ($null -ne $tbLinkFake -and $tbLinkFake.ContainsKey($Pfad)) { return $tbLinkFake[$Pfad] }
        if (-not (Test-WaechterTestLokalerPfad $Pfad $tbNetzLw)) { throw ('Test-Stub: kein Zugriff auf ' + $Pfad) }
        return (& $tbOrigLink -Pfad $Pfad)
    }
}

function Assert-TestBibliothekenNurLokal {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()]$Zugriffe, [Parameter(Mandatory = $true)][string]$NetzLaufwerk)
    foreach ($z in $Zugriffe) {
        $pfad = ([string]$z).Substring(([string]$z).IndexOf([char]':') + 1)
        Assert-WaechterWahr (Test-WaechterTestLokalerPfad $pfad $NetzLaufwerk) ('nur lokale Zugriffe: ' + $z)
    }
}

function Assert-TestBibliothekenQuellenFehler {
    param([Parameter(Mandatory = $true)][ValidateSet('Link', 'Mehrdeutig', 'NuGet', 'Python', 'Defender', 'Sammel')][string]$Quelle,
        [Parameter(Mandatory = $true)][string]$Pruefung)
    $u = New-TestBibliothekenUmgebung
    $vorher = $script:WaechterPruefFehler.Count
    try {
        Set-TestBibliothekenHaken
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = ''
        $script:BibliothekenDefenderExitTest = 0
        $p1 = $u.Wurzel + '\p1'; $p2 = $u.Wurzel + '\p2'
        $upx = New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1')
        $d1 = Write-TestBibliothekenBytes -Ordner $p1 -Name 'eins.dll' -Bytes $upx
        $d2 = Write-TestBibliothekenBytes -Ordner $p2 -Name 'zwei.dll' -Bytes $upx
        $tbWirft = $Quelle
        $tbErste = $p1
        $tbAufrufe = [System.Collections.Generic.List[string]]::new()
        $tbOrigLink = ${function:Add-BibliothekenLinkBefunde}
        $tbOrigMehr = ${function:Get-BibliothekenMehrdeutigBefunde}
        $tbOrigNuGet = ${function:Get-BibliothekenBenutzerNuGetBefunde}
        $tbOrigPython = ${function:Get-BibliothekenPythonFunde}
        $tbOrigDefender = ${function:Invoke-BibliothekenDefender}
        $tbOrigSammel = ${function:Get-BibliothekenSammelBefunde}
        $tbStub = {
            param([string]$Name, [string]$Wurzel)
            $tbAufrufe.Add($Name + '|' + $Wurzel)
            if ([string]::Equals($tbWirft, $Name, [System.StringComparison]::Ordinal) -and ($Wurzel.Length -eq 0 -or [string]::Equals($Wurzel, $tbErste, [System.StringComparison]::OrdinalIgnoreCase))) {
                throw ('Test-Stub: Quelle ' + $Name + ' wirft')
            }
        }
        function Add-BibliothekenLinkBefunde { param($Wurzel, $Links, $Lauf) & $tbStub 'Link' ([string]$Wurzel.Pfad); & $tbOrigLink -Wurzel $Wurzel -Links $Links -Lauf $Lauf }
        function Get-BibliothekenMehrdeutigBefunde { param($Wurzel, $Eintraege, $Lauf) & $tbStub 'Mehrdeutig' ([string]$Wurzel.Pfad); & $tbOrigMehr -Wurzel $Wurzel -Eintraege $Eintraege -Lauf $Lauf }
        function Get-BibliothekenBenutzerNuGetBefunde { param($Lauf, $Wurzeln) & $tbStub 'NuGet' ''; & $tbOrigNuGet -Lauf $Lauf -Wurzeln $Wurzeln }
        function Get-BibliothekenPythonFunde { param($Lauf, $Wurzeln, $Prozent) & $tbStub 'Python' ''; & $tbOrigPython -Lauf $Lauf -Wurzeln $Wurzeln -Prozent $Prozent }
        function Invoke-BibliothekenDefender { param($Wurzeln, $Lauf) & $tbStub 'Defender' ''; & $tbOrigDefender -Wurzeln $Wurzeln -Lauf $Lauf }
        function Get-BibliothekenSammelBefunde { param($Lauf) & $tbStub 'Sammel' ''; & $tbOrigSammel -Lauf $Lauf }
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p1, $p2) -MitDefender)
        $fall = 'Quelle ' + $Quelle + ' wirft'
        $Pruefung = $Pruefung.Replace('<Wurzel>', $p1)
        Assert-WaechterGleich ($vorher + 1) $script:WaechterPruefFehler.Count ($fall + ': genau ein Pruefungsfehler')
        $pf = $script:WaechterPruefFehler[$vorher]
        Assert-WaechterGleichExakt $Pruefung ([string]$pf.Pruefung) ($fall + ': Name der Pruefung')
        Assert-WaechterGleichExakt 'Bibliotheken' ([string]$pf.Modul) ($fall + ': Modul')
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ("Pruefung '" + $Pruefung + "' fehlgeschlagen") -Typ 'Warnung') ($fall + ': Warnung sichtbar')
        $erwartet = @(('Link|' + $p1), ('Link|' + $p2), ('Mehrdeutig|' + $p1), ('Mehrdeutig|' + $p2), 'NuGet|', 'Python|', 'Defender|', 'Sammel|')
        foreach ($e in $erwartet) { Assert-WaechterEnthaelt $tbAufrufe $e ($fall + ': Quelle gelaufen ' + $e) }
        foreach ($d in @($d1, $d2)) {
            Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $d) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Fall ($fall + ': ' + $d.Substring($d.LastIndexOf([char]'\') + 1))
        }
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ' Dateien in 2 Wurzeln' -Typ 'Detail') ($fall + ': Abschluss-Statistik')
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ' .pth-Dateien geprueft' -Typ 'Detail') ($fall + ': Abschluss Python')
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'Ordner gezielt geprueft' -Typ 'Info') ($fall + ': Abschluss')
        $fertig = $false
        foreach ($e in $r.Log) { if ([string]::Equals([string]$e.Text, 'Bibliotheken: fertig', [System.StringComparison]::Ordinal) -and $e.Prozent -eq 100) { $fertig = $true } }
        Assert-WaechterWahr $fertig ($fall + ': fertig mit 100 Prozent')
        $aufrufe = $script:BibliothekenDefenderAufrufe
        if ($Quelle -ceq 'Link' -or $Quelle -ceq 'Mehrdeutig') {
            Assert-WaechterGleich 1 $aufrufe.Count ($fall + ': Defender nur fuer die zweite Wurzel')
            Assert-WaechterWahr ($aufrufe[0].IndexOf($p2, [System.StringComparison]::Ordinal) -ge 0) ($fall + ': Defender-Aufruf fuer p2')
            Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ('Windows Defender prueft ' + $p1 + ' nicht') -Typ 'Warnung') ($fall + ': Sperre fuer p1 sichtbar')
        } elseif ($Quelle -ceq 'Defender') {
            Assert-WaechterGleich 0 $aufrufe.Count ($fall + ': kein Defender-Aufruf')
        } else {
            Assert-WaechterGleich 2 $aufrufe.Count ($fall + ': Defender fuer beide Wurzeln')
        }
    } finally { Restore-TestBibliothekenPruefFehler -Vorher $vorher; Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Statisch: ASCII/LF/BOM, Parser, Laden ohne Arbeit, keine verbotenen Befehle, Gemeldet mit -Schwere, gemeinsame Ordner nur aus ProfileList, keine Muster am Stueck' -Skript {
    $datei = [System.IO.Path]::Combine($script:WaechterWurzel, 'modules', 'Bibliotheken.ps1')
    $bytes = [System.IO.File]::ReadAllBytes($datei)
    Assert-WaechterWahr ($bytes.Length -gt 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) 'UTF-8 mit BOM'
    Assert-WaechterGleich -1 ([Array]::IndexOf($bytes, [byte]13)) 'kein CR (nur LF)'
    $latin = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes, 3, $bytes.Length - 3)
    Assert-WaechterFalsch ([regex]::IsMatch($latin, '[\x80-\xFF]')) 'nur ASCII'
    $tokens = $null; $fehler = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tokens, [ref]$fehler)
    Assert-WaechterGleich 0 @($fehler).Count 'Parserfehler'
    Assert-WaechterWahr ($null -eq $ast.ParamBlock -and $null -eq $ast.BeginBlock -and $null -eq $ast.ProcessBlock) 'kein param/begin/process auf Dateiebene'
    foreach ($st in $ast.EndBlock.Statements) {
        if ($st -is [System.Management.Automation.Language.FunctionDefinitionAst]) { continue }
        $ok = $false
        if ($st -is [System.Management.Automation.Language.AssignmentStatementAst]) {
            $ok = $st.Left.Extent.Text.StartsWith('$script:Bibliotheken', [System.StringComparison]::Ordinal) -and
                ($null -eq $st.Right.Find({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true))
        }
        Assert-WaechterWahr $ok ('Laden tut nichts ausser Funktionen und Konstanten (Zeile ' + $st.Extent.StartLineNumber + ')')
    }
    $verboten = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($n in @('Write-Host', 'Write-Output', 'Write-Warning', ('Invoke-Ex' + 'pression'), 'iex', 'Add-Type', 'Set-StrictMode', 'Start-Process', 'start', 'saps',
            'Invoke-Item', 'ii', 'Get-ChildItem', 'Get-Item', 'Get-ItemProperty', 'Set-ItemProperty', 'New-Item', 'Remove-Item', 'Copy-Item', 'Move-Item', 'Test-Path',
            'Get-Content', 'Set-Content', 'Add-Content', 'Out-File', 'Resolve-Path', 'Join-Path', 'Get-Acl', 'dir', 'ls', 'gci', 'gi', 'gp', 'cat', 'gc', 'rm', 'del', 'ri',
            'mkdir', 'md', 'ni', 'cp', 'copy', 'mv', 'move', 'ac', 'sc', 'rvpa', 'echo', 'write')) { [void]$verboten.Add($n) }
    $gemeldet = 0
    foreach ($c in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        $name = $c.GetCommandName()
        if ($null -ne $name) { Assert-WaechterFalsch ($verboten.Contains($name)) ('verbotener Befehl ' + $name + ' (Zeile ' + $c.Extent.StartLineNumber + ')') }
        if ([string]::Equals($name, 'Register-WaechterGemeldet', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($name, 'Test-WaechterGemeldet', [System.StringComparison]::OrdinalIgnoreCase)) {
            $gemeldet++
            $mitSchwere = $false
            foreach ($el in $c.CommandElements) { if ($el -is [System.Management.Automation.Language.CommandParameterAst] -and [string]::Equals($el.ParameterName, 'Schwere', [System.StringComparison]::OrdinalIgnoreCase)) { $mitSchwere = $true } }
            Assert-WaechterWahr $mitSchwere ($name + ' ohne -Schwere (Zeile ' + $c.Extent.StartLineNumber + ')')
        }
    }
    Assert-WaechterWahr ($gemeldet -ge 3) ('Gemeldet-Aufrufe gefunden: ' + $gemeldet)
    Assert-WaechterGleich 0 @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.TypeDefinitionAst] }, $true)).Count 'keine class/enum'
    foreach ($a in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
        Assert-WaechterFalsch ($a.Left.Extent.Text.IndexOf('ErrorActionPreference', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('ErrorActionPreference gesetzt (Zeile ' + $a.Extent.StartLineNumber + ')')
    }
    $funktionen = @{}
    foreach ($fd in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $funktionen[$fd.Name] = $fd }
    $einstiege = @('Invoke-WaechterBibliotheken', 'Get-WaechterKomplettScanWurzeln')
    foreach ($fn in $einstiege) {
        $def = $funktionen[$fn]
        Assert-WaechterWahr ($null -ne $def) ('Einstieg vorhanden: ' + $fn)
        $cb = $false
        if ($null -ne $def.Body.ParamBlock) { foreach ($at in $def.Body.ParamBlock.Attributes) { if ([string]::Equals($at.TypeName.Name, 'CmdletBinding', [System.StringComparison]::OrdinalIgnoreCase)) { $cb = $true } } }
        Assert-WaechterWahr $cb ('CmdletBinding: ' + $fn)
    }
    foreach ($fn in $funktionen.Keys) {
        $ok = ($fn.IndexOf('-Bibliotheken', [System.StringComparison]::Ordinal) -gt 0) -or ([Array]::IndexOf($einstiege, $fn) -ge 0)
        Assert-WaechterWahr $ok ('Funktion ausserhalb des Modul-Praefix: ' + $fn)
    }
    Assert-WaechterWahr ($null -eq $funktionen['Get-WaechterPthBewertung']) 'Get-WaechterPthBewertung kommt aus Common'
    foreach ($t in $tokens) {
        if ($t.Kind -ne [System.Management.Automation.Language.TokenKind]::Number) { continue }
        $mt = [regex]::Match($t.Text, '^0[xX]([0-9A-Fa-f]+)')
        if (-not $mt.Success) { continue }
        $wert = [long]::Parse($mt.Groups[1].Value, [System.Globalization.NumberStyles]::AllowHexSpecifier, [System.Globalization.CultureInfo]::InvariantCulture)
        Assert-WaechterWahr ($wert -lt 2147483648) ('Hex-Literal ab 0x80000000 (Zeile ' + $t.Extent.StartLineNumber + ')')
    }
    $gemeinsamNamen = @('CommonApplicationData', 'CommonDocuments', 'CommonDesktopDirectory')
    foreach ($t in $tokens) {
        if ($t.Kind -eq [System.Management.Automation.Language.TokenKind]::Comment) { continue }
        foreach ($gn in $gemeinsamNamen) { Assert-WaechterFalsch ($t.Text.IndexOf($gn, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ($gn + ' im Code (Zeile ' + $t.Extent.StartLineNumber + ')') }
    }
    $helfer = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and [string]::Equals($n.GetCommandName(), 'Get-WaechterGemeinsamerOrdner', [System.StringComparison]::OrdinalIgnoreCase) }, $true))
    Assert-WaechterGleich 2 $helfer.Count 'Get-WaechterGemeinsamerOrdner: Python-Basis und MpCmdRun-Suche'
    $klein = $latin.ToLowerInvariant()
    $muster = @((Join-WaechterTestText @('con', 'host.exe --head', 'less')), (Join-WaechterTestText @('-encoded', 'command')), (Join-WaechterTestText @('frombase', '64string')),
        (Join-WaechterTestText @('invoke-ex', 'pression')), (Join-WaechterTestText @('add-mp', 'preference')), (Join-WaechterTestText @('set-mp', 'preference')),
        (Join-WaechterTestText @('net.web', 'client')), (Join-WaechterTestText @('.download', 'string')), (Join-WaechterTestText @('.download', 'file')),
        (Join-WaechterTestText @('createremote', 'thread')), (Join-WaechterTestText @('virtualalloc', 'ex')), (Join-WaechterTestText @('writeprocess', 'memory')),
        (Join-WaechterTestText @('codetask', 'factory')), (Join-WaechterTestText @('process.', 'start')))
    for ($i = 0; $i -lt $muster.Length; $i++) {
        Assert-WaechterWahr ($klein.IndexOf($muster[$i], [System.StringComparison]::Ordinal) -lt 0) ('Muster Nr. ' + $i + ' steht am Stueck im Modul')
    }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Wurzeln: Projekt/Bibliothek, verschachtelt nur einmal, U+200B-Doppelgaenger ist Projekt' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'; $h = $u.Wurzel + '\h'
        $nuget = $h + '\.nuget\packages'; $code = $h + '\.vscode\extensions'; $vs = $h + '\Microsoft\VisualStudio\17.0\Extensions'
        $falsch = $h + '\.nu' + [char]0x200B + 'get\packages'
        $alle = [string[]]@($p, ($p + '\sub'), $nuget, $code, $vs, $falsch)
        foreach ($d in $alle) { [void][System.IO.Directory]::CreateDirectory($d) }
        $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade $alle
        Assert-WaechterGleich 0 @($erg.Hinweise).Count 'Hinweise'
        Assert-WaechterGleich 2 @($erg.Projektwurzeln).Count 'Projektwurzeln (p und der Doppelgaenger)'
        Assert-WaechterGleich 3 @($erg.Bibliothekswurzeln).Count 'Bibliothekswurzeln'
        Assert-WaechterGleich 5 @($erg.Alle).Count 'Alle (p\sub nur ueber p)'
        Assert-WaechterEnthaelt $erg.Projektwurzeln $falsch 'U+200B-Doppelgaenger ist Projektwurzel'
        Assert-WaechterEnthaelt $erg.Bibliothekswurzeln $vs 'VS-Erweiterungen'
        $faelle = @(@('C:\x\.nuget\packages', 'Bibliothek'), @('C:\x\.NuGet\Packages\a\1.0', 'Bibliothek'), @('C:\x\.vscode\extensions\e', 'Bibliothek'),
            @('C:\x\Microsoft\VisualStudio\17.0_1a2b\Extensions', 'Bibliothek'), @('C:\x\Microsoft\VisualStudio\Extensions', 'Projekt'), @('C:\x\.nuget', 'Projekt'),
            @('C:\x\nuget\packages', 'Projekt'), @($falsch, 'Projekt'))
        foreach ($fall in $faelle) { Assert-WaechterGleichExakt $fall[1] (Get-BibliothekenWurzelArt -Pfad $fall[0]) ('Art von ' + $fall[0]) }
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Wurzeln nur um Anfuehrungszeichen und ASCII-Leerraum gekuerzt, U+00A0 bleibt sichtbar' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        [void][System.IO.Directory]::CreateDirectory($p)
        $fehlt = $u.Wurzel + '\fehlt'
        $nr = 0
        foreach ($form in @(('"' + $p + '"'), ('  ' + $p.ToUpperInvariant() + [char]9), ('\\?\' + $p), ($p + '\'))) {
            $nr++
            $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade @($form, $fehlt)
            Assert-WaechterGleich 1 @($erg.Alle).Count ('Form ' + $nr + ': eine Wurzel')
            Assert-WaechterGleich 0 @($erg.Hinweise).Count ('Form ' + $nr + ': fehlender Ordner still')
        }
        $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade @($p + [char]0xA0)
        Assert-WaechterGleich 0 @($erg.Alle).Count 'p + U+00A0 ist nicht p'
        Assert-WaechterGleich 1 @($erg.Hinweise).Count 'Hinweis fuer p + U+00A0'
        $hw = [string]@($erg.Hinweise)[0]
        Assert-WaechterWahr ($hw.StartsWith('KomplettScan-Wurzel ', [System.StringComparison]::Ordinal) -and $hw.IndexOf('<U+00A0>', [System.StringComparison]::Ordinal) -ge 0) 'Hinweis zeigt U+00A0 sichtbar'
        Assert-WaechterGleich 1 $script:BibliothekenWurzelHinweise.Count 'Hinweis gemerkt'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Wurzeln: leer heisst nur ASCII-Leerraum, nur U+00A0 faellt nicht still weg (Hinweis, kein Rueckfall auf Standard-Wurzeln)' -Skript {
    $o = [System.StringComparison]::Ordinal
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $nb = [string][char]0xA0
    $datei = [System.IO.Path]::Combine($script:WaechterWurzel, 'modules', 'Bibliotheken.ps1')
    $tokens = $null; $fehler = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tokens, [ref]$fehler)
    Assert-WaechterGleich 0 @($fehler).Count 'Parserfehler'
    $trims = 0
    foreach ($a in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) {
        $mn = $a.Member -as [System.Management.Automation.Language.StringConstantExpressionAst]
        if ($null -eq $mn) { continue }
        $anzahl = 0; if ($null -ne $a.Arguments) { $anzahl = $a.Arguments.Count }
        foreach ($k in @('Trim', 'TrimStart', 'TrimEnd', 'Split')) {
            if (-not [string]::Equals($mn.Value, $k, $oic)) { continue }
            if (-not [string]::Equals($k, 'Split', $oic)) { $trims++ }
            Assert-WaechterWahr ($anzahl -gt 0) ($k + '() ohne Zeichenliste (Zeile ' + $a.Extent.StartLineNumber + ')')
        }
        Assert-WaechterFalsch ([string]::Equals($mn.Value, 'IsNullOrWhiteSpace', $oic)) ('IsNullOrWhiteSpace (Zeile ' + $a.Extent.StartLineNumber + ')')
    }
    Assert-WaechterWahr ($trims -ge 10) ('Trim-Aufrufe gefunden: ' + $trims)
    $splitArten = @([System.Management.Automation.Language.TokenKind]::Split, [System.Management.Automation.Language.TokenKind]::Csplit, [System.Management.Automation.Language.TokenKind]::Isplit)
    $unaer = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.UnaryExpressionAst] -and [Array]::IndexOf($splitArten, $n.TokenKind) -ge 0 }, $true))
    Assert-WaechterGleich 0 $unaer.Count 'kein unaeres -split'

    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        [void][System.IO.Directory]::CreateDirectory($p)
        $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade @($nb, '  ', '""', ([string][char]11 + [char]12), $null)
        Assert-WaechterGleich 0 @($erg.Alle).Count 'nur U+00A0: keine Wurzel, auch keine Standard-Wurzel'
        Assert-WaechterGleich 1 @($erg.Hinweise).Count 'nur U+00A0: genau ein Hinweis'
        Assert-WaechterWahr (([string]@($erg.Hinweise)[0]).IndexOf('<U+00A0>', $o) -ge 0) 'Hinweis zeigt U+00A0 sichtbar'
        $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade @('\\?\' + $p + ' ')
        Assert-WaechterGleich 0 @($erg.Alle).Count 'exakte Form mit Leerzeichen am Ende ist nicht p'
        Assert-WaechterGleich 1 @($erg.Hinweise).Count 'exakte Form mit Leerzeichen am Ende: Hinweis'
        $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade @([string][char]13 + [char]11 + '"' + $p + '"' + [char]12 + [char]10)
        Assert-WaechterGleich 1 @($erg.Alle).Count 'CR/LF/VT/FF und Anfuehrungszeichen am Rand'
        Assert-WaechterGleich 0 @($erg.Hinweise).Count 'CR/LF/VT/FF: kein Hinweis'
        $l = Get-BibliothekenKontextListe -Kontext @{ X = @('a', ' ', $nb, $null, [string][char]9) } -Name 'X'
        Assert-WaechterGleich 2 $l.Count 'Kontextliste: a und U+00A0'
        Assert-WaechterWahr ([string]::Equals($l[1], $nb, $o)) 'Kontextliste: U+00A0 unveraendert'
        Assert-WaechterGleich 1 (Get-BibliothekenKontextListe -Kontext @{ X = $nb } -Name 'X').Count 'Kontextliste: einzelner Text U+00A0'
        Assert-WaechterGleich 0 (Get-BibliothekenKontextListe -Kontext @{ X = ([string][char]11 + [char]12 + [char]13) } -Name 'X').Count 'Kontextliste: nur ASCII-Leerraum'
        $script:BibliothekenWurzelHinweise.Clear()
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($nb))
        Assert-WaechterGleich 0 @($r.Funde).Count 'Lauf: keine Funde'
        Assert-WaechterGleich 1 (Get-TestBibliothekenLogAnzahl -Log $r.Log -Teil 'KomplettScan-Wurzel ' -Typ 'Warnung') 'Lauf: Warnung fuer U+00A0'
        $w = New-BibliothekenWurzel -Pfad $p -Zone 32 -Art 'Projekt'
        $b = Get-BibliothekenDefenderBefunde -Wurzel $w -Treffer @([pscustomobject]@{ Name = 'Testfund'; Pfad = $nb; Innen = $null })
        Assert-WaechterGleich 1 $b.Count 'Defender: ein Befund'
        Assert-WaechterWahr ([string]::Equals([string]$b[0].Ort, $nb, $o)) 'Defender: Ort bleibt U+00A0'
        Assert-WaechterFalsch ([bool]$b[0].AktionDatei) 'Defender: keine Dateiaktion'
        Assert-WaechterWahr (([string]$b[0].Beschreibung).IndexOf('<U+00A0>', $o) -ge 0) 'Defender: Text zeigt U+00A0 sichtbar'
        $b = Get-BibliothekenDefenderBefunde -Wurzel $w -Treffer @([pscustomobject]@{ Name = 'Testfund'; Pfad = ([string][char]32 + [char]9); Innen = $null })
        Assert-WaechterWahr ([string]::Equals([string]$b[0].Ort, $p, $o)) 'Defender: nur ASCII-Leerraum heisst ohne Pfad (Ort ist die Wurzel)'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Wurzel-Hinweise: Invoke meldet gemerkte Hinweise nicht doppelt, sonst als Warnung' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        [void][System.IO.Directory]::CreateDirectory($p)
        $nbsp = $p + [char]0xA0
        $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade @($nbsp)
        Assert-WaechterGleich 1 @($erg.Hinweise).Count 'Hinweis'
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($nbsp))
        Assert-WaechterGleich 0 @($r.Funde).Count 'keine Funde'
        Assert-WaechterGleich 0 (Get-TestBibliothekenLogAnzahl -Log $r.Log -Teil 'KomplettScan-Wurzel ' -Typ 'Warnung') 'gemerkter Hinweis nicht doppelt'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'keine vorhandene Wurzel' -Typ 'Info') 'Info: keine Wurzel'
        $script:BibliothekenWurzelHinweise.Clear()
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($nbsp))
        Assert-WaechterGleich 1 (Get-TestBibliothekenLogAnzahl -Log $r.Log -Teil 'KomplettScan-Wurzel ' -Typ 'Warnung') 'ohne Merkliste: Warnung'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Netzwerkformen als Wurzel nie angefasst (Stubs), kein Defender-Aufruf' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $tbNetzLw = Get-WaechterTestFreiesLaufwerk
        $tbZugriffe = [System.Collections.Generic.List[string]]::new()
        $tbOrigAttr = ${function:Get-WaechterPfadAttribute}
        $tbOrigLink = ${function:Get-WaechterLinkDaten}
        $tbLinkFake = @{}
        . $script:TestBibliothekenNetzStubs
        Clear-WaechterNetzwerkCache
        $formen = Get-TestBibliothekenNetzFormen -Laufwerk $tbNetzLw
        $erg = Get-WaechterKomplettScanWurzeln -ProjektPfade $formen
        Assert-WaechterGleich 0 @($erg.Alle).Count 'keine Netzwerkform wird Wurzel'
        Assert-WaechterGleich $formen.Length @($erg.Hinweise).Count 'je Form ein Hinweis'
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = ''
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte $formen -Bibliotheken @($formen[0]) -MitDefender)
        Assert-WaechterGleich 0 @($r.Funde).Count 'keine Funde'
        Assert-WaechterGleich 0 $script:BibliothekenDefenderAufrufe.Count 'kein Defender-Aufruf'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'keine vorhandene Wurzel' -Typ 'Info') 'Info: keine Wurzel'
        Assert-TestBibliothekenNurLokal -Zugriffe $tbZugriffe -NetzLaufwerk $tbNetzLw
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Paketquellen ueber Get-WaechterPaketQuelleUrteil: http, IP und Netzwerkformen gemeldet, fremd nur Info, lokal still, Anzeige maskiert' -Skript {
    $tbNetzLw = Get-WaechterTestFreiesLaufwerk
    $tbZugriffe = [System.Collections.Generic.List[string]]::new()
    $tbOrigAttr = ${function:Get-WaechterPfadAttribute}
    $tbOrigLink = ${function:Get-WaechterLinkDaten}
    $tbLinkFake = @{}
    . $script:TestBibliothekenNetzStubs
    Clear-WaechterNetzwerkCache
    $alt = Set-TestBibliothekenUmgebung -Werte @{ WAECHTER_TEST_BIB_Q = 'http://pakete.example.invalid/v3/index.json'; WAECHTER_TEST_BIB_U = '\\server.invalid\freigabe'; WAECHTER_TEST_BIB_N = '%WAECHTER_TEST_BIB_Q%' }
    try {
        $nb = [string][char]0xA0
        $faelle = @(
            @('http://pakete.example.invalid/v3/index.json', 'http', 'Mittel'), @('HTTP://PAKETE.EXAMPLE.INVALID/v3', 'http', 'Mittel'),
            @('https://pakete.example.invalid/v3/index.json', 'fremd', 'Info'), @('https://api.nuget.org/v3/index.json', '', ''),
            @('http://localhost:5000/v3', '', ''), @('http://127.0.0.1:8080/', '', ''), @('http://[::1]:5000/', '', ''),
            @('http://abc.localhost/', 'http', 'Mittel'), @('https://abc.localhost/', 'fremd', 'Info'),
            @('https://203.0.113.7/v3', 'ip', 'Mittel'), @('https://10.0.0.5/v3', '', ''), @('https://192.168.1.5/v3', '', ''), @('https://[2001:db8::1]/v3', 'ip', 'Mittel'),
            @('file:////server.invalid/pakete', 'netzwerk', 'Mittel'), @('file://localhost//server.invalid/pakete', 'netzwerk', 'Mittel'),
            @('file:///C:/Pakete', '', ''), @('file://localhost/C:/Pakete', '', ''), @('C:\Pakete\lokal', '', ''), @('pakete\relativ', '', ''),
            @('  "http://pakete.example.invalid/"  ', 'http', 'Mittel'), @(('http://localhost' + $nb), 'http', 'Mittel'), @(($nb + 'http://pakete.example.invalid/'), 'http', 'Mittel'),
            @(('https://pakete.example.invalid/' + $nb), 'fremd', 'Info'), @('%WAECHTER_TEST_BIB_Q%', 'http', 'Mittel'), @('%WAECHTER_TEST_BIB_U%\pakete', 'netzwerk', 'Mittel'),
            @('C:\x\%WAECHTER_TEST_BIB_U%', '', ''), @('%WAECHTER_TEST_BIB_N%', '', 'Mittel'), @('', '', ''), @('   ', '', ''))
        $nr = 0
        foreach ($fall in $faelle) {
            $nr++
            $urteil = Get-WaechterPaketQuelleUrteil -Wert $fall[0]
            Assert-WaechterGleichExakt $fall[1] ([string]$urteil.Art) ('Art, Fall ' + $nr + ': ' + (ConvertTo-WaechterAnzeigeText $fall[0]))
            Assert-WaechterGleichExakt $fall[2] ([string]$urteil.Schwere) ('Schwere, Fall ' + $nr + ': ' + (ConvertTo-WaechterAnzeigeText $fall[0]))
        }
        foreach ($f in (Get-TestBibliothekenNetzFormen -Laufwerk $tbNetzLw)) {
            $urteil = Get-WaechterPaketQuelleUrteil -Wert $f
            Assert-WaechterGleichExakt 'netzwerk' ([string]$urteil.Art) ('Netzwerkform: ' + $f)
            Assert-WaechterGleichExakt 'Mittel' ([string]$urteil.Schwere) ('Netzwerkform Mittel: ' + $f)
        }
        $urteil = Get-WaechterPaketQuelleUrteil -Wert '%WAECHTER_TEST_BIB_N%'
        Assert-WaechterWahr ([bool]$urteil.Verschachtelt) 'verschachtelte Variable erkannt'
        Assert-WaechterGleichExakt '%WAECHTER_TEST_BIB_N%' ([string]$urteil.Anzeige) 'Anzeige nur woertlich'
        Assert-WaechterGleichExakt '%WAECHTER_TEST_BIB_Q%' ([string](Get-WaechterPaketQuelleUrteil -Wert '%WAECHTER_TEST_BIB_Q%').Anzeige) 'der ersetzte Wert wird nie angezeigt'
        Assert-WaechterGleichExakt 'Info' ([string](Get-WaechterPaketQuelleUrteil -Wert 'http://pakete.example.invalid/' -Abgeschaltet).Schwere) 'abgeschaltet: hoechstens Info'
        Assert-WaechterGleichExakt 'https://***@pakete.example.invalid/v3' ([string](Get-WaechterPaketQuelleUrteil -Wert 'https://name:geheim@pakete.example.invalid/v3').Anzeige) 'Zugangsdaten maskiert'
        Assert-WaechterGleichExakt '  "https://***@h.invalid/x"' (Get-WaechterQuelleAnzeige -Quelle '  "https://a:b@h.invalid/x"') 'mit Leerraum und Anfuehrungszeichen davor'
        Assert-WaechterGleichExakt 'https://h.invalid/x@y' (Get-WaechterQuelleAnzeige -Quelle 'https://h.invalid/x@y') '@ im Pfad bleibt'
        Assert-TestBibliothekenNurLokal -Zugriffe $tbZugriffe -NetzLaufwerk $tbNetzLw
    } finally { Restore-TestBibliothekenUmgebung -Werte $alt; Clear-WaechterNetzwerkCache }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Getarnte Programmdatei (Hoch, Kritisch bei Verwendung), echte Bilder und Texte still' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $pak = $nuget + '\pak\1.0.0'
        $pe = New-TestBibliothekenPeBytes
        $bild = Write-TestBibliothekenBytes -Ordner $pak -Name 'bild.png' -Bytes $pe
        $daten = Write-TestBibliothekenBytes -Ordner $pak -Name 'daten.bin' -Bytes $pe
        $echt = Write-TestBibliothekenBytes -Ordner $pak -Name 'echt.png' -Bytes (Get-TestBibliothekenPngBytes)
        [void](Write-TestBibliothekenText -Ordner $pak -Name 'lib\text.dll' -Zeilen @('Write-Output test'))
        [void](Write-TestBibliothekenBytes -Ordner $pak -Name 'lib\sauber.dll' -Bytes $pe)
        $k = New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget)
        $k.Cache['Projekte.Referenzen'] = [string[]]@('C:\anderer\ordner\daten.bin')
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        Assert-WaechterGleich 2 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $bild) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Aktion 'Datei' -Indikatoren @('getarnte-programmdatei') -Fall 'bild.png'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $daten) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Kritisch' -Aktion 'Datei' -Fall 'daten.bin (verwendet)'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $echt).Count 'echtes PNG still'
        Assert-WaechterGleich 3 $r.Statistik.PeDateien 'Programmdateien'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Gemeldet mit Schwere: frueherer Info-Fund verdeckt keinen Hoch-Fund, frueherer Hoch-Fund verdeckt Hoch (nicht Kritisch), eigene Funde registriert' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $pak = $nuget + '\pak\1.0.0'
        $pe = New-TestBibliothekenPeBytes
        $info = Write-TestBibliothekenBytes -Ordner $pak -Name 'info.png' -Bytes $pe
        $hoch = Write-TestBibliothekenBytes -Ordner $pak -Name 'hoch.png' -Bytes $pe
        $kritisch = Write-TestBibliothekenBytes -Ordner $pak -Name 'kritisch.bin' -Bytes $pe
        $p = $u.Wurzel + '\p'
        $gesammelt = Write-TestBibliothekenBytes -Ordner ($p + '\lib') -Name 'fremd.dll' -Bytes (New-TestBibliothekenPeBytes -Dll)
        $script:BibliothekenMaxSignaturPruefungen = 0
        $k = New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget) -Projekte @($p)
        $k.Cache['Projekte.Referenzen'] = [string[]]@('kritisch.bin')
        [void](Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $info -Schwere 'Info')
        [void](Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $hoch -Schwere 'Hoch')
        [void](Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $kritisch -Schwere 'Hoch')
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $info) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Aktion 'Datei' -Fall 'frueher Info: Hoch-Fund trotzdem gemeldet'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $hoch).Count 'frueher Hoch: Hoch-Fund unterdrueckt'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $kritisch) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Kritisch' -Aktion 'Datei' -Fall 'frueher Hoch: Kritisch-Fund gemeldet'
        Assert-WaechterGleich 1 $r.Statistik.SchonGemeldet 'genau ein Fund unterdrueckt'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $info -Schwere 'Hoch') 'info.png jetzt als Hoch registriert'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $info -Schwere 'Kritisch') 'info.png: ein spaeterer Kritisch-Fund bliebe sichtbar'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $kritisch -Schwere 'Kritisch') 'kritisch.bin als Kritisch registriert'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $gesammelt -Schwere 'Info') 'Datei im Sammelfund als Info registriert'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $gesammelt -Schwere 'Niedrig') 'Datei im Sammelfund verdeckt keinen spaeteren Niedrig-Fund'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $p) -Kategorie 'Vorkompilierte-Binaerdatei' -Schwere 'Info' -Aktion 'Keine' -Indikatoren @('sammelfund') -Fall 'Sammelfund'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'ProgramData aus ProfileList (Get-WaechterGemeinsamerOrdner) fuer Python-Basis und MpCmdRun-Suche, nicht ermittelbar gibt Hinweis' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $script:BibliothekenDefenderPfadTest = $null
        $pd = $u.Wurzel + '\pd'
        $plattform = $pd + '\Microsoft\Windows Defender\Platform'
        foreach ($v in @('4.18.9999.1', '4.18.23110.3-0', '4.18.24090.11-0', 'neu')) {
            [void][System.IO.Directory]::CreateDirectory($plattform + '\' + $v)
            [System.IO.File]::WriteAllText($plattform + '\' + $v + '\MpCmdRun.exe', 'Write-Output test')
        }
        [void][System.IO.Directory]::CreateDirectory($plattform + '\4.18.99999.1')
        $tbArten = [System.Collections.Generic.List[string]]::new()
        $tbGemeinsam = [pscustomobject]@{ Pfad = $pd }
        function Get-WaechterGemeinsamerOrdner {
            param([Parameter(Mandatory = $true)][ValidateSet('ProgramData', 'Public')][string]$Art)
            $tbArten.Add($Art)
            return $tbGemeinsam.Pfad
        }
        $tbBo = $u.Wurzel + '\bo'
        function Get-WaechterBenutzerOrdner { param([Parameter(Mandatory = $true)][string]$Art) return ($tbBo + '\' + $Art) }
        function Get-BibliothekenProzessOrdner { param([Parameter(Mandatory = $true)][string]$Art) return '' }
        $h = [System.Collections.Generic.List[string]]::new()
        $b = Get-BibliothekenPythonBasis -Hinweise $h
        Assert-WaechterGleich $pd ([string]$b['Gemeinsam']) 'Python-Basis: Gemeinsam aus ProfileList'
        Assert-WaechterGleich 0 $h.Count 'Python-Basis: kein Hinweis'
        $h = [System.Collections.Generic.List[string]]::new()
        $m = Get-BibliothekenMpCmdRunPfad -Hinweise $h
        Assert-WaechterWahr ([string]::Equals([string]$m, $plattform + '\4.18.24090.11-0\MpCmdRun.exe', [System.StringComparison]::OrdinalIgnoreCase)) ('MpCmdRun: neueste Plattform mit Datei unter ProgramData aus ProfileList: ' + [string]$m)
        Assert-WaechterGleich 0 $h.Count 'MpCmdRun: kein Hinweis'
        Assert-WaechterGleich 'ProgramData,ProgramData' ($tbArten.ToArray() -join ',') 'Helfer je einmal mit -Art ProgramData'
        $tbGemeinsam.Pfad = $null
        $h = [System.Collections.Generic.List[string]]::new()
        $b = Get-BibliothekenPythonBasis -Hinweise $h
        Assert-WaechterGleich $null $b['Gemeinsam'] 'Python-Basis ohne ProgramData'
        Assert-WaechterGleich 1 $h.Count 'Python-Basis: ein Hinweis'
        Assert-WaechterWahr ($h[0].IndexOf('ProfileList', [System.StringComparison]::Ordinal) -ge 0) 'Python-Basis: Hinweis nennt ProfileList'
        $b = Get-BibliothekenPythonBasis
        Assert-WaechterGleich $null $b['Gemeinsam'] 'Python-Basis ohne -Hinweise wirft nicht'
        $h = [System.Collections.Generic.List[string]]::new()
        $m = Get-BibliothekenMpCmdRunPfad -Hinweise $h
        Assert-WaechterWahr ($null -eq $m -or ([string]$m).EndsWith('\Windows Defender\MpCmdRun.exe', [System.StringComparison]::OrdinalIgnoreCase)) ('MpCmdRun ohne ProgramData nur aus ProgramFiles: ' + [string]$m)
        Assert-WaechterFalsch ($null -ne $m -and ([string]$m).StartsWith($u.Wurzel, [System.StringComparison]::OrdinalIgnoreCase)) 'MpCmdRun nicht aus dem Fixture-Ordner'
        Assert-WaechterGleich 1 $h.Count 'MpCmdRun: ein Hinweis'
        Assert-WaechterWahr ($h[0].IndexOf('ProfileList', [System.StringComparison]::Ordinal) -ge 0) 'MpCmdRun: Hinweis nennt ProfileList'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Ordner je Benutzer ueber Get-WaechterBenutzerOrdner: verschiedene Orte beide mit Hinweis, nicht ermittelbar nur GetFolderPath mit Hinweis' -Skript {
    $o = [System.StringComparison]::Ordinal
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $enthalten = {
        param($Liste, [string]$Wert)
        foreach ($x in $Liste) { if ([string]::Equals([string]$x, $Wert, [System.StringComparison]::OrdinalIgnoreCase)) { return $true } }
        return $false
    }
    $unter = {
        param($Liste, [string]$Ordner)
        $n = 0
        foreach ($x in $Liste) { if (([string]$x).StartsWith($Ordner + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $n++ } }
        return $n
    }
    $datei = [System.IO.Path]::Combine($script:WaechterWurzel, 'modules', 'Bibliotheken.ps1')
    $tokens = $null; $fehler = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tokens, [ref]$fehler)
    Assert-WaechterGleich 0 @($fehler).Count 'Parserfehler'
    $benutzerNamen = @('LocalApplicationData', 'ApplicationData', 'MyDocuments', 'Personal', 'Desktop', 'DesktopDirectory', 'Startup', 'Programs', 'StartMenu')
    foreach ($me in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.MemberExpressionAst] -and $n.Static }, $true)) {
        foreach ($bn in $benutzerNamen) { Assert-WaechterFalsch ([string]::Equals($me.Member.Extent.Text, $bn, $oic)) ('SpecialFolder ' + $bn + ' direkt (Zeile ' + $me.Extent.StartLineNumber + ')') }
    }
    foreach ($cn in @('Get-WaechterBenutzerOrdner', 'Get-BibliothekenProzessOrdner')) {
        $aufrufe = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and [string]::Equals($n.GetCommandName(), $cn, [System.StringComparison]::OrdinalIgnoreCase) }, $true))
        Assert-WaechterGleich 1 $aufrufe.Count ($cn + ': genau ein Aufruf')
        $fd = $null; if ($aufrufe.Count -gt 0) { $fd = $aufrufe[0] }
        while ($null -ne $fd -and $fd -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $fd = $fd.Parent }
        Assert-WaechterWahr ($null -ne $fd -and [string]::Equals($fd.Name, 'Get-BibliothekenBenutzerOrdner', $o)) ($cn + ' nur in Get-BibliothekenBenutzerOrdner')
    }

    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $reg = $u.Wurzel + '\reg'
        $proz = $u.Wurzel + '\proz'
        foreach ($x in @(($reg + '\Dok\Visual Studio 2022'), ($proz + '\Dok\Visual Studio 2019'), ($reg + '\Lokal\Microsoft\VisualStudio\17.0_t1'),
                ($proz + '\Lokal\Microsoft\VisualStudio\16.0_t2'), ($reg + '\Lokal\Programs\Python\Python312'), ($proz + '\Lokal\Programs\Python\Python311'),
                ($reg + '\Lokal\miniconda3\envs\e1'), ($proz + '\Lokal\hatch\env\virtual\proj\v1'), ($reg + '\Roaming\Python\Python312'),
                ($proz + '\Roaming\uv\python\cpython-3.12'))) { [void][System.IO.Directory]::CreateDirectory($x) }
        $tbReg = @{ MyDocuments = ($reg + '\Dok'); LocalApplicationData = ($reg + '\Lokal'); ApplicationData = ($reg + '\Roaming') }
        $tbProz = @{ MyDocuments = ($reg.ToUpperInvariant() + '\DOK\'); LocalApplicationData = ($reg + '\Lokal\'); ApplicationData = ($reg + '\Roaming') }
        $tbWurf = [pscustomobject]@{ An = $false }
        function Get-WaechterBenutzerOrdner {
            param([Parameter(Mandatory = $true)][string]$Art)
            if ($tbWurf.An) { throw 'Testfehler Registry (harmlos)' }
            return $tbReg[$Art]
        }
        function Get-BibliothekenProzessOrdner {
            param([Parameter(Mandatory = $true)][string]$Art)
            $w = $tbProz[$Art]
            if ($null -eq $w) { return '' }
            return $w
        }
        function Get-WaechterGemeinsamerOrdner { param([Parameter(Mandatory = $true)][string]$Art) return $null }

        $h = [System.Collections.Generic.List[string]]::new()
        $l = Get-BibliothekenStandardWurzeln -Hinweise $h
        Assert-WaechterGleich 0 $h.Count ('gleich: kein Hinweis: ' + ($h.ToArray() -join ' | '))
        Assert-WaechterGleich 2 (& $unter $l $u.Wurzel) 'gleich: zwei Wurzeln aus den Fixture-Ordnern'
        Assert-WaechterWahr (& $enthalten $l ($reg + '\Dok\Visual Studio 2022\Projects')) 'gleich: VS-Projekte aus dem Registry-Ordner'
        Assert-WaechterWahr (& $enthalten $l ($reg + '\Lokal\Microsoft\VisualStudio\17.0_t1\Extensions')) 'gleich: VS-Erweiterungen aus dem Registry-Ordner'
        $tbProz['MyDocuments'] = $proz + '\Dok'; $tbProz['LocalApplicationData'] = $proz + '\Lokal'; $tbProz['ApplicationData'] = $proz + '\Roaming'
        $h = [System.Collections.Generic.List[string]]::new()
        $l = Get-BibliothekenStandardWurzeln -Hinweise $h
        Assert-WaechterGleich 4 (& $unter $l $u.Wurzel) 'verschieden: vier Wurzeln aus beiden Ordnern'
        foreach ($e in @(($reg + '\Dok\Visual Studio 2022\Projects'), ($proz + '\Dok\Visual Studio 2019\Projects'), ($reg + '\Lokal\Microsoft\VisualStudio\17.0_t1\Extensions'),
                ($proz + '\Lokal\Microsoft\VisualStudio\16.0_t2\Extensions'))) { Assert-WaechterWahr (& $enthalten $l $e) ('verschieden: ' + $e) }
        Assert-WaechterGleich 2 $h.Count 'verschieden: zwei Hinweise'
        foreach ($a in @('MyDocuments', 'LocalApplicationData')) {
            $t = ''; foreach ($x in $h) { if ($x.IndexOf(' ' + $a + ':', $o) -ge 0) { $t = $x } }
            Assert-WaechterWahr ($t.IndexOf($reg, $o) -ge 0 -and $t.IndexOf($proz, $o) -ge 0 -and $t.IndexOf('beide', $o) -ge 0) ('verschieden: Hinweis ' + $a + ' nennt beide Ordner: ' + $t)
        }
        $tbReg['MyDocuments'] = $null; $tbReg['LocalApplicationData'] = $null
        $h = [System.Collections.Generic.List[string]]::new()
        $l = Get-BibliothekenStandardWurzeln -Hinweise $h
        Assert-WaechterGleich 2 (& $unter $l $proz) 'nicht ermittelbar: zwei Wurzeln aus GetFolderPath'
        Assert-WaechterGleich 0 (& $unter $l $reg) 'nicht ermittelbar: nichts aus dem Registry-Ordner'
        Assert-WaechterGleich 2 $h.Count 'nicht ermittelbar: zwei Hinweise'
        foreach ($x in $h) { Assert-WaechterWahr ($x.IndexOf('nur in ' + $proz, $o) -ge 0) ('nicht ermittelbar: Hinweis nennt den GetFolderPath-Ordner: ' + $x) }
        $tbWurf.An = $true
        $h = [System.Collections.Generic.List[string]]::new()
        $l = Get-BibliothekenBenutzerOrdner -Art 'MyDocuments' -Hinweise $h
        Assert-WaechterWahr ($l.Count -eq 1 -and [string]::Equals($l[0], $proz + '\Dok', $o)) 'Lesefehler: nur GetFolderPath'
        Assert-WaechterWahr ($h.Count -eq 1 -and $h[0].IndexOf('nicht lesbar', $o) -ge 0) ('Lesefehler: Hinweis: ' + ($h.ToArray() -join ' | '))
        $tbWurf.An = $false
        $tbReg['MyDocuments'] = $reg + '\Dok|x'
        $h = [System.Collections.Generic.List[string]]::new()
        $l = Get-BibliothekenBenutzerOrdner -Art 'MyDocuments' -Hinweise $h
        Assert-WaechterWahr ($l.Count -eq 1 -and [string]::Equals($l[0], $proz + '\Dok', $o)) 'unerlaubtes Zeichen: nur GetFolderPath'
        Assert-WaechterWahr ($h.Count -eq 1 -and $h[0].IndexOf('nicht erlaubt', $o) -ge 0) ('unerlaubtes Zeichen: Hinweis: ' + ($h.ToArray() -join ' | '))
        $tbProz['MyDocuments'] = ''
        $h = [System.Collections.Generic.List[string]]::new()
        $l = Get-BibliothekenBenutzerOrdner -Art 'MyDocuments' -Hinweise $h
        Assert-WaechterGleich 0 $l.Count 'beide unbrauchbar: kein Ordner'
        Assert-WaechterWahr ($h.Count -eq 1 -and $h[0].IndexOf('nicht gesucht', $o) -ge 0) ('beide unbrauchbar: Hinweis: ' + ($h.ToArray() -join ' | '))

        New-BibliothekenMuster
        $zeilen = Get-TestBibliothekenNuGetConfig -Quellen @(@{ N = 'Firma'; W = 'http://pakete.example.invalid/v3/index.json' })
        $cfgReg = Write-TestBibliothekenText -Ordner ($reg + '\Roaming\NuGet') -Name 'NuGet.Config' -Zeilen $zeilen
        $cfgProz = Write-TestBibliothekenText -Ordner ($proz + '\Roaming\NuGet') -Name 'NuGet.Config' -Zeilen $zeilen
        $script:BibliothekenNuGetBenutzerPfadTest = $null
        $nuget = {
            $lauf = New-BibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u)
            $orte = [System.Collections.Generic.List[string]]::new()
            try { foreach ($b in (Get-BibliothekenBenutzerNuGetBefunde -Lauf $lauf -Wurzeln ([string[]]@()))) { $orte.Add([string]$b.Ort) } }
            finally { $lauf.Sha.Dispose() }
            return @{ Orte = $orte; Warnungen = $lauf.Warnungen }
        }
        $r = & $nuget
        Assert-WaechterWahr (& $enthalten $r.Orte $cfgReg) 'NuGet verschieden: Datei im Registry-Ordner'
        Assert-WaechterWahr (& $enthalten $r.Orte $cfgProz) 'NuGet verschieden: Datei im GetFolderPath-Ordner'
        Assert-WaechterWahr ($r.Warnungen.Count -eq 1 -and $r.Warnungen[0].IndexOf('beide', $o) -ge 0) ('NuGet verschieden: ein Hinweis: ' + ($r.Warnungen.ToArray() -join ' | '))
        $tbReg['ApplicationData'] = $null
        $r = & $nuget
        Assert-WaechterFalsch (& $enthalten $r.Orte $cfgReg) 'NuGet nicht ermittelbar: Registry-Ordner nicht gesucht'
        Assert-WaechterWahr (& $enthalten $r.Orte $cfgProz) 'NuGet nicht ermittelbar: Datei im GetFolderPath-Ordner'
        Assert-WaechterWahr ($r.Warnungen.Count -eq 1 -and $r.Warnungen[0].IndexOf('nur in ' + $proz, $o) -ge 0) ('NuGet nicht ermittelbar: ein Hinweis: ' + ($r.Warnungen.ToArray() -join ' | '))
        $script:BibliothekenNuGetBenutzerPfadTest = ''
        $lauf = [pscustomobject]@{ Warnungen = [System.Collections.Generic.List[string]]::new() }
        $hl = [System.Collections.Generic.List[string]]::new()
        foreach ($x in @('Hinweis A', 'Hinweis A', 'Hinweis B')) { $hl.Add($x) }
        $script:BibliothekenWurzelHinweise.Add('Hinweis B')
        Add-BibliothekenOrdnerHinweise -Lauf $lauf -Hinweise $hl
        Assert-WaechterGleichExakt 'Hinweis A' ($lauf.Warnungen.ToArray() -join '|') 'Warnungen ohne Doppelte'
        $script:BibliothekenWurzelHinweise.Clear()

        $tbReg['LocalApplicationData'] = $reg + '\Lokal'; $tbReg['ApplicationData'] = $reg + '\Roaming'
        $h = [System.Collections.Generic.List[string]]::new()
        $oh = [System.Collections.Generic.List[string]]::new()
        $b = Get-BibliothekenPythonBasis -Hinweise $h -Ordnerhinweise $oh
        Assert-WaechterGleichExakt (($reg + '\Lokal') + '|' + ($proz + '\Lokal')) (@($b['Lokal']) -join '|') 'Python-Basis: Lokal aus beiden Ordnern, Registry zuerst'
        Assert-WaechterGleichExakt (($reg + '\Roaming') + '|' + ($proz + '\Roaming')) (@($b['Roaming']) -join '|') 'Python-Basis: Roaming aus beiden Ordnern'
        Assert-WaechterWahr ($h.Count -eq 1 -and $h[0].IndexOf('ProfileList', $o) -ge 0) ('Python-Basis: in -Hinweise nur ProgramData: ' + ($h.ToArray() -join ' | '))
        Assert-WaechterGleich 2 $oh.Count 'Python-Basis: zwei Hinweise zu Ordnern je Benutzer'
        $basis = @{ Profil = ''; Lokal = $b['Lokal']; Roaming = $b['Roaming']; Programme = ''; Programme86 = ''; Gemeinsam = $null; Laufwerk = '' }
        $hw = [System.Collections.Generic.List[string]]::new()
        $orte = Find-BibliothekenPythonOrte -Basis $basis -Installationen $null -Hinweise $hw
        $erwartet = @(
            @(($reg + '\Lokal\Programs\Python\Python312'), 'Python-Installation'), @(($proz + '\Lokal\Programs\Python\Python311'), 'Python-Installation'),
            @(($reg + '\Lokal\miniconda3'), 'conda'), @(($reg + '\Lokal\miniconda3\envs\e1'), 'conda'), @(($proz + '\Lokal\hatch\env\virtual\proj\v1'), 'venv'),
            @(($reg + '\Roaming\Python\Python312\site-packages'), 'Benutzer-site'), @(($proz + '\Roaming\uv\python\cpython-3.12'), 'Python-Installation'))
        foreach ($e in $erwartet) {
            $da = $false
            foreach ($x in $orte) { if ([string]::Equals([string]$x.Pfad, [string]$e[0], $oic) -and [string]::Equals([string]$x.Herkunft, [string]$e[1], $o)) { $da = $true } }
            Assert-WaechterWahr $da ('Python-Orte: ' + $e[1] + ' ' + $e[0])
        }
        Assert-WaechterGleich 0 $hw.Count ('Python-Orte: keine Hinweise: ' + ($hw.ToArray() -join ' | '))
        $basis['Lokal'] = $reg + '\Lokal'; $basis['Roaming'] = $null
        $pf = [System.Collections.Generic.List[string]]::new()
        foreach ($x in (Find-BibliothekenPythonOrte -Basis $basis -Installationen $null -Hinweise $hw)) { $pf.Add([string]$x.Pfad) }
        Assert-WaechterWahr (& $enthalten $pf ($reg + '\Lokal\Programs\Python\Python312')) 'Lokal als Text: Installation gefunden'
        Assert-WaechterGleich 0 (& $unter $pf $proz) 'Lokal als Text: nichts aus dem anderen Ordner'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Fehlalarm: signierte System32-DLL-Kopien in einem Projekt hoechstens Info' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        $lib = $p + '\lib'
        [void][System.IO.Directory]::CreateDirectory($lib)
        $sys = [Environment]::SystemDirectory
        $kopien = [System.Collections.Generic.List[string]]::new()
        foreach ($n in @('kernel32.dll', 'user32.dll', 'advapi32.dll', 'ws2_32.dll', 'crypt32.dll', 'combase.dll', 'ole32.dll', 'shlwapi.dll', 'version.dll', 'winhttp.dll')) {
            $quelle = [System.IO.Path]::Combine($sys, $n)
            if (-not [System.IO.File]::Exists($quelle)) { continue }
            $ziel = [System.IO.Path]::Combine($lib, $n)
            [System.IO.File]::Copy($quelle, $ziel)
            $sig = Get-WaechterSignatur -Pfad $ziel
            if ($sig.IstGueltig -and $sig.IstMicrosoft) { $kopien.Add($ziel) } else { [System.IO.File]::Delete($ziel) }
        }
        if ($kopien.Count -lt 2) { Skip-WaechterTest 'weniger als zwei gueltig signierte System32-Kopien' }
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p)) -EchteSignatur
        foreach ($f in $r.Funde) {
            Assert-WaechterGleichExakt 'Info' ([string]$f.Schwere) ('hoechstens Info: ' + (Get-TestBibliothekenUebersicht @($f)))
            Assert-WaechterGleichExakt 'Keine' ([string]$f.Aktion.Typ) 'keine Aktion'
        }
        Assert-WaechterGleich $kopien.Count $r.Statistik.PeDateien 'alle Kopien als Programmdatei gelesen'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Fehlalarm: .NET-Build-Ausgaben in bin/obj ohne Fund, fremde DLL nur Info' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        $bin = $p + '\bin\Debug\net8.0'; $obj = $p + '\obj\Debug\net8.0'
        $eigen = New-TestBibliothekenPeBytes -Net -Dll -Pdb ($obj + '\App.pdb')
        [void](Write-TestBibliothekenBytes -Ordner $bin -Name 'App.dll' -Bytes $eigen)
        [void](Write-TestBibliothekenBytes -Ordner $obj -Name 'App.dll' -Bytes $eigen)
        $starter = New-TestBibliothekenPeBytes -Pdb 'D:\a\_work\1\s\artifacts\obj\win-x64.Release\corehost\apphost\standalone\apphost.pdb'
        [void](Write-TestBibliothekenBytes -Ordner $bin -Name 'App.exe' -Bytes $starter)
        [void](Write-TestBibliothekenBytes -Ordner $obj -Name 'apphost.exe' -Bytes $starter)
        [void](Write-TestBibliothekenBytes -Ordner ($bin + '\ref') -Name 'App.dll' -Bytes (New-TestBibliothekenPeBytes -Net -Dll -Texte @('System.Runtime.CompilerServices.ReferenceAssemblyAttribute')))
        [void](Write-TestBibliothekenBytes -Ordner ($p + '\lib') -Name 'Signiert.dll' -Bytes (New-TestBibliothekenPeBytes -Dll))
        [void](Write-TestBibliothekenText -Ordner $obj -Name 'App.pdb' -Zeilen @('Microsoft C/C++ MSF 7.00'))
        $fremd = Write-TestBibliothekenBytes -Ordner ($p + '\lib') -Name 'Fremd.dll' -Bytes (New-TestBibliothekenPeBytes -Dll -Pdb 'C:\fremd\build\Fremd.pdb')
        $sig = @{ 'Signiert.dll' = (New-TestBibliothekenSignatur -Status 'Gueltig' -Cn 'Beispiel GmbH' -Aussteller 'Beispiel CA') }
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p)) -Signaturen $sig
        Assert-WaechterGleich 1 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $fremd) -Kategorie 'Vorkompilierte-Binaerdatei' -Schwere 'Info' -Aktion 'Keine' -Indikatoren @('vorkompiliert') -Fall 'Fremd.dll'
        Assert-WaechterWahr ($r.Statistik.Zwischendateien -ge 1) 'App.pdb als Zwischendatei uebersprungen'
        Assert-WaechterGleich 2 $r.Statistik.Signaturen 'Signatur nur fuer Signiert.dll und Fremd.dll geprueft'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Verdaechtige Zeichenketten nur im Speicher (ASCII, UTF-16, vertraut, schwach, getarnt im Projekt)' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $t = Get-TestBibliothekenTeile
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $pak = $nuget + '\pak\1.0.0\lib'
        $a = $pak + '\a.dll'; $b = $pak + '\b.dll'; $c = $pak + '\c.dll'; $d = $pak + '\d.dll'
        $dateien = @{
            $a = (New-TestBibliothekenPeBytes -Dll -Texte @($t.Konsole))
            $b = (New-TestBibliothekenPeBytes -Dll -Utf16Texte @($t.Konsole))
            $c = (New-TestBibliothekenPeBytes -Dll -Texte @($t.Konsole))
            $d = (New-TestBibliothekenPeBytes -Dll -Texte @($t.Schwach))
        }
        $sig = @{ 'c.dll' = (New-TestBibliothekenSignatur -Status 'Gueltig' -Cn 'Microsoft Corporation' -Microsoft) }
        $erg = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien $dateien -Zone 68 -Wurzel $nuget -Signaturen $sig
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg $a) -Kategorie 'Verdaechtige-Zeichenketten' -Schwere 'Hoch' -Aktion 'Datei' -Indikatoren @('conhost-headless') -Fall 'a.dll (ASCII)'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg $b) -Kategorie 'Verdaechtige-Zeichenketten' -Schwere 'Hoch' -Indikatoren @('conhost-headless') -Fall 'b.dll (UTF-16)'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg $c) -Kategorie 'Verdaechtige-Zeichenketten' -Schwere 'Info' -Fall 'c.dll (gueltig von Microsoft signiert)'
        Assert-WaechterGleich 0 (Get-TestBibliothekenBefundAnzahl $erg $d) 'd.dll: schwaches Merkmal allein ist kein Befund'
        $p = $u.Wurzel + '\p'
        $e = $p + '\assets\e.png'
        $erg2 = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien @{ $e = (New-TestBibliothekenPeBytes -Texte @($t.Konsole)) } -Zone 32 -Wurzel $p -ProjektWurzeln @($p)
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg2 $e) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Kritisch' -Indikatoren @('getarnte-programmdatei', 'conhost-headless') -Fall 'e.png im Projekt'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Packer-Abschnitte und hohe Entropie Mittel, Muster-Code still, vertraut nur Info' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $lib = $nuget + '\pak\1.0.0\lib'
        $upxBytes = New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1')
        $upx = Write-TestBibliothekenBytes -Ordner $lib -Name 'upx.dll' -Bytes $upxBytes
        $zufall = Write-TestBibliothekenBytes -Ordner $lib -Name 'zufall.dll' -Bytes (New-TestBibliothekenPeBytes -Dll -CodeGroesse 16384 -Code Zufall)
        $muster = Write-TestBibliothekenBytes -Ordner $lib -Name 'muster.dll' -Bytes (New-TestBibliothekenPeBytes -Dll -CodeGroesse 16384 -Code Muster)
        $vertraut = Write-TestBibliothekenBytes -Ordner $lib -Name 'vertraut.dll' -Bytes $upxBytes
        $sig = @{ 'vertraut.dll' = (New-TestBibliothekenSignatur -Status 'Gueltig' -Cn 'Microsoft Corporation' -Microsoft) }
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget)) -Signaturen $sig
        Assert-WaechterGleich 3 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $upx) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Aktion 'Datei' -Indikatoren @('gepackt') -Fall 'upx.dll'
        $z = Get-TestBibliothekenFund -Funde $r.Funde -Ort $zufall
        Assert-TestBibliothekenFund -Fund $z -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Aktion 'Datei' -Fall 'zufall.dll'
        Assert-WaechterWahr ([double]$z.Daten.Entropie -gt 7.2) 'Entropie ueber der Grenze'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $muster).Count 'Muster-Code (niedrige Entropie) still'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $vertraut) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Info' -Aktion 'Keine' -Fall 'vertraut.dll'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Injektions-Importe nur mit Importtabelle, Thread-Start und ohne .NET (im Speicher)' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $t = Get-TestBibliothekenTeile
        $alle = [string[]]@($t.Importe + $t.Thread)
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $lib = $nuget + '\pak\1.0.0\lib'
        $inj = $lib + '\inj.dll'; $ohne = $lib + '\ohne.dll'; $text = $lib + '\text.dll'; $net = $lib + '\net.dll'
        $dateien = @{
            $inj = (New-TestBibliothekenPeBytes -Dll -Importe $alle)
            $ohne = (New-TestBibliothekenPeBytes -Dll -Importe $t.Importe)
            $text = (New-TestBibliothekenPeBytes -Dll -Texte $alle)
            $net = (New-TestBibliothekenPeBytes -Dll -Net -Importe $alle)
        }
        $erg = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien $dateien -Zone 68 -Wurzel $nuget
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg $inj) -Kategorie 'Injektions-Importe' -Schwere 'Hoch' -Aktion 'Datei' -Indikatoren @('injektions-importe') -Fall 'inj.dll'
        Assert-WaechterGleich 0 (Get-TestBibliothekenBefundAnzahl $erg $ohne) 'ohne Thread-Start kein Befund'
        Assert-WaechterGleich 0 (Get-TestBibliothekenBefundAnzahl $erg $text) 'Namen nur als Text, ohne Importtabelle: kein Befund'
        Assert-WaechterGleich 0 (Get-TestBibliothekenBefundAnzahl $erg $net) '.NET: die Regel fuer Injektions-Importe gilt nicht'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'COFF-Archiv mit eingebettetem Programm Hoch, reine Objekte und kaputte Archive still' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $nat = $nuget + '\pak\1.0.0\lib\native'
        $ascii = [System.Text.Encoding]::ASCII
        $obj = $ascii.GetBytes('Objektcode-Platzhalter Write-Output test')
        $mit = Write-TestBibliothekenBytes -Ordner $nat -Name 'mit.lib' -Bytes (New-TestBibliothekenArchivBytes -Mitglieder @(@{ Name = 'a.obj'; Bytes = $obj }, @{ Name = 'eingebettetes_programm.dll'; Bytes = (New-TestBibliothekenPeBytes -Dll) }))
        $nur = Write-TestBibliothekenBytes -Ordner $nat -Name 'nur.lib' -Bytes (New-TestBibliothekenArchivBytes -Mitglieder @(@{ Name = 'a.obj'; Bytes = $obj }, @{ Name = 'b.obj'; Bytes = $obj }))
        $kaputt = Write-TestBibliothekenBytes -Ordner $nat -Name 'kaputt.lib' -Bytes ($ascii.GetBytes("!<arch>`n" + 'kein gueltiger Mitgliedskopf, nur Text'))
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget))
        Assert-WaechterGleich 1 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        $f = Get-TestBibliothekenFund -Funde $r.Funde -Ort $mit
        Assert-TestBibliothekenFund -Fund $f -Kategorie 'Lib-Archiv-mit-Programm' -Schwere 'Hoch' -Aktion 'Datei' -Indikatoren @('lib-archiv-programm') -Fall 'mit.lib'
        Assert-WaechterGleichExakt 'COFF-Archiv' ([string]$f.Dateityp) 'Dateityp'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $nur).Count 'nur Objekte'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $kaputt).Count 'kaputtes Archiv'
        Assert-WaechterGleich 3 $r.Statistik.Archive 'drei Archive gelesen'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Info-Funde: 10 einzeln, Rest im Sammelfund; Signaturgrenze je Wurzel (Ungeprueft)' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        $pe = New-TestBibliothekenPeBytes -Dll
        for ($i = 1; $i -le 13; $i++) { [void](Write-TestBibliothekenBytes -Ordner ($p + '\lib') -Name ('m' + $i.ToString('00', [System.Globalization.CultureInfo]::InvariantCulture) + '.dll') -Bytes $pe) }
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        $vk = Get-TestBibliothekenFunde -Funde $r.Funde -Kategorie 'Vorkompilierte-Binaerdatei'
        Assert-WaechterGleich 11 $vk.Count ('10 einzeln + 1 Sammelfund: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        $s = Get-TestBibliothekenFund -Funde $r.Funde -Ort $p
        Assert-TestBibliothekenFund -Fund $s -Kategorie 'Vorkompilierte-Binaerdatei' -Schwere 'Info' -Aktion 'Keine' -Indikatoren @('sammelfund') -Fall 'Sammelfund'
        Assert-WaechterGleich 3 ([int]$s.Daten.Anzahl) 'Sammelfund: Anzahl'
        Assert-WaechterGleichExakt 'Vorkompiliert' ([string]$s.Daten.Art) 'Sammelfund: Art'
        Assert-WaechterGleich 13 $r.Statistik.Signaturen 'Signaturen'
        $script:BibliothekenMaxSignaturPruefungen = 5
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-WaechterGleich 5 $r.Statistik.Signaturen 'Signaturgrenze'
        $s = Get-TestBibliothekenFund -Funde $r.Funde -Ort $p
        Assert-WaechterGleichExakt 'Ungeprueft' ([string]$s.Daten.Art) 'Sammelfund ungeprueft'
        Assert-WaechterGleich 8 ([int]$s.Daten.Anzahl) 'Sammelfund ungeprueft: Anzahl'
        Assert-WaechterGleich 6 @($r.Funde).Count '5 einzeln + Sammelfund'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Bekannter Hash (Kritisch, auch wenn schon gemeldet), Groessen-Vorauswahl, schon gemeldete Dateien still' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $lib = $nuget + '\pak\1.0.0\lib'
        $harmlos = Write-TestBibliothekenText -Ordner $lib -Name 'harmlos.txt' -Zeilen @('Write-Output test')
        $gepackt = Write-TestBibliothekenBytes -Ordner $lib -Name 'gepackt.dll' -Bytes (New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1'))
        $bytes = [System.IO.File]::ReadAllBytes($harmlos)
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $hash = $null
        try { $hash = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') } finally { $sha.Dispose() }
        $script:BibliothekenSchadHashes = @(@{ Sha256 = $hash; Name = 'Testeintrag'; Quelle = 'Test'; Groesse = $bytes.Length })
        $k = New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget)
        [void](Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $harmlos -Schwere 'Kritisch')
        [void](Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $gepackt -Schwere 'Mittel')
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        Assert-WaechterGleich 1 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $harmlos) -Kategorie 'Bekannter-Schadcode-Hash' -Schwere 'Kritisch' -Aktion 'Datei' -Indikatoren @('bekannter-hash') -Fall 'harmlos.txt'
        Assert-WaechterGleich 1 $r.Statistik.SchonGemeldet 'gepackt.dll schon gemeldet'
        $script:BibliothekenSchadHashes = @(@{ Sha256 = $hash; Name = 'Testeintrag'; Quelle = 'Test'; Groesse = ($bytes.Length + 1) })
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget))
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $harmlos).Count 'andere Groesse: kein Hash-Fund'
        Assert-WaechterGleich 1 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $gepackt).Count 'ohne Vormerkung gemeldet'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'CMake: Still im eigenen Build-Ordner, Info/Niedrig aus fremdem, Hindernisse bleiben Hoch/Kritisch' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $tbProfil = 'C:\Users\Beispiel'
        function Get-ProjektProfilOrdner { $l = [System.Collections.Generic.List[string]]::new(); $l.Add($tbProfil); return ,$l }
        $p = $u.Wurzel + '\p'
        $b1 = $p + '\b1'; $b2 = $p + '\b2'
        $cache = { param([string]$Ordner) return [string[]]@('# This is the CMakeCache file.', 'CMAKE_BUILD_TYPE:STRING=Debug', ('CMAKE_CACHEFILE_DIR:INTERNAL=' + $Ordner), 'CMAKE_HOME_DIRECTORY:INTERNAL=C:/example/quelle') }
        [void](Write-TestBibliothekenText -Ordner $b1 -Name 'CMakeCache.txt' -Zeilen (& $cache $b1.Replace('\', '/')))
        [void](Write-TestBibliothekenText -Ordner $b2 -Name 'CMakeCache.txt' -Zeilen (& $cache 'C:/Users/Beispiel/build'))
        $bin = New-TestBibliothekenPeBytes -Pdb 'C:\Users\Beispiel\build\CMakeFiles\CMakeScratch\TryCompile-x\cmTC.pdb' -Texte @('INFO:sizeof_dptr[00000008]')
        $still = Write-TestBibliothekenBytes -Ordner ($b1 + '\CMakeFiles\3.28.1') -Name 'CMakeDetermineCompilerABI_C.bin' -Bytes $bin
        $abi = Write-TestBibliothekenBytes -Ordner ($b2 + '\CMakeFiles\3.28.1') -Name 'CMakeDetermineCompilerABI_C.bin' -Bytes $bin
        $versteckt = Write-TestBibliothekenBytes -Ordner ($b2 + '\CMakeFiles\3.28.1') -Name 'versteckt.bin' -Bytes $bin
        [System.IO.File]::SetAttributes($versteckt, [System.IO.FileAttributes]::Hidden)
        $doppelt = Write-TestBibliothekenBytes -Ordner ($b2 + '\CMakeFiles\3.28.1') -Name 'bild.png.bin' -Bytes $bin
        $ref = Write-TestBibliothekenBytes -Ordner ($b2 + '\CMakeFiles\3.28.1') -Name 'ref.bin' -Bytes $bin
        $k = New-TestBibliothekenKontext -Umgebung $u -Projekte @($p)
        $k.Cache['Projekte.Referenzen'] = [string[]]@('ref.bin')
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        Assert-WaechterGleich 4 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $still).Count 'eigener Build-Ordner: still'
        $f = Get-TestBibliothekenFund -Funde $r.Funde -Ort $abi
        Assert-TestBibliothekenFund -Fund $f -Kategorie 'Getarnte-Programmdatei' -Schwere 'Info' -Aktion 'Keine' -Indikatoren @('cmake-testprogramm') -Fall 'ABI-Programm (Profil)'
        Assert-WaechterWahr (([string]$f.Titel).StartsWith('CMake-Testprogramm', [System.StringComparison]::Ordinal)) 'Titel CMake-Testprogramm'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $versteckt) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Indikatoren @('getarnte-programmdatei') -Fall 'versteckt'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $doppelt) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Fall 'doppelte Endung'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $ref) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Kritisch' -Fall 'verwendet'
        $tbProfil = 'C:\Users\Beispie'
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $abi) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Niedrig' -Aktion 'Datei' -Indikatoren @('cmake-testprogramm') -Fall 'ABI-Programm (kein Profil)'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'ClickOnce: .deploy nur mit passendem Manifest (Groesse, SHA-256/SHA-1) still' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        $pe = New-TestBibliothekenPeBytes -Dll
        $sha256 = [System.Security.Cryptography.SHA256]::Create(); $sha1 = [System.Security.Cryptography.SHA1]::Create()
        $h256 = $null; $h1 = $null
        try { $h256 = [Convert]::ToBase64String($sha256.ComputeHash($pe)); $h1 = [Convert]::ToBase64String($sha1.ComputeHash($pe)) } finally { $sha256.Dispose(); $sha1.Dispose() }
        $manifest = {
            param([string]$Name, [string]$Algorithmus, [string]$Wert, [long]$Groesse)
            return [string[]]@('<?xml version="1.0" encoding="utf-8"?>', '<asmv1:assembly xmlns:asmv1="urn:test:asm.v1" xmlns:dsig="urn:test:dsig">',
                ('  <file name="' + $Name + '" size="' + $Groesse + '">'), '    <hash>', '      <dsig:Transforms><dsig:Transform Algorithm="urn:test:identity" /></dsig:Transforms>',
                ('      <dsig:DigestMethod Algorithm="urn:test:xmldsig#' + $Algorithmus + '" />'), ('      <dsig:DigestValue>' + $Wert + '</dsig:DigestValue>'), '    </hash>', '  </file>',
                '</asmv1:assembly>')
        }
        $d1 = Write-TestBibliothekenBytes -Ordner ($p + '\pub1') -Name 'App.dll.deploy' -Bytes $pe
        [void](Write-TestBibliothekenText -Ordner ($p + '\pub1') -Name 'App.exe.manifest' -Zeilen (& $manifest 'App.dll' 'sha256' $h256 $pe.Length))
        $d2 = Write-TestBibliothekenBytes -Ordner ($p + '\pub2\bin') -Name 'Lib.dll.deploy' -Bytes $pe
        [void](Write-TestBibliothekenText -Ordner ($p + '\pub2') -Name 'Lib.exe.manifest' -Zeilen (& $manifest 'bin\Lib.dll' 'sha1' $h1 $pe.Length))
        $d3 = Write-TestBibliothekenBytes -Ordner ($p + '\pub3') -Name 'App.dll.deploy' -Bytes $pe
        [void](Write-TestBibliothekenText -Ordner ($p + '\pub3') -Name 'App.exe.manifest' -Zeilen (& $manifest 'App.dll' 'sha256' $h1 $pe.Length))
        $d4 = Write-TestBibliothekenBytes -Ordner ($p + '\pub4') -Name 'App.dll.deploy' -Bytes $pe
        [void](Write-TestBibliothekenText -Ordner ($p + '\pub4') -Name 'App.exe.manifest' -Zeilen (& $manifest 'Andere.dll' 'sha256' $h256 $pe.Length))
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-WaechterGleich 2 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $d1).Count 'pub1: Manifest im selben Ordner (SHA-256)'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $d2).Count 'pub2: Manifest eine Ebene hoeher (SHA-1)'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $d3) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Fall 'pub3: falsche Pruefsumme'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $d4) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Fall 'pub4: andere Datei im Manifest'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'WDK: testsignierter Treiber aus eigenem Treiberprojekt Info, sonst Mittel; manipulierte Signatur Mittel' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        $upx = New-TestBibliothekenPeBytes -Sektionen @('UPX0', 'UPX1')
        $vcx = { param([string]$Zusatz) return [string[]]@('<?xml version="1.0" encoding="utf-8"?>', '<Project DefaultTargets="Build" xmlns="urn:test:msbuild">', '  <PropertyGroup Label="Configuration">', $Zusatz, '  </PropertyGroup>', '</Project>') }
        [void](Write-TestBibliothekenText -Ordner ($p + '\drv') -Name 'treiber.vcxproj' -Zeilen (& $vcx '    <DriverType>KMDF</DriverType><TargetName>meintreiber</TargetName>'))
        $s1 = Write-TestBibliothekenBytes -Ordner ($p + '\drv\x64\Debug') -Name 'meintreiber.sys' -Bytes $upx
        [void](Write-TestBibliothekenText -Ordner ($p + '\sln2') -Name 'Loesung.sln' -Zeilen @('Microsoft Visual Studio Solution File, Format Version 12.00'))
        [void](Write-TestBibliothekenText -Ordner ($p + '\sln2\treiber2') -Name 'treiber2.vcxproj' -Zeilen (& $vcx '    <DriverType>KMDF</DriverType>'))
        $s2 = Write-TestBibliothekenBytes -Ordner ($p + '\sln2\x64\Release') -Name 'treiber2.sys' -Bytes $upx
        [void](Write-TestBibliothekenText -Ordner ($p + '\app') -Name 'app.vcxproj' -Zeilen (& $vcx '    <ConfigurationType>Application</ConfigurationType>'))
        $s3 = Write-TestBibliothekenBytes -Ordner ($p + '\app\x64\Debug') -Name 'app.sys' -Bytes $upx
        [void](Write-TestBibliothekenText -Ordner ($p + '\drv3') -Name 'dritter.vcxproj' -Zeilen (& $vcx '    <DriverType>KMDF</DriverType><TargetName>dritter</TargetName>'))
        $s4 = Write-TestBibliothekenBytes -Ordner ($p + '\drv3\x64\Debug') -Name 'dritter.sys' -Bytes $upx
        $manip = Write-TestBibliothekenBytes -Ordner ($p + '\lib') -Name 'manip.dll' -Bytes (New-TestBibliothekenPeBytes -Dll)
        $wdk = New-TestBibliothekenSignatur -Status 'NichtVertrauenswuerdig' -Cn 'WDKTestCert tester,133012345678901234'
        $sig = @{ 'meintreiber.sys' = $wdk; 'treiber2.sys' = $wdk; 'app.sys' = $wdk
            'dritter.sys' = (New-TestBibliothekenSignatur -Status 'NichtVertrauenswuerdig' -Cn 'Fremder Hersteller' -Aussteller 'Fremde CA')
            'manip.dll' = (New-TestBibliothekenSignatur -Status 'Manipuliert' -Cn 'Beispiel GmbH' -Aussteller 'Beispiel CA') }
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p)) -Signaturen $sig
        Assert-WaechterGleich 5 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $s1) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Info' -Aktion 'Keine' -Fall 'Treiberprojekt-Ausgabe'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $s2) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Info' -Fall 'Projektmappen-Ausgabe'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $s3) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Aktion 'Datei' -Fall 'kein Treiberprojekt'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $s4) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Fall 'fremder Signierer'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $manip) -Kategorie 'Vorkompilierte-Binaerdatei' -Schwere 'Mittel' -Aktion 'Datei' -Indikatoren @('signatur-manipuliert') -Fall 'manipulierte Signatur'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'NuGet-Skripte (tools\init.ps1 Info, uninstall still, starkes Merkmal im Speicher Kritisch)' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $p = $u.Wurzel + '\p'
        $init = Write-TestBibliothekenText -Ordner ($nuget + '\pak\1.0.0\tools') -Name 'init.ps1' -Zeilen @('Write-Output test')
        $un = Write-TestBibliothekenText -Ordner ($nuget + '\pak2\2.0.0\tools') -Name 'uninstall.ps1' -Zeilen @('Write-Output test')
        $content = Write-TestBibliothekenText -Ordner ($nuget + '\pak3\3.0.0\content') -Name 'init.ps1' -Zeilen @('Write-Output test')
        $proj = Write-TestBibliothekenText -Ordner ($p + '\tools') -Name 'init.ps1' -Zeilen @('Write-Output test')
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget) -Projekte @($p))
        Assert-WaechterGleich 1 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $init) -Kategorie 'NuGet-Skript' -Schwere 'Info' -Aktion 'Keine' -Indikatoren @('nuget-skript') -Fall 'tools\init.ps1'
        foreach ($x in @($un, $content, $proj)) { Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $x).Count ('still: ' + $x.Substring($u.Wurzel.Length)) }
        $t = Get-TestBibliothekenTeile
        $stark = $nuget + '\pak4\4.0.0\tools\install.ps1'
        $erg = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien @{ $stark = (ConvertTo-TestBibliothekenBytes -Text ('Start-Sleep 1' + "`r`n" + $t.Konsole + "`r`n")) } -Zone 68 -Wurzel $nuget
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg $stark) -Kategorie 'NuGet-Skript' -Schwere 'Kritisch' -Aktion 'Datei' -Indikatoren @('nuget-skript', 'conhost-headless') -Fall 'install.ps1 (Speicher)'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'NuGet-Build (.targets/.props): Exec beide Lesarten, verschachtelt Mittel, Download/Inline Hoch' -Skript {
    $u = New-TestBibliothekenUmgebung
    $alt = Set-TestBibliothekenUmgebung -Werte @{ WAECHTER_TEST_BIB_A = 'sub'; WAECHTER_TEST_BIB_N = '%WAECHTER_TEST_BIB_A%' }
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $pak = $nuget + '\pak\1.0.0'
        $ziel = { param([string]$Inhalt) return [string[]]@('<Project>', '  <Target Name="T" BeforeTargets="Build">', ('    ' + $Inhalt), '  </Target>', '</Project>') }
        $verschachtelt = Write-TestBibliothekenText -Ordner ($pak + '\build') -Name 'pak.targets' -Zeilen (& $ziel '<Exec Command="%WAECHTER_TEST_BIB_N% /c echo test" />')
        $harmlos = Write-TestBibliothekenText -Ordner ($pak + '\buildTransitive') -Name 'pak.props' -Zeilen (& $ziel '<Exec Command="echo test" />')
        $ausserhalb = Write-TestBibliothekenText -Ordner ($pak + '\lib') -Name 'pak.targets' -Zeilen (& $ziel '<Exec Command="%WAECHTER_TEST_BIB_N% /c echo test" />')
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget))
        Assert-WaechterGleich 1 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $verschachtelt) -Kategorie 'NuGet-Build-Befehl' -Schwere 'Mittel' -Aktion 'Datei' -Indikatoren @('verschachtelte-variable') -Fall 'verschachtelte Variable'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $harmlos).Count 'echo test still'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $ausserhalb).Count 'lib\: kein Build-Ordner'
        $t = Get-TestBibliothekenTeile
        $alt2 = Set-TestBibliothekenUmgebung -Werte @{ WAECHTER_TEST_BIB_K = $t.Konsole }
        try {
            $b = $nuget + '\pak5\5.0.0\build'
            $dateien = @{
                ($b + '\konsole.targets') = (ConvertTo-TestBibliothekenBytes -Text ((& $ziel ('<Exec Command="' + $t.Konsole + '" />')) -join "`r`n"))
                ($b + '\versteckt.targets') = (ConvertTo-TestBibliothekenBytes -Text ((& $ziel ('<Exec Command="' + $t.Versteckt.Replace('"', '&quot;') + '" />')) -join "`r`n"))
                ($b + '\laden.targets') = (ConvertTo-TestBibliothekenBytes -Text ((& $ziel $t.Download) -join "`r`n"))
                ($b + '\inline.props') = (ConvertTo-TestBibliothekenBytes -Text ('<Project>' + "`r`n" + $t.Inline + "`r`n" + '</Project>'))
                ($b + '\variable.targets') = (ConvertTo-TestBibliothekenBytes -Text ((& $ziel '<Exec Command="%WAECHTER_TEST_BIB_K%" />') -join "`r`n"))
            }
            $erg = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien $dateien -Zone 68 -Wurzel $nuget
            Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg ($b + '\konsole.targets')) -Kategorie 'NuGet-Build-Befehl' -Schwere 'Kritisch' -Indikatoren @('conhost-headless') -Fall 'Exec Konsole'
            Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg ($b + '\versteckt.targets')) -Kategorie 'NuGet-Build-Befehl' -Schwere 'Hoch' -Fall 'Exec versteckt (HTML-kodiert)'
            Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg ($b + '\laden.targets')) -Kategorie 'NuGet-Build-Befehl' -Schwere 'Hoch' -Indikatoren @(('msbuild-down' + 'loadfile')) -Fall 'Download-Aufgabe'
            Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg ($b + '\inline.props')) -Kategorie 'NuGet-Build-Befehl' -Schwere 'Hoch' -Indikatoren @('msbuild-inline-task') -Fall 'Inline-Aufgabe'
            Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg ($b + '\variable.targets')) -Kategorie 'NuGet-Build-Befehl' -Schwere 'Kritisch' -Indikatoren @('conhost-headless') -Fall 'Exec ueber %NAME% (ersetzte Lesart)'
        } finally { Restore-TestBibliothekenUmgebung -Werte $alt2 }
    } finally { Reset-TestBibliothekenHaken; Restore-TestBibliothekenUmgebung -Werte $alt; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'nuget.config: je unsichere Quelle ein Fund Mittel, fremde und abgeschaltete Quellen ein Info-Fund je Datei, Passwort nie im Fund' -Skript {
    $u = New-TestBibliothekenUmgebung
    $alt = Set-TestBibliothekenUmgebung -Werte @{ WAECHTER_TEST_BIB_P = 'wert-aus-der-umgebung' }
    try {
        Set-TestBibliothekenHaken
        $tbNetzLw = Get-WaechterTestFreiesLaufwerk
        $tbZugriffe = [System.Collections.Generic.List[string]]::new()
        $tbOrigAttr = ${function:Get-WaechterPfadAttribute}
        $tbOrigLink = ${function:Get-WaechterLinkDaten}
        $tbLinkFake = @{}
        . $script:TestBibliothekenNetzStubs
        $p = $u.Wurzel + '\p'
        $pw = 'tb-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
        $zugang = 'zg-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
        $quellen = @(@{ N = 'Unverschluesselt'; W = 'http://pakete.example.invalid/v3/index.json' }, @{ N = 'NackteIp'; W = 'https://203.0.113.7/v3/index.json' },
            @{ N = 'Freigabe'; W = '\\server.invalid\pakete' }, @{ N = 'Unterrechner'; W = 'http://pakete.localhost/v3/index.json' },
            @{ N = 'Firma'; W = ('https://name:' + $zugang + '@pakete.example.invalid/v3/index.json') }, @{ N = 'AltHttp'; W = 'http://alt.example.invalid/v3/index.json' },
            @{ N = 'Offiziell'; W = 'https://api.nuget.org/v3/index.json' }, @{ N = 'Lokal'; W = 'http://localhost:5000/v3/index.json' },
            @{ N = 'Ordner'; W = 'C:\Pakete\lokal' }, @{ N = 'Privat'; W = 'https://10.0.0.5/v3/index.json' })
        $zugaenge = @(@{ N = 'Unverschluesselt'; W = $pw }, @{ N = 'Firma'; W = '%WAECHTER_TEST_BIB_P%' }, @{ N = 'NackteIp'; W = '' }, @{ N = 'Freigabe'; W = '   ' })
        $cfg = Write-TestBibliothekenText -Ordner $p -Name 'nuget.config' -Zeilen (Get-TestBibliothekenNuGetConfig -Quellen $quellen -Zugaenge $zugaenge -Abgeschaltet @('AltHttp'))
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        $f = Get-TestBibliothekenFunde -Funde $r.Funde -Ort $cfg
        Assert-WaechterGleich 6 $f.Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        foreach ($i in @(@('nuget-quelle-http', 2), @('nuget-quelle-ip', 1), @('nuget-quelle-netzwerk', 1), @('nuget-klartext-passwort', 1))) {
            $mit = 0
            foreach ($x in $f) {
                if (Test-TestBibliothekenIndikator -Fund $x -Name $i[0]) {
                    $mit++
                    Assert-TestBibliothekenFund -Fund $x -Kategorie 'NuGet-Quelle' -Schwere 'Mittel' -Aktion 'Keine' -Fall $i[0]
                }
            }
            Assert-WaechterGleich $i[1] $mit ('Funde mit ' + $i[0])
        }
        $info = $null
        foreach ($x in $f) { if (Test-TestBibliothekenIndikator -Fund $x -Name 'nuget-quelle-fremd') { $info = $x } }
        Assert-TestBibliothekenFund -Fund $info -Kategorie 'NuGet-Quelle' -Schwere 'Info' -Aktion 'Keine' -Indikatoren @('nuget-quelle-fremd') -Fall 'fremd und abgeschaltet'
        $w = [string]$info.Wert
        Assert-WaechterWahr ($w.IndexOf('Firma = https://***@pakete.example.invalid/', [System.StringComparison]::Ordinal) -ge 0) 'Info nennt Firma, Benutzerangaben maskiert'
        Assert-WaechterWahr ($w.IndexOf('AltHttp = http://alt.example.invalid/v3/index.json (abgeschaltet)', [System.StringComparison]::Ordinal) -ge 0) 'Info nennt die abgeschaltete http-Quelle'
        foreach ($n in @('Offiziell', 'Lokal', 'Ordner', 'Privat', 'Unverschluesselt')) { Assert-WaechterFalsch ($w.IndexOf(($n + ' = '), [System.StringComparison]::Ordinal) -ge 0) ('nicht im Info-Fund: ' + $n) }
        $json = ConvertTo-Json -InputObject @($r.Funde) -Depth 12 -Compress
        Assert-WaechterFalsch ($json.IndexOf($pw, [System.StringComparison]::Ordinal) -ge 0) 'Passwort steht nicht im Fund'
        Assert-WaechterFalsch ($json.IndexOf($zugang, [System.StringComparison]::Ordinal) -ge 0) 'Benutzerangaben der Adresse stehen nicht im Fund'
        foreach ($e in $r.Log) {
            Assert-WaechterFalsch (([string]$e.Text).IndexOf($pw, [System.StringComparison]::Ordinal) -ge 0) 'Passwort steht nicht im Log'
            Assert-WaechterFalsch (([string]$e.Text).IndexOf($zugang, [System.StringComparison]::Ordinal) -ge 0) 'Benutzerangaben stehen nicht im Log'
        }
        Assert-TestBibliothekenNurLokal -Zugriffe $tbZugriffe -NetzLaufwerk $tbNetzLw
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_BIB_P', $null, 'Process')
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-WaechterGleich 7 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $cfg).Count 'nicht gesetzte Variable: Passwort steht so in der Datei'
    } finally { Reset-TestBibliothekenHaken; Restore-TestBibliothekenUmgebung -Werte $alt; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Benutzerweite NuGet.Config einmal je Lauf, nie doppelt, abschaltbar' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $roaming = $u.Wurzel + '\roaming'
        $p = $u.Wurzel + '\p'
        [void][System.IO.Directory]::CreateDirectory($p)
        $cfg = Write-TestBibliothekenText -Ordner ($roaming + '\NuGet') -Name 'NuGet.Config' -Zeilen (Get-TestBibliothekenNuGetConfig -Quellen @(@{ N = 'Firma'; W = 'http://pakete.example.invalid/v3/index.json' }))
        $script:BibliothekenNuGetBenutzerPfadTest = $cfg
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $cfg) -Kategorie 'NuGet-Quelle' -Schwere 'Mittel' -Aktion 'Keine' -Indikatoren @('nuget-quelle-http') -Fall 'Benutzer-NuGet.Config'
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p, $roaming))
        Assert-WaechterGleich 1 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $cfg).Count 'unter einer Wurzel: nur einmal'
        $script:BibliothekenNuGetBenutzerPfadTest = ''
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-WaechterGleich 0 @($r.Funde).Count 'abgeschaltet'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Erweiterungen: minifiziertes JS mit child_process fuer git still, starke Merkmale (VS Code, VS, .psm1) gemeldet, Projekt-JS nicht' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $t = Get-TestBibliothekenTeile
        $code = $u.Wurzel + '\h\.vscode\extensions'
        $js = '"use strict";var e=require("' + $t.KindProzess + '"),t=require("path");function n(r){return new Promise(function(o,i){e.execFile("git",["status","--porcelain"],{cwd:r},function(s,a){s?i(s):o(a)})})}exports.activate=function(r){n(r.extensionPath)};'
        $mini = Write-TestBibliothekenText -Ordner ($code + '\erw.beispiel-1.0.0\dist') -Name 'extension.js' -Zeilen @($js)
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($code))
        Assert-WaechterGleich 0 @($r.Funde).Count ('minifiziertes JS still: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-WaechterGleich 1 $r.Statistik.Geoeffnet 'extension.js gelesen'
        $main = $code + '\erw2-1.0.0\out\main.js'
        $vs = $u.Wurzel + '\h\Microsoft\VisualStudio\17.0\Extensions'
        $tool = $vs + '\abc\tool.ps1'; $modul = $vs + '\abc\modul.psm1'
        $erg = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien @{ $main = (ConvertTo-TestBibliothekenBytes -Text ('const x = "' + $t.Konsole + '";')) } -Zone 72 -Wurzel $code
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg $main) -Kategorie 'Erweiterung-Skript' -Schwere 'Hoch' -Aktion 'Datei' -Indikatoren @('conhost-headless') -Fall 'VS Code main.js'
        $erg = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien @{ $tool = (ConvertTo-TestBibliothekenBytes -Text $t.Konsole); $modul = (ConvertTo-TestBibliothekenBytes -Text $t.Versteckt) } -Zone 72 -Wurzel $vs
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenEinBefund $erg $tool) -Kategorie 'Erweiterung-Skript' -Schwere 'Hoch' -Fall 'VS tool.ps1'
        Assert-WaechterWahr ((Get-TestBibliothekenBefundAnzahl $erg $modul) -le 1) 'modul.psm1 hoechstens ein Befund'
        $p = $u.Wurzel + '\p'
        $app = $p + '\src\app.js'
        $erg = Get-TestBibliothekenSpeicherBefunde -Umgebung $u -Dateien @{ $app = (ConvertTo-TestBibliothekenBytes -Text ('const x = "' + $t.Konsole + '";')) } -Zone 32 -Wurzel $p -ProjektWurzeln @($p)
        Assert-WaechterGleich 0 (Get-TestBibliothekenBefundAnzahl $erg $app) 'Projekt-JS: Sache des Moduls Projekte'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Lesarten genau einmal ersetzt, Rest/Verschachtelt; ClearTextPassword ueber Test-WaechterKlartextPasswort (leer und nur Verweise still)' -Skript {
    New-BibliothekenMuster
    $alt = Set-TestBibliothekenUmgebung -Werte @{ WAECHTER_TEST_BIB_A = 'sub'; WAECHTER_TEST_BIB_N = '%WAECHTER_TEST_BIB_A%'; WAECHTER_TEST_BIB_LEER = $null }
    try {
        $l = Get-BibliothekenLesarten -Text '%WAECHTER_TEST_BIB_A%\x'
        Assert-WaechterGleich 2 $l.Texte.Length 'Unklar: zwei Lesarten'
        Assert-WaechterGleichExakt '%WAECHTER_TEST_BIB_A%\x' $l.Texte[0] 'woertlich zuerst'
        Assert-WaechterGleichExakt 'sub\x' $l.Texte[1] 'einmal ersetzt'
        Assert-WaechterFalsch $l.Rest 'kein Rest'
        Assert-WaechterFalsch $l.Verschachtelt 'nicht verschachtelt'
        $l = Get-BibliothekenLesarten -Text '%WAECHTER_TEST_BIB_A%\x' -Ersetzen 'Ja'
        Assert-WaechterGleich 1 $l.Texte.Length 'Ja: nur die ersetzte Lesart'
        Assert-WaechterGleichExakt 'sub\x' $l.Texte[0] 'Ja: ersetzt'
        $l = Get-BibliothekenLesarten -Text '%WAECHTER_TEST_BIB_N%'
        Assert-WaechterGleich 2 $l.Texte.Length 'verschachtelt: zwei Lesarten'
        Assert-WaechterGleichExakt '%WAECHTER_TEST_BIB_A%' $l.Texte[1] 'nie zweimal ersetzt'
        Assert-WaechterWahr $l.Rest 'verschachtelt: Rest'
        Assert-WaechterWahr $l.Verschachtelt 'verschachtelt'
        $l = Get-BibliothekenLesarten -Text '%WAECHTER_TEST_BIB_LEER%\y'
        Assert-WaechterGleich 1 $l.Texte.Length 'nicht gesetzt: nur woertlich'
        Assert-WaechterWahr $l.Rest 'nicht gesetzt: Rest'
        Assert-WaechterFalsch $l.Verschachtelt 'nicht gesetzt: nicht verschachtelt'
        Assert-WaechterFalsch (Test-WaechterKlartextPasswort -Wert '%WAECHTER_TEST_BIB_A%') 'nur gesetzter Verweis: still'
        Assert-WaechterFalsch (Test-WaechterKlartextPasswort -Wert '%WAECHTER_TEST_BIB_A%%WAECHTER_TEST_BIB_N%') 'zwei gesetzte Verweise: still'
        Assert-WaechterWahr (Test-WaechterKlartextPasswort -Wert 'x%WAECHTER_TEST_BIB_A%') 'Text ausserhalb der Verweise'
        Assert-WaechterWahr (Test-WaechterKlartextPasswort -Wert '%WAECHTER_TEST_BIB_LEER%') 'nicht gesetzte Variable'
        Assert-WaechterFalsch (Test-WaechterKlartextPasswort -Wert '') 'leer: still'
        Assert-WaechterFalsch (Test-WaechterKlartextPasswort -Wert (' ' + [char]9 + ' ')) 'nur ASCII-Leerraum: still'
        Assert-WaechterWahr (Test-WaechterKlartextPasswort -Wert ([string][char]0xA0)) 'U+00A0 ist kein ASCII-Leerraum: Klartext'
    } finally { Restore-TestBibliothekenUmgebung -Werte $alt }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Python InstallPath roh gelesen, REG_EXPAND_SZ einmal, REG_SZ beide Lesarten, Rest als Notiz' -Skript {
    $alt = Set-TestBibliothekenUmgebung -Werte @{ WAECHTER_TEST_BIB_A = 'sub'; WAECHTER_TEST_BIB_N = '%WAECHTER_TEST_BIB_A%' }
    try {
        New-BibliothekenMuster
        $key = New-WaechterTestRegistrySchluessel -Name 'Python'
        Set-WaechterTestRegistryWert -Schluessel ($key + '\Beispiel\3.12\InstallPath') -Name '' -Wert '%WAECHTER_TEST_BIB_A%\py312' -Art 'ExpandString'
        Set-WaechterTestRegistryWert -Schluessel ($key + '\Beispiel\3.11\InstallPath') -Name '' -Wert 'C:\x\%WAECHTER_TEST_BIB_A%\py311' -Art 'String'
        Set-WaechterTestRegistryWert -Schluessel ($key + '\Beispiel\1.0\InstallPath') -Name '' -Wert '%WAECHTER_TEST_BIB_N%\py310' -Art 'String'
        Set-WaechterTestRegistryWert -Schluessel ($key + '\Beispiel\2.0\InstallPath') -Name '' -Wert 5 -Art 'DWord'
        Set-WaechterTestRegistryWert -Schluessel ($key + '\Beispiel\3.9\InstallPath') -Name '' -Wert '  "C:\Programme\Py39"  ' -Art 'String'
        $hinweise = [System.Collections.Generic.List[string]]::new()
        $notizen = [System.Collections.Generic.List[string]]::new()
        $liste = Get-BibliothekenPythonRegistryPfade -Hinweise $hinweise -Notizen $notizen -Unterschluessel ($key.Substring(6)) -NurBenutzer
        Assert-WaechterGleich 6 $liste.Count ('Suchorte: ' + ($liste.ToArray() -join ' | '))
        foreach ($e in @('sub\py312', 'C:\x\%WAECHTER_TEST_BIB_A%\py311', 'C:\x\sub\py311', '%WAECHTER_TEST_BIB_N%\py310', '%WAECHTER_TEST_BIB_A%\py310', 'C:\Programme\Py39')) {
            Assert-WaechterWahr ($liste.Contains($e)) ('Suchort ' + $e)
        }
        Assert-WaechterFalsch ($liste.Contains('%WAECHTER_TEST_BIB_A%\py312')) 'REG_EXPAND_SZ: keine woertliche Lesart'
        Assert-WaechterFalsch ($liste.Contains('sub\py310')) 'nie zweimal ersetzt'
        Assert-WaechterGleich 1 $notizen.Count 'eine Notiz (Rest)'
        Assert-WaechterWahr ($notizen[0].StartsWith('Registry Beispiel\1.0\InstallPath (', [System.StringComparison]::Ordinal)) 'Notiz nennt den Wert'
        Assert-WaechterGleich 0 $hinweise.Count 'keine Hinweise'
    } finally { Restore-TestBibliothekenUmgebung -Werte $alt }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Wurzel mit %NAME% im Ordnernamen nie ersetzt, Defender dafuer gesperrt' -Skript {
    $u = New-TestBibliothekenUmgebung
    $alt = Set-TestBibliothekenUmgebung -Werte @{ WAECHTER_TEST_BIB_A = 'sub'; WAECHTER_TEST_BIB_LEER = $null }
    try {
        Set-TestBibliothekenHaken
        $upx = New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1')
        $r1 = $u.Wurzel + '\r\%WAECHTER_TEST_BIB_A%'
        $x = Write-TestBibliothekenBytes -Ordner $r1 -Name 'x.dll' -Bytes $upx
        $y = Write-TestBibliothekenBytes -Ordner ($u.Wurzel + '\r\sub') -Name 'y.dll' -Bytes $upx
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = ''
        $script:BibliothekenDefenderExitTest = 0
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($r1) -MitDefender)
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $x) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Fall 'x.dll im woertlichen Ordner'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $y).Count 'ersetzter Ordner wird nicht geprueft'
        Assert-WaechterGleich 0 $script:BibliothekenDefenderAufrufe.Count 'kein Defender-Aufruf'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ('Windows Defender prueft ' + $r1 + ' nicht') -Typ 'Warnung') 'sichtbarer Hinweis'
        $r3 = $u.Wurzel + '\r\%WAECHTER_TEST_BIB_LEER%'
        [void][System.IO.Directory]::CreateDirectory($r3)
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($r3) -MitDefender)
        Assert-WaechterGleich 1 $script:BibliothekenDefenderAufrufe.Count 'nicht gesetzte Variable: Defender laeuft'
        Assert-WaechterWahr ($script:BibliothekenDefenderAufrufe[0].IndexOf('-File "' + $r3 + '"', [System.StringComparison]::Ordinal) -ge 0) 'Defender bekommt den woertlichen Pfad'
    } finally { Reset-TestBibliothekenHaken; Restore-TestBibliothekenUmgebung -Werte $alt; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Mehrdeutige Namen (x.dll., U+00A0, Ordner o.) Hoch, nie geoeffnet, Nachbar normal geprueft, Defender gesperrt' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $lib = $nuget + '\pak\1.0.0\lib'
        $upx = New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1')
        $punkt = Write-TestBibliothekenBytes -Ordner $lib -Name 'x.dll.' -Bytes $upx -Exakt
        $nachbar = Write-TestBibliothekenBytes -Ordner $lib -Name 'x.dll' -Bytes $upx
        $nbsp = Write-TestBibliothekenBytes -Ordner $lib -Name ('y.dll' + [char]0xA0) -Bytes $upx -Exakt
        $ordner = $lib + '\o.'
        [void](Write-TestBibliothekenBytes -Ordner $ordner -Name 'z.dll' -Bytes $upx -Exakt)
        $tbGeoeffnet = [System.Collections.Generic.List[string]]::new()
        $tbOrigStrom = ${function:New-BibliothekenLeseStrom}
        function New-BibliothekenLeseStrom { param([Parameter(Mandatory = $true)][string]$Pfad) $tbGeoeffnet.Add($Pfad); return (& $tbOrigStrom -Pfad $Pfad) }
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = ''
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget) -MitDefender)
        Assert-WaechterGleich 4 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        $f = Get-TestBibliothekenMehrdeutig -Funde $r.Funde -Pfad $punkt
        Assert-TestBibliothekenFund -Fund $f -Kategorie 'Mehrdeutiger-Name' -Schwere 'Hoch' -Aktion 'Keine' -Indikatoren @('mehrdeutiger-name') -Fall 'x.dll.'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenMehrdeutig -Funde $r.Funde -Pfad $nbsp) -Kategorie 'Mehrdeutiger-Name' -Schwere 'Hoch' -Aktion 'Keine' -Fall 'y.dll + U+00A0'
        $o = Get-TestBibliothekenMehrdeutig -Funde $r.Funde -Pfad $ordner
        Assert-WaechterWahr ([bool]$o.Daten.IstOrdner) 'Ordner o. als Ordner gemeldet'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $nachbar) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Aktion 'Datei' -Fall 'Nachbar x.dll'
        foreach ($g in $tbGeoeffnet) {
            Assert-WaechterFalsch ($g.EndsWith('.', [System.StringComparison]::Ordinal) -or $g.EndsWith([string][char]0xA0, [System.StringComparison]::Ordinal) -or $g.IndexOf('\o.\', [System.StringComparison]::Ordinal) -ge 0) 'mehrdeutiger Eintrag nie geoeffnet'
        }
        Assert-WaechterGleich 3 $r.Statistik.Mehrdeutig 'Statistik Mehrdeutig'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil '3 Dateien oder Ordner mit mehrdeutigem Namen' -Typ 'Warnung') 'Warnung mit Zahl'
        Assert-WaechterGleich 0 $script:BibliothekenDefenderAufrufe.Count 'Defender gesperrt'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ('Windows Defender prueft ' + $nuget + ' nicht') -Typ 'Warnung') 'Sperre sichtbar'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Defender: Beispielausgabe (nie echter Lauf), immer -DisableRemediation, Kritisch auch wenn schon gemeldet' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        $x = Write-TestBibliothekenText -Ordner $p -Name 'x.dll' -Zeilen @('kein Programm')
        $nl = "`r`n"
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = 'Scan starting...' + $nl + 'Threat                  : Beispiel:Win32/Testfall.A' + $nl + 'Resources               : 2 total' + $nl +
            '    file                : ' + $x + $nl + '    file                : ' + $p + '\b.zip->inner/y.exe' + $nl + 'Threat                  : Beispiel:Win32/Testfall.B' + $nl + 'Scan finished.'
        $script:BibliothekenDefenderExitTest = 2
        $k = New-TestBibliothekenKontext -Umgebung $u -Projekte @($p) -MitDefender
        [void](Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $x -Schwere 'Kritisch')
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        $d = Get-TestBibliothekenFunde -Funde $r.Funde -Kategorie 'Defender-Treffer'
        Assert-WaechterGleich 3 $d.Count ('Defender-Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $x) -Kategorie 'Defender-Treffer' -Schwere 'Kritisch' -Aktion 'Datei' -Indikatoren @('defender') -Fall 'x.dll (schon gemeldet)'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort ($p + '\b.zip')) -Kategorie 'Defender-Treffer' -Schwere 'Kritisch' -Aktion 'Keine' -Fall 'Archiv ohne vorhandene Datei'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $p) -Kategorie 'Defender-Treffer' -Schwere 'Kritisch' -Aktion 'Keine' -Fall 'ohne Datei: Ort Wurzel'
        Assert-WaechterGleich 1 $script:BibliothekenDefenderAufrufe.Count 'ein Aufruf'
        $arg = $script:BibliothekenDefenderAufrufe[0]
        foreach ($teil in @('-Scan', '-ScanType 3', ('-File "' + $p + '"'), '-DisableRemediation')) { Assert-WaechterWahr ($arg.IndexOf($teil, [System.StringComparison]::Ordinal) -ge 0) ('Argument ' + $teil) }
        Assert-WaechterGleich 1 $r.Statistik.DefenderWurzeln 'DefenderWurzeln'
        Assert-WaechterGleich 3 $r.Statistik.DefenderTreffer 'DefenderTreffer'
        Assert-WaechterGleich 0 (Get-TestBibliothekenLogAnzahl -Log $r.Log -Teil 'meldet einen Fehler' -Typ 'Warnung') 'Code 2 mit Treffern ist kein Fehler'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Defender: Ausgabe parsen (deutsch, Anfuehrungszeichen, U+00A0 bleibt) und Argumente' -Skript {
    New-BibliothekenMuster
    $nb = [string][char]0xA0
    $t = ConvertFrom-BibliothekenDefenderAusgabe -Ausgabe ('Bedrohung : Beispiel:Win32/Testfall.C' + "`n" + 'Datei : "C:\a b\c.txt"' + "`n" + 'Datei : C:\x\y.txt' + $nb + "`n" + 'Datei : C:\x\y.txt' + $nb)
    Assert-WaechterGleich 2 $t.Count 'zwei Dateien (doppelte Zeile einmal)'
    Assert-WaechterGleichExakt 'C:\a b\c.txt' ([string]$t[0].Pfad) 'Anfuehrungszeichen entfernt'
    Assert-WaechterGleichExakt ('C:\x\y.txt' + $nb) ([string]$t[1].Pfad) 'U+00A0 am Ende bleibt'
    Assert-WaechterGleich 0 (ConvertFrom-BibliothekenDefenderAusgabe -Ausgabe '').Count 'leer'
    Assert-WaechterGleich 0 (ConvertFrom-BibliothekenDefenderAusgabe -Ausgabe ('file : C:\x' + "`n" + 'Scan finished.')).Count 'Datei ohne Bedrohung'
    Assert-WaechterGleichExakt '-Scan -ScanType 3 -File "C:\\" -DisableRemediation' (Get-BibliothekenDefenderArgumente -Wurzel 'C:\') 'Laufwerk'
    Assert-WaechterGleichExakt '-Scan -ScanType 3 -File "C:\Daten\Projekt" -DisableRemediation' (Get-BibliothekenDefenderArgumente -Wurzel 'C:\Daten\Projekt') 'Ordner'
    Assert-WaechterWahr ($null -eq (Get-BibliothekenDefenderArgumente -Wurzel 'C:\a"b')) 'Anfuehrungszeichen im Pfad: kein Aufruf'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Defender: nicht vorhanden, Fehlercode ohne Treffer, Code 0 und ohne -MitDefender' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        [void](Write-TestBibliothekenText -Ordner $p -Name 'a.txt' -Zeilen @('Write-Output test'))
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p) -MitDefender)
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'wurde nicht gefunden' -Typ 'Warnung') 'nicht vorhanden: Warnung'
        Assert-WaechterGleich 0 $script:BibliothekenDefenderAufrufe.Count 'nicht vorhanden: kein Aufruf'
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = 'Scan starting...' + "`r`n" + 'Fehler beim Pruefen.'
        $script:BibliothekenDefenderExitTest = 2
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p) -MitDefender)
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'meldet einen Fehler (Code 2)' -Typ 'Warnung') 'Code 2 ohne Treffer: Warnung'
        Assert-WaechterGleich 0 @($r.Funde).Count 'keine Funde'
        $script:BibliothekenDefenderExitTest = 0
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p) -MitDefender)
        Assert-WaechterGleich 0 (Get-TestBibliothekenLogAnzahl -Log $r.Log -Teil 'meldet einen Fehler' -Typ 'Warnung') 'Code 0: keine Warnung'
        $script:BibliothekenDefenderAufrufe.Clear()
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-WaechterGleich 0 $script:BibliothekenDefenderAufrufe.Count 'ohne -MitDefender kein Aufruf'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Zwischenspeicher: Wiederholung im selben Kontext ohne Lesen, geaenderte Datei neu, neuer Kontext neu' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $lib = $nuget + '\pak\1.0.0\lib'
        $upx = New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1')
        $erste = Write-TestBibliothekenBytes -Ordner $lib -Name 'a.dll' -Bytes $upx
        [void](Write-TestBibliothekenBytes -Ordner $lib -Name 'b.dll' -Bytes $upx)
        [void](Write-TestBibliothekenBytes -Ordner $lib -Name 'c.dll' -Bytes $upx)
        [void](Write-TestBibliothekenText -Ordner $lib -Name 'liesmich.txt' -Zeilen @('Write-Output test'))
        [void](Write-TestBibliothekenText -Ordner $lib -Name 'info.json' -Zeilen @('{ "name": "pak" }'))
        $k = New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget)
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        Assert-WaechterGleich 3 @($r.Funde).Count 'erster Lauf'
        Assert-WaechterGleich 5 $r.Statistik.Geoeffnet 'erster Lauf: alle gelesen'
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        Assert-WaechterGleich 0 @($r.Funde).Count 'Wiederholung: schon gemeldet'
        Assert-WaechterGleich 3 $r.Statistik.SchonGemeldet 'Wiederholung: SchonGemeldet'
        Assert-WaechterGleich 5 $r.Statistik.AusCache 'Wiederholung: aus dem Zwischenspeicher'
        Assert-WaechterGleich 0 $r.Statistik.Geoeffnet 'Wiederholung: nichts gelesen'
        [System.IO.File]::SetLastWriteTimeUtc($erste, [datetime]::UtcNow.AddMinutes(-5))
        $r = Invoke-TestBibliothekenLauf -Kontext $k
        Assert-WaechterGleich 1 $r.Statistik.Geoeffnet 'geaenderte Datei neu gelesen'
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget))
        Assert-WaechterGleich 5 $r.Statistik.Geoeffnet 'neuer Kontext: alles neu'
        Assert-WaechterGleich 3 @($r.Funde).Count 'neuer Kontext: Funde'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Fortschritt: hoechstens etwa alle 250 ms, Erzwingen immer' -Skript {
    $tbLaufFake = [pscustomobject]@{ Uhr = [System.Diagnostics.Stopwatch]::StartNew(); LetzterFortschritt = [long]-100000 }
    $tbEreignisse = [System.Collections.Generic.List[object]]::new()
    function Write-WaechterStatus {
        [CmdletBinding()]
        param([Parameter(Mandatory = $true, Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][ValidateSet('Info', 'Ok', 'Warnung', 'Fehler', 'Schritt', 'Detail', 'Fortschritt')][string]$Typ = 'Info', [Nullable[int]]$Prozent = $null, [switch]$Erzwingen)
        $tbEreignisse.Add([pscustomobject]@{ Erzwingen = [bool]$Erzwingen; Ms = $tbLaufFake.Uhr.ElapsedMilliseconds })
    }
    for ($i = 0; $i -lt 200; $i++) { Write-BibliothekenFortschritt -Lauf $tbLaufFake -Text 'x' -Prozent 1 }
    $dauer = $tbLaufFake.Uhr.ElapsedMilliseconds
    Assert-WaechterWahr ($tbEreignisse.Count -ge 1) 'erstes Ereignis sofort'
    for ($i = 1; $i -lt $tbEreignisse.Count; $i++) { Assert-WaechterWahr (($tbEreignisse[$i].Ms - $tbEreignisse[$i - 1].Ms) -ge 245) ('Abstand ' + $i) }
    Assert-WaechterWahr ($tbEreignisse.Count -le (1 + [Math]::Floor($dauer / 250))) 'hoechstens eines je 250 ms'
    $vorher = $tbEreignisse.Count
    for ($i = 0; $i -lt 3; $i++) { Write-BibliothekenFortschritt -Lauf $tbLaufFake -Text 'x' -Erzwingen }
    Assert-WaechterGleich ($vorher + 3) $tbEreignisse.Count 'Erzwingen immer'
    Start-Sleep -Milliseconds 260
    Write-BibliothekenFortschritt -Lauf $tbLaufFake -Text 'x'
    Assert-WaechterGleich ($vorher + 4) $tbEreignisse.Count 'nach 260 ms wieder'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Fortschritt im Lauf: Suche erzwungen, je Datei gedrosselt, fertig mit 100 Prozent' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        for ($i = 1; $i -le 40; $i++) { [void](Write-TestBibliothekenText -Ordner ($nuget + '\pak\1.0.0\lib') -Name ('t' + $i + '.txt') -Zeilen @('x')) }
        function Get-BibliothekenDateiBefunde { [CmdletBinding()] param([Parameter(Mandatory = $true)]$Eintrag, [Parameter(Mandatory = $true)]$Lauf) Start-Sleep -Milliseconds 25; return ,([System.Collections.Generic.List[object]]::new()) }
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget))
        $fs = [System.Collections.Generic.List[object]]::new()
        foreach ($e in $r.Log) { if ([string]::Equals([string]$e.Typ, 'Fortschritt', [System.StringComparison]::Ordinal)) { $fs.Add($e) } }
        Assert-WaechterWahr ($fs.Count -ge 3) 'Fortschritt-Ereignisse'
        Assert-WaechterWahr (([string]$fs[0].Text).StartsWith('Bibliotheken: suche Dateien in', [System.StringComparison]::Ordinal) -and $fs[0].Erzwingen) 'zuerst die Suche, erzwungen'
        $letztes = $fs[$fs.Count - 1]
        Assert-WaechterWahr ([string]::Equals([string]$letztes.Text, 'Bibliotheken: fertig', [System.StringComparison]::Ordinal) -and $letztes.Prozent -eq 100 -and $letztes.Erzwingen) 'zuletzt fertig mit 100'
        $je = [System.Collections.Generic.List[object]]::new()
        foreach ($e in $fs) { if (([string]$e.Text).StartsWith('Bibliotheken: ' + $nuget + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $je.Add($e) } }
        Assert-WaechterWahr ($je.Count -ge 2) ('Fortschritt je Datei: ' + $je.Count)
        Assert-WaechterWahr ($je.Count -le 10) 'gedrosselt'
        for ($i = 1; $i -lt $je.Count; $i++) { Assert-WaechterWahr (($je[$i].Ms - $je[$i - 1].Ms) -ge 245) ('Abstand ' + $i) }
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Gesperrte Datei kostet nur sich selbst (Elementfehler, Nachbar geprueft)' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $lib = $nuget + '\pak\1.0.0\lib'
        $upx = New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1')
        $gesperrt = Write-TestBibliothekenBytes -Ordner $lib -Name 'gesperrt.dll' -Bytes $upx
        $nachbar = Write-TestBibliothekenBytes -Ordner $lib -Name 'nachbar.dll' -Bytes $upx
        $griff = [System.IO.File]::Open($gesperrt, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $r = $null
        try { $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget)) } finally { $griff.Dispose() }
        Assert-WaechterGleich 1 $r.Statistik.DateiFehler 'ein Lesefehler'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'Bibliotheken: Dateien lesen' -Typ 'Warnung') 'Elementfehler sichtbar'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $nachbar) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Fall 'Nachbar'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $gesperrt).Count 'gesperrte Datei ohne Fund'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Scheiternde CMake-Einstufung gemeldet, strengere Regel gilt' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        function Get-ProjektCMakeEinstufung { [CmdletBinding()] param([AllowEmptyString()][string]$Pfad, [AllowNull()][byte[]]$Bytes) throw 'Test-Stub: CMake-Einstufung scheitert' }
        $p = $u.Wurzel + '\p'
        $abi = Write-TestBibliothekenBytes -Ordner ($p + '\b\CMakeFiles\3.28.1') -Name 'abi.bin' -Bytes (New-TestBibliothekenPeBytes)
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $abi) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Fall 'abi.bin'
        Assert-WaechterGleich 1 $r.Statistik.ElementFehler 'ein Elementfehler'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'Bibliotheken: CMake-Einstufung' -Typ 'Warnung') 'Elementfehler sichtbar'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Scheiternde Dateisuche einer Wurzel kostet nur diese Wurzel (Defender dort gesperrt)' -Skript {
    $u = New-TestBibliothekenUmgebung
    $vorher = $script:WaechterPruefFehler.Count
    try {
        Set-TestBibliothekenHaken
        $p1 = $u.Wurzel + '\p1'; $p2 = $u.Wurzel + '\p2'
        [void][System.IO.Directory]::CreateDirectory($p1)
        $upx = Write-TestBibliothekenBytes -Ordner $p2 -Name 'upx.dll' -Bytes (New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1'))
        $tbWirft = $p1
        $tbOrigDateien = ${function:Get-WaechterDateien}
        function Get-WaechterDateien {
            [CmdletBinding()]
            param([Parameter(Mandatory = $true)][string[]]$Wurzeln, [string[]]$Erweiterungen, [string[]]$Dateinamen, [int]$MaxTiefe = 64, [string[]]$OrdnerAuslassen,
                [string[]]$UnterpfadeAuslassen, [Nullable[datetime]]$GeaendertSeit = $null, [long]$MaxGroesse = 0, [int]$MaxDateien = 0, [int]$ZeitlimitSek = 0,
                [string]$FortschrittText, [switch]$OhneAusschluesse)
            if ([string]::Equals($Wurzeln[0], $tbWirft, [System.StringComparison]::OrdinalIgnoreCase)) { throw 'Test-Stub: Dateisuche scheitert' }
            return (& $tbOrigDateien @PSBoundParameters)
        }
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = ''
        $script:BibliothekenDefenderExitTest = 0
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p1, $p2) -MitDefender)
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ("Pruefung 'Bibliotheken: Dateisuche " + $p1 + "'") -Typ 'Warnung') 'Pruefung fehlgeschlagen sichtbar'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $upx) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Fall 'zweite Wurzel geprueft'
        Assert-WaechterGleich 1 $script:BibliothekenDefenderAufrufe.Count 'Defender nur fuer die zweite Wurzel'
        Assert-WaechterWahr ($script:BibliothekenDefenderAufrufe[0].IndexOf($p2, [System.StringComparison]::Ordinal) -ge 0) 'Defender-Aufruf fuer p2'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ('Windows Defender prueft ' + $p1 + ' nicht') -Typ 'Warnung') 'Sperre fuer p1 sichtbar'
        Assert-WaechterGleich ($vorher + 1) $script:WaechterPruefFehler.Count 'genau ein Pruefungsfehler'
    } finally { Restore-TestBibliothekenPruefFehler -Vorher $vorher; Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Massenordner (node_modules, bin, obj, build) gezielt geprueft und gezaehlt' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $p = $u.Wurzel + '\p'
        $addon = Write-TestBibliothekenBytes -Ordner ($p + '\node_modules\pkg\build\Release') -Name 'addon.node' -Bytes (New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1'))
        [void](Write-TestBibliothekenText -Ordner ($p + '\bin\Debug') -Name 'App.dll' -Zeilen @('kein Programm'))
        [void](Write-TestBibliothekenText -Ordner ($p + '\obj') -Name 'x.obj' -Zeilen @('Objektcode-Platzhalter'))
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        Assert-WaechterGleich 1 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $addon) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Aktion 'Datei' -Fall 'addon.node in node_modules'
        Assert-WaechterWahr ($r.Statistik.Zwischendateien -ge 1) 'x.obj uebersprungen'
        Assert-WaechterGleich 6 $r.Statistik.Massenordner 'Massenordner'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil '6 Ordner gezielt geprueft' -Typ 'Info') 'Info mit Zahl'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Junctions nie verfolgt; Link ins Netz Mittel; Ziel ausserhalb sperrt Defender' -Skript {
    $u = New-TestBibliothekenUmgebung
    $r1 = $u.Wurzel + '\r1'; $r2 = $u.Wurzel + '\r2'; $r3 = $u.Wurzel + '\r3'; $aussen = $u.Wurzel + '\aussen'
    $links = @(($r1 + '\j'), ($r2 + '\j'), ($r3 + '\j'))
    try {
        Set-TestBibliothekenHaken
        foreach ($d in @($r1, ($r2 + '\ziel'), ($r3 + '\ziel3'), $aussen)) { [void][System.IO.Directory]::CreateDirectory($d) }
        $draussen = Write-TestBibliothekenBytes -Ordner $aussen -Name 'upx.dll' -Bytes (New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1'))
        New-TestBibliothekenJunction -Link $links[0] -Ziel $aussen
        New-TestBibliothekenJunction -Link $links[1] -Ziel ($r2 + '\ziel')
        New-TestBibliothekenJunction -Link $links[2] -Ziel ($r3 + '\ziel3')
        $tbNetzLw = Get-WaechterTestFreiesLaufwerk
        $tbZugriffe = [System.Collections.Generic.List[string]]::new()
        $tbOrigAttr = ${function:Get-WaechterPfadAttribute}
        $tbOrigLink = ${function:Get-WaechterLinkDaten}
        $tbLinkFake = @{}
        $tbLinkFake[$links[2]] = [pscustomobject]@{ Pfad = $links[2]; IstLink = $true; Typ = 'Junction'; Ziel = 'UNC\server.invalid\freigabe\x'; Fehler = $null }
        . $script:TestBibliothekenNetzStubs
        $script:BibliothekenDefenderPfadTest = 'C:\WaechterTest\MpCmdRun.exe'
        $script:BibliothekenDefenderAusgabeTest = ''
        $script:BibliothekenDefenderExitTest = 0
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($r1, $r2, $r3) -MitDefender)
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $draussen).Count 'Junction nicht verfolgt'
        $f = Get-TestBibliothekenFund -Funde $r.Funde -Ort $links[2]
        Assert-TestBibliothekenFund -Fund $f -Kategorie 'Netzwerk-Link' -Schwere 'Mittel' -Aktion 'Keine' -Indikatoren @('netzwerk-link') -Fall 'Link ins Netz'
        Assert-WaechterWahr ([string]::Equals([string]$f.Wert, '\\server.invalid\freigabe\x', [System.StringComparison]::Ordinal)) 'Ziel als UNC-Text angezeigt'
        Assert-WaechterGleich 3 $r.Statistik.Links 'Links'
        Assert-WaechterGleich 1 $r.Statistik.NetzLinks 'Links ins Netz'
        Assert-WaechterGleich 1 $script:BibliothekenDefenderAufrufe.Count 'Defender nur fuer r2'
        Assert-WaechterWahr ($script:BibliothekenDefenderAufrufe[0].IndexOf('-File "' + $r2 + '"', [System.StringComparison]::Ordinal) -ge 0) 'Defender-Aufruf fuer r2'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ('Windows Defender prueft ' + $r1 + ' nicht') -Typ 'Warnung') 'r1 gesperrt (Ziel ausserhalb)'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil ('Windows Defender prueft ' + $r3 + ' nicht') -Typ 'Warnung') 'r3 gesperrt (Link ins Netz)'
        Assert-TestBibliothekenNurLokal -Zugriffe $tbZugriffe -NetzLaufwerk $tbNetzLw
    } finally {
        Reset-TestBibliothekenHaken
        foreach ($l in $links) { Remove-TestBibliothekenJunction -Link $l }
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name '.pth: site-packages im Bibliotheksbereich und Python-Orte ausserhalb (Niedrig), Vorlagen still' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $code = $u.Wurzel + '\h\.vscode\extensions'
        $sp = $code + '\erw\lib\site-packages'
        $test = Write-TestBibliothekenText -Ordner $sp -Name 'test.pth' -Zeilen @('import os', 'C:\example\pfad')
        $pfad = Write-TestBibliothekenText -Ordner $sp -Name 'pfad.pth' -Zeilen @('C:\example\pfad', '# Kommentar')
        $venv = Write-TestBibliothekenText -Ordner $sp -Name '_virtualenv.pth' -Zeilen @('import _virtualenv')
        $pyd = Write-TestBibliothekenBytes -Ordner $sp -Name 'modul.pyd' -Bytes (New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1'))
        $aussen = $u.Wurzel + '\py\Lib\site-packages'
        $eigen = Write-TestBibliothekenText -Ordner $aussen -Name 'eigen.pth' -Zeilen @('import os')
        $dist = Write-TestBibliothekenText -Ordner $aussen -Name 'distutils-precedence.pth' -Zeilen @("import os; var = 'SETUPTOOLS_USE_DISTUTILS'; enabled = os.environ.get(var, 'local') == 'local'; enabled and __import__('_distutils_hack').add_shim(); ")
        $script:BibliothekenPythonOrteTest = [string[]]@($aussen)
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($code))
        Assert-WaechterGleich 3 @($r.Funde).Count ('Funde: ' + (Get-TestBibliothekenUebersicht $r.Funde))
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $test) -Kategorie 'Python-Pfaddatei' -Schwere 'Niedrig' -Aktion 'Datei' -Indikatoren @('python-pth') -Fall 'test.pth'
        $e = Get-TestBibliothekenFund -Funde $r.Funde -Ort $eigen
        Assert-TestBibliothekenFund -Fund $e -Kategorie 'Python-Pfaddatei' -Schwere 'Niedrig' -Aktion 'Datei' -Fall 'eigen.pth (Python-Ort)'
        Assert-WaechterGleichExakt 'vorgegeben' ([string]$e.Daten.Herkunft) 'Herkunft'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $pyd) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Fall 'modul.pyd'
        foreach ($x in @($pfad, $venv, $dist)) { Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $x).Count ('still: ' + $x.Substring($x.LastIndexOf([char]'\') + 1)) }
        Assert-WaechterGleich 1 $r.Statistik.PythonOrte 'ein Python-Ort'
        Assert-WaechterGleich 5 $r.Statistik.PthDateien '.pth-Dateien'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Get-WaechterPthBewertung: Zeilen wie Python bis 3.12 und ab 3.13, nur "import " und "import<Tab>" am Zeilenanfang laufen, versteckte Zeile mindestens Hoch mit Zeilennummer' -Skript {
    $nl = [string][char]13 + [char]10
    $o = [System.StringComparison]::Ordinal
    $b = Get-WaechterPthBewertung -Pfad 'pfad.pth' -Text ('C:\example\pfad' + $nl + '# import os' + $nl + $nl + ' import os' + $nl + 'Import os' + $nl + 'importos' + $nl)
    Assert-WaechterWahr ($null -eq $b.Schwere) 'ohne ausgefuehrte Zeile keine Schwere'
    Assert-WaechterGleich 0 @($b.Indikatoren).Count 'ohne Schwere keine Indikatoren'
    Assert-WaechterGleich 0 $b.Ausgefuehrt 'nichts ausgefuehrt'
    Assert-WaechterGleichExakt 'Text' ([string]$b.Kodierung) 'Kodierung bei -Text'
    $b = Get-WaechterPthBewertung -Pfad 'leer.pth' -Text ''
    Assert-WaechterWahr ($null -eq $b.Schwere) 'leerer Text'
    Assert-WaechterFehler -Skript { Get-WaechterPthBewertung -Pfad 'test.pth' } -Nachricht 'ohne -Text und -Bytes'
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('C:\example\pfad' + $nl + 'import' + [char]9 + 'os' + $nl + 'import' + [char]9 + 'os' + $nl)
    Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'import<Tab>'
    Assert-WaechterGleich 1 @($b.Indikatoren).Count 'nur ein Indikator'
    Assert-WaechterGleichExakt 'python-pth' ([string]$b.Indikatoren[0]) 'Indikator'
    Assert-WaechterGleich 2 $b.Nummer 'Zeile im Editor'
    Assert-WaechterFalsch $b.Versteckt 'sichtbare Zeile'
    Assert-WaechterGleich 1 $b.Unbekannt 'gleiche Zeile einmal'
    foreach ($c in @(0x0B, 0x0C, 0x1C, 0x1D, 0x1E, 0x85, 0x2028, 0x2029)) {
        $fall = 'U+' + ([int]$c).ToString('X4')
        $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('C:\example\a' + $nl + 'C:\example\b' + [char]$c + 'import os' + $nl + 'C:\example\c' + $nl)
        Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) ($fall + ': Schwere')
        Assert-WaechterWahr $b.Versteckt ($fall + ': versteckt')
        Assert-WaechterEnthaelt $b.Indikatoren 'pth-versteckte-zeile' ($fall + ': Indikator')
        Assert-WaechterGleich 2 $b.Nummer ($fall + ': Zeile im Editor')
        Assert-WaechterWahr ([string]::Equals([string]$b.Zeile, 'import os', $o)) ($fall + ': Zeile ab dem Zeilenende')
    }
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('C:\example\a' + [char]13 + 'import os')
    Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'CR allein'
    Assert-WaechterFalsch $b.Versteckt 'CR allein: sichtbar'
    Assert-WaechterGleich 2 $b.Nummer 'CR allein: Zeile 2'
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('import os' + [char]0x0C + 'import sys' + $nl)
    Assert-WaechterWahr ((Get-WaechterSchwereRang $b.Schwere) -ge (Get-WaechterSchwereRang 'Hoch')) 'zweite Zeile in derselben Editorzeile: mindestens Hoch'
    Assert-WaechterWahr $b.Versteckt 'zweite Zeile versteckt'
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('import os' + $nl + 'C:\example\b' + [char]0x2028 + 'import sys' + $nl)
    Assert-WaechterGleich 2 $b.Unbekannt 'zwei ungeklaerte Zeilen'
    Assert-WaechterWahr ([string]::Equals([string]$b.Zeile, 'import sys', $o)) 'die versteckte Zeile ist die auffaelligste'
    Assert-WaechterGleich 2 $b.Nummer 'ihre Zeile im Editor'
    $viele = [System.Collections.Generic.List[string]]::new()
    for ($i = 1; $i -le 25; $i++) { $viele.Add('import m' + $i) }
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text (($viele.ToArray() -join $nl) + $nl)
    Assert-WaechterGleich 25 $b.Unbekannt '25 ungeklaerte Zeilen'
    Assert-WaechterGleich 20 @($b.Zeilen).Count 'hoechstens 20 Zeilen'
    Assert-WaechterGleich 1 $b.Nummer 'bei Gleichstand die erste'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Get-WaechterPthBewertung: Bytes wie Python 3.13 (streng UTF-8, BOM entfaellt, Nullbytes erlaubt, sonst ANSI); echtes UTF-16 ergibt keine Zeile, FF FE vor Ein-Byte-Zeilen schon' -Skript {
    $nl = [string][char]13 + [char]10
    $o = [System.StringComparison]::Ordinal
    $text = 'C:\example\pfad' + $nl + 'import os' + $nl
    $faelle = @(
        @{ Fall = 'UTF-8 ohne BOM'; Bytes = (ConvertTo-TestBibliothekenBytes -Text $text); Kodierung = 'UTF-8'; Schwere = 'Niedrig'; Nummer = 2 },
        @{ Fall = 'UTF-8 mit BOM (entfaellt, Zeile 1 laeuft ab 3.13)'; Bytes = (ConvertTo-TestBibliothekenBytes -Text ('import os' + $nl) -Kodierung UTF8BOM); Kodierung = 'UTF-8'; Schwere = 'Niedrig'; Nummer = 1 },
        @{ Fall = 'Nullbyte bleibt UTF-8'; Bytes = (ConvertTo-TestBibliothekenRohBytes -Teile @(('import os' + $nl + 'C:\example\a'), 0, $nl)); Kodierung = 'UTF-8'; Schwere = 'Niedrig'; Nummer = 1 },
        @{ Fall = 'ungueltiges UTF-8: ANSI'; Bytes = (ConvertTo-TestBibliothekenRohBytes -Teile @('C:\example\', 0xE4, ('y' + $nl + 'import os' + $nl))); Kodierung = 'ANSI'; Schwere = 'Niedrig'; Nummer = 2 },
        @{ Fall = 'Ersatzzeichen ED A0 80 ist kein UTF-8: ANSI'; Bytes = (ConvertTo-TestBibliothekenRohBytes -Teile @(('import os' + $nl + 'C:\example\'), 0xED, 0xA0, 0x80, $nl)); Kodierung = 'ANSI'; Schwere = 'Niedrig'; Nummer = 1 },
        @{ Fall = 'FF FE vor Ein-Byte-Zeilen: ANSI, Python fuehrt sie aus'; Bytes = (ConvertTo-TestBibliothekenRohBytes -Teile @(0xFF, 0xFE, ($nl + 'import os' + $nl))); Kodierung = 'ANSI'; Schwere = 'Niedrig'; Nummer = 2 },
        @{ Fall = 'echtes UTF-16 mit BOM: keine import-Zeile'; Bytes = (ConvertTo-TestBibliothekenBytes -Text $text -Kodierung UTF16LE); Kodierung = 'ANSI'; Schwere = $null; Nummer = 0 },
        @{ Fall = 'echtes UTF-16 ohne BOM: keine import-Zeile'; Bytes = (New-Object System.Text.UnicodeEncoding($false, $false)).GetBytes($text); Kodierung = 'UTF-8'; Schwere = $null; Nummer = 0 },
        @{ Fall = 'U+2028 in UTF-8: versteckt'; Bytes = (ConvertTo-TestBibliothekenBytes -Text ('C:\example\a' + [char]0x2028 + 'import os' + $nl)); Kodierung = 'UTF-8'; Schwere = 'Hoch'; Nummer = 1 },
        @{ Fall = 'Seitenvorschub in ANSI: versteckt'; Bytes = (ConvertTo-TestBibliothekenRohBytes -Teile @('C:\example\', 0xE4, ('y' + [char]0x0C + 'import os' + $nl))); Kodierung = 'ANSI'; Schwere = 'Hoch'; Nummer = 1 },
        @{ Fall = 'leer'; Bytes = [byte[]]@(); Kodierung = 'UTF-8'; Schwere = $null; Nummer = 0 }
    )
    foreach ($f in $faelle) {
        $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Bytes ([byte[]]$f.Bytes)
        Assert-WaechterGleichExakt $f.Kodierung ([string]$b.Kodierung) ($f.Fall + ': Kodierung')
        if ($null -eq $f.Schwere) {
            Assert-WaechterWahr ($null -eq $b.Schwere) ($f.Fall + ': keine Schwere')
            Assert-WaechterGleich 0 $b.Ausgefuehrt ($f.Fall + ': nichts ausgefuehrt')
        } else {
            Assert-WaechterGleichExakt $f.Schwere ([string]$b.Schwere) ($f.Fall + ': Schwere')
            Assert-WaechterGleich $f.Nummer $b.Nummer ($f.Fall + ': Zeile im Editor')
            Assert-WaechterWahr ([string]::Equals([string]$b.Zeile, 'import os', $o)) ($f.Fall + ': Zeile ohne BOM und Fremdzeichen')
        }
    }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Get-WaechterPthBewertung: Vorlagen nur mit passendem Dateinamen und exaktem Inhalt still; Merkmale Hoch, unsichtbare Konsole Kritisch, Kommentare zaehlen nicht' -Skript {
    $nl = [string][char]13 + [char]10
    $o = [System.StringComparison]::Ordinal
    $dist = "import os; var = 'SETUPTOOLS_USE_DISTUTILS'; enabled = os.environ.get(var, 'local') == 'local'; enabled and __import__('_distutils_hack').add_shim(); "
    $ns = "import sys, types, os;has_mfs = sys.version_info > (3, 5);p = os.path.join(sys._getframe(1).f_locals['sitedir'], *('zope',));importlib = has_mfs and __import__('importlib.util');has_mfs and __import__('importlib.machinery');m = has_mfs and sys.modules.setdefault('zope', importlib.util.module_from_spec(importlib.machinery.PathFinder.find_spec('zope', [os.path.dirname(p)])));m = m or sys.modules.setdefault('zope', types.ModuleType('zope'));mp = (m or []) and m.__dict__.setdefault('__path__',[]);(p not in mp) and mp.append(p)"
    $ei = @('import sys; sys.__plen = len(sys.path)', './demo-1.0-py3.12.egg', "import sys; new = sys.path[sys.__plen:]; del sys.path[sys.__plen:]; p = getattr(sys, '__egginsert', 0); sys.path[p:p] = new; sys.__egginsert = p + len(new)")
    $faelle = @(
        @{ Name = 'distutils-precedence.pth'; Zeilen = @($dist); Art = 'setuptools' },
        @{ Name = 'distutils-precedence.pth'; Zeilen = @($dist.Replace("'local') ==", "'stdlib') ==")); Art = 'setuptools' },
        @{ Name = '_virtualenv.pth'; Zeilen = @('import _virtualenv'); Art = 'virtualenv' },
        @{ Name = 'pywin32.pth'; Zeilen = @('# .pth file for the PyWin32 extensions', 'win32', 'win32\lib', 'Pythonwin', 'import pywin32_bootstrap'); Art = 'pywin32' },
        @{ Name = 'easy-install.pth'; Zeilen = $ei; Art = 'easy-install' },
        @{ Name = 'zope.interface-6.0-py3.12-nspkg.pth'; Zeilen = @($ns); Art = 'nspkg' }
    )
    foreach ($f in $faelle) {
        $t = ($f.Zeilen -join $nl) + $nl
        $b = Get-WaechterPthBewertung -Pfad $f.Name -Text $t
        Assert-WaechterWahr ($null -eq $b.Schwere) ($f.Name + ': Vorlage still')
        Assert-WaechterEnthaelt $b.Vorlagen $f.Art ($f.Name + ': Art der Vorlage')
        $b = Get-WaechterPthBewertung -Pfad 'anders.pth' -Text $t
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) ($f.Art + ' unter anderem Dateinamen')
    }
    $veraendert = @(
        @{ Name = 'distutils-precedence.pth'; Text = $dist + "__import__('demo')" },
        @{ Name = '_virtualenv.pth'; Text = 'import _virtualenv; import demo' },
        @{ Name = 'pywin32.pth'; Text = 'import pywin32_bootstrap, demo' },
        @{ Name = 'zope-nspkg.pth'; Text = $ns + ";__import__('demo')" },
        @{ Name = 'easy-install.pth'; Text = ($ei -join $nl) + $nl + 'import demo' }
    )
    foreach ($f in $veraendert) {
        $b = Get-WaechterPthBewertung -Pfad $f.Name -Text ($f.Text + $nl)
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) ($f.Name + ' mit veraendertem Inhalt')
        Assert-WaechterGleich 1 $b.Unbekannt ($f.Name + ': genau die veraenderte Zeile')
    }
    $ed = 'import __editable___demo_1_0_finder; __editable___demo_1_0_finder.install()' + $nl
    $b = Get-WaechterPthBewertung -Pfad '__editable__.demo-1.0.pth' -Text $ed
    Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'Editable ohne Ordner'
    Assert-WaechterGleich 1 @($b.Gruende).Count 'Editable ohne Ordner: Grund'
    $b = Get-WaechterPthBewertung -Pfad '__editable__.anders-1.0.pth' -Text $ed
    Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'Editable mit fremdem Finder'
    Assert-WaechterGleich 0 @($b.Gruende).Count 'fremder Finder: keine Vorlage, kein Grund'
    $sys = Join-WaechterTestText @('os.', 'system')
    $merkmal = 'import os; ' + $sys + "('echo test')"
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('import os' + $nl + $merkmal + $nl)
    Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) 'Merkmal: Hoch'
    Assert-WaechterEnthaelt $b.Indikatoren 'py-os-system' 'Merkmal benannt'
    Assert-WaechterGleich 2 $b.Nummer 'auffaelligste Zeile: die mit Merkmal'
    Assert-WaechterWahr ([string]::Equals([string]$b.Zeile, $merkmal, $o)) 'auffaelligste Zeile (Text)'
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('import os # ' + $sys + "('echo test')" + $nl)
    Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'Kommentar zaehlt nicht'
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ("import os; x = '#'; " + $sys + "('echo test')" + $nl)
    Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) '# in einer Zeichenkette beginnt keinen Kommentar'
    $b = Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('import os; ' + $sys + "('" + (Get-TestBibliothekenTeile).Konsole + "')" + $nl)
    Assert-WaechterGleichExakt 'Kritisch' ([string]$b.Schwere) 'unsichtbare Konsole: Kritisch'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Get-WaechterPthBewertung: Editable-Finder daneben (passend still, Datenzeilen ohne Merkmal, Vorrang Hoch, fehlt/gesperrt/-OhneFinder Niedrig, Merkmal eigener Eintrag mit SHA-256)' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        $nl = [string][char]13 + [char]10
        $name = '__editable__.demo-1.0.pth'
        $finder = '__editable___demo_1_0_finder'
        $zeile = 'import ' + $finder + '; ' + $finder + '.install()' + $nl
        $wort = Join-WaechterTestText @('sub', 'process')
        $fz = @('import sys', ("MAPPING = {'demo': 'C:\\example\\" + $wort + "\\demo'}"), 'NAMESPACES = {}', "PATH_PLACEHOLDER = '__editable__.demo-1.0.finder' + '.__path_hook__'", '', 'def install():', '    pass')
        $sp1 = $u.Wurzel + '\sp1'
        $f1 = Write-TestBibliothekenText -Ordner $sp1 -Name ($finder + '.py') -Zeilen $fz
        $b = Get-WaechterPthBewertung -Pfad ($sp1 + '\' + $name) -Text $zeile
        Assert-WaechterWahr ($null -eq $b.Schwere) 'passender Finder: still'
        Assert-WaechterEnthaelt $b.Vorlagen 'editable' 'Art editable'
        Assert-WaechterGleich 0 @($b.Finder).Count 'Datenzeile ohne Merkmal'
        Assert-WaechterGleich 0 @($b.Fehler).Count 'keine Fehler'
        $b = Get-WaechterPthBewertung -Pfad ($sp1 + '\' + $name) -Text $zeile -OhneFinder
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) '-OhneFinder: nicht belegt'
        Assert-WaechterGleich 1 @($b.Gruende).Count '-OhneFinder: Grund'
        $griff = [System.IO.File]::Open($f1, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        try { $b = Get-WaechterPthBewertung -Pfad ($sp1 + '\' + $name) -Text $zeile } finally { $griff.Dispose() }
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'gesperrter Finder'
        Assert-WaechterGleich 1 @($b.Fehler).Count 'gesperrter Finder: ein Fehler'
        Assert-WaechterWahr ([string]::Equals([string]$b.Fehler[0].Pfad, $f1, [System.StringComparison]::OrdinalIgnoreCase)) 'Fehler mit Pfad des Finders'
        $sp2 = $u.Wurzel + '\sp2'
        [void](Write-TestBibliothekenText -Ordner $sp2 -Name ($finder + '.py') -Zeilen $fz)
        [void][System.IO.Directory]::CreateDirectory($sp2 + '\' + $finder)
        $sp3 = $u.Wurzel + '\sp3'
        [void](Write-TestBibliothekenText -Ordner $sp3 -Name ($finder + '.py') -Zeilen $fz)
        [void](Write-TestBibliothekenBytes -Ordner $sp3 -Name ($finder + '.cp312-win_amd64.pyd') -Bytes (New-TestBibliothekenPeBytes -Dll))
        foreach ($sp in @($sp2, $sp3)) {
            $fall = $sp.Substring($sp.LastIndexOf([char]'\') + 1)
            $b = Get-WaechterPthBewertung -Pfad ($sp + '\' + $name) -Text $zeile
            Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) ($fall + ': Vorrang')
            Assert-WaechterEnthaelt $b.Indikatoren 'python-finder-vorrang' ($fall + ': Vorrang benannt')
            Assert-WaechterGleich 1 @($b.Gruende).Count ($fall + ': Grund')
        }
        $sp4 = $u.Wurzel + '\sp4'
        [void][System.IO.Directory]::CreateDirectory($sp4)
        $b = Get-WaechterPthBewertung -Pfad ($sp4 + '\' + $name) -Text $zeile
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'Finder fehlt'
        Assert-WaechterGleich 1 @($b.Indikatoren).Count 'Finder fehlt: nur python-pth'
        Assert-WaechterGleich 1 @($b.Gruende).Count 'Finder fehlt: Grund'
        $sp5 = $u.Wurzel + '\sp5'
        $f5 = Write-TestBibliothekenText -Ordner $sp5 -Name ($finder + '.py') -Zeilen (@(('import ' + (Join-WaechterTestText @('base', '64')))) + $fz[1..6])
        $b = Get-WaechterPthBewertung -Pfad ($sp5 + '\' + $name) -Text $zeile
        Assert-WaechterWahr ($null -eq $b.Schwere) 'Finder mit Merkmal: die Zeile selbst ist die Vorlage'
        Assert-WaechterGleich 1 @($b.Finder).Count 'ein Finder-Eintrag'
        $fd = $b.Finder[0]
        Assert-WaechterGleichExakt 'Hoch' ([string]$fd.Schwere) 'Finder: Hoch'
        Assert-WaechterEnthaelt $fd.Indikatoren 'python-pth-finder' 'Finder: Indikator'
        Assert-WaechterEnthaelt $fd.Indikatoren 'py-base64' 'Finder: Merkmal'
        Assert-WaechterWahr ([string]::Equals([string]$fd.Pfad, $f5, [System.StringComparison]::OrdinalIgnoreCase)) 'Finder: Pfad'
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $erwartet = $null
        try { $erwartet = [System.BitConverter]::ToString($sha.ComputeHash([System.IO.File]::ReadAllBytes($f5))).Replace('-', '').ToLowerInvariant() } finally { $sha.Dispose() }
        Assert-WaechterGleichExakt $erwartet ([string]$fd.Sha256) 'Finder: SHA-256'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Get-WaechterPthBewertung: abgelaufenes Regex-Zeitlimit wird weitergeworfen; im Finder Fehler fuer den Aufrufer und keine belegte Vorlage' -Skript {
    $u = New-TestBibliothekenUmgebung
    Initialize-WaechterPthMuster
    $altZeilen = $script:WaechterPthMuster.PthZeilenAlt
    $altFinder = $script:WaechterPthMuster.FinderZuweisung
    try {
        $nl = [string][char]13 + [char]10
        $langsam = New-WaechterRegex -Muster '(\w+\s?)+$' -Zeitlimit ([TimeSpan]::FromMilliseconds(30))
        $bremse = ('a' * 40) + '!'
        $script:WaechterPthMuster.PthZeilenAlt = $langsam
        $geworfen = $null
        try { [void](Get-WaechterPthBewertung -Pfad 'test.pth' -Text ('import os' + $nl + $bremse + $nl)) } catch { $geworfen = $_ }
        $script:WaechterPthMuster.PthZeilenAlt = $altZeilen
        Assert-WaechterWahr ($null -ne $geworfen) 'Zeitlimit weitergeworfen (nie still sauber)'
        Assert-WaechterWahr (Test-WaechterZeitlimitFehler $geworfen) 'als Zeitlimit erkennbar'
        $finder = '__editable___demo_1_0_finder'
        $sp = $u.Wurzel + '\sp'
        [void](Write-TestBibliothekenText -Ordner $sp -Name ($finder + '.py') -Zeilen @('import sys', ('# ' + $bremse), 'def install():', '    pass'))
        $script:WaechterPthMuster.FinderZuweisung = $langsam
        $b = Get-WaechterPthBewertung -Pfad ($sp + '\__editable__.demo-1.0.pth') -Text ('import ' + $finder + '; ' + $finder + '.install()' + $nl)
        $script:WaechterPthMuster.FinderZuweisung = $altFinder
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'Finder nicht pruefbar: Zeile nicht belegt'
        Assert-WaechterGleich 1 @($b.Fehler).Count 'ein Fehler fuer den Aufrufer'
        Assert-WaechterWahr (Test-WaechterZeitlimitFehler $b.Fehler[0].Fehler) 'der Fehler ist das Zeitlimit'
    } finally {
        $script:WaechterPthMuster.PthZeilenAlt = $altZeilen
        $script:WaechterPthMuster.FinderZuweisung = $altFinder
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name '.pth im Lauf: versteckte Zeile Hoch mit Zeilennummer, Finder mit Merkmal eigener Fund, gesperrter Finder am Python-Ort Elementfehler' -Skript {
    $u = New-TestBibliothekenUmgebung
    try {
        Set-TestBibliothekenHaken
        $nl = [string][char]13 + [char]10
        $code = $u.Wurzel + '\h\.vscode\extensions'
        $sp = $code + '\erw\lib\site-packages'
        $versteckt = Write-TestBibliothekenBytes -Ordner $sp -Name 'versteckt.pth' -Bytes (ConvertTo-TestBibliothekenBytes -Text ('C:\example\a' + $nl + 'C:\example\b' + [char]0x2028 + 'import os' + $nl))
        $finder = '__editable___demo_1_0_finder'
        $zeile = 'import ' + $finder + '; ' + $finder + '.install()'
        $edPth = Write-TestBibliothekenText -Ordner $sp -Name '__editable__.demo-1.0.pth' -Zeilen @($zeile)
        $fpfad = Write-TestBibliothekenText -Ordner $sp -Name ($finder + '.py') -Zeilen @(('import ' + (Join-WaechterTestText @('base', '64'))), 'def install():', '    pass')
        $aussen = $u.Wurzel + '\py\Lib\site-packages'
        $gesperrtPth = Write-TestBibliothekenText -Ordner $aussen -Name '__editable__.demo-1.0.pth' -Zeilen @($zeile)
        $gesperrt = Write-TestBibliothekenText -Ordner $aussen -Name ($finder + '.py') -Zeilen @('import sys', 'def install():', '    pass')
        $script:BibliothekenPythonOrteTest = [string[]]@($aussen)
        $griff = [System.IO.File]::Open($gesperrt, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $r = $null
        try { $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($code)) } finally { $griff.Dispose() }
        $v = Get-TestBibliothekenFund -Funde $r.Funde -Ort $versteckt
        Assert-TestBibliothekenFund -Fund $v -Kategorie 'Python-Pfaddatei' -Schwere 'Hoch' -Aktion 'Datei' -Indikatoren @('python-pth', 'pth-versteckte-zeile') -Fall 'versteckt.pth'
        Assert-WaechterGleich 2 $v.Daten.Nummer 'Daten.Nummer (Zeile im Editor)'
        Assert-WaechterWahr ([bool]$v.Daten.Versteckt) 'Daten.Versteckt'
        Assert-WaechterGleichExakt 'UTF-8' ([string]$v.Daten.Kodierung) 'Daten.Kodierung'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $fpfad) -Kategorie 'Python-Pfaddatei' -Schwere 'Hoch' -Aktion 'Datei' -Indikatoren @('python-pth-finder', 'py-base64') -Fall 'Finder mit Merkmal'
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $edPth).Count 'Editable-Vorlage selbst still'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $gesperrtPth) -Kategorie 'Python-Pfaddatei' -Schwere 'Niedrig' -Aktion 'Datei' -Indikatoren @('python-pth') -Fall 'gesperrter Finder: Zeile nicht belegt'
        Assert-WaechterGleich 1 $r.Statistik.ElementFehler 'ein Elementfehler'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'Bibliotheken: Python-Pfaddateien' -Typ 'Warnung') 'Elementfehler sichtbar'
        Assert-WaechterGleich 3 $r.Statistik.PthDateien '.pth-Dateien'
    } finally { Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Regex-Zeitlimit (statisch): Regex nur ueber New-BibliothekenRegex mit Zeitlimit, keine Regex-Operatoren, Umwandlungen oder statischen Aufrufe' -Skript {
    $datei = [System.IO.Path]::Combine($script:WaechterWurzel, 'modules', 'Bibliotheken.ps1')
    $tokens = $null; $fehler = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tokens, [ref]$fehler)
    Assert-WaechterGleich 0 @($fehler).Count 'Parserfehler'
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $regexTypen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($n in @('regex', 'System.Text.RegularExpressions.Regex', 'Text.RegularExpressions.Regex')) { [void]$regexTypen.Add($n) }
    $bauer = 0
    foreach ($c in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        $name = $c.GetCommandName()
        if ($null -eq $name) { continue }
        Assert-WaechterFalsch ([string]::Equals($name, 'Select-String', $oic) -or [string]::Equals($name, 'sls', $oic)) ('Select-String ohne Zeitlimit (Zeile ' + $c.Extent.StartLineNumber + ')')
        if (-not [string]::Equals($name, 'New-Object', $oic) -or $c.CommandElements.Count -lt 2) { continue }
        if (-not $regexTypen.Contains($c.CommandElements[1].Extent.Text)) { continue }
        $bauer++
        $fn = $c.Parent
        while ($null -ne $fn -and -not ($fn -is [System.Management.Automation.Language.FunctionDefinitionAst])) { $fn = $fn.Parent }
        Assert-WaechterWahr ($null -ne $fn -and [string]::Equals($fn.Name, 'New-BibliothekenRegex', [System.StringComparison]::Ordinal)) ('Regex nur in New-BibliothekenRegex (Zeile ' + $c.Extent.StartLineNumber + ')')
        Assert-WaechterWahr ($c.Extent.Text.IndexOf('$grenze', [System.StringComparison]::Ordinal) -ge 0) 'Konstruktor mit Zeitlimit'
    }
    Assert-WaechterGleich 1 $bauer 'genau ein Regex-Konstruktor'
    foreach ($x in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) {
        if (-not $x.Static -or -not ($x.Expression -is [System.Management.Automation.Language.TypeExpressionAst])) { continue }
        Assert-WaechterFalsch ($regexTypen.Contains($x.Expression.TypeName.FullName)) ('statischer Regex-Aufruf ohne Zeitlimit (Zeile ' + $x.Extent.StartLineNumber + ')')
    }
    foreach ($x in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.ConvertExpressionAst] }, $true)) {
        Assert-WaechterFalsch ($regexTypen.Contains($x.Type.TypeName.FullName)) ('Umwandlung in Regex ohne Zeitlimit (Zeile ' + $x.Extent.StartLineNumber + ')')
    }
    $ops = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($n in @('Imatch', 'Inotmatch', 'Cmatch', 'Cnotmatch', 'Ireplace', 'Creplace', 'Isplit', 'Csplit')) { [void]$ops.Add($n) }
    foreach ($x in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.BinaryExpressionAst] -or $n -is [System.Management.Automation.Language.UnaryExpressionAst] }, $true)) {
        $op = ''
        if ($x -is [System.Management.Automation.Language.BinaryExpressionAst]) { $op = [string]$x.Operator } else { $op = [string]$x.TokenKind }
        Assert-WaechterFalsch ($ops.Contains($op)) ('Regex-Operator ' + $op + ' ohne Zeitlimit (Zeile ' + $x.Extent.StartLineNumber + ')')
    }
    foreach ($s in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.SwitchStatementAst] }, $true)) {
        Assert-WaechterFalsch (($s.Flags -band [System.Management.Automation.Language.SwitchFlags]::Regex) -ne 0) ('switch -Regex ohne Zeitlimit (Zeile ' + $s.Extent.StartLineNumber + ')')
    }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Regex-Zeitlimit: alle Muster des Moduls mit dem Zeitlimit aus Common; Ausschnitt ohne Regex' -Skript {
    New-BibliothekenMuster
    $grenze = $script:WaechterRegexZeitlimit
    $n = 0
    foreach ($p in $script:BibliothekenMuster.PSObject.Properties) {
        if ($p.Value -is [System.Text.RegularExpressions.Regex]) { $n++; Assert-WaechterGleich $grenze $p.Value.MatchTimeout ('Muster ' + $p.Name) }
    }
    foreach ($a in $script:BibliothekenMuster.Anker) { foreach ($i in $a.Indikatoren) { $n++; Assert-WaechterGleich $grenze $i.Regex.MatchTimeout ('Indikator ' + $i.Name) } }
    Assert-WaechterWahr ($n -ge 40) ('Zahl der geprueften Muster: ' + $n)
    $roh = 'a' + [char]0x212A + [char]9 + 'b' + [char]0xA0 + 'c~' + [char]0x7F
    Assert-WaechterGleichExakt 'a..b.c~.' (Get-BibliothekenAusschnitt -Text $roh) 'nur ASCII 0x20 bis 0x7E bleibt'
    Assert-WaechterGleichExakt (('x' * 80) + '...') (Get-BibliothekenAusschnitt -Text ('x' * 100)) 'gekuerzt'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Regex-Zeitlimit: abgelaufene Suche wird Elementfehler der Datei (nie still sauber), Nachbar geprueft; im ClickOnce-Beleg bleibt die strengere Regel' -Skript {
    $u = New-TestBibliothekenUmgebung
    New-BibliothekenMuster
    $altExec = $script:BibliothekenMuster.ExecRegex
    $altManifest = $script:BibliothekenMuster.ManifestElement
    try {
        Set-TestBibliothekenHaken
        $langsam = New-WaechterRegex -Muster '(\w+\s?)+$' -Zeitlimit ([TimeSpan]::FromMilliseconds(30))
        $bremse = '  <!-- ' + ('a' * 40) + '! -->'
        $nuget = $u.Wurzel + '\h\.nuget\packages'
        $pak = $nuget + '\pak\1.0.0'
        $ziel = Write-TestBibliothekenText -Ordner ($pak + '\build') -Name 'pak.targets' -Zeilen @('<Project>', '  <Target Name="T"><Exec Command="echo test" /></Target>', $bremse, '</Project>')
        $nachbar = Write-TestBibliothekenBytes -Ordner ($pak + '\lib') -Name 'nachbar.dll' -Bytes (New-TestBibliothekenPeBytes -Dll -Sektionen @('UPX0', 'UPX1'))
        $script:BibliothekenMuster.ExecRegex = $langsam
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Bibliotheken @($nuget))
        $script:BibliothekenMuster.ExecRegex = $altExec
        Assert-WaechterGleich 0 (Get-TestBibliothekenFunde -Funde $r.Funde -Ort $ziel).Count 'kein Fund und kein sauber fuer die abgebrochene Datei'
        Assert-WaechterGleich 1 $r.Statistik.PruefFehler 'ein Pruefungsfehler'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'Bibliotheken: Dateien pruefen' -Typ 'Warnung') 'Elementfehler sichtbar'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'Zeitlimit der Mustersuche abgelaufen' -Typ 'Warnung') 'Zeitlimit benannt'
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $nachbar) -Kategorie 'Gepackte-Bibliothek' -Schwere 'Mittel' -Fall 'Nachbar'
        $p = $u.Wurzel + '\p'
        $deploy = Write-TestBibliothekenBytes -Ordner ($p + '\pub') -Name 'App.dll.deploy' -Bytes (New-TestBibliothekenPeBytes -Dll)
        [void](Write-TestBibliothekenText -Ordner ($p + '\pub') -Name 'App.exe.manifest' -Zeilen @('<?xml version="1.0" encoding="utf-8"?>', $bremse))
        $script:BibliothekenMuster.ManifestElement = $langsam
        $r = Invoke-TestBibliothekenLauf -Kontext (New-TestBibliothekenKontext -Umgebung $u -Projekte @($p))
        $script:BibliothekenMuster.ManifestElement = $altManifest
        Assert-TestBibliothekenFund -Fund (Get-TestBibliothekenFund -Funde $r.Funde -Ort $deploy) -Kategorie 'Getarnte-Programmdatei' -Schwere 'Hoch' -Aktion 'Datei' -Fall 'App.dll.deploy ohne Beleg'
        Assert-WaechterGleich 1 $r.Statistik.ElementFehler 'ein Elementfehler'
        Assert-WaechterWahr (Test-TestBibliothekenLog -Log $r.Log -Teil 'Bibliotheken: ClickOnce-Manifeste' -Typ 'Warnung') 'Elementfehler sichtbar'
    } finally {
        $script:BibliothekenMuster.ExecRegex = $altExec
        $script:BibliothekenMuster.ManifestElement = $altManifest
        Reset-TestBibliothekenHaken; Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Link-Pruefung einer Wurzel wirft: ein Pruefungsfehler, andere Wurzel und Quellen laufen, Defender dort gesperrt' -Skript {
    Assert-TestBibliothekenQuellenFehler -Quelle 'Link' -Pruefung 'Bibliotheken: Links in <Wurzel>'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Mehrdeutig-Pruefung einer Wurzel wirft: ein Pruefungsfehler, andere Wurzel und Quellen laufen, Defender dort gesperrt' -Skript {
    Assert-TestBibliothekenQuellenFehler -Quelle 'Mehrdeutig' -Pruefung 'Bibliotheken: mehrdeutige Namen in <Wurzel>'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Benutzerweite NuGet.Config wirft: ein Pruefungsfehler, Python, Defender, Sammelfunde und Abschluss laufen' -Skript {
    Assert-TestBibliothekenQuellenFehler -Quelle 'NuGet' -Pruefung 'Bibliotheken: benutzerweite NuGet.Config'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Python-Orte werfen: ein Pruefungsfehler, Defender, Sammelfunde und Abschluss laufen' -Skript {
    Assert-TestBibliothekenQuellenFehler -Quelle 'Python' -Pruefung 'Bibliotheken: Python-Orte'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Defender wirft: ein Pruefungsfehler, Sammelfunde und Abschluss laufen' -Skript {
    Assert-TestBibliothekenQuellenFehler -Quelle 'Defender' -Pruefung 'Bibliotheken: Windows Defender'
}

Register-WaechterTest -Gruppe 'Bibliotheken' -Name 'Sammelfunde werfen: ein Pruefungsfehler, Abschluss-Logs laufen' -Skript {
    Assert-TestBibliothekenQuellenFehler -Quelle 'Sammel' -Pruefung 'Bibliotheken: Sammelfunde'
}
