[CmdletBinding()]
param(
    [string]$Gruppe = '*',
    [string]$Name = '*',
    [switch]$Ausfuehrlich
)

$script:TestOrdner = $PSScriptRoot
$script:WaechterWurzel = [System.IO.Path]::GetDirectoryName($PSScriptRoot)
$env:WAECHTER_TESTMODUS = '1'
$script:TestZeitfaktor = 1
if ($env:WAECHTER_TEST_ZEITFAKTOR -match '^[1-9]$') { $script:TestZeitfaktor = [int]$env:WAECHTER_TEST_ZEITFAKTOR }
. ([System.IO.Path]::Combine($script:WaechterWurzel, 'lib\Common.ps1'))
$script:SchutzDatei = [System.IO.Path]::Combine($script:WaechterWurzel, 'lib\Schutz.ps1')
if ([System.IO.File]::Exists($script:SchutzDatei)) { . $script:SchutzDatei }
$script:WaechterLeise = $true

$script:WaechterTests = [System.Collections.Generic.List[object]]::new()
$script:LadeFehler = [System.Collections.Generic.List[object]]::new()

foreach ($modulName in $script:WaechterModulDateien) {
    $modulDatei = [System.IO.Path]::Combine($script:WaechterWurzel, 'modules', ($modulName + '.ps1'))
    if (-not [System.IO.File]::Exists($modulDatei)) { $script:LadeFehler.Add([pscustomobject]@{ Datei = $modulDatei; Fehler = 'Datei fehlt.' }); continue }
    try { . $modulDatei } catch { $script:LadeFehler.Add([pscustomobject]@{ Datei = $modulDatei; Fehler = $_.Exception.Message }) }
}

function Register-WaechterTest {
    param([Parameter(Mandatory = $true)][string]$Gruppe, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][scriptblock]$Skript)
    $script:WaechterTests.Add([pscustomobject]@{ Gruppe = $Gruppe; Name = $Name; Skript = $Skript })
}

$script:WaechterUebersprungenPraefix = 'WAECHTER-UEBERSPRUNGEN: '
function Skip-WaechterTest {
    param([Parameter(Mandatory = $true)][string]$Grund)
    throw ($script:WaechterUebersprungenPraefix + $Grund)
}

function Assert-WaechterWahr {
    param($Bedingung, [string]$Nachricht = 'Bedingung')
    if (-not $Bedingung) { throw ('Erwartet wahr: ' + $Nachricht) }
}

function Assert-WaechterFalsch {
    param($Bedingung, [string]$Nachricht = 'Bedingung')
    if ($Bedingung) { throw ('Erwartet falsch: ' + $Nachricht) }
}

function Test-WaechterTestGleich {
    param($A, $B, [switch]$GrossKlein)
    $aText = ($A -is [string] -or $A -is [char]); $bText = ($B -is [string] -or $B -is [char])
    if ($aText -and $bText) {
        $art = [System.StringComparison]::OrdinalIgnoreCase
        if ($GrossKlein) { $art = [System.StringComparison]::Ordinal }
        return [string]::Equals([string]$A, [string]$B, $art)
    }
    if (($aText -and $null -eq $B) -or ($bText -and $null -eq $A)) { return $false }
    return [bool]($A -eq $B)
}

function Test-WaechterTestTextIn {
    param([AllowNull()]$Wert, [Parameter(Mandatory = $true)][string[]]$Liste)
    if (-not ($Wert -is [string])) { return $false }
    foreach ($l in $Liste) { if ([string]::Equals($l, [string]$Wert, [System.StringComparison]::Ordinal)) { return $true } }
    return $false
}

function Assert-WaechterGleich {
    param($Erwartet, $Ist, [string]$Nachricht = 'Wert')
    if (-not (Test-WaechterTestGleich $Erwartet $Ist)) { throw ("{0}: erwartet '{1}', erhalten '{2}'" -f $Nachricht, $Erwartet, $Ist) }
}

