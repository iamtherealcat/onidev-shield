$script:BhDe = [System.Globalization.CultureInfo]::GetCultureInfo('de-DE')

function Write-BhZeile {
    param([AllowEmptyString()][string]$Text = '', [ConsoleColor]$Farbe = [ConsoleColor]::Gray)
    Microsoft.PowerShell.Utility\Write-Host $Text -ForegroundColor $Farbe
}

function Write-BhKopf {
    param([string]$Text)
    Write-BhZeile ''
    Write-BhZeile ('=== ' + $Text + ' ' + ('=' * [Math]::Max(3, 70 - $Text.Length))) Cyan
}

function Write-BhInfo { param([AllowEmptyString()][string]$Text) Write-BhZeile ('  ' + $Text) Gray }
function Write-BhDetail { param([AllowEmptyString()][string]$Text) Write-BhZeile ('    ' + $Text) DarkGray }
function Write-BhOk { param([string]$Text) Write-BhZeile ('  [ OK ] ' + $Text) Green }
function Write-BhWarnung { param([string]$Text) Write-BhZeile ('  [WARN] ' + $Text) Yellow }
function Write-BhFehler { param([string]$Text) Write-BhZeile ('  [FEHL] ' + $Text) Red }

$script:BhSchritte = New-Object System.Collections.Generic.List[object]

function Invoke-BhSchritt {
    param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][scriptblock]$Aktion)
    Write-BhKopf $Name
    $eintrag = [pscustomobject]@{ Name = $Name; Ergebnis = 'laeuft'; DauerMs = [double]0; Info = '' }
    $script:BhSchritte.Add($eintrag)
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $ausgabe = @(& $Aktion)
        $eintrag.Ergebnis = 'ok'
        if ($ausgabe.Count -gt 0) { $eintrag.Info = [string]$ausgabe[$ausgabe.Count - 1] }
    } catch {
        $eintrag.Ergebnis = 'FEHLER'
        $eintrag.Info = $_.Exception.Message
        throw
    } finally {
        $uhr.Stop()
        $eintrag.DauerMs = $uhr.Elapsed.TotalMilliseconds
    }
}

function Skip-BhSchritt {
    param([Parameter(Mandatory = $true)][string]$Name, [string]$Grund = '')
    $script:BhSchritte.Add([pscustomobject]@{ Name = $Name; Ergebnis = 'uebersprungen'; DauerMs = [double]0; Info = $Grund })
}

function Write-BhSchrittTabelle {
    Write-BhInfo ('{0,-18} {1,-14} {2,10}  {3}' -f 'Schritt', 'Ergebnis', 'Dauer', 'Info')
    foreach ($s in $script:BhSchritte) {
        $farbe = [ConsoleColor]::Yellow
        if ($s.Ergebnis -eq 'ok') { $farbe = [ConsoleColor]::Green }
        elseif ($s.Ergebnis -eq 'uebersprungen') { $farbe = [ConsoleColor]::DarkGray }
        elseif ($s.Ergebnis -eq 'FEHLER') { $farbe = [ConsoleColor]::Red }
        $dauer = ''
        if ($s.Ergebnis -ne 'uebersprungen') { $dauer = Format-BhDauer $s.DauerMs }
        $info = [string]$s.Info
        if ($info.Length -gt 90) { $info = $info.Substring(0, 87) + '...' }
        Write-BhZeile ('  {0,-18} {1,-14} {2,10}  {3}' -f $s.Name, $s.Ergebnis, $dauer, $info) $farbe
    }
}

function Format-BhGroesse {
    param([long]$Bytes)
    if ($Bytes -lt 1024) { return ('{0} B' -f $Bytes) }
    if ($Bytes -lt 1048576) { return [string]::Format($script:BhDe, '{0:N1} KB', ($Bytes / 1024.0)) }
    if ($Bytes -lt 1073741824) { return [string]::Format($script:BhDe, '{0:N1} MB', ($Bytes / 1048576.0)) }
    return [string]::Format($script:BhDe, '{0:N2} GB', ($Bytes / 1073741824.0))
}

function Format-BhDauer {
    param([double]$Millisekunden)
    if ($Millisekunden -lt 60000) { return [string]::Format($script:BhDe, '{0:N1} s', ($Millisekunden / 1000.0)) }
    $ts = [TimeSpan]::FromMilliseconds($Millisekunden)
    return ('{0}:{1:00} min' -f [int][Math]::Floor($ts.TotalMinutes), $ts.Seconds)
}

