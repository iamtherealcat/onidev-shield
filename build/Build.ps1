[CmdletBinding()]
param(
    [ValidateSet('Release', 'Debug')]
    [string]$Konfiguration = 'Release',
    [string]$EngineQuelle,
    [switch]$OhneTests,
    [switch]$SelfContained,
    [string]$ArtefaktOrdner,
    [switch]$Probe
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BuildHilfen.ps1')

$script:Repo = Split-Path -Parent $PSScriptRoot
$script:Slnx = Join-Path $script:Repo 'OnidevShield.slnx'
$script:AppProjekt = Join-Path $script:Repo 'src\Onidev.Shield.App\Onidev.Shield.App.csproj'
$script:AppName = 'Onidev.Shield.App'
$script:TestName = 'Onidev.Shield.Core.Tests'
$script:Rid = 'win-x64'
$script:Paket = $null
$script:Info = @{}
$script:AlteKonsolenKodierung = $null
try { $script:AlteKonsolenKodierung = [Console]::OutputEncoding } catch { $script:AlteKonsolenKodierung = $null }

function New-Voraussetzungsfehler {
    param([string]$Text)
    return (New-Object System.ArgumentException($Text))
}

function Invoke-Dotnet {
    param([string[]]$Argumente, [string]$Was)
    $rc = Invoke-BhNativ -Datei $script:Info.Dotnet -Argumente $Argumente -Umgebung (Get-BhDotnetUmgebung) -Arbeitsordner $script:Repo
    if ($rc -ne 0) { throw ($Was + ' fehlgeschlagen (dotnet, Exitcode ' + $rc + ').') }
}

function Invoke-Vorbereitung {
    Write-BhInfo ('Loesung:        ' + $script:Repo)
    Write-BhInfo ('Konfiguration:  ' + $Konfiguration + $(if ($SelfContained) { ', self-contained' } else { ', framework-abhaengig' }) + ', ' + $script:Rid)
    if ($PSVersionTable.PSVersion.Major -lt 5) { throw (New-Voraussetzungsfehler ('Windows PowerShell 5.1 noetig, gefunden: ' + $PSVersionTable.PSVersion)) }
    foreach ($datei in @($script:Slnx, $script:AppProjekt)) {
        if (-not [System.IO.File]::Exists($datei)) { throw (New-Voraussetzungsfehler ('Datei fehlt: ' + $datei)) }
    }

    $quelle = $EngineQuelle
    if ([string]::IsNullOrWhiteSpace($quelle)) {
        $quelle = Join-Path $script:Repo 'engine'
    }
    $quelle = Get-BhVollerPfad $quelle
    if ($quelle.Length -le 3 -or (Test-BhImOrdner -Pfad $script:Repo -Basis $quelle)) {
        throw (New-Voraussetzungsfehler ('EngineQuelle darf weder Laufwerkswurzel sein noch die Loesung enthalten: ' + $quelle))
    }
    $fehltInQuelle = Get-BhFehlendeEngineDateien -EngineOrdner $quelle
    if ($fehltInQuelle.Count -gt 0) {
        throw (New-Voraussetzungsfehler ('Keine vollstaendige Waechter-Engine in "' + $quelle + '" (es fehlt: ' + ($fehltInQuelle -join ', ') + '). Parameter -EngineQuelle angeben.'))
    }
    $script:Info.EngineQuelle = $quelle
    Write-BhInfo ('Engine-Quelle:  ' + $quelle)

    $artefakte = $ArtefaktOrdner
    if ([string]::IsNullOrWhiteSpace($artefakte)) { $artefakte = Join-Path $script:Repo 'artifacts' }
    $artefakte = Get-BhVollerPfad $artefakte
    if ($artefakte.Length -le 3 -or (Test-BhImOrdner -Pfad $artefakte -Basis $quelle) -or
        (Test-BhImOrdner -Pfad $script:Repo -Basis $artefakte) -or (Test-BhImOrdner -Pfad $artefakte -Basis (Join-Path $script:Repo 'src')) -or
        (Test-BhImOrdner -Pfad $artefakte -Basis (Join-Path $script:Repo 'dist'))) {
        throw (New-Voraussetzungsfehler ('Ungeeigneter ArtefaktOrdner: ' + $artefakte))
    }
    [void][System.IO.Directory]::CreateDirectory($artefakte)
    $script:Info.Artefakte = $artefakte
    $script:Info.Offline = Get-BhNuGetOfflineArgumente -ArtefaktOrdner $artefakte
    Write-BhInfo ('Artefakte:      ' + $artefakte)

    $name = 'ONIDEV-SHIELD'
    if ($Konfiguration -ne 'Release') { $name += '-' + $Konfiguration }
    $script:Info.DistBasis = Join-Path $script:Repo 'dist'
    if ($Probe) { $script:Info.DistBasis = Join-Path $artefakte 'probe' }
    $script:Info.Dist = Join-Path $script:Info.DistBasis $name
    Write-BhInfo ('Paket:          ' + $script:Info.Dist + $(if ($Probe) { '  (Probelauf, dist\ bleibt unberuehrt)' } else { '' }))

    $dotnet = Find-BhDotnet
    if ($null -eq $dotnet) { throw (New-Voraussetzungsfehler 'dotnet.exe nicht gefunden. Bitte das .NET SDK (10 oder neuer) installieren.') }
    $script:Info.Dotnet = $dotnet
    $werte = Get-BhMsBuildWerte -Dotnet $dotnet -Projekt $script:AppProjekt `
        -Eigenschaften @('TargetFrameworkVersion', 'Version', 'NetCoreTargetingPackRoot', 'NETCoreSdkRuntimeIdentifier', 'NETCoreSdkVersion') `
        -Elemente @('KnownFrameworkReference', 'KnownCrossgen2Pack') `
        -ZusatzArgumente @(('-p:EngineQuelle=' + $quelle), ('-p:ArtifactsPath=' + $artefakte))
    $tfm = 'net' + ([string]$werte.Properties.TargetFrameworkVersion).TrimStart('v')
    $script:Info.Tfm = $tfm
    $script:Info.Version = [string]$werte.Properties.Version
    $script:Info.SdkVersion = [string]$werte.Properties.NETCoreSdkVersion
    Write-BhInfo ('.NET SDK:       ' + $script:Info.SdkVersion + ' (' + $dotnet + '), Ziel ' + $tfm + ', Produktversion ' + $script:Info.Version)

    $nugetOrdner = Get-BhNuGetOrdner -Dotnet $dotnet
    $packsOrdner = [string]$werte.Properties.NetCoreTargetingPackRoot
    $laufzeitPacks = New-Object System.Collections.Generic.List[object]
    $runtimeVersion = $null
    foreach ($fw in @('Microsoft.NETCore.App', 'Microsoft.WindowsDesktop.App')) {
        $ref = @($werte.Items.KnownFrameworkReference | Where-Object { $_.Identity -eq $fw -and $_.TargetFramework -eq $tfm }) | Select-Object -First 1
        if ($null -eq $ref) { throw (New-Voraussetzungsfehler ('Das SDK kennt ' + $fw + ' fuer ' + $tfm + ' nicht.')) }
        if ($fw -eq 'Microsoft.WindowsDesktop.App') { $runtimeVersion = [string]$ref.LatestRuntimeFrameworkVersion }
        foreach ($muster in ([string]$ref.RuntimePackNamePatterns).Split(';')) {
            if ([string]::IsNullOrWhiteSpace($muster)) { continue }
            $packName = $muster.Replace('**RID**', $script:Rid)
            $laufzeitPacks.Add([pscustomobject]@{ Name = $packName; Version = [string]$ref.LatestRuntimeFrameworkVersion; Ort = (Find-BhPack -Name $packName -Version ([string]$ref.LatestRuntimeFrameworkVersion) -PacksOrdner $packsOrdner -NuGetOrdner $nugetOrdner) })
        }
    }
    $script:Info.RuntimeVersion = $runtimeVersion
    $fehlend = @($laufzeitPacks | Where-Object { $null -eq $_.Ort })
    $gesucht = (@($packsOrdner) + $nugetOrdner) -join '; '
    foreach ($p in $laufzeitPacks) {
        if ($null -ne $p.Ort) { Write-BhDetail ('Runtime-Pack vorhanden: ' + $p.Name + ' ' + $p.Version) }
        else { Write-BhDetail ('Runtime-Pack fehlt lokal: ' + $p.Name + ' ' + $p.Version) }
    }
    if ($SelfContained -and $fehlend.Count -gt 0) {
        throw (New-Voraussetzungsfehler ('-SelfContained ist nicht moeglich: Es fehlen lokal ' + (($fehlend | ForEach-Object { $_.Name + ' ' + $_.Version }) -join ', ') +
            '. Gesucht in: ' + $gesucht + '. Build.ps1 laedt nichts herunter - ohne -SelfContained bauen (Zielrechner braucht dann die .NET Desktop Runtime) oder die Packs vorher selbst bereitstellen.'))
    }

    $script:Info.ReadyToRun = $false
    $cg = @($werte.Items.KnownCrossgen2Pack | Where-Object { $_.TargetFramework -eq $tfm }) | Select-Object -First 1
    if ($null -eq $cg) {
        $script:Info.R2RGrund = 'SDK kennt kein Crossgen2-Paket fuer ' + $tfm
    } else {
        $cgName = ([string]$cg.Crossgen2PackNamePattern).Replace('**RID**', [string]$werte.Properties.NETCoreSdkRuntimeIdentifier)
        $cgOrt = Find-BhPack -Name $cgName -Version ([string]$cg.Crossgen2PackVersion) -PacksOrdner $packsOrdner -NuGetOrdner $nugetOrdner
        if ($null -eq $cgOrt) {
            $script:Info.R2RGrund = $cgName + ' ' + $cg.Crossgen2PackVersion + ' fehlt lokal'
        } elseif ($fehlend.Count -gt 0) {
            $script:Info.R2RGrund = 'Runtime-Packs fehlen lokal'
        } else {
            $script:Info.ReadyToRun = $true
            $script:Info.R2RGrund = $cgName + ' ' + $cg.Crossgen2PackVersion + ' lokal vorhanden'
        }
    }
    if ($script:Info.ReadyToRun) { Write-BhInfo ('ReadyToRun:     an (' + $script:Info.R2RGrund + ')') }
    else { Write-BhInfo ('ReadyToRun:     aus (' + $script:Info.R2RGrund + '; kein Download)') }
    return ('SDK ' + $script:Info.SdkVersion + ', ' + $tfm + ', R2R ' + $(if ($script:Info.ReadyToRun) { 'an' } else { 'aus' }))
}

function Invoke-EnginePaket {
    $paket = Join-Path $script:Info.Artefakte 'engine-paket'
    if ([System.IO.Directory]::Exists($paket)) { [void](Remove-BhOrdnerInhalt -Pfad $paket) }
    [void][System.IO.Directory]::CreateDirectory($paket)
    $erg = Copy-BhOrdnerGefiltert -Quelle $script:Info.EngineQuelle -Ziel $paket `
        -OrdnerPfade @('tests', 'tools', 'Berichte', 'Quarantaene') `
        -OrdnerNamen @('fixtures', '.git', '.vs') `
        -DateiMuster @('*.md', '.git*', '*.bak', '*~', '*.tmp', '*.orig', 'Thumbs.db', 'desktop.ini')
    foreach ($u in $erg.Uebersprungen) { Write-BhDetail ('nicht ausgeliefert: ' + $u.Pfad + '  (' + $u.Grund + ')') }
    foreach ($k in $erg.Kopiert) { Write-BhDetail ('Engine-Datei: ' + $k) }
    foreach ($pflicht in $script:BhEnginePflichtDateien) {
        if ($erg.Kopiert -notcontains $pflicht) { throw ('Engine-Paket unvollstaendig: ' + $pflicht + ' fehlt.') }
    }
    foreach ($k in $erg.Kopiert) {
        if ($k -like '*.ps1' -and -not (Test-BhUtf8Bom (Join-Path $paket $k))) { Write-BhWarnung ('ohne UTF-8-BOM (PS 5.1 liest Umlaute falsch): ' + $k) }
    }
    $script:Info.EnginePaket = $paket
    $script:Info.EngineDateien = $erg.Kopiert
    Write-BhOk ('' + $erg.Kopiert.Count + ' Engine-Dateien, ' + (Format-BhGroesse $erg.Bytes))
    return ('' + $erg.Kopiert.Count + ' Dateien, ' + (Format-BhGroesse $erg.Bytes))
}

function Invoke-LoesungBauen {
    $argumente = @('build', $script:Slnx, '-c', $Konfiguration, '--artifacts-path', $script:Info.Artefakte) + $script:Info.Offline +
        @(('-p:EngineQuelle=' + $script:Info.EnginePaket), '--disable-build-servers', '-nologo', '-tl:off', '-v:minimal', '-clp:Summary')
    Invoke-Dotnet -Argumente $argumente -Was 'Build der Loesung'
    return 'OnidevShield.slnx'
}

function Invoke-KernTests {
    $ordner = Join-Path $script:Info.Artefakte ('bin\' + $script:TestName + '\' + $Konfiguration.ToLowerInvariant())
    $exe = Join-Path $ordner ($script:TestName + '.exe')
    if (-not [System.IO.File]::Exists($exe)) { throw ('Test-EXE nicht gefunden: ' + $exe) }
    $umgebung = @{ 'AF_WAECHTER' = (Join-Path $script:Info.EnginePaket 'Waechter.ps1') }
    Write-BhDetail ('AF_WAECHTER = ' + $umgebung['AF_WAECHTER'])
    $rc = Invoke-BhNativ -Datei $exe -Umgebung $umgebung -Arbeitsordner $ordner
    if ($rc -ne 0) { throw ('Kern-Tests fehlgeschlagen (Exitcode ' + $rc + ').') }
    return 'alle bestanden'
}

function Invoke-EngineTests {
    $runner = Join-Path $script:Info.EngineQuelle 'tests\Invoke-WaechterTests.ps1'
    if (-not [System.IO.File]::Exists($runner)) { throw ('Engine-Testlaeufer fehlt: ' + $runner + ' (ohne Tests: -OhneTests).') }
    $rc = Invoke-BhNativ -Datei (Get-BhPowerShell51) -Argumente @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $runner) -Arbeitsordner $script:Info.EngineQuelle
    if ($rc -ne 0) { throw ('Engine-Tests: ' + $rc + ' fehlgeschlagen.') }
    return 'alle bestanden'
}

function Invoke-Veroeffentlichen {
    $dist = $script:Info.Dist
    if (-not (Test-BhImOrdner -Pfad $dist -Basis $script:Info.DistBasis)) { throw ('Unerwarteter Paketordner: ' + $dist) }
    if ([System.IO.Directory]::Exists($dist)) {
        try {
            $n = Remove-BhOrdnerInhalt -Pfad $dist
            Write-BhDetail ('altes Paket entfernt (' + $n + ' Dateien)')
        } catch {
            throw ('Paketordner ist gesperrt (laeuft OnidevShield.exe noch?): ' + $_.Exception.Message)
        }
    }
    $sc = 'false'
    if ($SelfContained) { $sc = 'true' }
    $argumente = @('publish', $script:AppProjekt, '-c', $Konfiguration, '-r', $script:Rid, '--self-contained', $sc, '-o', $dist,
        '--artifacts-path', $script:Info.Artefakte) + $script:Info.Offline + @('-p:EngineQuelle=' + $script:Info.EnginePaket)
    if ($script:Info.ReadyToRun) { $argumente += '-p:PublishReadyToRun=true' }
    $argumente += @('--disable-build-servers', '-nologo', '-tl:off', '-v:minimal', '-clp:Summary')
    Invoke-Dotnet -Argumente $argumente -Was 'Publish'
    return (Get-BhRelativerPfad -Pfad $dist -Basis $script:Repo)
}

function Get-ManifestDatei {
    $objApp = Join-Path $script:Info.Artefakte ('obj\' + $script:AppName)
    $erwartet = Join-Path $objApp ($Konfiguration.ToLowerInvariant() + '_' + $script:Rid + '\engine-manifest.txt')
    if ([System.IO.File]::Exists($erwartet)) { return $erwartet }
    if ([System.IO.Directory]::Exists($objApp)) {
        $kandidat = Get-ChildItem -LiteralPath $objApp -Recurse -Filter 'engine-manifest.txt' -File -ErrorAction SilentlyContinue |
            Where-Object { $_.DirectoryName -like ('*' + $script:Rid + '*') } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($null -ne $kandidat) { return $kandidat.FullName }
    }
    return $null
}

function Invoke-PaketPruefen {
    $dist = $script:Info.Dist
    $engine = Join-Path $dist 'engine'
    $probleme = New-Object System.Collections.Generic.List[string]

    foreach ($pflicht in @('OnidevShield.exe', 'OnidevShield.dll', 'Onidev.Shield.Core.dll', 'Onidev.Shield.Assistent.dll', 'Anthropic.dll', 'OnidevShield.runtimeconfig.json')) {
        if (-not [System.IO.File]::Exists((Join-Path $dist $pflicht))) { $probleme.Add('fehlt: ' + $pflicht) }
    }
    foreach ($rel in (Get-BhFehlendeEngineDateien -EngineOrdner $engine)) { $probleme.Add('fehlt: engine\' + $rel) }

    $alle = Get-BhDateien -Ordner $dist
    foreach ($rel in $alle) {
        $teile = $rel.Split('\')
        if ($teile[0] -ieq 'engine') {
            if ($teile.Count -gt 2 -and (@('tests', 'tools', 'Berichte', 'Quarantaene') -icontains $teile[1])) { $probleme.Add('gehoert nicht ins Paket: ' + $rel) }
            if (($teile | Where-Object { $_ -ieq 'fixtures' }).Count -gt 0) { $probleme.Add('gehoert nicht ins Paket: ' + $rel) }
            if ($rel -like '*.md' -or $rel -like '*.bak' -or $rel -like '*~') { $probleme.Add('gehoert nicht ins Paket: ' + $rel) }
        }
        if ($Konfiguration -eq 'Release' -and ($rel -like '*MockEngine*' -or $teile[0] -ieq 'tools')) { $probleme.Add('MockEngine/Werkzeug im Release: ' + $rel) }
    }

    $engineDateien = Get-BhDateien -Ordner $engine
    $erwartet = $script:Info.EngineDateien
    foreach ($rel in $erwartet) { if ($engineDateien -notcontains $rel) { $probleme.Add('Engine-Datei fehlt im Paket: ' + $rel) } }
    foreach ($rel in $engineDateien) { if ($erwartet -notcontains $rel) { $probleme.Add('unerwartete Engine-Datei im Paket: ' + $rel) } }
    foreach ($a in (Compare-BhOrdnerInhalt -OrdnerA $script:Info.EnginePaket -OrdnerB $engine -Dateien $erwartet)) { $probleme.Add('Engine: ' + $a) }

    $manifestDatei = Get-ManifestDatei
    $manifest = $null
    if ($null -eq $manifestDatei) {
        $probleme.Add('engine-manifest.txt aus dem Publish-Build nicht gefunden')
    } else {
        $manifest = Read-BhEngineManifest -Pfad $manifestDatei
        foreach ($p in (Test-BhEngineManifest -Manifest $manifest -EngineOrdner $engine)) { $probleme.Add('Manifest: ' + $p) }
        Write-BhDetail ('Manifest: ' + $manifestDatei + ' (' + $manifest.Count + ' Eintraege)')
    }
    if ($probleme.Count -gt 0) {
        foreach ($p in $probleme) { Write-BhFehler $p }
        throw ('Paketpruefung: ' + $probleme.Count + ' Problem(e), erstes: ' + $probleme[0])
    }
    Write-BhOk ('Inhalt ok, keine MockEngine, Engine identisch mit dem Engine-Paket, Manifest passt (' + $manifest.Count + ' Dateien)')

    $daten = Join-Path $script:Info.Artefakte 'kurzstart-daten'
    if ([System.IO.Directory]::Exists($daten)) { [void](Remove-BhOrdnerInhalt -Pfad $daten) }
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $argumente = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $engine 'Waechter.ps1'),
        '-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status')
    Write-BhDetail ('> powershell.exe ' + ((@($argumente | ForEach-Object { ConvertTo-BhArgument $_ })) -join ' '))
    $erg = Invoke-BhNativAusgabe -Datei (Get-BhPowerShell51) -Argumente $argumente -Kodierung (New-Object System.Text.UTF8Encoding($false))
    $uhr.Stop()
    $typen = New-Object System.Collections.Generic.List[string]
    $version = $null
    foreach ($z in $erg.Zeilen) {
        if (-not $z.StartsWith('@@AF@@')) { continue }
        try {
            $ereignis = ConvertFrom-Json $z.Substring(6)
            $typen.Add([string]$ereignis.typ)
            if ($ereignis.typ -eq 'status') { $version = [string]$ereignis.engineVersion }
        } catch {
            $typen.Add('defekt')
        }
    }
    if ($erg.ExitCode -ne 0 -or $typen -notcontains 'start' -or $typen -notcontains 'status' -or $typen -notcontains 'ende' -or $typen -contains 'defekt') {
        throw ('Kurzstart der ausgelieferten Engine fehlgeschlagen: Exitcode ' + $erg.ExitCode + ', Ereignisse: ' + ($typen -join ', '))
    }
    $script:Info.EngineVersion = $version
    Write-BhOk ('Engine startet aus dem Paket: Status in ' + (Format-BhDauer $uhr.Elapsed.TotalMilliseconds) + ', Engine-Version ' + $version + ', Ereignisse ' + ($typen -join ', '))

    $danach = Test-BhEngineManifest -Manifest $manifest -EngineOrdner $engine
    if ($danach.Count -gt 0) { throw ('Engine-Ordner hat sich beim Kurzstart veraendert: ' + ($danach -join '; ')) }

    $gesamt = Get-BhOrdnerGroesse -Ordner $dist
    $eng = Get-BhOrdnerGroesse -Ordner $engine
    $script:Paket = [pscustomobject]@{
        Ordner      = $dist
        Dateien     = $gesamt.Anzahl
        Bytes       = $gesamt.Bytes
        ExeBytes    = (New-Object System.IO.FileInfo((Join-Path $dist 'OnidevShield.exe'))).Length
        DllBytes    = (New-Object System.IO.FileInfo((Join-Path $dist 'OnidevShield.dll'))).Length
        CoreBytes   = (New-Object System.IO.FileInfo((Join-Path $dist 'Onidev.Shield.Core.dll'))).Length
        EngineAnz   = $eng.Anzahl
        EngineBytes = $eng.Bytes
        Manifest    = $manifest.Count
    }
    return ('' + $gesamt.Anzahl + ' Dateien, ' + (Format-BhGroesse $gesamt.Bytes))
}

function Show-Zusammenfassung {
    param([double]$GesamtMs, [int]$ExitCode)
    Write-BhKopf 'Zusammenfassung'
    $variante = 'framework-abhaengig'
    if ($SelfContained) { $variante = 'self-contained' }
    Write-BhInfo ('ONIDEV Shield ' + $script:Info.Version + '  |  ' + $Konfiguration + ', ' + $variante + ', ' + $script:Rid + '  |  ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))
    Write-BhInfo ''
    Write-BhSchrittTabelle
    Write-BhInfo ''
    if ($null -ne $script:Paket) {
        $p = $script:Paket
        Write-BhInfo ('Paket:       ' + $p.Ordner)
        Write-BhInfo ('             ' + $p.Dateien + ' Dateien, ' + (Format-BhGroesse $p.Bytes))
        Write-BhInfo ('Programm:    OnidevShield.exe ' + (Format-BhGroesse $p.ExeBytes) + ', OnidevShield.dll ' + (Format-BhGroesse $p.DllBytes) + ', Onidev.Shield.Core.dll ' + (Format-BhGroesse $p.CoreBytes))
        Write-BhInfo ('Engine:      engine\ ' + $p.EngineAnz + ' Dateien, ' + (Format-BhGroesse $p.EngineBytes) + ', Manifest ' + $p.Manifest + ' Eintraege, Engine-Version ' + $script:Info.EngineVersion)
        if ($SelfContained) { Write-BhInfo 'Laufzeit:    .NET wird mitgeliefert (self-contained)' }
        else { Write-BhInfo ('Laufzeit:    Zielrechner braucht die .NET Desktop Runtime ' + ($script:Info.Tfm -replace '^net', '') + ' (x64)') }
        $r2r = 'aus'
        if ($script:Info.ReadyToRun) { $r2r = 'an' }
        Write-BhInfo ('ReadyToRun:  ' + $r2r + ' (' + $script:Info.R2RGrund + ')')
    } else {
        Write-BhInfo 'Paket:       nicht erzeugt'
    }
    Write-BhInfo ('Gesamtdauer: ' + (Format-BhDauer $GesamtMs))
    Write-BhZeile ''
    if ($ExitCode -eq 0) { Write-BhZeile '  ERGEBNIS: ERFOLGREICH' Green }
    else { Write-BhZeile ('  ERGEBNIS: FEHLGESCHLAGEN (Exitcode ' + $ExitCode + ')') Red }
}

$gesamtUhr = [System.Diagnostics.Stopwatch]::StartNew()
$exitCode = 0
Write-BhZeile ''
Write-BhZeile '  ONIDEV Shield - Build  (by Oni - github.com/iamtherealcat)' Magenta
try {
    Invoke-BhSchritt 'Vorbereitung' { Invoke-Vorbereitung }
    Invoke-BhSchritt 'Engine-Paket' { Invoke-EnginePaket }
    Invoke-BhSchritt 'Build' { Invoke-LoesungBauen }
    if ($OhneTests) {
        Skip-BhSchritt 'Kern-Tests' '-OhneTests'
        Skip-BhSchritt 'Engine-Tests' '-OhneTests'
    } else {
        $testFehler = New-Object System.Collections.Generic.List[string]
        try { Invoke-BhSchritt 'Kern-Tests' { Invoke-KernTests } } catch { Write-BhFehler $_.Exception.Message; $testFehler.Add('Kern-Tests') }
        try { Invoke-BhSchritt 'Engine-Tests' { Invoke-EngineTests } } catch { Write-BhFehler $_.Exception.Message; $testFehler.Add('Engine-Tests') }
        if ($testFehler.Count -gt 0) { throw ('Tests fehlgeschlagen (' + ($testFehler -join ', ') + ') - kein Paket erzeugt.') }
    }
    Invoke-BhSchritt 'Publish' { Invoke-Veroeffentlichen }
    Invoke-BhSchritt 'Paket pruefen' { Invoke-PaketPruefen }
} catch {
    $exitCode = 1
    if ($_.Exception -is [System.ArgumentException]) { $exitCode = 2 }
    Write-BhZeile ''
    Write-BhFehler $_.Exception.Message
} finally {
    if ($null -ne $script:AlteKonsolenKodierung) {
        try { [Console]::OutputEncoding = $script:AlteKonsolenKodierung } catch { $null = $_ }
    }
    $gesamtUhr.Stop()
    Show-Zusammenfassung -GesamtMs $gesamtUhr.Elapsed.TotalMilliseconds -ExitCode $exitCode
}
exit $exitCode