function Assert-WaechterGleichExakt {
    param($Erwartet, $Ist, [string]$Nachricht = 'Wert')
    if (-not (Test-WaechterTestGleich $Erwartet $Ist -GrossKlein)) { throw ("{0}: erwartet exakt '{1}', erhalten '{2}'" -f $Nachricht, $Erwartet, $Ist) }
}

function Assert-WaechterEnthaelt {
    param($Liste, $Element, [string]$Nachricht = 'Liste')
    $werte = [System.Collections.Generic.List[object]]::new()
    if ($null -ne $Liste) { foreach ($x in $Liste) { $werte.Add($x) } }
    foreach ($w in $werte) { if (Test-WaechterTestGleich $w $Element) { return } }
    throw ("{0}: '{1}' fehlt in [{2}]" -f $Nachricht, $Element, ($werte.ToArray() -join ', '))
}

function Assert-WaechterFehler {
    param([Parameter(Mandatory = $true)][scriptblock]$Skript, [string]$Nachricht = 'Aufruf')
    $geworfen = $false
    try { & $Skript | Out-Null } catch { $geworfen = $true }
    if (-not $geworfen) { throw ('Erwartete Ausnahme blieb aus: ' + $Nachricht) }
}

function Assert-WaechterFund {
    param($Fund, [string]$Modul)
    Assert-WaechterWahr (Test-WaechterFund $Fund) 'Test-WaechterFund'
    Assert-WaechterWahr ([string]$Fund.Id -cmatch '^(PERS|SYS|PROJ|BIB|ENG)-[0-9a-f]{16}(-[0-9]{1,3})?$') ('Id-Format: ' + $Fund.Id)
    if ($Modul) { Assert-WaechterGleich $Modul $Fund.Modul 'Modul' }
    Assert-WaechterWahr ([string]$Fund.Zeit -cmatch '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\z') ('Zeitformat: ' + $Fund.Zeit)
    Assert-WaechterWahr (-not [string]::IsNullOrWhiteSpace([string]$Fund.Beschreibung)) 'Beschreibung vorhanden'
    Assert-WaechterWahr (-not [string]::IsNullOrWhiteSpace([string]$Fund.Empfehlung)) 'Empfehlung vorhanden'
    if ($null -ne $Fund.Wert) { Assert-WaechterWahr (([string]$Fund.Wert).Length -le ($script:WaechterMaxWertLaenge + 60)) 'Wert gekuerzt' }
    $json = ConvertTo-Json -InputObject $Fund -Depth 12 -Compress
    $zurueck = ConvertFrom-Json $json
    Assert-WaechterGleich $Fund.Id $zurueck.Id 'JSON-Rundreise Id'
    Assert-WaechterWahr ($json -notmatch '"PSPath"') 'keine PS-Zusatzeigenschaften im JSON'
}

function Join-WaechterTestText {
    param([Parameter(Mandatory = $true)][string[]]$Teile)
    return ($Teile -join '')
}

function New-WaechterTestOrdner {
    param([Parameter(Mandatory = $true)][string]$Name)
    $p = [System.IO.Path]::Combine($script:TestOrdner, 'fixtures', ($Name + '-' + [guid]::NewGuid().ToString('N').Substring(0, 8)))
    [void][System.IO.Directory]::CreateDirectory($p)
    return $p
}