function Get-BhVollerPfad {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $voll = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Pfad)
    $voll = [System.IO.Path]::GetFullPath($voll)
    if ($voll.Length -gt 3) { $voll = $voll.TrimEnd('\') }
    return $voll
}

function Test-BhImOrdner {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Basis)
    $p = (Get-BhVollerPfad $Pfad).TrimEnd('\') + '\'
    $b = (Get-BhVollerPfad $Basis).TrimEnd('\') + '\'
    return $p.StartsWith($b, [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-BhRelativerPfad {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Basis)
    $b = $Basis.TrimEnd('\') + '\'
    if ($Pfad.StartsWith($b, [System.StringComparison]::OrdinalIgnoreCase)) { return $Pfad.Substring($b.Length) }
    return $Pfad
}

function Test-BhVerknuepfung {
    param([Parameter(Mandatory = $true)][System.IO.FileSystemInfo]$Eintrag)
    return (($Eintrag.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
}

function Get-BhDateien {
    param([Parameter(Mandatory = $true)][string]$Ordner)
    $wurzel = New-Object System.IO.DirectoryInfo($Ordner)
    $liste = New-Object System.Collections.Generic.List[string]
    if (-not $wurzel.Exists) { return ,([string[]]@()) }
    $stapel = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
    $stapel.Push($wurzel)
    while ($stapel.Count -gt 0) {
        $d = $stapel.Pop()
        foreach ($e in $d.GetFileSystemInfos()) {
            if ($e -is [System.IO.DirectoryInfo]) {
                if (Test-BhVerknuepfung $e) { continue }
                $stapel.Push([System.IO.DirectoryInfo]$e)
            } elseif (-not (Test-BhVerknuepfung $e)) {
                $liste.Add((Get-BhRelativerPfad -Pfad $e.FullName -Basis $wurzel.FullName))
            }
        }
    }
    $liste.Sort([System.StringComparer]::OrdinalIgnoreCase)
    return ,([string[]]$liste.ToArray())
}

function Get-BhOrdnerGroesse {
    param([Parameter(Mandatory = $true)][string]$Ordner)
    $anzahl = 0
    $bytes = [long]0
    foreach ($rel in (Get-BhDateien -Ordner $Ordner)) {
        $anzahl++
        $bytes += (New-Object System.IO.FileInfo((Join-Path $Ordner $rel))).Length
    }
    return [pscustomobject]@{ Anzahl = $anzahl; Bytes = $bytes }
}

function Get-BhSha256 {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    return (Get-FileHash -LiteralPath $Pfad -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Test-BhUtf8Bom {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $kopf = New-Object byte[] 3
    $strom = [System.IO.File]::OpenRead($Pfad)
    try { $n = $strom.Read($kopf, 0, 3) } finally { $strom.Dispose() }
    return ($n -eq 3 -and $kopf[0] -eq 0xEF -and $kopf[1] -eq 0xBB -and $kopf[2] -eq 0xBF)
}

function Remove-BhOrdnerInhalt {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $wurzel = New-Object System.IO.DirectoryInfo($Pfad)
    if (-not $wurzel.Exists) { return 0 }
    $dateien = 0
    $ordner = New-Object System.Collections.Generic.List[string]
    $stapel = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
    $stapel.Push($wurzel)
    while ($stapel.Count -gt 0) {
        $d = $stapel.Pop()
        foreach ($e in $d.GetFileSystemInfos()) {
            if ($e -is [System.IO.DirectoryInfo]) {
                if (Test-BhVerknuepfung $e) { [System.IO.Directory]::Delete($e.FullName, $false); continue }
                $ordner.Add($e.FullName)
                $stapel.Push([System.IO.DirectoryInfo]$e)
            } else {
                if (($e.Attributes -band [System.IO.FileAttributes]::ReadOnly) -ne 0) { $e.Attributes = [System.IO.FileAttributes]::Normal }
                $e.Delete()
                $dateien++
            }
        }
    }
    for ($i = $ordner.Count - 1; $i -ge 0; $i--) { [System.IO.Directory]::Delete($ordner[$i], $false) }
    return $dateien
}

function Copy-BhOrdnerGefiltert {
    param(
        [Parameter(Mandatory = $true)][string]$Quelle,
        [Parameter(Mandatory = $true)][string]$Ziel,
        [string[]]$OrdnerNamen = @(),
        [string[]]$OrdnerPfade = @(),
        [string[]]$DateiMuster = @()
    )
    $quelleVoll = Get-BhVollerPfad $Quelle
    $zielVoll = Get-BhVollerPfad $Ziel
    $kopiert = New-Object System.Collections.Generic.List[string]
    $uebersprungen = New-Object System.Collections.Generic.List[object]
    $bytes = [long]0
    $stapel = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
    $stapel.Push((New-Object System.IO.DirectoryInfo($quelleVoll)))
    while ($stapel.Count -gt 0) {
        $d = $stapel.Pop()
        foreach ($e in $d.GetFileSystemInfos()) {
            $rel = Get-BhRelativerPfad -Pfad $e.FullName -Basis $quelleVoll
            if ($e -is [System.IO.DirectoryInfo]) {
                $grund = $null
                if (Test-BhVerknuepfung $e) { $grund = 'Verknuepfung (Junction/Symlink)' }
                elseif ($OrdnerNamen -icontains $e.Name) { $grund = 'Ordner ' + $e.Name }
                elseif ($OrdnerPfade -icontains $rel) { $grund = 'Ordner ' + $rel }
                if ($null -ne $grund) {
                    $uebersprungen.Add([pscustomobject]@{ Pfad = $rel + '\'; Grund = $grund })
                    continue
                }
                $stapel.Push([System.IO.DirectoryInfo]$e)
                continue
            }
            $grund = $null
            if (Test-BhVerknuepfung $e) { $grund = 'Verknuepfung (Symlink)' }
            else {
                foreach ($m in $DateiMuster) {
                    if ($e.Name -like $m) { $grund = 'Muster ' + $m; break }
                }
            }
            if ($null -ne $grund) {
                $uebersprungen.Add([pscustomobject]@{ Pfad = $rel; Grund = $grund })
                continue
            }
            $zielDatei = Join-Path $zielVoll $rel
            [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($zielDatei))
            [System.IO.File]::Copy($e.FullName, $zielDatei, $true)
            $kopiert.Add($rel)
            $bytes += ([System.IO.FileInfo]$e).Length
        }
    }
    $kopiert.Sort([System.StringComparer]::OrdinalIgnoreCase)
    return [pscustomobject]@{ Kopiert = [string[]]$kopiert.ToArray(); Uebersprungen = $uebersprungen.ToArray(); Bytes = $bytes }
}

function Compare-BhOrdnerInhalt {
    param([Parameter(Mandatory = $true)][string]$OrdnerA, [Parameter(Mandatory = $true)][string]$OrdnerB, [string[]]$Dateien)
    $abweichungen = New-Object System.Collections.Generic.List[string]
    foreach ($rel in $Dateien) {
        $a = Join-Path $OrdnerA $rel
        $b = Join-Path $OrdnerB $rel
        if (-not [System.IO.File]::Exists($b)) { $abweichungen.Add('fehlt: ' + $rel); continue }
        if (-not [System.IO.File]::Exists($a)) { $abweichungen.Add('Quelle fehlt: ' + $rel); continue }
        if ((Get-BhSha256 $a) -ne (Get-BhSha256 $b)) { $abweichungen.Add('abweichend: ' + $rel) }
    }
    return ,([string[]]$abweichungen.ToArray())
}

function ConvertTo-BhArgument {
    param([AllowEmptyString()][string]$Wert)
    if ($Wert.Length -gt 0 -and $Wert -notmatch '[\s"]') { return $Wert }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('"')
    $rueckstriche = 0
    foreach ($c in $Wert.ToCharArray()) {
        if ($c -eq [char]'\') { $rueckstriche++; continue }
        if ($c -eq [char]'"') {
            [void]$sb.Append([char]'\', (2 * $rueckstriche + 1))
            [void]$sb.Append([char]'"')
            $rueckstriche = 0
            continue
        }
        if ($rueckstriche -gt 0) { [void]$sb.Append([char]'\', $rueckstriche); $rueckstriche = 0 }
        [void]$sb.Append($c)
    }
    if ($rueckstriche -gt 0) { [void]$sb.Append([char]'\', (2 * $rueckstriche)) }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function Get-BhDotnetUmgebung {
    return @{
        'DOTNET_CLI_TELEMETRY_OPTOUT'              = '1'
        'DOTNET_NOLOGO'                            = '1'
        'DOTNET_SKIP_FIRST_TIME_EXPERIENCE'        = '1'
        'DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE' = '1'
        'DOTNET_GENERATE_ASPNET_CERTIFICATE'       = 'false'
        'DOTNET_ADD_GLOBAL_TOOLS_TO_PATH'          = 'false'
        'MSBUILDDISABLENODEREUSE'                  = '1'
    }
}

function Get-BhNuGetOfflineArgumente {
    param([Parameter(Mandatory = $true)][string]$ArtefaktOrdner)
    $leer = Join-Path $ArtefaktOrdner 'nuget-offline'
    [void][System.IO.Directory]::CreateDirectory($leer)
    return @('--source', $leer, '-p:NuGetAudit=false')
}

function Find-BhDotnet {
    $cmd = Get-Command -Name 'dotnet.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $cmd) { return $cmd.Source }
    $standard = Join-Path $env:ProgramFiles 'dotnet\dotnet.exe'
    if ([System.IO.File]::Exists($standard)) { return $standard }
    return $null
}

function Get-BhPowerShell51 {
    return (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe')
}

function Invoke-BhNativ {
    param(
        [Parameter(Mandatory = $true)][string]$Datei,
        [string[]]$Argumente = @(),
        [hashtable]$Umgebung,
        [string]$Arbeitsordner
    )
    $zeile = (@($Argumente | ForEach-Object { ConvertTo-BhArgument $_ }) -join ' ')
    Write-BhDetail ('> ' + (ConvertTo-BhArgument $Datei) + ' ' + $zeile)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Datei
    $psi.Arguments = $zeile
    $psi.UseShellExecute = $false
    if ($Arbeitsordner) { $psi.WorkingDirectory = $Arbeitsordner }
    if ($null -ne $Umgebung) {
        foreach ($k in $Umgebung.Keys) { $psi.EnvironmentVariables[[string]$k] = [string]$Umgebung[$k] }
    }
    $p = [System.Diagnostics.Process]::Start($psi)
    try {
        $p.WaitForExit()
        return $p.ExitCode
    } finally {
        $p.Dispose()
    }
}

function Invoke-BhNativAusgabe {
    param(
        [Parameter(Mandatory = $true)][string]$Datei,
        [string[]]$Argumente = @(),
        [hashtable]$Umgebung,
        [System.Text.Encoding]$Kodierung
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Datei
    $psi.Arguments = (@($Argumente | ForEach-Object { ConvertTo-BhArgument $_ }) -join ' ')
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardInput = $true
    if ($null -ne $Kodierung) { $psi.StandardOutputEncoding = $Kodierung }
    if ($null -ne $Umgebung) {
        foreach ($k in $Umgebung.Keys) { $psi.EnvironmentVariables[[string]$k] = [string]$Umgebung[$k] }
    }
    $p = [System.Diagnostics.Process]::Start($psi)
    try {
        $p.StandardInput.Close()
        $text = $p.StandardOutput.ReadToEnd()
        $p.WaitForExit()
        $zeilen = @($text -split "`r?`n" | Where-Object { $_ -ne '' })
        return [pscustomobject]@{ ExitCode = $p.ExitCode; Zeilen = [string[]]$zeilen }
    } finally {
        $p.Dispose()
    }
}

function Get-BhMsBuildWerte {
    param(
        [Parameter(Mandatory = $true)][string]$Dotnet,
        [Parameter(Mandatory = $true)][string]$Projekt,
        [string[]]$Eigenschaften = @(),
        [string[]]$Elemente = @(),
        [string[]]$ZusatzArgumente = @()
    )
    $argumente = New-Object System.Collections.Generic.List[string]
    $argumente.Add('msbuild')
    $argumente.Add($Projekt)
    $argumente.Add('-nologo')
    foreach ($e in $Eigenschaften) { $argumente.Add('-getProperty:' + $e) }
    foreach ($e in $Elemente) { $argumente.Add('-getItem:' + $e) }
    foreach ($z in $ZusatzArgumente) { $argumente.Add($z) }
    $erg = Invoke-BhNativAusgabe -Datei $Dotnet -Argumente $argumente.ToArray() -Umgebung (Get-BhDotnetUmgebung) -Kodierung ([Console]::OutputEncoding)
    if ($erg.ExitCode -ne 0) {
        throw ('Projektauswertung fehlgeschlagen (Exitcode ' + $erg.ExitCode + '): ' + (($erg.Zeilen | Select-Object -Last 5) -join ' | '))
    }
    $text = ($erg.Zeilen -join "`n").Trim()
    if (($Eigenschaften.Count + $Elemente.Count) -eq 1 -and $Elemente.Count -eq 0) { return $text }
    $start = $text.IndexOf('{')
    if ($start -lt 0) { throw ('Projektauswertung lieferte kein JSON: ' + $text) }
    return ($text.Substring($start) | ConvertFrom-Json)
}

function Get-BhNuGetOrdner {
    param([Parameter(Mandatory = $true)][string]$Dotnet)
    $ordner = New-Object System.Collections.Generic.List[string]
    $global = $env:NUGET_PACKAGES
    if ([string]::IsNullOrWhiteSpace($global)) {
        try {
            $erg = Invoke-BhNativAusgabe -Datei $Dotnet -Argumente @('nuget', 'locals', 'global-packages', '--list') -Umgebung (Get-BhDotnetUmgebung) -Kodierung ([Console]::OutputEncoding)
            foreach ($z in $erg.Zeilen) {
                $m = [regex]::Match($z, '^\s*global-packages:\s*(.+?)\s*$')
                if ($m.Success) { $global = $m.Groups[1].Value }
            }
        } catch {
            $global = $null
        }
    }
    if ([string]::IsNullOrWhiteSpace($global)) { $global = Join-Path $env:USERPROFILE '.nuget\packages' }
    foreach ($kandidat in @($global, (Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Shared\NuGetPackages'))) {
        if (-not [string]::IsNullOrWhiteSpace($kandidat) -and [System.IO.Directory]::Exists($kandidat)) { $ordner.Add($kandidat.TrimEnd('\')) }
    }
    return ,([string[]]$ordner.ToArray())
}

function Find-BhPack {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Version,
        [string]$PacksOrdner,
        [string[]]$NuGetOrdner = @()
    )
    if ($PacksOrdner) {
        $p = Join-Path (Join-Path $PacksOrdner $Name) $Version
        if ([System.IO.Directory]::Exists($p)) { return $p }
    }
    foreach ($n in $NuGetOrdner) {
        $p = Join-Path (Join-Path $n $Name.ToLowerInvariant()) $Version.ToLowerInvariant()
        if ([System.IO.File]::Exists((Join-Path $p ($Name.ToLowerInvariant() + '.nuspec')))) { return $p }
    }
    return $null
}

$script:BhEnginePflichtDateien = @(
    'Waechter.ps1', 'Start-Waechter.cmd', 'lib\Common.ps1', 'lib\Schutz.ps1', 'lib\Nativ.ps1',
    'modules\Persistenz.ps1', 'modules\System.ps1', 'modules\Projekte.ps1', 'modules\Bibliotheken.ps1',
    'modules\QuarantaeneBericht.ps1', 'modules\Bericht.ps1'
)

function Get-BhFehlendeEngineDateien {
    param([Parameter(Mandatory = $true)][string]$EngineOrdner)
    $fehlt = New-Object System.Collections.Generic.List[string]
    foreach ($rel in $script:BhEnginePflichtDateien) {
        if (-not [System.IO.File]::Exists((Join-Path $EngineOrdner $rel))) { $fehlt.Add($rel) }
    }
    return ,([string[]]$fehlt.ToArray())
}

function Read-BhEngineManifest {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $tabelle = @{}
    foreach ($zeile in [System.IO.File]::ReadAllLines($Pfad)) {
        $z = $zeile.Trim()
        if ($z.Length -eq 0 -or $z.StartsWith('#')) { continue }
        $m = [regex]::Match($z, '^([0-9a-fA-F]{64})\s+(.+)$')
        if (-not $m.Success) { continue }
        $rel = $m.Groups[2].Value.Trim().Replace('/', '\').TrimStart('\')
        if ($rel.StartsWith('engine\', [System.StringComparison]::OrdinalIgnoreCase)) { $rel = $rel.Substring(7) }
        $tabelle[$rel.ToLowerInvariant()] = $m.Groups[1].Value.ToLowerInvariant()
    }
    return $tabelle
}

function Test-BhEngineManifest {
    param([Parameter(Mandatory = $true)][hashtable]$Manifest, [Parameter(Mandatory = $true)][string]$EngineOrdner)
    $probleme = New-Object System.Collections.Generic.List[string]
    if ($Manifest.Count -eq 0) { $probleme.Add('Manifest ist leer'); return ,([string[]]$probleme.ToArray()) }
    foreach ($rel in $Manifest.Keys) {
        $datei = Join-Path $EngineOrdner $rel
        if (-not [System.IO.File]::Exists($datei)) { $probleme.Add('fehlt: ' + $rel); continue }
        if ((Get-BhSha256 $datei) -ne $Manifest[$rel]) { $probleme.Add('veraendert: ' + $rel) }
    }
    foreach ($rel in (Get-BhDateien -Ordner $EngineOrdner)) {
        if (-not $Manifest.ContainsKey($rel.ToLowerInvariant())) { $probleme.Add('unbekannte Datei: ' + $rel) }
    }
    return ,([string[]]$probleme.ToArray())
}