function Remove-WaechterTestOrdner {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $ord = [System.StringComparison]::Ordinal
    $fixtures = [System.IO.Path]::Combine($script:TestOrdner, 'fixtures').TrimEnd('\') + '\'
    if ($fixtures.StartsWith('\\?\', $ord)) { $fixtures = $fixtures.Substring(4) }
    $exakt = $Pfad.StartsWith('\\?\', $ord)
    $roh = $Pfad
    if ($exakt) { $roh = $Pfad.Substring(4) }
    $roh = $roh.TrimEnd('\')
    $gueltig = ($roh -cmatch '^[A-Za-z]:\\') -and $roh.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)
    if ($gueltig) {
        $verboten = [System.IO.Path]::GetInvalidFileNameChars()
        foreach ($teil in $roh.Substring(3).Split([char]'\')) {
            if ($teil.Length -eq 0 -or [string]::Equals($teil, '.', $ord) -or [string]::Equals($teil, '..', $ord) -or $teil.IndexOfAny($verboten) -ge 0) { $gueltig = $false }
        }
    }
    if ($gueltig -and -not $exakt) {
        $voll = $null
        try { $voll = [System.IO.Path]::GetFullPath($roh) } catch { $voll = $null }
        $gueltig = ($null -ne $voll -and [string]::Equals($voll, $roh, $ord))
    }
    if (-not $gueltig) { throw ('Remove-WaechterTestOrdner: verweigert (nur exakte Pfade unter tests\fixtures): ' + $Pfad) }
    $weg = '\\?\' + $fixtures.TrimEnd('\')
    $teile = $roh.Substring($fixtures.Length).Split([char]'\')
    for ($i = -1; $i -lt $teile.Length - 1; $i++) {
        if ($i -ge 0) { $weg = $weg + '\' + $teile[$i] }
        if (-not [System.IO.Directory]::Exists($weg)) { return }
        if (([int][System.IO.File]::GetAttributes($weg) -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw ('Remove-WaechterTestOrdner: verweigert (Verweis auf dem Weg): ' + $weg + ' in ' + $Pfad)
        }
    }
    $x = $weg + '\' + $teile[$teile.Length - 1]
    if (-not [System.IO.Directory]::Exists($x)) { return }
    $stapel = [System.Collections.Generic.Stack[string]]::new()
    $reihenfolge = [System.Collections.Generic.List[string]]::new()
    $stapel.Push($x)
    while ($stapel.Count -gt 0) {
        $d = $stapel.Pop()
        $reihenfolge.Add($d)
        if (([int][System.IO.File]::GetAttributes($d) -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
        foreach ($f in [System.IO.Directory]::GetFiles($d)) { Remove-WaechterTestDatei -Pfad $f }
        foreach ($u in [System.IO.Directory]::GetDirectories($d)) { $stapel.Push($u) }
    }
    for ($i = $reihenfolge.Count - 1; $i -ge 0; $i--) { [System.IO.Directory]::Delete($reihenfolge[$i], $false) }
}

function Remove-WaechterTestDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $attr = [int][System.IO.File]::GetAttributes($Pfad)
    $schutz = [int][System.IO.FileAttributes]::ReadOnly
    if (($attr -band $schutz) -ne 0 -and ($attr -band [int][System.IO.FileAttributes]::ReparsePoint) -eq 0 -and -not (Test-WaechterTestMehrfachLink -Pfad $Pfad)) {
        $neu = $attr -band (-bnot $schutz)
        if ($neu -eq 0) { $neu = [int][System.IO.FileAttributes]::Normal }
        [System.IO.File]::SetAttributes($Pfad, [System.IO.FileAttributes]$neu)
    }
    try { [System.IO.File]::Delete($Pfad) }
    catch {
        $meldung = $_.Exception.Message
        $grund = ''
        try { if (([int][System.IO.File]::GetAttributes($Pfad) -band $schutz) -ne 0) { $grund = ' (schreibgeschuetzt: bei mehreren harten Links, nicht feststellbarer Linkzahl oder einem Verweis hebt die Funktion den Schreibschutz nie auf)' } } catch { $grund = '' }
        throw ('Remove-WaechterTestOrdner: Datei nicht entfernt' + $grund + ': ' + $Pfad + ': ' + $meldung)
    }
}

function Test-WaechterTestMehrfachLink {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $griff = $null
    try {
        $freigabe = [System.IO.FileShare]([int][System.IO.FileShare]::ReadWrite -bor [int][System.IO.FileShare]::Delete)
        $griff = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, $freigabe)
        return [string]::Equals([string]([System.IO.FileInfo]::new($Pfad)).LinkType, 'HardLink', [System.StringComparison]::Ordinal)
    } catch { return $true }
    finally { if ($null -ne $griff) { $griff.Dispose() } }
}

$script:TestRegistryBasis = 'Software\WaechterTest'
$script:TestRegistryWurzel = $script:TestRegistryBasis + '\lauf-' + (Get-Date).ToString('yyyyMMddHHmmss', [System.Globalization.CultureInfo]::InvariantCulture) + '-p' + $PID.ToString([System.Globalization.CultureInfo]::InvariantCulture) + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)

function New-WaechterTestRegistrySchluessel {
    param([Parameter(Mandatory = $true)][string]$Name)
    if ($Name -match '\.\.|^\\') { throw 'Ungueltiger Name' }
    $unter = $script:TestRegistryWurzel + '\' + $Name
    $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($unter)
    $k.Close()
    return ('HKCU:\' + $unter)
}

function Set-WaechterTestRegistryWert {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name, [Parameter(Mandatory = $true)][object]$Wert, [string]$Art = 'String')
    $t = Split-WaechterRegPfad $Schluessel
    if ($null -eq $t -or -not [string]::Equals([string]$t.Hive, 'HKCU', [System.StringComparison]::OrdinalIgnoreCase) -or $t.Unterpfad -match '(?:^|\\)\.\.?(?:\\|$)' -or -not $t.Unterpfad.StartsWith($script:TestRegistryWurzel + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        throw ('Testwerte nur unterhalb HKCU:\' + $script:TestRegistryWurzel + '\ (Pfad von New-WaechterTestRegistrySchluessel verwenden)')
    }
    $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($t.Unterpfad)
    try { $k.SetValue($Name, $Wert, [Microsoft.Win32.RegistryValueKind]$Art) } finally { $k.Close() }
}

function Remove-WaechterTestRegistry {
    try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($script:TestRegistryWurzel, $false) } catch { }
    Clear-WaechterTestRegistryAlt
}

function Remove-WaechterTestRegistryBasisWennLeer {
    try {
        $basis = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($script:TestRegistryBasis)
        if ($null -eq $basis) { return }
        $leer = $false
        try { $leer = ($basis.SubKeyCount -eq 0 -and $basis.ValueCount -eq 0) } finally { $basis.Close() }
        if ($leer) { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey($script:TestRegistryBasis, $false) }
    } catch { }
}

function Test-WaechterTestRegistryWurzelVerwaist {
    param([Parameter(Mandatory = $true)][string]$Name, [datetime]$Jetzt = (Get-Date))
    if ([string]::Equals(($script:TestRegistryBasis + '\' + $Name), $script:TestRegistryWurzel, [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    $m = [regex]::Match($Name, '^lauf-([0-9]{14})-(?:p([0-9]{1,10})-)?[0-9a-f]{6}\z')
    if (-not $m.Success) { return $false }
    $zeit = [datetime]::MinValue
    if (-not [datetime]::TryParseExact($m.Groups[1].Value, 'yyyyMMddHHmmss', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$zeit)) { return $false }
    if (-not $m.Groups[2].Success) { return ($zeit -lt $Jetzt.AddHours(-2)) }
    $prozessId = 0
    if (-not [int]::TryParse($m.Groups[2].Value, [System.Globalization.NumberStyles]::None, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$prozessId)) { return $false }
    $p = $null
    try { $p = [System.Diagnostics.Process]::GetProcessById($prozessId) } catch { return $true }
    try {
        try { if ($p.HasExited) { return $true } } catch { }
        return ($p.StartTime -gt $zeit.AddSeconds(2))
    } catch { return $false } finally { $p.Dispose() }
}

function Clear-WaechterTestRegistryAlt {
    try {
        $basis = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($script:TestRegistryBasis)
        if ($null -eq $basis) { return }
        $namen = [string[]]@()
        try { $namen = $basis.GetSubKeyNames() } finally { $basis.Close() }
        $jetzt = Get-Date
        foreach ($n in $namen) {
            if (Test-WaechterTestRegistryWurzelVerwaist -Name $n -Jetzt $jetzt) {
                try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($script:TestRegistryBasis + '\' + $n, $false) } catch { }
            }
        }
    } catch { }
    Remove-WaechterTestRegistryBasisWennLeer
}

function Get-WaechterTestFreiesLaufwerk {
    $belegt = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) { [void]$belegt.Add($d.Name.Substring(0, 1)) }
    foreach ($b in @('Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', 'P', 'O', 'N', 'M')) { if (-not $belegt.Contains($b)) { return $b } }
    throw 'Kein freier Laufwerksbuchstabe fuer den Test gefunden.'
}

function Test-WaechterTestLokalerPfad {
    param([AllowNull()][string]$Pfad, [Parameter(Mandatory = $true)][string]$NetzLaufwerk)
    if ([string]::IsNullOrEmpty($Pfad)) { return $false }
    $m = [regex]::Match($Pfad, '^(?:\\\\\?\\)?([A-Za-z]):\\')
    if (-not $m.Success) { return $false }
    return (-not [string]::Equals($m.Groups[1].Value, $NetzLaufwerk.Substring(0, 1), [System.StringComparison]::OrdinalIgnoreCase))
}

function ConvertTo-WaechterTestArgument {
    param([AllowNull()][AllowEmptyString()][string]$Wert)
    if ($null -eq $Wert) { $Wert = '' }
    if ($Wert.Length -gt 0 -and $Wert -notmatch '[\s"]') { return $Wert }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append([char]34)
    $backslashes = 0
    foreach ($c in $Wert.ToCharArray()) {
        if ([int]$c -eq 92) { $backslashes++; continue }
        if ([int]$c -eq 34) {
            [void]$sb.Append([char]92, (2 * $backslashes + 1))
            [void]$sb.Append([char]34)
        } else {
            if ($backslashes -gt 0) { [void]$sb.Append([char]92, $backslashes) }
            [void]$sb.Append($c)
        }
        $backslashes = 0
    }
    if ($backslashes -gt 0) { [void]$sb.Append([char]92, (2 * $backslashes)) }
    [void]$sb.Append([char]34)
    return $sb.ToString()
}

function Stop-WaechterTestProzessBaum {
    param([Parameter(Mandatory = $true)][System.Diagnostics.Process]$Prozess)
    try {
        $taskkill = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'taskkill.exe')
        $null = & $taskkill /PID $Prozess.Id /T /F 2>$null
    } catch { }
    try { if (-not $Prozess.HasExited) { $Prozess.Kill() } } catch { }
}

function Invoke-WaechterTestProzess {
    param(
        [Parameter(Mandatory = $true)][string]$Programm,
        [AllowEmptyCollection()][string[]]$Argumente,
        [AllowNull()][string]$Befehlszeile,
        [AllowNull()][hashtable]$Umgebung,
        [int]$ZeitlimitSek = 180
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Programm
    if ($PSBoundParameters.ContainsKey('Befehlszeile')) { $psi.Arguments = [string]$Befehlszeile }
    else {
        $teile = [System.Collections.Generic.List[string]]::new()
        if ($null -ne $Argumente) { foreach ($a in $Argumente) { $teile.Add((ConvertTo-WaechterTestArgument $a)) } }
        $psi.Arguments = ($teile.ToArray() -join ' ')
    }
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardInput = $false
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = New-Object System.Text.UTF8Encoding($false)
    $psi.WorkingDirectory = $script:TestOrdner
    if ($null -ne $Umgebung) {
        foreach ($k in @($Umgebung.Keys)) {
            $v = $Umgebung[$k]
            if ($null -eq $v) { if ($psi.EnvironmentVariables.ContainsKey([string]$k)) { $psi.EnvironmentVariables.Remove([string]$k) } }
            else { $psi.EnvironmentVariables[[string]$k] = [string]$v }
        }
    }
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $p = [System.Diagnostics.Process]::Start($psi)
    try {
        $stdoutAufgabe = $p.StandardOutput.ReadToEndAsync()
        $stderrAufgabe = $p.StandardError.ReadToEndAsync()
        $zuLang = -not $p.WaitForExit([Math]::Max(1, $ZeitlimitSek) * 1000)
        if ($zuLang) { Stop-WaechterTestProzessBaum -Prozess $p; [void]$p.WaitForExit(10000) }
        else { $p.WaitForExit() }
        $stdout = ''; $stderr = ''
        if ($stdoutAufgabe.Wait(10000)) { $stdout = $stdoutAufgabe.Result }
        if ($stderrAufgabe.Wait(10000)) { $stderr = $stderrAufgabe.Result }
        $code = -1
        if ($p.HasExited) { $code = $p.ExitCode }
        return [pscustomobject]@{ ExitCode = $code; Stdout = $stdout; Stderr = $stderr; ZeitUeberschritten = $zuLang; DauerMs = [long]$uhr.ElapsedMilliseconds }
    } finally {
        try { if (-not $p.HasExited) { Stop-WaechterTestProzessBaum -Prozess $p } } catch { }
        $p.Dispose()
    }
}

function Invoke-WaechterEngineProzess {
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$Argumente,
        [AllowNull()][hashtable]$Umgebung,
        [AllowNull()][string]$Skript,
        [int]$ZeitlimitSek = 180
    )
    if ([string]::IsNullOrEmpty($Skript)) { $Skript = [System.IO.Path]::Combine($script:WaechterWurzel, 'Waechter.ps1') }
    $psExe = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell\v1.0\powershell.exe')
    $alle = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $Skript) + @($Argumente)
    $r = Invoke-WaechterTestProzess -Programm $psExe -Argumente $alle -Umgebung $Umgebung -ZeitlimitSek $ZeitlimitSek
    if ($r.ZeitUeberschritten) { throw ('Engine-Prozess nach ' + $ZeitlimitSek + ' s abgebrochen (Prozessbaum beendet): ' + (@($Argumente) -join ' ')) }
    $zeilen = @($r.Stdout -split "`r?`n" | Where-Object { $_.Length -gt 0 })
    $ereignisse = [System.Collections.Generic.List[object]]::new()
    $fremd = [System.Collections.Generic.List[string]]::new()
    foreach ($z in $zeilen) {
        if ($z.StartsWith('@@AF@@', [System.StringComparison]::Ordinal)) { $ereignisse.Add((ConvertFrom-Json $z.Substring(6))) } else { $fremd.Add($z) }
    }
    return [pscustomobject]@{ ExitCode = $r.ExitCode; Zeilen = $zeilen; Ereignisse = $ereignisse.ToArray(); Fremdzeilen = $fremd.ToArray(); Stderr = $r.Stderr; DauerMs = $r.DauerMs }
}

function Assert-WaechterEreignisseGueltig {
    param($Lauf, [string]$Modus)
    Assert-WaechterGleich 0 @($Lauf.Fremdzeilen).Count ('stdout nur Ereignisse, Fremdzeilen: ' + (@($Lauf.Fremdzeilen) -join ' / '))
    $e = @($Lauf.Ereignisse)
    Assert-WaechterWahr ($e.Count -ge 2) 'mindestens start und ende'
    Assert-WaechterGleichExakt 'start' $e[0].typ 'erstes Ereignis'
    Assert-WaechterGleichExakt 'ende' $e[$e.Count - 1].typ 'letztes Ereignis'
    Assert-WaechterGleichExakt $Modus $e[0].modus 'start.modus'
    Assert-WaechterGleichExakt $Modus $e[$e.Count - 1].modus 'ende.modus'
    Assert-WaechterWahr ([string]$e[0].zeit -cmatch '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\z') 'start.zeit ISO'
    foreach ($ev in $e) {
        Assert-WaechterWahr (Test-WaechterTestTextIn $ev.typ @('start', 'modul', 'fortschritt', 'log', 'fund', 'status', 'vorschau', 'aktion', 'quarantaeneEintrag', 'ende')) ('bekannter Typ: ' + $ev.typ)
        if (Test-WaechterTestTextIn $ev.typ @('log')) { Assert-WaechterWahr (Test-WaechterTestTextIn $ev.stufe @('info', 'warnung', 'fehler')) ('log.stufe ' + $ev.stufe) }
        if (Test-WaechterTestTextIn $ev.typ @('fortschritt')) { Assert-WaechterWahr ($null -eq $ev.prozent -or ($ev.prozent -ge 0 -and $ev.prozent -le 100)) 'prozent 0..100' }
        if (Test-WaechterTestTextIn $ev.typ @('modul')) { Assert-WaechterWahr (Test-WaechterTestTextIn $ev.status @('laeuft', 'fertig', 'fehler')) ('modul.status ' + $ev.status) }
    }
}

function Get-WaechterTestEreignisse {
    param([Parameter(Mandatory = $true)]$Lauf, [Parameter(Mandatory = $true)][string]$Typ, [string]$Name)
    $mitName = $PSBoundParameters.ContainsKey('Name')
    foreach ($ev in $Lauf.Ereignisse) {
        if ($null -eq $ev -or -not (Test-WaechterTestTextIn $ev.typ @($Typ))) { continue }
        if ($mitName -and -not (Test-WaechterTestTextIn $ev.name @($Name))) { continue }
        $ev
    }
}

function Write-WaechterTestDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Inhalt)
    [System.IO.File]::WriteAllText($Pfad, $Inhalt, [System.Text.UTF8Encoding]::new($true))
}

function Get-WaechterMarkerZeile {
    param([Parameter(Mandatory = $true)][string]$Marker, [Parameter(Mandatory = $true)][string]$Text)
    return ("[System.IO.File]::AppendAllText('" + $Marker.Replace("'", "''") + "', '" + $Text.Replace("'", "''") + " ')")
}

function Get-WaechterMarkerText {
    param([Parameter(Mandatory = $true)][string]$Marker)
    if ([System.IO.File]::Exists($Marker)) { return [System.IO.File]::ReadAllText($Marker) }
    return ''
}

function Get-WaechterSaubereUmgebung {
    $u = @{}
    foreach ($k in [Environment]::GetEnvironmentVariables().Keys) {
        if ([string]$k -match '^(?i)(COR_|CORECLR_|COMPlus_|DOTNET_STARTUP_HOOKS|DOTNET_ADDITIONAL_DEPS|DOTNET_SHARED_STORE)') { $u[[string]$k] = $null }
    }
    return $u
}

function New-WaechterEngineKopie {
    param([Parameter(Mandatory = $true)][string]$Ordner, [switch]$MitRunner, [switch]$ModulPlatzhalter)
    $quelle = $script:WaechterWurzel
    $ziel = [System.IO.Path]::Combine($Ordner, 'engine')
    foreach ($u in @('lib', 'modules', 'tests')) { [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::Combine($ziel, $u)) }
    [System.IO.File]::Copy([System.IO.Path]::Combine($quelle, 'Waechter.ps1'), [System.IO.Path]::Combine($ziel, 'Waechter.ps1'), $true)
    foreach ($libDatei in [System.IO.Directory]::GetFiles([System.IO.Path]::Combine($quelle, 'lib'))) {
        $libName = [System.IO.Path]::GetFileName($libDatei)
        if ($libName -cnotmatch '^[A-Za-z0-9_-]+\.ps1\z') { continue }
        [System.IO.File]::Copy($libDatei, [System.IO.Path]::Combine($ziel, ('lib\' + $libName)), $true)
    }
    foreach ($m in $script:WaechterModulDateien) {
        $zielModul = [System.IO.Path]::Combine($ziel, ('modules\' + $m + '.ps1'))
        if ($ModulPlatzhalter) { Write-WaechterTestDatei -Pfad $zielModul -Inhalt ('# Platzhalter fuer modules\' + $m + '.ps1 (Testkopie)'); continue }
        $d = [System.IO.Path]::Combine($quelle, ('modules\' + $m + '.ps1'))
        if ([System.IO.File]::Exists($d)) { [System.IO.File]::Copy($d, $zielModul, $true) }
    }
    if ($MitRunner) { [System.IO.File]::Copy([System.IO.Path]::Combine($quelle, 'tests\Invoke-WaechterTests.ps1'), [System.IO.Path]::Combine($ziel, 'tests\Invoke-WaechterTests.ps1'), $true) }
    return $ziel
}

foreach ($testDatei in @([System.IO.Directory]::GetFiles($script:TestOrdner) | Sort-Object)) {
    if ([System.IO.Path]::GetFileName($testDatei) -cnotmatch '^Test-[A-Za-z0-9_-]+\.ps1\z') { continue }
    try { . $testDatei } catch { $script:LadeFehler.Add([pscustomobject]@{ Datei = $testDatei; Fehler = $_.Exception.Message }) }
}

$basisDaten = $script:WaechterDatenOrdner
$ok = 0; $fehl = 0; $uebersprungen = 0
$gesamt = [System.Diagnostics.Stopwatch]::StartNew()
try {
    Clear-WaechterTestRegistryAlt
    Microsoft.PowerShell.Utility\Write-Host ('ONIDEV Shield - Waechter-Tests  (' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture) + ')') -ForegroundColor Cyan
    foreach ($lf in $script:LadeFehler) {
        Microsoft.PowerShell.Utility\Write-Host ('[FEHL] Laden: ' + $lf.Datei + ': ' + $lf.Fehler) -ForegroundColor Red
        $fehl++
    }
    foreach ($t in $script:WaechterTests) {
        if (-not ($t.Gruppe -like $Gruppe -and $t.Name -like $Name)) { continue }
        Set-WaechterAusgabe -Ausgabe Konsole
        Set-WaechterDatenOrdner -Pfad $basisDaten
        [void](Set-WaechterAusschluesse -Pfade $null)
        Set-WaechterTestModus
        $script:WaechterAktuellesModul = 'Engine'
        $script:WaechterLeise = $true
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $fehler = $null; $skipGrund = $null
        $alteEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Stop'
            $null = & $t.Skript
        } catch {
            $fehler = $_.Exception.Message
            if ([string]$fehler -and ([string]$fehler).StartsWith($script:WaechterUebersprungenPraefix, [System.StringComparison]::Ordinal)) {
                $skipGrund = ([string]$fehler).Substring($script:WaechterUebersprungenPraefix.Length); $fehler = $null
            } elseif ($_.InvocationInfo -and $_.InvocationInfo.ScriptName) { $fehler += (' [' + [System.IO.Path]::GetFileName($_.InvocationInfo.ScriptName) + ':' + $_.InvocationInfo.ScriptLineNumber + ']') }
        } finally {
            $ErrorActionPreference = $alteEap
        }
        $uhr.Stop()
        if ($null -ne $skipGrund) {
            $uebersprungen++
            Microsoft.PowerShell.Utility\Write-Host ('[SKIP] {0} / {1}: {2}' -f $t.Gruppe, $t.Name, $skipGrund) -ForegroundColor Yellow
        } elseif ($null -eq $fehler) {
            $ok++
            Microsoft.PowerShell.Utility\Write-Host ('[ OK ] {0} / {1}  ({2} ms)' -f $t.Gruppe, $t.Name, $uhr.ElapsedMilliseconds) -ForegroundColor Green
        } else {
            $fehl++
            Microsoft.PowerShell.Utility\Write-Host ('[FEHL] {0} / {1}  ({2} ms): {3}' -f $t.Gruppe, $t.Name, $uhr.ElapsedMilliseconds, $fehler) -ForegroundColor Red
        }
    }
} finally {
    Set-WaechterAusgabe -Ausgabe Konsole
    Set-WaechterDatenOrdner -Pfad $basisDaten
    Remove-WaechterTestRegistry
}
$farbe = 'Green'; if ($fehl -ne 0) { $farbe = 'Red' }
$skipText = ''; if ($uebersprungen -gt 0) { $skipText = (', ' + $uebersprungen + ' uebersprungen') }
Microsoft.PowerShell.Utility\Write-Host (('Ergebnis: {0} bestanden, {1} fehlgeschlagen, {2:N1} s' -f $ok, $fehl, ($gesamt.ElapsedMilliseconds / 1000.0)) + $skipText) -ForegroundColor $farbe
exit $fehl
