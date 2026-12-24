$script:ProjektMuster               = $null
$script:ProjektMaxFundeJeDatei      = 5
$script:ProjektMaxFundeGesamt       = 500
$script:ProjektMaxDateien           = 400000
$script:ProjektMaxProgrammFunde     = 10
$script:ProjektPolsterBreite        = 150
$script:ProjektTabBreite            = 4
$script:ProjektMaxBereinigungBytes  = 16MB
$script:ProjektMaxVerknuepfungBytes = 1MB
$script:ProjektMaxAusschnitt        = 1000
$script:ProjektMaxBlobZeichen       = 30000
$script:ProjektMaxZeilenJeAktion    = 200
$script:ProjektMaxStellenJeAktion   = 1000
$script:ProjektMaxTiefe            = 64
$script:ProjektMaxGeladen           = 500
$script:ProjektMaxGeladenTiefe      = 3
$script:ProjektMaxAutostartBytes    = 16MB
$script:ProjektMaxNamenHashBytes    = 256MB
$script:ProjektMaxWarnungen         = 5
$script:ProjektMinVariantenFolge    = 16
$script:ProjektMsBuildNs            = 'http://schemas.microsoft.com/developer/msbuild/2003'
$script:ProjektCMakeCache           = $null
$script:ProjektProfilCache          = $null
$script:ProjektJsonLeser            = $null
$script:ProjektLetzteMessung        = $null
$script:ProjektVorlesenAb           = 300
$script:ProjektVorlesenFenster      = 384
$script:ProjektVorlesenThreads      = 0
$script:ProjektVorlesenKopf         = 4096
$script:ProjektVorlesenWarteMs      = 10000
$script:ProjektVorleserText = @'
param($Schlange, $Haupt)
$fehler = 0
$puffer = [byte[]]::new(65536)
$teilen = [System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete
foreach ($x in $Schlange.GetConsumingEnumerable()) {
    if ([int]$x[0] -le $Haupt[0]) { continue }
    try {
        $fs = [System.IO.File]::Open([string]$x[1], [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, $teilen)
        try {
            $rest = [long]$x[2]
            while ($rest -gt 0) {
                $r = $fs.Read($puffer, 0, [int][Math]::Min([long]$puffer.Length, $rest))
                if ($r -le 0) { break }
                $rest -= $r
            }
        } finally { $fs.Dispose() }
    } catch { $fehler++ }
}
return $fehler
'@
$script:ProjektFehlerScheinbarLeer  = 'Neben der Fundstelle steht auf der Zeile Leerraum, der nur leer aussieht (z. B. U+00A0). Die Datei bleibt unveraendert. Pruef die Zeile in einem Editor, der unsichtbare Zeichen anzeigt.'

$script:ProjektBuildOrdner = @('bin', 'obj', 'build', 'out', 'target', 'Debug', 'Release', 'RelWithDebInfo', 'MinSizeRel',
    'CMakeFiles', 'Intermediate', 'Binaries', 'DerivedDataCache', 'Saved', 'Temp', '.gradle', '.cache', '.vs', '.idea',
    '__pycache__')
$script:ProjektVenvOrdner = @('.venv', 'venv')
$script:ProjektGitDaten = @('objects', 'refs', 'logs', 'lfs', 'rr-cache', 'branches', 'svn')
$script:ProjektWdkAusgabe = @('x64', 'Win32', 'x86', 'ARM', 'ARM64', 'Debug', 'Release')
$script:ProjektGitHooks = @('applypatch-msg', 'pre-applypatch', 'post-applypatch', 'pre-commit', 'pre-merge-commit',
    'prepare-commit-msg', 'commit-msg', 'post-commit', 'pre-rebase', 'post-checkout', 'post-merge', 'pre-push',
    'pre-receive', 'update', 'proc-receive', 'post-receive', 'post-update', 'reference-transaction', 'push-to-checkout',
    'pre-auto-gc', 'post-rewrite', 'sendemail-validate', 'fsmonitor-watchman', 'post-index-change',
    'p4-changelist', 'p4-prepare-changelist', 'p4-post-changelist', 'p4-pre-submit')
$script:ProjektPaketSkripte = @('preinstall', 'install', 'postinstall', 'prepare', 'prepublish', 'prestart',
    'preuninstall', 'uninstall', 'postuninstall')
$script:ProjektComposerSkripte = @('pre-install-cmd', 'post-install-cmd', 'pre-update-cmd', 'post-update-cmd',
    'pre-autoload-dump', 'post-autoload-dump', 'post-root-package-install', 'post-create-project-cmd',
    'pre-package-install', 'post-package-install')
$script:ProjektShellProgramme = @('powershell', 'pwsh', 'cmd', 'mshta', 'rundll32', 'wscript', 'cscript', 'regsvr32',
    'conhost', 'bitsadmin', 'certutil', 'msiexec', 'forfiles', 'schtasks', 'wmic', 'bash', 'curl', 'hh', 'explorer')
$script:ProjektNpmOffiziell = [string[]]@('registry.npmjs.org', 'registry.yarnpkg.com')

$script:ProjektEndungen = @{
    '.csproj' = 'MsBuild'; '.vbproj' = 'MsBuild'; '.fsproj' = 'MsBuild'; '.vcxproj' = 'MsBuild'; '.props' = 'MsBuild'
    '.targets' = 'MsBuild'; '.proj' = 'MsBuild'; '.user' = 'MsBuild'
    '.ps1' = 'Skript'; '.psm1' = 'Skript'; '.bat' = 'Skript'; '.cmd' = 'Skript'; '.vbs' = 'Skript'; '.vbe' = 'Skript'
    '.js' = 'Skript'; '.jse' = 'Skript'; '.mjs' = 'Skript'; '.cjs' = 'Skript'; '.wsf' = 'Skript'; '.hta' = 'Skript'
    '.sh' = 'Skript'; '.ahk' = 'Skript'; '.lua' = 'Skript'; '.au3' = 'Skript'
    '.py' = 'Python'; '.pyw' = 'Python'; '.pth' = 'PythonPth'
    '.cs' = 'Quelltext'; '.vb' = 'Quelltext'; '.fs' = 'Quelltext'; '.c' = 'Quelltext'; '.cc' = 'Quelltext'; '.cpp' = 'Quelltext'
    '.cxx' = 'Quelltext'; '.h' = 'Quelltext'; '.hh' = 'Quelltext'; '.hpp' = 'Quelltext'; '.hxx' = 'Quelltext'; '.inl' = 'Quelltext'
    '.ipp' = 'Quelltext'; '.java' = 'Quelltext'; '.kt' = 'Quelltext'; '.kts' = 'Quelltext'; '.go' = 'Quelltext'; '.rs' = 'Quelltext'
    '.ts' = 'Quelltext'; '.tsx' = 'Quelltext'; '.jsx' = 'Quelltext'; '.vue' = 'Quelltext'; '.rb' = 'Quelltext'; '.php' = 'Quelltext'
    '.swift' = 'Quelltext'; '.m' = 'Quelltext'; '.mm' = 'Quelltext'; '.scala' = 'Quelltext'; '.groovy' = 'Quelltext'
    '.dart' = 'Quelltext'; '.pl' = 'Quelltext'; '.luau' = 'Quelltext'; '.psd1' = 'Quelltext'; '.json' = 'Quelltext'
    '.xml' = 'Quelltext'; '.xaml' = 'Quelltext'; '.config' = 'Quelltext'; '.yml' = 'Quelltext'; '.yaml' = 'Quelltext'
    '.toml' = 'Quelltext'; '.ini' = 'Quelltext'; '.cfg' = 'Quelltext'
    '.map' = 'NurUnsichtbar'; '.resx' = 'NurUnsichtbar'; '.svg' = 'NurUnsichtbar'; '.ipynb' = 'NurUnsichtbar'; '.lock' = 'NurUnsichtbar'
    '.cmake' = 'CMake'; '.mk' = 'Make'; '.gradle' = 'Gradle'
    '.uproject' = 'Unreal'; '.uplugin' = 'Unreal'; '.code-workspace' = 'VsCodeWorkspace'
    '.gitattributes' = 'GitAttribute'; '.gitmodules' = 'GitModule'
    '.png' = 'Getarnt'; '.ico' = 'Getarnt'; '.jpg' = 'Getarnt'; '.jpeg' = 'Getarnt'; '.gif' = 'Getarnt'; '.bmp' = 'Getarnt'
    '.txt' = 'Getarnt'; '.dat' = 'Getarnt'; '.bin' = 'Getarnt'; '.pdf' = 'Getarnt'; '.mp3' = 'Getarnt'; '.wav' = 'Getarnt'
    '.exe' = 'Programm'; '.dll' = 'Programm'; '.scr' = 'Programm'; '.com' = 'Programm'; '.sys' = 'Programm'
    '.lnk' = 'Verknuepfung'; '.url' = 'Verknuepfung'; '.website' = 'Verknuepfung'; '.scf' = 'Verknuepfung'
    '.library-ms' = 'Verknuepfung'; '.searchconnector-ms' = 'Verknuepfung'
    '.html' = 'Html'; '.htm' = 'Html'; '.xhtml' = 'Html'
}
$script:ProjektSonderNamen = @{
    'package.json' = 'PaketJson'; 'composer.json' = 'Composer'; 'pyproject.toml' = 'PyProject'; 'build.rs' = 'BuildRs'
    'cmakelists.txt' = 'CMake'; 'makefile' = 'Make'; 'gnumakefile' = 'Make'
    'build.gradle' = 'Gradle'; 'build.gradle.kts' = 'Gradle'; 'settings.gradle' = 'Gradle'; 'settings.gradle.kts' = 'Gradle'
    'setup.py' = 'PythonAuto'; '__init__.py' = 'PythonAuto'; 'conftest.py' = 'PythonAuto'; 'sitecustomize.py' = 'PythonAuto'
    'usercustomize.py' = 'PythonAuto'
    'package-lock.json' = 'NurUnsichtbar'; 'npm-shrinkwrap.json' = 'NurUnsichtbar'; 'yarn.lock' = 'NurUnsichtbar'
    'pnpm-lock.yaml' = 'NurUnsichtbar'; 'composer.lock' = 'NurUnsichtbar'; 'poetry.lock' = 'NurUnsichtbar'
    'cargo.lock' = 'NurUnsichtbar'; 'packages.lock.json' = 'NurUnsichtbar'
    'tasks.json' = 'VsCodeKandidat'; 'settings.json' = 'VsCodeKandidat'; 'launch.json' = 'VsCodeKandidat'
    'config' = 'GitKandidat'; 'binding.gyp' = 'BindingGyp'
    'launchsettings.json' = 'VsStart'; 'pom.xml' = 'Maven'; 'nuget.config' = 'NuGetKonfig'; '.npmrc' = 'NpmKonfig'
    '.yarnrc' = 'YarnKonfig'; '.yarnrc.yml' = 'YarnKonfig'
}
$script:ProjektPhasen = @(
    @{ Name = 'C8 Git';                 Arten = @('GitKonfig', 'GitHook', 'GitAttribute', 'GitModule', 'HuskyHook') }
    @{ Name = 'C1 MSBuild';             Arten = @('MsBuild') }
    @{ Name = 'C2 VS Code';             Arten = @('VsCode', 'VsCodeWorkspace', 'VsStart') }
    @{ Name = 'C3 Paket-Skripte';       Arten = @('PaketJson', 'Composer', 'PyProject', 'NodeModulPaket', 'BindingGyp', 'NuGetKonfig', 'NpmKonfig', 'YarnKonfig') }
    @{ Name = 'C9 Build-Skripte';       Arten = @('CMake', 'Make', 'Gradle', 'BuildRs', 'Unreal', 'Maven') }
    @{ Name = 'C4 Python (Autostart)';  Arten = @('PythonAuto', 'PythonPth', 'Requirements') }
    @{ Name = 'C6 Skriptdateien';       Arten = @('Skript') }
    @{ Name = 'C11 Verknuepfungen';     Arten = @('Verknuepfung') }
    @{ Name = 'C4 Python';              Arten = @('Python') }
    @{ Name = 'C5/C7/C9 Quelltexte';    Arten = @('Quelltext', 'NurUnsichtbar', 'Html') }
    @{ Name = 'C10 Getarnte Programme'; Arten = @('Getarnt') }
    @{ Name = 'C10 Programmdateien';    Arten = @('Programm') }
)
$script:ProjektForschungHinweis = 'Hinweis: Der Ordner sieht nach Sicherheitsforschung aus (z. B. Malware-Proben oder Erkennungsregeln). Der Fund wurde deshalb hoechstens als Mittel eingestuft.'
$script:ProjektGeaendertText = 'Datei wurde seit dem Scan geaendert - bitte neu scannen.'

function Get-ProjektTextInhalt {
    param([Parameter(Mandatory = $true)][string]$Pfad, [long]$MaxBytes = 0)
    $erg = @{ Text = $null; Bytes = $null; Laenge = 0; Kodierung = $null; IstBinaer = $false; ZuGross = $false; Fehler = $null }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    try {
        $bytes = $null; $gelesen = 0
        $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        try {
            $laenge = $fs.Length
            if ($MaxBytes -gt 0 -and $laenge -gt $MaxBytes) { $erg.ZuGross = $true; return $erg }
            $bytes = [byte[]]::new([int]$laenge)
            while ($gelesen -lt $laenge) { $r = $fs.Read($bytes, $gelesen, [int]($laenge - $gelesen)); if ($r -le 0) { break }; $gelesen += $r }
        } finally { $fs.Dispose() }
        if ($gelesen -ne $bytes.Length) { $kurz = [byte[]]::new($gelesen); [Array]::Copy($bytes, $kurz, $gelesen); $bytes = $kurz }
        $erg.Bytes = $bytes; $erg.Laenge = $gelesen
        if ($gelesen -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
            $erg.Kodierung = 'UTF8BOM'; $erg.Text = $Mu.Utf8.GetString($bytes, 3, $gelesen - 3)
        } elseif ($gelesen -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
            $erg.Kodierung = 'UTF16LE'; $erg.Text = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $gelesen - 2)
        } elseif ($gelesen -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
            $erg.Kodierung = 'UTF16BE'; $erg.Text = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $gelesen - 2)
        } else {
            $probe = [Math]::Min($gelesen, 8000)
            if ($probe -gt 0 -and [Array]::IndexOf($bytes, [byte]0, 0, $probe) -ge 0) { $erg.IstBinaer = $true; return $erg }
            try { $erg.Text = $Mu.Utf8Streng.GetString($bytes, 0, $gelesen); $erg.Kodierung = 'UTF8' }
            catch { $erg.Text = $Mu.Ansi.GetString($bytes, 0, $gelesen); $erg.Kodierung = 'ANSI' }
        }
    } catch { $erg.Fehler = $_.Exception.Message }
    return $erg
}

function Get-ProjektBytesHash {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes, [int]$Laenge = -1)
    if ($Laenge -lt 0) { $Laenge = $Bytes.Length }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $h = $sha.ComputeHash($Bytes, 0, $Laenge) } finally { $sha.Dispose() }
    return ([System.BitConverter]::ToString($h).Replace('-', '').ToLowerInvariant())
}

function Get-ProjektInhaltHash {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    if ($null -ne $D.Hash) { return $D.Hash }
    if ($null -ne $D.Bytes) { $D.Hash = Get-ProjektBytesHash -Bytes $D.Bytes -Laenge $D.Laenge }
    else { $D.Hash = Get-WaechterDateiHash -Pfad $D.Pfad }
    return $D.Hash
}

function Get-ProjektZeilenStarts {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    if ($null -ne $D.Starts) { return ,$D.Starts }
    $t = [string]$D.Text
    $liste = [System.Collections.Generic.List[int]]::new()
    $liste.Add(0)
    $zeichen = [char[]]@([char]13, [char]10)
    $i = $t.IndexOfAny($zeichen)
    while ($i -ge 0) {
        if ($t[$i] -eq [char]13 -and ($i + 1) -lt $t.Length -and $t[$i + 1] -eq [char]10) { $i++ }
        $liste.Add($i + 1)
        if (($i + 1) -ge $t.Length) { break }
        $i = $t.IndexOfAny($zeichen, $i + 1)
    }
    $D.Starts = $liste
    return ,$liste
}

function Get-ProjektZeileAusIndex {
    param([Parameter(Mandatory = $true)][hashtable]$D, [int]$Index)
    $s = Get-ProjektZeilenStarts -D $D
    $i = $s.BinarySearch($Index)
    if ($i -lt 0) { $i = (-bnot $i) - 1 }
    return ($i + 1)
}

function Get-ProjektZeilenBereich {
    param([Parameter(Mandatory = $true)][hashtable]$D, [int]$Zeile)
    $s = Get-ProjektZeilenStarts -D $D
    if ($Zeile -lt 1 -or $Zeile -gt $s.Count) { return $null }
    $a = $s[$Zeile - 1]
    $e = $D.Text.Length
    if ($Zeile -lt $s.Count) { $e = $s[$Zeile] }
    while ($e -gt $a -and ($D.Text[$e - 1] -eq [char]10 -or $D.Text[$e - 1] -eq [char]13)) { $e-- }
    return @($a, $e)
}

function Get-ProjektZeilenText {
    param([Parameter(Mandatory = $true)][hashtable]$D, [int]$Zeile)
    $b = Get-ProjektZeilenBereich -D $D -Zeile $Zeile
    if ($null -eq $b) { return '' }
    return $D.Text.Substring($b[0], $b[1] - $b[0])
}

function Get-ProjektAusschnitt {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '' }
    if ($Text.Length -gt $script:ProjektMaxAusschnitt) { return $Text.Substring(0, $script:ProjektMaxAusschnitt) }
    return $Text
}

function Get-ProjektSichtbar {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $Text }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    return $Mu.LeerraumLang.Replace($Text, $Mu.LeerraumAnzeige)
}

function Get-ProjektLeerraumBreite {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    $tabs = $Text.Length - $Text.Replace("`t", '').Length
    return (($Text.Length - $tabs) + $tabs * $script:ProjektTabBreite)
}

function Get-ProjektDaten {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Zusatz)
    $daten = @{ Quelle = 'Projektdatei' }
    try {
        $fi = $D.Info
        if ($null -ne $fi) {
            $daten.Groesse = [long]$fi.Length
            $daten.Aenderungszeit = Get-WaechterZeitText $fi.LastWriteTime
            $daten.Erstellzeit = Get-WaechterZeitText $fi.CreationTime
        }
    } catch {
        $daten.MetadatenFehler = [string]$_.Exception.Message
    }
    $h = Get-ProjektInhaltHash -D $D
    if ($h) { $daten.DateiHash = $h }
    if ($null -ne $Zusatz) { foreach ($k in $Zusatz.Keys) { $daten[$k] = $Zusatz[$k] } }
    return $daten
}

function Get-ProjektStufe {
    param([int]$Punkte, [int]$Zuschlag = 0, [string]$Maximum = 'Kritisch')
    if ($Punkte -lt 25) { return $null }
    $s = Get-WaechterSchwereAusPunkten $Punkte
    return (Step-WaechterSchwere -Schwere $s -Stufen $Zuschlag -Minimum 'Mittel' -Maximum $Maximum)
}

function Get-ProjektRoh {
    param(
        [Parameter(Mandatory = $true)][hashtable]$D,
        [Parameter(Mandatory = $true)][string]$Kategorie,
        [Parameter(Mandatory = $true)][string]$Schwere,
        [Parameter(Mandatory = $true)][string]$Titel,
        [Parameter(Mandatory = $true)][string]$Beschreibung,
        [AllowNull()][AllowEmptyString()][string]$Wert,
        [AllowNull()][AllowEmptyString()][string]$Empfehlung,
        [AllowNull()][hashtable]$Aktion,
        [AllowNull()][AllowEmptyString()][string]$Name,
        [int]$Zeile = 0,
        [AllowNull()][hashtable]$Bewertung,
        [AllowNull()][hashtable]$Daten,
        [int[]]$Abdecken
    )
    $ind = $null; $punkte = 0
    if ($null -ne $Bewertung) { $ind = [string[]]$Bewertung.Indikatoren; $punkte = [int]$Bewertung.Punkte }
    $z = $null; if ($Zeile -gt 0) { $z = $Zeile }
    $D.Roh.Add(@{
        Kategorie = $Kategorie; Schwere = $Schwere; Titel = $Titel; Beschreibung = $Beschreibung; Wert = $Wert
        Empfehlung = $Empfehlung; Aktion = $Aktion; Name = $Name; Zeile = $z; Indikatoren = $ind; Punkte = $punkte
        Daten = $Daten; Rang = (Get-WaechterSchwereRang $Schwere)
    })
    if ($null -ne $Abdecken) { foreach ($a in $Abdecken) { [void]$D.Abgedeckt.Add($a) } }
    elseif ($Zeile -gt 0) { [void]$D.Abgedeckt.Add($Zeile) }
}

function Get-ProjektAktionZeilen {
    param(
        [Parameter(Mandatory = $true)][hashtable]$D,
        [int[]]$Zeilen,
        [ValidateSet('ZeilenEntfernen', 'AnhangEntfernen', 'ZeichenEntfernen')][string]$Modus = 'ZeilenEntfernen',
        [int]$Spalte = 0,
        [string[]]$Zeichen,
        [AllowNull()][hashtable]$Zusatz
    )
    if ($null -eq $Zeilen -or $Zeilen.Count -eq 0) { return $null }
    if ($null -ne $Zusatz -and $Zusatz.ContainsKey('Stellen') -and @($Zusatz['Stellen']).Count -gt $script:ProjektMaxStellenJeAktion) { return $null }
    $menge = [System.Collections.Generic.SortedSet[int]]::new()
    foreach ($z in $Zeilen) { if ($z -gt 0) { [void]$menge.Add($z) } }
    if ($menge.Count -eq 0 -or $menge.Count -gt $script:ProjektMaxZeilenJeAktion) { return $null }
    $liste = [System.Collections.Generic.List[int]]::new()
    foreach ($z in $menge) { $liste.Add($z) }
    $hash = Get-ProjektInhaltHash -D $D
    if (-not $hash) { return $null }
    $erste = $liste[0]
    $det = @{ DateiHash = $hash; Zeile = $erste; Ausschnitt = (Get-ProjektAusschnitt (Get-ProjektZeilenText -D $D -Zeile $erste)); Zeilen = [int[]]$liste.ToArray(); Modus = $Modus }
    if ([string]::Equals($Modus, 'AnhangEntfernen', [System.StringComparison]::OrdinalIgnoreCase)) { $det.Spalte = $Spalte }
    if ($null -ne $Zeichen -and $Zeichen.Count -gt 0) { $det.Zeichen = [string[]]$Zeichen }
    if ($null -ne $Zusatz) { foreach ($k in $Zusatz.Keys) { $det[[string]$k] = $Zusatz[$k] } }
    return (New-WaechterAktion -Typ DateiBereinigen -Pfad $D.Pfad -Methode Zeilen -Details $det)
}

function Get-ProjektAktionDatei {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    return (New-WaechterAktion -Typ Datei -Pfad $D.Pfad)
}

function Get-ProjektTreffer {
    param([string]$Name, [int]$Gewicht, [string]$Beschreibung, [AllowNull()][string]$Ausschnitt)
    $a = $null
    if (-not [string]::IsNullOrEmpty($Ausschnitt)) { $a = Get-WaechterKurztext $Ausschnitt 80 }
    return [pscustomobject]@{ Name = $Name; Gewicht = $Gewicht; Beschreibung = $Beschreibung; Ausschnitt = $a }
}

function Get-ProjektGruppe {
    param([AllowNull()][string]$Endung)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    if ([string]::IsNullOrEmpty($Endung)) { return 'Allgemein' }
    $g = $null
    if (-not $Mu.Gruppen.TryGetValue($Endung, [ref]$g) -or $null -eq $g) { return 'Allgemein' }
    return $g
}

function Get-ProjektNormText {
    param([AllowNull()][AllowEmptyString()][string]$Text, [string]$Gruppe)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = $Text
    if ($t.IndexOfAny($Mu.UnsichtbarZeichen) -ge 0) { $t = $Mu.Unsichtbar.Replace($t, '') }
    if ($t.Length -ge 200) { $t = $Mu.Base64Kurz.Replace($t, '$1') }
    if ([string]::Equals($Gruppe, 'PowerShell', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Gruppe, 'Befehl', [System.StringComparison]::OrdinalIgnoreCase)) { if ($t.IndexOf([char]'`') -ge 0) { $t = $Mu.PsTick.Replace($t, '') } }
    if ([string]::Equals($Gruppe, 'Batch', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Gruppe, 'Befehl', [System.StringComparison]::OrdinalIgnoreCase)) { if ($t.IndexOf([char]'^') -ge 0) { $t = $Mu.BatchCaret.Replace($t, '') } }
    if ($t.IndexOf([char]'+') -ge 0 -or $t.IndexOf([char]'&') -ge 0) { $t = $Mu.Verkettung.Replace($t, '') }
    return $t
}

function ConvertFrom-ProjektBatchZahl {
    param([AllowNull()][AllowEmptyString()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return [long]0 }
    $n = $Text.Length
    $i = 0
    while ($i -lt $n) { $c = [int]$Text[$i]; if ($c -eq 32 -or ($c -ge 9 -and $c -le 13)) { $i++ } else { break } }
    $negativ = $false
    if ($i -lt $n) { $c = [int]$Text[$i]; if ($c -eq 45) { $negativ = $true; $i++ } elseif ($c -eq 43) { $i++ } }
    $basis = 10
    if ($i -lt $n -and [int]$Text[$i] -eq 48) {
        $basis = 8
        if (($i + 1) -lt $n -and ([int]$Text[$i + 1] -eq 120 -or [int]$Text[$i + 1] -eq 88)) {
            if (($i + 2) -ge $n) { return $null }
            $c = [int]$Text[$i + 2]
            if (-not (($c -ge 48 -and $c -le 57) -or ($c -ge 97 -and $c -le 102) -or ($c -ge 65 -and $c -le 70))) { return $null }
            $basis = 16
            $i += 2
        }
    }
    $start = $i
    $wert = [long]0
    while ($i -lt $n) {
        $c = [int]$Text[$i]
        $ziffer = -1
        if ($c -ge 48 -and $c -le 57) { $ziffer = $c - 48 }
        elseif ($c -ge 97 -and $c -le 102) { $ziffer = $c - 87 }
        elseif ($c -ge 65 -and $c -le 70) { $ziffer = $c - 55 }
        if ($ziffer -lt 0 -or $ziffer -ge $basis) { break }
        if ($wert -le 4294967296) { $wert = $wert * $basis + $ziffer }
        $i++
    }
    if ($i -eq $start -or $i -lt $n) { return $null }
    if ($negativ) { $wert = -$wert; if ($wert -lt -2147483648) { $wert = [long]-2147483648 } }
    elseif ($wert -gt 2147483647) { $wert = [long]2147483647 }
    return $wert
}

function Get-ProjektBatchTeilWert {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Wert, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Beginn,
        [AllowNull()][object]$Laenge)
    $n = [long]$Wert.Length
    $s = ConvertFrom-ProjektBatchZahl -Text $Beginn
    if ($null -eq $s) { return $null }
    if ($s -lt 0) { $s = $n + $s; if ($s -lt 0) { $s = [long]0 } }
    if ($s -gt $n) { $s = $n }
    $e = $n
    if ($null -ne $Laenge) {
        $l = ConvertFrom-ProjektBatchZahl -Text ([string]$Laenge)
        if ($null -eq $l) { return $null }
        if ($l -lt 0) { $e = $n + $l } elseif (($s + $l) -lt $n) { $e = $s + $l }
    }
    if ($e -le $s) { return '' }
    return $Wert.Substring([int]$s, [int]($e - $s))
}

function Get-ProjektBatchErsetzt {
    param([AllowEmptyString()][string]$Wert, [AllowEmptyString()][string]$Angabe)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $gl = $Angabe.IndexOf([char]'=')
    if ($gl -lt 0) { return $null }
    $stern = $Angabe.StartsWith('*', [System.StringComparison]::Ordinal)
    $ab = 0; if ($stern) { $ab = 1 }
    if ($gl -le $ab) { return $null }
    if ($Wert.IndexOf([char]'%') -ge 0 -or $Wert.IndexOf([char]'!') -ge 0) { return $null }
    $alt = $Angabe.Substring($ab, $gl - $ab)
    $neu = $Angabe.Substring($gl + 1)
    $i = $Wert.IndexOf($alt, $oic)
    if ($stern) {
        if ($i -lt 0) { return $Wert }
        return ($neu + $Wert.Substring($i + $alt.Length))
    }
    $sb = [System.Text.StringBuilder]::new()
    $pos = 0
    while ($i -ge 0) {
        [void]$sb.Append($Wert, $pos, $i - $pos)
        [void]$sb.Append($neu)
        $pos = $i + $alt.Length
        $i = $Wert.IndexOf($alt, $pos, $oic)
    }
    [void]$sb.Append($Wert, $pos, $Wert.Length - $pos)
    return $sb.ToString()
}

function Get-ProjektBatchBefehle {
    param([AllowEmptyString()][string]$Zeile)
    $liste = [System.Collections.Generic.List[string]]::new()
    $start = 0
    $inQ = $false
    for ($i = 0; $i -lt $Zeile.Length; $i++) {
        $c = $Zeile[$i]
        if ($c -eq [char]'"') { $inQ = -not $inQ; continue }
        if ($inQ) { continue }
        if ($c -eq [char]'^') { $i++; continue }
        if ($c -eq [char]'&' -or $c -eq [char]'|') { $liste.Add($Zeile.Substring($start, $i - $start)); $start = $i + 1 }
    }
    if ($start -le $Zeile.Length) { $liste.Add($Zeile.Substring($start)) }
    return ,$liste
}

function Get-ProjektBatchZuweisungen {
    param([AllowEmptyString()][string]$Zeile)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($befehl in (Get-ProjektBatchBefehle -Zeile $Zeile)) {
        if ($befehl.IndexOf('set', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
        $m = $Mu.BatchSet.Match($befehl)
        if (-not $m.Success -or $m.Groups['n'].Value.Length -eq 0) { continue }
        $liste.Add(@{ Name = $m.Groups['n'].Value; Wert = $m.Groups['v'].Value })
    }
    return ,$liste
}

function Get-ProjektBatchWert {
    param([string]$Name, [hashtable]$Zustand)
    $w = $null
    if ($Zustand.Werte.TryGetValue($Name, [ref]$w)) { return $w }
    if ($Zustand.Global.TryGetValue($Name, [ref]$w)) { return $w }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    if ($Mu.BatchStandard.TryGetValue($Name, [ref]$w)) { return $w }
    return $null
}

function Get-ProjektBatchAusdruck {
    param([AllowEmptyString()][string]$Zeile, [System.Text.RegularExpressions.Regex]$Rx, [hashtable]$Zustand)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $sb = [System.Text.StringBuilder]::new()
    $pos = 0; $teile = 0; $aufg = 0; $belastet = $false
    foreach ($m in $Rx.Matches($Zeile)) {
        [void]$sb.Append($Zeile, $pos, $m.Index - $pos)
        $pos = $m.Index + $m.Length
        $ng = $m.Groups['n']
        if (-not $ng.Success) { [void]$sb.Append($m.Value); continue }
        $name = $ng.Value
        if ($m.Groups['a'].Success) {
            $tw = $null
            if (-not $Mu.BatchDynamisch.Contains($name)) {
                $lg = $null; if ($m.Groups['b'].Success) { $lg = $m.Groups['b'].Value }
                $wert = Get-ProjektBatchWert -Name $name -Zustand $Zustand
                $probe = $wert; if ($null -eq $probe) { $probe = '' }
                $tw = Get-ProjektBatchTeilWert -Wert $probe -Beginn $m.Groups['a'].Value -Laenge $lg
                if ($null -ne $tw) { $teile++ }
                if ($null -eq $wert) { $tw = $null }
            }
            if ($null -eq $tw) { [void]$sb.Append($m.Value); continue }
            [void]$sb.Append($tw)
            $aufg++
            if ($Zustand.Belastet.Contains($name)) { $belastet = $true }
        } elseif ($m.Groups['s'].Success) {
            $wert = Get-ProjektBatchWert -Name $name -Zustand $Zustand
            $neu = $null
            if ($null -ne $wert) { $neu = Get-ProjektBatchErsetzt -Wert $wert -Angabe $m.Groups['s'].Value }
            if ($null -eq $neu) { [void]$sb.Append($m.Value); continue }
            [void]$sb.Append($neu)
            if (-not [string]::Equals($neu, $wert, [System.StringComparison]::Ordinal)) { $aufg++ }
            if ($Zustand.Belastet.Contains($name)) { $belastet = $true }
        } else {
            $wert = Get-ProjektBatchWert -Name $name -Zustand $Zustand
            if ($null -eq $wert) { [void]$sb.Append($m.Value); continue }
            [void]$sb.Append($wert)
            if ($Zustand.Belastet.Contains($name)) { $belastet = $true }
        }
    }
    [void]$sb.Append($Zeile, $pos, $Zeile.Length - $pos)
    return @{ Text = $sb.ToString(); Teile = $teile; Aufgeloest = $aufg; Belastet = $belastet }
}

function Get-ProjektBatchAufloesung {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $vergleich = [System.StringComparer]::OrdinalIgnoreCase
    $zeilen = $Mu.Zeilenumbruch.Split($Text)
    $verzoegert = ($Text.IndexOf('enabledelayedexpansion', $oic) -ge 0)
    $zustand = @{
        Werte = [System.Collections.Generic.Dictionary[string,string]]::new($vergleich)
        Global = [System.Collections.Generic.Dictionary[string,string]]::new($vergleich)
        Belastet = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    }
    $mehrdeutig = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    foreach ($z in $zeilen) {
        if ($z.IndexOf('set', $oic) -lt 0) { continue }
        foreach ($zw in (Get-ProjektBatchZuweisungen -Zeile $z)) {
            $w = [string]$zw.Wert
            if ($w.IndexOf([char]'%') -ge 0 -or $w.IndexOf([char]'!') -ge 0) { [void]$mehrdeutig.Add($zw.Name); continue }
            $alt = $null
            if ($zustand.Global.TryGetValue($zw.Name, [ref]$alt)) { if (-not [string]::Equals($alt, $w, [System.StringComparison]::Ordinal)) { [void]$mehrdeutig.Add($zw.Name) } }
            else { $zustand.Global[$zw.Name] = $w }
        }
    }
    foreach ($n in $mehrdeutig) { [void]$zustand.Global.Remove($n) }
    $geaendert = [System.Collections.Generic.Dictionary[int,string]]::new()
    $maxTeile = 0
    $maxText = $null
    for ($i = 0; $i -lt $zeilen.Length; $i++) {
        $z = $zeilen[$i]
        $erweitert = $z
        $teile = 0
        $umschreiben = $false
        if ($z.IndexOf([char]'%') -ge 0) {
            $r = Get-ProjektBatchAusdruck -Zeile $z -Rx $Mu.BatchProzent -Zustand $zustand
            $teile += [int]$r.Teile
            if ([int]$r.Aufgeloest -gt 0 -or $r.Belastet) { $umschreiben = $true }
            $erweitert = [string]$r.Text
        }
        if ($verzoegert -and $erweitert.IndexOf([char]'!') -ge 0) {
            $r = Get-ProjektBatchAusdruck -Zeile $erweitert -Rx $Mu.BatchAusruf -Zustand $zustand
            $teile += [int]$r.Teile
            if ([int]$r.Aufgeloest -gt 0 -or $r.Belastet) { $umschreiben = $true }
            $erweitert = [string]$r.Text
        }
        if ($teile -gt $maxTeile) { $maxTeile = $teile; $maxText = $z }
        if ($erweitert.IndexOf('set', $oic) -ge 0) {
            foreach ($zw in (Get-ProjektBatchZuweisungen -Zeile $erweitert)) {
                $zustand.Werte[$zw.Name] = [string]$zw.Wert
                if ($umschreiben) { [void]$zustand.Belastet.Add($zw.Name) } else { [void]$zustand.Belastet.Remove($zw.Name) }
            }
        }
        if ($umschreiben -and -not [string]::Equals($erweitert, $z, [System.StringComparison]::Ordinal)) { $geaendert[$i + 1] = $erweitert; $zeilen[$i] = $erweitert }
    }
    $neu = $Text
    if ($geaendert.Count -gt 0) { $neu = [string]::Join("`n", $zeilen) }
    return @{ Text = $neu; Zeilen = $geaendert; MaxTeile = $maxTeile; MaxZeilenText = $maxText }
}

function Find-ProjektEigeneMerkmale {
    param(
        [string]$Text, [string]$Norm, [string]$Gruppe,
        [System.Collections.Generic.List[object]]$Treffer,
        [System.Collections.Generic.HashSet[string]]$Namen,
        [AllowNull()][hashtable]$Batch
    )
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $ci = [System.StringComparison]::OrdinalIgnoreCase
    $ord = [System.StringComparison]::Ordinal
    $befehl = ([string]::Equals($Gruppe, 'Befehl', [System.StringComparison]::OrdinalIgnoreCase))
    if ([string]::Equals($Gruppe, 'PowerShell', [System.StringComparison]::OrdinalIgnoreCase) -or $befehl) {
        if ($Norm.IndexOf('$', $ord) -ge 0) {
            $m = $Mu.PsUmgebungIex.Match($Norm)
            if ($m.Success -and $Namen.Add('ps-umgebungs-iex')) { $Treffer.Add((Get-ProjektTreffer 'ps-umgebungs-iex' 30 'setzt Invoke-Expression aus Teilen von Systemvariablen zusammen (Verschleierung)' $m.Value)) }
        }
        if ($Norm.IndexOf('-f', $ci) -ge 0) {
            $m = $Mu.PsFormat.Match($Norm)
            if ($m.Success -and $Namen.Add('ps-format-verschleiert')) { $Treffer.Add((Get-ProjektTreffer 'ps-format-verschleiert' 15 'setzt Text aus vertauschten Teilstuecken zusammen (Format-Operator -f)' $m.Value)) }
        }
        if ($Text.IndexOf('`', $ord) -ge 0) {
            $anz = $Mu.PsTickWort.Matches($Text).Count
            if ($anz -ge 3 -and $Namen.Add('zeichen-verschleiert')) { $Treffer.Add((Get-ProjektTreffer 'zeichen-verschleiert' 15 'Befehlsnamen sind durch eingestreute Sonderzeichen verschleiert' $null)) }
        }
    }
    if ([string]::Equals($Gruppe, 'Batch', [System.StringComparison]::OrdinalIgnoreCase) -or $befehl) {
        if ($Text.IndexOf('^', $ord) -ge 0) {
            $anz = $Mu.BatchCaretWort.Matches($Text).Count
            if ($anz -ge 3 -and $Namen.Add('zeichen-verschleiert')) { $Treffer.Add((Get-ProjektTreffer 'zeichen-verschleiert' 15 'Befehlsnamen sind durch eingestreute Sonderzeichen verschleiert' $null)) }
        }
        if ($Text.IndexOf(':~', $ord) -ge 0 -and -not $Namen.Contains('cmd-teilstring')) {
            $anz = $Mu.BatchTeil.Matches($Text).Count
            if ($anz -ge 5 -and $Namen.Add('cmd-teilstuecke')) { $Treffer.Add((Get-ProjektTreffer 'cmd-teilstuecke' 20 'setzt Befehle aus Teilstuecken von Variablen zusammen (%var:~x,y%)' $null)) }
        }
        if ($null -ne $Batch -and [int]$Batch.MaxTeile -ge 8 -and $Namen.Add('cmd-teilstuecke-zeile')) {
            $Treffer.Add((Get-ProjektTreffer 'cmd-teilstuecke-zeile' 25 'setzt in einer Zeile einen Befehl aus vielen Teilstuecken von Variablen zusammen' ([string]$Batch.MaxZeilenText)))
        }
    }
    if ([string]::Equals($Gruppe, 'JavaScript', [System.StringComparison]::OrdinalIgnoreCase) -or $befehl -or [string]::Equals($Gruppe, 'Allgemein', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Gruppe, 'Python', [System.StringComparison]::OrdinalIgnoreCase)) {
        if ($Norm.IndexOf('eval', $ci) -ge 0) {
            $m = $Mu.JsEvalDekodiert.Match($Norm)
            if ($m.Success -and $Namen.Add('eval-dekodiert')) { $Treffer.Add((Get-ProjektTreffer 'eval-dekodiert' 35 'fuehrt dekodierten Text als Code aus (eval)' $m.Value)) }
        }
        if ($Norm.IndexOf('Function', $ord) -ge 0) {
            $m = $Mu.JsFunctionKonstruktor.Match($Norm)
            if ($m.Success -and $Namen.Add('function-konstruktor')) { $Treffer.Add((Get-ProjektTreffer 'function-konstruktor' 30 'erzeugt Code aus dekodiertem Text (new Function)' $m.Value)) }
        }
        if ($Norm.IndexOf('\x', $ord) -ge 0) {
            $m = $Mu.HexKette.Match($Norm)
            if ($m.Success -and $Namen.Add('hex-zeichenkette')) { $Treffer.Add((Get-ProjektTreffer 'hex-zeichenkette' 20 'lange Zeichenkette aus Hex-Codes (\x..)' $m.Value)) }
        }
        if ($Norm.IndexOf('fromcharcode', $ci) -ge 0) {
            $m = $Mu.FromCharCodeKette.Match($Norm)
            if ($m.Success -and $Namen.Add('zeichencode-kette')) { $Treffer.Add((Get-ProjektTreffer 'zeichencode-kette' 20 'setzt Text aus vielen Zeichencodes zusammen (fromCharCode)' $m.Value)) }
        }
        if ($Norm.IndexOf('_0x', $ord) -ge 0) {
            $anz = $Mu.JsObfuscator.Matches($Norm).Count
            if ($anz -ge 30 -and $Namen.Add('js-verschleiert')) { $Treffer.Add((Get-ProjektTreffer 'js-verschleiert' 20 'typische Verschleierung durch einen JavaScript-Obfuscator (_0x...)' $null)) }
        }
        $m = $Mu.JsKind.Match($Norm)
        if ($m.Success -and $Namen.Add('kindprozess')) { $Treffer.Add((Get-ProjektTreffer 'kindprozess' 10 'startet andere Programme (child_process/WScript.Shell)' $m.Value)) }
        if ($Norm.IndexOf('node', $ci) -ge 0) {
            foreach ($m in $Mu.NodeE.Matches($Norm)) {
                if ($Mu.NodeHarmlos.IsMatch($m.Groups['c'].Value)) { continue }
                if ($Namen.Add('node-e')) { $Treffer.Add((Get-ProjektTreffer 'node-e' 25 'fuehrt mit "node -e" Programmcode direkt aus der Befehlszeile aus' $m.Value)) }
                break
            }
        }
    }
    if ([string]::Equals($Gruppe, 'CSharp', [System.StringComparison]::OrdinalIgnoreCase)) {
        $m = $Mu.CsProzess.Match($Norm)
        if ($m.Success -and $Namen.Add('cs-prozess')) { $Treffer.Add((Get-ProjektTreffer 'cs-prozess' 15 'startet andere Programme (Process.Start)' $m.Value)) }
        $m = $Mu.CsInternet.Match($Norm)
        if ($m.Success -and $Namen.Add('cs-internet')) { $Treffer.Add((Get-ProjektTreffer 'cs-internet' 15 'laedt Daten aus dem Internet (WebClient/HttpClient)' $m.Value)) }
        $m = $Mu.CsAssemblyDatei.Match($Norm)
        if ($m.Success -and $Namen.Add('cs-assembly-datei')) { $Treffer.Add((Get-ProjektTreffer 'cs-assembly-datei' 20 'laedt ein .NET-Programm aus einer Datei (Assembly.LoadFrom/LoadFile)' $m.Value)) }
        $m = $Mu.CsSchreiben.Match($Norm)
        if ($m.Success -and $Namen.Add('cs-datei-schreiben')) { $Treffer.Add((Get-ProjektTreffer 'cs-datei-schreiben' 5 'schreibt Dateien aus Bytes (File.WriteAllBytes)' $m.Value)) }
        $m = $Mu.CsDllImport.Match($Norm)
        if ($m.Success -and $Namen.Add('cs-dllimport')) { $Treffer.Add((Get-ProjektTreffer 'cs-dllimport' 5 'ruft Windows-Funktionen direkt auf (DllImport)' $m.Value)) }
    }
    if (([string]::Equals($Gruppe, 'JavaScript', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Gruppe, 'VBScript', [System.StringComparison]::OrdinalIgnoreCase)) -and $Text.IndexOf('#@~^', $ord) -ge 0) {
        if ($Namen.Add('skript-kodiert')) { $Treffer.Add((Get-ProjektTreffer 'skript-kodiert' 30 'Skript ist mit dem Windows Script Encoder verschluesselt (Inhalt nicht lesbar)' $null)) }
    }
    $sc = ($Norm.IndexOf('0xfc', $ci) -ge 0 -or $Norm.IndexOf('\xfc', $ci) -ge 0 -or $Norm.IndexOf('fc4883', $ci) -ge 0 -or $Norm.IndexOf('fce8', $ci) -ge 0)
    if ($sc) {
        $m = $Mu.Shellcode.Match($Norm)
        if ($m.Success -and $Namen.Add('shellcode-muster')) { $Treffer.Add((Get-ProjektTreffer 'shellcode-muster' 35 'enthaelt den typischen Anfang von eingeschleustem Maschinencode (Shellcode)' $m.Value)) }
    }
}

function Get-ProjektBewertung {
    param([AllowNull()][AllowEmptyString()][string]$Text, [string]$Gruppe = 'Befehl', [object[]]$Zusatz)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $ci = [System.StringComparison]::OrdinalIgnoreCase
    $treffer = [System.Collections.Generic.List[object]]::new()
    $namen = [System.Collections.Generic.HashSet[string]]::new()
    $norm = ''
    $aufgeloest = $null
    $batchZeilen = $null
    if (-not [string]::IsNullOrEmpty($Text)) {
        $norm = Get-ProjektNormText -Text $Text -Gruppe $Gruppe
        $b = Test-WaechterBefehl -Text $norm
        $aufl = $null
        $b2 = $null
        $batchArt = ([string]::Equals($Gruppe, 'Batch', $ci) -or [string]::Equals($Gruppe, 'Befehl', $ci))
        $mitAusdruck = $false
        if ($batchArt) {
            $mitAusdruck = ($norm.IndexOf(':~', [System.StringComparison]::Ordinal) -ge 0)
            if (-not $mitAusdruck -and $norm.IndexOf([char]':') -ge 0 -and $norm.IndexOf([char]'=') -ge 0) { $mitAusdruck = $Mu.BatchErsetzenDa.IsMatch($norm) }
        }
        if ($mitAusdruck) {
            $aufl = Get-ProjektBatchAufloesung -Text $norm
            if ($aufl.Zeilen.Count -gt 0) {
                $aufgeloest = [string]$aufl.Text
                $batchZeilen = $aufl.Zeilen
                $b2 = Test-WaechterBefehl -Text $aufgeloest
            }
        }
        $ohne = $null
        if ([string]::Equals($Gruppe, 'JavaScript', [System.StringComparison]::OrdinalIgnoreCase) -and -not $Mu.JsHost.IsMatch($norm)) { $ohne = $Mu.OhneJsWeb }
        elseif ([string]::Equals($Gruppe, 'Spiel', [System.StringComparison]::OrdinalIgnoreCase)) { $ohne = $Mu.OhneSpiel }
        $hatPs = ([string]::Equals($Gruppe, 'PowerShell', [System.StringComparison]::OrdinalIgnoreCase) -or $norm.IndexOf('powershell', $ci) -ge 0 -or $norm.IndexOf('pwsh', $ci) -ge 0)
        if (-not $hatPs -and $null -ne $aufgeloest) { $hatPs = ($aufgeloest.IndexOf('powershell', $ci) -ge 0 -or $aufgeloest.IndexOf('pwsh', $ci) -ge 0) }
        $quellen = [System.Collections.Generic.List[object]]::new()
        $quellen.Add($b)
        if ($null -ne $b2) { $quellen.Add($b2) }
        foreach ($q in $quellen) {
            foreach ($t in $q.Treffer) {
                $n = [string]$t.Name
                if ([string]::Equals($n, 'unsichtbare-zeichen', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                if ([string]::Equals($n, 'encodedcommand', [System.StringComparison]::OrdinalIgnoreCase) -and -not $hatPs) { continue }
                if ($null -ne $ohne -and $ohne.Contains($n)) { continue }
                if ($namen.Add($n)) { $treffer.Add($t) }
            }
        }
        Find-ProjektEigeneMerkmale -Text $Text -Norm $norm -Gruppe $Gruppe -Treffer $treffer -Namen $namen -Batch $aufl
        $versteckt = $false
        if (-not $namen.Contains('start-minimiert')) {
            $versteckt = (($namen.Contains('hidden') -or $namen.Contains('vbs-versteckt')) -and ($namen.Contains('powershell') -or $namen.Contains('skripthost') -or $namen.Contains('mshta')))
            if (-not $versteckt -and $norm.IndexOf('start', $ci) -ge 0) { $versteckt = $Mu.StartVersteckt.IsMatch($norm) }
            if (-not $versteckt -and $null -ne $aufgeloest -and $aufgeloest.IndexOf('start', $ci) -ge 0) { $versteckt = $Mu.StartVersteckt.IsMatch($aufgeloest) }
        }
        if ($versteckt -and $namen.Add('versteckt-gestartet')) { $treffer.Add((Get-ProjektTreffer 'versteckt-gestartet' 10 'startet einen Skript-Interpreter unsichtbar oder im Hintergrund' $null)) }
    }
    if ($null -ne $Zusatz) {
        foreach ($z in $Zusatz) { if ($null -ne $z -and $namen.Add([string]$z.Name)) { $treffer.Add($z) } }
    }
    $gueltig = [System.Collections.Generic.List[object]]::new()
    $punkte = 0
    $ind = [System.Collections.Generic.List[string]]::new()
    $beschrListe = [System.Collections.Generic.List[string]]::new()
    foreach ($t in $treffer) {
        $k = $null
        [void]$Mu.Kombis.TryGetValue([string]$t.Name, [ref]$k)
        if ($null -ne $k) {
            $ok = $true
            foreach ($teil in $k) {
                $eine = $false
                foreach ($x in $teil) { if ($namen.Contains($x)) { $eine = $true; break } }
                if (-not $eine) { $ok = $false; break }
            }
            if (-not $ok) { continue }
        }
        $gueltig.Add($t)
        $punkte += [int]$t.Gewicht
        $ind.Add([string]$t.Name)
        if ($t.Beschreibung) { $beschrListe.Add([string]$t.Beschreibung) }
    }
    return @{ Punkte = $punkte; Indikatoren = [string[]]$ind.ToArray(); Treffer = $gueltig; Beschreibung = ($beschrListe -join ', '); Norm = $norm
        Aufgeloest = $aufgeloest; BatchZeilen = $batchZeilen }
}

function Test-ProjektKommentarZeile {
    param([AllowNull()][string]$Zeile, [AllowNull()][string]$Endung)
    if ([string]::IsNullOrEmpty($Zeile)) { return $false }
    $v = $Zeile.TrimStart()
    if ($v.Length -eq 0) { return $false }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    if ($Mu.KommentarStart.IsMatch($v) -or $v.StartsWith('@rem', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    $e = [string]$Endung
    if ($v[0] -eq [char]'#' -and -not $Mu.RauteKeinKommentar.Contains($e)) { return $true }
    if ($v[0] -eq [char]"'" -and $Mu.KommentarApostroph.Contains($e)) { return $true }
    if ($v[0] -eq [char]';' -and $Mu.KommentarSemikolon.Contains($e)) { return $true }
    return $false
}

function Get-ProjektTrefferZeilen {
    param([Parameter(Mandatory = $true)][hashtable]$Bewertung, [int]$ErsteZeile = 1, [AllowNull()][string]$Endung)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $zeilen = [System.Collections.Generic.List[int]]::new()
    $norm = [string]$Bewertung.Norm
    if ([string]::IsNullOrEmpty($norm)) { return ,$zeilen }
    $sortiert = [System.Collections.Generic.List[object]]::new()
    foreach ($t in $Bewertung.Treffer) {
        $pos = $sortiert.Count
        while ($pos -gt 0 -and [int]$sortiert[$pos - 1].Gewicht -lt [int]$t.Gewicht) { $pos-- }
        $sortiert.Insert($pos, $t)
    }
    foreach ($t in $sortiert) {
        $a = [string]$t.Ausschnitt
        if ([string]::IsNullOrEmpty($a)) { continue }
        $schnitt = $a.IndexOf(' ... [gekuerzt', [System.StringComparison]::Ordinal)
        if ($schnitt -ge 0) { $a = $a.Substring(0, $schnitt) }
        $schnitt = $a.IndexOf(' | ', [System.StringComparison]::Ordinal)
        if ($schnitt -ge 0) { $a = $a.Substring(0, $schnitt) }
        $a = $a.Trim()
        if ($a.Length -lt 3) { continue }
        $quelle = $norm
        $i = $quelle.IndexOf($a, [System.StringComparison]::OrdinalIgnoreCase)
        if ($i -lt 0 -and -not [string]::IsNullOrEmpty([string]$Bewertung.Aufgeloest)) {
            $quelle = [string]$Bewertung.Aufgeloest
            $i = $quelle.IndexOf($a, [System.StringComparison]::OrdinalIgnoreCase)
        }
        if ($i -lt 0) { continue }
        if (-not [string]::IsNullOrEmpty($Endung)) {
            $j = $i
            $runden = 0
            while ($j -ge 0 -and $runden -lt 1000) {
                $runden++
                $anf = 0; if ($j -gt 0) { $anf = $quelle.LastIndexOf([char]10, $j - 1) + 1 }
                $ende = $quelle.IndexOf([char]10, $j); if ($ende -lt 0) { $ende = $quelle.Length }
                if (-not (Test-ProjektKommentarZeile -Zeile $quelle.Substring($anf, $ende - $anf) -Endung $Endung)) { break }
                $j = $quelle.IndexOf($a, $j + $a.Length, [System.StringComparison]::OrdinalIgnoreCase)
            }
            if ($j -ge 0 -and $runden -lt 1000) { $i = $j }
        }
        $z = $ErsteZeile + $Mu.Zeilenumbruch.Matches($quelle.Substring(0, $i)).Count
        if (-not $zeilen.Contains($z)) { $zeilen.Add($z) }
    }
    return ,$zeilen
}

function Find-ProjektPolster {
    param([Parameter(Mandatory = $true)][hashtable]$D, [int]$Max = 20)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $liste = [System.Collections.Generic.List[object]]::new()
    $t = [string]$D.Text
    $umbruch = [char[]]@([char]13, [char]10)
    foreach ($m in $Mu.Polster.Matches($t)) {
        $breite = Get-ProjektLeerraumBreite $m.Value
        if ($breite -lt $script:ProjektPolsterBreite) { continue }
        $ab = $m.Index + $m.Length
        $ende = $t.IndexOfAny($umbruch, $ab)
        if ($ende -lt 0) { $ende = $t.Length }
        $zeile = Get-ProjektZeileAusIndex -D $D -Index $m.Index
        $start = (Get-ProjektZeilenStarts -D $D)[$zeile - 1]
        $liste.Add(@{ Zeile = $zeile; Index = $m.Index; Spalte = ($m.Index - $start + 1); Breite = $breite; Versteckt = $t.Substring($ab, $ende - $ab); Davor = $t.Substring($start, $m.Index - $start) })
        if ($liste.Count -ge $Max) { break }
    }
    return ,$liste
}

function Get-ProjektPolsterRelevant {
    param([Parameter(Mandatory = $true)][hashtable]$P, [string]$Endung, [int]$Punkte)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    if ($Punkte -ge 25) { return $true }
    $v = $P.Versteckt.Trim()
    $davor = $P.Davor.Trim()
    if ($v.Length -eq 0 -or -not $Mu.BuchstabeOderZiffer.IsMatch($v)) { return $false }
    if ($davor.Length -eq 0) { return ($Punkte -ge 10) }
    if ($Mu.KommentarStart.IsMatch($v)) { return $false }
    if ($Mu.KommentarStart.IsMatch($davor)) { return $false }
    if (-not $Mu.RauteKeinKommentar.Contains([string]$Endung) -and ($v.StartsWith('#', [System.StringComparison]::Ordinal) -or $davor.StartsWith('#', [System.StringComparison]::Ordinal))) { return $false }
    if ($Mu.KommentarSemikolon.Contains([string]$Endung) -and ($v.StartsWith(';', [System.StringComparison]::Ordinal) -or $davor.StartsWith(';', [System.StringComparison]::Ordinal))) { return $false }
    if ($Mu.KommentarApostroph.Contains([string]$Endung) -and ($v.StartsWith("'", [System.StringComparison]::Ordinal) -or $davor.StartsWith("'", [System.StringComparison]::Ordinal))) { return $false }
    return $true
}

function Find-ProjektPolsterFunde {
    param([Parameter(Mandatory = $true)][hashtable]$D, [string]$Gruppe = 'Allgemein')
    $polster = Find-ProjektPolster -D $D
    if ($polster.Count -eq 0) { return }
    $zusatz = Get-ProjektTreffer 'leerraum-polster' 30 'Code ist hinter langem Leerraum rechts ausserhalb des sichtbaren Bereichs versteckt' $null
    foreach ($p in $polster) {
        if ($D.Abgedeckt.Contains($p.Zeile)) { continue }
        $b = Get-ProjektBewertung -Text $p.Versteckt -Gruppe $Gruppe -Zusatz @($zusatz)
        $eigen = $b.Punkte - 30
        if (-not (Get-ProjektPolsterRelevant -P $p -Endung $D.Endung -Punkte $eigen)) { continue }
        $schwere = 'Hoch'; if ($eigen -ge 25) { $schwere = 'Kritisch' }
        $davor = $p.Davor.Trim(); if ($davor.Length -gt 120) { $davor = '...' + $davor.Substring($davor.Length - 120) }
        $wert = $davor + ' [... ' + $p.Breite + ' Zeichen Leerraum ...] ' + $p.Versteckt.Trim()
        $beschr = 'In Zeile ' + $p.Zeile + ' folgt nach dem sichtbaren Text ein langer Leerraum (' + $p.Breite + ' Zeichen). Rechts davon, ausserhalb des sichtbaren Bereichs, ist weiterer Code versteckt. Das ist ein bekannter Trick in manipulierten GitHub-Projekten.'
        if ($eigen -gt 0 -and $b.Beschreibung) { $beschr += ' Auffaellig im versteckten Teil: ' + $b.Beschreibung + '.' }
        $aktion = Get-ProjektAktionZeilen -D $D -Zeilen @($p.Zeile) -Modus AnhangEntfernen -Spalte $p.Spalte
        Get-ProjektRoh -D $D -Kategorie 'Versteckter Code' -Schwere $schwere -Titel 'Versteckter Code hinter langem Leerraum' -Beschreibung $beschr `
            -Wert $wert -Empfehlung 'Projekt nicht starten oder bauen. Den versteckten Teil mit der Bereinigung entfernen (die Datei wird vorher gesichert) oder das Projekt loeschen, wenn du der Quelle nicht vertraust.' `
            -Aktion $aktion -Name $D.Name -Zeile $p.Zeile -Bewertung $b
    }
}

function Get-ProjektLexFamilie {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    if ($D.ContainsKey('LexFamilie')) {
        $vorgabe = [string]$D.LexFamilie
        if ($vorgabe.Length -eq 0 -or -not $Mu.Lex.ContainsKey($vorgabe)) { return $null }
        return $vorgabe
    }
    $f = $null
    if ($Mu.LexArten.TryGetValue([string]$D.Art, [ref]$f)) { return $f }
    if ($Mu.LexEndungen.TryGetValue([string]$D.Endung, [ref]$f)) { return $f }
    return $null
}

function Test-ProjektBidiDatendatei {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    if ($D.ContainsKey('BidiDaten')) { return [bool]$D.BidiDaten }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    return ($Mu.BidiDatenEndungen.Contains([string]$D.Endung) -and -not $Mu.BidiDatenNichtArten.Contains([string]$D.Art))
}

function Get-ProjektLexTreffer {
    param([Parameter(Mandatory = $true)][hashtable]$Stand, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$Text,
          [int]$S, [int]$E, [int]$Pos, [Parameter(Mandatory = $true)][System.Text.RegularExpressions.Regex]$Rx)
    if ($E -le $S) { return $null }
    $schluessel = $Name + ':' + $S
    $m = $Stand[$schluessel]
    if ($null -eq $m) { $m = $Rx.Match($Text, $S, $E - $S) }
    while ($m.Success -and ($m.Index + $m.Length) -le $Pos) { $m = $m.NextMatch() }
    $Stand[$schluessel] = $m
    if ($m.Success -and $m.Index -le $Pos) { return $m }
    return $null
}

function Get-ProjektHtmlCodeKontext {
    param([Parameter(Mandatory = $true)][hashtable]$Stand, [Parameter(Mandatory = $true)][string]$Text, [int]$S, [int]$E, [int]$Pos,
          [Parameter(Mandatory = $true)][string]$Sprache)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $rx = $Mu.LexPhpCode
    if ([string]::Equals($Sprache, 'Js', [System.StringComparison]::Ordinal)) {
        $b = Get-ProjektLexTreffer -Stand $Stand -Name 'b' -Text $Text -S $S -E $E -Pos $Pos -Rx $Mu.LexBlade
        if ($null -eq $b) { $rx = $Mu.Lex['Js'] } else { $S = $b.Index; $E = $b.Index + $b.Length; $Sprache = 'Php' }
    }
    $m = Get-ProjektLexTreffer -Stand $Stand -Name $Sprache -Text $Text -S $S -E $E -Pos $Pos -Rx $rx
    if ($null -eq $m) { return @{ Art = 'Code'; S = $S; E = $E } }
    $art = 'Zeichenkette'; if ($m.Groups['k'].Success) { $art = 'Kommentar' }
    return @{ Art = $art; S = $m.Index; E = ($m.Index + $m.Length) }
}

function Get-ProjektTextKontexte {
    param([Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][System.Collections.Generic.List[int]]$Positionen,
          [AllowNull()][AllowEmptyString()][string]$Familie)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    $erg = [object[]]::new($Positionen.Count)
    $rx = $null
    if (-not [string]::IsNullOrEmpty($Familie)) { [void]$Mu.Lex.TryGetValue($Familie, [ref]$rx) }
    if ($null -eq $rx) {
        for ($p = 0; $p -lt $Positionen.Count; $p++) { $erg[$p] = @{ Art = 'Code'; S = 0; E = $t.Length } }
        return ,$erg
    }
    $xml = [string]::Equals($Familie, 'Xml', [System.StringComparison]::Ordinal)
    $php = [string]::Equals($Familie, 'Php', [System.StringComparison]::Ordinal)
    $m = $rx.Match($t)
    $luecke = 0
    $hAb = -1; $hM = $null; $hLuecke = 0
    $stand = @{}
    for ($p = 0; $p -lt $Positionen.Count; $p++) {
        $pos = $Positionen[$p]
        while ($m.Success -and ($m.Index + $m.Length) -le $pos) { $luecke = $m.Index + $m.Length; $m = $m.NextMatch() }
        if ($m.Success -and $m.Index -le $pos) {
            $s = $m.Index; $e = $m.Index + $m.Length
            if ($m.Groups['k'].Success) { $erg[$p] = @{ Art = 'Kommentar'; S = $s; E = $e } }
            elseif ($m.Groups['s'].Success) { $erg[$p] = @{ Art = 'Zeichenkette'; S = $s; E = $e } }
            elseif ($m.Groups['t'].Success) {
                $erg[$p] = @{ Art = 'Code'; S = $s; E = $e }
                foreach ($w in $Mu.LexXmlWert.Matches($m.Value)) {
                    $ws = $s + $w.Index
                    if ($pos -ge $ws -and $pos -lt ($ws + $w.Length)) { $erg[$p] = @{ Art = 'Zeichenkette'; S = $ws; E = ($ws + $w.Length) }; break }
                }
            } elseif ($php) {
                if ($hAb -ne $s) { $hAb = $s; $hM = $Mu.LexPhpHtml.Match($t, $s, $e - $s); $hLuecke = $s }
                while ($hM.Success -and ($hM.Index + $hM.Length) -le $pos) { $hLuecke = $hM.Index + $hM.Length; $hM = $hM.NextMatch() }
                if ($hM.Success -and $hM.Index -le $pos) {
                    $hs = $hM.Index; $he = $hM.Index + $hM.Length
                    if ($hM.Groups['js'].Success) { $erg[$p] = Get-ProjektHtmlCodeKontext -Stand $stand -Text $t -S $hs -E $he -Pos $pos -Sprache 'Js' }
                    elseif ($hM.Groups['c'].Success) { $erg[$p] = Get-ProjektHtmlCodeKontext -Stand $stand -Text $t -S $hs -E $he -Pos $pos -Sprache 'Php' }
                    else {
                        $b = $null
                        if (-not $hM.Groups['kb'].Success) { $b = Get-ProjektLexTreffer -Stand $stand -Name 'b' -Text $t -S $hs -E $he -Pos $pos -Rx $Mu.LexBlade }
                        if ($null -ne $b) { $erg[$p] = Get-ProjektHtmlCodeKontext -Stand $stand -Text $t -S $b.Index -E ($b.Index + $b.Length) -Pos $pos -Sprache 'Php' }
                        elseif ($hM.Groups['k'].Success) { $erg[$p] = @{ Art = 'Kommentar'; S = $hs; E = $he } }
                        else {
                            $erg[$p] = @{ Art = 'Code'; S = $hs; E = $he }
                            foreach ($w in $Mu.LexHtmlAttribut.Matches($hM.Value)) {
                                $wg = $w.Groups['v']
                                $ws = $hs + $wg.Index
                                if ($pos -lt $ws -or $pos -ge ($ws + $wg.Length)) { continue }
                                if ($Mu.LexHtmlSkriptAttribut.IsMatch($w.Value)) { $erg[$p] = Get-ProjektHtmlCodeKontext -Stand $stand -Text $t -S ($ws + 1) -E ($ws + $wg.Length - 1) -Pos $pos -Sprache 'Js' }
                                else { $erg[$p] = @{ Art = 'Zeichenkette'; S = $ws; E = ($ws + $wg.Length) } }
                                break
                            }
                        }
                    }
                } else {
                    $ende = $e; if ($hM.Success) { $ende = $hM.Index }
                    $erg[$p] = @{ Art = 'Zeichenkette'; S = $hLuecke; E = $ende }
                }
            } else {
                $erg[$p] = @{ Art = 'Code'; S = $s; E = $e }
            }
        } else {
            $ende = $t.Length; if ($m.Success) { $ende = $m.Index }
            $art = 'Code'; if ($xml) { $art = 'Zeichenkette' }
            $erg[$p] = @{ Art = $art; S = $luecke; E = $ende }
        }
    }
    return ,$erg
}

function Test-ProjektBidiGeschlossen {
    param([Parameter(Mandatory = $true)][string]$Text, [int]$S, [int]$E)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $stapel = [System.Collections.Generic.List[int]]::new()
    if ($E -gt $Text.Length) { $E = $Text.Length }
    if ($S -lt 0) { $S = 0 }
    $i = -1
    if ($E -gt $S) { $i = $Text.IndexOfAny($Mu.BidiOderUmbruch, $S, $E - $S) }
    while ($i -ge 0) {
        $c = [int]$Text[$i]
        if ($c -eq 0x202A -or $c -eq 0x202B -or $c -eq 0x202D -or $c -eq 0x202E) { $stapel.Add(1) }
        elseif ($c -ge 0x2066 -and $c -le 0x2068) { $stapel.Add(2) }
        elseif ($c -eq 0x202C) { if ($stapel.Count -gt 0 -and $stapel[$stapel.Count - 1] -eq 1) { $stapel.RemoveAt($stapel.Count - 1) } }
        elseif ($c -eq 0x2069) {
            $j = $stapel.LastIndexOf(2)
            if ($j -ge 0) { $stapel.RemoveRange($j, $stapel.Count - $j) }
        } elseif ($stapel.Count -gt 0) { return $false }
        if ($i + 1 -ge $E) { break }
        $i = $Text.IndexOfAny($Mu.BidiOderUmbruch, $i + 1, $E - $i - 1)
    }
    return ($stapel.Count -eq 0)
}

function Get-ProjektBidiOffenArt {
    param([Parameter(Mandatory = $true)][string]$Text, [int]$S, [int]$E, [AllowNull()][AllowEmptyString()][string]$Familie)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    if ($E -gt $Text.Length) { $E = $Text.Length }
    if ($S -lt 0) { $S = 0 }
    if ($E -le $S) { return 'offen' }
    $stapel = [System.Collections.Generic.List[int]]::new()
    $i = $Text.IndexOfAny($Mu.BidiOderUmbruch, $S, $E - $S)
    while ($i -ge 0) {
        $c = [int]$Text[$i]
        if ($c -eq 0x202A -or $c -eq 0x202B) { $stapel.Add(1) }
        elseif ($c -eq 0x202D -or $c -eq 0x202E) { $stapel.Add(3) }
        elseif ($c -ge 0x2066 -and $c -le 0x2068) { $stapel.Add(2) }
        elseif ($c -eq 0x202C) {
            if ($stapel.Count -eq 0 -or $stapel[$stapel.Count - 1] -eq 2) { return 'offen' }
            $stapel.RemoveAt($stapel.Count - 1)
        } elseif ($c -eq 0x2069) {
            $j = $stapel.LastIndexOf(2)
            if ($j -lt 0) { return 'offen' }
            $stapel.RemoveRange($j, $stapel.Count - $j)
        } elseif ($stapel.Count -gt 0) { return 'offen' }
        if ($i + 1 -ge $E) { break }
        $i = $Text.IndexOfAny($Mu.BidiOderUmbruch, $i + 1, $E - $i - 1)
    }
    if ($stapel.Count -eq 0 -or $stapel.Contains(3)) { return 'offen' }
    if (-not $Mu.RtlBuchstabe.Match($Text, $S, $E - $S).Success) { return 'offen' }
    $rest = $Mu.BidiRestZeile
    if ([string]::Equals($Familie, 'Xml', [System.StringComparison]::Ordinal)) { $rest = $Mu.BidiRestZeileXml }
    if (-not $rest.Match($Text, $E).Success) { return 'offen' }
    return 'rtl'
}

function Get-ProjektUnsichtbarStellen {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $o = [System.StringComparison]::Ordinal
    $liste = [System.Collections.Generic.List[object]]::new()
    $t = [string]$D.Text
    if ($t.IndexOfAny($Mu.UnsichtbarZeichen) -lt 0) { return ,$liste }
    $positionen = [System.Collections.Generic.List[int]]::new()
    foreach ($m in $Mu.Unsichtbar.Matches($t)) {
        if ($positionen.Count -ge 5000) { break }
        $positionen.Add($m.Index)
    }
    $familie = Get-ProjektLexFamilie -D $D
    $kontexte = Get-ProjektTextKontexte -D $D -Positionen $positionen -Familie $familie
    $daten = Test-ProjektBidiDatendatei -D $D
    $tokenArt = [System.Collections.Generic.Dictionary[int,string]]::new()
    for ($j = 0; $j -lt $positionen.Count; $j++) {
        $i = $positionen[$j]
        $c = [int]$t[$i]
        $k = $kontexte[$j]
        $art = [string]$k.Art
        $bidi = (($c -ge 0x202A -and $c -le 0x202E) -or ($c -ge 0x2066 -and $c -le 0x2069))
        $stufe = $null
        if ($bidi) {
            if ([string]::Equals($art, 'Code', $o)) { $stufe = 'Hoch' }
            else {
                $g = $null
                if (-not $tokenArt.TryGetValue([int]$k.S, [ref]$g)) {
                    $g = 'zu'
                    if (-not (Test-ProjektBidiGeschlossen -Text $t -S ([int]$k.S) -E ([int]$k.E))) { $g = Get-ProjektBidiOffenArt -Text $t -S ([int]$k.S) -E ([int]$k.E) -Familie $familie }
                    $tokenArt[[int]$k.S] = $g
                }
                if ([string]::Equals($g, 'offen', $o)) { $stufe = 'Hoch' }
                elseif ([string]::Equals($g, 'rtl', $o)) { $stufe = 'Niedrig' }
                elseif (-not $daten) { $stufe = 'Info' }
            }
        } elseif (-not ($c -eq 0xFEFF -and $i -eq 0)) {
            if ([string]::Equals($art, 'Code', $o)) { $stufe = 'Mittel' }
            elseif ([string]::Equals($art, 'Zeichenkette', $o) -and -not ($c -eq 0x200C -or $c -eq 0x200D -or $c -eq 0xAD)) { $stufe = 'Niedrig' }
        }
        if ($null -eq $stufe) { continue }
        $liste.Add(@{ I = $i; Z = (Get-ProjektZeileAusIndex -D $D -Index $i); C = $c; Bidi = $bidi; Stufe = $stufe; Art = $art })
    }
    return ,$liste
}

function Get-ProjektZeilenListe {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.SortedSet[int]]$Zeilen, [int]$Max = 10)
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($z in $Zeilen) { if ($teile.Count -ge $Max) { $teile.Add('...'); break }; $teile.Add([string]$z) }
    return ($teile -join ', ')
}

function Find-ProjektUnsichtbar {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $stellen = Get-ProjektUnsichtbarStellen -D $D
    if ($stellen.Count -eq 0) { return }
    $o = [System.StringComparison]::Ordinal
    $familie = [string](Get-ProjektLexFamilie -D $D)
    $datendatei = [bool](Test-ProjektBidiDatendatei -D $D)
    $starts = Get-ProjektZeilenStarts -D $D
    $bidiZ = [System.Collections.Generic.SortedSet[int]]::new()
    $bidiC = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal)
    $bidiOffen = [System.Collections.Generic.SortedSet[int]]::new()
    $bidiRtl = [System.Collections.Generic.SortedSet[int]]::new()
    $bidiS = [System.Collections.Generic.List[string]]::new()
    $zwZ = [System.Collections.Generic.SortedSet[int]]::new()
    $zwC = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal)
    $zwCode = [System.Collections.Generic.SortedSet[int]]::new()
    $zwS = [System.Collections.Generic.List[string]]::new()
    foreach ($s in $stellen) {
        $code = 'U+{0:X4}' -f [int]$s.C
        $stelle = [string]([int]$s.Z) + ':' + [string]([int]$s.I - $starts[[int]$s.Z - 1] + 1) + ':' + $code
        if ($s.Bidi) {
            [void]$bidiZ.Add([int]$s.Z); [void]$bidiC.Add($code); $bidiS.Add($stelle)
            if ([string]::Equals([string]$s.Stufe, 'Hoch', $o)) { [void]$bidiOffen.Add([int]$s.Z) }
            elseif ([string]::Equals([string]$s.Stufe, 'Niedrig', $o)) { [void]$bidiRtl.Add([int]$s.Z) }
        } else {
            [void]$zwZ.Add([int]$s.Z); [void]$zwC.Add($code); $zwS.Add($stelle)
            if ([string]::Equals([string]$s.Stufe, 'Mittel', $o)) { [void]$zwCode.Add([int]$s.Z) }
        }
    }
    $ohneAktion = 'Die Stellen sind zu viele fuer eine Bereinigung einzelner Zeichen. Pruef die Datei in einem Editor, der unsichtbare Zeichen anzeigt.'
    if ($bidiZ.Count -gt 0) {
        $zl = [int[]]@($bidiZ)
        $zeichen = (@($bidiC) -join ', ')
        $aktion = Get-ProjektAktionZeilen -D $D -Zeilen $zl -Modus ZeichenEntfernen -Zeichen ([string[]]@($bidiC)) `
            -Zusatz @{ Sprache = $familie; Datendatei = $datendatei; Stellen = [string[]]$bidiS.ToArray() }
        if ($bidiOffen.Count -gt 0) {
            $erste = $bidiOffen.Min
            $beschr = 'In ' + $zl.Count + ' Zeile(n) stehen unsichtbare Steuerzeichen fuer die Schreibrichtung (' + $zeichen + '). In Zeile ' + (Get-ProjektZeilenListe $bidiOffen) + ' stehen sie direkt im Code oder werden nicht in derselben Zeichenkette bzw. demselben Kommentar wieder geschlossen. Damit kann Code im Editor anders aussehen, als er tatsaechlich ausgefuehrt wird ("Trojan Source").'
            $empf = 'Die Zeichen mit der Bereinigung entfernen (die Datei wird vorher gesichert) und die Stelle danach ansehen. Nicht bauen, bevor das geklaert ist.'
            if ($null -eq $aktion) { $empf = $ohneAktion + ' Bau das Projekt nicht, bevor das geklaert ist.' }
            Get-ProjektRoh -D $D -Kategorie 'Unsichtbare Zeichen' -Schwere 'Hoch' -Titel 'Unsichtbare Steuerzeichen (Trojan Source)' -Beschreibung $beschr `
                -Wert (Get-ProjektZeilenText -D $D -Zeile $erste) -Empfehlung $empf `
                -Aktion $aktion -Name $D.Name -Zeile $erste -Bewertung @{ Punkte = 25; Indikatoren = @('bidi-steuerzeichen') } -Abdecken @()
        } elseif ($bidiRtl.Count -gt 0) {
            $erste = $bidiRtl.Min
            $beschr = 'In ' + $zl.Count + ' Zeile(n) stehen unsichtbare Steuerzeichen fuer die Schreibrichtung (' + $zeichen + '). In Zeile ' + (Get-ProjektZeilenListe $bidiRtl) + ' werden sie nicht wieder geschlossen. Sie stehen dort aber in Text, der von rechts nach links geschrieben wird (z. B. Arabisch oder Hebraeisch), und dahinter folgt in der Zeile kein weiterer Code. Das sieht nach einem Versehen beim Kopieren von Text aus, nicht nach einem Angriff.'
            $empf = 'Pruef die Stelle in einem Editor, der unsichtbare Zeichen anzeigt. Wenn die Zeichen nicht gewollt sind, entfern sie mit der Bereinigung (die Datei wird vorher gesichert).'
            if ($null -eq $aktion) { $empf = $ohneAktion }
            Get-ProjektRoh -D $D -Kategorie 'Unsichtbare Zeichen' -Schwere 'Niedrig' -Titel 'Offene Steuerzeichen fuer die Schreibrichtung in Text von rechts nach links' -Beschreibung $beschr `
                -Wert (Get-ProjektZeilenText -D $D -Zeile $erste) -Empfehlung $empf `
                -Aktion $aktion -Name $D.Name -Zeile $erste -Bewertung @{ Punkte = 10; Indikatoren = @('bidi-steuerzeichen', 'bidi-rtl-text') } -Abdecken @()
        } else {
            $erste = $zl[0]
            $beschr = 'In ' + $zl.Count + ' Zeile(n) stehen unsichtbare Steuerzeichen fuer die Schreibrichtung (' + $zeichen + '). Sie stehen in Zeichenketten oder Kommentaren und werden dort wieder geschlossen, verdrehen also keinen Code. In Quelltext sind sie trotzdem ungewoehnlich.'
            $empf = 'Pruef, ob die Zeichen gewollt sind (z. B. fuer arabische oder hebraeische Texte). Wenn nicht, entfern sie mit der Bereinigung (die Datei wird vorher gesichert).'
            if ($null -eq $aktion) { $empf = $ohneAktion }
            Get-ProjektRoh -D $D -Kategorie 'Unsichtbare Zeichen' -Schwere 'Info' -Titel 'Steuerzeichen fuer die Schreibrichtung im Quelltext' -Beschreibung $beschr `
                -Wert (Get-ProjektZeilenText -D $D -Zeile $erste) -Empfehlung $empf `
                -Aktion $aktion -Name $D.Name -Zeile $erste -Bewertung @{ Punkte = 0; Indikatoren = @('bidi-steuerzeichen', 'bidi-geschlossen') } -Abdecken @()
        }
    }
    if ($zwZ.Count -gt 0) {
        $zl = [int[]]@($zwZ)
        $zeichen = (@($zwC) -join ', ')
        $aktion = Get-ProjektAktionZeilen -D $D -Zeilen $zl -Modus ZeichenEntfernen -Zeichen ([string[]]@($zwC)) `
            -Zusatz @{ Sprache = $familie; Datendatei = $datendatei; Stellen = [string[]]$zwS.ToArray() }
        if ($zwCode.Count -gt 0) {
            $erste = $zwCode.Min
            $beschr = 'In ' + $zwCode.Count + ' Zeile(n) stehen unsichtbare Zeichen ohne Breite (' + $zeichen + ') im Code, z. B. in Namen. Sie koennen Namen oder Befehle tarnen, die gleich aussehen, aber verschieden sind.'
            if ($zl.Count -gt $zwCode.Count) { $beschr += ' Weitere stehen in Zeichenketten.' }
            $empf = 'Die Zeichen mit der Bereinigung entfernen (die Datei wird vorher gesichert) und die Stelle danach ansehen.'
            if ($null -eq $aktion) { $empf = $ohneAktion }
            Get-ProjektRoh -D $D -Kategorie 'Unsichtbare Zeichen' -Schwere 'Mittel' -Titel 'Unsichtbare Zeichen (Nullbreite)' -Beschreibung $beschr `
                -Wert (Get-ProjektZeilenText -D $D -Zeile $erste) -Empfehlung $empf `
                -Aktion $aktion -Name $D.Name -Zeile $erste -Bewertung @{ Punkte = 10; Indikatoren = @('unsichtbare-zeichen') } -Abdecken @()
        } else {
            $erste = $zl[0]
            $beschr = 'In ' + $zl.Count + ' Zeile(n) stehen unsichtbare Zeichen ohne Breite (' + $zeichen + ') in Zeichenketten. Code veraendern sie dort nicht, aber sie koennen Texte, Adressen oder Befehle unauffaellig veraendern.'
            $empf = 'Pruef, ob die Zeichen gewollt sind. Wenn nicht, entfern sie mit der Bereinigung (die Datei wird vorher gesichert).'
            if ($null -eq $aktion) { $empf = $ohneAktion }
            Get-ProjektRoh -D $D -Kategorie 'Unsichtbare Zeichen' -Schwere 'Niedrig' -Titel 'Unsichtbare Zeichen in Zeichenketten' -Beschreibung $beschr `
                -Wert (Get-ProjektZeilenText -D $D -Zeile $erste) -Empfehlung $empf `
                -Aktion $aktion -Name $D.Name -Zeile $erste -Bewertung @{ Punkte = 0; Indikatoren = @('unsichtbare-zeichen', 'unsichtbare-zeichen-text') } -Abdecken @()
        }
    }
}

function Find-ProjektUnsichtbarDaten {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    if ($t.IndexOf([char]0xDB40) -lt 0 -and $t.IndexOfAny($Mu.VariantenZeichen) -lt 0) { return }
    $m = $Mu.VariantenFolge.Match($t)
    if (-not $m.Success) { return }
    $zeilen = [System.Collections.Generic.SortedSet[int]]::new()
    $anzahl = 0
    $erste = $null
    while ($m.Success) {
        $n = $m.Value.Replace([string][char]0xDB40, '').Length
        $anzahl += $n
        $z = Get-ProjektZeileAusIndex -D $D -Index $m.Index
        [void]$zeilen.Add($z)
        if ($null -eq $erste) { $erste = @{ Z = $z; I = $m.Index; N = $n } }
        $m = $m.NextMatch()
    }
    $start = (Get-ProjektZeilenStarts -D $D)[$erste.Z - 1]
    $davor = $t.Substring($start, $erste.I - $start)
    $davor = $Mu.Unsichtbar.Replace($davor, '').Trim([char[]]@([char]32, [char]9))
    if ($davor.Length -gt 80) { $davor = '...' + $davor.Substring($davor.Length - 80) }
    $beschr = 'In Zeile ' + (Get-ProjektZeilenListe $zeilen) + ' stehen lange Folgen unsichtbarer Variantenzeichen (zusammen ' + $anzahl + ' Zeichen). In normalem Text stehen davon hoechstens wenige hintereinander. Schadsoftware versteckt so ganzen Programmcode, der im Editor nicht zu sehen ist und erst beim Ausfuehren ausgepackt wird.'
    Get-ProjektRoh -D $D -Kategorie 'Unsichtbare Zeichen' -Schwere 'Hoch' -Titel 'Versteckte Daten in unsichtbaren Zeichen' -Beschreibung $beschr `
        -Wert ($davor + ' [' + $erste.N + ' unsichtbare Zeichen]') -Empfehlung 'Bau oder starte das Projekt nicht. Verschieb die Datei in Quarantaene und pruef, woher das Projekt stammt.' `
        -Aktion (Get-ProjektAktionDatei -D $D) -Name $D.Name -Zeile $erste.Z -Bewertung @{ Punkte = 50; Indikatoren = @('unsichtbare-daten') } -Abdecken @()
}

function Get-ProjektPeArt {
    param([AllowNull()][byte[]]$Bytes, [int]$Laenge = -1)
    if ($null -eq $Bytes) { return $null }
    if ($Laenge -lt 0 -or $Laenge -gt $Bytes.Length) { $Laenge = $Bytes.Length }
    if ($Laenge -lt 2 -or $Bytes[0] -ne 0x4D -or $Bytes[1] -ne 0x5A) { return $null }
    if ($Laenge -ge 0x40) {
        $lfa = [System.BitConverter]::ToInt32($Bytes, 0x3C)
        if ($lfa -ge 0x40 -and ($lfa + 4) -le $Laenge) {
            if ($Bytes[$lfa] -eq 0x50 -and $Bytes[$lfa + 1] -eq 0x45 -and $Bytes[$lfa + 2] -eq 0 -and $Bytes[$lfa + 3] -eq 0) { return 'PE' }
            return $null
        }
    }
    if ($Laenge -ge 4 -and $Bytes[3] -eq 0 -and ($Bytes[2] -eq 0x90 -or $Bytes[2] -eq 0x50)) { return 'MZ' }
    return $null
}

function Get-ProjektPeKopf {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
    try {
        $puffer = [byte[]]::new(4096)
        $n = $fs.Read($puffer, 0, 4096)
        if ($n -lt 2 -or $puffer[0] -ne 0x4D -or $puffer[1] -ne 0x5A) { return $null }
        if ($n -ge 0x40) {
            $lfa = [System.BitConverter]::ToInt32($puffer, 0x3C)
            if ($lfa -ge 0x40 -and ($lfa + 4) -gt $n -and $lfa -lt 0x100000 -and ($lfa + 4) -le $fs.Length) {
                $sig = [byte[]]::new(4)
                [void]$fs.Seek($lfa, [System.IO.SeekOrigin]::Begin)
                $k = $fs.Read($sig, 0, 4)
                if ($k -eq 4 -and $sig[0] -eq 0x50 -and $sig[1] -eq 0x45 -and $sig[2] -eq 0 -and $sig[3] -eq 0) { return 'PE' }
                return $null
            }
        }
        return (Get-ProjektPeArt -Bytes $puffer -Laenge $n)
    } finally {
        $fs.Dispose()
    }
}

function Get-ProjektDateiAnfang {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][int]$MaxBytes)
    $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
    try {
        $n = [int][Math]::Min([long]$MaxBytes, $fs.Length)
        $bytes = [byte[]]::new($n)
        $gelesen = 0
        while ($gelesen -lt $n) { $r = $fs.Read($bytes, $gelesen, $n - $gelesen); if ($r -le 0) { break }; $gelesen += $r }
        if ($gelesen -ne $n) { $kurz = [byte[]]::new($gelesen); [Array]::Copy($bytes, $kurz, $gelesen); $bytes = $kurz }
        return ,$bytes
    } finally {
        $fs.Dispose()
    }
}

function Get-ProjektB64Bytes {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $null }
    $n = [Math]::Min($Text.Length, $script:ProjektMaxBlobZeichen)
    $n = $n - ($n % 4)
    if ($n -lt 8) { return $null }
    try { return ,([Convert]::FromBase64String($Text.Substring(0, $n))) } catch { return $null }
}

function Get-ProjektHexBytes {
    param([AllowNull()][string]$Text)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $rein = $Mu.KeinHex.Replace([string]$Text, '')
    $anz = [Math]::Min([int][Math]::Floor($rein.Length / 2), 4096)
    $bytes = [byte[]]::new($anz)
    for ($i = 0; $i -lt $anz; $i++) { $bytes[$i] = [Convert]::ToByte($rein.Substring($i * 2, 2), 16) }
    return ,$bytes
}

function Get-ProjektZahlenBytes {
    param([string]$Text, [int]$Start, [switch]$Escape)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $rx = $Mu.ZahlenByte
    if ($Escape) { $rx = $Mu.EscapeByte }
    $liste = [System.Collections.Generic.List[byte]]::new()
    $pos = $Start
    while ($liste.Count -lt 1024) {
        $m = $rx.Match($Text, $pos)
        if (-not $m.Success) { break }
        $wert = 0
        if ($m.Groups[1].Success) { $wert = [Convert]::ToInt32($m.Groups[1].Value, 16) } else { $wert = [int]$m.Groups[2].Value }
        if ($wert -gt 255) { break }
        $liste.Add([byte]$wert)
        $pos = $m.Index + $m.Length
    }
    return ,$liste.ToArray()
}

function Get-ProjektEntpackt {
    param([AllowNull()][byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -lt 18) { return $null }
    $ein = New-Object System.IO.MemoryStream(, $Bytes)
    $gz = New-Object System.IO.Compression.GZipStream($ein, [System.IO.Compression.CompressionMode]::Decompress)
    $aus = New-Object System.IO.MemoryStream
    try {
        $puffer = [byte[]]::new(65536)
        while ($aus.Length -lt 1MB) {
            $n = 0
            try { $n = $gz.Read($puffer, 0, $puffer.Length) } catch { $n = 0 }
            if ($n -le 0) { break }
            $aus.Write($puffer, 0, $n)
        }
        if ($aus.Length -eq 0) { return $null }
        return ,$aus.ToArray()
    } finally {
        $gz.Dispose(); $ein.Dispose(); $aus.Dispose()
    }
}

function Get-ProjektBytesAlsText {
    param([AllowNull()][byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -lt 8) { return $null }
    $probe = [Math]::Min($Bytes.Length, 4000)
    $nullen = 0; $druckbar = 0
    for ($i = 0; $i -lt $probe; $i++) {
        $b = $Bytes[$i]
        if ($b -eq 0) { $nullen++ }
        elseif (($b -ge 32 -and $b -lt 127) -or $b -eq 9 -or $b -eq 10 -or $b -eq 13 -or $b -ge 0xC2) { $druckbar++ }
    }
    if ($nullen -ge ($probe * 0.4) -and ($druckbar + $nullen) -ge ($probe * 0.9)) { return [System.Text.Encoding]::Unicode.GetString($Bytes) }
    if ($nullen -eq 0 -and $druckbar -ge ($probe * 0.9)) { return [System.Text.Encoding]::UTF8.GetString($Bytes) }
    return $null
}

function Get-ProjektBlobInhalt {
    param([AllowNull()][byte[]]$Bytes, [int]$Tiefe = 0)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $erg = @{ Pe = $null; Text = $null }
    if ($null -eq $Bytes) { return $erg }
    $erg.Pe = Get-ProjektPeArt -Bytes $Bytes
    if ($null -ne $erg.Pe) { return $erg }
    if ($Bytes.Length -ge 18 -and $Bytes[0] -eq 0x1F -and $Bytes[1] -eq 0x8B -and $Tiefe -lt 2) {
        return (Get-ProjektBlobInhalt -Bytes (Get-ProjektEntpackt -Bytes $Bytes) -Tiefe ($Tiefe + 1))
    }
    $text = Get-ProjektBytesAlsText -Bytes $Bytes
    if ($null -ne $text -and $Tiefe -lt 2) {
        $kern = $text.Trim()
        if ($kern.Length -ge 64 -and $Mu.NurBase64.IsMatch($kern)) {
            $innen = Get-ProjektBlobInhalt -Bytes (Get-ProjektB64Bytes $kern) -Tiefe ($Tiefe + 1)
            if ($null -ne $innen.Pe -or $null -ne $innen.Text) { return $innen }
        }
    }
    $erg.Text = $text
    return $erg
}

function Find-ProjektKodiert {
    param([Parameter(Mandatory = $true)][hashtable]$D, [string]$Gruppe = 'Allgemein')
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    $ord = [System.StringComparison]::Ordinal
    $kand = [System.Collections.Generic.List[object]]::new()
    if ($t.IndexOf('TV', $ord) -ge 0) {
        foreach ($m in $Mu.B64Pe.Matches($t)) {
            $inh = Get-ProjektBlobInhalt -Bytes (Get-ProjektB64Bytes $m.Value)
            if ($null -ne $inh.Pe) { $kand.Add(@{ Index = $m.Index; Laenge = $m.Length; Art = 'Base64'; Pe = $inh.Pe; Text = $null; Probe = $m.Value }) }
            if ($kand.Count -ge 10) { break }
        }
    }
    if ($t.IndexOf('VT', $ord) -ge 0 -and ($t.IndexOf('qVT', $ord) -ge 0 -or $t.IndexOf('pVT', $ord) -ge 0 -or $t.IndexOf('oVT', $ord) -ge 0 -or $t.IndexOf('rVT', $ord) -ge 0)) {
        foreach ($m in $Mu.B64PeRueck.Matches($t)) {
            $z = $m.Value.ToCharArray(); [Array]::Reverse($z)
            $inh = Get-ProjektBlobInhalt -Bytes (Get-ProjektB64Bytes ([string]::new($z)))
            if ($null -ne $inh.Pe) { $kand.Add(@{ Index = $m.Index; Laenge = $m.Length; Art = 'Base64 (rueckwaerts geschrieben)'; Pe = $inh.Pe; Text = $null; Probe = $m.Value }) }
            if ($kand.Count -ge 10) { break }
        }
    }
    if ($t.IndexOf('5a', $ord) -ge 0 -or $t.IndexOf('5A', $ord) -ge 0) {
        foreach ($m in $Mu.HexPe.Matches($t)) {
            $pe = Get-ProjektPeArt -Bytes (Get-ProjektHexBytes $m.Value)
            if ($null -ne $pe) { $kand.Add(@{ Index = $m.Index; Laenge = $m.Length; Art = 'Hex'; Pe = $pe; Text = $null; Probe = $m.Value }) }
            if ($kand.Count -ge 10) { break }
        }
    }
    $zahlen = [System.Collections.Generic.List[object]]::new()
    if ($t.IndexOf('77', $ord) -ge 0) { foreach ($m in $Mu.ZahlenListe77.Matches($t)) { $zahlen.Add($m) } }
    if ($t.IndexOf('x4', $ord) -ge 0 -or $t.IndexOf('X4', $ord) -ge 0) {
        $n77 = $zahlen.Count
        foreach ($m in $Mu.ZahlenListe0x.Matches($t)) { $zahlen.Add($m) }
        if ($n77 -gt 0 -and $zahlen.Count -gt $n77) { $zahlen.Sort([System.Comparison[object]]{ param($x, $y) return $x.Index.CompareTo($y.Index) }) }
    }
    if ($zahlen.Count -gt 0) {
        foreach ($m in $zahlen) {
            $bytes = Get-ProjektZahlenBytes -Text $t -Start $m.Index
            $pe = Get-ProjektPeArt -Bytes $bytes
            if ($null -ne $pe) {
                $voll = $Mu.ZahlenFolge.Match($t, $m.Index)
                $laenge = $m.Length; if ($voll.Success -and $voll.Length -gt $laenge) { $laenge = $voll.Length }
                $kand.Add(@{ Index = $m.Index; Laenge = $laenge; Art = 'Zahlenliste'; Pe = $pe; Text = $null; Probe = $m.Value })
            }
            if ($kand.Count -ge 10) { break }
        }
    }
    if ($t.IndexOf('\x4', $ord) -ge 0 -or $t.IndexOf('\X4', $ord) -ge 0) {
        foreach ($m in $Mu.EscapeMz.Matches($t)) {
            $pe = Get-ProjektPeArt -Bytes (Get-ProjektZahlenBytes -Text $t -Start $m.Index -Escape)
            if ($null -ne $pe) { $kand.Add(@{ Index = $m.Index; Laenge = $m.Length; Art = 'Escape-Folge (\x..)'; Pe = $pe; Text = $null; Probe = $m.Value }) }
            if ($kand.Count -ge 10) { break }
        }
    }
    if ($t.IndexOf('H4sI', $ord) -ge 0) {
        foreach ($m in $Mu.Gzip.Matches($t)) {
            $inh = Get-ProjektBlobInhalt -Bytes (Get-ProjektB64Bytes $m.Value)
            if ($null -ne $inh.Pe -or $null -ne $inh.Text) { $kand.Add(@{ Index = $m.Index; Laenge = $m.Length; Art = 'gzip + Base64'; Pe = $inh.Pe; Text = $inh.Text; Probe = $m.Value }) }
            if ($kand.Count -ge 10) { break }
        }
    }
    $literale = 0
    foreach ($m in $Mu.B64Literal.Matches($t)) {
        $literale++
        if ($literale -gt 20 -or $kand.Count -ge 10) { break }
        $g = $m.Groups[2]
        if ($g.Value.StartsWith('TV', $ord) -or $g.Value.StartsWith('H4sI', $ord)) { continue }
        $inh = Get-ProjektBlobInhalt -Bytes (Get-ProjektB64Bytes $g.Value)
        if ($null -ne $inh.Pe -or $null -ne $inh.Text) { $kand.Add(@{ Index = $g.Index; Laenge = $g.Length; Art = 'Base64'; Pe = $inh.Pe; Text = $inh.Text; Probe = $g.Value }) }
    }
    if ($kand.Count -eq 0) { return }

    $istSkript = ([string]::Equals($D.Art, 'Skript', [System.StringComparison]::OrdinalIgnoreCase))
    $istDaten = $Mu.DatenEndungen.Contains([string]$D.Endung)
    $belegt = [System.Collections.Generic.List[object]]::new()
    foreach ($k in $kand) {
        $ueberlappt = $false
        foreach ($b in $belegt) { if ($k.Index -lt ($b[1]) -and ($k.Index + $k.Laenge) -gt $b[0]) { $ueberlappt = $true; break } }
        if ($ueberlappt) { continue }
        $schwere = $null; $bw = $null; $beschr = $null; $nachher = $null
        $vonZ = Get-ProjektZeileAusIndex -D $D -Index $k.Index
        $bisZ = Get-ProjektZeileAusIndex -D $D -Index ($k.Index + $k.Laenge - 1)
        if ($null -ne $k.Pe) {
            $schwere = 'Kritisch'
            $bw = @{ Punkte = 80; Indikatoren = @('programm-kodiert') }
            $beschr = 'Ab Zeile ' + $vonZ + ' steht ein kodierter Block (' + $k.Art + ', ' + $k.Laenge + ' Zeichen). Dekodiert ist das ein Windows-Programm (EXE/DLL). So werden Schadprogramme in harmlos aussehenden Dateien versteckt und beim Ausfuehren abgelegt oder direkt geladen.'
            if ([string]::Equals($k.Art, 'Zahlenliste', [System.StringComparison]::OrdinalIgnoreCase) -and -not $istSkript) {
                $schwere = 'Hoch'
                $beschr += ' Bei Injektoren und Loadern kann das gewollt sein - pruefe, ob du diesem Projekt vertraust.'
            }
            $nachher = 'Windows-Programm (' + $k.Pe + ')'
        } else {
            $bw = Get-ProjektBewertung -Text $k.Text -Gruppe 'Befehl'
            $schwere = Get-ProjektStufe -Punkte $bw.Punkte
            if ($null -eq $schwere) { continue }
            if ([string]::Equals($schwere, 'Mittel', [System.StringComparison]::OrdinalIgnoreCase)) { $schwere = 'Hoch' }
            $beschr = 'Ab Zeile ' + $vonZ + ' steht ein kodierter Block (' + $k.Art + ', ' + $k.Laenge + ' Zeichen). Dekodiert enthaelt er Befehle: ' + $bw.Beschreibung + '. Versteckte Befehle in kodierter Form sind ein typisches Zeichen fuer Schadcode.'
            $nachher = $k.Text
        }
        [void]$belegt.Add(@($k.Index, ($k.Index + $k.Laenge)))
        $probe = $k.Probe; if ($probe.Length -gt 60) { $probe = $probe.Substring(0, 60) + '...' }
        $wert = $k.Art + ' (' + $k.Laenge + ' Zeichen): ' + $probe + ' -> dekodiert: ' + $nachher
        $zeilen = [System.Collections.Generic.List[int]]::new()
        for ($z = $vonZ; $z -le $bisZ; $z++) { $zeilen.Add($z) }
        $aktion = $null
        if ($istSkript) { $aktion = Get-ProjektAktionDatei -D $D }
        elseif (-not $istDaten) { $aktion = Get-ProjektAktionZeilen -D $D -Zeilen $zeilen.ToArray() }
        $empf = 'Die Datei nicht ausfuehren und das Projekt nicht bauen. '
        if ($istSkript) { $empf += 'Skript in Quarantaene verschieben.' }
        elseif ($null -ne $aktion) { $empf += 'Den Block mit der Bereinigung entfernen (die Datei wird vorher gesichert) oder das Projekt loeschen, wenn du der Quelle nicht vertraust.' }
        else { $empf += 'Den Block von Hand pruefen oder das Projekt loeschen, wenn du der Quelle nicht vertraust.' }
        Get-ProjektRoh -D $D -Kategorie 'Kodierter Blob' -Schwere $schwere -Titel 'Kodierter Block mit verstecktem Inhalt' -Beschreibung $beschr -Wert $wert `
            -Empfehlung $empf -Aktion $aktion -Name $D.Name -Zeile $vonZ -Bewertung $bw -Abdecken $zeilen.ToArray()
    }
}

function Get-ProjektXmlAnalyse {
    param([Parameter(Mandatory = $true)][string]$Text)
    $einst = New-Object System.Xml.XmlReaderSettings
    $einst.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $einst.XmlResolver = $null
    $doc = New-Object System.Xml.XmlDocument
    $doc.PreserveWhitespace = $true
    $doc.XmlResolver = $null
    $sr = New-Object System.IO.StringReader($Text)
    $xr = [System.Xml.XmlReader]::Create($sr, $einst)
    try { $doc.Load($xr) } finally { $xr.Dispose(); $sr.Dispose() }
    $positionen = [System.Collections.Generic.List[object]]::new()
    $stapel = [System.Collections.Generic.Stack[object]]::new()
    $sr = New-Object System.IO.StringReader($Text)
    $xr = [System.Xml.XmlReader]::Create($sr, $einst)
    try {
        $li = [System.Xml.IXmlLineInfo]$xr
        while ($xr.Read()) {
            if ($xr.NodeType -eq [System.Xml.XmlNodeType]::Element) {
                $e = @{ Z = $li.LineNumber; S = $li.LinePosition; Leer = $xr.IsEmptyElement; EZ = 0; ES = 0 }
                $positionen.Add($e)
                if (-not $xr.IsEmptyElement) { $stapel.Push($e) }
            } elseif ($xr.NodeType -eq [System.Xml.XmlNodeType]::EndElement) {
                if ($stapel.Count -gt 0) { $e = $stapel.Pop(); $e.EZ = $li.LineNumber; $e.ES = $li.LinePosition }
            }
        }
    } finally { $xr.Dispose(); $sr.Dispose() }
    $ns = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
    $ns.AddNamespace('msb', $script:ProjektMsBuildNs)
    $alle = $doc.SelectNodes('//*')
    if ($alle.Count -ne $positionen.Count) { return $null }
    return @{ Doc = $doc; Ns = $ns; Alle = $alle; Pos = $positionen }
}

function Get-ProjektXmlIndex {
    param([Parameter(Mandatory = $true)][hashtable]$X, [System.Xml.XmlNode]$Knoten, [int]$Ab = 0)
    for ($j = [Math]::Max(0, $Ab); $j -lt $X.Alle.Count; $j++) { if ([object]::ReferenceEquals($X.Alle[$j], $Knoten)) { return $j } }
    return -1
}

function Get-ProjektTagEnde {
    param([string]$Text, [int]$Start)
    $zeichen = [char[]]@([char]'"', [char]"'", [char]'>')
    $i = $Start + 1
    while ($i -lt $Text.Length) {
        $j = $Text.IndexOfAny($zeichen, $i)
        if ($j -lt 0) { return -1 }
        $c = $Text[$j]
        if ($c -eq [char]'>') { return ($j + 1) }
        $k = $Text.IndexOf($c, $j + 1)
        if ($k -lt 0) { return -1 }
        $i = $k + 1
    }
    return -1
}

function Get-ProjektXmlBereich {
    param([Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][hashtable]$P)
    $s = Get-ProjektZeilenStarts -D $D
    $t = [string]$D.Text
    if ($P.Z -lt 1 -or $P.Z -gt $s.Count) { return $null }
    $start = $s[$P.Z - 1] + $P.S - 2
    if ($start -lt 0 -or $start -ge $t.Length -or $t[$start] -ne [char]'<') { return $null }
    $tagEnde = Get-ProjektTagEnde -Text $t -Start $start
    if ($tagEnde -lt 0) { return $null }
    if ($P.Leer) { return @{ Start = $start; StartTagEnde = $tagEnde; EndTagStart = $tagEnde; Ende = $tagEnde } }
    if ($P.EZ -lt 1 -or $P.EZ -gt $s.Count) { return $null }
    $endStart = $s[$P.EZ - 1] + $P.ES - 3
    if ($endStart -lt 0 -or ($endStart + 1) -ge $t.Length -or $t[$endStart] -ne [char]'<' -or $t[$endStart + 1] -ne [char]'/') { return $null }
    $ende = $t.IndexOf([char]'>', $endStart)
    if ($ende -lt 0) { return $null }
    return @{ Start = $start; StartTagEnde = $tagEnde; EndTagStart = $endStart; Ende = ($ende + 1) }
}

function Get-ProjektXPath {
    param([Parameter(Mandatory = $true)][System.Xml.XmlNode]$Knoten)
    $teile = [System.Collections.Generic.List[string]]::new()
    $k = $Knoten
    while ($null -ne $k -and $k.NodeType -eq [System.Xml.XmlNodeType]::Element) {
        $lokal = $k.LocalName
        $uri = $k.NamespaceURI
        $teilName = $lokal
        if ([string]::Equals($uri, $script:ProjektMsBuildNs, [System.StringComparison]::Ordinal)) { $teilName = 'msb:' + $lokal }
        elseif (-not [string]::IsNullOrEmpty($uri)) { $teilName = "*[local-name()='" + $lokal + "']" }
        $nr = 0; $gleich = 0
        $eltern = $k.ParentNode
        if ($null -ne $eltern) {
            foreach ($g in $eltern.ChildNodes) {
                if ($g.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
                if ([string]::Equals($g.LocalName, $lokal, [System.StringComparison]::Ordinal) -and [string]::Equals($g.NamespaceURI, $uri, [System.StringComparison]::Ordinal)) {
                    $gleich++
                    if ([object]::ReferenceEquals($g, $k)) { $nr = $gleich }
                }
            }
        }
        if ($gleich -gt 1) { $teilName = [string]$teilName + '[' + $nr + ']' }
        $teile.Insert(0, $teilName)
        $k = $k.ParentNode
    }
    return ('/' + ($teile -join '/'))
}

function Get-ProjektXmlAusschnitt {
    param([Parameter(Mandatory = $true)][System.Xml.XmlNode]$Knoten, [AllowNull()][string]$Attribut)
    if (-not [string]::IsNullOrEmpty($Attribut)) { return (Get-ProjektAusschnitt ([string]$Knoten.GetAttribute($Attribut))) }
    if ([string]::Equals($Knoten.LocalName, 'Exec', [System.StringComparison]::OrdinalIgnoreCase)) { return (Get-ProjektAusschnitt ([string]$Knoten.GetAttribute('Command'))) }
    return (Get-ProjektAusschnitt ([string]$Knoten.InnerText))
}

function Get-ProjektXmlAttributRoh {
    param([Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][hashtable]$X, [int]$Index, [Parameter(Mandatory = $true)][string]$Attribut)
    if ($Index -lt 0 -or $Index -ge $X.Pos.Count) { return $null }
    $bereich = Get-ProjektXmlBereich -D $D -P $X.Pos[$Index]
    if ($null -eq $bereich) { return $null }
    $tag = ([string]$D.Text).Substring($bereich.Start, $bereich.StartTagEnde - $bereich.Start)
    $m = [System.Text.RegularExpressions.Regex]::Match($tag, ('\s' + [System.Text.RegularExpressions.Regex]::Escape($Attribut) + '\s*=\s*(?:"([^"]*)"|''([^'']*)'')'),
        [System.Text.RegularExpressions.RegexOptions]::None, $script:WaechterRegexZeitlimit)
    if (-not $m.Success) { return $null }
    if ($m.Groups[1].Success) { return $m.Groups[1].Value }
    return $m.Groups[2].Value
}

function Find-ProjektReferenzen {
    param([AllowNull()][hashtable]$Z, [AllowNull()][string]$Text)
    if ($null -eq $Z -or [string]::IsNullOrEmpty($Text)) { return }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $n = 0
    foreach ($m in $Mu.Referenz.Matches($Text)) {
        [void]$Z.Referenzen.Add($m.Groups[1].Value.ToLowerInvariant())
        $n++
        if ($n -ge 200) { break }
    }
}

function Test-ProjektTreiberProjekt {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $t = [string]$D.Text
    $ci = [System.StringComparison]::OrdinalIgnoreCase
    if ($t.IndexOf('Driver', $ci) -lt 0) { return $false }
    $x = $null
    try { $x = Get-ProjektXmlAnalyse -Text $t } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $x = $null }
    if ($null -eq $x) { return $false }
    $o = [System.StringComparison]::Ordinal
    foreach ($e in $x.Alle) {
        $ln = [string]$e.LocalName
        $istTyp = [string]::Equals($ln, 'ConfigurationType', $o)
        if (-not $istTyp -and -not [string]::Equals($ln, 'PlatformToolset', $o)) { continue }
        $wert = ([string]$e.InnerText).Trim($script:WaechterAsciiLeerraum)
        if ($istTyp -and [string]::Equals($wert, 'Driver', $ci)) { return $true }
        if (-not $istTyp -and $wert.StartsWith('WindowsKernelModeDriver', $ci)) { return $true }
    }
    return $false
}

function Get-ProjektWdkTreiberProjekt {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][System.IO.FileInfo]$F, [AllowNull()][object]$Sig)
    if ($null -eq $Sig -or $Z.TreiberOrdner.Count -eq 0) { return $null }
    $o = [System.StringComparison]::Ordinal
    $ci = [System.StringComparison]::OrdinalIgnoreCase
    if (-not [string]::Equals([string]$F.Extension, '.sys', $ci)) { return $null }
    $st = [string]$Sig.Status
    if (-not ([string]::Equals($st, 'Ungueltig', $o) -or [string]::Equals($st, 'NichtVertrauenswuerdig', $o))) { return $null }
    $sub = [string]$Sig.Signierer
    if ($sub.Length -eq 0 -or -not [string]::Equals($sub, [string]$Sig.Aussteller, $o)) { return $null }
    if (-not ([string]$Sig.SigniererCN).StartsWith('WDKTestCert ', $o)) { return $null }
    $pfad = [string]$F.FullName
    foreach ($ordner in $Z.TreiberOrdner) {
        $basis = ([string]$ordner).TrimEnd([char]'\')
        $eltern = $null
        $i = $basis.LastIndexOf([char]'\')
        if ($i -gt 2) { $eltern = $basis.Substring(0, $i) }
        foreach ($b in @($basis, $eltern)) {
            if ([string]::IsNullOrEmpty($b)) { continue }
            foreach ($a in $script:ProjektWdkAusgabe) { if ($pfad.StartsWith($b + '\' + $a + '\', $ci)) { return [string]$ordner } }
        }
    }
    return $null
}

function Find-ProjektMsBuild {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    if (-not $Mu.MsBuildVorfilter.IsMatch($t)) { return }
    $x = $null
    $lesefehler = $null
    try { $x = Get-ProjektXmlAnalyse -Text $t } catch { $lesefehler = $_; $x = $null }
    if ($null -eq $x) {
        if ($null -eq $lesefehler) { $lesefehler = 'Die XML-Struktur ist nicht eindeutig lesbar.' }
        if ($null -ne $Z) { Write-ProjektElementFehler -Z $Z -Pruefung 'MSBuild-Datei lesen (C1)' -Pfad ([string]$D.Pfad) -Fehler $lesefehler }
        return
    }
    $alle = $x.Alle
    $polsterTreffer = Get-ProjektTreffer 'leerraum-polster' 30 'Befehl ist hinter langem Leerraum versteckt' $null
    for ($i = 0; $i -lt $alle.Count; $i++) {
        $e = $alle[$i]
        $ln = $e.LocalName
        $ziel = $null; $text = $null; $modus = 'ElementEntfernen'; $kat = 'MSBuild-Aufgabe'; $titel = $null; $gruppe = 'Befehl'
        $zusatz = [System.Collections.Generic.List[object]]::new()
        if ([string]::Equals($ln, 'PreBuildEvent', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($ln, 'PostBuildEvent', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($ln, 'PreLinkEvent', [System.StringComparison]::OrdinalIgnoreCase)) {
            $ziel = $e
            foreach ($c in $e.ChildNodes) { if ($c.NodeType -eq [System.Xml.XmlNodeType]::Element -and [string]::Equals($c.LocalName, 'Command', [System.StringComparison]::OrdinalIgnoreCase)) { $ziel = $c; break } }
            $hatKinder = $false
            if ([object]::ReferenceEquals($ziel, $e)) { foreach ($c in $e.ChildNodes) { if ($c.NodeType -eq [System.Xml.XmlNodeType]::Element) { $hatKinder = $true; break } } }
            if ($hatKinder) { continue }
            $text = [string]$ziel.InnerText; $modus = 'InhaltLeeren'; $kat = 'Build-Ereignis'
            $titel = 'Befehl beim Bauen (' + $ln + ')'
        } elseif ([string]::Equals($ln, 'Command', [System.StringComparison]::OrdinalIgnoreCase) -and $null -ne $e.ParentNode -and ([string]::Equals($e.ParentNode.LocalName, 'CustomBuildStep', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($e.ParentNode.LocalName, 'CustomBuild', [System.StringComparison]::OrdinalIgnoreCase))) {
            $ziel = $e; $text = [string]$e.InnerText; $modus = 'InhaltLeeren'; $kat = 'Build-Ereignis'
            $titel = 'Eigener Build-Schritt (' + $e.ParentNode.LocalName + ')'
        } elseif ([string]::Equals($ln, 'Exec', [System.StringComparison]::OrdinalIgnoreCase)) {
            $ziel = $e; $text = [string]$e.GetAttribute('Command'); $titel = 'Exec-Befehl beim Bauen'
            $eltern = $e.ParentNode
            if ($null -ne $eltern -and [string]::Equals($eltern.LocalName, 'Target', [System.StringComparison]::OrdinalIgnoreCase)) {
                foreach ($c in $eltern.ChildNodes) {
                    if ($c.NodeType -eq [System.Xml.XmlNodeType]::Element -and [string]::Equals($c.LocalName, 'DownloadFile', [System.StringComparison]::OrdinalIgnoreCase)) {
                        $zusatz.Add((Get-ProjektTreffer 'msbuild-download' 25 'laedt im selben Build-Ziel eine Datei aus dem Internet (DownloadFile)' ([string]$c.GetAttribute('SourceUrl'))))
                        break
                    }
                }
            }
        } elseif ([string]::Equals($ln, 'UsingTask', [System.StringComparison]::OrdinalIgnoreCase)) {
            $code = $null
            foreach ($c in $e.GetElementsByTagName('*')) { if ([string]::Equals($c.LocalName, 'Code', [System.StringComparison]::OrdinalIgnoreCase)) { $code = $c; break } }
            if ($null -eq $code) { continue }
            $ziel = $e; $text = [string]$code.InnerText; $gruppe = 'CSharp'; $titel = 'Eingebetteter C#-Code (UsingTask)'
        } else {
            $hatKinder = $false
            foreach ($c in $e.ChildNodes) { if ($c.NodeType -eq [System.Xml.XmlNodeType]::Element) { $hatKinder = $true; break } }
            if ($hatKinder) { continue }
            if ($null -ne $e.ParentNode -and $Mu.BuildEreignisEltern.Contains([string]$e.ParentNode.LocalName)) { continue }
            $inhalt = [string]$e.InnerText
            if ($inhalt.IndexOf('$([', [System.StringComparison]::Ordinal) -lt 0) { continue }
            $m = $Mu.MsBuildFunktion.Match($inhalt)
            if (-not $m.Success) { continue }
            $ziel = $e; $text = $inhalt; $titel = 'Gefaehrliche Eigenschaftsfunktion (' + $ln + ')'
            $zusatz.Add((Get-ProjektTreffer 'msbuild-eigenschaftsfunktion' 30 'ruft beim Laden des Projekts .NET-Funktionen auf, die schreiben, starten oder dekodieren' $m.Value))
        }
        if ([string]::IsNullOrWhiteSpace($text)) { continue }
        Find-ProjektReferenzen -Z $Z -Text $text
        $polsterText = $text
        $anzeige = $text
        if ([string]::Equals($ln, 'Exec', [System.StringComparison]::OrdinalIgnoreCase)) {
            $roh = Get-ProjektXmlAttributRoh -D $D -X $x -Index $i -Attribut 'Command'
            if ($null -ne $roh) { $polsterText = $roh; $anzeige = [System.Net.WebUtility]::HtmlDecode($roh) }
        }
        $pm = $Mu.Polster.Match($polsterText)
        while ($pm.Success) {
            if ((Get-ProjektLeerraumBreite $pm.Value) -ge $script:ProjektPolsterBreite) { $zusatz.Add($polsterTreffer); break }
            $pm = $pm.NextMatch()
        }
        $b = Get-ProjektBewertung -Text $text -Gruppe $gruppe -Zusatz $zusatz.ToArray()
        if ($b.Punkte -lt 25) { continue }
        $schwere = 'Hoch'; if ($b.Punkte -ge 50) { $schwere = 'Kritisch' }
        $zi = $i
        if (-not [object]::ReferenceEquals($ziel, $e)) { $zi = Get-ProjektXmlIndex -X $x -Knoten $ziel -Ab $i }
        if ($zi -lt 0) { continue }
        $p = $x.Pos[$zi]
        $bisZ = $p.Z; if ($p.EZ -gt $p.Z) { $bisZ = $p.EZ }
        $zeilen = [System.Collections.Generic.List[int]]::new()
        for ($zz = $p.Z; $zz -le $bisZ; $zz++) { $zeilen.Add($zz) }
        $aktion = $null
        $hash = Get-ProjektInhaltHash -D $D
        if ($hash) {
            $det = @{ DateiHash = $hash; Zeile = $p.Z; Ausschnitt = (Get-ProjektXmlAusschnitt -Knoten $ziel); XPath = (Get-ProjektXPath -Knoten $ziel); Modus = $modus }
            $aktion = New-WaechterAktion -Typ DateiBereinigen -Pfad $D.Pfad -Methode XmlElement -Details $det
        }
        $beschr = 'Diese Projektdatei enthaelt einen Befehl, den Visual Studio beim Bauen automatisch ausfuehrt (' + $ln + '). Auffaellig: ' + $b.Beschreibung + '.'
        if ([string]::Equals($gruppe, 'CSharp', [System.StringComparison]::OrdinalIgnoreCase)) { $beschr = 'Diese Projektdatei enthaelt eingebetteten C#-Code (UsingTask), der beim Bauen uebersetzt und ausgefuehrt werden kann. Auffaellig: ' + $b.Beschreibung + '.' }
        Get-ProjektRoh -D $D -Kategorie $kat -Schwere $schwere -Titel $titel -Beschreibung $beschr -Wert ([string](Get-ProjektSichtbar $anzeige.TrimEnd())).Trim() `
            -Empfehlung 'Projekt nicht bauen. Den Befehl mit der Bereinigung entfernen (die Datei wird vorher gesichert) oder das Projekt loeschen, wenn du der Quelle nicht vertraust.' `
            -Aktion $aktion -Name $ln -Zeile $p.Z -Bewertung $b -Abdecken $zeilen.ToArray()
    }
}

function Get-ProjektJsonTokens {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $liste = [System.Collections.Generic.List[object]]::new()
    $pos = 0
    $n = $Text.Length
    while ($pos -lt $n) {
        $m = $Mu.JsonToken.Match($Text, $pos)
        if (-not $m.Success -or $m.Length -eq 0) { throw ('JSON: unerwartetes Zeichen an Position ' + $pos) }
        $pos += $m.Length
        if ($m.Groups['ws'].Success -or $m.Groups['lk'].Success -or $m.Groups['bk'].Success) { continue }
        $typ = 'p'
        if ($m.Groups['s'].Success) { $typ = 's' } elseif ($m.Groups['n'].Success) { $typ = 'n' } elseif ($m.Groups['l'].Success) { $typ = 'l' }
        $liste.Add(@{ T = $typ; S = $m.Index; E = ($m.Index + $m.Length); W = $m.Value })
    }
    return ,$liste
}

function Get-ProjektJsonText {
    param([Parameter(Mandatory = $true)][string]$Roh)
    $innen = $Roh.Substring(1, $Roh.Length - 2)
    if ($innen.IndexOf([char]'\') -lt 0) { return $innen }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    return $Mu.JsonEscape.Replace($innen, $Mu.JsonEscapeAuswerter)
}

function Get-ProjektJsonWert {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [int]$Tiefe = 0)
    if ($Tiefe -gt 200) { throw 'JSON: zu tief verschachtelt' }
    $tok = $Z.Tok
    if ($Z.I -ge $tok.Count) { throw 'JSON: unerwartetes Ende' }
    $t = $tok[$Z.I]
    if ([string]::Equals($t.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { $Z.I++; return @{ T = 's'; S = $t.S; E = $t.E; W = (Get-ProjektJsonText $t.W); K = $null } }
    if ([string]::Equals($t.T, 'n', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($t.T, 'l', [System.StringComparison]::OrdinalIgnoreCase)) { $Z.I++; return @{ T = 'n'; S = $t.S; E = $t.E; W = $t.W; K = $null } }
    $istObjekt = ([string]::Equals($t.W, '{', [System.StringComparison]::OrdinalIgnoreCase))
    if (-not $istObjekt -and -not [string]::Equals($t.W, '[', [System.StringComparison]::OrdinalIgnoreCase)) { throw ('JSON: unerwartetes Zeichen an Position ' + $t.S) }
    $ende = ']'; $typ = 'a'
    if ($istObjekt) { $ende = '}'; $typ = 'o' }
    $Z.I++
    $knoten = @{ T = $typ; S = $t.S; E = -1; W = $null; K = ([System.Collections.Generic.List[object]]::new()) }
    while ($true) {
        if ($Z.I -ge $tok.Count) { throw ('JSON: ' + $ende + ' fehlt') }
        $t2 = $tok[$Z.I]
        if ([string]::Equals($t2.T, 'p', [System.StringComparison]::OrdinalIgnoreCase) -and $t2.W -eq $ende) { $knoten.E = $t2.E; $Z.I++; break }
        $eintrag = $null
        if ($istObjekt) {
            if (-not [string]::Equals($t2.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { throw ('JSON: Schluessel erwartet an Position ' + $t2.S) }
            $Z.I++
            if ($Z.I -ge $tok.Count -or -not [string]::Equals($tok[$Z.I].T, 'p', [System.StringComparison]::OrdinalIgnoreCase) -or -not [string]::Equals($tok[$Z.I].W, ':', [System.StringComparison]::OrdinalIgnoreCase)) { throw ('JSON: Doppelpunkt fehlt nach Position ' + $t2.S) }
            $Z.I++
            $wert = Get-ProjektJsonWert -Z $Z -Tiefe ($Tiefe + 1)
            $eintrag = @{ Name = (Get-ProjektJsonText $t2.W); NS = $t2.S; V = $wert; Komma = -1 }
        } else {
            $wert = Get-ProjektJsonWert -Z $Z -Tiefe ($Tiefe + 1)
            $eintrag = @{ Name = $null; NS = $wert.S; V = $wert; Komma = -1 }
        }
        $knoten.K.Add($eintrag)
        if ($Z.I -lt $tok.Count -and [string]::Equals($tok[$Z.I].T, 'p', [System.StringComparison]::OrdinalIgnoreCase) -and [string]::Equals($tok[$Z.I].W, ',', [System.StringComparison]::OrdinalIgnoreCase)) { $eintrag.Komma = $tok[$Z.I].S; $Z.I++ }
        elseif ($Z.I -lt $tok.Count -and -not ([string]::Equals($tok[$Z.I].T, 'p', [System.StringComparison]::OrdinalIgnoreCase) -and $tok[$Z.I].W -eq $ende)) { throw ('JSON: Komma oder ' + $ende + ' erwartet an Position ' + $tok[$Z.I].S) }
    }
    return $knoten
}

function Get-ProjektJsonBaum {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $z = @{ Tok = (Get-ProjektJsonTokens -Text $Text); I = 0 }
    if ($z.Tok.Count -eq 0) { throw 'JSON: leer' }
    $wurzel = Get-ProjektJsonWert -Z $z -Tiefe 0
    if ($z.I -ne $z.Tok.Count) { throw 'JSON: weiterer Text nach dem Ende' }
    return $wurzel
}

function Test-ProjektJsonStreng {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    if ($null -eq $script:ProjektJsonLeser) {
        Add-Type -AssemblyName 'System.Web.Extensions' -ErrorAction Stop
        $leser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
        $leser.MaxJsonLength = [int]::MaxValue
        $leser.RecursionLimit = 1000
        $script:ProjektJsonLeser = $leser
    }
    $null = $script:ProjektJsonLeser.DeserializeObject($Text)
}

function Get-ProjektJsonStreng {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $tok = Get-ProjektJsonTokens -Text $Text
    $sb = New-Object System.Text.StringBuilder ($Text.Length)
    for ($i = 0; $i -lt $tok.Count; $i++) {
        $t = $tok[$i]
        if ([string]::Equals($t.T, 'p', [System.StringComparison]::OrdinalIgnoreCase) -and [string]::Equals($t.W, ',', [System.StringComparison]::OrdinalIgnoreCase) -and ($i + 1) -lt $tok.Count -and [string]::Equals($tok[$i + 1].T, 'p', [System.StringComparison]::OrdinalIgnoreCase) -and ([string]::Equals($tok[$i + 1].W, '}', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($tok[$i + 1].W, ']', [System.StringComparison]::OrdinalIgnoreCase))) { continue }
        [void]$sb.Append($t.W)
        [void]$sb.Append(' ')
    }
    return $sb.ToString()
}

function Get-ProjektJsonFeld {
    param([AllowNull()][hashtable]$Knoten, [Parameter(Mandatory = $true)][string]$Name)
    $e = Get-ProjektJsonEintrag -Knoten $Knoten -Name $Name
    if ($null -eq $e) { return $null }
    return $e.V
}

function Get-ProjektJsonEintrag {
    param([AllowNull()][hashtable]$Knoten, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Knoten -or -not [string]::Equals($Knoten.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    for ($i = $Knoten.K.Count - 1; $i -ge 0; $i--) { if ([string]::Equals([string]$Knoten.K[$i].Name, $Name, [System.StringComparison]::Ordinal)) { return $Knoten.K[$i] } }
    return $null
}

function Get-ProjektJsonEintraegeOhneGross {
    param([AllowNull()][hashtable]$Knoten, [Parameter(Mandatory = $true)][string]$Name)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $Knoten -or -not [string]::Equals([string]$Knoten.T, 'o', [System.StringComparison]::Ordinal)) { return ,$liste }
    foreach ($e in $Knoten.K) { if ([string]::Equals([string]$e.Name, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { $liste.Add($e) } }
    return ,$liste
}

function Get-ProjektJsonFeldOhneGross {
    param([AllowNull()][hashtable]$Knoten, [Parameter(Mandatory = $true)][string]$Name)
    $alle = Get-ProjektJsonEintraegeOhneGross -Knoten $Knoten -Name $Name
    if ($alle.Count -eq 0) { return $null }
    return $alle[$alle.Count - 1].V
}

function Get-ProjektJsonTextWert {
    param([AllowNull()][hashtable]$Knoten)
    if ($null -eq $Knoten -or -not [string]::Equals($Knoten.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    return [string]$Knoten.W
}

function Get-ProjektJsonTexte {
    param([AllowNull()][hashtable]$Knoten, [System.Collections.Generic.List[string]]$Liste)
    if ($null -eq $Liste) { $Liste = [System.Collections.Generic.List[string]]::new() }
    if ($null -eq $Knoten -or $Liste.Count -ge 100) { return ,$Liste }
    if ([string]::Equals($Knoten.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { $Liste.Add([string]$Knoten.W) }
    elseif ([string]::Equals($Knoten.T, 'o', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Knoten.T, 'a', [System.StringComparison]::OrdinalIgnoreCase)) { foreach ($e in $Knoten.K) { [void](Get-ProjektJsonTexte -Knoten $e.V -Liste $Liste) } }
    return ,$Liste
}

function Get-ProjektJsonPfad {
    param([object[]]$Teile)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $sb = New-Object System.Text.StringBuilder
    foreach ($t in $Teile) {
        if ($t -is [int]) { [void]$sb.Append('[' + $t + ']'); continue }
        $s = [string]$t
        if ($Mu.JsonEinfacherName.IsMatch($s)) {
            if ($sb.Length -gt 0) { [void]$sb.Append('.') }
            [void]$sb.Append($s)
        } else {
            [void]$sb.Append("['" + $s.Replace('\', '\\').Replace("'", "\'") + "']")
        }
    }
    return $sb.ToString()
}

function Get-ProjektJsonPfadTeile {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $teile = [System.Collections.Generic.List[object]]::new()
    $i = 0
    $n = $Pfad.Length
    $trenner = [char[]]@([char]'.', [char]'[')
    while ($i -lt $n) {
        $c = $Pfad[$i]
        if ($c -eq [char]'.') {
            if ($teile.Count -eq 0 -or ($i + 1) -ge $n) { throw ('JsonPfad ungueltig: ' + $Pfad) }
            $i++
            continue
        }
        if ($c -eq [char]'[') {
            if (($i + 1) -lt $n -and $Pfad[$i + 1] -eq [char]"'") {
                $sb = New-Object System.Text.StringBuilder
                $j = $i + 2
                while ($j -lt $n) {
                    $d = $Pfad[$j]
                    if ($d -eq [char]'\' -and ($j + 1) -lt $n) { [void]$sb.Append($Pfad[$j + 1]); $j += 2; continue }
                    if ($d -eq [char]"'") { break }
                    [void]$sb.Append($d)
                    $j++
                }
                if (($j + 1) -ge $n -or $Pfad[$j + 1] -ne [char]']') { throw ('JsonPfad ungueltig: ' + $Pfad) }
                $teile.Add($sb.ToString())
                $i = $j + 2
                continue
            }
            $k = $Pfad.IndexOf([char]']', $i)
            if ($k -lt 0) { throw ('JsonPfad ungueltig: ' + $Pfad) }
            $zahl = $Pfad.Substring($i + 1, $k - $i - 1)
            $wert = 0
            if (-not [int]::TryParse($zahl, [ref]$wert) -or $wert -lt 0) { throw ('JsonPfad ungueltig: ' + $Pfad) }
            $teile.Add($wert)
            $i = $k + 1
            continue
        }
        $k = $Pfad.IndexOfAny($trenner, $i)
        if ($k -lt 0) { $k = $n }
        $teile.Add($Pfad.Substring($i, $k - $i))
        $i = $k
    }
    if ($teile.Count -eq 0) { throw ('JsonPfad leer: ' + $Pfad) }
    return ,$teile
}

function Get-ProjektJsonAufloesen {
    param([Parameter(Mandatory = $true)][hashtable]$Wurzel, [Parameter(Mandatory = $true)][object[]]$Teile)
    $k = $Wurzel; $eltern = $null; $idx = -1; $eintrag = $null
    foreach ($teil in $Teile) {
        if ($teil -is [int]) {
            if (-not [string]::Equals($k.T, 'a', [System.StringComparison]::OrdinalIgnoreCase) -or $teil -ge $k.K.Count) { return $null }
            $eltern = $k; $idx = $teil
        } else {
            if (-not [string]::Equals($k.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
            $idx = -1
            for ($j = $k.K.Count - 1; $j -ge 0; $j--) { if ([string]::Equals([string]$k.K[$j].Name, [string]$teil, [System.StringComparison]::Ordinal)) { $idx = $j; break } }
            if ($idx -lt 0) { return $null }
            $eltern = $k
        }
        $eintrag = $k.K[$idx]
        $k = $eintrag.V
    }
    return @{ Eltern = $eltern; Index = $idx; Eintrag = $eintrag; Knoten = $k }
}

function Get-ProjektAktionJson {
    param([Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][string]$JsonPfad,
        [ValidateSet('WertLeeren', 'EintragEntfernen')][string]$Modus = 'WertLeeren', [Parameter(Mandatory = $true)][hashtable]$Eintrag)
    $hash = Get-ProjektInhaltHash -D $D
    if (-not $hash) { return $null }
    $v = $Eintrag.V
    $aus = $null
    if ([string]::Equals($Modus, 'WertLeeren', [System.StringComparison]::OrdinalIgnoreCase)) {
        if (-not [string]::Equals($v.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
        $aus = Get-ProjektAusschnitt ([string]$v.W)
    } else {
        $aus = Get-ProjektAusschnitt ($D.Text.Substring($v.S, $v.E - $v.S))
    }
    $det = @{ DateiHash = $hash; Zeile = (Get-ProjektZeileAusIndex -D $D -Index $Eintrag.NS); Ausschnitt = $aus; JsonPfad = $JsonPfad; Modus = $Modus }
    return (New-WaechterAktion -Typ DateiBereinigen -Pfad $D.Pfad -Methode JsonSchluessel -Details $det)
}

function Get-ProjektPolsterZusatz {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text) -or $Text.Length -lt 40) { return $null }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $m = $Mu.Polster.Match($Text)
    while ($m.Success) {
        if ((Get-ProjektLeerraumBreite $m.Value) -ge $script:ProjektPolsterBreite) {
            return (Get-ProjektTreffer 'leerraum-polster' 30 'Befehl ist hinter langem Leerraum versteckt' $null)
        }
        $m = $m.NextMatch()
    }
    return $null
}

function Find-ProjektVsCode {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $baum = $null
    try { $baum = Get-ProjektJsonBaum -Text $D.Text } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; return }
    if (-not [string]::Equals($baum.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    if ([string]::Equals($D.Art, 'VsCodeWorkspace', [System.StringComparison]::OrdinalIgnoreCase)) {
        $s = Get-ProjektJsonFeld -Knoten $baum -Name 'settings'
        if ($null -ne $s) { Find-ProjektEinstellungen -D $D -Knoten $s -Praefix @('settings') }
        $ta = Get-ProjektJsonFeld -Knoten $baum -Name 'tasks'
        if ($null -ne $ta -and [string]::Equals($ta.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { Find-ProjektAufgaben -D $D -Z $Z -Wurzel $ta -Praefix @('tasks') }
        $la = Get-ProjektJsonFeld -Knoten $baum -Name 'launch'
        if ($null -ne $la -and [string]::Equals($la.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { Find-ProjektStart -D $D -Z $Z -Wurzel $la -Praefix @('launch') }
        return
    }
    $name = $D.Name.ToLowerInvariant()
    if ([string]::Equals($name, 'tasks.json', [System.StringComparison]::OrdinalIgnoreCase)) { Find-ProjektAufgaben -D $D -Z $Z -Wurzel $baum -Praefix @() }
    elseif ([string]::Equals($name, 'settings.json', [System.StringComparison]::OrdinalIgnoreCase)) { Find-ProjektEinstellungen -D $D -Knoten $baum -Praefix @() }
    elseif ([string]::Equals($name, 'launch.json', [System.StringComparison]::OrdinalIgnoreCase)) { Find-ProjektStart -D $D -Z $Z -Wurzel $baum -Praefix @() }
}

function Get-ProjektBefehlAusObjekt {
    param([Parameter(Mandatory = $true)][hashtable]$Knoten, [string[]]$Felder = @('command', 'args'))
    $teile = [System.Collections.Generic.List[string]]::new()
    $quellen = [System.Collections.Generic.List[object]]::new()
    $quellen.Add($Knoten)
    foreach ($os in @('windows', 'linux', 'osx')) {
        $o = Get-ProjektJsonFeld -Knoten $Knoten -Name $os
        if ($null -ne $o -and [string]::Equals($o.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { $quellen.Add($o) }
    }
    foreach ($q in $quellen) {
        foreach ($f in $Felder) { foreach ($s in (Get-ProjektJsonTexte -Knoten (Get-ProjektJsonFeld -Knoten $q -Name $f))) { $teile.Add($s) } }
        $sh = Get-ProjektJsonFeld -Knoten (Get-ProjektJsonFeld -Knoten $q -Name 'options') -Name 'shell'
        if ($null -ne $sh) { foreach ($s in (Get-ProjektJsonTexte -Knoten $sh)) { $teile.Add($s) } }
    }
    return ($teile -join ' ')
}

function Find-ProjektAufgaben {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$Wurzel, [object[]]$Praefix)
    $liste = Get-ProjektJsonFeld -Knoten $Wurzel -Name 'tasks'
    if ($null -eq $liste -or -not [string]::Equals($liste.T, 'a', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    for ($i = 0; $i -lt $liste.K.Count; $i++) {
        $eintrag = $liste.K[$i]
        $task = $eintrag.V
        if (-not [string]::Equals($task.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        $befehl = Get-ProjektBefehlAusObjekt -Knoten $task
        if ([string]::IsNullOrWhiteSpace($befehl)) { continue }
        Find-ProjektReferenzen -Z $Z -Text $befehl
        $runOn = Get-ProjektJsonTextWert (Get-ProjektJsonFeld -Knoten (Get-ProjektJsonFeld -Knoten $task -Name 'runOptions') -Name 'runOn')
        $ordnerAuf = ([string]::Equals($runOn, 'folderOpen', [System.StringComparison]::OrdinalIgnoreCase))
        $zusatz = [System.Collections.Generic.List[object]]::new()
        $pz = Get-ProjektPolsterZusatz -Text $befehl
        if ($null -ne $pz) { $zusatz.Add($pz) }
        $reveal = Get-ProjektJsonTextWert (Get-ProjektJsonFeld -Knoten (Get-ProjektJsonFeld -Knoten $task -Name 'presentation') -Name 'reveal')
        if ($ordnerAuf -and [string]::Equals($reveal, 'never', [System.StringComparison]::OrdinalIgnoreCase)) { $zusatz.Add((Get-ProjektTreffer 'terminal-versteckt' 10 'das Fenster der Aufgabe bleibt verborgen (reveal: never)' $null)) }
        $b = Get-ProjektBewertung -Text $befehl -Gruppe 'Befehl' -Zusatz $zusatz.ToArray()
        $schwere = $null
        if ($ordnerAuf) { $schwere = 'Hoch'; if ($b.Punkte -ge 25) { $schwere = 'Kritisch' } }
        else { $schwere = Get-ProjektStufe -Punkte $b.Punkte }
        if ($null -eq $schwere) { continue }
        $label = Get-ProjektJsonTextWert (Get-ProjektJsonFeld -Knoten $task -Name 'label')
        if ([string]::IsNullOrEmpty($label)) { $label = 'Aufgabe ' + ($i + 1) }
        $teile = [System.Collections.Generic.List[object]]::new()
        foreach ($p in @($Praefix)) { if ($null -ne $p) { $teile.Add($p) } }
        $teile.Add('tasks'); $teile.Add($i)
        $pfad = Get-ProjektJsonPfad -Teile $teile.ToArray()
        $vonZ = Get-ProjektZeileAusIndex -D $D -Index $task.S
        $bisZ = Get-ProjektZeileAusIndex -D $D -Index ([Math]::Max($task.S, $task.E - 1))
        $abdecken = [System.Collections.Generic.List[int]]::new()
        for ($zz = $vonZ; $zz -le $bisZ; $zz++) { $abdecken.Add($zz) }
        $aktion = Get-ProjektAktionJson -D $D -JsonPfad $pfad -Modus EintragEntfernen -Eintrag $eintrag
        $titel = 'Auffaellige VS-Code-Aufgabe'
        $beschr = 'Die VS-Code-Aufgabe "' + $label + '" enthaelt einen auffaelligen Befehl: ' + $b.Beschreibung + '.'
        if ($ordnerAuf) {
            $titel = 'VS-Code-Aufgabe startet beim Oeffnen des Ordners'
            $beschr = 'Die VS-Code-Aufgabe "' + $label + '" startet automatisch, sobald der Projektordner in VS Code geoeffnet wird (runOn: folderOpen). So kann ein heruntergeladenes Projekt Befehle ausfuehren, ohne dass du etwas anklickst.'
            if ($b.Punkte -gt 0) { $beschr += ' Auffaellig: ' + $b.Beschreibung + '.' }
        }
        Get-ProjektRoh -D $D -Kategorie 'VSCode-Aufgabe' -Schwere $schwere -Titel $titel -Beschreibung $beschr -Wert (Get-ProjektSichtbar $befehl) `
            -Empfehlung 'Ordner nicht in VS Code oeffnen bzw. der Arbeitsbereich-Vertrauensfrage nicht zustimmen. Die Aufgabe mit der Bereinigung entfernen (die Datei wird vorher gesichert).' `
            -Aktion $aktion -Name $pfad -Zeile $vonZ -Bewertung $b -Abdecken $abdecken.ToArray()
    }
}

function Find-ProjektStart {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$Wurzel, [object[]]$Praefix)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $liste = Get-ProjektJsonFeld -Knoten $Wurzel -Name 'configurations'
    if ($null -eq $liste -or -not [string]::Equals($liste.T, 'a', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    $mitUmgebung = $Mu.StartUmgebungVorfilter.IsMatch([string]$D.Text)
    for ($i = 0; $i -lt $liste.K.Count; $i++) {
        $eintrag = $liste.K[$i]
        $cfg = $eintrag.V
        if (-not [string]::Equals($cfg.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        $teile = [System.Collections.Generic.List[object]]::new()
        foreach ($p in @($Praefix)) { if ($null -ne $p) { $teile.Add($p) } }
        $teile.Add('configurations'); $teile.Add($i)
        $name = Get-ProjektJsonTextWert (Get-ProjektJsonFeld -Knoten $cfg -Name 'name')
        if ($mitUmgebung) {
            $umg = Get-ProjektJsonFeld -Knoten $cfg -Name 'env'
            if ($null -ne $umg) {
                $wer = 'Die Startkonfiguration "' + [string]$name + '"'
                if ([string]::IsNullOrEmpty($name)) { $wer = 'Die Startkonfiguration ' + ($i + 1) }
                $envTeile = [System.Collections.Generic.List[object]]::new()
                foreach ($x in $teile) { $envTeile.Add($x) }
                $envTeile.Add('env')
                Add-ProjektStartUmgebungFunde -D $D -Knoten $umg -Kategorie 'VSCode-Aufgabe' -Wer $wer -Art 'Startkonfiguration' -Teile $envTeile.ToArray() `
                    -Start 'Startest du sie in VS Code (z. B. mit F5)' -Vorsicht 'Starte diese Konfiguration nicht, bevor du geprueft hast, woher das Ziel der Variablen stammt.'
            }
        }
        $befehl = Get-ProjektBefehlAusObjekt -Knoten $cfg -Felder @('program', 'runtimeExecutable', 'runtimeArgs', 'args')
        if ([string]::IsNullOrWhiteSpace($befehl)) { continue }
        Find-ProjektReferenzen -Z $Z -Text $befehl
        $zusatz = @(Get-ProjektPolsterZusatz -Text $befehl)
        $b = Get-ProjektBewertung -Text $befehl -Gruppe 'Befehl' -Zusatz $zusatz
        $schwere = Get-ProjektStufe -Punkte $b.Punkte
        if ($null -eq $schwere) { continue }
        $pfad = Get-ProjektJsonPfad -Teile $teile.ToArray()
        $vonZ = Get-ProjektZeileAusIndex -D $D -Index $cfg.S
        Get-ProjektRoh -D $D -Kategorie 'VSCode-Aufgabe' -Schwere $schwere -Titel 'Auffaellige Startkonfiguration (launch.json)' `
            -Beschreibung ('Die Startkonfiguration "' + $name + '" startet beim Debuggen einen auffaelligen Befehl: ' + $b.Beschreibung + '.') `
            -Wert (Get-ProjektSichtbar $befehl) -Empfehlung 'Nicht debuggen/starten. Die Konfiguration mit der Bereinigung entfernen (die Datei wird vorher gesichert).' `
            -Aktion (Get-ProjektAktionJson -D $D -JsonPfad $pfad -Modus EintragEntfernen -Eintrag $eintrag) -Name $pfad -Zeile $vonZ -Bewertung $b
    }
}

function Get-ProjektStartPfadOrt {
    param([AllowNull()][string]$Pfad, [Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $ord = [System.StringComparison]::Ordinal
    $p = ([string]$Pfad).Trim($script:WaechterAsciiLeerraum).Trim([char]34).Trim($script:WaechterAsciiLeerraum)
    if ($p.Length -eq 0) { return $null }
    if ($Mu.StartBenutzerVar.IsMatch($p)) { return 'benutzer' }
    if ($p.StartsWith('%', $ord)) {
        $ex = Expand-WaechterUmgebung $p
        $et = [string]$ex.Text
        if ($ex.Geaendert -and -not $ex.Verschachtelt -and $et.IndexOf([char]'%') -lt 0) {
            if ([string]::Equals((Get-ProjektStartPfadOrt -Pfad $et -D $D), 'system', $ord)) { return 'system' }
        }
        return 'variable'
    }
    if ($p.StartsWith('$(', $ord)) { return 'variable' }
    $datei = [string]$D.Pfad
    $projekt = $null
    $i = $datei.LastIndexOf([char]'\')
    if ($i -gt 0) {
        $blattName = $datei.Substring($i + 1)
        if ($datei.EndsWith('.code-workspace', $oic) -or [string]::Equals($blattName, '.npmrc', $oic) -or [string]::Equals($blattName, '.yarnrc', $oic) -or
            [string]::Equals($blattName, '.yarnrc.yml', $oic)) { $projekt = $datei.Substring(0, $i) }
        else { $j = $datei.LastIndexOf([char]'\', $i - 1); if ($j -gt 0) { $projekt = $datei.Substring(0, $j) } }
    }
    if ($null -ne $projekt -and $projekt.Length -le 3) { $projekt = $null }
    $mappe = $projekt
    if ($null -ne $projekt) { $k = $projekt.LastIndexOf([char]'\'); if ($k -gt 2) { $mappe = $projekt.Substring(0, $k) } }
    if ($p.StartsWith('${', $ord)) {
        $vs = $Mu.StartVsCodeOrdner.Match($p)
        if (-not $vs.Success -or $null -eq $projekt) { return 'variable' }
        $p = $projekt + '\' + $p.Substring($vs.Length)
    }
    $p = $p.Replace([char]'/', [char]'\')
    if ($p.StartsWith('\\', [System.StringComparison]::Ordinal)) { return 'netzwerk' }
    $basis = $p
    if (-not ($p.Length -ge 3 -and [char]::IsLetter($p[0]) -and $p[1] -eq [char]':' -and $p[2] -eq [char]'\')) {
        if ($p.StartsWith('\', $ord)) {
            if ($datei.Length -lt 2 -or $datei[1] -ne [char]':') { return 'ausserhalb' }
            $basis = $datei.Substring(0, 2) + $p
        } else {
            if ($p.IndexOf([char]'\') -lt 0 -or $null -eq $projekt) { return 'name' }
            $basis = $projekt + '\' + $p
        }
    }
    $stapel = [System.Collections.Generic.List[string]]::new()
    foreach ($seg in $basis.Split([char]'\')) {
        if ($seg.Length -eq 0 -or [string]::Equals($seg, '.', $ord)) { continue }
        if ([string]::Equals($seg, '..', $ord)) { if ($stapel.Count -gt 1) { $stapel.RemoveAt($stapel.Count - 1) }; continue }
        $stapel.Add($seg)
    }
    $voll = [string]::Join('\', $stapel.ToArray())
    if ($null -ne $mappe -and ($voll.StartsWith($mappe + '\', $oic) -or [string]::Equals($voll, $mappe, $oic))) { return 'projekt' }
    if ($Mu.StartBenutzerOrdner.IsMatch($voll + '\')) { return 'benutzer' }
    if ($Mu.StartSystemOrdner.IsMatch($voll + '\')) { return 'system' }
    return 'ausserhalb'
}

function Get-ProjektStartPfadMerkmal {
    param([AllowNull()][string]$Programm, [Parameter(Mandatory = $true)][hashtable]$D)
    $ort = Get-ProjektStartPfadOrt -Pfad $Programm -D $D
    $p = ([string]$Programm).Trim($script:WaechterAsciiLeerraum).Trim([char]34).Trim($script:WaechterAsciiLeerraum)
    if ([string]::Equals($ort, 'benutzer', [System.StringComparison]::Ordinal)) { return (Get-ProjektTreffer 'start-benutzerpfad' 15 'das Startprofil startet ein Programm aus einem Benutzer- oder Temp-Ordner' $p) }
    if ([string]::Equals($ort, 'ausserhalb', [System.StringComparison]::Ordinal) -or [string]::Equals($ort, 'netzwerk', [System.StringComparison]::Ordinal)) {
        return (Get-ProjektTreffer 'start-ausserhalb' 10 'das Startprofil startet ein Programm ausserhalb des Projekts' $p)
    }
    return $null
}

function Get-ProjektNodeVorladen {
    param([AllowNull()][string]$Wert)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $ord = [System.StringComparison]::Ordinal
    $liste = [System.Collections.Generic.List[object]]::new()
    $w = [string]$Wert
    if ($w.IndexOf('-', $ord) -lt 0) { return ,$liste }
    foreach ($m in $Mu.NodeVorladen.Matches($w)) {
        $z = $m.Groups['z'].Value.Trim([char[]]@([char]34, [char]39))
        if ($z.Length -eq 0) { continue }
        if ($z.StartsWith('data:', [System.StringComparison]::OrdinalIgnoreCase)) { $liste.Add(@{ Flagge = $m.Groups['f'].Value; Ziel = $z; Art = 'inline' }); continue }
        if ($z.StartsWith('file:///', [System.StringComparison]::OrdinalIgnoreCase)) { $z = $z.Substring(8) }
        if (Test-ProjektStartPfadArtig -Ziel $z) { $liste.Add(@{ Flagge = $m.Groups['f'].Value; Ziel = $z; Art = 'datei' }) }
    }
    foreach ($m in $Mu.NodeInspektor.Matches($w)) { $liste.Add(@{ Flagge = $m.Value.Trim($script:WaechterAsciiLeerraum); Ziel = $null; Art = 'inspect' }) }
    return ,$liste
}

function Test-ProjektStartPfadArtig {
    param([AllowNull()][string]$Ziel)
    $ord = [System.StringComparison]::Ordinal
    $z = [string]$Ziel
    if ($z.Length -eq 0) { return $false }
    if ($z.StartsWith('.', $ord) -or $z.StartsWith('/', $ord) -or $z.StartsWith('\', $ord) -or $z.StartsWith('%', $ord)) { return $true }
    if ($z.StartsWith('$(', $ord) -or $z.StartsWith('${', $ord)) { return $true }
    return ($z.Length -ge 2 -and [char]::IsLetter($z[0]) -and $z[1] -eq [char]':')
}

function Get-ProjektStartZiele {
    param([Parameter(Mandatory = $true)][string]$Art, [AllowNull()][string]$Wert)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $ord = [System.StringComparison]::Ordinal
    $liste = [System.Collections.Generic.List[object]]::new()
    $w = [string]$Wert
    $leer = $script:WaechterAsciiLeerraum
    if ([string]::Equals($Art, 'node', $ord)) {
        foreach ($v in (Get-ProjektNodeVorladen -Wert $w)) {
            $rolle = 'skript'
            if ([string]::Equals([string]$v.Art, 'inline', $ord)) { $rolle = 'inline' }
            elseif ([string]::Equals([string]$v.Art, 'inspect', $ord)) { $rolle = 'inspect' }
            $liste.Add(@{ Flagge = $v.Flagge; Ziel = $v.Ziel; Rolle = $rolle; Vorne = $false })
        }
        return ,$liste
    }
    if ([string]::Equals($Art, 'java', $ord)) {
        if ($w.IndexOf('-', $ord) -lt 0) { return ,$liste }
        foreach ($m in $Mu.JavaAgent.Matches($w)) {
            $f = $m.Groups['f'].Value
            $z = $m.Groups['z'].Value.Trim($leer)
            if ($z.Length -eq 0) { continue }
            if ([string]::Equals($f, 'agentlib', $ord) -and -not (Test-ProjektStartPfadArtig -Ziel $z)) { continue }
            $liste.Add(@{ Flagge = ('-' + $f + ':'); Ziel = $z; Rolle = 'binaer'; Vorne = $false })
        }
        return ,$liste
    }
    if ([string]::Equals($Art, 'ruby', $ord)) {
        if ($w.IndexOf('-', $ord) -lt 0) { return ,$liste }
        foreach ($m in $Mu.RubySchalter.Matches($w)) {
            $f = $m.Groups['f'].Value
            $z = $m.Groups['z'].Value.Trim($leer)
            if ($z.Length -eq 0) { continue }
            if ([string]::Equals($f, 'I', $ord)) { $liste.Add(@{ Flagge = '-I'; Ziel = $z; Rolle = 'ordner'; Vorne = $false }); continue }
            if (Test-ProjektStartPfadArtig -Ziel $z) { $liste.Add(@{ Flagge = '-r'; Ziel = $z; Rolle = 'skript'; Vorne = $false }) }
        }
        return ,$liste
    }
    if ([string]::Equals($Art, 'perl', $ord)) {
        if ($w.IndexOf('-', $ord) -lt 0) { return ,$liste }
        foreach ($m in $Mu.PerlSchalter.Matches($w)) {
            $f = $m.Groups['f'].Value
            $z = $m.Groups['z'].Value.Trim($leer)
            if ($z.Length -eq 0) { continue }
            if ([string]::Equals($f, 'I', $ord)) { $liste.Add(@{ Flagge = '-I'; Ziel = $z; Rolle = 'ordner'; Vorne = $false }); continue }
            $modul = $z; $argumente = $null
            $gleich = $z.IndexOf([char]'=')
            if ($gleich -ge 0) { $modul = $z.Substring(0, $gleich); $argumente = $z.Substring($gleich + 1) }
            if ($modul.StartsWith('-', $ord)) { $modul = $modul.Substring(1) }
            if ($Mu.PerlModulName.IsMatch($modul)) {
                if ([string]::Equals($modul, 'lib', $ord) -and $null -ne $argumente) {
                    foreach ($o in $argumente.Split([char]',')) {
                        $oz = $o.Trim($leer)
                        if ($oz.Length -gt 0) { $liste.Add(@{ Flagge = ('-' + $f + 'lib='); Ziel = $oz; Rolle = 'ordner'; Vorne = $false }) }
                    }
                }
                continue
            }
            if (Test-ProjektStartPfadArtig -Ziel $modul) { $liste.Add(@{ Flagge = ('-' + $f); Ziel = $modul; Rolle = 'skript'; Vorne = $false }) }
            else { $liste.Add(@{ Flagge = ('-' + $f); Ziel = $null; Rolle = 'inline'; Vorne = $false }) }
        }
        return ,$liste
    }
    if ([string]::Equals($Art, 'python-start', $ord)) {
        $z = $w.Trim($leer).Trim([char]34).Trim($leer)
        if ($z.Length -gt 0) { $liste.Add(@{ Flagge = $null; Ziel = $z; Rolle = 'skript'; Vorne = $false }) }
        return ,$liste
    }
    if ([string]::Equals($Art, 'hosting', $ord)) {
        $fremd = [System.Collections.Generic.List[string]]::new()
        foreach ($teil in $w.Split([char]';')) {
            $z = $teil.Trim($leer).Trim([char]34).Trim($leer)
            if ($z.Length -eq 0 -or $Mu.StartHostingBekannt.Contains($z)) { continue }
            $fremd.Add($z)
        }
        if ($fremd.Count -gt 0) { $liste.Add(@{ Flagge = $null; Ziel = [string]::Join(', ', $fremd.ToArray()); Rolle = 'hosting'; Vorne = $false }) }
        return ,$liste
    }
    $rolle = 'binaer'
    if ([string]::Equals($Art, 'python-pfad', $ord)) { $rolle = 'ordner' }
    elseif ([string]::Equals($Art, 'pfad', $ord)) { $rolle = 'pfad' }
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($teil in $w.Split([char]';')) {
        $z = $teil.Trim($leer).Trim([char]34).Trim($leer)
        if ($z.Length -gt 0) { $teile.Add($z) }
    }
    $selbst = -1
    if ([string]::Equals($rolle, 'pfad', $ord)) {
        for ($i = 0; $i -lt $teile.Count; $i++) { if ($Mu.StartPfadSelbst.IsMatch($teile[$i])) { $selbst = $i; break } }
    }
    for ($i = 0; $i -lt $teile.Count; $i++) {
        if ($i -eq $selbst) { continue }
        $liste.Add(@{ Flagge = $null; Ziel = $teile[$i]; Rolle = $rolle; Vorne = ($selbst -lt 0 -or $i -lt $selbst) })
    }
    return ,$liste
}

function Get-ProjektStartUmgebung {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Knoten)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $ord = [System.StringComparison]::Ordinal
    $erg = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $Knoten -or -not [string]::Equals([string]$Knoten.T, 'o', $ord)) { return ,$erg }
    $corAn = $false; $coreclrAn = $false
    foreach ($e in $Knoten.K) {
        $n = [string]$e.Name
        $w = ([string]$e.V.W).Trim($script:WaechterAsciiLeerraum)
        if ([string]::Equals($w, '1', $ord)) {
            if ([string]::Equals($n, 'COR_ENABLE_PROFILING', $oic)) { $corAn = $true }
            elseif ([string]::Equals($n, 'CORECLR_ENABLE_PROFILING', $oic)) { $coreclrAn = $true }
        }
    }
    foreach ($e in $Knoten.K) {
        $n = [string]$e.Name
        $art = $null
        if (-not $Mu.StartUmgebung.TryGetValue($n, [ref]$art)) { continue }
        if (-not [string]::Equals([string]$e.V.T, 's', $ord)) { continue }
        $w = [string]$e.V.W
        if ([string]::IsNullOrWhiteSpace($w)) { continue }
        if ([string]::Equals($art, 'profiler', $ord)) {
            $an = $corAn; if ($n.StartsWith('CORECLR_', $oic)) { $an = $coreclrAn }
            if (-not $an) { continue }
        }
        $best = $null; $bestRang = 0
        foreach ($v in (Get-ProjektStartZiele -Art $art -Wert $w)) {
            $rolle = [string]$v.Rolle
            $ort = $rolle
            if ([string]::Equals($rolle, 'binaer', $ord) -or [string]::Equals($rolle, 'skript', $ord) -or [string]::Equals($rolle, 'ordner', $ord) -or [string]::Equals($rolle, 'pfad', $ord)) {
                $ort = Get-ProjektStartPfadOrt -Pfad ([string]$v.Ziel) -D $D
                $fremd = ([string]::Equals($ort, 'benutzer', $ord) -or [string]::Equals($ort, 'netzwerk', $ord))
                if ([string]::Equals($rolle, 'skript', $ord) -and ([string]::Equals($ort, 'projekt', $ord) -or [string]::Equals($ort, 'name', $ord))) { continue }
                if ([string]::Equals($rolle, 'ordner', $ord) -and -not $fremd -and -not [string]::Equals($ort, 'ausserhalb', $ord)) { continue }
                if ([string]::Equals($rolle, 'pfad', $ord) -and -not $fremd) { continue }
            }
            $r = Get-ProjektStartOrtRang -Ort $ort
            if ($r -gt $bestRang) { $bestRang = $r; $best = @{ Ziel = $v.Ziel; Ort = $ort; Flagge = $v.Flagge; Rolle = $rolle; Vorne = [bool]$v.Vorne } }
        }
        if ($null -eq $best) { continue }
        $s = 'Mittel'; if ($bestRang -ge 5) { $s = 'Hoch' }
        if ([string]::Equals([string]$best.Rolle, 'pfad', $ord)) { $s = 'Mittel' }
        elseif ([string]::Equals([string]$best.Rolle, 'hosting', $ord)) { $s = 'Niedrig' }
        $erg.Add(@{ Eintrag = $e; Schluessel = $n; Wert = $w; Art = $art; Ziel = $best.Ziel; Ort = $best.Ort; Flagge = $best.Flagge; Rolle = $best.Rolle; Vorne = $best.Vorne; Schwere = $s })
    }
    return ,$erg
}

function Get-ProjektStartOrtRang {
    param([AllowNull()][string]$Ort)
    $ord = [System.StringComparison]::Ordinal
    if ([string]::Equals($Ort, 'inline', $ord)) { return 6 }
    if ([string]::Equals($Ort, 'benutzer', $ord) -or [string]::Equals($Ort, 'netzwerk', $ord)) { return 5 }
    if ([string]::Equals($Ort, 'ausserhalb', $ord)) { return 4 }
    if ([string]::Equals($Ort, 'inspect', $ord)) { return 3 }
    if ([string]::Equals($Ort, 'variable', $ord) -or [string]::Equals($Ort, 'name', $ord)) { return 2 }
    if ([string]::Equals($Ort, 'projekt', $ord) -or [string]::Equals($Ort, 'hosting', $ord)) { return 1 }
    return 0
}

function Add-ProjektStartUmgebungFunde {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Knoten, [Parameter(Mandatory = $true)][string]$Kategorie,
        [Parameter(Mandatory = $true)][string]$Wer, [Parameter(Mandatory = $true)][string]$Art, [Parameter(Mandatory = $true)][object[]]$Teile,
        [Parameter(Mandatory = $true)][string]$Start, [Parameter(Mandatory = $true)][string]$Vorsicht)
    $ord = [System.StringComparison]::Ordinal
    foreach ($t in (Get-ProjektStartUmgebung -D $D -Knoten $Knoten)) {
        $n = [string]$t.Schluessel
        $ort = [string]$t.Ort
        $rolle = [string]$t.Rolle
        $flagge = [string]$t.Flagge
        $ziel = Get-ProjektSichtbar ([string]$t.Ziel)
        $titel = $Art + ' laedt fremden Code (' + $n + ')'
        $empf = $Vorsicht + ' Entferne die Variable mit der Bereinigung (die Datei wird vorher gesichert).'
        $was = 'laedt .NET die Datei "' + $ziel + '" in dein Programm und fuehrt ihren Code aus, bevor das Programm selbst startet'
        $ind = 'start-hook'
        $tArt = [string]$t.Art
        if ([string]::Equals($tArt, 'profiler', $ord)) { $was = 'laedt .NET die Datei "' + $ziel + '" als Profiler in dein Programm'; $ind = 'start-profiler' }
        elseif ([string]::Equals($tArt, 'laufzeit', $ord)) { $was = 'laedt .NET seine Laufzeit aus dem Ordner "' + $ziel + '"; Programmdateien von dort laufen dann in deinem Programm'; $ind = 'start-laufzeit' }
        elseif ([string]::Equals($tArt, 'deps', $ord)) { $was = 'laedt .NET zusaetzliche Bibliotheken aus "' + $ziel + '"'; $ind = 'start-bibliotheken' }
        elseif ([string]::Equals($tArt, 'hosting', $ord)) {
            $was = 'laedt ASP.NET Core beim Start zusaetzlichen Code aus "' + $ziel + '"'
            $ind = 'start-hosting'
            $titel = $Art + ' laedt beim Start zusaetzlichen Code (' + $n + ')'
            $empf = 'Pruef, ob du diese Assembly kennst, z. B. aus einem Paket deines Projekts. Wenn nicht, entferne die Variable mit der Bereinigung (die Datei wird vorher gesichert).'
        }
        elseif ([string]::Equals($tArt, 'node', $ord)) {
            $ind = 'node-vorladen'
            $was = 'laedt Node.js vor jedem Skript die Datei "' + $ziel + '" (' + $flagge + ')'
            if ([string]::Equals($ort, 'inline', $ord)) { $was = 'fuehrt Node.js Code aus, der direkt in der Einstellung steht (' + $flagge + ')'; $ind = 'node-vorladen-inline' }
            elseif ([string]::Equals($ort, 'inspect', $ord)) {
                $was = 'oeffnet Node.js einen Debug-Anschluss fuer alle Rechner im Netzwerk (' + (Get-ProjektSichtbar $flagge) + '); wer ihn erreicht, kann Code in deinem Programm ausfuehren'
                $ind = 'node-inspect-offen'
                $titel = $Art + ' oeffnet einen Debug-Anschluss (' + $n + ')'
                $empf = 'Nutze das nur in einem Netzwerk, dem du vertraust, oder binde den Debug-Anschluss nur an 127.0.0.1 (nur dieser Rechner). Entferne die Variable mit der Bereinigung (die Datei wird vorher gesichert).'
            }
        }
        elseif ([string]::Equals($tArt, 'java', $ord)) {
            $was = 'laedt Java die Datei "' + $ziel + '" als Agent (' + $flagge + '); ihr Code laeuft vor deinem Programm und kann es veraendern'
            $ind = 'java-agent'
        }
        elseif ([string]::Equals($tArt, 'python-pfad', $ord)) {
            $was = 'sucht Python Module zuerst im Ordner "' + $ziel + '"; Dateien von dort (z. B. sitecustomize.py) laufen dann in deinem Programm'
            $ind = 'python-suchordner'
        }
        elseif ([string]::Equals($tArt, 'python-start', $ord)) {
            $was = 'fuehrt Python die Datei "' + $ziel + '" aus, sobald eine interaktive Python-Konsole startet'
            $ind = 'python-startdatei'
        }
        elseif ([string]::Equals($tArt, 'ruby', $ord) -or [string]::Equals($tArt, 'perl', $ord)) {
            $sprache = 'Ruby'; $praefix = 'ruby'
            if ([string]::Equals($tArt, 'perl', $ord)) { $sprache = 'Perl'; $praefix = 'perl' }
            $was = 'laedt ' + $sprache + ' vor jedem Skript die Datei "' + $ziel + '" (' + $flagge + ')'
            $ind = $praefix + '-vorladen'
            if ([string]::Equals($rolle, 'ordner', $ord)) { $was = 'sucht ' + $sprache + ' Module zuerst im Ordner "' + $ziel + '" (' + $flagge + '); Dateien von dort laufen dann in deinem Programm'; $ind = $praefix + '-suchordner' }
            elseif ([string]::Equals($rolle, 'inline', $ord)) { $was = 'fuehrt ' + $sprache + ' Code aus, der direkt in der Einstellung steht (' + $flagge + ')'; $ind = $praefix + '-vorladen-inline' }
        }
        elseif ([string]::Equals($tArt, 'pfad', $ord)) {
            $titel = $Art + ' sucht Programme in einem fremden Ordner (' + $n + ')'
            $was = 'sucht Windows Programme und DLLs auch im Ordner "' + $ziel + '"'
            if ([bool]$t.Vorne) { $was = 'sucht Windows Programme und DLLs zuerst im Ordner "' + $ziel + '", noch vor den normalen Ordnern' }
            $ind = 'start-suchpfad'
        }
        $ortSatz = ''
        $ortInd = $null; $punkte = 25
        if ([string]::Equals($ort, 'benutzer', $ord)) { $ortSatz = ' Das Ziel liegt in einem Benutzer- oder Temp-Ordner, nicht im Projekt.'; $ortInd = 'start-benutzerpfad'; $punkte = 50 }
        elseif ([string]::Equals($ort, 'ausserhalb', $ord)) { $ortSatz = ' Das Ziel liegt ausserhalb des Projekts.'; $ortInd = 'start-ausserhalb'; $punkte = 35 }
        elseif ([string]::Equals($ort, 'netzwerk', $ord)) { $ortSatz = ' Das Ziel liegt auf einem anderen Rechner im Netzwerk.'; $ortInd = 'start-netzwerk'; $punkte = 50 }
        elseif ([string]::Equals($ort, 'inline', $ord)) { $punkte = 60 }
        elseif ([string]::Equals($ort, 'inspect', $ord)) { $punkte = 25 }
        elseif ([string]::Equals($ort, 'hosting', $ord)) { $ortSatz = ' Bekannt ist hier nur Microsoft.AspNetCore.SpaProxy aus den Vorlagen fuer Web-Apps mit Angular oder React.' }
        elseif ([string]::Equals($ort, 'name', $ord)) { $ortSatz = ' Das Ziel ist nur ein Name ohne Ordner und wird erst beim Start gesucht.' }
        elseif ([string]::Equals($ort, 'variable', $ord)) { $ortSatz = ' Das Ziel beginnt mit einer Variablen und wird erst beim Start festgelegt.' }
        else { $ortSatz = ' Das Ziel liegt im Projekt. Es sind Programmdateien, kein Quelltext, den du lesen kannst.' }
        if ([string]::Equals([string]$t.Schwere, 'Mittel', $ord) -and $punkte -ge 50) { $punkte = 35 }
        elseif ([string]::Equals([string]$t.Schwere, 'Niedrig', $ord)) { $punkte = 10 }
        $indikatoren = [System.Collections.Generic.List[string]]::new()
        $indikatoren.Add($ind)
        if ($null -ne $ortInd) { $indikatoren.Add($ortInd) }
        $jsonTeile = [System.Collections.Generic.List[object]]::new()
        foreach ($p in $Teile) { $jsonTeile.Add($p) }
        $jsonTeile.Add($n)
        $pfad = Get-ProjektJsonPfad -Teile $jsonTeile.ToArray()
        $zeile = Get-ProjektZeileAusIndex -D $D -Index ([int]$t.Eintrag.NS)
        Get-ProjektRoh -D $D -Kategorie $Kategorie -Schwere ([string]$t.Schwere) -Titel $titel `
            -Beschreibung ($Wer + ' in ' + $D.Name + ' setzt die Umgebungsvariable ' + $n + '. ' + $Start + ', ' + $was + '.' + $ortSatz) `
            -Wert ($n + '=' + (Get-ProjektSichtbar ([string]$t.Wert))) -Empfehlung $empf `
            -Aktion (Get-ProjektAktionJson -D $D -JsonPfad $pfad -Modus EintragEntfernen -Eintrag $t.Eintrag) -Name $pfad -Zeile $zeile `
            -Bewertung @{ Punkte = $punkte; Indikatoren = [string[]]$indikatoren.ToArray() }
    }
}

function Get-ProjektTeilZeile {
    param([Parameter(Mandatory = $true)][hashtable]$Bewertung, [AllowEmptyCollection()][object[]]$Teile, [int]$Vorgabe)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $sortiert = [System.Collections.Generic.List[object]]::new()
    foreach ($t in $Bewertung.Treffer) {
        $pos = $sortiert.Count
        while ($pos -gt 0 -and [int]$sortiert[$pos - 1].Gewicht -lt [int]$t.Gewicht) { $pos-- }
        $sortiert.Insert($pos, $t)
    }
    foreach ($t in $sortiert) {
        $a = [string]$t.Ausschnitt
        if ([string]::IsNullOrEmpty($a)) { continue }
        $schnitt = $a.IndexOf(' ... [gekuerzt', [System.StringComparison]::Ordinal)
        if ($schnitt -ge 0) { $a = $a.Substring(0, $schnitt) }
        $schnitt = $a.IndexOf(' | ', [System.StringComparison]::Ordinal)
        if ($schnitt -ge 0) { $a = $a.Substring(0, $schnitt) }
        $a = $a.Trim($script:WaechterAsciiLeerraum)
        if ($a.Length -lt 3) { continue }
        foreach ($p in $Teile) { if ($null -ne $p -and [int]$p.Zeile -gt 0 -and ([string]$p.Text).IndexOf($a, $oic) -ge 0) { return [int]$p.Zeile } }
        $leer = $a.IndexOfAny([char[]]@([char]32, [char]9))
        if ($leer -lt 3) { continue }
        $wort = $a.Substring(0, $leer)
        foreach ($p in $Teile) { if ($null -ne $p -and [int]$p.Zeile -gt 0 -and ([string]$p.Text).IndexOf($wort, $oic) -ge 0) { return [int]$p.Zeile } }
    }
    return $Vorgabe
}

function Find-ProjektVsStart {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $t = [string]$D.Text
    $kodiert = $Mu.JsonUnicodeEscape.IsMatch($t)
    $mitStart = ($kodiert -or $t.IndexOf('Executable', $oic) -ge 0)
    $mitUmgebung = ($kodiert -or ($t.IndexOf('environmentVariables', $oic) -ge 0 -and $Mu.StartUmgebungVorfilter.IsMatch($t)))
    if (-not $mitStart -and -not $mitUmgebung) { return }
    $baum = $null
    try { $baum = Get-ProjektJsonBaum -Text $t }
    catch {
        if ($null -ne $Z) { Write-ProjektElementFehler -Z $Z -Pruefung 'Startprofile lesen (launchSettings.json)' -Pfad $D.Pfad -Fehler $_ }
        return
    }
    foreach ($pe in (Get-ProjektJsonEintraegeOhneGross -Knoten $baum -Name 'profiles')) {
    $profilListe = $pe.V
    if (-not [string]::Equals($profilListe.T, 'o', $oic)) { continue }
    foreach ($e in $profilListe.K) {
        $pr = $e.V
        if (-not [string]::Equals($pr.T, 'o', $oic)) { continue }
        if ($mitUmgebung) {
            foreach ($ue in (Get-ProjektJsonEintraegeOhneGross -Knoten $pr -Name 'environmentVariables')) {
                Add-ProjektStartUmgebungFunde -D $D -Knoten $ue.V -Kategorie 'Build-Ereignis' -Wer ('Das Startprofil "' + [string]$e.Name + '"') -Art 'Startprofil' `
                    -Teile @([string]$pe.Name, [string]$e.Name, [string]$ue.Name) -Start 'Startest du das Projekt mit diesem Profil (z. B. mit F5 in Visual Studio)' `
                    -Vorsicht 'Starte das Projekt nicht mit diesem Profil, bevor du geprueft hast, woher das Ziel der Variablen stammt.'
            }
        }
        if (-not $mitStart) { continue }
        $art = [string](Get-ProjektJsonTextWert (Get-ProjektJsonFeldOhneGross -Knoten $pr -Name 'commandName'))
        if (-not [string]::Equals($art.Trim($script:WaechterAsciiLeerraum), 'Executable', $oic)) { continue }
        $programm = [string](Get-ProjektJsonTextWert (Get-ProjektJsonFeldOhneGross -Knoten $pr -Name 'executablePath'))
        $argumente = [string](Get-ProjektJsonTextWert (Get-ProjektJsonFeldOhneGross -Knoten $pr -Name 'commandLineArgs'))
        $befehl = ($programm + ' ' + $argumente).Trim($script:WaechterAsciiLeerraum)
        if ($befehl.Length -eq 0) { continue }
        Find-ProjektReferenzen -Z $Z -Text $befehl
        $zusatz = [System.Collections.Generic.List[object]]::new()
        $pz = Get-ProjektPolsterZusatz -Text $befehl
        if ($null -ne $pz) { $zusatz.Add($pz) }
        $pm = Get-ProjektStartPfadMerkmal -Programm $programm -D $D
        if ($null -ne $pm) { $zusatz.Add($pm) }
        $b = Get-ProjektBewertung -Text $befehl -Gruppe 'Befehl' -Zusatz $zusatz.ToArray()
        if ($b.Punkte -lt 25) { continue }
        $schwere = 'Hoch'; if ($b.Punkte -ge 50) { $schwere = 'Kritisch' }
        $name = [string]$e.Name
        $pfad = Get-ProjektJsonPfad -Teile @([string]$pe.Name, $name)
        $vonZ = Get-ProjektZeileAusIndex -D $D -Index $e.NS
        $bisZ = Get-ProjektZeileAusIndex -D $D -Index ([Math]::Max($pr.S, $pr.E - 1))
        $abdecken = [System.Collections.Generic.List[int]]::new()
        for ($zz = $vonZ; $zz -le $bisZ; $zz++) { $abdecken.Add($zz) }
        $teile = [System.Collections.Generic.List[object]]::new()
        foreach ($feld in @('executablePath', 'commandLineArgs')) {
            $fk = Get-ProjektJsonFeldOhneGross -Knoten $pr -Name $feld
            if ($null -ne $fk) { $teile.Add(@{ Text = [string](Get-ProjektJsonTextWert $fk); Zeile = (Get-ProjektZeileAusIndex -D $D -Index $fk.S) }) }
        }
        $zeile = Get-ProjektTeilZeile -Bewertung $b -Teile $teile.ToArray() -Vorgabe $vonZ
        Get-ProjektRoh -D $D -Kategorie 'Build-Ereignis' -Schwere $schwere -Titel ('Startprofil startet ein anderes Programm (' + $name + ')') `
            -Beschreibung ('Das Startprofil "' + $name + '" in ' + $D.Name + ' startet nicht dein Projekt, sondern ein anderes Programm, sobald du es in Visual Studio startest (z. B. mit F5). Auffaellig: ' + $b.Beschreibung + '.') `
            -Wert (Get-ProjektSichtbar $befehl) -Empfehlung 'Starte das Projekt nicht mit diesem Profil, bevor du den Befehl geprueft hast. Entferne das Profil mit der Bereinigung (die Datei wird vorher gesichert) oder loesch das Projekt, wenn du der Quelle nicht vertraust.' `
            -Aktion (Get-ProjektAktionJson -D $D -JsonPfad $pfad -Modus EintragEntfernen -Eintrag $e) -Name $pfad -Zeile $zeile -Bewertung $b -Abdecken $abdecken.ToArray()
    }
    }
}

function Find-ProjektEinstellungen {
    param([Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][hashtable]$Knoten, [object[]]$Praefix)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    if (-not [string]::Equals($Knoten.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    foreach ($e in $Knoten.K) {
        $name = [string]$e.Name
        $art = $null
        if ($Mu.VsTerminal.IsMatch($name)) { $art = 'terminal' }
        elseif ([string]::Equals($name, 'git.path', [System.StringComparison]::Ordinal)) { $art = 'git' }
        elseif ($Mu.VsPfadSchluessel.IsMatch($name)) { $art = 'pfad' }
        if ($null -eq $art) { continue }
        $text = (Get-ProjektJsonTexte -Knoten $e.V) -join ' '
        if ([string]::IsNullOrWhiteSpace($text)) { continue }
        $b = Get-ProjektBewertung -Text $text -Gruppe 'Befehl' -Zusatz @(Get-ProjektPolsterZusatz -Text $text)
        $imProjekt = ($Mu.VsProjektProgramm.IsMatch($text) -and -not $Mu.VsVenv.IsMatch($text))
        if ([string]::Equals($art, 'pfad', [System.StringComparison]::OrdinalIgnoreCase) -and -not $imProjekt -and $b.Punkte -lt 25) { continue }
        if ([string]::Equals($art, 'git', [System.StringComparison]::OrdinalIgnoreCase) -and $Mu.GitStandard.IsMatch($text.Trim($script:WaechterAsciiLeerraum)) -and $b.Punkte -lt 25) { continue }
        if ([string]::Equals($art, 'terminal', [System.StringComparison]::OrdinalIgnoreCase) -and -not $imProjekt -and $b.Punkte -lt 10) { continue }
        $schwere = 'Mittel'
        if ($b.Punkte -ge 80) { $schwere = 'Kritisch' } elseif ($b.Punkte -ge 25) { $schwere = 'Hoch' }
        $teile = [System.Collections.Generic.List[object]]::new()
        foreach ($p in @($Praefix)) { if ($null -ne $p) { $teile.Add($p) } }
        $teile.Add($name)
        $pfad = Get-ProjektJsonPfad -Teile $teile.ToArray()
        $beschr = 'Die VS-Code-Einstellung "' + $name + '" legt ein Programm oder Argumente fest, die VS Code selbst startet (z. B. beim Oeffnen eines Terminals oder fuer Git).'
        if ($imProjekt) { $beschr += ' Das Programm liegt im Projektordner selbst.' }
        if ($b.Punkte -gt 0) { $beschr += ' Auffaellig: ' + $b.Beschreibung + '.' }
        Get-ProjektRoh -D $D -Kategorie 'VSCode-Aufgabe' -Schwere $schwere -Titel 'VS-Code-Einstellung startet ein Programm' -Beschreibung $beschr `
            -Wert ($name + ' = ' + (Get-ProjektSichtbar $text)) -Empfehlung 'Pruefen, ob du diese Einstellung selbst gesetzt hast. Sonst mit der Bereinigung entfernen (die Datei wird vorher gesichert).' `
            -Aktion (Get-ProjektAktionJson -D $D -JsonPfad $pfad -Modus EintragEntfernen -Eintrag $e) -Name $pfad `
            -Zeile (Get-ProjektZeileAusIndex -D $D -Index $e.NS) -Bewertung $b
    }
}

function Find-ProjektPaket {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    if ($t.IndexOf('"scripts"', [System.StringComparison]::Ordinal) -lt 0) { return }
    $imModul = ([string]::Equals($D.Art, 'NodeModulPaket', [System.StringComparison]::OrdinalIgnoreCase))
    if ($imModul -and -not $Mu.PaketLebenszyklus.IsMatch($t)) { return }
    $baum = $null
    try { $baum = Get-ProjektJsonBaum -Text $t }
    catch {
        if ($null -ne $Z) { Write-ProjektElementFehler -Z $Z -Pruefung 'Paketdatei lesen (JSON)' -Pfad $D.Pfad -Fehler $_ }
        else { Write-WaechterElementFehler -Kontext $null -Pruefung 'Paketdatei lesen (JSON)' -Fehler ([string]$D.Pfad + ': ' + $_.Exception.Message) }
        return
    }
    $skripte = Get-ProjektJsonFeld -Knoten $baum -Name 'scripts'
    if ($null -eq $skripte -or -not [string]::Equals($skripte.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    $istComposer = ([string]::Equals($D.Art, 'Composer', [System.StringComparison]::OrdinalIgnoreCase))
    $autoListe = $script:ProjektPaketSkripte
    $werkzeug = 'npm install'
    if ($istComposer) { $autoListe = $script:ProjektComposerSkripte; $werkzeug = 'composer install' }
    $paketName = Get-ProjektJsonTextWert (Get-ProjektJsonFeld -Knoten $baum -Name 'name')
    foreach ($e in $skripte.K) {
        $name = [string]$e.Name
        $auto = ([Array]::IndexOf([string[]]$autoListe, $name) -ge 0)
        if ($imModul -and -not $auto) { continue }
        $stellen = [System.Collections.Generic.List[object]]::new()
        if ([string]::Equals($e.V.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { $stellen.Add(@{ Eintrag = $e; Teile = @('scripts', $name); Modus = 'WertLeeren' }) }
        elseif ([string]::Equals($e.V.T, 'a', [System.StringComparison]::OrdinalIgnoreCase)) {
            for ($j = 0; $j -lt $e.V.K.Count; $j++) { if ([string]::Equals($e.V.K[$j].V.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { $stellen.Add(@{ Eintrag = $e.V.K[$j]; Teile = @('scripts', $name, $j); Modus = 'EintragEntfernen' }) } }
        }
        foreach ($s in $stellen) {
            $cmd = [string]$s.Eintrag.V.W
            Find-ProjektReferenzen -Z $Z -Text $cmd
            if ($null -ne $Z) { foreach ($ziel in (Get-ProjektBefehlZiele -Befehl $cmd)) { Add-ProjektGeladen -Z $Z -D $D -Text $ziel.Pfad -Endung $ziel.Endung -Auto $auto } }
            $b = Get-ProjektBewertung -Text $cmd -Gruppe 'Befehl' -Zusatz @(Get-ProjektPolsterZusatz -Text $cmd)
            $zuschlag = 0; if ($auto) { $zuschlag = 1 }
            $schwere = Get-ProjektStufe -Punkte $b.Punkte -Zuschlag $zuschlag
            if ($null -eq $schwere) { continue }
            $pfad = Get-ProjektJsonPfad -Teile $s.Teile
            $titel = 'Auffaelliges Paket-Skript (' + $name + ')'
            $beschr = 'Das Skript "' + $name + '" in ' + $D.Name + ' enthaelt einen auffaelligen Befehl: ' + $b.Beschreibung + '.'
            if ($auto) {
                $titel = 'Paket-Skript laeuft automatisch bei der Installation (' + $name + ')'
                $beschr = 'Das Skript "' + $name + '" in ' + $D.Name + ' laeuft automatisch, sobald jemand "' + $werkzeug + '" ausfuehrt. Auffaellig: ' + $b.Beschreibung + '.'
            }
            if ($imModul) { $beschr = 'Das installierte Paket "' + $paketName + '" (node_modules) fuehrt bei der Installation ein auffaelliges Skript aus (' + $name + '): ' + $b.Beschreibung + '.' }
            Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere $schwere -Titel $titel -Beschreibung $beschr -Wert (Get-ProjektSichtbar $cmd) `
                -Empfehlung ('"' + $werkzeug + '" in diesem Projekt nicht ausfuehren. Das Skript mit der Bereinigung leeren (die Datei wird vorher gesichert) oder das Projekt loeschen.') `
                -Aktion (Get-ProjektAktionJson -D $D -JsonPfad $pfad -Modus $s.Modus -Eintrag $s.Eintrag) -Name $pfad `
                -Zeile (Get-ProjektZeileAusIndex -D $D -Index $s.Eintrag.NS) -Bewertung $b
        }
    }
}

function Find-ProjektGanzeDatei {
    param([Parameter(Mandatory = $true)][hashtable]$D, [string]$Gruppe = 'Befehl', [object[]]$Zusatz)
    $b = Get-ProjektBewertung -Text $D.Text -Gruppe $Gruppe -Zusatz $Zusatz
    if ($b.Punkte -lt 25) { return $null }
    $zeilen = Get-ProjektTrefferZeilen -Bewertung $b -Endung $D.Endung
    return @{ Bewertung = $b; Zeilen = $zeilen }
}

function Find-ProjektPyProject {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $g = Find-ProjektGanzeDatei -D $D -Gruppe 'Befehl'
    if ($null -eq $g) { return }
    Find-ProjektReferenzen -Z $Z -Text $D.Text
    $zeile = 1; if ($g.Zeilen.Count -gt 0) { $zeile = $g.Zeilen[0] }
    Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere (Get-ProjektStufe -Punkte $g.Bewertung.Punkte) -Titel 'Auffaellige Befehle in pyproject.toml' `
        -Beschreibung ('Die Python-Projektdatei enthaelt auffaellige Befehle: ' + $g.Bewertung.Beschreibung + '. Build-Einstellungen koennen bei "pip install" automatisch ausgefuehrt werden.') `
        -Wert (Get-ProjektZeilenText -D $D -Zeile $zeile) -Empfehlung 'Das Projekt nicht mit pip installieren, bevor die Stelle geprueft ist.' `
        -Name $D.Name -Zeile $zeile -Bewertung $g.Bewertung -Abdecken $g.Zeilen.ToArray()
}

function Find-ProjektUnreal {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    if ($D.Text.IndexOf('BuildSteps', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { return }
    $baum = $null
    try { $baum = Get-ProjektJsonBaum -Text $D.Text } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; return }
    foreach ($schritt in @('PreBuildSteps', 'PostBuildSteps')) {
        $obj = Get-ProjektJsonFeld -Knoten $baum -Name $schritt
        if ($null -eq $obj -or -not [string]::Equals($obj.T, 'o', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        foreach ($plattform in $obj.K) {
            $liste = $plattform.V
            if (-not [string]::Equals($liste.T, 'a', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            for ($j = 0; $j -lt $liste.K.Count; $j++) {
                $eintrag = $liste.K[$j]
                if (-not [string]::Equals($eintrag.V.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                $cmd = [string]$eintrag.V.W
                Find-ProjektReferenzen -Z $Z -Text $cmd
                $b = Get-ProjektBewertung -Text $cmd -Gruppe 'Befehl' -Zusatz @(Get-ProjektPolsterZusatz -Text $cmd)
                if ($b.Punkte -lt 25) { continue }
                $schwere = 'Hoch'; if ($b.Punkte -ge 50) { $schwere = 'Kritisch' }
                $pfad = Get-ProjektJsonPfad -Teile @($schritt, [string]$plattform.Name, $j)
                Get-ProjektRoh -D $D -Kategorie 'Build-Ereignis' -Schwere $schwere -Titel ('Befehl beim Bauen (Unreal ' + $schritt + ')') `
                    -Beschreibung ('Diese Unreal-Projektdatei enthaelt einen Befehl, den die Unreal-Build-Werkzeuge beim Bauen automatisch ausfuehren. Auffaellig: ' + $b.Beschreibung + '.') `
                    -Wert (Get-ProjektSichtbar $cmd) -Empfehlung 'Projekt nicht bauen. Den Befehl mit der Bereinigung entfernen (die Datei wird vorher gesichert).' `
                    -Aktion (Get-ProjektAktionJson -D $D -JsonPfad $pfad -Modus EintragEntfernen -Eintrag $eintrag) -Name $pfad `
                    -Zeile (Get-ProjektZeileAusIndex -D $D -Index $eintrag.NS) -Bewertung $b
            }
        }
    }
}

function Get-ProjektZeileEntfernbar {
    param([AllowNull()][string]$Zeile)
    if ([string]::IsNullOrWhiteSpace($Zeile)) { return $false }
    $s = $Zeile.TrimEnd()
    if ($s.EndsWith('\', [System.StringComparison]::Ordinal) -or $s.EndsWith(',', [System.StringComparison]::Ordinal) -or $s.EndsWith('(', [System.StringComparison]::Ordinal) -or $s.EndsWith('[', [System.StringComparison]::Ordinal) -or $s.EndsWith('{', [System.StringComparison]::Ordinal) -or $s.EndsWith(':', [System.StringComparison]::Ordinal)) { return $false }
    $offen = 0
    foreach ($c in $s.ToCharArray()) {
        if ($c -eq [char]'(' -or $c -eq [char]'[' -or $c -eq [char]'{') { $offen++ }
        elseif ($c -eq [char]')' -or $c -eq [char]']' -or $c -eq [char]'}') { $offen-- }
    }
    return ($offen -eq 0)
}

function Find-ProjektPython {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    $ord = [System.StringComparison]::Ordinal
    $auto = ([string]::Equals($D.Art, 'PythonAuto', [System.StringComparison]::OrdinalIgnoreCase))
    $hatExec = ($t.IndexOf('exec', $ord) -ge 0 -or $t.IndexOf('eval', $ord) -ge 0 -or $t.IndexOf('compile', $ord) -ge 0)
    $hatProz = ($t.IndexOf('subprocess', $ord) -ge 0 -or $t.IndexOf('os.system', $ord) -ge 0 -or $t.IndexOf('os.popen', $ord) -ge 0 -or $t.IndexOf('startfile', $ord) -ge 0)
    if (-not $hatExec -and -not $hatProz) { return }
    $gemeldet = [System.Collections.Generic.HashSet[int]]::new()
    $anzahl = 0
    $wo = 'beim Ausfuehren oder Importieren'
    if ($auto) { $wo = 'automatisch (z. B. bei "pip install", beim Import des Pakets oder beim Start von pytest)' }
    if ($hatExec) {
        foreach ($m in $Mu.PyExec.Matches($t)) {
            $zeile = Get-ProjektZeileAusIndex -D $D -Index $m.Index
            if ($gemeldet.Contains($zeile) -or $D.Abgedeckt.Contains($zeile)) { continue }
            $zt = Get-ProjektZeilenText -D $D -Zeile $zeile
            $modul = ($zt.Length -gt 0 -and $zt[0] -ne [char]' ' -and $zt[0] -ne [char]"`t")
            $dekod = $Mu.PyDekodierer.Match($zt)
            $laden = $Mu.PyDownload.Match($zt)
            if (-not $dekod.Success -and -not $laden.Success) { continue }
            if (-not $modul -and -not ($dekod.Success -and $laden.Success)) { continue }
            $zusatz = [System.Collections.Generic.List[object]]::new()
            if ($dekod.Success) { $zusatz.Add((Get-ProjektTreffer 'py-exec-dekodiert' 30 ('fuehrt dekodierten oder entpackten Text als Python-Code aus (' + $m.Value.TrimEnd('(').Trim() + ' + ' + $dekod.Value + ')') $null)) }
            if ($laden.Success) { $zusatz.Add((Get-ProjektTreffer 'py-exec-download' 35 'fuehrt Text aus dem Internet als Python-Code aus' $laden.Value)) }
            $b = Get-ProjektBewertung -Text $zt -Gruppe 'Python' -Zusatz $zusatz.ToArray()
            $schwere = 'Hoch'; if ($auto -or $b.Punkte -ge 80) { $schwere = 'Kritisch' }
            $aktion = $null
            if (Get-ProjektZeileEntfernbar $zt) { $aktion = Get-ProjektAktionZeilen -D $D -Zeilen @($zeile) }
            [void]$gemeldet.Add($zeile)
            Get-ProjektRoh -D $D -Kategorie 'Python-Code' -Schwere $schwere -Titel 'Python fuehrt versteckten Code aus' `
                -Beschreibung ('In Zeile ' + $zeile + ' wird verschluesselter, gepackter oder heruntergeladener Text als Python-Code ausgefuehrt. Das laeuft ' + $wo + '. Normale Projekte brauchen so etwas nicht; es ist ein typischer Weg, Schadcode zu verstecken. Auffaellig: ' + $b.Beschreibung + '.') `
                -Wert $zt -Empfehlung 'Das Projekt nicht installieren oder ausfuehren. Die Zeile mit der Bereinigung entfernen (die Datei wird vorher gesichert) oder das Projekt loeschen.' `
                -Aktion $aktion -Name $D.Name -Zeile $zeile -Bewertung $b
            $anzahl++
            if ($anzahl -ge 5) { return }
        }
    }
    if ($hatProz) {
        foreach ($m in $Mu.PyProzess.Matches($t)) {
            $zeile = Get-ProjektZeileAusIndex -D $D -Index $m.Index
            if ($gemeldet.Contains($zeile) -or $D.Abgedeckt.Contains($zeile)) { continue }
            $zt = Get-ProjektZeilenText -D $D -Zeile $zeile
            $laden = $Mu.PyDownload.Match($zt)
            $zusatz = @()
            if ($laden.Success) { $zusatz = @((Get-ProjektTreffer 'py-prozess-download' 20 'startet ein Programm zusammen mit einem Download' $laden.Value)) }
            $b = Get-ProjektBewertung -Text $zt -Gruppe 'Befehl' -Zusatz $zusatz
            if ($b.Punkte -lt 25) { continue }
            $schwere = Get-ProjektStufe -Punkte $b.Punkte -Zuschlag 1
            if ($auto) { $schwere = 'Kritisch' }
            $aktion = $null
            if (Get-ProjektZeileEntfernbar $zt) { $aktion = Get-ProjektAktionZeilen -D $D -Zeilen @($zeile) }
            [void]$gemeldet.Add($zeile)
            Get-ProjektRoh -D $D -Kategorie 'Python-Code' -Schwere $schwere -Titel 'Python startet ein Programm mit Download' `
                -Beschreibung ('In Zeile ' + $zeile + ' startet das Python-Skript ein anderes Programm mit auffaelligen Befehlen. Das laeuft ' + $wo + '. Auffaellig: ' + $b.Beschreibung + '.') `
                -Wert $zt -Empfehlung 'Das Projekt nicht installieren oder ausfuehren. Die Zeile mit der Bereinigung entfernen (die Datei wird vorher gesichert) oder das Projekt loeschen.' `
                -Aktion $aktion -Name $D.Name -Zeile $zeile -Bewertung $b
            $anzahl++
            if ($anzahl -ge 5) { return }
        }
    }
}

function Find-ProjektPth {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z, [switch]$Binaer)
    if ($null -eq $D.Bytes) { return }
    $bw = Get-WaechterPthBewertung -Pfad ([string]$D.Pfad) -Bytes ([byte[]]$D.Bytes)
    foreach ($e in $bw.Fehler) {
        if ($null -ne $Z) { Write-ProjektElementFehler -Z $Z -Pruefung 'Finder-Modul pruefen' -Pfad ([string]$e.Pfad) -Fehler $e.Fehler }
        else { Write-WaechterElementFehler -Kontext $null -Pruefung 'Finder-Modul pruefen' -Fehler ([string]$e.Pfad + ': ' + [string]$e.Fehler) }
    }
    if ($null -ne $Z) { foreach ($fd in $bw.Finder) { Find-ProjektPthFinder -Z $Z -D $D -Finder $fd } }
    if ([string]::IsNullOrEmpty([string]$bw.Schwere)) { return }
    $umgebung = ([int]$D.Modus -eq 17)
    $schwere = [string]$bw.Schwere
    $punkte = [int]$bw.Punkte
    $ind = [System.Collections.Generic.List[string]]::new()
    foreach ($x in $bw.Indikatoren) { $ind.Add([string]$x) }
    $texte = [System.Collections.Generic.List[string]]::new()
    foreach ($x in $bw.Texte) { $texte.Add([string]$x) }
    $nummern = [System.Collections.Generic.List[int]]::new()
    $polster = $null
    foreach ($u in $bw.Zeilen) {
        $nummern.Add([int]$u.Nummer)
        Find-ProjektReferenzen -Z $Z -Text ([string]$u.Text)
        if ($null -eq $polster) { $polster = Get-ProjektPolsterZusatz -Text ([string]$u.Text) }
    }
    if ($null -ne $polster -and -not $ind.Contains([string]$polster.Name)) {
        $ind.Add([string]$polster.Name); $punkte += [int]$polster.Gewicht; $texte.Add([string]$polster.Beschreibung)
        if ((Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Hoch')) { $schwere = 'Hoch' }
    }
    if ($umgebung) { if ((Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Hoch')) { return } }
    elseif ((Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Mittel')) { $schwere = 'Mittel' }
    $n = [int]$bw.Unbekannt
    $anzahl = 'steht eine solche Zeile, die zu keiner bekannten Vorlage passt'
    if ($n -gt 1) { $anzahl = 'stehen ' + $n + ' solche Zeilen, die zu keiner bekannten Vorlage passen' }
    $beschr = 'Python fuehrt in einer .pth-Datei jede Zeile, die mit "import" beginnt, bei jedem Start aus, sobald die Datei im Ordner site-packages liegt (z. B. nach "pip install"). In dieser Datei ' + $anzahl + '; normale Projekte brauchen das nur selten.'
    $empf = 'Installier das Projekt nicht und kopier die Datei nicht nach site-packages, bevor du die Zeilen geprueft hast. Entferne sie mit der Bereinigung (die Datei wird vorher gesichert) oder loesch das Projekt, wenn du der Quelle nicht vertraust.'
    if ($umgebung) {
        $beschr = 'Die .pth-Datei liegt in einer Python-Umgebung des Projekts. Python fuehrt ihre import-Zeilen bei jedem Start dieser Umgebung automatisch aus. Darin ' + $anzahl + '.'
        $empf = 'Starte Python aus dieser Umgebung nicht, bevor du die Zeile geprueft hast. Entferne sie mit der Bereinigung (die Datei wird vorher gesichert) oder loesch die Umgebung und leg sie neu an.'
    }
    if ($texte.Count -gt 0) { $beschr += ' Auffaellig: ' + ($texte.ToArray() -join '; ') + '.' }
    if ($bw.Versteckt) { $beschr += ' Mindestens eine dieser Zeilen steht hinter einem unueblichen Zeilenende (z. B. Seitenvorschub oder U+2028): Im Editor sieht sie wie ein Teil der Zeile davor aus, Python ab Version 3.13 fuehrt sie trotzdem aus.' }
    foreach ($g in $bw.Gruende) { $beschr += ' ' + [string]$g }
    $utf16 = ([string]$D.Kodierung).StartsWith('UTF16', [System.StringComparison]::Ordinal)
    $aktion = $null
    if ($Binaer -or $utf16 -or $n -gt $nummern.Count) {
        if ($Binaer) { $beschr += ' Die Datei enthaelt ausserdem Binaerdaten (Nullbytes). Python liest sie trotzdem und fuehrt die import-Zeilen aus; das tarnt den Code vor Editoren und Scannern.' }
        if ($utf16) { $beschr += ' Die Datei beginnt mit der Kennung fuer UTF-16 (FF FE bzw. FE FF). Editoren zeigen darum anderen Text an, als Python liest: Python liest die Bytes einzeln und fuehrt die import-Zeilen dahinter aus.' }
        $empf = 'Installier das Projekt nicht und starte kein Python, das diese Datei liest. Verschieb die Datei mit der Bereinigung in Quarantaene oder loesch das Projekt, wenn du der Quelle nicht vertraust.'
        $aktion = Get-ProjektAktionDatei -D $D
    } else {
        $aktion = Get-ProjektAktionZeilen -D $D -Zeilen $nummern.ToArray()
    }
    Get-ProjektRoh -D $D -Kategorie 'Python-Code' -Schwere $schwere -Titel 'Python fuehrt beim Start Code aus einer .pth-Datei aus' -Beschreibung $beschr `
        -Wert (Get-ProjektSichtbar ([string]$bw.Zeile)) -Empfehlung $empf -Aktion $aktion -Name $D.Name -Zeile ([int]$bw.Nummer) `
        -Bewertung @{ Punkte = $punkte; Indikatoren = [string[]]$ind.ToArray() } -Daten @{ Ausgefuehrt = [int]$bw.Ausgefuehrt; Unbekannt = $n; Kodierung = [string]$bw.Kodierung } `
        -Abdecken $nummern.ToArray()
}

function Find-ProjektPthFinder {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][object]$Finder)
    $pfad = [string]$Finder.Pfad
    $fi = $null
    try { $fi = [System.IO.FileInfo]::new($pfad) }
    catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Finder-Modul pruefen' -Pfad $pfad -Fehler $_; return }
    $eintrag = @{ F = $fi; A = 'Python'; W = $D.Wurzel; R = $D.R; M = $D.Modus; Tiefe = $D.Tiefe; Endung = '.py'; Quelle = $null; Auto = $false }
    $DF = Get-ProjektDateiKontext -Z $Z -E $eintrag -Inhalt $null
    if (-not [string]::IsNullOrEmpty([string]$Finder.Sha256)) { $DF.Hash = [string]$Finder.Sha256 }
    $merkmale = @($Finder.Texte) -join '; '
    $name = [string]$Finder.Name
    Get-ProjektRoh -D $DF -Kategorie 'Python-Code' -Schwere ([string]$Finder.Schwere) -Titel ('Python laedt beim Start ein Modul mit auffaelligem Code (' + $name + ')') `
        -Beschreibung ('Die Datei ' + $D.Name + ' laedt bei jedem Python-Start das Modul ' + $name + ' (Editable-Installation). Darin steht Code mit Merkmalen, wie sie Schadcode nutzt: ' + $merkmale + '.') `
        -Wert $merkmale -Empfehlung 'Starte kein Python, das diese .pth-Datei liest. Verschieb das Modul mit der Bereinigung in Quarantaene oder loesch die Umgebung bzw. das Projekt, wenn du der Quelle nicht vertraust.' `
        -Aktion (Get-ProjektAktionDatei -D $DF) -Name $name -Bewertung @{ Punkte = [int]$Finder.Punkte; Indikatoren = [string[]]$Finder.Indikatoren } -Daten @{ Pth = [string]$D.Name }
    Get-ProjektFundeAusgabe -Z $Z -D $DF
}

function Find-ProjektRequirements {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $treffer = [System.Collections.Generic.List[int]]::new()
    $beispiel = $null
    foreach ($m in $Mu.PyQuelle.Matches($D.Text)) {
        if ($Mu.PyPypi.IsMatch($m.Value)) { continue }
        $z = Get-ProjektZeileAusIndex -D $D -Index $m.Index
        if (-not $treffer.Contains($z)) { $treffer.Add($z) }
        if ($null -eq $beispiel) { $beispiel = Get-ProjektZeilenText -D $D -Zeile $z }
        if ($treffer.Count -ge 20) { break }
    }
    if ($treffer.Count -eq 0) { return }
    Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Info' -Titel 'Python-Pakete aus fremder Quelle' `
        -Beschreibung ('In ' + $treffer.Count + ' Zeile(n) werden Pakete direkt aus Git, von einer Adresse oder aus einem fremden Paket-Index geladen statt von pypi.org. Das ist nicht automatisch schlecht, aber diese Pakete werden nicht von PyPI geprueft.') `
        -Wert $beispiel -Empfehlung 'Nur installieren, wenn du der Quelle vertraust.' -Name $D.Name -Zeile $treffer[0] -Abdecken @()
}

function Find-ProjektNuGetKonfig {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    if ($null -ne $Z -and [bool]$Z.Komplett) { return }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $t = [string]$D.Text
    if ($t.IndexOf('packageSource', $oic) -lt 0 -and $t.IndexOf('ClearTextPassword', $oic) -lt 0) { return }
    $x = $null
    $lesefehler = $null
    try { $x = Get-ProjektXmlAnalyse -Text $t } catch { $lesefehler = $_; $x = $null }
    if ($null -eq $x) {
        if ($null -eq $lesefehler) { $lesefehler = 'Die XML-Struktur ist nicht eindeutig lesbar.' }
        if ($null -ne $Z) { Write-ProjektElementFehler -Z $Z -Pruefung 'NuGet-Einstellungen lesen (nuget.config)' -Pfad ([string]$D.Pfad) -Fehler $lesefehler }
        return
    }
    $fremd = [System.Collections.Generic.List[string]]::new()
    $fremdZeile = 0
    $fremdAus = 0
    $abgeschaltet = Get-WaechterNuGetAbgeschaltet -Dokument $x.Doc
    for ($i = 0; $i -lt $x.Alle.Count; $i++) {
        $quellen = $x.Alle[$i]
        if ([string]::Equals($quellen.LocalName, 'add', $oic)) {
            if (-not [string]::Equals([string]$quellen.GetAttribute('key'), 'ClearTextPassword', $oic)) { continue }
            if (-not (Test-WaechterKlartextPasswort -Wert ([string]$quellen.GetAttribute('value')))) { continue }
            $feed = 'Zugangsdaten'
            $eltern = $quellen.ParentNode
            if ($null -ne $eltern -and $eltern.NodeType -eq [System.Xml.XmlNodeType]::Element) {
                $n = [System.Xml.XmlConvert]::DecodeName([string]$eltern.LocalName)
                if (-not [string]::IsNullOrEmpty($n)) { $feed = $n }
            }
            Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Mittel' -Titel ('nuget.config speichert ein Passwort im Klartext (' + $feed + ')') `
                -Beschreibung ('nuget.config speichert das Passwort fuer die Paketquelle "' + $feed + '" im Klartext (ClearTextPassword). Jedes Programm und jeder, der die Datei lesen kann, kennt damit das Passwort.') `
                -Wert 'ClearTextPassword (Wert wird nicht angezeigt)' `
                -Empfehlung 'Wurde die Datei weitergegeben (z. B. in einem Git-Repository), gilt das Passwort als bekannt: aender es beim Anbieter der Paketquelle. Trag es danach nicht im Klartext ein, sondern verschluesselt (Schluessel "Password") oder als Verweis auf eine Umgebungsvariable (%NAME%).' `
                -Aktion $null -Name ($feed + ' ClearTextPassword') -Zeile ([int]$x.Pos[$i].Z) -Bewertung @{ Punkte = 25; Indikatoren = @('nuget-klartext-passwort') }
            continue
        }
        if (-not [string]::Equals($quellen.LocalName, 'packageSources', $oic)) { continue }
        $nachClear = 0
        foreach ($e in $quellen.ChildNodes) {
            if ($e.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
            if ([string]::Equals($e.LocalName, 'clear', $oic)) { $nachClear = 0 }
            elseif ([string]::Equals($e.LocalName, 'add', $oic)) { $nachClear++ }
        }
        $geleert = $false
        foreach ($e in $quellen.ChildNodes) {
            if ($e.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
            if ([string]::Equals($e.LocalName, 'clear', $oic)) { $geleert = $true; continue }
            if (-not [string]::Equals($e.LocalName, 'add', $oic)) { continue }
            $wert = [string]$e.GetAttribute('value')
            $schluessel = [string]$e.GetAttribute('key')
            $aus = $abgeschaltet.Contains($schluessel)
            $quelle = Get-WaechterPaketQuelleUrteil -Wert $wert -Abgeschaltet:$aus
            $stufe = [string]$quelle.Schwere
            if ($stufe.Length -eq 0) { continue }
            $art = [string]$quelle.Art
            $unsicher = ([string]::Equals($art, 'http', $oic) -or [string]::Equals($art, 'ip', $oic) -or [string]::Equals($art, 'netzwerk', $oic))
            $anzeige = [string]$quelle.Anzeige
            $zi = Get-ProjektXmlIndex -X $x -Knoten $e -Ab $i
            if ($zi -lt 0) { continue }
            $zeile = [int]$x.Pos[$zi].Z
            if (-not [string]::Equals($stufe, 'Mittel', [System.StringComparison]::Ordinal)) {
                $eintrag = $schluessel + ' = ' + $anzeige
                if ($aus) { $eintrag += ' (abgeschaltet)'; $fremdAus++ }
                if ($fremd.Count -lt 20) { $fremd.Add($eintrag) }
                if ($fremdZeile -eq 0) { $fremdZeile = $zeile }
                continue
            }
            $ind = [System.Collections.Generic.List[string]]::new()
            if ($geleert) { $ind.Add('nuget-quellen-geleert') }
            $grund = $null
            if ($unsicher) { $ind.Add(('nuget-quelle-' + $art)) }
            if ([string]::Equals($art, 'http', $oic)) { $grund = 'nutzt unverschluesseltes http - jeder im Netz dazwischen kann Pakete beim Herunterladen austauschen' }
            elseif ([string]::Equals($art, 'ip', $oic)) { $grund = 'ist eine nackte IP-Adresse im Internet statt eines bekannten Anbieters' }
            elseif ([string]::Equals($art, 'netzwerk', $oic)) { $grund = 'zeigt auf eine Netzwerkfreigabe bzw. einen fremden Rechner - schon das Lesen der Quelle kann eine Windows-Anmeldung an diesen Rechner senden, und jeder mit Zugriff darauf kann Pakete unterschieben' }
            if ($quelle.Verschachtelt) {
                $ind.Add('verschachtelte-variable')
                if ($null -eq $grund) { $grund = 'enthaelt nach einmal Ersetzen noch eine Umgebungsvariable (%...%) - welche Quelle NuGet wirklich benutzt, laesst sich so nicht sicher sagen' }
                else { $grund = $grund + '; ausserdem bleibt nach einmal Ersetzen eine Umgebungsvariable (%...%) stehen' }
            }
            $aktion = $null
            $hash = Get-ProjektInhaltHash -D $D
            if ($hash) {
                $det = @{ DateiHash = $hash; Zeile = $zeile; Ausschnitt = (Get-ProjektXmlAusschnitt -Knoten $e -Attribut 'value'); Attribut = 'value'; XPath = (Get-ProjektXPath -Knoten $e); Modus = 'ElementEntfernen' }
                $aktion = New-WaechterAktion -Typ DateiBereinigen -Pfad $D.Pfad -Methode XmlElement -Details $det
            }
            $titel = 'Unsichere Paketquelle in nuget.config (' + $schluessel + ')'
            $beschr = 'Diese nuget.config fuegt die Paketquelle "' + $schluessel + '" hinzu. Diese Quelle ' + $grund + '. NuGet fragt sie beim Wiederherstellen der Pakete (Visual Studio, dotnet restore) zusaetzlich zu den anderen Quellen ab; so koennen manipulierte Pakete ins Projekt kommen.'
            $empf = 'Stell die Pakete nicht wieder her und bau das Projekt nicht, bevor du die Quelle geprueft hast. Entferne den Eintrag mit der Bereinigung (die Datei wird vorher gesichert); danach nutzt NuGet nur noch die uebrigen Paketquellen.'
            if ($geleert) {
                $titel = 'nuget.config ersetzt alle Paketquellen (' + $schluessel + ')'
                $beschr = 'Diese nuget.config loescht mit <clear/> alle bisherigen Paketquellen, auch nuget.org. Danach holt NuGet die Pakete von "' + $schluessel + '". Diese Quelle ' + $grund + '. So koennen beim Wiederherstellen der Pakete (Visual Studio, dotnet restore) manipulierte Pakete ins Projekt kommen.'
                if ($nachClear -le 1) { $empf = 'Stell die Pakete nicht wieder her und bau das Projekt nicht, bevor du die Quelle geprueft hast. Entferne den Eintrag mit der Bereinigung (die Datei wird vorher gesichert). Danach nennt diese nuget.config keine Paketquelle mehr; trag bei Bedarf nuget.org (https://api.nuget.org/v3/index.json) selbst wieder ein.' }
            }
            Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Mittel' -Titel $titel -Beschreibung $beschr -Wert $anzeige -Empfehlung $empf `
                -Aktion $aktion -Name $schluessel -Zeile $zeile -Bewertung @{ Punkte = 25; Indikatoren = [string[]]$ind.ToArray() }
        }
    }
    if ($fremd.Count -eq 0) { return }
    $beschr = 'In dieser nuget.config stehen ' + $fremd.Count + ' Paketquelle(n) ausserhalb von nuget.org. Das ist bei Firmen- oder Projekt-Feeds ueblich; NuGet laedt Pakete dann auch von dort.'
    if ($fremdAus -gt 0) { $beschr += ' ' + $fremdAus + ' davon sind unter disabledPackageSources abgeschaltet; NuGet nutzt sie erst, wenn jemand sie wieder einschaltet.' }
    Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Info' -Titel 'nuget.config nennt fremde Paketquellen' -Beschreibung $beschr `
        -Wert ($fremd -join '; ') -Empfehlung 'Pruef, ob du die Quellen kennst und ihnen vertraust.' -Name 'packageSources' -Zeile $fremdZeile `
        -Bewertung @{ Punkte = 0; Indikatoren = @('nuget-quelle-fremd') } -Abdecken @()
}

function Get-ProjektNpmQuelleArt {
    param([AllowNull()][string]$Wert)
    $o = [System.StringComparison]::Ordinal
    $lesarten = [System.Collections.Generic.List[string]]::new()
    $k = ([string]$Wert).Trim($script:WaechterAsciiLeerraum)
    if ($k.Length -ge 2 -and $k[0] -eq [char]39 -and $k[$k.Length - 1] -eq [char]39) { $lesarten.Add($k.Substring(1, $k.Length - 2)) }
    else {
        $lesarten.Add([string]$Wert)
        if ($k.Length -ge 2 -and $k[0] -eq [char]34 -and $k[$k.Length - 1] -eq [char]34) { $lesarten.Add((Get-ProjektJsonText -Roh $k)) }
    }
    $beste = $null
    $rang = 0
    foreach ($l in $lesarten) {
        $art = Get-WaechterPaketQuelleArt -Quelle $l -Offiziell $script:ProjektNpmOffiziell
        $r = 0
        if ([string]::Equals([string]$art, 'fremd', $o)) { $r = 1 } elseif ($null -ne $art) { $r = 2 }
        if ($r -gt $rang) { $rang = $r; $beste = [string]$art }
    }
    return $beste
}

function Get-ProjektNpmLesarten {
    param([AllowNull()][string]$Wert)
    $liste = [System.Collections.Generic.List[string]]::new()
    $k = ([string]$Wert).Trim($script:WaechterAsciiLeerraum)
    if ($k.Length -ge 2 -and $k[0] -eq [char]39 -and $k[$k.Length - 1] -eq [char]39) { $liste.Add($k.Substring(1, $k.Length - 2)); return ,$liste }
    if ($k.Length -ge 2 -and $k[0] -eq [char]34 -and $k[$k.Length - 1] -eq [char]34) { $liste.Add((Get-ProjektJsonText -Roh $k)); $liste.Add($k); return ,$liste }
    $sb = [System.Text.StringBuilder]::new($k.Length)
    $esc = $false
    foreach ($c in $k.ToCharArray()) {
        if ($esc) {
            if ($c -eq [char]92 -or $c -eq [char]';' -or $c -eq [char]'#') { [void]$sb.Append($c) } else { [void]$sb.Append([char]92).Append($c) }
            $esc = $false
            continue
        }
        if ($c -eq [char]';' -or $c -eq [char]'#') { break }
        if ($c -eq [char]92) { $esc = $true; continue }
        [void]$sb.Append($c)
    }
    if ($esc) { [void]$sb.Append([char]92) }
    $liste.Add($sb.ToString().Trim($script:WaechterAsciiLeerraum))
    return ,$liste
}

function Find-ProjektNpmStart {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $ord = [System.StringComparison]::Ordinal
    $starts = Get-ProjektZeilenStarts -D $D
    for ($zn = 1; $zn -le $starts.Count; $zn++) {
        $s = (Get-ProjektZeilenText -D $D -Zeile $zn).Trim($script:WaechterAsciiLeerraum)
        if ($s.Length -eq 0 -or $s[0] -eq [char]'#' -or $s[0] -eq [char]';') { continue }
        $m = $Mu.NpmStart.Match($s)
        if (-not $m.Success) { continue }
        $schluessel = $m.Groups['k'].Value
        $istNode = [string]::Equals($schluessel, 'node-options', $ord)
        $best = $null; $bestRang = 0
        foreach ($l in (Get-ProjektNpmLesarten -Wert $m.Groups['v'].Value)) {
            if ($istNode) {
                foreach ($v in (Get-ProjektStartZiele -Art 'node' -Wert $l)) {
                    $rolle = [string]$v.Rolle
                    $ort = $rolle
                    if ([string]::Equals($rolle, 'skript', $ord)) {
                        $ort = Get-ProjektStartPfadOrt -Pfad ([string]$v.Ziel) -D $D
                        if ([string]::Equals($ort, 'projekt', $ord)) {
                            if ($null -ne $Z) { Add-ProjektGeladen -Z $Z -D $D -Text ([string]$v.Ziel) -Endung '.js' -Auto $true }
                            continue
                        }
                        if ([string]::Equals($ort, 'name', $ord)) { continue }
                    }
                    $r = Get-ProjektStartOrtRang -Ort $ort
                    if ($r -gt $bestRang) { $bestRang = $r; $best = @{ Ziel = [string]$v.Ziel; Ort = $ort; Flagge = [string]$v.Flagge; Rolle = $rolle } }
                }
                continue
            }
            $p = $l.Trim($script:WaechterAsciiLeerraum).Trim([char]34).Trim($script:WaechterAsciiLeerraum)
            if ($p.Length -eq 0) { continue }
            $ort = Get-ProjektStartPfadOrt -Pfad $p -D $D
            if ($null -eq $ort -or [string]::Equals($ort, 'system', $ord)) { continue }
            $blatt = $p.Replace([char]'/', [char]92)
            $blatt = $blatt.Substring($blatt.LastIndexOf([char]92) + 1)
            if ($Mu.NpmShellBekannt.IsMatch($blatt) -and ([string]::Equals($ort, 'name', $ord) -or [string]::Equals($ort, 'ausserhalb', $ord) -or [string]::Equals($ort, 'variable', $ord))) { continue }
            $r = Get-ProjektStartOrtRang -Ort $ort
            if ($r -gt $bestRang) { $bestRang = $r; $best = @{ Ziel = $p; Ort = $ort; Flagge = $null; Rolle = 'shell' } }
        }
        if ($null -eq $best) { continue }
        $ort = [string]$best.Ort
        $schwere = 'Mittel'; if ($bestRang -ge 5) { $schwere = 'Hoch' }
        $ziel = Get-ProjektSichtbar ([string]$best.Ziel)
        $flagge = Get-ProjektSichtbar ([string]$best.Flagge)
        $empf = 'Fuehr in diesem Projekt weder "npm install" noch "npm run" aus, bevor du die Einstellung geprueft hast. Entferne die Zeile sonst mit der Bereinigung (die Datei wird vorher gesichert).'
        $ind = [System.Collections.Generic.List[string]]::new()
        if ($istNode) {
            $ind.Add('npm-node-options')
            $titel = '.npmrc laedt fremden Code in npm-Skripte (node-options)'
            $was = 'laedt Node.js vor jedem dieser Skripte die Datei "' + $ziel + '" (' + $flagge + ')'
            if ([string]::Equals($ort, 'inline', $ord)) { $was = 'fuehrt Node.js vor jedem dieser Skripte Code aus, der direkt in der Einstellung steht (' + $flagge + ')'; $ind.Add('node-vorladen-inline') }
            elseif ([string]::Equals($ort, 'inspect', $ord)) {
                $titel = '.npmrc oeffnet einen Debug-Anschluss (node-options)'
                $was = 'oeffnet Node.js einen Debug-Anschluss fuer alle Rechner im Netzwerk (' + $flagge + '); wer ihn erreicht, kann Code auf deinem Rechner ausfuehren'
                $empf = 'Nutze das nur in einem Netzwerk, dem du vertraust, oder binde den Debug-Anschluss nur an 127.0.0.1 (nur dieser Rechner). Entferne die Zeile sonst mit der Bereinigung (die Datei wird vorher gesichert).'
                $ind.Add('node-inspect-offen')
            } else { $ind.Add('node-vorladen') }
            $beschr = 'Diese .npmrc setzt die npm-Einstellung node-options. npm gibt sie an jedes Skript weiter, das es startet ("npm install" mit den Installations-Skripten aller Pakete, "npm run" ...): dann ' + $was + '.'
        } else {
            $ind.Add('npm-script-shell')
            $titel = '.npmrc startet npm-Skripte ueber ein anderes Programm (script-shell)'
            $beschr = 'Diese .npmrc setzt die npm-Einstellung script-shell auf "' + $ziel + '". npm startet dann jedes Skript ueber dieses Programm, bei "npm install" auch die Installations-Skripte aller Pakete.'
        }
        $punkte = 25
        if ([string]::Equals($ort, 'benutzer', $ord)) { $beschr += ' Das Ziel liegt in einem Benutzer- oder Temp-Ordner, nicht im Projekt.'; $ind.Add('start-benutzerpfad'); $punkte = 50 }
        elseif ([string]::Equals($ort, 'netzwerk', $ord)) { $beschr += ' Das Ziel liegt auf einem anderen Rechner im Netzwerk.'; $ind.Add('start-netzwerk'); $punkte = 50 }
        elseif ([string]::Equals($ort, 'ausserhalb', $ord)) { $beschr += ' Das Ziel liegt ausserhalb des Projekts.'; $ind.Add('start-ausserhalb'); $punkte = 35 }
        elseif ([string]::Equals($ort, 'inline', $ord)) { $punkte = 60 }
        elseif ([string]::Equals($ort, 'name', $ord)) { $beschr += ' Das Programm ist nur ein Name ohne Ordner; Windows sucht es beim Start auch im Projektordner.' }
        elseif ([string]::Equals($ort, 'variable', $ord)) { $beschr += ' Das Ziel beginnt mit einer Variablen und wird erst beim Start festgelegt.' }
        elseif ([string]::Equals($ort, 'projekt', $ord)) { $beschr += ' Das Programm liegt im Projekt selbst und ist kein Quelltext, den du lesen kannst.' }
        Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere $schwere -Titel $titel -Beschreibung $beschr `
            -Wert ($schluessel + '=' + (Get-ProjektSichtbar $m.Groups['v'].Value.Trim($script:WaechterAsciiLeerraum))) -Empfehlung $empf `
            -Aktion (Get-ProjektAktionZeilen -D $D -Zeilen @($zn)) -Name $schluessel -Zeile $zn -Bewertung @{ Punkte = $punkte; Indikatoren = [string[]]$ind.ToArray() }
    }
}

function Find-ProjektNpmKonfig {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $t = [string]$D.Text
    if ($t.IndexOf('node-options', [System.StringComparison]::Ordinal) -ge 0 -or $t.IndexOf('script-shell', [System.StringComparison]::Ordinal) -ge 0) { Find-ProjektNpmStart -D $D -Z $Z }
    if ($t.IndexOf('registry', $oic) -lt 0) { return }
    $fremd = [System.Collections.Generic.List[string]]::new()
    $fremdZeile = 0
    $starts = Get-ProjektZeilenStarts -D $D
    for ($zn = 1; $zn -le $starts.Count; $zn++) {
        $s = (Get-ProjektZeilenText -D $D -Zeile $zn).Trim($script:WaechterAsciiLeerraum)
        if ($s.Length -eq 0 -or $s[0] -eq [char]'#' -or $s[0] -eq [char]';') { continue }
        $m = $Mu.NpmRegistry.Match($s)
        if (-not $m.Success) { continue }
        $wert = $m.Groups['v'].Value
        $art = Get-ProjektNpmQuelleArt -Wert $wert
        if ([string]::IsNullOrEmpty($art)) { continue }
        $schluessel = $m.Groups['k'].Value
        $anzeige = $schluessel + '=' + (Get-WaechterQuelleAnzeige -Quelle $wert.Trim($script:WaechterAsciiLeerraum))
        if ([string]::Equals($art, 'fremd', $oic)) {
            if ($fremd.Count -lt 20) { $fremd.Add($anzeige) }
            if ($fremdZeile -eq 0) { $fremdZeile = $zn }
            continue
        }
        $grund = 'nutzt unverschluesseltes http - jeder im Netz dazwischen kann Pakete beim Herunterladen austauschen'
        if ([string]::Equals($art, 'ip', $oic)) { $grund = 'ist eine nackte IP-Adresse im Internet statt eines bekannten Anbieters' }
        elseif ([string]::Equals($art, 'netzwerk', $oic)) { $grund = 'zeigt auf eine Netzwerkfreigabe bzw. einen fremden Rechner - jeder mit Zugriff darauf kann Pakete unterschieben' }
        Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Niedrig' -Titel 'Unsichere npm-Paketquelle (.npmrc)' `
            -Beschreibung ('Diese .npmrc laesst npm Pakete von einer anderen Quelle laden (' + $schluessel + '). Die Quelle ' + $grund + '. Bei "npm install" in diesem Ordner kommen die Pakete dann von dort.') `
            -Wert $anzeige -Empfehlung 'Fuehr "npm install" in diesem Projekt erst aus, wenn du die Quelle kennst. Entferne die Zeile sonst mit der Bereinigung (die Datei wird vorher gesichert); dann nutzt npm wieder die Quelle aus deinen eigenen Einstellungen (normalerweise registry.npmjs.org).' `
            -Aktion (Get-ProjektAktionZeilen -D $D -Zeilen @($zn)) -Name $schluessel -Zeile $zn -Bewertung @{ Punkte = 10; Indikatoren = @(('npm-quelle-' + $art)) }
    }
    if ($fremd.Count -eq 0) { return }
    Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Info' -Titel '.npmrc nennt eine fremde Paketquelle' `
        -Beschreibung ('In dieser .npmrc stehen ' + $fremd.Count + ' Paketquelle(n) ausserhalb von registry.npmjs.org. Firmen-Registries sind ueblich; npm laedt die Pakete dann von dort.') `
        -Wert ($fremd -join '; ') -Empfehlung 'Pruef, ob du die Quelle kennst und ihr vertraust.' -Name 'registry' -Zeile $fremdZeile `
        -Bewertung @{ Punkte = 0; Indikatoren = @('npm-quelle-fremd') } -Abdecken @()
}

function Get-ProjektYarnWert {
    param([AllowNull()][string]$Roh, [bool]$Yaml)
    $k = ([string]$Roh).Trim($script:WaechterAsciiLeerraum)
    if ($k.Length -eq 0) { return $null }
    if ($k[0] -eq [char]34) {
        $i = 1
        while ($i -lt $k.Length) {
            if ($k[$i] -eq [char]92) { $i += 2; continue }
            if ($k[$i] -eq [char]34) { break }
            $i++
        }
        if ($i -ge $k.Length) { return $k }
        return (Get-ProjektJsonText -Roh $k.Substring(0, $i + 1))
    }
    if (-not $Yaml) { return $k }
    if ($k[0] -eq [char]39) {
        $sb = [System.Text.StringBuilder]::new($k.Length)
        $i = 1
        while ($i -lt $k.Length) {
            if ($k[$i] -eq [char]39) {
                if ($i + 1 -lt $k.Length -and $k[$i + 1] -eq [char]39) { [void]$sb.Append([char]39); $i += 2; continue }
                return $sb.ToString()
            }
            [void]$sb.Append($k[$i])
            $i++
        }
        return $k
    }
    $j = $k.IndexOf(' #', [System.StringComparison]::Ordinal)
    $j2 = $k.IndexOf("`t#", [System.StringComparison]::Ordinal)
    if ($j2 -ge 0 -and ($j -lt 0 -or $j2 -lt $j)) { $j = $j2 }
    if ($j -ge 0) { $k = $k.Substring(0, $j).Trim($script:WaechterAsciiLeerraum) }
    if ($k.Length -eq 0) { return $null }
    return $k
}

function Find-ProjektYarnKonfig {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $ord = [System.StringComparison]::Ordinal
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $datei = [System.IO.Path]::GetFileName([string]$D.Pfad)
    $yml = $datei.EndsWith('.yml', $oic)
    $fremd = [System.Collections.Generic.List[string]]::new()
    $fremdZeile = 0
    $plugins = $false
    $starts = Get-ProjektZeilenStarts -D $D
    for ($zn = 1; $zn -le $starts.Count; $zn++) {
        $zeile = (Get-ProjektZeilenText -D $D -Zeile $zn).TrimEnd($script:WaechterAsciiLeerraum)
        $s = $zeile.TrimStart($script:WaechterAsciiLeerraum)
        if ($s.Length -eq 0 -or $s[0] -eq [char]'#') { continue }
        $schluessel = $null; $roh = $null; $oben = $true; $rolle = $null
        if ($yml) {
            $m = $Mu.YarnZeileYml.Match($zeile)
            if ($m.Success) {
                $schluessel = $m.Groups['k'].Value
                $oben = ($m.Groups['e'].Length -eq 0 -and -not $m.Groups['l'].Success)
                if ($oben) { $plugins = [string]::Equals($schluessel, 'plugins', $ord) }
                if ($oben -and [string]::Equals($schluessel, 'yarnPath', $ord)) { $rolle = 'yarn' }
                elseif ($plugins -and -not $oben -and [string]::Equals($schluessel, 'path', $ord)) { $rolle = 'plugin' }
                elseif ([string]::Equals($schluessel, 'npmRegistryServer', $ord)) { $rolle = 'quelle' }
                $roh = $m.Groups['v'].Value
            } elseif ($plugins) {
                $l = $Mu.YarnListe.Match($zeile)
                if ($l.Success) { $rolle = 'plugin'; $schluessel = 'plugins'; $oben = $false; $roh = $l.Groups['v'].Value }
                elseif ($zeile[0] -ne [char]' ' -and $zeile[0] -ne [char]9) { $plugins = $false }
            }
        } else {
            $m = $Mu.YarnZeileKlassik.Match($s)
            if ($m.Success) {
                $schluessel = $m.Groups['k'].Value
                if ($schluessel[0] -eq [char]34) { $schluessel = Get-ProjektJsonText -Roh $schluessel }
                if ([string]::Equals($schluessel, 'yarn-path', $ord)) { $rolle = 'yarn' }
                elseif ($Mu.YarnRegistryKlassik.IsMatch($schluessel)) { $rolle = 'quelle' }
                $roh = $m.Groups['v'].Value
            }
        }
        if ($null -eq $rolle) { continue }
        $wert = Get-ProjektYarnWert -Roh $roh -Yaml $yml
        if ([string]::IsNullOrEmpty($wert)) { continue }
        $aktion = $null
        if ($oben -and -not [string]::Equals($rolle, 'plugin', $ord)) { $aktion = Get-ProjektAktionZeilen -D $D -Zeilen @($zn) }
        if ([string]::Equals($rolle, 'quelle', $ord)) {
            $art = Get-ProjektNpmQuelleArt -Wert $wert
            if ([string]::IsNullOrEmpty($art)) { continue }
            $anzeige = $schluessel + ' ' + (Get-WaechterQuelleAnzeige -Quelle $wert)
            if ([string]::Equals($art, 'fremd', $oic)) {
                if ($fremd.Count -lt 20) { $fremd.Add($anzeige) }
                if ($fremdZeile -eq 0) { $fremdZeile = $zn }
                continue
            }
            $grund = 'nutzt unverschluesseltes http - jeder im Netz dazwischen kann Pakete beim Herunterladen austauschen'
            if ([string]::Equals($art, 'ip', $oic)) { $grund = 'ist eine nackte IP-Adresse im Internet statt eines bekannten Anbieters' }
            elseif ([string]::Equals($art, 'netzwerk', $oic)) { $grund = 'zeigt auf eine Netzwerkfreigabe bzw. einen fremden Rechner - jeder mit Zugriff darauf kann Pakete unterschieben' }
            $empf = 'Fuehr "yarn install" in diesem Projekt erst aus, wenn du die Quelle kennst.'
            if ($null -ne $aktion) { $empf += ' Entferne die Zeile sonst mit der Bereinigung (die Datei wird vorher gesichert); dann nutzt Yarn wieder die Quelle aus deinen eigenen Einstellungen.' }
            else { $empf += ' Entferne den Eintrag sonst in einem Editor.' }
            Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Niedrig' -Titel ('Unsichere Paketquelle fuer Yarn (' + $datei + ')') `
                -Beschreibung ('Diese ' + $datei + ' laesst Yarn Pakete von einer anderen Quelle laden (' + $schluessel + '). Die Quelle ' + $grund + '. Bei "yarn install" in diesem Ordner kommen die Pakete dann von dort.') `
                -Wert $anzeige -Empfehlung $empf -Aktion $aktion -Name $schluessel -Zeile $zn -Bewertung @{ Punkte = 10; Indikatoren = @(('yarn-quelle-' + $art)) }
            continue
        }
        $ort = Get-ProjektStartPfadOrt -Pfad $wert -D $D
        if ([string]::Equals($ort, 'name', $ord)) { $ort = 'projekt' }
        if ([string]::Equals($ort, 'projekt', $ord)) {
            if ([string]::Equals($rolle, 'yarn', $ord) -and $null -ne $Z) {
                $rel = $wert.Replace([char]'/', [char]92)
                while ($rel.StartsWith('.\', $ord)) { $rel = $rel.Substring(2) }
                if (-not $rel.StartsWith('.yarn\releases\', $oic)) { Add-ProjektGeladen -Z $Z -D $D -Text $wert -Endung '.js' -Auto $true }
            }
            continue
        }
        $rang = Get-ProjektStartOrtRang -Ort $ort
        if ($rang -le 1) { continue }
        $schwere = 'Mittel'; $punkte = 25
        if ($rang -ge 5) { $schwere = 'Hoch'; $punkte = 50 } elseif ($rang -eq 4) { $punkte = 35 }
        $ziel = Get-ProjektSichtbar $wert
        $ind = [System.Collections.Generic.List[string]]::new()
        if ([string]::Equals($rolle, 'yarn', $ord)) {
            $ind.Add('yarn-pfad')
            $titel = $datei + ' startet statt Yarn eine andere Datei (' + $schluessel + ')'
            $beschr = 'Diese ' + $datei + ' setzt die Yarn-Einstellung ' + $schluessel + '. Yarn fuehrt dann bei jedem Befehl in diesem Ordner ("yarn", "yarn install", "yarn run" ...) statt sich selbst die Datei "' + $ziel + '" aus.'
        } else {
            $ind.Add('yarn-plugin')
            $titel = $datei + ' laedt ein Yarn-Plugin aus einem anderen Ordner'
            $beschr = 'Diese ' + $datei + ' nennt unter plugins die Datei "' + $ziel + '". Yarn laedt und startet sie bei jedem Befehl in diesem Ordner.'
        }
        if ([string]::Equals($ort, 'benutzer', $ord)) { $beschr += ' Die Datei liegt in einem Benutzer- oder Temp-Ordner, nicht im Projekt.'; $ind.Add('start-benutzerpfad') }
        elseif ([string]::Equals($ort, 'netzwerk', $ord)) { $beschr += ' Die Datei liegt auf einem anderen Rechner im Netzwerk.'; $ind.Add('start-netzwerk') }
        elseif ([string]::Equals($ort, 'ausserhalb', $ord)) { $beschr += ' Die Datei liegt ausserhalb des Projekts.'; $ind.Add('start-ausserhalb') }
        elseif ([string]::Equals($ort, 'variable', $ord)) { $beschr += ' Der Pfad beginnt mit einer Variablen und wird erst beim Start festgelegt.' }
        $empf = 'Fuehr in diesem Projekt keinen yarn-Befehl aus, bevor du die Einstellung geprueft hast.'
        if ($null -ne $aktion) { $empf += ' Entferne die Zeile sonst mit der Bereinigung (die Datei wird vorher gesichert); dann startet Yarn wieder sich selbst.' }
        else { $empf += ' Entferne den Eintrag sonst in einem Editor.' }
        Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere $schwere -Titel $titel -Beschreibung $beschr `
            -Wert (Get-ProjektSichtbar $s) -Empfehlung $empf -Aktion $aktion -Name $schluessel -Zeile $zn `
            -Bewertung @{ Punkte = $punkte; Indikatoren = [string[]]$ind.ToArray() }
    }
    if ($fremd.Count -eq 0) { return }
    Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere 'Info' -Titel ($datei + ' nennt eine fremde Paketquelle') `
        -Beschreibung ('In dieser ' + $datei + ' stehen ' + $fremd.Count + ' Paketquelle(n) ausserhalb von registry.yarnpkg.com und registry.npmjs.org. Firmen-Registries sind ueblich; Yarn laedt die Pakete dann von dort.') `
        -Wert ($fremd -join '; ') -Empfehlung 'Pruef, ob du die Quelle kennst und ihr vertraust.' -Name 'registry' -Zeile $fremdZeile `
        -Bewertung @{ Punkte = 0; Indikatoren = @('yarn-quelle-fremd') } -Abdecken @()
}

function Find-ProjektSkript {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $gruppe = Get-ProjektGruppe -Endung $D.Endung
    Find-ProjektReferenzen -Z $Z -Text $D.Text
    $g = Find-ProjektGanzeDatei -D $D -Gruppe $gruppe
    if ($null -eq $g) { return }
    $b = $g.Bewertung
    $offen = [System.Collections.Generic.List[int]]::new()
    foreach ($zn in $g.Zeilen) { if (-not $D.Abgedeckt.Contains($zn)) { $offen.Add($zn) } }
    if ($g.Zeilen.Count -gt 0 -and $offen.Count -eq 0) { return }
    $zuschlag = 0
    $versteckt = $false
    try { $versteckt = (($D.Info.Attributes -band [System.IO.FileAttributes]::Hidden) -ne 0) } catch { $versteckt = $false }
    if ($versteckt) { $zuschlag = 1 }
    $schwere = Get-ProjektStufe -Punkte $b.Punkte -Zuschlag $zuschlag
    $zeile = 1; if ($offen.Count -gt 0) { $zeile = $offen[0] }
    $aktion = $null
    $empf = 'Skript nicht starten, bevor die markierten Zeilen geprueft sind. Die Zeilen koennen mit der Bereinigung entfernt werden (die Datei wird vorher gesichert).'
    if ($b.Punkte -ge 80) {
        $aktion = Get-ProjektAktionDatei -D $D
        $empf = 'Skript nicht starten und in Quarantaene verschieben.'
    } elseif ($offen.Count -gt 0) {
        $aktion = Get-ProjektAktionZeilen -D $D -Zeilen $offen.ToArray()
    }
    $beschr = 'Das Skript enthaelt Befehle, die typisch fuer Schadcode sind: ' + $b.Beschreibung + '. Gefaehrlich wird es erst, wenn es gestartet wird.'
    if ($versteckt) { $beschr += ' Die Datei ist zusaetzlich versteckt.' }
    $aufgeloest = $null
    if ($null -ne $b.BatchZeilen) { [void]$b.BatchZeilen.TryGetValue($zeile, [ref]$aufgeloest) }
    if (-not [string]::IsNullOrEmpty($aufgeloest)) {
        $beschr += ' Zeile ' + $zeile + ' setzt ihren Befehl aus Teilen von Variablen zusammen (%name:~x,y% oder %name:alt=neu%). Aufgeloest lautet sie: ' + (Get-WaechterKurztext (Get-ProjektSichtbar $aufgeloest.Trim($script:WaechterAsciiLeerraum)) 300)
    }
    Get-ProjektRoh -D $D -Kategorie 'Skriptdatei' -Schwere $schwere -Titel 'Auffaelliges Skript' -Beschreibung $beschr `
        -Wert (Get-ProjektSichtbar (Get-ProjektZeilenText -D $D -Zeile $zeile).Trim($script:WaechterAsciiLeerraum)) -Empfehlung $empf -Aktion $aktion -Name $D.Name -Zeile $zeile `
        -Bewertung $b -Abdecken $offen.ToArray()
}

function Get-ProjektGitRegel {
    param([string]$Abschnitt, [string]$Unter, [string]$Schluessel, [string]$Wert)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $w = $Wert.Trim($script:WaechterAsciiLeerraum).Trim([char]34).Trim($script:WaechterAsciiLeerraum)
    $a = [string]$Abschnitt
    if ([string]::Equals($a, 'core', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ([string]::Equals($Schluessel, 'fsmonitor', [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($w.Length -eq 0 -or $Mu.GitBool.Contains($w)) { return $null }
                return 'Git startet dieses Programm bei fast jedem Befehl (z. B. git status) - VS Code tut das sogar im Hintergrund, sobald der Ordner offen ist.'
            }
            if ([string]::Equals($Schluessel, 'hookspath', [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($Mu.GitHusky.IsMatch($w)) { return $null }
                return 'Git fuehrt Hook-Skripte aus diesem Ordner bei Commits, Checkouts usw. automatisch aus.'
            }
            if ([string]::Equals($Schluessel, 'sshcommand', [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($Mu.GitSshHarmlos.IsMatch($w)) { return $null }
                return 'Git startet diesen Befehl bei jedem Zugriff auf ein entferntes Repository (fetch, pull, push).'
            }
            if ([string]::Equals($Schluessel, 'editor', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Schluessel, 'pager', [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($Mu.GitEditorHarmlos.IsMatch($w)) { return $null }
                return 'Git startet dieses Programm automatisch (z. B. beim Commit oder beim Anzeigen von Logs).'
            }
            if ([string]::Equals($Schluessel, 'askpass', [System.StringComparison]::OrdinalIgnoreCase)) { return 'Git startet dieses Programm, um nach Zugangsdaten zu fragen.' }
            if ([string]::Equals($Schluessel, 'gitproxy', [System.StringComparison]::OrdinalIgnoreCase)) { return 'Git startet dieses Programm fuer Verbindungen zu entfernten Repositories.' }
    }
    elseif ([string]::Equals($a, 'sequence', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ([string]::Equals($Schluessel, 'editor', [System.StringComparison]::OrdinalIgnoreCase) -and -not $Mu.GitEditorHarmlos.IsMatch($w)) { return 'Git startet dieses Programm beim interaktiven Rebase.' }
    }
    elseif ([string]::Equals($a, 'filter', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ([string]::Equals($Schluessel, 'smudge', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Schluessel, 'clean', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Schluessel, 'process', [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($Mu.GitLfs.IsMatch($w)) { return $null }
                return 'Git fuehrt diesen Filter beim Auschecken bzw. Einchecken von Dateien automatisch aus.'
            }
    }
    elseif ([string]::Equals($a, 'diff', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ([string]::Equals($Schluessel, 'textconv', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($Schluessel, 'command', [System.StringComparison]::OrdinalIgnoreCase)) { return 'Git fuehrt diesen Befehl beim Anzeigen von Aenderungen automatisch aus.' }
    }
    elseif ([string]::Equals($a, 'alias', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ($w.StartsWith('!', [System.StringComparison]::Ordinal)) { return 'Dieser Git-Befehl (Alias) startet ein Shell-Kommando.' }
    }
    elseif ([string]::Equals($a, 'credential', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ([string]::Equals($Schluessel, 'helper', [System.StringComparison]::OrdinalIgnoreCase) -and $w.StartsWith('!', [System.StringComparison]::Ordinal)) { return 'Git fuehrt diesen Befehl aus, um Zugangsdaten zu holen.' }
    }
    elseif ([string]::Equals($a, 'gpg', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ([string]::Equals($Schluessel, 'program', [System.StringComparison]::OrdinalIgnoreCase) -and -not $Mu.GitGpg.IsMatch($w)) { return 'Git startet dieses Programm zum Signieren von Commits.' }
    }
    elseif ([string]::Equals($a, 'uploadpack', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ([string]::Equals($Schluessel, 'packobjectshook', [System.StringComparison]::OrdinalIgnoreCase)) { return 'Git startet diesen Befehl beim Bereitstellen von Daten fuer andere.' }
    }
    return $null
}

function Find-ProjektGitKonfig {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $starts = Get-ProjektZeilenStarts -D $D
    $abschnitt = ''; $unter = ''
    for ($zn = 1; $zn -le $starts.Count; $zn++) {
        $zt = Get-ProjektZeilenText -D $D -Zeile $zn
        $s = $zt.Trim($script:WaechterAsciiLeerraum)
        if ($s.Length -eq 0 -or $s[0] -eq [char]'#' -or $s[0] -eq [char]';') { continue }
        $m = $Mu.GitAbschnitt.Match($s)
        if ($m.Success) {
            $abschnitt = $m.Groups[1].Value.ToLowerInvariant(); $unter = $m.Groups[2].Value
            $p = $abschnitt.IndexOf([char]'.')
            if ($p -gt 0 -and [string]::IsNullOrEmpty($unter)) { $unter = $abschnitt.Substring($p + 1); $abschnitt = $abschnitt.Substring(0, $p) }
            continue
        }
        $m = $Mu.GitSchluessel.Match($s)
        if (-not $m.Success) { continue }
        $schl = $m.Groups[1].Value.ToLowerInvariant()
        $wert = $m.Groups[2].Value
        $grund = Get-ProjektGitRegel -Abschnitt $abschnitt -Unter $unter -Schluessel $schl -Wert $wert
        if ($null -eq $grund) { continue }
        $anzeige = $abschnitt + '.'; if ($unter) { $anzeige += $unter + '.' }; $anzeige += $schl
        Find-ProjektReferenzen -Z $Z -Text $wert
        $b = Get-ProjektBewertung -Text $wert -Gruppe 'Befehl'
        $schwere = 'Hoch'; if ($b.Punkte -ge 25) { $schwere = 'Kritisch' }
        $beschr = 'Die Git-Einstellung "' + $anzeige + '" in .git\config: ' + $grund + ' Heruntergeladene Projekte sollten so etwas nicht mitbringen.'
        if ($b.Punkte -gt 0) { $beschr += ' Auffaellig: ' + $b.Beschreibung + '.' }
        Get-ProjektRoh -D $D -Kategorie 'Git-Konfiguration' -Schwere $schwere -Titel ('Git startet automatisch einen Befehl (' + $anzeige + ')') -Beschreibung $beschr `
            -Wert $s -Empfehlung 'Keine Git-Befehle in diesem Ordner ausfuehren und ihn nicht in VS Code oeffnen. Den Eintrag mit der Bereinigung entfernen (die Datei wird vorher gesichert).' `
            -Aktion (Get-ProjektAktionZeilen -D $D -Zeilen @($zn)) -Name $anzeige -Zeile $zn -Bewertung $b
    }
}

function Find-ProjektGitHook {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z, [switch]$Binaer)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $b = @{ Punkte = 0; Indikatoren = [string[]]@(); Beschreibung = ''; Treffer = $null; Norm = '' }
    $zeile = 1
    $wert = $D.Name
    if (-not $Binaer) {
        Find-ProjektReferenzen -Z $Z -Text $D.Text
        $b = Get-ProjektBewertung -Text $D.Text -Gruppe 'Befehl'
        if ($Mu.GitHookBekannt.IsMatch($D.Text) -and $b.Punkte -lt 25) { return }
        $zl = Get-ProjektTrefferZeilen -Bewertung $b
        if ($zl.Count -gt 0) { $zeile = $zl[0] }
        else {
            $starts = Get-ProjektZeilenStarts -D $D
            for ($zn = 1; $zn -le [Math]::Min($starts.Count, 50); $zn++) {
                $s = (Get-ProjektZeilenText -D $D -Zeile $zn).Trim($script:WaechterAsciiLeerraum)
                if ($s.Length -gt 0 -and -not $s.StartsWith('#', [System.StringComparison]::Ordinal)) { $zeile = $zn; break }
            }
        }
        $wert = (Get-ProjektZeilenText -D $D -Zeile $zeile).Trim($script:WaechterAsciiLeerraum)
    }
    $schwere = 'Hoch'; if ($b.Punkte -ge 25) { $schwere = 'Kritisch' }
    $beschr = 'In .git\hooks liegt ein aktiver Hook "' + $D.Name + '". Git fuehrt ihn bei bestimmten Befehlen (z. B. Commit, Checkout, Merge) automatisch aus. Heruntergeladene Projekte haben normalerweise keine aktiven Hooks.'
    if ($Binaer) { $beschr += ' Der Hook ist eine Programmdatei.' }
    if ($b.Punkte -gt 0) { $beschr += ' Auffaellig: ' + $b.Beschreibung + '.' }
    Get-ProjektRoh -D $D -Kategorie 'Git-Hook' -Schwere $schwere -Titel ('Aktiver Git-Hook (' + $D.Name + ')') -Beschreibung $beschr -Wert $wert `
        -Empfehlung 'Keine Git-Befehle in diesem Ordner ausfuehren. Den Hook in Quarantaene verschieben, wenn du ihn nicht selbst angelegt hast.' `
        -Aktion (Get-ProjektAktionDatei -D $D) -Name $D.Name -Zeile $zeile -Bewertung $b
}

function Get-ProjektHuskyAktiv {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    if ($null -eq $Z -or $null -eq $Z.Eingeplant) { return $null }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $husky = [System.IO.Path]::GetDirectoryName([string]$D.Pfad)
    if ([string]::IsNullOrEmpty($husky)) { return $null }
    if ([string]::Equals([System.IO.Path]::GetFileName($husky), '_', $oic)) { $husky = [System.IO.Path]::GetDirectoryName($husky) }
    if ([string]::IsNullOrEmpty($husky)) { return $null }
    $projekt = [System.IO.Path]::GetDirectoryName($husky)
    if ([string]::IsNullOrEmpty($projekt)) { return $null }
    $projekt = $projekt.TrimEnd([char]'\')
    $konfig = $projekt + '\.git\config'
    if ($Z.Eingeplant.ContainsKey($konfig)) {
        $inh = Get-ProjektTextInhalt -Pfad $konfig -MaxBytes ([long]$Z.MaxText)
        if (-not $inh.IstBinaer -and $null -ne $inh.Text) {
            $abschnitt = ''; $letzter = $null
            foreach ($zt in ([string]$inh.Text).Split([char]10)) {
                $s = $zt.Trim($script:WaechterAsciiLeerraum)
                if ($s.Length -eq 0 -or $s[0] -eq [char]'#' -or $s[0] -eq [char]';') { continue }
                $m = $Mu.GitAbschnitt.Match($s)
                if ($m.Success) { $abschnitt = $m.Groups[1].Value; continue }
                if (-not [string]::Equals($abschnitt, 'core', $oic)) { continue }
                $m = $Mu.GitSchluessel.Match($s)
                if (-not $m.Success -or -not [string]::Equals($m.Groups[1].Value, 'hookspath', $oic)) { continue }
                $w = $m.Groups[2].Value.Trim($script:WaechterAsciiLeerraum)
                if ($w.StartsWith('"', [System.StringComparison]::Ordinal)) { $w = $w.Trim([char]34) }
                else { $k = $w.IndexOfAny([char[]]@([char]'#', [char]';')); if ($k -ge 0) { $w = $w.Substring(0, $k) } }
                $letzter = $w.Trim($script:WaechterAsciiLeerraum).Replace([char]'/', [char]'\').TrimEnd([char]'\')
            }
            if ($null -ne $letzter -and ($Mu.GitHusky.IsMatch($letzter) -or [string]::Equals($letzter, $husky, $oic) -or [string]::Equals($letzter, $husky + '\_', $oic))) { return 'aktiv' }
        }
    }
    $paket = $projekt + '\package.json'
    if ($Z.Eingeplant.ContainsKey($paket)) {
        $inh = Get-ProjektTextInhalt -Pfad $paket -MaxBytes ([long]$Z.MaxText)
        if (-not $inh.IstBinaer -and $null -ne $inh.Text -and ([string]$inh.Text).IndexOf('husky', $oic) -ge 0) {
            $baum = $null
            try { $baum = Get-ProjektJsonBaum -Text ([string]$inh.Text) }
            catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $baum = $null }
            $skripte = Get-ProjektJsonFeld -Knoten $baum -Name 'scripts'
            if ($null -ne $skripte -and [string]::Equals([string]$skripte.T, 'o', [System.StringComparison]::Ordinal)) {
                foreach ($e in $skripte.K) {
                    if ([Array]::IndexOf([string[]]$script:ProjektPaketSkripte, [string]$e.Name) -lt 0) { continue }
                    $cmd = Get-ProjektJsonTextWert $e.V
                    if ($null -ne $cmd -and $cmd.IndexOf('husky', $oic) -ge 0) { return 'npm' }
                }
            }
        }
    }
    return $null
}

function Find-ProjektHuskyHook {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    Find-ProjektReferenzen -Z $Z -Text $D.Text
    $b = Get-ProjektBewertung -Text $D.Text -Gruppe 'Befehl'
    if ($b.Punkte -lt 25) { return }
    $zeile = 1
    $zl = Get-ProjektTrefferZeilen -Bewertung $b -Endung '.sh'
    if ($zl.Count -gt 0) { $zeile = $zl[0] }
    $wert = (Get-ProjektZeilenText -D $D -Zeile $zeile).Trim($script:WaechterAsciiLeerraum)
    $aktiv = $null
    if ($Mu.Hooks.Contains([string]$D.Name)) { $aktiv = Get-ProjektHuskyAktiv -D $D -Z $Z }
    $zuschlag = 0; if ($null -ne $aktiv) { $zuschlag = 1 }
    $schwere = Get-ProjektStufe -Punkte $b.Punkte -Zuschlag $zuschlag
    $beschr = 'Die Datei ' + $D.Name + ' liegt im husky-Ordner (.husky). '
    if ([string]::Equals([string]$aktiv, 'aktiv', [System.StringComparison]::Ordinal)) { $beschr += 'Git ist in diesem Projekt schon so eingestellt (core.hooksPath), dass es die Hooks aus diesem Ordner bei Commit, Push usw. automatisch ausfuehrt.' }
    elseif ([string]::Equals([string]$aktiv, 'npm', [System.StringComparison]::Ordinal)) { $beschr += 'Sobald im Projekt "npm install" laeuft, richtet husky diesen Ordner als Hook-Ordner fuer Git ein (package.json); danach fuehrt Git die Hooks bei Commit, Push usw. automatisch aus.' }
    else { $beschr += 'Richtet jemand husky im Projekt ein (z. B. mit "npm install"), fuehrt Git die Hooks bei Commit, Push usw. automatisch aus.' }
    $beschr += ' Auffaellig: ' + $b.Beschreibung + '.'
    Get-ProjektRoh -D $D -Kategorie 'Git-Hook' -Schwere $schwere -Titel ('Auffaelliger husky-Hook (' + $D.Name + ')') -Beschreibung $beschr -Wert (Get-ProjektSichtbar $wert) `
        -Empfehlung 'Fuehr in diesem Projekt weder "npm install" noch Git-Befehle aus, bevor du den Hook geprueft hast. Verschieb die Datei in Quarantaene, wenn du sie nicht selbst angelegt hast.' `
        -Aktion (Get-ProjektAktionDatei -D $D) -Name $D.Name -Zeile $zeile -Bewertung $b
}

function Find-ProjektGitAttribute {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $zeilen = [System.Collections.Generic.List[int]]::new()
    foreach ($m in $Mu.GitFilterAttribut.Matches($D.Text)) {
        $z = Get-ProjektZeileAusIndex -D $D -Index $m.Index
        if (-not $zeilen.Contains($z)) { $zeilen.Add($z) }
        if ($zeilen.Count -ge 50) { break }
    }
    if ($zeilen.Count -eq 0) { return }
    Get-ProjektRoh -D $D -Kategorie 'Git-Konfiguration' -Schwere 'Mittel' -Titel 'Git-Filter in .gitattributes' `
        -Beschreibung ('In ' + $zeilen.Count + ' Zeile(n) von .gitattributes wird ein Git-Filter fuer Dateien gesetzt. Ist der Filter in der Git-Konfiguration hinterlegt, fuehrt Git beim Auschecken automatisch ein Programm aus.') `
        -Wert (Get-ProjektZeilenText -D $D -Zeile $zeilen[0]) -Empfehlung 'Pruefen, ob du den Filter kennst. Sonst die Zeilen mit der Bereinigung entfernen (die Datei wird vorher gesichert).' `
        -Aktion (Get-ProjektAktionZeilen -D $D -Zeilen $zeilen.ToArray()) -Name $D.Name -Zeile $zeilen[0] -Bewertung @{ Punkte = 10; Indikatoren = @('git-filter') }
}

function Find-ProjektGitModule {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    foreach ($m in $Mu.GitModulGefahr.Matches($D.Text)) {
        $z = Get-ProjektZeileAusIndex -D $D -Index $m.Index
        $zt = Get-ProjektZeilenText -D $D -Zeile $z
        Get-ProjektRoh -D $D -Kategorie 'Git-Konfiguration' -Schwere 'Hoch' -Titel 'Gefaehrliche Untermodul-Adresse (.gitmodules)' `
            -Beschreibung 'Ein Git-Untermodul verweist auf eine lokale Datei (file://), einen Befehl (ext::) oder startet beim Aktualisieren ein Kommando. Damit kann "git submodule update" Programme ausfuehren.' `
            -Wert $zt.Trim($script:WaechterAsciiLeerraum) -Empfehlung 'Keine Untermodule in diesem Projekt aktualisieren. Die Zeile mit der Bereinigung entfernen (die Datei wird vorher gesichert).' `
            -Aktion (Get-ProjektAktionZeilen -D $D -Zeilen @($z)) -Name $D.Name -Zeile $z -Bewertung @{ Punkte = 30; Indikatoren = @('git-untermodul') }
        if ($D.Roh.Count -ge 10) { break }
    }
}

function Get-ProjektKlammerEnde {
    param([string]$Text, [int]$Start)
    $tiefe = 0
    $ende = [Math]::Min($Text.Length, $Start + 20000)
    $i = $Start
    while ($i -lt $ende) {
        $c = $Text[$i]
        if ($c -eq [char]'"') {
            $i++
            while ($i -lt $ende -and $Text[$i] -ne [char]'"') { if ($Text[$i] -eq [char]'\') { $i++ }; $i++ }
        } elseif ($c -eq [char]'(') { $tiefe++ }
        elseif ($c -eq [char]')') { $tiefe--; if ($tiefe -eq 0) { return ($i + 1) } }
        $i++
    }
    return -1
}

function Find-ProjektCMake {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    if (-not $Mu.CMakeVorfilter.IsMatch($t)) { return }
    $anzahl = 0
    foreach ($m in $Mu.CMakeAufruf.Matches($t)) {
        $name = $m.Groups[1].Value.ToLowerInvariant()
        $ende = Get-ProjektKlammerEnde -Text $t -Start ($m.Index + $m.Length - 1)
        if ($ende -lt 0) { continue }
        $aufruf = $t.Substring($m.Index, $ende - $m.Index)
        $zusatz = [System.Collections.Generic.List[object]]::new()
        $beimOeffnen = $false
        if ([string]::Equals($name, 'file', [System.StringComparison]::OrdinalIgnoreCase)) {
            if (-not $Mu.CMakeDownload.IsMatch($aufruf)) { continue }
            $zusatz.Add((Get-ProjektTreffer 'cmake-download' 10 'laedt beim Konfigurieren eine Datei aus dem Internet' $null)); $beimOeffnen = $true
        } elseif ([string]::Equals($name, 'execute_process', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($name, 'exec_program', [System.StringComparison]::OrdinalIgnoreCase)) {
            $zusatz.Add((Get-ProjektTreffer 'cmake-ausfuehren' 10 'fuehrt beim Konfigurieren ein Programm aus' $null)); $beimOeffnen = $true
        }
        Find-ProjektReferenzen -Z $Z -Text $aufruf
        $b = Get-ProjektBewertung -Text $aufruf -Gruppe 'Befehl' -Zusatz $zusatz.ToArray()
        if ($b.Punkte -lt 25) { continue }
        $zuschlag = 0; if ($beimOeffnen) { $zuschlag = 1 }
        $schwere = Get-ProjektStufe -Punkte $b.Punkte -Zuschlag $zuschlag -Maximum 'Hoch'
        $vonZ = Get-ProjektZeileAusIndex -D $D -Index $m.Index
        $bisZ = Get-ProjektZeileAusIndex -D $D -Index ($ende - 1)
        $abdecken = [System.Collections.Generic.List[int]]::new()
        for ($zz = $vonZ; $zz -le $bisZ; $zz++) { $abdecken.Add($zz) }
        $wann = 'beim Bauen'
        if ($beimOeffnen) { $wann = 'schon beim Konfigurieren (Visual Studio und VS Code tun das automatisch beim Oeffnen des Ordners)' }
        Get-ProjektRoh -D $D -Kategorie 'Build-Skript' -Schwere $schwere -Titel ('Auffaelliger Befehl in CMake (' + $name + ')') `
            -Beschreibung ('Diese CMake-Datei fuehrt ' + $wann + ' einen auffaelligen Befehl aus: ' + $b.Beschreibung + '.') `
            -Wert (Get-ProjektSichtbar $aufruf) -Empfehlung 'Den Ordner nicht in Visual Studio/VS Code oeffnen und nicht bauen, bevor die Stelle geprueft ist.' `
            -Name $name -Zeile $vonZ -Bewertung $b -Abdecken $abdecken.ToArray()
        $anzahl++
        if ($anzahl -ge 5) { break }
    }
}

function Find-ProjektBuildSkript {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $zusatz = [System.Collections.Generic.List[object]]::new()
    $zuschlag = 0
    $was = 'Dieses Makefile'
    if ([string]::Equals($D.Art, 'BuildRs', [System.StringComparison]::OrdinalIgnoreCase)) {
        $zuschlag = 1; $was = 'Das Rust-Build-Skript (build.rs, laeuft bei jedem cargo build und in der IDE)'
        $m = $Mu.RustBefehl.Match($D.Text)
        if ($m.Success) { $zusatz.Add((Get-ProjektTreffer 'build-befehl' 10 'startet beim Bauen ein Programm (Command::new)' $m.Value)) }
    } elseif ([string]::Equals($D.Art, 'Gradle', [System.StringComparison]::OrdinalIgnoreCase)) {
        $zuschlag = 1; $was = 'Das Gradle-Build-Skript (laeuft beim Bauen und beim Import in der IDE)'
        $m = $Mu.GradleBefehl.Match($D.Text)
        if ($m.Success) { $zusatz.Add((Get-ProjektTreffer 'build-befehl' 10 'startet beim Bauen ein Programm (exec/commandLine)' $m.Value)) }
    }
    Find-ProjektReferenzen -Z $Z -Text $D.Text
    $g = Find-ProjektGanzeDatei -D $D -Gruppe 'Befehl' -Zusatz $zusatz.ToArray()
    if ($null -eq $g) { return }
    $zeile = 1; if ($g.Zeilen.Count -gt 0) { $zeile = $g.Zeilen[0] }
    Get-ProjektRoh -D $D -Kategorie 'Build-Skript' -Schwere (Get-ProjektStufe -Punkte $g.Bewertung.Punkte -Zuschlag $zuschlag -Maximum 'Hoch') `
        -Titel ('Auffaellige Befehle im Build-Skript (' + $D.Name + ')') -Beschreibung ($was + ' enthaelt auffaellige Befehle: ' + $g.Bewertung.Beschreibung + '.') `
        -Wert (Get-ProjektSichtbar (Get-ProjektZeilenText -D $D -Zeile $zeile).Trim($script:WaechterAsciiLeerraum)) -Empfehlung 'Nicht bauen, bevor die Stelle geprueft ist.' `
        -Name $D.Name -Zeile $zeile -Bewertung $g.Bewertung -Abdecken $g.Zeilen.ToArray()
}

function Get-ProjektXmlKind {
    param([AllowNull()][System.Xml.XmlNode]$Knoten, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Knoten) { return $null }
    foreach ($c in $Knoten.ChildNodes) {
        if ($c.NodeType -eq [System.Xml.XmlNodeType]::Element -and [string]::Equals($c.LocalName, $Name, [System.StringComparison]::Ordinal)) { return $c }
    }
    return $null
}

function Get-ProjektXmlAttributName {
    param([AllowNull()][System.Xml.XmlNode]$Knoten, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Knoten -or $null -eq $Knoten.Attributes) { return '' }
    foreach ($a in $Knoten.Attributes) { if ([string]::Equals($a.LocalName, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { return [string]$a.Value } }
    return ''
}

function Get-ProjektAntArgumente {
    param([Parameter(Mandatory = $true)][System.Xml.XmlNode]$Knoten, [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[object]]$Teile)
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($c in $Knoten.ChildNodes) {
        if ($c.NodeType -ne [System.Xml.XmlNodeType]::Element -or -not [string]::Equals($c.LocalName, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        foreach ($art in @('value', 'line', 'path', 'file')) {
            $w = Get-ProjektXmlAttributName -Knoten $c -Name $art
            if ($w.Length -gt 0) { $liste.Add($w); $Teile.Add(@{ Text = $w; Knoten = $c }); break }
        }
    }
    return [string]::Join(' ', $liste.ToArray())
}

function Add-ProjektAntDateinamen {
    param([AllowNull()][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.HashSet[string]]$Menge)
    if ([string]::IsNullOrEmpty($Text)) { return }
    $trenner = [char[]]@([char]32, [char]9, [char]10, [char]13, [char]'"', [char]"'", [char]';', [char]',')
    $pfadZeichen = [char[]]@([char]'/', [char]'\')
    foreach ($teil in $Text.Split($trenner, [System.StringSplitOptions]::RemoveEmptyEntries)) {
        $w = $teil
        if ($w.IndexOf('://', [System.StringComparison]::Ordinal) -ge 0) {
            $q = $w.IndexOfAny([char[]]@([char]'?', [char]'#'))
            if ($q -ge 0) { $w = $w.Substring(0, $q) }
        }
        $w = $w.TrimEnd($pfadZeichen)
        $s = $w.LastIndexOfAny($pfadZeichen)
        if ($s -ge 0) { $w = $w.Substring($s + 1) }
        if ($w.Length -ge 3) { [void]$Menge.Add($w) }
    }
}

function Get-ProjektAntAufrufe {
    param([object[]]$Konfigs)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $wurzel = $null
    foreach ($k in $Konfigs) {
        if ($null -eq $k) { continue }
        $wurzel = Get-ProjektXmlKind -Knoten $k -Name 'target'
        if ($null -eq $wurzel) { $wurzel = Get-ProjektXmlKind -Knoten $k -Name 'tasks' }
        if ($null -ne $wurzel) { break }
    }
    if ($null -eq $wurzel) { return $null }
    $teile = [System.Collections.Generic.List[object]]::new()
    $aufgaben = [System.Collections.Generic.List[object]]::new()
    $zusatz = [System.Collections.Generic.List[object]]::new()
    $geladen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $wurzel.SelectNodes('.//*')) {
        $n = [string]$e.LocalName
        $text = $null
        $gestartet = $null
        $haupt = ''
        if ([string]::Equals($n, 'exec', $oic) -or [string]::Equals($n, 'apply', $oic)) {
            $haupt = Get-ProjektXmlAttributName -Knoten $e -Name 'executable'
            if ($haupt.Trim($script:WaechterAsciiLeerraum).Length -eq 0) { $haupt = Get-ProjektXmlAttributName -Knoten $e -Name 'command' }
            $teile.Add(@{ Text = $haupt; Knoten = $e })
            $text = $haupt + ' ' + (Get-ProjektAntArgumente -Knoten $e -Name 'arg' -Teile $teile)
            $gestartet = $text
        } elseif ([string]::Equals($n, 'java', $oic)) {
            $jar = Get-ProjektXmlAttributName -Knoten $e -Name 'jar'
            if ($jar.Length -gt 0) { $haupt = '-jar ' + $jar }
            else {
                $haupt = Get-ProjektXmlAttributName -Knoten $e -Name 'classname'
                if ($haupt.Length -eq 0) { $haupt = Get-ProjektXmlAttributName -Knoten $e -Name 'sourcefile' }
            }
            $pfad = Get-ProjektXmlAttributName -Knoten $e -Name 'classpath'
            foreach ($pe in $e.SelectNodes('.//*')) {
                if (-not [string]::Equals([string]$pe.LocalName, 'pathelement', $oic)) { continue }
                foreach ($art in @('location', 'path')) { $w = Get-ProjektXmlAttributName -Knoten $pe -Name $art; if ($w.Length -gt 0) { $pfad = ($pfad + ';' + $w).TrimStart([char]';') } }
            }
            $teile.Add(@{ Text = $haupt; Knoten = $e })
            $jvm = Get-ProjektAntArgumente -Knoten $e -Name 'jvmarg' -Teile $teile
            $text = 'java ' + $jvm + ' ' + $haupt
            if ($pfad.Length -gt 0) { $text += ' -cp ' + $pfad }
            $text += ' ' + (Get-ProjektAntArgumente -Knoten $e -Name 'arg' -Teile $teile)
            $gestartet = $jar + ' ' + $pfad
        } elseif ([string]::Equals($n, 'script', $oic) -or [string]::Equals($n, 'scriptdef', $oic) -or [string]::Equals($n, 'groovy', $oic) -or
            [string]::Equals($n, 'beanshell', $oic)) {
            $haupt = Get-ProjektXmlAttributName -Knoten $e -Name 'src'
            $inhalt = [string]$e.InnerText
            if ($haupt.Length -gt 0) { $teile.Add(@{ Text = $haupt; Knoten = $e }) }
            $teile.Add(@{ Text = $inhalt; Knoten = $e })
            $text = $haupt + ' ' + $inhalt
            $gestartet = $haupt
        } elseif ([string]::Equals($n, 'get', $oic)) {
            $quellen = Get-ProjektXmlAttributName -Knoten $e -Name 'src'
            foreach ($c in $e.ChildNodes) {
                if ($c.NodeType -eq [System.Xml.XmlNodeType]::Element -and [string]::Equals($c.LocalName, 'url', $oic)) { $quellen = ($quellen + ' ' + (Get-ProjektXmlAttributName -Knoten $c -Name 'url')).Trim($script:WaechterAsciiLeerraum) }
            }
            $ziel = Get-ProjektXmlAttributName -Knoten $e -Name 'dest'
            $teile.Add(@{ Text = $quellen; Knoten = $e })
            $text = $quellen + ' ' + $ziel
            Add-ProjektAntDateinamen -Text $text -Menge $geladen
        }
        if ($null -eq $text) { continue }
        $text = $text.Trim($script:WaechterAsciiLeerraum)
        if ($text.Length -eq 0) { continue }
        $aufgaben.Add(@{ Text = $text; Knoten = $e })
        if ($zusatz.Count -eq 0 -and $geladen.Count -gt 0 -and -not [string]::IsNullOrEmpty($gestartet)) {
            $namen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
            Add-ProjektAntDateinamen -Text $gestartet -Menge $namen
            foreach ($dn in $namen) {
                if (-not $geladen.Contains($dn)) { continue }
                $zusatz.Add((Get-ProjektTreffer 'ant-laden-starten' 30 'laedt mit <get> eine Datei aus dem Internet und startet sie danach' $haupt))
                break
            }
        }
    }
    if ($aufgaben.Count -eq 0) { return $null }
    $zeilen = [System.Collections.Generic.List[string]]::new()
    foreach ($a in $aufgaben) { $zeilen.Add([string]$a.Text) }
    return @{ Befehl = [string]::Join("`n", $zeilen.ToArray()); Teile = $teile; Aufgaben = $aufgaben; Zusatz = $zusatz }
}

function Find-ProjektMaven {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $o = [System.StringComparison]::Ordinal
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $t = [string]$D.Text
    if ($t.IndexOf('exec-maven-plugin', $oic) -lt 0 -and $t.IndexOf('maven-antrun-plugin', $oic) -lt 0) { return }
    $x = $null
    $lesefehler = $null
    try { $x = Get-ProjektXmlAnalyse -Text $t } catch { $lesefehler = $_; $x = $null }
    if ($null -eq $x) {
        if ($null -eq $lesefehler) { $lesefehler = 'Die XML-Struktur ist nicht eindeutig lesbar.' }
        if ($null -ne $Z) { Write-ProjektElementFehler -Z $Z -Pruefung 'Maven-Datei lesen (pom.xml)' -Pfad ([string]$D.Pfad) -Fehler $lesefehler }
        return
    }
    $anzahl = 0
    for ($i = 0; $i -lt $x.Alle.Count; $i++) {
        $plugin = $x.Alle[$i]
        if (-not [string]::Equals($plugin.LocalName, 'plugin', $o)) { continue }
        $artefakt = Get-ProjektXmlKind -Knoten $plugin -Name 'artifactId'
        if ($null -eq $artefakt) { continue }
        $artName = ([string]$artefakt.InnerText).Trim($script:WaechterAsciiLeerraum)
        $ant = [string]::Equals($artName, 'maven-antrun-plugin', $o)
        if (-not $ant -and -not [string]::Equals($artName, 'exec-maven-plugin', $o)) { continue }
        $zielName = 'exec'; if ($ant) { $zielName = 'run' }
        $pluginKonfig = Get-ProjektXmlKind -Knoten $plugin -Name 'configuration'
        $stellen = [System.Collections.Generic.List[object]]::new()
        $liste = Get-ProjektXmlKind -Knoten $plugin -Name 'executions'
        if ($null -ne $liste) {
            foreach ($ex in $liste.ChildNodes) {
                if ($ex.NodeType -ne [System.Xml.XmlNodeType]::Element -or -not [string]::Equals($ex.LocalName, 'execution', $o)) { continue }
                $istExec = $false
                $ziele = Get-ProjektXmlKind -Knoten $ex -Name 'goals'
                if ($null -ne $ziele) { foreach ($g in $ziele.ChildNodes) { if ($g.NodeType -eq [System.Xml.XmlNodeType]::Element -and [string]::Equals(([string]$g.InnerText).Trim($script:WaechterAsciiLeerraum), $zielName, $o)) { $istExec = $true; break } } }
                if (-not $istExec) { continue }
                $phase = ''
                $ph = Get-ProjektXmlKind -Knoten $ex -Name 'phase'
                if ($null -ne $ph) { $phase = ([string]$ph.InnerText).Trim($script:WaechterAsciiLeerraum) }
                $stellen.Add(@{ Ziel = $ex; Konfigs = @((Get-ProjektXmlKind -Knoten $ex -Name 'configuration'), $pluginKonfig); Phase = $phase })
            }
        }
        if ($stellen.Count -eq 0 -and $null -ne $pluginKonfig) { $stellen.Add(@{ Ziel = $plugin; Konfigs = @($pluginKonfig); Phase = '' }) }
        foreach ($s in $stellen) {
            $teilKnoten = [System.Collections.Generic.List[object]]::new()
            $zusatz = [System.Collections.Generic.List[object]]::new()
            $aufgaben = $null
            $befehl = ''
            if ($ant) {
                $aa = Get-ProjektAntAufrufe -Konfigs $s.Konfigs
                if ($null -eq $aa) { continue }
                $befehl = [string]$aa.Befehl
                foreach ($tk in $aa.Teile) { $teilKnoten.Add($tk) }
                foreach ($zt in $aa.Zusatz) { $zusatz.Add($zt) }
                $aufgaben = $aa.Aufgaben
            } else {
                $programm = ''
                $argumente = [System.Collections.Generic.List[string]]::new()
                $exeKnoten = $null
                $mitArgumenten = $false
                foreach ($k in $s.Konfigs) {
                    if ($null -eq $k) { continue }
                    if ($programm.Length -eq 0) { $exe = Get-ProjektXmlKind -Knoten $k -Name 'executable'; if ($null -ne $exe) { $programm = ([string]$exe.InnerText).Trim($script:WaechterAsciiLeerraum); $exeKnoten = $exe } }
                    if ($mitArgumenten) { continue }
                    $al = Get-ProjektXmlKind -Knoten $k -Name 'arguments'
                    if ($null -ne $al) {
                        $mitArgumenten = $true
                        foreach ($a in $al.ChildNodes) { if ($a.NodeType -eq [System.Xml.XmlNodeType]::Element -and [string]::Equals($a.LocalName, 'argument', $o)) { $argumente.Add([string]$a.InnerText); $teilKnoten.Add(@{ Text = [string]$a.InnerText; Knoten = $a }) } }
                    }
                    $cl = Get-ProjektXmlKind -Knoten $k -Name 'commandlineArgs'
                    if ($null -ne $cl) { $mitArgumenten = $true; $argumente.Add([string]$cl.InnerText); $teilKnoten.Add(@{ Text = [string]$cl.InnerText; Knoten = $cl }) }
                }
                if ($null -ne $exeKnoten) { $teilKnoten.Insert(0, @{ Text = [string]$exeKnoten.InnerText; Knoten = $exeKnoten }) }
                if ($programm.Length -eq 0) { continue }
                $befehl = ($programm + ' ' + [string]::Join(' ', $argumente.ToArray())).Trim($script:WaechterAsciiLeerraum)
            }
            Find-ProjektReferenzen -Z $Z -Text $befehl
            foreach ($pz in @(Get-ProjektPolsterZusatz -Text $befehl)) { if ($null -ne $pz) { $zusatz.Add($pz) } }
            $b = Get-ProjektBewertung -Text $befehl -Gruppe 'Befehl' -Zusatz $zusatz.ToArray()
            if ($b.Punkte -lt 25) { continue }
            $frueh = $Mu.MavenFruehePhasen.Contains([string]$s.Phase)
            $schwere = $null
            if ($frueh) { $schwere = 'Hoch'; if ($b.Punkte -ge 50) { $schwere = 'Kritisch' } }
            else { $schwere = Get-ProjektStufe -Punkte $b.Punkte -Maximum 'Hoch' }
            $zi = Get-ProjektXmlIndex -X $x -Knoten $s.Ziel -Ab $i
            if ($zi -lt 0) { continue }
            $p = $x.Pos[$zi]
            $bisZ = $p.Z; if ($p.EZ -gt $p.Z) { $bisZ = $p.EZ }
            $zeilen = [System.Collections.Generic.List[int]]::new()
            for ($zz = $p.Z; $zz -le $bisZ; $zz++) { $zeilen.Add($zz) }
            $aktion = $null
            $hash = Get-ProjektInhaltHash -D $D
            if ($hash) {
                $det = @{ DateiHash = $hash; Zeile = $p.Z; Ausschnitt = (Get-ProjektXmlAusschnitt -Knoten $s.Ziel); XPath = (Get-ProjektXPath -Knoten $s.Ziel); Modus = 'ElementEntfernen' }
                $aktion = New-WaechterAktion -Typ DateiBereinigen -Pfad $D.Pfad -Methode XmlElement -Details $det
            }
            $wann = 'beim Aufruf von "mvn exec:exec"'
            if ($ant) { $wann = 'beim Aufruf von "mvn antrun:run"' }
            if (([string]$s.Phase).Length -gt 0) { $wann = 'beim Bauen in der Phase "' + $s.Phase + '"' }
            if ($frueh) { $wann = 'bei jedem Maven-Lauf gleich zu Beginn (Phase "' + $s.Phase + '", z. B. bei "mvn package" oder wenn eine Entwicklungsumgebung das Projekt baut)' }
            $teile = [System.Collections.Generic.List[object]]::new()
            foreach ($tk in $teilKnoten) {
                $ki = Get-ProjektXmlIndex -X $x -Knoten $tk.Knoten -Ab $i
                if ($ki -ge 0) { $teile.Add(@{ Text = [string]$tk.Text; Zeile = [int]$x.Pos[$ki].Z }) }
            }
            $zeile = Get-ProjektTeilZeile -Bewertung $b -Teile $teile.ToArray() -Vorgabe $p.Z
            $wert = $befehl
            $titel = 'Maven startet ein Programm (exec-maven-plugin)'
            $beschr = 'Diese pom.xml laesst Maven ' + $wann + ' ein Programm starten. Auffaellig: ' + $b.Beschreibung + '.'
            $name = 'exec-maven-plugin'
            if ($ant) {
                $wert = [string]$aufgaben[0].Text
                foreach ($ag in $aufgaben) {
                    $ai = Get-ProjektXmlIndex -X $x -Knoten $ag.Knoten -Ab $i
                    if ($ai -ge 0 -and [int]$x.Pos[$ai].Z -le $zeile) { $wert = [string]$ag.Text }
                }
                $titel = 'Maven startet Befehle ueber Ant (maven-antrun-plugin)'
                $beschr = 'Diese pom.xml laesst Maven ' + $wann + ' Ant-Aufgaben ausfuehren, die Programme starten, Skripte ausfuehren oder Dateien laden. Auffaellig: ' + $b.Beschreibung + '.'
                $name = 'maven-antrun-plugin'
            }
            Get-ProjektRoh -D $D -Kategorie 'Build-Skript' -Schwere $schwere -Titel $titel -Beschreibung $beschr `
                -Wert (Get-ProjektSichtbar $wert) -Empfehlung 'Bau das Projekt nicht mit Maven, bevor du den Befehl geprueft hast. Entferne den Abschnitt mit der Bereinigung (die Datei wird vorher gesichert) oder loesch das Projekt, wenn du der Quelle nicht vertraust.' `
                -Aktion $aktion -Name $name -Zeile $zeile -Bewertung $b -Abdecken $zeilen.ToArray()
            $anzahl++
            if ($anzahl -ge 5) { return }
        }
    }
}

function Find-ProjektUnity {
    param([Parameter(Mandatory = $true)][hashtable]$D)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    $m = $Mu.UnityAutostart.Match($t)
    if (-not $m.Success) { return }
    if ($D.Pfad.IndexOf('\Packages\com.unity.', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return }
    $b = Get-ProjektBewertung -Text $t -Gruppe 'CSharp'
    $api = $false
    foreach ($ind in $b.Indikatoren) { if ($Mu.UnityApiMerkmale.Contains([string]$ind)) { $api = $true; break } }
    if (-not $api) { return }
    $schwere = 'Mittel'
    if ($b.Punkte -ge 80) { $schwere = 'Kritisch' } elseif ($b.Punkte -ge 25) { $schwere = 'Hoch' }
    $zeile = Get-ProjektZeileAusIndex -D $D -Index $m.Index
    Get-ProjektRoh -D $D -Kategorie 'Editor-Autostart' -Schwere $schwere -Titel 'Unity-Skript laeuft beim Oeffnen des Projekts' `
        -Beschreibung ('Dieses C#-Skript ist mit ' + $m.Value + ' markiert und laeuft automatisch, sobald das Projekt im Unity-Editor geoeffnet wird. Es ' + $b.Beschreibung + '.') `
        -Wert (Get-ProjektZeilenText -D $D -Zeile $zeile).Trim($script:WaechterAsciiLeerraum) -Empfehlung 'Das Projekt nicht in Unity oeffnen, bevor das Skript geprueft ist. Das Skript in Quarantaene verschieben, wenn du es nicht kennst.' `
        -Aktion (Get-ProjektAktionDatei -D $D) -Name $D.Name -Zeile $zeile -Bewertung $b -Abdecken @()
}

function Get-ProjektSichereDateiInfo {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad)
    $pr = Get-WaechterNetzwerkPruefung -Pfad $Pfad
    $sperre = Get-WaechterSperrGrund $pr
    if ($null -ne $sperre) { return @{ Info = $null; Fehler = [string]$sperre } }
    if (-not $pr.Existiert) { return @{ Info = $null; Fehler = 'nicht gefunden' } }
    $n = [string]$pr.Normiert
    $attr = $null
    try { $attr = Get-WaechterPfadAttribute -Pfad $n } catch { return @{ Info = $null; Fehler = ('Attribute nicht lesbar: ' + $_.Exception.Message) } }
    if ($null -eq $attr) { return @{ Info = $null; Fehler = 'nicht gefunden' } }
    $a = [int]$attr
    if (($a -band 0x10) -ne 0) { return @{ Info = $null; Fehler = 'ist ein Ordner' } }
    if (($a -band 0x400) -ne 0 -or (Test-WaechterNurOnline $a)) { return @{ Info = $null; Fehler = 'Link, Cloud-Platzhalter oder nur online - nicht geoeffnet' } }
    try { return @{ Info = [System.IO.FileInfo]::new($n); Fehler = $null } } catch { return @{ Info = $null; Fehler = $_.Exception.Message } }
}

function Get-ProjektDateiBytes {
    param([Parameter(Mandatory = $true)][System.IO.FileInfo]$Info, [long]$MaxBytes = 16MB)
    $fs = $null
    try {
        $fs = [System.IO.File]::Open($Info.FullName, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        $laenge = $fs.Length
        if ($laenge -gt $MaxBytes) { return $null }
        $bytes = [byte[]]::new([int]$laenge)
        $gelesen = 0
        while ($gelesen -lt $laenge) { $r = $fs.Read($bytes, $gelesen, [int]($laenge - $gelesen)); if ($r -le 0) { break }; $gelesen += $r }
        if ($gelesen -ne $bytes.Length) { $kurz = [byte[]]::new($gelesen); [Array]::Copy($bytes, $kurz, $gelesen); $bytes = $kurz }
        return ,$bytes
    } catch {
        return $null
    } finally {
        if ($null -ne $fs) { $fs.Dispose() }
    }
}

function Get-ProjektProfilOrdner {
    if ($null -ne $script:ProjektProfilCache) { return ,$script:ProjektProfilCache }
    $liste = [System.Collections.Generic.List[string]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $basis = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
    foreach ($sid in (Get-WaechterRegistryUnterschluessel -Pfad $basis)) {
        $wert = Get-WaechterRegistryWert -Pfad ($basis + '\' + $sid) -Name 'ProfileImagePath'
        if ([string]::IsNullOrWhiteSpace($wert)) { continue }
        $p = [string](Expand-WaechterUmgebung -Text ([string]$wert)).Text
        if ([string]::IsNullOrEmpty($p)) { continue }
        $p = $p.Replace([char]'/', [char]'\').TrimEnd([char]'\')
        if ($p.Length -lt 3) { continue }
        $blatt = $p.Substring($p.LastIndexOf([char]'\') + 1)
        if ([string]::Equals($blatt, 'Public', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($blatt, 'Default', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        if ($gesehen.Add($p)) { $liste.Add($p) }
    }
    $script:ProjektProfilCache = $liste
    return ,$liste
}

function Get-ProjektCMakeCacheOrdner {
    param([Parameter(Mandatory = $true)][string]$BuildOrdner)
    if ($null -eq $script:ProjektCMakeCache) { $script:ProjektCMakeCache = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase) }
    $di = Get-ProjektSichereDateiInfo -Pfad ($BuildOrdner.TrimEnd([char]'\') + '\CMakeCache.txt')
    if ($null -eq $di.Info) { return $null }
    $fi = $di.Info
    $laenge = 0; $ticks = 0
    try { $laenge = $fi.Length; $ticks = $fi.LastWriteTimeUtc.Ticks } catch { return $null }
    $merk = $null
    if ($script:ProjektCMakeCache.TryGetValue($fi.FullName, [ref]$merk) -and $merk.Laenge -eq $laenge -and $merk.Ticks -eq $ticks) { return $merk.Ordner }
    $ordner = $null
    $bytes = Get-ProjektDateiBytes -Info $fi -MaxBytes 4MB
    if ($null -ne $bytes) {
        $m = [System.Text.RegularExpressions.Regex]::Match([System.Text.Encoding]::UTF8.GetString($bytes), '(?m)^CMAKE_CACHEFILE_DIR:INTERNAL=([^\r\n]*)',
            [System.Text.RegularExpressions.RegexOptions]::None, $script:WaechterRegexZeitlimit)
        if ($m.Success) {
            $w = $m.Groups[1].Value.TrimEnd([char[]]@([char]32, [char]9)).Replace([char]'/', [char]'\').TrimEnd([char]'\')
            if ($w.Length -gt 0) { $ordner = $w }
        }
    }
    $script:ProjektCMakeCache[$fi.FullName] = @{ Laenge = $laenge; Ticks = $ticks; Ordner = $ordner }
    return $ordner
}

function Get-ProjektCMakeEinstufung {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [AllowNull()][byte[]]$Bytes)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $ci = [System.StringComparison]::OrdinalIgnoreCase
    $p = $Pfad.Replace([char]'/', [char]'\')
    $pos = $p.LastIndexOf('\CMakeFiles\', $ci)
    if ($pos -lt 0) { return $null }
    $bau = $p.Substring(0, $pos).TrimEnd([char]'\')
    $erg = [pscustomobject]@{ Stufe = 'Fund'; Grund = $null; BuildOrdner = $bau; CacheOrdner = $null; Pdb = $null; AbiMarker = $false; ImProfil = $false }
    if ($bau.Length -lt 3) { $erg.Grund = 'kein Build-Ordner erkennbar'; return $erg }
    $cache = Get-ProjektCMakeCacheOrdner -BuildOrdner $bau
    $erg.CacheOrdner = $cache
    if ($null -eq $cache) { $erg.Grund = 'keine lesbare CMakeCache.txt mit CMAKE_CACHEFILE_DIR im Build-Ordner'; return $erg }
    if ([string]::Equals($cache, $bau, $ci)) {
        $erg.Stufe = 'Still'
        $erg.Grund = 'CMake-Ausgabe aus genau diesem Build-Ordner (CMAKE_CACHEFILE_DIR)'
        return $erg
    }
    $b = $Bytes
    if ($null -eq $b) {
        $di = Get-ProjektSichereDateiInfo -Pfad $p
        if ($null -eq $di.Info) { $erg.Grund = 'Datei nicht lesbar: ' + $di.Fehler; return $erg }
        $b = Get-ProjektDateiBytes -Info $di.Info -MaxBytes 16MB
        if ($null -eq $b) { $erg.Grund = 'Datei nicht lesbar oder groesser als 16 MB'; return $erg }
    }
    $latin = [System.Text.Encoding]::GetEncoding(28591).GetString($b)
    $erg.AbiMarker = ($latin.IndexOf('INFO:sizeof_dptr', [System.StringComparison]::Ordinal) -ge 0)
    $rs = $latin.LastIndexOf('RSDS', [System.StringComparison]::Ordinal)
    if ($rs -ge 0 -and ($rs + 24) -lt $b.Length) {
        $start = $rs + 24
        $ende = [Array]::IndexOf($b, [byte]0, $start, [Math]::Min(1024, $b.Length - $start))
        if ($ende -gt $start) { $erg.Pdb = [System.Text.Encoding]::UTF8.GetString($b, $start, $ende - $start).Replace([char]'/', [char]'\') }
    }
    if (-not $erg.AbiMarker) { $erg.Grund = 'kein CMake-ABI-Marker (INFO:sizeof_dptr) in der Datei'; return $erg }
    if ($null -eq $erg.Pdb -or -not $erg.Pdb.StartsWith($cache + '\', $ci)) { $erg.Grund = 'PDB-Pfad der Datei liegt nicht unter CMAKE_CACHEFILE_DIR'; return $erg }
    foreach ($prof in (Get-ProjektProfilOrdner)) {
        $pp = ([string]$prof).Replace([char]'/', [char]'\').TrimEnd([char]'\')
        if ($pp.Length -lt 3) { continue }
        if ([string]::Equals($cache, $pp, $ci) -or $cache.StartsWith($pp + '\', $ci)) { $erg.ImProfil = $true; break }
    }
    $erg.Grund = 'CMake-Testprogramm aus einem anderen Build-Ordner; CMake fuehrt es nicht aus'
    if ($erg.ImProfil) { $erg.Stufe = 'Info' } else { $erg.Stufe = 'Niedrig' }
    return $erg
}

function Get-ProjektCMakeText {
    param([AllowNull()][object]$Einstufung)
    if ($null -eq $Einstufung) { return '' }
    $s = [string]$Einstufung.Stufe
    if (-not ([string]::Equals($s, 'Info', [System.StringComparison]::Ordinal) -or [string]::Equals($s, 'Niedrig', [System.StringComparison]::Ordinal))) { return '' }
    $t = ' Einordnung: ' + [string]$Einstufung.Grund + ' (Build-Ordner laut CMakeCache.txt: ' + [string]$Einstufung.CacheOrdner + ').'
    if ($Einstufung.ImProfil) { $t += ' Dieser Ordner liegt in einem Benutzerprofil dieses PCs.' }
    return $t
}

function Find-ProjektGetarnt {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$E)
    $f = $E.F
    $name = $f.Name.ToLowerInvariant()
    $ref = $Z.Referenzen.Contains($name)
    if ($Z.Schnell -and -not $ref) { return }
    if ($f.Length -lt 97) { return }
    $pe = $null
    try { $pe = Get-ProjektPeKopf -Pfad $f.FullName }
    catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Programmkopf lesen (C10)' -Pfad $f.FullName -Fehler $_; return }
    if (-not [string]::Equals([string]$pe, 'PE', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    $cm = $null
    if (-not $ref) {
        try { $cm = Get-ProjektCMakeEinstufung -Pfad $f.FullName }
        catch { Write-ProjektElementFehler -Z $Z -Pruefung 'CMake-Einstufung' -Pfad $f.FullName -Fehler $_; $cm = $null }
    }
    $cmStufe = $null
    if ($null -ne $cm) {
        if ([string]::Equals([string]$cm.Stufe, 'Still', [System.StringComparison]::Ordinal)) { return }
        if ([string]::Equals([string]$cm.Stufe, 'Info', [System.StringComparison]::Ordinal) -or [string]::Equals([string]$cm.Stufe, 'Niedrig', [System.StringComparison]::Ordinal)) { $cmStufe = [string]$cm.Stufe }
    }
    $D = Get-ProjektDateiKontext -Z $Z -E $E -Inhalt $null
    $schwere = 'Hoch'; if ($ref) { $schwere = 'Kritisch' }
    $sig = $null
    try { $sig = Get-WaechterSignatur -Pfad $f.FullName }
    catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Signatur pruefen' -Pfad $f.FullName -Fehler $_; $sig = $null }
    $daten = @{}
    if ($null -ne $sig) {
        $daten.SignaturStatus = [string]$sig.Status
        if ($sig.Signierer) { $daten.Signierer = [string]$sig.Signierer }
        if ($sig.IstGueltig -and $sig.IstBekannt) { $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen -1 }
    }
    $titel = 'Programm als ' + $f.Extension + '-Datei getarnt'
    $beschr = 'Die Datei "' + $f.Name + '" hat die Endung ' + $f.Extension + ', ist aber in Wahrheit ein Windows-Programm (EXE/DLL). So werden Schadprogramme in Projekten versteckt.'
    if ($ref) { $beschr += ' Ein Build-Befehl oder Skript in diesem Projekt verwendet diese Datei.' }
    $aktion = Get-ProjektAktionDatei -D $D
    $empf = 'Die Datei nicht oeffnen oder umbenennen und das Projekt nicht bauen. In Quarantaene verschieben.'
    $bew = @{ Punkte = 50; Indikatoren = @('programm-getarnt') }
    if ($null -ne $cmStufe) {
        $schwere = $cmStufe
        $titel = 'CMake-Testprogramm aus einem anderen Build-Ordner'
        $beschr = 'Die Datei "' + $f.Name + '" ist ein kleines Testprogramm, das CMake beim Einrichten eines Builds erzeugt.' + (Get-ProjektCMakeText $cm)
        $empf = 'Meist harmlos. Wenn du den Build-Ordner nicht mehr brauchst, kannst du ihn loeschen; CMake legt ihn beim naechsten Build neu an.'
        $bew = @{ Punkte = 0; Indikatoren = @('cmake-testprogramm') }
        $daten.CMakeStufe = $cmStufe
        if ([string]::Equals($cmStufe, 'Info', [System.StringComparison]::Ordinal)) { $aktion = $null }
    }
    Get-ProjektRoh -D $D -Kategorie 'Binaerdatei' -Schwere $schwere -Titel $titel -Beschreibung $beschr `
        -Wert ($f.Name + ' (' + $f.Length + ' Bytes, beginnt mit Programmkopf MZ/PE)') -Empfehlung $empf `
        -Aktion $aktion -Name $f.Name -Bewertung $bew -Daten $daten
    Get-ProjektFundeAusgabe -Z $Z -D $D
}

function Find-ProjektProgramm {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$E)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $o = [System.StringComparison]::Ordinal
    $f = $E.F
    $doppelt = $Mu.DoppelEndung.IsMatch($f.Name)
    $pe = $null
    try { $pe = Get-ProjektPeKopf -Pfad $f.FullName }
    catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Programmkopf lesen (C10)' -Pfad $f.FullName -Fehler $_; return }
    if (-not [string]::Equals([string]$pe, 'PE', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    $sig = $null
    try { $sig = Get-WaechterSignatur -Pfad $f.FullName }
    catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Signatur pruefen' -Pfad $f.FullName -Fehler $_; $sig = $null }
    if ($null -eq $sig) { return }
    if ($sig.IstGueltig -and -not $doppelt) { return }
    $status = [string]$sig.Status
    $schwere = 'Niedrig'
    $titel = 'Unsigniertes Programm im Projektordner'
    $beschr = 'Die Programmdatei "' + $f.Name + '" hat keine digitale Signatur. Bei selbst gebauten oder kleinen Werkzeugen ist das normal; bei Dateien aus dem Internet solltest du wissen, woher sie stammen.'
    if ([string]::Equals($status, 'Manipuliert', $o) -or [string]::Equals($status, 'Ungueltig', $o) -or [string]::Equals($status, 'NichtVertrauenswuerdig', $o)) {
        $schwere = 'Mittel'; $titel = 'Programm mit ungueltiger Signatur'
        $beschr = 'Die Programmdatei "' + $f.Name + '" ist signiert, aber die Signatur ist ungueltig, nicht vertrauenswuerdig oder die Datei wurde nach dem Signieren veraendert.'
        if ($sig.Signierer -and [string]::Equals([string]$sig.Signierer, [string]$sig.Aussteller, $o)) {
            $beschr += ' Das Zertifikat hat sich selbst ausgestellt (' + [string]$sig.SigniererCN + '), niemand hat es bestaetigt.'
        }
    }
    if ($doppelt) {
        $schwere = 'Hoch'; $titel = 'Programm mit doppelter Endung'
        $beschr = 'Die Datei "' + $f.Name + '" tarnt sich mit einer doppelten Endung als harmlose Datei, ist aber ein Programm. Ein Doppelklick startet es.'
    }
    $versteckt = $false
    try { $versteckt = (([int]$f.Attributes -band 0x2) -ne 0) } catch { $versteckt = $false }
    if ($versteckt) { $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen 1; $beschr += ' Die Datei ist zusaetzlich versteckt.' }
    $wdkProjekt = $null
    if (-not $doppelt -and -not $versteckt) { $wdkProjekt = Get-ProjektWdkTreiberProjekt -Z $Z -F $f -Sig $sig }
    if ($null -ne $wdkProjekt) {
        $schwere = 'Info'
        $titel = 'Testsignierter Treiber aus deinem Treiberprojekt'
        $beschr = 'Die Treiberdatei "' + $f.Name + '" ist mit einem WDK-Testzertifikat signiert (' + [string]$sig.SigniererCN + ') und liegt in der Build-Ausgabe des Treiberprojekts im Ordner "' + [System.IO.Path]::GetFileName($wdkProjekt) + '". So baut Visual Studio Treiber zum Testen; Windows laedt sie nur, wenn der Testmodus fuer Treiber eingeschaltet ist.'
    }
    $cm = $null; $cmStufe = $null
    if (-not $doppelt -and [string]::Equals($schwere, 'Niedrig', [System.StringComparison]::Ordinal) -and -not $Z.Referenzen.Contains($f.Name)) {
        try { $cm = Get-ProjektCMakeEinstufung -Pfad $f.FullName }
        catch { Write-ProjektElementFehler -Z $Z -Pruefung 'CMake-Einstufung' -Pfad $f.FullName -Fehler $_; $cm = $null }
    }
    if ($null -ne $cm) {
        if ([string]::Equals([string]$cm.Stufe, 'Still', [System.StringComparison]::Ordinal)) { return }
        if ([string]::Equals([string]$cm.Stufe, 'Info', [System.StringComparison]::Ordinal) -or [string]::Equals([string]$cm.Stufe, 'Niedrig', [System.StringComparison]::Ordinal)) {
            $cmStufe = [string]$cm.Stufe
            $schwere = $cmStufe
            $titel = 'CMake-Testprogramm aus einem anderen Build-Ordner'
            $beschr = 'Die Programmdatei "' + $f.Name + '" ist ein kleines Testprogramm, das CMake beim Einrichten eines Builds erzeugt.' + (Get-ProjektCMakeText $cm)
        }
    }
    if ([string]::Equals($schwere, 'Niedrig', [System.StringComparison]::OrdinalIgnoreCase)) {
        if (-not $Z.ProgrammZahl.ContainsKey($E.W)) { $Z.ProgrammZahl[$E.W] = 0; $Z.ProgrammRest[$E.W] = 0 }
        $Z.ProgrammZahl[$E.W]++
        if ($Z.ProgrammZahl[$E.W] -gt $script:ProjektMaxProgrammFunde) { $Z.ProgrammRest[$E.W]++; return }
    }
    $D = Get-ProjektDateiKontext -Z $Z -E $E -Inhalt $null
    $daten = @{ SignaturStatus = [string]$sig.Status }
    if ($sig.Signierer) { $daten.Signierer = [string]$sig.Signierer }
    $aktion = Get-ProjektAktionDatei -D $D
    $empf = 'Nur starten, wenn du weisst, woher die Datei stammt. Sonst in Quarantaene verschieben.'
    $ind = 'programm-unsigniert'
    if ($null -ne $cmStufe) {
        $daten.CMakeStufe = $cmStufe
        $ind = 'cmake-testprogramm'
        $empf = 'Meist harmlos. Wenn du den Build-Ordner nicht mehr brauchst, kannst du ihn loeschen; CMake legt ihn beim naechsten Build neu an.'
        if ([string]::Equals($cmStufe, 'Info', [System.StringComparison]::Ordinal)) { $aktion = $null }
    }
    if ($null -ne $wdkProjekt) {
        $daten.TreiberProjekt = [string]$wdkProjekt
        $ind = 'treiber-testsigniert'
        $empf = 'Nichts zu tun, wenn du diesen Treiber selbst gebaut hast. Wenn nicht, pruef, woher das Projekt stammt.'
        $aktion = $null
    }
    Get-ProjektRoh -D $D -Kategorie 'Binaerdatei' -Schwere $schwere -Titel $titel -Beschreibung $beschr -Wert ($f.Name + ' (' + $f.Length + ' Bytes, Signatur: ' + $sig.Status + ')') `
        -Empfehlung $empf -Aktion $aktion -Name $f.Name -Bewertung @{ Punkte = 0; Indikatoren = @($ind) } -Daten $daten
    Get-ProjektFundeAusgabe -Z $Z -D $D
}

function Get-ProjektLnkText {
    param([byte[]]$Bytes, [int]$Start, [int]$MaxBytes, [switch]$Unicode)
    if ($Start -lt 0 -or $Start -ge $Bytes.Length) { return '' }
    $max = [Math]::Min($MaxBytes, $Bytes.Length - $Start)
    if ($max -le 0) { return '' }
    $s = $null
    if ($Unicode) { $s = [System.Text.Encoding]::Unicode.GetString($Bytes, $Start, $max - ($max % 2)) }
    else { $s = [System.Text.Encoding]::Default.GetString($Bytes, $Start, $max) }
    $p = $s.IndexOf([char]0)
    if ($p -ge 0) { $s = $s.Substring(0, $p) }
    return $s
}

function Get-ProjektLnkInfo {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $b = $null
    try { $b = Get-ProjektDateiAnfang -Pfad $Pfad -MaxBytes $script:ProjektMaxVerknuepfungBytes }
    catch { return @{ Fehler = [string]$_.Exception.Message } }
    if ($null -eq $b -or $b.Length -lt 0x4C) { return $null }
    try {
        if ([System.BitConverter]::ToUInt32($b, 0) -ne 0x4C) { return $null }
        $flags = [System.BitConverter]::ToUInt32($b, 0x14)
        $pos = 0x4C
        if (($flags -band 0x1) -ne 0) { $pos += 2 + [System.BitConverter]::ToUInt16($b, $pos) }
        $ziel = ''
        if (($flags -band 0x2) -ne 0 -and ($pos + 28) -le $b.Length) {
            $groesse = [int][System.BitConverter]::ToUInt32($b, $pos)
            $kopf = [System.BitConverter]::ToUInt32($b, $pos + 4)
            $liFlags = [System.BitConverter]::ToUInt32($b, $pos + 8)
            if (($liFlags -band 0x1) -ne 0) {
                if ($kopf -ge 0x24 -and ($pos + 32) -le $b.Length) {
                    $uOff = [int][System.BitConverter]::ToUInt32($b, $pos + 28)
                    if ($uOff -gt 0) { $ziel = Get-ProjektLnkText -Bytes $b -Start ($pos + $uOff) -MaxBytes 2048 -Unicode }
                }
                if ([string]::IsNullOrEmpty($ziel)) { $ziel = Get-ProjektLnkText -Bytes $b -Start ($pos + [int][System.BitConverter]::ToUInt32($b, $pos + 16)) -MaxBytes 1024 }
                $suffix = Get-ProjektLnkText -Bytes $b -Start ($pos + [int][System.BitConverter]::ToUInt32($b, $pos + 24)) -MaxBytes 1024
                if (-not [string]::IsNullOrEmpty($suffix)) { $ziel += $suffix }
            }
            $pos += $groesse
        }
        $unicode = (($flags -band 0x80) -ne 0)
        $namen = @('Name', 'RelativerPfad', 'Arbeitsordner', 'Argumente', 'Symbol')
        $bits = @(0x4, 0x8, 0x10, 0x20, 0x40)
        $werte = @{}
        for ($k = 0; $k -lt 5; $k++) {
            if (($flags -band $bits[$k]) -eq 0) { continue }
            if (($pos + 2) -gt $b.Length) { break }
            $anz = [int][System.BitConverter]::ToUInt16($b, $pos)
            $pos += 2
            $laenge = $anz; if ($unicode) { $laenge = $anz * 2 }
            if (($pos + $laenge) -gt $b.Length) { break }
            if ($unicode) { $werte[$namen[$k]] = [System.Text.Encoding]::Unicode.GetString($b, $pos, $laenge) }
            else { $werte[$namen[$k]] = [System.Text.Encoding]::Default.GetString($b, $pos, $laenge) }
            $pos += $laenge
        }
        $runden = 0
        while (($pos + 8) -le $b.Length -and $runden -lt 64) {
            $runden++
            $bs = [int][System.BitConverter]::ToUInt32($b, $pos)
            if ($bs -lt 8) { break }
            $sig = [System.BitConverter]::ToUInt32($b, $pos + 4)
            if ($sig -eq 2684354561 -and ($pos + 788) -le $b.Length -and [string]::IsNullOrEmpty($ziel)) {
                $ziel = Get-ProjektLnkText -Bytes $b -Start ($pos + 268) -MaxBytes 520 -Unicode
                if ([string]::IsNullOrEmpty($ziel)) { $ziel = Get-ProjektLnkText -Bytes $b -Start ($pos + 8) -MaxBytes 260 }
            }
            $pos += $bs
        }
        if ([string]::IsNullOrEmpty($ziel)) { $ziel = [string]$werte['RelativerPfad'] }
        return @{ Ziel = $ziel; Argumente = [string]$werte['Argumente']; Arbeitsordner = [string]$werte['Arbeitsordner']; Symbol = [string]$werte['Symbol'] }
    } catch {
        return @{ Fehler = ('Aufbau der Verknuepfung nicht lesbar: ' + [string]$_.Exception.Message) }
    }
}

function Find-ProjektVerknuepfung {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$E)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $f = $E.F
    $ext = $f.Extension.ToLowerInvariant()
    $D = Get-ProjektDateiKontext -Z $Z -E $E -Inhalt $null
    $empf = 'Nicht doppelklicken. Die Datei in Quarantaene verschieben.'
    if ([string]::Equals($ext, '.lnk', [System.StringComparison]::OrdinalIgnoreCase)) {
        $info = Get-ProjektLnkInfo -Pfad $f.FullName
        if ($null -eq $info) { return }
        if ($info.ContainsKey('Fehler')) { Write-ProjektElementFehler -Z $Z -Pruefung 'Verknuepfung lesen (C11)' -Pfad $f.FullName -Fehler $info.Fehler; return }
        $prog = ''
        try { $prog = [System.IO.Path]::GetFileNameWithoutExtension(([string]$info.Ziel).Trim([char]34)).ToLowerInvariant() } catch { $prog = '' }
        $netz = [System.Collections.Generic.List[string]]::new()
        foreach ($teil in @(@('Ziel', [string]$info.Ziel), @('Symbol', [string]$info.Symbol), @('Arbeitsordner', [string]$info.Arbeitsordner))) {
            if (-not [string]::IsNullOrWhiteSpace($teil[1]) -and (Test-WaechterNetzwerkPfad $teil[1])) { $netz.Add($teil[0] + ': ' + (ConvertTo-WaechterAnzeigeText $teil[1])) }
        }
        if (-not $Mu.ShellProgramme.Contains($prog)) {
            if ($netz.Count -eq 0) { return }
            Get-ProjektRoh -D $D -Kategorie 'Verknuepfung' -Schwere 'Mittel' -Titel 'Verknuepfung zeigt ins Netzwerk' `
                -Beschreibung ('Die Verknuepfung "' + (ConvertTo-WaechterAnzeigeText $f.Name) + '" verweist auf einen anderen Rechner im Netzwerk (' + ($netz -join '; ') + '). Windows greift beim Anzeigen oder Oeffnen darauf zu und meldet sich dabei unter Umstaenden automatisch mit deinem Konto an. Der Scan hat nichts davon geoeffnet.') `
                -Wert ($netz -join '; ') -Empfehlung $empf -Aktion (Get-ProjektAktionDatei -D $D) -Name $f.Name -Bewertung @{ Punkte = 25; Indikatoren = @('verknuepfung-netz') }
            Get-ProjektFundeAusgabe -Z $Z -D $D
            return
        }
        $text = ([string]$info.Ziel + ' ' + [string]$info.Argumente).Trim($script:WaechterAsciiLeerraum)
        Find-ProjektReferenzen -Z $Z -Text $text
        $b = Get-ProjektBewertung -Text $text -Gruppe 'Befehl'
        $schwere = 'Hoch'; if ($b.Punkte -ge 50) { $schwere = 'Kritisch' }
        if ($Mu.DoppelEndungLnk.IsMatch($f.Name)) { $schwere = 'Kritisch' }
        $beschr = 'Die Verknuepfung "' + $f.Name + '" sieht aus wie eine normale Datei, startet aber ' + $prog + '. Ein Doppelklick fuehrt die Befehle darin aus.'
        if ($b.Punkte -gt 0) { $beschr += ' Auffaellig: ' + $b.Beschreibung + '.' }
        if ($netz.Count -gt 0) { $beschr += ' Sie verweist ausserdem auf einen anderen Rechner im Netzwerk (' + ($netz -join '; ') + ').' }
        Get-ProjektRoh -D $D -Kategorie 'Verknuepfung' -Schwere $schwere -Titel ('Verknuepfung startet ' + $prog) -Beschreibung $beschr -Wert $text `
            -Empfehlung $empf -Aktion (Get-ProjektAktionDatei -D $D) -Name $f.Name -Bewertung $b -Daten @{ Ziel = [string]$info.Ziel }
    } elseif ([string]::Equals($ext, '.url', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($ext, '.website', [System.StringComparison]::OrdinalIgnoreCase)) {
        $inh = Get-ProjektTextInhalt -Pfad $f.FullName -MaxBytes $script:ProjektMaxVerknuepfungBytes
        if ($null -ne $inh.Fehler) { Write-ProjektElementFehler -Z $Z -Pruefung 'Verknuepfung lesen (C11)' -Pfad $f.FullName -Fehler $inh.Fehler; return }
        if ($inh.ZuGross) { Write-ProjektElementFehler -Z $Z -Pruefung 'Verknuepfung lesen (C11)' -Pfad $f.FullName -Fehler ('Die Internet-Verknuepfung ist ungewoehnlich gross (' + $f.Length + ' Bytes) und wurde nicht geprueft. Oeffne sie nicht.'); return }
        if ($null -eq $inh.Text) { return }
        $m = $Mu.UrlGefahr.Match($inh.Text)
        if (-not $m.Success) { return }
        Get-ProjektRoh -D $D -Kategorie 'Verknuepfung' -Schwere 'Mittel' -Titel 'Internet-Verknuepfung auf lokale Datei oder Netzwerkfreigabe' `
            -Beschreibung ('Die Verknuepfung "' + $f.Name + '" zeigt nicht auf eine Webseite, sondern auf eine Datei oder eine Netzwerkfreigabe. Ein Doppelklick kann ein Programm starten oder Anmeldedaten an einen fremden Rechner senden.') `
            -Wert $m.Value.Trim($script:WaechterAsciiLeerraum) -Empfehlung $empf -Aktion (Get-ProjektAktionDatei -D $D) -Name $f.Name -Bewertung @{ Punkte = 25; Indikatoren = @('verknuepfung-datei') }
    } else {
        $art = 'Explorer-Befehlsdatei (.scf)'
        $grund = 'Windows verarbeitet diese Datei schon beim Anzeigen des Ordners (z. B. Symbol von einem fremden Rechner laden) - das kann Anmeldedaten verraten.'
        if (-not [string]::Equals($ext, '.scf', [System.StringComparison]::OrdinalIgnoreCase)) {
            $art = 'Bibliotheks- oder Suchverknuepfung (' + $ext + ')'
            $grund = 'Diese Datei kann auf entfernte Speicherorte zeigen; Windows greift beim Oeffnen des Ordners darauf zu.'
        }
        Get-ProjektRoh -D $D -Kategorie 'Verknuepfung' -Schwere 'Mittel' -Titel ($art + ' im Projekt') `
            -Beschreibung ('Die Datei "' + $f.Name + '" ist eine ' + $art + '. ' + $grund + ' In Projekten wird so etwas normalerweise nicht gebraucht.') `
            -Wert $f.Name -Empfehlung $empf -Aktion (Get-ProjektAktionDatei -D $D) -Name $f.Name -Bewertung @{ Punkte = 25; Indikatoren = @('explorer-datei') }
    }
    Get-ProjektFundeAusgabe -Z $Z -D $D
}

function Get-ProjektMuster {
    if ($null -ne $script:ProjektMuster) { return $script:ProjektMuster }
    $ci = { param([string]$Muster) return (New-WaechterRegex -Muster $Muster) }
    $cs = { param([string]$Muster) return (New-WaechterRegex -Muster $Muster -MitGrossKlein) }
    $vergleich = [System.StringComparer]::OrdinalIgnoreCase
    $Mu = @{}

    $Mu.Utf8 = New-Object System.Text.UTF8Encoding($false)
    $Mu.Utf8Streng = New-Object System.Text.UTF8Encoding($false, $true)
    $Mu.Ansi = [System.Text.Encoding]::GetEncoding(1252)
    $Mu.Zeilenumbruch = & $cs '\r\n|\n|\r'
    $Mu.LeerraumLang = & $cs '[ \t]{40,}'
    $Mu.LeerraumAnzeige = [System.Text.RegularExpressions.MatchEvaluator]{
        param($treffer)
        return (' [... ' + (Get-ProjektLeerraumBreite $treffer.Value) + ' Zeichen Leerraum ...] ')
    }

    $tabelle = { param([object]$Quelle) $d = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase); foreach ($k in $Quelle.Keys) { $d[[string]$k] = [string]$Quelle[$k] }; return ,$d }
    $menge = { param([object[]]$Werte) $h = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase); foreach ($w in $Werte) { [void]$h.Add([string]$w) }; return ,$h }

    $Mu.Gruppen = & $tabelle @{
        '.ps1' = 'PowerShell'; '.psm1' = 'PowerShell'; '.psd1' = 'PowerShell'
        '.bat' = 'Batch'; '.cmd' = 'Batch'
        '.js' = 'JavaScript'; '.jse' = 'JavaScript'; '.mjs' = 'JavaScript'; '.cjs' = 'JavaScript'; '.ts' = 'JavaScript'
        '.tsx' = 'JavaScript'; '.jsx' = 'JavaScript'; '.vue' = 'JavaScript'
        '.vbs' = 'VBScript'; '.vbe' = 'VBScript'; '.bas' = 'VBScript'
        '.wsf' = 'Befehl'; '.hta' = 'Befehl'; '.sh' = 'Befehl'; '.ahk' = 'Befehl'; '.au3' = 'Befehl'
        '.py' = 'Python'; '.pyw' = 'Python'
        '.cs' = 'CSharp'; '.vb' = 'CSharp'; '.fs' = 'CSharp'; '.csx' = 'CSharp'
        '.lua' = 'Spiel'; '.luau' = 'Spiel'
    }
    $Mu.OhneJsWeb = & $menge @('base64-dekodieren', 'download', 'webclient', 'webrequest', 'github-raw', 'base64-blob', 'registry-lesen', 'environment-lesen', 'browserdaten')
    $Mu.OhneSpiel = & $menge @('speicher-injektion', 'thread-start', 'writeprocessmemory', 'funktionszeiger')
    $Mu.Kombis = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ($null -ne $script:WaechterKombis) { foreach ($k in $script:WaechterKombis) { $Mu.Kombis[[string]$k.Name] = $k.Alle } }

    $Mu.Endungen = & $tabelle $script:ProjektEndungen
    $Mu.SonderNamen = & $tabelle $script:ProjektSonderNamen
    $Mu.BuildOrdner = & $menge $script:ProjektBuildOrdner
    $Mu.VenvOrdner = & $menge ($script:ProjektVenvOrdner + @('site-packages'))
    $Mu.GitDaten = & $menge $script:ProjektGitDaten
    $Mu.NuGetWerkzeuge = & $menge @('init.ps1', 'install.ps1', 'uninstall.ps1')
    $Mu.MassenProgramme = & $menge @('.sys', '.scr', '.com')
    $Mu.BuildArten = & $menge @('Skript', 'MsBuild', 'Verknuepfung')
    $Mu.BuildEreignisEltern = & $menge @('PreBuildEvent', 'PostBuildEvent', 'PreLinkEvent', 'CustomBuildStep', 'CustomBuild')
    $Mu.UnityApiMerkmale = & $menge @('cs-prozess', 'cs-internet', 'assembly-laden', 'cs-assembly-datei', 'cs-datei-schreiben')
    $Mu.AutoArten = & $menge @('MsBuild', 'VsCode', 'VsCodeWorkspace', 'PaketJson', 'Composer', 'PyProject', 'NodeModulPaket',
        'BindingGyp', 'CMake', 'Make', 'Gradle', 'BuildRs', 'Unreal', 'PythonAuto', 'GitKonfig', 'GitHook', 'GitAttribute', 'GitModule',
        'VsStart', 'PythonPth', 'HuskyHook', 'Maven', 'NuGetKonfig', 'NpmKonfig', 'YarnKonfig')
    $Mu.AusfuehrbarEndungen = & $menge @('.exe', '.scr', '.com', '.pif', '.bat', '.cmd', '.ps1', '.psm1', '.vbs', '.vbe', '.js',
        '.jse', '.wsf', '.wsh', '.hta', '.msi', '.msp', '.lnk', '.cpl', '.dll', '.ocx', '.sys', '.jar', '.reg', '.url', '.inf',
        '.sct', '.chm', '.appref-ms', '.application')
    $Mu.ProgrammEndungen = & $menge @('.exe', '.dll', '.node', '.sys', '.scr', '.com', '.cpl', '.ocx')
    $Mu.TextArten = & $menge @('Skript', 'Python', 'MsBuild')

    $bereiche = @(@(0x00AD, 0x00AD), @(0x200B, 0x200D), @(0x202A, 0x202E), @(0x2060, 0x2064), @(0x2066, 0x2069), @(0x180E, 0x180E), @(0x3164, 0x3164), @(0x115F, 0x1160), @(0xFEFF, 0xFEFF))
    $zeichen = [System.Collections.Generic.List[char]]::new()
    foreach ($bereich in $bereiche) {
        for ($c = $bereich[0]; $c -le $bereich[1]; $c++) { $zeichen.Add([char]$c) }
    }
    $Mu.UnsichtbarZeichen = $zeichen.ToArray()
    $klasse = New-Object System.Text.StringBuilder
    foreach ($bereich in $bereiche) {
        [void]$klasse.Append(([string]::Format('\u{0:X4}-\u{1:X4}', $bereich[0], $bereich[1])))
    }
    $Mu.Unsichtbar = & $cs ('[' + $klasse.ToString() + ']')
    $bu = [System.Collections.Generic.List[char]]::new()
    foreach ($c in @(0x0A, 0x0D, 0x1C, 0x1D, 0x1E, 0x85, 0x2028, 0x2029, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069)) { $bu.Add([char]$c) }
    $Mu.BidiOderUmbruch = $bu.ToArray()
    $Mu.RtlBuchstabe = & $cs ([string]::Format('(?=\p{{L}})[\u{0:X4}-\u{1:X4}\u{2:X4}-\u{3:X4}\u{4:X4}-\u{5:X4}]|[\u{6:X4}\u{7:X4}\u{8:X4}\u{9:X4}][\u{10:X4}-\u{11:X4}]',
        0x0590, 0x08FF, 0xFB1D, 0xFDFF, 0xFE70, 0xFEFC, 0xD802, 0xD803, 0xD83A, 0xD83B, 0xDC00, 0xDFFF))
    $zeilenEnde = [string]::Format('(?=[\r\n\u{0:X4}-\u{1:X4}\u{2:X4}\u{3:X4}\u{4:X4}]|\z)', 0x1C, 0x1E, 0x85, 0x2028, 0x2029)
    $Mu.BidiRestZeile = & $cs ('\G[ \t''",;)\]}]*' + $zeilenEnde)
    $Mu.BidiRestZeileXml = & $cs ('\G(?:[ \t''",;)\]}]|</[A-Za-z_][\w:.-]*[ \t]*>)*' + $zeilenEnde)
    $vz = [System.Collections.Generic.List[char]]::new()
    for ($c = 0xFE00; $c -le 0xFE0F; $c++) { $vz.Add([char]$c) }
    $Mu.VariantenZeichen = $vz.ToArray()
    $Mu.VariantenFolge = & $cs ([string]::Format('(?:[\u{0:X4}-\u{1:X4}]|\u{2:X4}[\u{3:X4}-\u{4:X4}\u{5:X4}-\u{6:X4}]){{{7},}}', 0xFE00, 0xFE0F, 0xDB40, 0xDC00, 0xDC7F, 0xDD00, 0xDDEF, $script:ProjektMinVariantenFolge))
    $Mu.Lex = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::Ordinal)
    $Mu.Lex['C'] = & $cs '(?<k>//[^\r\n]*|/\*[\s\S]*?\*/)|(?<s>"""[\s\S]*?"""|"(?:[^"\\\r\n]|\\[\s\S])*"|''(?:[^''\\\r\n]|\\[\s\S])*''|`(?:[^`\\]|\\[\s\S])*`)'
    $Mu.Lex['CSharp'] = & $cs '(?<k>//[^\r\n]*|/\*[\s\S]*?\*/)|(?<s>"""[\s\S]*?"""|(?:\$@|@\$?)"(?:[^"]|"")*"|"(?:[^"\\\r\n]|\\[\s\S])*"|''(?:[^''\\\r\n]|\\[\s\S])*'')'
    $Mu.Lex['Python'] = & $cs '(?<k>#[^\r\n]*)|(?<s>"""[\s\S]*?"""|''''''[\s\S]*?''''''|"(?:[^"\\\r\n]|\\[\s\S])*"|''(?:[^''\\\r\n]|\\[\s\S])*'')'
    $Mu.Lex['PowerShell'] = & $cs '(?<k><#[\s\S]*?#>|#[^\r\n]*)|(?<s>@"[ \t]*\r?\n[\s\S]*?\r?\n[ \t]*"@|@''[ \t]*\r?\n[\s\S]*?\r?\n[ \t]*''@|"(?:[^"`]|`[\s\S]|"")*"|''(?:[^'']|'''')*'')'
    $Mu.Lex['Batch'] = & $cs '(?<k>(?im:^[ \t@]*(?:rem(?=[ \t\r\n]|$)[^\r\n]*|::[^\r\n]*)))|(?<s>"[^"\r\n]*")'
    $Mu.Lex['VB'] = & $cs '(?<k>''[^\r\n]*|(?im:^[ \t]*rem(?=[ \t\r\n]|$)[^\r\n]*))|(?<s>"(?:[^"\r\n]|"")*")'
    $Mu.Lex['Lua'] = & $cs '(?<k>--\[(?<k1>=*)\[[\s\S]*?\]\k<k1>\]|--[^\r\n]*)|(?<s>\[(?<s1>=*)\[[\s\S]*?\]\k<s1>\]|"(?:[^"\\\r\n]|\\[\s\S])*"|''(?:[^''\\\r\n]|\\[\s\S])*'')'
    $Mu.Lex['Xml'] = & $cs '(?<k><!--[\s\S]*?-->)|(?<s><!\[CDATA\[[\s\S]*?\]\]>)|(?<t><[^<>]*>)'
    $Mu.Lex['Hash'] = & $cs '(?<k>(?m:(?:^|(?<=[ \t]))#[^\r\n]*))|(?<s>"""[\s\S]*?"""|''''''[\s\S]*?''''''|"(?:[^"\\\r\n]|\\[\s\S])*"|''(?:[^''\r\n]|'''')*'')'
    $Mu.Lex['Ini'] = & $cs '(?<k>(?m:^[ \t]*[;#][^\r\n]*)|(?<=[ \t])[;#][^\r\n]*)|(?<s>"(?:[^"\\\r\n]|\\[\s\S])*")'
    $Mu.Lex['Js'] = & $cs '(?<k>//[^\r\n]*|/\*[\s\S]*?\*/)|(?<s>"(?:[^"\\\r\n]|\\[\s\S])*"|''(?:[^''\\\r\n]|\\[\s\S])*''|`(?:[^`\\]|\\[\s\S])*`|(?<=(?:(?m:^)|[(,=:\[!&|?{};~^+\-*%]|=>|\b(?:return|typeof|case|do|else|in|of|void|delete|throw|new|yield|await|instanceof))\s*)/(?![*/])(?:[^/\\\r\n\[]|\\.|\[(?:[^\]\\\r\n]|\\.)*\])+/[A-Za-z]*)'
    $phpKs = '(?<k>//(?:[^\r\n?]|\?(?!>))*|#(?!\[)(?:[^\r\n?]|\?(?!>))*|/\*[\s\S]*?\*/)|(?<s><<<[ \t]*(?:''(?<h>[A-Za-z_][A-Za-z0-9_]*)''|"(?<h>[A-Za-z_][A-Za-z0-9_]*)"|(?<h>[A-Za-z_][A-Za-z0-9_]*))\r?\n(?:[\s\S]*?\r?\n)??[ \t]*\k<h>(?![A-Za-z0-9_])|"(?:[^"\\]|\\[\s\S])*"|''(?:[^''\\]|\\[\s\S])*'')'
    $Mu.Lex['Php'] = & $cs ('(?<c>(?:\A|\?>)[\s\S]*?(?:<\?(?:(?i:php)\b|=)?|\z))|' + $phpKs)
    $Mu.LexPhpCode = & $cs $phpKs
    $blade = '\{!![\s\S]*?!!\}|\{\{[\s\S]*?\}\}|@[A-Za-z_][A-Za-z0-9_]*[ \t]*\((?:[^()\r\n]|\((?:[^()\r\n]|\([^()\r\n]*\))*\))*\)'
    $bladePhp = '@php\b(?:[\s\S]*?@endphp\b|[\s\S]*)'
    $Mu.LexPhpHtml = & $cs ('(?<k><!--[\s\S]*?-->|(?<kb>\{\{--[\s\S]*?--\}\}))|(?<c>(?<js>(?i:<script\b)(?:[\s\S]*?(?i:</script\s*>)|[\s\S]*))|' + $blade + '|' + $bladePhp + ')|(?<t><[A-Za-z/!?](?>' + $blade + '|[^<>{@]+|[{@])*>)')
    $Mu.LexBlade = & $cs ($blade + '|' + $bladePhp)
    $Mu.LexHtmlAttribut = & $cs '(?<n>[^\s=<>"''/]+)[ \t\r\n]*=[ \t\r\n]*(?<v>"[^"]*"|''[^'']*'')'
    $Mu.LexHtmlSkriptAttribut = & $ci '^(?:on[a-z]|[@:]|(?:x|v)-|wire:)|=[ \t\r\n]*["''][ \t\r\n]*(?:javascript|vbscript):'
    $Mu.LexXmlWert = & $cs '"[^"]*"|''[^'']*'''
    $Mu.StelleAngabe = & $cs '^([0-9]{1,9}):([0-9]{1,9}):U\+([0-9A-F]{4})\z'
    $Mu.LexEndungen = & $tabelle @{
        '.c' = 'C'; '.cc' = 'C'; '.cpp' = 'C'; '.cxx' = 'C'; '.h' = 'C'; '.hh' = 'C'; '.hpp' = 'C'; '.hxx' = 'C'; '.inl' = 'C'; '.ipp' = 'C'
        '.java' = 'C'; '.kt' = 'C'; '.kts' = 'C'; '.go' = 'C'; '.rs' = 'C'; '.swift' = 'C'; '.m' = 'C'; '.mm' = 'C'; '.scala' = 'C'
        '.groovy' = 'C'; '.gradle' = 'C'; '.dart' = 'C'; '.php' = 'Php'; '.js' = 'Js'; '.jse' = 'Js'; '.mjs' = 'Js'; '.cjs' = 'Js'
        '.ts' = 'Js'; '.tsx' = 'Js'; '.jsx' = 'Js'; '.vue' = 'C'; '.json' = 'C'; '.map' = 'C'; '.ipynb' = 'C'
        '.cs' = 'CSharp'; '.csx' = 'CSharp'
        '.py' = 'Python'; '.pyw' = 'Python'
        '.ps1' = 'PowerShell'; '.psm1' = 'PowerShell'; '.psd1' = 'PowerShell'
        '.bat' = 'Batch'; '.cmd' = 'Batch'
        '.vb' = 'VB'; '.vbs' = 'VB'; '.vbe' = 'VB'; '.bas' = 'VB'
        '.lua' = 'Lua'; '.luau' = 'Lua'
        '.xml' = 'Xml'; '.xaml' = 'Xml'; '.config' = 'Xml'; '.resx' = 'Xml'; '.svg' = 'Xml'; '.nuspec' = 'Xml'; '.xlf' = 'Xml'; '.xliff' = 'Xml'
        '.csproj' = 'Xml'; '.vbproj' = 'Xml'; '.fsproj' = 'Xml'; '.vcxproj' = 'Xml'; '.props' = 'Xml'; '.targets' = 'Xml'; '.proj' = 'Xml'; '.user' = 'Xml'
        '.yml' = 'Hash'; '.yaml' = 'Hash'; '.toml' = 'Hash'; '.lock' = 'Hash'; '.cmake' = 'Hash'; '.mk' = 'Hash'
        '.ini' = 'Ini'; '.cfg' = 'Ini'
    }
    $Mu.LexArten = & $tabelle @{
        'MsBuild' = 'Xml'; 'PaketJson' = 'C'; 'Composer' = 'C'; 'NodeModulPaket' = 'C'; 'VsCode' = 'C'; 'VsCodeWorkspace' = 'C'
        'Unreal' = 'C'; 'Gradle' = 'C'; 'BuildRs' = 'C'; 'BindingGyp' = 'Python'; 'PythonAuto' = 'Python'
        'PyProject' = 'Hash'; 'CMake' = 'Hash'; 'Make' = 'Hash'; 'Requirements' = 'Hash'; 'GitAttribute' = 'Hash'
        'GitKonfig' = 'Ini'; 'GitModule' = 'Ini'
        'VsStart' = 'C'; 'PythonPth' = 'Python'; 'HuskyHook' = 'Hash'; 'Maven' = 'Xml'; 'NuGetKonfig' = 'Xml'; 'NpmKonfig' = 'Ini'
        'YarnKonfig' = 'Hash'
    }
    $Mu.BidiDatenEndungen = & $menge @('.resx', '.po', '.xlf', '.xliff', '.json')
    $Mu.BidiDatenNichtArten = & $menge @('PaketJson', 'Composer', 'NodeModulPaket', 'VsCode', 'VsCodeWorkspace', 'BindingGyp', 'VsStart')

    $bruchWeb = 'Web' + 'Client'
    $bruchLaden = 'Down' + 'load'
    $bruchVerborgen = 'hid' + 'den'
    $bruchPs = 'power' + 'shell'
    $bruchAssembly = 'Assem' + 'bly'
    $bruchB64 = 'Base' + '64'

    $Mu.Base64Kurz = & $cs '(?<![A-Za-z0-9+/])([A-Za-z0-9+/]{40})[A-Za-z0-9+/]{160,}={0,2}'
    $Mu.PsTick = & $ci '(?<=[a-z0-9])`(?=[a-z0-9])'
    $Mu.BatchCaret = & $ci '(?<=[a-z0-9])\^(?=[a-z0-9])'
    $Mu.Verkettung = & $cs '([''"])[ \t]*[+&][ \t]*\1'
    $Mu.PsUmgebungIex = & $ci ('\$(?:env:com' + 'spec|shell' + 'id|ps' + 'home|verbose' + 'preference\.tostring\(\))\s*\[\s*\d+\s*[,\]]')
    $Mu.PsFormat = & $ci '["''](?:\{\d+\}){3,}["'']\s*-f\b'
    $Mu.PsTickWort = & $ci '(?<=[a-z])`(?=[cdg-mo-qswx-z])'
    $Mu.BatchCaretWort = & $ci '(?<=[a-z])\^(?=[a-z])'
    $Mu.BatchTeil = & $ci '%[a-z0-9_]+:~[ \t]*[+-]?(?:0x[0-9a-f]+|\d+)(?:,[ \t]*[+-]?(?:0x[0-9a-f]+|\d+))?%'
    $Mu.BatchProzent = & $ci '%%|%~[a-z]*(?:\$[^:%\r\n]*:)?[0-9]|%[0-9*]|%(?<n>[^%\r\n:]+)(?::~(?<a>[^,%\r\n]*)(?:,(?<b>[^%\r\n]*))?|:(?<s>[^%\r\n]*))?%'
    $Mu.BatchAusruf = & $ci '!(?<n>[^!\r\n:%]+)(?::~(?<a>[^,!\r\n]*)(?:,(?<b>[^!\r\n]*))?|:(?<s>[^!\r\n]*))?!'
    $Mu.BatchErsetzenDa = & $ci '%[^%\r\n:]+:\*?[^%\r\n=]+=[^%\r\n]*%|![^!\r\n:%]+:\*?[^!\r\n=]+=[^!\r\n]*!'
    $Mu.BatchSet = & $ci '(?:^|[\s@(])set[ \t]+(?!/[ap]\b)(?:"(?<n>[^"=]+)=(?<v>[^\r\n]*?)"(?=[ \t]*(?:$|[)<>]))|(?<n>[^\s"=]+)=(?<v>[^\r\n]*))'
    $Mu.BatchStandard = & $tabelle @{
        'COMSPEC' = 'C:\WINDOWS\system32\cmd.exe'; 'SystemRoot' = 'C:\WINDOWS'; 'windir' = 'C:\WINDOWS'; 'SystemDrive' = 'C:'
        'ProgramData' = 'C:\ProgramData'; 'ALLUSERSPROFILE' = 'C:\ProgramData'; 'PUBLIC' = 'C:\Users\Public'
        'ProgramFiles' = 'C:\Program Files'; 'ProgramFiles(x86)' = 'C:\Program Files (x86)'; 'ProgramW6432' = 'C:\Program Files'
        'CommonProgramFiles' = 'C:\Program Files\Common Files'; 'OS' = 'Windows_NT'
        'PATHEXT' = '.COM;.EXE;.BAT;.CMD;.VBS;.VBE;.JS;.JSE;.WSF;.WSH;.MSC'
    }
    $Mu.BatchDynamisch = & $menge @('date', 'time')
    $Mu.JsEvalDekodiert = & $ci ('\bev' + 'al\s*\(\s*(?:at' + 'ob|unescape|decodeURIComponent|String\.fromCharCode|Buffer\.from|base' + '64\.b64decode|zlib\.decompress|codecs\.decode|bytes\.fromhex)\b')
    $Mu.JsFunctionKonstruktor = & $cs '\b(?:new\s+)?Function\s*\(\s*(?:atob|unescape|decodeURIComponent|String\.fromCharCode|Buffer\.from)\b'
    $Mu.HexKette = & $cs '(?:\\x[0-9a-fA-F]{2}){40,}'
    $Mu.FromCharCodeKette = & $ci 'fromCharCode\s*\(\s*(?:\d{2,3}\s*,\s*){10,}'
    $Mu.JsObfuscator = & $cs '\b_0x[0-9a-f]{4,6}\b'
    $Mu.JsKind = & $ci '\bchild_process\b|\bWScript\.Shell\b|\bShell\.Application\b|\bexecSync\s*\(|\bspawnSync\s*\('
    $Mu.NodeE = & $ci '\bnode(?:\.exe)?["'']?\s+(?:-e|--eval|-p|--print)\s+(?<c>"(?:[^"\\]|\\.){0,400}"|''(?:[^''\\]|\\.){0,400}''|\S{1,200})'
    $Mu.NodeHarmlos = & $ci '^(?!.*(?:child_process|\bexec|\bspawn|\bfork\b|\bhttps?\b|\bnet\b|\beval\b|\bFunction\b|\bBuffer\b|\batob\b|\bfetch\b|XMLHttpRequest|WebSocket|\bdns\b|\bvm\b|process\.binding|\\x[0-9a-f]{2}|\\u00[0-9a-f]{2}|fromCharCode|base64|powershell|\bcmd\b|\bcurl\b|\bwget\b|download))'
    $Mu.CsProzess = & $ci '\bProcess\.Start\s*\(|\bnew\s+ProcessStartInfo\b|\bShellExecute(?:Ex)?[AW]?\s*\('
    $Mu.CsInternet = & $ci ('\bnew\s+' + $bruchWeb + '\b|\bnew\s+HttpClient\b|\bHttpClient\s*\(|\bWebRequest\.Create\b|\bUnityWebRequest\.Get\b|\bURL' + $bruchLaden + 'ToFile\w*\b|\.' + $bruchLaden + '(?:String|Data|File)(?:Async)?\s*\(')
    $Mu.CsAssemblyDatei = & $ci '\bAssembly\.(?:LoadFrom|LoadFile|UnsafeLoadFrom)\s*\('
    $Mu.CsSchreiben = & $ci '\bFile\.WriteAllBytes\s*\('
    $Mu.CsDllImport = & $ci '[\[<]\s*DllImport\s*\('
    $sc = [System.Collections.Generic.List[string]]::new()
    foreach ($folge in @(@('fc', '48', '83', 'e4', 'f0'), @('fc', 'e8', '8[29]', '00', '00'))) {
        $sc.Add('0x' + ($folge -join '\s*,\s*0x'))
        $sc.Add('\\x' + ($folge -join '\\x'))
        $sc.Add(($folge -join ''))
    }
    $Mu.Shellcode = & $ci ($sc -join '|')
    $Mu.JsHost = & $ci '(?m)\brequire\s*\(|\bprocess\.(?:env|argv|platform|exit)\b|\bchild_process\b|\bWScript\b|\bActiveXObject\b|__dirname|\bmodule\.exports\b|^#!.*\bnode\b|\bfrom\s+[''"](?:node:|fs[''"]|child_process|os[''"]|https?[''"]|net[''"])'
    $interpreter = '(?:' + $bruchPs + '|pwsh|cmd|wscript|cscript|mshta|rundll32)'
    $Mu.StartVersteckt = & $ci ('\bstart\s+(?:"[^"]*"\s+)?/(?:b|min)\s+(?:"[^"]*"\s+)?' + $interpreter + '\b|\bstart-process\b(?=[^\r\n]{0,300}\b' + $interpreter + '(?:\.exe)?\b)[^\r\n]{0,300}-w(?:indowstyle)?\s+["'']?' + $bruchVerborgen)

    $polsterMin = [int][Math]::Ceiling($script:ProjektPolsterBreite / [double]$script:ProjektTabBreite)
    $Mu.Polster = & $cs ([string]::Format('(?<![ \t])(?=[ \t]{{{0}}})(?:(?>[ \t]{{{1},}})|(?> *)\t(?>[ \t]*))(?=[^ \t\r\n])', $polsterMin, $script:ProjektPolsterBreite))
    $Mu.PolsterLeer = [string]::new([char]32, $script:ProjektPolsterBreite)
    $Mu.BuchstabeOderZiffer = & $cs '[\p{L}\p{N}]'
    $Mu.KommentarStart = & $ci '^(?://|/\*|\*|<!--|--(?![-=>])|rem\s|::)'
    $Mu.KommentarSemikolon = & $menge @('.ini', '.cfg', '.ahk', '.au3', '.asm', '.inf', '.reg', '.s')
    $Mu.KommentarApostroph = & $menge @('.vb', '.vbs', '.vbe', '.bas')
    $Mu.RauteKeinKommentar = & $menge @('.c', '.cc', '.cpp', '.cxx', '.h', '.hh', '.hpp', '.hxx', '.inl', '.ipp', '.cs', '.m', '.mm',
        '.swift', '.fs', '.vb', '.rs')

    $Mu.KeinHex = & $cs '[^0-9a-fA-F]'
    $Mu.ZahlenByte = & $ci '\G\s*,?\s*(?:0x([0-9a-f]{1,2})(?![0-9a-fx])|(\d{1,3})(?![\dx]))'
    $Mu.ZahlenFolge = & $ci '\G(?:\s*,?\s*(?:0x[0-9a-f]{1,2}(?![0-9a-fx])|\d{1,3}(?![\dx])))+'
    $Mu.EscapeByte = & $ci '\G\\x([0-9a-f]{2})'
    $Mu.NurBase64 = & $cs '^[A-Za-z0-9+/\r\n]+={0,2}\s*$'
    $Mu.B64Pe = & $cs '(?<![A-Za-z0-9+/])TV[opqr][A-Za-z0-9+/]{60,}={0,2}'
    $Mu.B64PeRueck = & $cs '(?<![A-Za-z0-9+/=])={0,2}[A-Za-z0-9+/]{60,}[opqr]VT(?![A-Za-z0-9+/])'
    $Mu.HexPe = & $ci '(?<![0-9a-f])4d[ :-]?5a(?:[ :-]?[0-9a-f]{2}){62,}'
    $Mu.ZahlenListe77 = & $ci '77(?<![0-9a-fx]77)\s*,\s*90\s*,'
    $Mu.ZahlenListe0x = & $ci '0x4d(?<![0-9a-fx]0x4d)\s*,\s*0x5a\s*,'
    $Mu.EscapeMz = & $ci '\\x4d\\x5a(?:\\x[0-9a-f]{2}){62,}'
    $Mu.Gzip = & $cs '(?<![A-Za-z0-9+/])H4sI[A-Za-z0-9+/]{40,}={0,2}'
    $Mu.B64Literal = & $cs '(["''])([A-Za-z0-9+/]{200,}={0,2})\1'
    $Mu.DatenEndungen = & $menge @('.json', '.xml', '.resx', '.config', '.yml', '.yaml', '.toml', '.ini', '.cfg', '.csv', '.txt',
        '.svg', '.map', '.lock', '.ipynb', '.xaml', '.plist', '.csproj', '.vbproj', '.fsproj', '.vcxproj', '.props', '.targets',
        '.proj', '.user', '.uproject', '.uplugin', '.code-workspace', '.gitattributes', '.gitmodules', '.html', '.htm')

    $Mu.Referenz = & $ci '([\w.-]+\.(?:png|ico|jpe?g|gif|bmp|txt|dat|bin|pdf|mp3|wav|exe|dll|sys|node|com|scr))\b'
    $Mu.MsBuildVorfilter = & $ci 'PreBuildEvent|PostBuildEvent|PreLinkEvent|<Exec\b|UsingTask|CustomBuild|\$\(\['
    $Mu.MsBuildFunktion = & $ci ('\$\(\[(?:System\.)?(?:IO\.File|IO\.Directory|Diagnostics\.Process|Net\.' + $bruchWeb + '|Reflection\.' + $bruchAssembly + '|Convert|Environment)\]::(?:WriteAll\w*|AppendAll\w*|Copy|Move|Delete|Start|From' + $bruchB64 + 'String|Load\w*|SetEnvironmentVariable|' + $bruchLaden + 'String|' + $bruchLaden + 'File)\b')

    $Mu.JsonToken = & $cs '\G(?:(?<ws>\s+)|(?<lk>//[^\r\n]*)|(?<bk>/\*[\s\S]*?\*/)|(?<s>"(?:[^"\\\r\n]|\\.)*")|(?<n>-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?)|(?<l>true|false|null)|(?<p>[{}\[\]:,]))'
    $Mu.JsonEscape = & $cs '\\(?:u([0-9a-fA-F]{4})|(.))'
    $Mu.JsonEscapeAuswerter = [System.Text.RegularExpressions.MatchEvaluator]{
        param($treffer)
        if ($treffer.Groups[1].Success) { return [string][char][Convert]::ToInt32($treffer.Groups[1].Value, 16) }
        $z = $treffer.Groups[2].Value
        if ([string]::Equals($z, 'n', [System.StringComparison]::Ordinal)) { return "`n" }
        if ([string]::Equals($z, 'r', [System.StringComparison]::Ordinal)) { return "`r" }
        if ([string]::Equals($z, 't', [System.StringComparison]::Ordinal)) { return "`t" }
        if ([string]::Equals($z, 'b', [System.StringComparison]::Ordinal)) { return [string][char]8 }
        if ([string]::Equals($z, 'f', [System.StringComparison]::Ordinal)) { return [string][char]12 }
        return $z
    }
    $Mu.JsonEinfacherName = & $cs '^[A-Za-z_$][A-Za-z0-9_$-]*$'
    $Mu.JsonUnicodeEscape = & $cs '\\u[0-9A-Fa-f]{4}'

    $Mu.VsTerminal = & $ci '^terminal\.integrated\.(?:profiles|shell|shellArgs|env|automationProfile|automationShell)\.'
    $Mu.VsPfadSchluessel = & $ci '(?:path|commandline|\.home|\.tsdk|\.goroot|\.alternatetools|\.runtime(?:executable)?|\.executable|\.command|\.server)$'
    $Mu.VsProjektProgramm = & $ci '\$\{workspace(?:Folder|Root)|(?:^|\s|["''])\.{1,2}[\\/]|(?:^|\s|["''])[\w.-]+[\\/][^\s"'']*\.(?:exe|bat|cmd|ps1|js|cjs|mjs|sh|py|vbs)\b'
    $Mu.VsVenv = & $ci '(?:^|[\\/\s"''])\.?venv[\\/]|(?:^|[\\/\s"''])env[\\/](?:Scripts|bin)[\\/]|node_modules[\\/](?:typescript|\.bin|eslint|prettier)\b'
    $Mu.GitStandard = & $ci '^"?(?:git(?:\.exe)?|[a-z]:\\program files(?: \(x86\))?\\git\\(?:cmd|bin|mingw64\\bin)\\git\.exe|/usr/(?:local/)?bin/git)"?$'
    $benutzerVar = '(?:temp|tmp|appdata|localappdata|userprofile|public|homepath|onedrive|programdata|allusersprofile)'
    $Mu.StartBenutzerVar = & $ci ('%' + $benutzerVar + '%|\$\(' + $benutzerVar + '\)|\$\{(?:env:)?' + $benutzerVar + '\}|\$\{userHome\}')
    $Mu.StartBenutzerOrdner = & $ci '\\(?:users|appdata|programdata|temp|tmp|downloads)\\'
    $Mu.StartSystemOrdner = & $ci '^[a-z]:\\(?:windows|program files(?: \(x86\))?)\\'
    $Mu.StartVsCodeOrdner = & $ci '^\$\{(?:workspaceFolder|workspaceRoot|fileWorkspaceFolder|cwd)(?::[^}]*)?\}'
    $Mu.StartPfadSelbst = & $ci '^(?:%path%|\$\{env:path\}|\$\(path\))$'
    $Mu.StartUmgebung = & $tabelle @{
        'DOTNET_STARTUP_HOOKS' = 'hook'
        'COR_PROFILER_PATH' = 'profiler'; 'COR_PROFILER_PATH_32' = 'profiler'; 'COR_PROFILER_PATH_64' = 'profiler'
        'CORECLR_PROFILER_PATH' = 'profiler'; 'CORECLR_PROFILER_PATH_32' = 'profiler'; 'CORECLR_PROFILER_PATH_64' = 'profiler'
        'CORECLR_PROFILER_PATH_ARM32' = 'profiler'; 'CORECLR_PROFILER_PATH_ARM64' = 'profiler'
        'DOTNET_ROOT' = 'laufzeit'; 'DOTNET_ROOT(x86)' = 'laufzeit'; 'DOTNET_ROOT_X86' = 'laufzeit'; 'DOTNET_ROOT_X64' = 'laufzeit'; 'DOTNET_ROOT_ARM64' = 'laufzeit'
        'DOTNET_ADDITIONAL_DEPS' = 'deps'; 'DOTNET_SHARED_STORE' = 'deps'
        'ASPNETCORE_HOSTINGSTARTUPASSEMBLIES' = 'hosting'
        'NODE_OPTIONS' = 'node'
        'JAVA_TOOL_OPTIONS' = 'java'; '_JAVA_OPTIONS' = 'java'; 'JDK_JAVA_OPTIONS' = 'java'
        'PYTHONPATH' = 'python-pfad'; 'PYTHONSTARTUP' = 'python-start'
        'RUBYOPT' = 'ruby'; 'PERL5OPT' = 'perl'
        'PATH' = 'pfad'
    }
    $Mu.StartUmgebungVorfilter = & $ci 'DOTNET_(?:STARTUP_HOOKS|ROOT|ADDITIONAL_DEPS|SHARED_STORE)|COR(?:ECLR)?_PROFILER_PATH|NODE_OPTIONS|HOSTINGSTARTUPASSEMBLIES|_JAVA_OPTIONS|JAVA_TOOL_OPTIONS|PYTHONPATH|PYTHONSTARTUP|RUBYOPT|PERL5OPT|"PATH"|\\u[0-9a-f]{4}'
    $Mu.StartHostingBekannt = & $menge @('Microsoft.AspNetCore.SpaProxy')
    $Mu.NodeVorladen = & $cs '(?:^|(?<=[ \t]))(?<f>--require|-r|--import|--loader|--experimental-loader)(?:=|[ \t]+)(?<z>"[^"]*"|''[^'']*''|[^ \t"'']+)'
    $Mu.NodeInspektor = & $cs '(?:^|(?<=[ \t]))--inspect(?:-brk|-wait)?=(?:0\.0\.0\.0|\[::\]|::|\*)(?::[0-9]+)?(?=[ \t]|$)'
    $Mu.JavaAgent = & $cs '"-(?<f>javaagent|agentpath|agentlib):(?<z>[^"=]*)|(?:^|(?<=[ \t]))-(?<f>javaagent|agentpath|agentlib):(?:"(?<z>[^"]*)"|''(?<z>[^'']*)''|(?<z>[^ \t"''=]+))'
    $Mu.RubySchalter = & $cs '(?:^|(?<=[ \t]))-[dvwU]*(?<f>[rI])[ \t]*(?:"(?<z>[^"]*)"|''(?<z>[^'']*)''|(?<z>[^ \t"'']+))'
    $Mu.PerlSchalter = & $cs '(?:^|(?<=[ \t]))-[TUWtw]*(?<f>[MmI])[ \t]*(?:"(?<z>[^"]*)"|''(?<z>[^'']*)''|(?<z>[^ \t"'']+))'
    $Mu.PerlModulName = & $cs '^[A-Za-z_][A-Za-z0-9_]*(?:::[A-Za-z0-9_]+)*$'

    $Mu.PaketLebenszyklus = & $cs '"(?:preinstall|install|postinstall|prepare|prepublish|prestart|preuninstall|uninstall|postuninstall)"\s*:'
    $Mu.PyExec = & $cs '(?<![\w.])(?:exec|eval|compile)\s*\('
    $Mu.PyDekodierer = & $cs '\b(?:base64\.\w*decode\w*|b64decode|b32decode|b85decode|a85decode|zlib\.decompress|lzma\.decompress|bz2\.decompress|gzip\.decompress|marshal\.loads|codecs\.decode|bytes\.fromhex|binascii\.(?:unhexlify|a2b_base64)|unhexlify|pickle\.loads)\b|\[::-1\]'
    $Mu.PyDownload = & $ci '\b(?:urllib\.request\.urlopen|urlopen|urlretrieve|requests\.(?:get|post)|httpx\.(?:get|post)|urllib2\.urlopen|http\.client|socket\.socket|wget\.download|pycurl)\b'
    $Mu.PyProzess = & $cs '\b(?:subprocess\.(?:Popen|call|run|check_output|check_call|getoutput|getstatusoutput)|os\.system|os\.popen|os\.startfile|os\.exec[lv]p?e?)\s*\('
    $Mu.PyQuelle = & $ci '(?m)^[ \t]*(?:(?:-e[ \t]+)?(?:git|hg|svn|bzr)\+\S+|\S+[ \t]*@[ \t]*(?:https?|ftp|file)://\S+|(?:https?|ftp|file)://\S+|--(?:extra-)?index-url[ \t=]+\S+|-i[ \t]+\S+|--find-links[ \t=]+\S+|-f[ \t]+\S+|--trusted-host[ \t=]+\S+)'
    $Mu.PyPypi = & $ci 'pypi\.org|pypi\.python\.org|files\.pythonhosted\.org|download\.pytorch\.org'
    $Mu.NpmRegistry = & $ci '^(?<k>(?:@[^\s=:]+:)?registry)[ \t]*=[ \t]*(?<v>.*)$'
    $Mu.NpmStart = & $cs '^(?<k>node-options|script-shell)[ \t]*=[ \t]*(?<v>.*)$'
    $Mu.NpmShellBekannt = & $ci '^(?:sh|bash|zsh|dash|ksh|mksh|fish|ash|tcsh|csh|pwsh|powershell|cmd|nu|busybox)(?:\.exe)?$'
    $Mu.YarnZeileKlassik = & $cs '^(?<k>"(?:[^"\\]|\\.)*"|[^\s"#]+)[ \t]+(?<v>\S.*)$'
    $Mu.YarnZeileYml = & $cs '^(?<e>[ \t]*)(?<l>-[ \t]+)?(?<q>["'']?)(?<k>[A-Za-z@][A-Za-z0-9@/._-]*)\k<q>[ \t]*:(?:[ \t]+(?<v>.*))?$'
    $Mu.YarnRegistryKlassik = & $cs '^(?:@[^\s=:]+:)?registry$'
    $Mu.YarnListe = & $cs '^[ \t]*-[ \t]+(?<v>\S.*)$'
    $Mu.MavenFruehePhasen = & $menge @('validate', 'initialize')

    $Mu.GitHusky = & $ci '^\.husky(?:[\\/]_)?[\\/]?$'
    $Mu.GitSshHarmlos = & $ci '^(?!.*(?:proxycommand|localcommand))"?(?:[a-z]:[\\/][^"]*[\\/])?(?:ssh|plink|tortoiseplink)(?:\.exe)?"?(?:\s+-[ioFpl]\s*\S+|\s+-[A-Za-z])*\s*$'
    $Mu.GitEditorHarmlos = & $ci '^(?!.*[;|&$`<>])(?:"[^"]*[\\/]|[^\s"]*[\\/])?(?:code|code-insiders|codium|notepad\+\+|notepad|vim|vi|nvim|gvim|nano|emacs|emacsclient|subl|sublime_text|atom|gedit|kate|less|more|cat|delta|diff-so-fancy|bat|tig|micro|hx)(?:\.exe|\.cmd|\.bat)?"?(?:\s.*)?$'
    $Mu.GitLfs = & $ci '^git[- ]lfs\s+(?:smudge|clean|filter-process)\b'
    $Mu.GitGpg = & $ci '(?:^|[\\/"])(?:gpg|gpg2|gpgsm|ssh-keygen|gitsign|keybase)(?:\.exe)?"?\s*$'
    $Mu.GitAbschnitt = & $cs '^\[\s*([A-Za-z0-9.-]+)(?:\s+"((?:[^"\\]|\\.)*)")?\s*\]'
    $Mu.GitSchluessel = & $cs '^([A-Za-z][A-Za-z0-9-]*)\s*(?:=\s*(.*))?$'
    $Mu.GitHookBekannt = & $ci 'git[- ]lfs|husky|pre-commit\.com|\bpre_commit\b|lefthook|overcommit|simple-git-hooks|yorkie|git-secrets|talisman|gitleaks|change-id|ghooks'
    $Mu.GitFilterAttribut = & $ci '\bfilter=(?!lfs\b)[\w.-]+'
    $Mu.GitModulGefahr = & $ci '(?m)^\s*(?:url\s*=\s*(?:file://|ext::|-)|update\s*=\s*!)'
    $Mu.Hooks = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    foreach ($h in $script:ProjektGitHooks) { [void]$Mu.Hooks.Add($h) }
    $Mu.GitBool = [System.Collections.Generic.HashSet[string]]::new($vergleich)
    foreach ($b in @('true', 'false', 'yes', 'no', 'on', 'off', '1', '0')) { [void]$Mu.GitBool.Add($b) }

    $Mu.CMakeVorfilter = & $ci 'execute_process|exec_program|add_custom_command|add_custom_target|file\s*\(\s*DOWNLOAD'
    $Mu.CMakeAufruf = & $ci '\b(execute_process|exec_program|add_custom_command|add_custom_target|file)\s*\('
    $Mu.CMakeDownload = & $ci '^file\s*\(\s*DOWNLOAD\b'
    $Mu.RustBefehl = & $cs 'Command::new\s*\('
    $Mu.GradleBefehl = & $cs '\bexec\s*\{|\bcommandLine\b|\.execute\s*\(\s*\)|\bProcessBuilder\b|Runtime\.getRuntime\(\)\.exec'
    $Mu.UnityAutostart = & $cs '\[[^\]\r\n]{0,80}?\b(?:InitializeOnLoad|InitializeOnLoadMethod|DidReloadScripts)\b'

    $Mu.DoppelEndung = & $ci '\.(?:txt|pdf|png|jpe?g|gif|bmp|docx?|xlsx?|pptx?|mp[34]|wav|zip|rar|7z|html?)\s*\.(?:exe|scr|com|pif|bat|cmd)$'
    $Mu.DoppelEndungLnk = & $ci '\.(?:txt|pdf|png|jpe?g|gif|bmp|docx?|xlsx?|pptx?|mp[34]|wav|zip|rar|7z|html?)\s*\.lnk$'
    $Mu.UrlGefahr = & $ci '(?m)^\s*(?:URL\s*=\s*(?:file:|\\\\)|IconFile\s*=\s*(?:\\\\|https?:|file:))'
    $Mu.ShellProgramme = & $menge $script:ProjektShellProgramme

    $Mu.Forschung = & $ci '(?:^|\\)(?:[^\\]*[-_. ])?(?:malware|yara|sigma|av-test)s?(?:[-_. ][^\\]*)?(?:\\|$)|(?:^|\\)(?:[^\\]*[-_. ])?detection[-_. ]?rules?(?:[-_. ][^\\]*)?(?:\\|$)|(?:^|\\)detections?(?:\\|$)'
    $Mu.ArtZuPhase = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($p in $script:ProjektPhasen) { foreach ($a in $p.Arten) { $Mu.ArtZuPhase[[string]$a] = [string]$p.Name } }

    $unsichtbarKlasse = '\p{Cc}\p{Cf}\u00AD\u034F\u115F\u1160\u180E\u2028\u2029\u2800\u3164\uFE00-\uFE0F\uFFA0'
    $Mu.NameUnsichtbar = & $cs ('[' + $unsichtbarKlasse + ']|\uDB40[\uDC00-\uDDEF]|\uD834[\uDD73-\uDD7A]|[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]')
    $Mu.NameVorfilter = & $cs ('[' + $unsichtbarKlasse + '\uD800-\uDFFF]|[. \u0085\u00A0]/')
    $Mu.NameEnde = & $cs '[. \u0085\u00A0]\z'
    $Mu.NameBidi = & $cs '[\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]'
    $Mu.ScheinbarLeer = & $cs ('\A(?:[\s' + $unsichtbarKlasse + ']|\uDB40[\uDC00-\uDDEF]|\uD834[\uDD73-\uDD7A])+\z')
    $segmente = [System.Collections.Generic.List[string]]::new()
    foreach ($s in ($script:ProjektBuildOrdner + $script:ProjektVenvOrdner + @('site-packages', 'node_modules', 'packages', '.git'))) { $segmente.Add([System.Text.RegularExpressions.Regex]::Escape([string]$s)) }
    $Mu.MassenSegment = & $ci ('(?:^|[\\/])(?:' + ($segmente -join '|') + ')(?:[\\/]|\z)')

    $Mu.BefehlToken = & $cs '(?<op>&&|\|\||[&|;\r\n])|(?:"[^"\r\n]*"?|''[^''\r\n]*''|[^\s"&|;])+'
    $Mu.BefehlProgramme = & $tabelle @{
        'node' = 'node'; 'nodejs' = 'node'; 'ts-node' = 'node'
        'python' = 'python'; 'python2' = 'python'; 'python3' = 'python'; 'pythonw' = 'python'; 'py' = 'python'
        'powershell' = 'ps'; 'pwsh' = 'ps'; 'cmd' = 'cmd'; 'call' = 'call'; 'wscript' = 'wsh'; 'cscript' = 'wsh'
        'bash' = 'sh'; 'sh' = 'sh'; 'zsh' = 'sh'; 'dash' = 'sh'; 'source' = 'sh'; '.' = 'sh'
        'rundll32' = 'dll'; 'regsvr32' = 'dll'
    }
    $Mu.BefehlSkriptEndungen = & $tabelle @{
        '.js' = '.js'; '.mjs' = '.js'; '.cjs' = '.js'; '.ps1' = '.ps1'; '.bat' = '.bat'; '.cmd' = '.bat'; '.vbs' = '.vbs'
        '.vbe' = '.vbs'; '.wsf' = '.vbs'; '.py' = '.py'; '.sh' = '.sh'; '.exe' = '.exe'; '.com' = '.exe'; '.scr' = '.exe'
    }
    $Mu.NodeInline = & $menge @('-e', '--eval', '-p', '--print', '-')
    $Mu.NodeModulOption = & $menge @('-r', '--require', '--import', '--loader', '--experimental-loader')
    $Mu.PsWertOptionen = [string[]]@('executionpolicy', 'windowstyle', 'inputformat', 'outputformat', 'configurationname', 'psconsolefile', 'version', 'workingdirectory', 'settingsfile', 'custompipename')
    $Mu.PsWertKurz = & $menge @('ep', 'ex', 'w', 'if', 'of', 'o', 'v', 'wd', 'i')
    $Mu.BefehlVorfilter = & $ci '\b(?:node|nodejs|ts-node|python[23w]?|py|powershell|pwsh|cmd|call|[cw]script|bash|sh|zsh|source|rundll32|regsvr32)\b|\.(?:js|mjs|cjs|ps1|bat|cmd|vbs|vbe|wsf|py|sh|exe|com|scr)\b|(?:^|[;&|]\s*)\.\s'
    $Mu.BefehlKommentar = & $ci '^\s*(?:@?rem(?:\s|$)|::|#)'
    $Mu.VerweisMakros = [string[]]@('$(MSBuildThisFileDirectory)', '$(MSBuildProjectDirectory)', '$(ProjectDir)', '%~dp0', '${PSScriptRoot}', '$PSScriptRoot')
    $Mu.VerweisSonderzeichen = [char[]]@([char]'$', [char]'%', [char]'*', [char]'?', [char]'<', [char]'>', [char]'|', [char]'"', [char]'''', [char]'`', [char]'{', [char]'}', [char]13, [char]10, [char]9)
    $Mu.PsLaden = & $ci '(?m)(?:^|[\s;{(|&])[.&][ \t]+(?<p>"[^"\r\n]+"|''[^''\r\n]+''|[^\s;|&(){}"'']+)|\b(?:Import-Module|ipmo)[ \t]+(?:-Name[ \t]+)?(?<p>"[^"\r\n]+"|''[^''\r\n]+''|[^\s;|&(){}"'']+)'
    $Mu.JsLaden = & $cs '\b(?:require|import)\s*\(\s*(?<q>["''`])(?<p>\.\.?[\\/][^"''`\r\n]{0,400})\k<q>\s*[,)]|\b(?:import|export)\s+(?:[\w$*{}\s,]{0,400}?\s+from\s+)?(?<q>["''])(?<p>\.\.?[\\/][^"''\r\n]{0,400})\k<q>'
    $Mu.HtmlEndungen = & $menge @('.html', '.htm', '.xhtml', '.hta')
    $Mu.VerweisGruppen = [System.Collections.Generic.HashSet[string]]::new([string[]]@('JavaScript', 'PowerShell', 'Python', 'Batch'), [System.StringComparer]::Ordinal)
    $Mu.HtmlSkript = & $ci '<script\b[^>]{0,400}?\bsrc\s*=\s*(?:"(?<p>[^"\r\n>]{1,400})"|''(?<p>[^''\r\n>]{1,400})''|(?<p>[^\s"''>]{1,400}))'
    $Mu.JsDatenEndungen = & $menge @('.json')
    $Mu.JsAssetEndungen = & $menge @('.png', '.jpg', '.jpeg', '.gif', '.bmp', '.ico', '.webp', '.avif', '.woff', '.woff2', '.ttf',
        '.otf', '.eot', '.mp3', '.mp4', '.wav', '.ogg', '.webm', '.wasm')
    $Mu.MsBuildImport = & $cs '<Import\b[^>]{0,800}?\bProject\s*=\s*(?:"(?<p>[^"]{1,600})"|''(?<p>[^'']{1,600})'')'
    $Mu.MsBuildTask = & $cs '<UsingTask\b[^>]{0,800}?\bAssemblyFile\s*=\s*(?:"(?<p>[^"]{1,600})"|''(?<p>[^'']{1,600})'')'
    $Mu.MsBuildBefehl = & $cs '<Exec\b[^>]{0,400}?\bCommand\s*=\s*(?:"(?<c>[^"]{1,8000})"|''(?<c>[^'']{1,8000})'')|<(?<e>PreBuildEvent|PostBuildEvent|PreLinkEvent|Command)>(?<c>[^<]{1,8000})</\k<e>>'
    $Mu.PyLaden = & $cs '\bexec(?:file)?\s*\(\s*(?:compile\s*\(\s*)?(?:open\s*\(\s*)?(?<q>["''])(?<p>[^"''\r\n]{1,400})\k<q>|\brunpy\.run_path\s*\(\s*(?<q>["''])(?<p>[^"''\r\n]{1,400})\k<q>|\b(?:SourceFileLoader|spec_from_file_location)\s*\(\s*(?<n>["''])[^"''\r\n]{0,200}\k<n>\s*,\s*(?<q>["''])(?<p>[^"''\r\n]{1,400})\k<q>'
    $Mu.GypBefehl = & $cs '<!@?\((?<c>[^\r\n]{1,2000}?)\)(?=["''])'
    $Mu.GypAktion = & $cs '["'']action["'']\s*:\s*\[(?<c>[^\]]{0,4000})\]'
    $Mu.GypText = & $cs '"(?<t>(?:[^"\\\r\n]|\\.){0,1000})"|''(?<t>(?:[^''\\\r\n]|\\.){0,1000})'''

    $script:ProjektMuster = $Mu
    return $Mu
}

function Get-ProjektZustand {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $schnell = $false; $budget = 0; $maxText = [long]2MB; $ohneProgramme = $false
    try { $schnell = [bool]$Kontext.Schnell } catch { $schnell = $false }
    try { $ohneProgramme = ([string]::Equals([string]$Kontext.Modus, 'KomplettScan', [System.StringComparison]::OrdinalIgnoreCase)) } catch { $ohneProgramme = $false }
    try { $budget = [int]$Kontext.ProjektZeitlimitSek } catch { $budget = 0 }
    try { if ([long]$Kontext.MaxTextDateiBytes -gt 0) { $maxText = [long]$Kontext.MaxTextDateiBytes } } catch { $maxText = [long]2MB }
    $oic = [System.StringComparer]::OrdinalIgnoreCase
    $phasen = [System.Collections.Generic.Dictionary[string,object]]::new($oic)
    foreach ($p in $script:ProjektPhasen) { $phasen[$p.Name] = [System.Collections.Generic.List[object]]::new() }
    return @{
        Kontext = $Kontext; Schnell = $schnell; Budget = $budget; MaxText = $maxText; OhneProgramme = $ohneProgramme
        Komplett = $ohneProgramme
        Uhr = [System.Diagnostics.Stopwatch]::StartNew(); LetzterFortschritt = [long](-1000)
        Wurzeln = ([System.Collections.Generic.List[object]]::new()); Phasen = $phasen
        Gesamt = 0; Geprueft = 0; ZuGross = 0; Unlesbar = 0; Fehler = 0; NurOnline = 0; NurOnlineOrdner = 0; Links = 0
        Ordner = 0; MassenOrdner = 0
        Besucht = ([System.Collections.Generic.HashSet[string]]::new($oic))
        Referenzen = ([System.Collections.Generic.HashSet[string]]::new($oic))
        Namen = ([System.Collections.Generic.List[object]]::new())
        Eingeplant = ([System.Collections.Generic.Dictionary[string,object]]::new($oic))
        Geladen = ([System.Collections.Generic.List[object]]::new())
        GeladenSchluessel = ([System.Collections.Generic.HashSet[string]]::new($oic))
        GeladenPfade = ([System.Collections.Generic.HashSet[string]]::new($oic))
        Forschung = ([System.Collections.Generic.Dictionary[string,bool]]::new($oic))
        ProgrammZahl = ([System.Collections.Generic.Dictionary[string,int]]::new($oic))
        ProgrammRest = ([System.Collections.Generic.Dictionary[string,int]]::new($oic))
        TreiberOrdner = ([System.Collections.Generic.HashSet[string]]::new($oic))
        Funde = ([System.Collections.Generic.List[object]]::new()); FundeGesamt = 0
        EigeneOrte = ([System.Collections.Generic.HashSet[string]]::new($oic))
        Ende = $false; ZeitAbbruch = $false; LimitErreicht = $false
        UhrLesen = ([System.Diagnostics.Stopwatch]::new()); UhrMelden = ([System.Diagnostics.Stopwatch]::new())
        BytesGelesen = [long]0; ZeitAufzaehlung = 0.0
        PhasenZeit = ([System.Collections.Generic.Dictionary[string,double]]::new($oic))
        Vorlesen = $null; Vorleser = 0; VorlesenDateien = 0; VorlesenFehler = 0; VorlesenOffen = 0
    }
}

function Write-ProjektElementFehler {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][string]$Pruefung, [AllowNull()][string]$Pfad, [AllowNull()][object]$Fehler)
    $Z.Fehler++
    $text = $null
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) {
        $text = [string]$Fehler.Exception.Message
        try {
            $ii = $Fehler.InvocationInfo
            if ($null -ne $ii -and $ii.ScriptLineNumber -gt 0) { $text = $text + ' (' + [System.IO.Path]::GetFileName([string]$ii.ScriptName) + ', Zeile ' + $ii.ScriptLineNumber + ')' }
        } catch { $text = [string]$Fehler.Exception.Message }
    } elseif ($Fehler -is [System.Exception]) { $text = [string]$Fehler.Message }
    else { $text = [string]$Fehler }
    if (-not [string]::IsNullOrEmpty($Pfad)) { $text = $Pfad + ': ' + $text }
    Write-WaechterElementFehler -Kontext $Z.Kontext -Pruefung $Pruefung -Fehler $text
}

function Get-ProjektRelativPfad {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    if ($Pfad.IndexOf([char]':') -ge 0) { return $null }
    $basis = $null
    try { $basis = [string]$ExecutionContext.SessionState.Path.CurrentFileSystemLocation.ProviderPath }
    catch { return $null }
    if ([string]::IsNullOrEmpty($basis) -or -not [System.IO.Path]::IsPathRooted($basis)) { return $null }
    $o = [System.StringComparison]::Ordinal
    try {
        if ($Pfad.StartsWith('\\', $o) -or $Pfad.StartsWith('//', $o) -or $Pfad.StartsWith('\/', $o) -or $Pfad.StartsWith('/\', $o)) { return $null }
        if ($Pfad.StartsWith('\', $o) -or $Pfad.StartsWith('/', $o)) {
            return ([System.IO.Path]::GetPathRoot($basis).TrimEnd('\') + '\' + $Pfad.TrimStart([char[]]@([char]'\', [char]'/')))
        }
        return [System.IO.Path]::Combine($basis, $Pfad)
    } catch { return $null }
}

function Get-ProjektWurzelPfad {
    param([Parameter(Mandatory = $true)][string]$Pfad, [bool]$Standard)
    if (Test-WaechterNetzwerkPfad $Pfad) {
        Write-WaechterStatus -Typ Warnung ($script:WaechterNetzwerkPfadGrund + ' - Projektordner wird nicht gescannt: ' + $Pfad)
        return $null
    }
    $n = ConvertTo-WaechterNormPfad $Pfad -OhneUmgebung
    if ([string]::IsNullOrEmpty($n)) { return $null }
    if ($n.Length -eq 2 -and $n[1] -eq [char]':') { $n = $n + '\' }
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($n)) {
        $abs = Get-ProjektRelativPfad -Pfad $n
        if ([string]::IsNullOrEmpty($abs)) {
            Write-WaechterStatus -Typ Warnung ('Projektordner ist kein gueltiger Ordnerpfad und wird nicht gescannt: ' + $Pfad)
            return $null
        }
        if (Test-WaechterNetzwerkPfad $abs) {
            Write-WaechterStatus -Typ Warnung ($script:WaechterNetzwerkPfadGrund + ' - Projektordner wird nicht gescannt: ' + $abs)
            return $null
        }
        $n = ConvertTo-WaechterNormPfad $abs -OhneUmgebung
        if ([string]::IsNullOrEmpty($n)) { return $null }
    }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $n
    $sperre = Get-WaechterSperrGrund $pr
    if ($null -ne $sperre) {
        Write-WaechterStatus -Typ Warnung ($sperre + ' - Projektordner wird nicht gescannt: ' + $n)
        return $null
    }
    $ziel = [string]$pr.Normiert
    if ([string]::IsNullOrEmpty($ziel)) { $ziel = $n }
    if (-not $pr.Existiert) {
        $text = 'Projektordner nicht gefunden: ' + $ziel
        if ($Standard) { Write-WaechterStatus -Typ Detail $text } else { Write-WaechterStatus -Typ Warnung $text }
        return $null
    }
    if (-not [System.IO.Directory]::Exists($ziel)) {
        Write-WaechterStatus -Typ Warnung ('Projektordner ist kein Ordner und wird nicht gescannt: ' + $ziel)
        return $null
    }
    if (Test-WaechterAusgeschlossen -Pfad $ziel) {
        Write-WaechterStatus -Typ Info ('Projektordner ist vom Scan ausgeschlossen: ' + $ziel)
        return $null
    }
    return $ziel
}

function Test-ProjektLinkDazwischen {
    param([Parameter(Mandatory = $true)][string]$Oben, [Parameter(Mandatory = $true)][string]$Unten)
    $teil = $Unten.TrimEnd([char]'\')
    $grenze = $Oben.TrimEnd([char]'\').Length
    while ($teil.Length -gt $grenze) {
        $a = $null
        try { $a = Get-WaechterPfadAttribute -Pfad $teil } catch { return $true }
        if ($null -eq $a -or ([int]$a -band 0x400) -ne 0) { return $true }
        $i = $teil.LastIndexOf([char]'\')
        if ($i -lt 0) { break }
        $teil = $teil.Substring(0, $i)
    }
    return $false
}

function Get-ProjektWurzeln {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $standard = $false
    $pfade = [System.Collections.Generic.List[string]]::new()
    $roh = $null; $explizit = $false; $modus = ''
    try { $roh = $Kontext.ProjektPfade } catch { $roh = $null }
    try { $explizit = [bool]$Kontext.ProjektPfadeExplizit } catch { $explizit = $false }
    try { $modus = [string]$Kontext.Modus } catch { $modus = '' }
    if ($null -ne $roh) { foreach ($x in $roh) { if (-not [string]::IsNullOrWhiteSpace([string]$x)) { $pfade.Add([string]$x) } } }
    if ($pfade.Count -eq 0 -and ($explizit -or [string]::Equals($modus, 'KomplettScan', [System.StringComparison]::Ordinal))) {
        return ,([System.Collections.Generic.List[string]]::new())
    }
    if ($pfade.Count -eq 0) {
        $standard = $true
        foreach ($x in (Get-WaechterStandardProjektPfade)) { if (-not [string]::IsNullOrWhiteSpace([string]$x)) { $pfade.Add([string]$x) } }
    }
    $kand = [System.Collections.Generic.List[string]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($w in $pfade) {
        $ziel = Get-ProjektWurzelPfad -Pfad $w -Standard $standard
        if ($null -ne $ziel -and $gesehen.Add($ziel)) { $kand.Add($ziel) }
    }
    $liste = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $kand.Count; $i++) {
        $innen = $false
        for ($j = 0; $j -lt $kand.Count; $j++) {
            if ($i -eq $j) { continue }
            $oben = $kand[$j].TrimEnd([char]'\')
            if ($kand[$i].StartsWith($oben + '\', [System.StringComparison]::OrdinalIgnoreCase) -and -not (Test-ProjektLinkDazwischen -Oben $oben -Unten $kand[$i])) { $innen = $true; break }
        }
        if (-not $innen) { $liste.Add($kand[$i]) }
    }
    return ,$liste
}

function Get-ProjektLinkAnzeige {
    param([AllowNull()][string]$Ziel)
    if ([string]::IsNullOrEmpty($Ziel)) { return $Ziel }
    if ($Ziel.StartsWith('UNC\', [System.StringComparison]::OrdinalIgnoreCase)) { return ('\\' + $Ziel.Substring(4)) }
    return $Ziel
}

function Add-ProjektNetzLink {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][string]$Pfad, [bool]$IstOrdner,
          [AllowNull()][psobject]$Pruefung, [AllowNull()][string]$Typ)
    $K = $Z.Kontext
    $schwere = 'Mittel'
    if (Test-WaechterGemeldet -Kontext $K -Art Datei -Schluessel $Pfad -Schwere $schwere) { return }
    if ($Z.FundeGesamt -ge $script:ProjektMaxFundeGesamt) { $Z.LimitErreicht = $true; return }
    $ziel = $null
    if ($null -ne $Pruefung) {
        $ziel = [string]$Pruefung.NetzZiel
        if ([string]::IsNullOrEmpty($ziel)) { $ziel = [string]$Pruefung.Ziel }
    }
    $ziel = Get-ProjektLinkAnzeige $ziel
    $name = $Pfad.Substring($Pfad.LastIndexOf([char]'\') + 1)
    $art = 'eine Datei'; if ($IstOrdner) { $art = 'einen Ordner' }
    $beschr = 'Im Projektordner liegt ein Link "' + (ConvertTo-WaechterAnzeigeText $name) + '" auf ' + $art + ' auf einem anderen Rechner im Netzwerk (' + (ConvertTo-WaechterAnzeigeText $ziel) + '). Der Scan hat ihn nicht geoeffnet. Wer das Projekt oeffnet oder baut, greift ueber diesen Link auf den fremden Rechner zu; Windows meldet sich dabei unter Umstaenden automatisch mit deinem Konto an.'
    $f = New-WaechterFund -Modul 'Projekte' -Kategorie 'Netzwerk-Link' -Schwere $schwere -Titel 'Link zeigt ins Netzwerk' -Beschreibung $beschr -Ort $Pfad -Name $name -Wert $ziel `
        -Empfehlung 'Pruefen, ob du diesen Link selbst angelegt hast. Wenn nicht: das Projekt nicht oeffnen oder bauen und nur den Link im Explorer loeschen (nicht das Ziel).' `
        -Indikatoren @('netzwerk-link') -Daten @{ Quelle = 'Projektscan'; LinkTyp = $Typ; Ziel = $ziel; IstOrdner = [bool]$IstOrdner }
    $Z.Funde.Add($f)
    $Z.FundeGesamt++
    [void](Register-WaechterGemeldet -Kontext $K -Art Datei -Schluessel $Pfad -Schwere $schwere)
    [void]$Z.EigeneOrte.Add($Pfad)
}

function Test-ProjektLinkEintrag {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][System.IO.FileSystemInfo]$Eintrag, [bool]$IstOrdner)
    $p = $Eintrag.FullName
    $ld = Get-WaechterLinkDaten -Pfad $p
    if (-not $ld.IstLink) { return $false }
    $Z.Links++
    $zp = Get-WaechterLinkZielPruefung -LinkPfad $p -Ziel $ld.Ziel -Typ $ld.Typ -Fehler $ld.Fehler
    if ($zp.IstNetzwerk) { Add-ProjektNetzLink -Z $Z -Pfad $p -IstOrdner $IstOrdner -Pruefung $zp -Typ ([string]$ld.Typ) }
    elseif (-not $zp.Ok) { Write-ProjektElementFehler -Z $Z -Pruefung 'Link nicht pruefbar' -Pfad $p -Fehler ([string]$zp.Grund) }
    return $true
}

function Get-ProjektKindModus {
    param([int]$Modus, [Parameter(Mandatory = $true)][string]$Name, [int]$Merkmale, [Parameter(Mandatory = $true)][hashtable]$Mu)
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    if ($Modus -eq 0 -or $Modus -eq 7 -or $Modus -eq 8 -or $Modus -eq 19) {
        if ([string]::Equals($Name, '.git', $oic)) { return 13 }
        if ([string]::Equals($Name, 'node_modules', $oic)) { return 2 }
        if ([string]::Equals($Name, 'packages', $oic)) { return 7 }
        if ($Mu.BuildOrdner.Contains($Name)) { return 1 }
        if (($Merkmale -band 6) -eq 6 -and [string]::Equals($Name, 'Library', $oic)) { return 1 }
        if (($Merkmale -band 1) -ne 0 -or $Mu.VenvOrdner.Contains($Name)) { return 17 }
        if ($Modus -eq 7) { return 8 }
        if ($Modus -eq 8) { return 19 }
        return 0
    }
    if ($Modus -eq 1) { if ([string]::Equals($Name, 'node_modules', $oic)) { return 2 }; return 1 }
    if ($Modus -eq 2) {
        if ($Name.StartsWith('@', [System.StringComparison]::Ordinal)) { return 3 }
        if ([string]::Equals($Name, '.pnpm', $oic)) { return 4 }
        if ([string]::Equals($Name, '.bin', $oic)) { return 1 }
        if ($Name.StartsWith('.', [System.StringComparison]::Ordinal)) { return 12 }
        return 6
    }
    if ($Modus -eq 3) { return 6 }
    if ($Modus -eq 4 -or $Modus -eq 5 -or $Modus -eq 6) {
        if ([string]::Equals($Name, 'node_modules', $oic)) { return 2 }
        if ($Modus -eq 4) { return 5 }
        return 12
    }
    if ($Modus -eq 9) {
        if ([string]::Equals($Name, 'build', $oic) -or [string]::Equals($Name, 'buildTransitive', $oic)) { return 10 }
        if ([string]::Equals($Name, 'tools', $oic)) { return 11 }
        return 12
    }
    if ($Modus -eq 10) { return 10 }
    if ($Modus -eq 11 -or $Modus -eq 12) { return 12 }
    if ($Modus -eq 13 -or $Modus -eq 14) {
        if ([string]::Equals($Name, 'hooks', $oic)) { return 15 }
        if ([string]::Equals($Name, 'modules', $oic)) { return 14 }
        if ([string]::Equals($Name, 'info', $oic)) { return 16 }
        if ($Mu.GitDaten.Contains($Name)) { return -1 }
        if ($Modus -eq 14) { return 14 }
        return -1
    }
    if ($Modus -eq 17) { if ([string]::Equals($Name, 'node_modules', $oic)) { return 2 }; return 17 }
    return -1
}

function Find-ProjektDateiListe {
    param([Parameter(Mandatory = $true)][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $ord = [System.StringComparison]::Ordinal
    $wurzeln = Get-ProjektWurzeln -Kontext $Z.Kontext
    if ($wurzeln.Count -eq 0) { Write-WaechterStatus -Typ Info 'Keine Projektordner zum Pruefen gefunden.'; return }
    $eigene = $script:WaechterEigeneDateienSet
    $ohneProg = [bool]$Z.OhneProgramme
    $schnell = [bool]$Z.Schnell
    $maxText = [long]$Z.MaxText
    $maxAuto = [long][Math]::Max($maxText, [long]$script:ProjektMaxAutostartBytes)
    $nurOnlineMerk = [System.Collections.Generic.Dictionary[int,bool]]::new()
    $stapel = [System.Collections.Generic.Stack[object]]::new()
    for ($i = 0; $i -lt $wurzeln.Count; $i++) {
        $w = $wurzeln[$i]
        $r = @{ Pfad = $w; Gesamt = 0; Geprueft = 0; Abgebrochen = $false; Grund = $null; Geladen = 0; GeladenVoll = $false }
        $Z.Wurzeln.Add($r)
        $grenze = 0.0
        if ($Z.Budget -gt 0) {
            $rest = $Z.Budget - $Z.Uhr.Elapsed.TotalSeconds
            if ($rest -le 1) { $r.Abgebrochen = $true; $r.Grund = 'Zeitlimit'; continue }
            $grenze = $Z.Uhr.Elapsed.TotalSeconds + [Math]::Max(2.0, ($rest * 0.5) / ($wurzeln.Count - $i))
        }
        $stapel.Clear()
        try { $stapel.Push(@([System.IO.DirectoryInfo]::new($w), 0, 0)) }
        catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Ordner lesen' -Pfad $w -Fehler $_; continue }
        while ($stapel.Count -gt 0) {
            $eintrag = $stapel.Pop()
            $dir = $eintrag[0]; $modus = [int]$eintrag[1]; $tiefe = [int]$eintrag[2]
            if ($grenze -gt 0 -and $Z.Uhr.Elapsed.TotalSeconds -ge $grenze) { $r.Abgebrochen = $true; $r.Grund = 'Zeitlimit'; break }
            if ($r.Gesamt -ge $script:ProjektMaxDateien) { $r.Abgebrochen = $true; $r.Grund = 'MaxDateien'; break }
            $dp = $dir.FullName
            try {
                if (-not $Z.Besucht.Add($dp)) { continue }
                $Z.Ordner++
                $ms = $Z.Uhr.ElapsedMilliseconds
                if (($ms - $Z.LetzterFortschritt) -ge 250) {
                    $Z.LetzterFortschritt = $ms
                    Write-WaechterStatus -Typ Fortschritt -Text ('Projektdateien suchen: ' + $dp) -Prozent 2
                }
                $infos = $null
                try { $infos = $dir.GetFileSystemInfos() }
                catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Ordner lesen' -Pfad $dp -Fehler $_; continue }
                if ($infos.Length -eq 0) { continue }
                if ($modus -eq 8 -or $modus -eq 19) {
                    foreach ($x in $infos) {
                        if (([int]$x.Attributes -band 0x10) -eq 0 -and ($x.Name.EndsWith('.nupkg', $oic) -or $x.Name.EndsWith('.nuspec', $oic))) { $modus = 9; $Z.MassenOrdner++; break }
                    }
                }
                $normal = ($modus -eq 0 -or $modus -eq 7 -or $modus -eq 8 -or $modus -eq 19)
                $husky = ($normal -and ([string]::Equals($dir.Name, '.husky', $oic) -or ([string]::Equals($dir.Name, '_', $oic) -and $null -ne $dir.Parent -and [string]::Equals($dir.Parent.Name, '.husky', $oic))))
                $startOrdner = ($normal -and ([string]::Equals($dir.Name, 'Properties', $oic) -or [string]::Equals($dir.Name, 'My Project', $oic)))
                $sb = [System.Text.StringBuilder]::new()
                foreach ($x in $infos) { [void]$sb.Append($x.Name).Append([char]'/') }
                $namenAuffaellig = $Mu.NameVorfilter.IsMatch($sb.ToString())
                $kinder = $null
                $merkmale = 0
                foreach ($x in $infos) {
                    $nm = $x.Name
                    $auffaellig = $false; $mehrdeutig = $false
                    if ($namenAuffaellig) {
                        $mehrdeutig = $Mu.NameEnde.IsMatch($nm)
                        $auffaellig = ($mehrdeutig -or $Mu.NameUnsichtbar.IsMatch($nm))
                    }
                    $a = [int]$x.Attributes
                    $istOrdner = (($a -band 0x10) -ne 0)
                    $nurOnline = $false
                    if (-not $nurOnlineMerk.TryGetValue($a, [ref]$nurOnline)) { $nurOnline = [bool](Test-WaechterNurOnline $a); $nurOnlineMerk[$a] = $nurOnline }
                    if ($auffaellig) {
                        $Z.Namen.Add(@{ Info = $x; Pfad = $x.FullName; Name = $nm; IstOrdner = $istOrdner; Mehrdeutig = $mehrdeutig
                            NurOnline = $nurOnline; Link = (($a -band 0x400) -ne 0); W = $w; R = $r })
                        if ($mehrdeutig) { continue }
                    }
                    if ($istOrdner) {
                        if ($normal) {
                            if ([string]::Equals($nm, 'Assets', $oic)) { $merkmale = $merkmale -bor 2 }
                            elseif ([string]::Equals($nm, 'ProjectSettings', $oic)) { $merkmale = $merkmale -bor 4 }
                        }
                        if ($tiefe -ge $script:ProjektMaxTiefe) { continue }
                        if ($nurOnline) { $Z.NurOnlineOrdner++; continue }
                        if (($a -band 0x400) -ne 0 -and (Test-ProjektLinkEintrag -Z $Z -Eintrag $x -IstOrdner $true)) { continue }
                        if ($null -eq $kinder) { $kinder = [System.Collections.Generic.List[object]]::new() }
                        $kinder.Add($x)
                        continue
                    }
                    $art = $null
                    $ext = $x.Extension
                    if ($normal) {
                        if ([string]::Equals($nm, 'pyvenv.cfg', $oic)) { $merkmale = $merkmale -bor 1 }
                        if ($husky -and ($ext.Length -eq 0 -or [string]::Equals($ext, '.sh', $oic))) { $art = 'HuskyHook' }
                        elseif ($Mu.SonderNamen.TryGetValue($nm, [ref]$art)) {
                            if ([string]::Equals($art, 'VsCodeKandidat', $ord)) {
                                if ([string]::Equals($dir.Name, '.vscode', $oic)) { $art = 'VsCode' } else { $art = 'Quelltext' }
                            } elseif ([string]::Equals($art, 'GitKandidat', $ord)) { $art = $null }
                            elseif ([string]::Equals($art, 'VsStart', $ord) -and -not $startOrdner) { $art = 'Quelltext' }
                        } elseif ($ext.Length -gt 0) { [void]$Mu.Endungen.TryGetValue($ext, [ref]$art) }
                        if ($null -ne $art) {
                            if ([string]::Equals($art, 'MsBuild', $ord)) {
                                if ([string]::Equals($ext, '.user', $oic) -and -not $nm.EndsWith('proj.user', $oic)) { $art = $null }
                            } elseif ([string]::Equals($art, 'Getarnt', $ord)) {
                                if ([string]::Equals($ext, '.txt', $oic) -and $nm.StartsWith('requirements', $oic)) { $art = 'Requirements' }
                                elseif ($ohneProg) { $art = $null }
                            } elseif ([string]::Equals($art, 'Programm', $ord)) {
                                if ($ohneProg) { $art = $null }
                            } elseif ([string]::Equals($art, 'Skript', $ord)) {
                                if ($nm.EndsWith('.min.js', $oic) -or $nm.EndsWith('.min.mjs', $oic) -or $nm.EndsWith('.min.cjs', $oic)) { $art = 'NurUnsichtbar' }
                            } elseif ([string]::Equals($art, 'Quelltext', $ord)) {
                                if ($nm.EndsWith('.designer.cs', $oic)) { $art = 'NurUnsichtbar' }
                            }
                        }
                    } else {
                        $ea = $null
                        if ($ext.Length -gt 0) { [void]$Mu.Endungen.TryGetValue($ext, [ref]$ea) }
                        if ($modus -eq 1) {
                            if ($null -ne $ea -and $Mu.BuildArten.Contains($ea) -and (-not $schnell -or [string]::Equals($ea, 'MsBuild', $ord))) {
                                $art = $ea
                                if ([string]::Equals($ea, 'Skript', $ord) -and ($nm.EndsWith('.min.js', $oic) -or $nm.EndsWith('.min.mjs', $oic) -or $nm.EndsWith('.min.cjs', $oic))) { $art = 'NurUnsichtbar' }
                                elseif ([string]::Equals($ea, 'MsBuild', $ord) -and [string]::Equals($ext, '.user', $oic) -and -not $nm.EndsWith('proj.user', $oic)) { $art = $null }
                            }
                        } elseif ($modus -eq 6) {
                            if ([string]::Equals($nm, 'package.json', $oic)) { $art = 'NodeModulPaket' }
                            elseif ([string]::Equals($nm, 'binding.gyp', $oic)) { $art = 'BindingGyp' }
                        } elseif ($modus -eq 10) {
                            if ([string]::Equals($ext, '.props', $oic) -or [string]::Equals($ext, '.targets', $oic)) { $art = 'MsBuild' }
                        } elseif ($modus -eq 11) {
                            if ($Mu.NuGetWerkzeuge.Contains($nm)) { $art = 'Skript' }
                        } elseif ($modus -eq 17) {
                            if ([string]::Equals($ext, '.pth', $oic)) {
                                if ($Mu.VenvOrdner.Contains($dir.Name) -or [string]::Equals($dir.Name, 'dist-packages', $oic)) { $art = 'PythonPth' }
                            }
                            elseif ([string]::Equals($nm, 'sitecustomize.py', $oic) -or [string]::Equals($nm, 'usercustomize.py', $oic)) { $art = 'PythonAuto' }
                            elseif ($null -ne $ea -and [string]::Equals($ea, 'Skript', $ord)) { $art = 'Skript' }
                        } elseif ($modus -eq 13 -or $modus -eq 14) {
                            if ([string]::Equals($nm, 'config', $oic)) { $art = 'GitKonfig' }
                        } elseif ($modus -eq 15) {
                            if ($Mu.Hooks.Contains($nm)) { $art = 'GitHook' }
                        } elseif ($modus -eq 16) {
                            if ([string]::Equals($nm, 'attributes', $oic)) { $art = 'GitAttribute' }
                        }
                        if ($null -eq $art -and $null -ne $ea -and -not $ohneProg -and -not $schnell -and $modus -lt 13) {
                            if ([string]::Equals($ea, 'Getarnt', $ord)) { $art = 'Getarnt' }
                            elseif ([string]::Equals($ea, 'Programm', $ord) -and ($Mu.MassenProgramme.Contains($ext) -or $Mu.DoppelEndung.IsMatch($nm))) { $art = 'Programm' }
                        }
                    }
                    if ($null -eq $art) { continue }
                    if ($nurOnline) { $Z.NurOnline++; continue }
                    if (($a -band 0x400) -ne 0 -and (Test-ProjektLinkEintrag -Z $Z -Eintrag $x -IstOrdner $false)) { continue }
                    if ($null -ne $eigene -and $eigene.Contains($x.FullName)) { continue }
                    $laenge = $x.Length
                    $max = $maxText
                    if ([string]::Equals($art, 'Getarnt', $ord) -or [string]::Equals($art, 'Programm', $ord)) { if ($laenge -lt 97) { continue } }
                    elseif ([string]::Equals($art, 'Verknuepfung', $ord)) {
                        if ($laenge -eq 0) { continue }
                    }
                    else {
                        if ($laenge -eq 0) { continue }
                        if ($Mu.AutoArten.Contains($art)) { $max = $maxAuto }
                        if ($laenge -gt $max) { $Z.ZuGross++; continue }
                    }
                    $phase = $null
                    if (-not $Mu.ArtZuPhase.TryGetValue($art, [ref]$phase)) { continue }
                    $eintragNeu = @{ F = $x; A = $art; W = $w; R = $r; M = $modus; Max = $max; Tiefe = 0; Auto = $false; Quelle = $null }
                    $Z.Phasen[$phase].Add($eintragNeu)
                    $Z.Eingeplant[$x.FullName] = $eintragNeu
                    $r.Gesamt++
                    $Z.Gesamt++
                }
                if ($null -eq $kinder) { continue }
                for ($k = $kinder.Count - 1; $k -ge 0; $k--) {
                    $d = $kinder[$k]
                    $km = Get-ProjektKindModus -Modus $modus -Name $d.Name -Merkmale $merkmale -Mu $Mu
                    if ($km -lt 0) { continue }
                    if ($km -eq 12 -and $schnell) { continue }
                    if (Test-WaechterAusgeschlossen -Pfad $d.FullName) { continue }
                    if ($normal -and ($km -eq 1 -or $km -eq 2 -or $km -eq 17)) { $Z.MassenOrdner++ }
                    $stapel.Push(@($d, $km, ($tiefe + 1)))
                }
            } catch {
                Write-ProjektElementFehler -Z $Z -Pruefung 'Ordner durchsuchen' -Pfad $dp -Fehler $_
            }
        }
    }
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($p in $script:ProjektPhasen) { $n = $Z.Phasen[$p.Name].Count; if ($n -gt 0) { $teile.Add($p.Name + ': ' + $n) } }
    Write-WaechterStatus -Typ Detail ('Projektdateien: ' + $Z.Gesamt + ' zu pruefen (' + ($teile -join ', ') + '), ' + $Z.ZuGross + ' zu gross, ' + $Z.Ordner + ' Ordner')
}

function Test-ProjektSchriftZeichen {
    param([Parameter(Mandatory = $true)][string]$Text, [int]$Index)
    if ($Index -lt 0 -or $Index -ge $Text.Length) { return $false }
    $c = $Text[$Index]
    if ([char]::IsSurrogate($c) -or [int]$c -lt 0x600) { return $false }
    return ([int][char]::GetUnicodeCategory($c) -le 7)
}

function Test-ProjektSymbolZeichen {
    param([Parameter(Mandatory = $true)][string]$Text, [int]$Index, [bool]$Davor)
    if ($Index -lt 0 -or $Index -ge $Text.Length) { return $false }
    $c = $Text[$Index]
    if ($Davor) {
        if ([int]$c -eq 0xFE0F -or [int]$c -eq 0xFE0E) { return (Test-ProjektSymbolZeichen -Text $Text -Index ($Index - 1) -Davor $true) }
        if ([char]::IsLowSurrogate($c)) {
            if ($Index -lt 1) { return $false }
            $h = [int]$Text[$Index - 1]
            return ($h -ge 0xD83C -and $h -le 0xD83E)
        }
    } elseif ([char]::IsHighSurrogate($c)) {
        $h = [int]$c
        return ($h -ge 0xD83C -and $h -le 0xD83E)
    }
    if ([char]::IsSurrogate($c)) { return $false }
    $k = [int][char]::GetUnicodeCategory($c)
    return ($k -eq 28 -or $k -eq 25)
}

function Get-ProjektNamenZeichen {
    param([Parameter(Mandatory = $true)][string]$Name)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($m in $Mu.NameUnsichtbar.Matches($Name)) {
        $i = $m.Index
        $c = [int]$Name[$i]
        if ($c -eq 0x200C -or $c -eq 0x200D) {
            if ((Test-ProjektSchriftZeichen -Text $Name -Index ($i - 1)) -and (Test-ProjektSchriftZeichen -Text $Name -Index ($i + 1))) { continue }
            if ((Test-ProjektSymbolZeichen -Text $Name -Index ($i - 1) -Davor $true) -and (Test-ProjektSymbolZeichen -Text $Name -Index ($i + 1) -Davor $false)) { continue }
        }
        if (($c -eq 0xFE0E -or $c -eq 0xFE0F) -and (Test-ProjektSymbolZeichen -Text $Name -Index ($i - 1) -Davor $true)) { continue }
        $cp = $c
        if ($m.Length -eq 2) { $cp = [char]::ConvertToUtf32($Name[$i], $Name[$i + 1]) }
        $t = 'U+' + $cp.ToString('X4')
        if (-not $liste.Contains($t)) { $liste.Add($t) }
        if ($liste.Count -ge 10) { break }
    }
    return ,$liste
}

function Find-ProjektNamen {
    param([Parameter(Mandatory = $true)][hashtable]$Z)
    if ($Z.Namen.Count -eq 0) { return }
    foreach ($n in $Z.Namen) {
        if ($Z.FundeGesamt -ge $script:ProjektMaxFundeGesamt) { $Z.LimitErreicht = $true; return }
        try { Add-ProjektNamenFund -Z $Z -N $n }
        catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Dateiname pruefen' -Pfad ([string]$n.Pfad) -Fehler $_ }
    }
}

function Add-ProjektNamenFund {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$N)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $K = $Z.Kontext
    $name = [string]$N.Name
    $pfad = [string]$N.Pfad
    $zeichen = Get-ProjektNamenZeichen -Name $name
    if (-not $N.Mehrdeutig -and $zeichen.Count -eq 0) { return }
    $grund = $null
    if ($N.Mehrdeutig) {
        $sp = $null
        try { $sp = Split-WaechterLokalPfad -Pfad (ConvertTo-WaechterExaktPfad $pfad) -MitGrund }
        catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Dateiname pruefen' -Pfad $pfad -Fehler $_; $sp = $null }
        if ($null -ne $sp -and $null -ne $sp.Mehrdeutig) { $grund = [string]$sp.Mehrdeutig }
        else { $grund = 'endet auf U+' + ([int]$name[$name.Length - 1]).ToString('X4') }
    }
    $anzeige = ConvertTo-WaechterAnzeigeText $name
    $geladen = $Z.GeladenPfade.Contains($pfad)
    $bidi = $Mu.NameBidi.IsMatch($name)
    $ausfuehrbar = $false
    if (-not $N.IstOrdner) {
        $ext = ''
        try { $ext = [string]$N.Info.Extension } catch { $ext = '' }
        $ausfuehrbar = ($ext.Length -gt 0 -and $Mu.AusfuehrbarEndungen.Contains($ext))
    }
    $ind = [System.Collections.Generic.List[string]]::new()
    $schwere = 'Mittel'
    $wo = 'Datei'; if ($N.IstOrdner) { $wo = 'Ordner' }
    $titel = $null; $beschr = ''; $empf = $null
    if ($N.Mehrdeutig) {
        $ind.Add('mehrdeutiger-name')
        $schwere = 'Hoch'
        $titel = $wo + 'name nicht eindeutig (nicht geprueft)'
        $beschr = 'Der Name "' + $anzeige + '" ist nicht eindeutig (' + $grund + '). Windows laesst solche Zeichen am Ende beim Oeffnen weg und oeffnet deshalb ein anderes Objekt. Der Scan hat diese' + $(if ($N.IstOrdner) { 'n Ordner' } else { ' Datei' }) + ' deshalb nicht geoeffnet. So lassen sich Dateien vor Pruefprogrammen verstecken.'
        $empf = 'Pruef, woher ' + $(if ($N.IstOrdner) { 'der Ordner' } else { 'die Datei' }) + ' stammt. Bau oder starte das Projekt nicht, solange du es nicht weisst.'
    }
    if ($zeichen.Count -gt 0) {
        $ind.Add('name-unsichtbar')
        $satz = 'Der Name "' + $anzeige + '" enthaelt unsichtbare Steuer- oder Formatzeichen (' + ($zeichen -join ', ') + '). Solche Zeichen verstecken oder verdrehen Teile des Namens; so kann z. B. ein Programm wie ein Bild aussehen.'
        if ($null -eq $titel) {
            $titel = 'Unsichtbare Zeichen im ' + $wo + 'namen'
            $beschr = $satz
            $empf = 'Die ' + $wo + ' nicht oeffnen oder starten, bevor du weisst, woher sie stammt. Eine unbekannte Datei in Quarantaene verschieben.'
        } else { $beschr += ' ' + $satz }
        if ($bidi) {
            $ind.Add('name-bidi')
            if ((Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Hoch')) { $schwere = 'Hoch' }
            $beschr += ' Die Zeichen kehren die Leserichtung um: Der Name wird anders angezeigt, als er wirklich lautet.'
            if ($ausfuehrbar) { $schwere = 'Kritisch'; $beschr += ' Die Datei ist in Wahrheit ein ausfuehrbares Programm oder Skript (' + $N.Info.Extension + ').' }
        }
    }
    if ($geladen) {
        $ind.Add('name-geladen')
        if ((Get-WaechterSchwereRang $schwere) -lt (Get-WaechterSchwereRang 'Hoch')) { $schwere = 'Hoch' }
        $beschr += ' Ein Skript oder eine Build-Datei im Projekt laedt oder startet diese Datei.'
    }
    if (-not $Z.EigeneOrte.Contains($pfad) -and (Test-WaechterGemeldet -Kontext $K -Art Datei -Schluessel $pfad -Schwere $schwere)) { return }
    $aktion = $null
    $daten = @{ Quelle = 'Projektscan'; IstOrdner = [bool]$N.IstOrdner }
    if ($zeichen.Count -gt 0) { $daten.Zeichen = [string[]]$zeichen.ToArray() }
    if ($N.Mehrdeutig) { $daten.Grund = Get-WaechterMehrdeutigText $grund; $daten.ExaktPfad = ConvertTo-WaechterExaktPfad $pfad; $daten.NichtGeprueft = $true }
    if (-not $N.IstOrdner -and -not $N.Mehrdeutig -and -not $N.NurOnline -and -not $N.Link) {
        $hash = $null
        try { if ([long]$N.Info.Length -le $script:ProjektMaxNamenHashBytes) { $hash = Get-WaechterDateiHash -Pfad $pfad } }
        catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Dateiname pruefen' -Pfad $pfad -Fehler $_; $hash = $null }
        if (-not [string]::IsNullOrEmpty([string]$hash)) {
            $daten.DateiHash = [string]$hash
            $aktion = New-WaechterAktion -Typ Datei -Pfad $pfad
        }
    }
    $f = New-WaechterFund -Modul 'Projekte' -Kategorie 'Dateiname' -Schwere $schwere -Titel $titel -Beschreibung $beschr -Ort $pfad -Name $name `
        -Wert $anzeige -Empfehlung $empf -Aktion $aktion -Indikatoren $ind.ToArray() -Daten $daten
    $Z.Funde.Add($f)
    $Z.FundeGesamt++
    [void](Register-WaechterGemeldet -Kontext $K -Art Datei -Schluessel $pfad -Schwere $schwere)
    [void]$Z.EigeneOrte.Add($pfad)
}

function Get-ProjektTokenTexte {
    param([Parameter(Mandatory = $true)][string]$Token)
    $l = [System.Collections.Generic.List[string]]::new()
    $n = $Token.Length
    if ($n -ge 2 -and $Token[0] -eq [char]34 -and $Token[$n - 1] -eq [char]34) { $l.Add($Token.Substring(1, $n - 2)); return ,$l }
    if ($n -ge 2 -and $Token[0] -eq [char]39 -and $Token[$n - 1] -eq [char]39) { $l.Add($Token.Substring(1, $n - 2)); $l.Add($Token); return ,$l }
    $l.Add($Token)
    return ,$l
}

function Get-ProjektEndungAusText {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $s = $Text.LastIndexOfAny([char[]]@([char]'\', [char]'/'))
    $blatt = $Text.Substring($s + 1)
    $p = $blatt.LastIndexOf([char]'.')
    if ($p -le 0) { return '' }
    return $blatt.Substring($p)
}

function Get-ProjektBefehlZiele {
    param([AllowNull()][string]$Befehl, [int]$Tiefe = 0)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ([string]::IsNullOrWhiteSpace($Befehl) -or $Tiefe -gt 2) { return ,$liste }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $ord = [System.StringComparison]::Ordinal
    $teile = [System.Collections.Generic.List[object]]::new()
    $aktuell = [System.Collections.Generic.List[string]]::new()
    foreach ($m in $Mu.BefehlToken.Matches($Befehl)) {
        if ($m.Groups['op'].Success) {
            if ($aktuell.Count -gt 0) { $teile.Add($aktuell); $aktuell = [System.Collections.Generic.List[string]]::new() }
            continue
        }
        $aktuell.Add($m.Value)
    }
    if ($aktuell.Count -gt 0) { $teile.Add($aktuell) }
    foreach ($tok in $teile) {
        $prog = (Get-ProjektTokenTexte $tok[0])[0]
        $kurz = $prog.Substring($prog.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
        if ($kurz.EndsWith('.exe', $oic)) { $kurz = $kurz.Substring(0, $kurz.Length - 4) }
        $art = $null
        if (-not $Mu.BefehlProgramme.TryGetValue($kurz, [ref]$art)) {
            $sprache = $null
            if ($Mu.BefehlSkriptEndungen.TryGetValue((Get-ProjektEndungAusText $prog), [ref]$sprache)) {
                foreach ($p in (Get-ProjektTokenTexte $tok[0])) { $liste.Add(@{ Pfad = $p; Endung = $sprache }) }
            }
            continue
        }
        if ([string]::Equals($art, 'node', $ord)) {
            for ($k = 1; $k -lt $tok.Count; $k++) {
                $x = (Get-ProjektTokenTexte $tok[$k])[0]
                if ($Mu.NodeInline.Contains($x)) { break }
                if ($Mu.NodeModulOption.Contains($x)) {
                    $k++
                    if ($k -lt $tok.Count) { foreach ($p in (Get-ProjektTokenTexte $tok[$k])) { $liste.Add(@{ Pfad = $p; Endung = '.js' }) } }
                    continue
                }
                if ($x.StartsWith('--require=', $oic) -or $x.StartsWith('--import=', $oic) -or $x.StartsWith('--loader=', $oic) -or $x.StartsWith('--experimental-loader=', $oic)) {
                    foreach ($p in (Get-ProjektTokenTexte $x.Substring($x.IndexOf([char]'=') + 1))) { $liste.Add(@{ Pfad = $p; Endung = '.js' }) }
                    continue
                }
                if ($x.StartsWith('-', $ord)) { continue }
                foreach ($p in (Get-ProjektTokenTexte $tok[$k])) { $liste.Add(@{ Pfad = $p; Endung = '.js' }) }
                break
            }
        } elseif ([string]::Equals($art, 'python', $ord)) {
            for ($k = 1; $k -lt $tok.Count; $k++) {
                $x = (Get-ProjektTokenTexte $tok[$k])[0]
                if ([string]::Equals($x, '-c', $ord) -or [string]::Equals($x, '-m', $ord)) { break }
                if ($x.StartsWith('-', $ord)) { continue }
                foreach ($p in (Get-ProjektTokenTexte $tok[$k])) { $liste.Add(@{ Pfad = $p; Endung = '.py' }) }
                break
            }
        } elseif ([string]::Equals($art, 'ps', $ord)) {
            for ($k = 1; $k -lt $tok.Count; $k++) {
                $x = (Get-ProjektTokenTexte $tok[$k])[0]
                $rest = $null
                if ($x.StartsWith('-', $ord) -or $x.StartsWith('/', $ord)) {
                    $o = $x.Substring(1).ToLowerInvariant()
                    if ($o.Length -eq 0) { continue }
                    if ('file'.StartsWith($o, $ord)) {
                        $k++
                        if ($k -lt $tok.Count) { foreach ($p in (Get-ProjektTokenTexte $tok[$k])) { $liste.Add(@{ Pfad = $p; Endung = '.ps1' }) } }
                        break
                    }
                    if ('command'.StartsWith($o, $ord)) { $k++; if ($k -lt $tok.Count) { $rest = [string]::Join(' ', $tok.GetRange($k, $tok.Count - $k)) } }
                    elseif ($o.Length -ge 2 -and 'encodedcommand'.StartsWith($o, $ord)) { break }
                    else {
                        $mitWert = $Mu.PsWertKurz.Contains($o)
                        if (-not $mitWert -and $o.Length -ge 3) { foreach ($w in $Mu.PsWertOptionen) { if ($w.StartsWith($o, $ord)) { $mitWert = $true; break } } }
                        if ($mitWert) { $k++ }
                        continue
                    }
                } else { $rest = [string]::Join(' ', $tok.GetRange($k, $tok.Count - $k)) }
                if ($null -ne $rest) {
                    $innen = (Get-ProjektTokenTexte $rest.Trim($script:WaechterAsciiLeerraum))[0]
                    foreach ($m in $Mu.PsLaden.Matches($innen)) {
                        foreach ($p in (Get-ProjektTokenTexte $m.Groups['p'].Value)) { $liste.Add(@{ Pfad = $p; Endung = '.ps1' }) }
                    }
                }
                break
            }
        } elseif ([string]::Equals($art, 'cmd', $ord)) {
            for ($k = 1; $k -lt $tok.Count; $k++) {
                $x = (Get-ProjektTokenTexte $tok[$k])[0]
                if ([string]::Equals($x, '/c', $oic) -or [string]::Equals($x, '/k', $oic) -or [string]::Equals($x, '/r', $oic)) {
                    if (($k + 1) -lt $tok.Count) {
                        $rest = [string]::Join(' ', $tok.GetRange($k + 1, $tok.Count - $k - 1))
                        $innen = (Get-ProjektTokenTexte $rest.Trim($script:WaechterAsciiLeerraum))[0]
                        foreach ($e in (Get-ProjektBefehlZiele -Befehl $innen -Tiefe ($Tiefe + 1))) { $liste.Add($e) }
                    }
                    break
                }
            }
        } elseif ([string]::Equals($art, 'call', $ord)) {
            if ($tok.Count -gt 1) {
                $x = (Get-ProjektTokenTexte $tok[1])[0]
                if (-not $x.StartsWith(':', $ord)) { foreach ($p in (Get-ProjektTokenTexte $tok[1])) { $liste.Add(@{ Pfad = $p; Endung = '.bat' }) } }
            }
        } elseif ([string]::Equals($art, 'wsh', $ord)) {
            for ($k = 1; $k -lt $tok.Count; $k++) {
                $x = (Get-ProjektTokenTexte $tok[$k])[0]
                if ($x.StartsWith('//', $ord) -or $x.StartsWith('/', $ord)) { continue }
                $e = '.vbs'
                $xe = Get-ProjektEndungAusText $x
                if ([string]::Equals($xe, '.js', $oic) -or [string]::Equals($xe, '.jse', $oic)) { $e = '.js' }
                foreach ($p in (Get-ProjektTokenTexte $tok[$k])) { $liste.Add(@{ Pfad = $p; Endung = $e }) }
                break
            }
        } elseif ([string]::Equals($art, 'sh', $ord)) {
            for ($k = 1; $k -lt $tok.Count; $k++) {
                $x = (Get-ProjektTokenTexte $tok[$k])[0]
                if ([string]::Equals($x, '-c', $ord)) { break }
                if ($x.StartsWith('-', $ord)) { continue }
                foreach ($p in (Get-ProjektTokenTexte $tok[$k])) { $liste.Add(@{ Pfad = $p; Endung = '.sh' }) }
                break
            }
        } elseif ([string]::Equals($art, 'dll', $ord)) {
            for ($k = 1; $k -lt $tok.Count; $k++) {
                $x = (Get-ProjektTokenTexte $tok[$k])[0]
                if ($x.StartsWith('/', $ord) -or $x.StartsWith('-', $ord)) { continue }
                $komma = $x.IndexOf([char]',')
                if ($komma -gt 0) { $x = $x.Substring(0, $komma) }
                $liste.Add(@{ Pfad = $x; Endung = '.dll' })
                break
            }
        }
    }
    return ,$liste
}

function Get-ProjektVerweisText {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = $Text.Trim($script:WaechterAsciiLeerraum)
    foreach ($makro in $Mu.VerweisMakros) {
        if ($t.StartsWith($makro, [System.StringComparison]::OrdinalIgnoreCase)) {
            $t = $t.Substring($makro.Length).TrimStart([char[]]@([char]'\', [char]'/'))
            break
        }
    }
    if ($t.Length -eq 0 -or $t.IndexOfAny($Mu.VerweisSonderzeichen) -ge 0) { return $null }
    if ($script:WaechterUrlSchemaRegex.IsMatch($t) -or (Test-WaechterNetzwerkPfad $t)) { return $null }
    return $t.Replace([char]'/', [char]'\')
}

function Get-ProjektGeladenArt {
    param([Parameter(Mandatory = $true)][string]$Endung, [AllowNull()][string]$ZielEndung)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $o = [System.StringComparison]::Ordinal
    if (-not [string]::IsNullOrEmpty($ZielEndung) -and $Mu.ProgrammEndungen.Contains($ZielEndung)) { return 'Programm' }
    if ([string]::Equals($Endung, '.dll', $o)) { return 'Programm' }
    if ([string]::Equals($Endung, '.py', $o)) { return 'Python' }
    if ([string]::Equals($Endung, '.targets', $o)) { return 'MsBuild' }
    return 'Skript'
}

function Test-ProjektBinaerKopf {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][string]$Pfad)
    $fs = $null
    try {
        $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        $puffer = [byte[]]::new(8000)
        $n = 0
        while ($n -lt $puffer.Length) { $r = $fs.Read($puffer, $n, $puffer.Length - $n); if ($r -le 0) { break }; $n += $r }
        if ($n -ge 3 -and $puffer[0] -eq 0xEF -and $puffer[1] -eq 0xBB -and $puffer[2] -eq 0xBF) { return $false }
        if ($n -ge 2 -and (($puffer[0] -eq 0xFF -and $puffer[1] -eq 0xFE) -or ($puffer[0] -eq 0xFE -and $puffer[1] -eq 0xFF))) { return $false }
        return ($n -gt 0 -and [Array]::IndexOf($puffer, [byte]0, 0, $n) -ge 0)
    } catch {
        Write-ProjektElementFehler -Z $Z -Pruefung 'Geladene Datei nicht pruefbar' -Pfad $Pfad -Fehler $_
        return $true
    } finally {
        if ($null -ne $fs) { $fs.Dispose() }
    }
}

function Add-ProjektVerweisMehrdeutig {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][string]$Text, [Parameter(Mandatory = $true)][string]$Verweis,
          [Parameter(Mandatory = $true)][string]$Blatt, [AllowNull()][string]$Grund)
    $o = [System.StringComparison]::Ordinal
    $anzeige = ConvertTo-WaechterAnzeigeText $Verweis
    foreach ($r in $D.Roh) { if ([string]::Equals([string]$r.Name, ('Verweis ' + $anzeige), $o)) { return } }
    $zeile = 0
    $tx = [string]$D.Text
    if ($tx.Length -gt 0) {
        $ix = -1
        if (-not [string]::IsNullOrEmpty($Text)) { $ix = $tx.IndexOf($Text, $o) }
        if ($ix -lt 0) { $ix = $tx.IndexOf($Blatt, $o) }
        if ($ix -ge 0) { $zeile = Get-ProjektZeileAusIndex -D $D -Index $ix }
    }
    $g = $Grund
    if ([string]::IsNullOrEmpty($g)) { $g = Get-WaechterMehrdeutigText 'Windows wuerde den Pfad anders aufloesen' }
    Get-ProjektRoh -D $D -Kategorie 'Dateiname' -Schwere 'Hoch' -Titel 'Verweis auf einen nicht eindeutigen Dateinamen' `
        -Beschreibung ('Diese Datei laedt oder startet "' + $anzeige + '". Der Name ist nicht eindeutig (' + $g + '): Windows oeffnet darunter eine andere Datei oder einen anderen Ordner als genannt. So laesst sich verbergen, welcher Code wirklich laeuft. Das Ziel wurde nicht geoeffnet.') `
        -Wert $anzeige -Empfehlung 'Pruef, wer diesen Verweis eingetragen hat. Bau, installier oder starte das Projekt nicht, solange das unklar ist.' `
        -Aktion $null -Name ('Verweis ' + $anzeige) -Zeile $zeile -Bewertung @{ Indikatoren = [string[]]@('mehrdeutiger-name', 'verweis-mehrdeutig'); Punkte = 60 } `
        -Daten @{ Verweis = $anzeige; Grund = $g; NichtGeprueft = $true } -Abdecken ([int[]]@())
}

function Add-ProjektGeladen {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][string]$Text,
          [Parameter(Mandatory = $true)][string]$Endung, [bool]$Auto, [bool]$Probe)
    if ($Z.Ende -or $null -eq $D.R) { return }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $t = Get-ProjektVerweisText $Text
    if ($null -eq $t) { return }
    $blatt = $t.Substring($t.LastIndexOf([char]'\') + 1)
    if ($blatt.Length -eq 0) { return }
    [void]$Z.Referenzen.Add($blatt.ToLowerInvariant())
    $ext = Get-ProjektEndungAusText $blatt
    $art = Get-ProjektGeladenArt -Endung $Endung -ZielEndung $ext
    if ([string]::Equals($art, 'Programm', [System.StringComparison]::Ordinal) -and $Z.OhneProgramme) { return }
    $gruppe = Get-ProjektGruppe -Endung $Endung
    $normal = ($D.Modus -eq 0 -or $D.Modus -eq 7 -or $D.Modus -eq 8 -or $D.Modus -eq 19)
    if ($normal -and -not $Auto -and $ext.Length -gt 0 -and -not $Mu.NameVorfilter.IsMatch($t + '/') -and -not $Mu.MassenSegment.IsMatch($t)) {
        $va = $null
        if ($Mu.Endungen.TryGetValue($ext, [ref]$va) -and $Mu.TextArten.Contains($va) -and [string]::Equals((Get-ProjektGruppe -Endung $ext), $gruppe, [System.StringComparison]::Ordinal)) { return }
    }
    $basis = $null
    try { $basis = [string]$D.Info.DirectoryName } catch { $basis = $null }
    if ([string]::IsNullOrEmpty($basis)) { return }
    $voll = $t
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($t)) {
        if ($t.StartsWith('\', [System.StringComparison]::Ordinal) -or ($t.Length -ge 2 -and $t[1] -eq [char]':')) { return }
        $voll = $basis.TrimEnd([char]'\') + '\' + $t
    }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $voll
    if (-not $pr.Ok) {
        if ([string]::Equals([string]$pr.Art, 'Mehrdeutig', [System.StringComparison]::Ordinal)) {
            Add-ProjektVerweisMehrdeutig -D $D -Text $Text -Verweis $t -Blatt $blatt -Grund ([string]$pr.Grund)
        } elseif (-not $pr.IstNetzwerk) { Write-ProjektElementFehler -Z $Z -Pruefung 'Geladene Datei nicht pruefbar' -Pfad $voll -Fehler ([string]$pr.Grund) }
        return
    }
    if (-not $pr.Existiert) { return }
    $n = [string]$pr.Normiert
    $wurzel = ([string]$D.Wurzel).TrimEnd([char]'\') + '\'
    if (-not $n.StartsWith($wurzel, $oic)) { return }
    if ($pr.NurOnline) { $Z.NurOnline++; return }
    $attr = $null
    try { $attr = Get-WaechterPfadAttribute -Pfad $n }
    catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Geladene Datei nicht pruefbar' -Pfad $n -Fehler $_; return }
    if ($null -eq $attr) { return }
    if (([int]$attr -band 0x410) -ne 0) { return }
    [void]$Z.GeladenPfade.Add($n)
    if ($null -ne $script:WaechterEigeneDateienSet -and $script:WaechterEigeneDateienSet.Contains($n)) { return }
    if (Test-WaechterAusgeschlossen -Pfad $n) { return }
    $vorher = $null
    $istProgramm = [string]::Equals($art, 'Programm', [System.StringComparison]::Ordinal)
    if ($Z.Eingeplant.TryGetValue($n, [ref]$vorher)) {
        if ([string]::Equals([string]$vorher.A, $art, [System.StringComparison]::Ordinal) -and ($istProgramm -or [string]::Equals((Get-ProjektGruppe -Endung ([string]$vorher.F.Extension)), $gruppe, [System.StringComparison]::Ordinal))) {
            if ($Auto -and -not $vorher.Auto) { $vorher.Auto = $true; $vorher.Quelle = [string]$D.Pfad }
            return
        }
    }
    $schluessel = $n + '|' + $art + '|' + $gruppe
    if ($istProgramm) { $schluessel = $n + '|Programm' }
    if (-not $Z.GeladenSchluessel.Add($schluessel)) { return }
    $tiefe = [int]$D.Tiefe + 1
    if ($tiefe -gt $script:ProjektMaxGeladenTiefe) { return }
    $R = $D.R
    if ([int]$R.Geladen -ge $script:ProjektMaxGeladen) {
        if (-not $R.GeladenVoll) { $R.GeladenVoll = $true; Write-WaechterStatus -Typ Warnung ('Projektscan: mehr als ' + $script:ProjektMaxGeladen + ' geladene Dateien in ' + $R.Pfad + ' - weitere werden nicht einzeln geprueft.') }
        return
    }
    $fi = $null
    try { $fi = [System.IO.FileInfo]::new($n) } catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Geladene Datei nicht pruefbar' -Pfad $n -Fehler $_; return }
    if ($Probe -and (Test-ProjektBinaerKopf -Z $Z -Pfad $n)) { $R.Geladen++; return }
    $max = [long]$Z.MaxText
    if ($Auto) { $max = [long][Math]::Max($max, [long]$script:ProjektMaxAutostartBytes) }
    $laenge = [long]0
    try { $laenge = [long]$fi.Length } catch { Write-ProjektElementFehler -Z $Z -Pruefung 'Geladene Datei nicht pruefbar' -Pfad $n -Fehler $_; return }
    if ($laenge -eq 0) { return }
    if (-not [string]::Equals($art, 'Programm', [System.StringComparison]::Ordinal) -and $laenge -gt $max) { $Z.ZuGross++; return }
    $R.Geladen++
    $Z.Geladen.Add(@{ F = $fi; A = $art; W = $D.Wurzel; R = $R; M = $D.Modus; Max = $max; Endung = $Endung; Tiefe = $tiefe; Auto = $Auto; Quelle = $D.Pfad })
    $R.Gesamt++
    $Z.Gesamt++
}

function Find-ProjektVerweise {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$D)
    $t = [string]$D.Text
    if ($t.Length -eq 0) { return }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $o = [System.StringComparison]::Ordinal
    $oic = [System.StringComparison]::OrdinalIgnoreCase
    $auto = [bool]$D.Auto
    if ([string]::Equals([string]$D.Art, 'MsBuild', $o)) {
        if ($t.IndexOf('Import', $o) -ge 0) { foreach ($m in $Mu.MsBuildImport.Matches($t)) { Add-ProjektGeladen -Z $Z -D $D -Text ([System.Net.WebUtility]::HtmlDecode($m.Groups['p'].Value)) -Endung '.targets' -Auto $false } }
        if ($t.IndexOf('UsingTask', $o) -ge 0) { foreach ($m in $Mu.MsBuildTask.Matches($t)) { Add-ProjektGeladen -Z $Z -D $D -Text ([System.Net.WebUtility]::HtmlDecode($m.Groups['p'].Value)) -Endung '.dll' -Auto $false } }
        if ($t.IndexOf('Exec', $o) -ge 0 -or $t.IndexOf('BuildEvent', $o) -ge 0 -or $t.IndexOf('PreLinkEvent', $o) -ge 0 -or $t.IndexOf('<Command>', $o) -ge 0) {
            foreach ($m in $Mu.MsBuildBefehl.Matches($t)) {
                foreach ($b in (Get-ProjektBefehlZiele -Befehl ([System.Net.WebUtility]::HtmlDecode($m.Groups['c'].Value)))) { Add-ProjektGeladen -Z $Z -D $D -Text $b.Pfad -Endung $b.Endung -Auto $false }
            }
        }
        return
    }
    $e = [string]$D.Endung
    $g = [string]$D.Gruppe
    if ([string]::IsNullOrEmpty($g)) { $g = Get-ProjektGruppe -Endung $e }
    $html = $Mu.HtmlEndungen.Contains($e)
    if ([string]::Equals($g, 'JavaScript', $o) -or $html) {
        if ($t.IndexOf('require', $o) -ge 0 -or $t.IndexOf('import', $o) -ge 0) {
            foreach ($m in $Mu.JsLaden.Matches($t)) {
                $p = $m.Groups['p'].Value
                $pe = Get-ProjektEndungAusText $p
                if ($Mu.JsDatenEndungen.Contains($pe)) { continue }
                Add-ProjektGeladen -Z $Z -D $D -Text $p -Endung '.js' -Auto $auto -Probe ($Mu.JsAssetEndungen.Contains($pe))
            }
        }
        if ($html -and $t.IndexOf('src', $oic) -ge 0) { foreach ($m in $Mu.HtmlSkript.Matches($t)) { Add-ProjektGeladen -Z $Z -D $D -Text $m.Groups['p'].Value -Endung '.js' -Auto $false } }
        return
    }
    if ([string]::Equals($g, 'PowerShell', $o)) {
        if ($t.IndexOf('.', $o) -ge 0 -or $t.IndexOf('&', $o) -ge 0) {
            foreach ($m in $Mu.PsLaden.Matches($t)) {
                foreach ($p in (Get-ProjektTokenTexte $m.Groups['p'].Value)) { Add-ProjektGeladen -Z $Z -D $D -Text $p -Endung '.ps1' -Auto $auto }
            }
        }
        return
    }
    if ([string]::Equals($g, 'Python', $o)) {
        if ($t.IndexOf('exec', $o) -ge 0 -or $t.IndexOf('runpy', $o) -ge 0 -or $t.IndexOf('Loader', $o) -ge 0 -or $t.IndexOf('spec_from', $o) -ge 0) {
            foreach ($m in $Mu.PyLaden.Matches($t)) { Add-ProjektGeladen -Z $Z -D $D -Text $m.Groups['p'].Value -Endung '.py' -Auto $auto }
        }
        return
    }
    if ([string]::Equals($g, 'Batch', $o) -or [string]::Equals($e, '.sh', $o)) {
        if (-not $Mu.BefehlVorfilter.IsMatch($t)) { return }
        foreach ($zeile in $Mu.Zeilenumbruch.Split($t)) {
            if (-not $Mu.BefehlVorfilter.IsMatch($zeile) -or $Mu.BefehlKommentar.IsMatch($zeile)) { continue }
            foreach ($b in (Get-ProjektBefehlZiele -Befehl $zeile)) { Add-ProjektGeladen -Z $Z -D $D -Text $b.Pfad -Endung $b.Endung -Auto $auto }
        }
    }
}

function Find-ProjektBindingGyp {
    param([Parameter(Mandatory = $true)][hashtable]$D, [AllowNull()][hashtable]$Z)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    if ($t.IndexOf('<!', [System.StringComparison]::Ordinal) -lt 0 -and $t.IndexOf('action', [System.StringComparison]::Ordinal) -lt 0) { return }
    $befehle = [System.Collections.Generic.List[object]]::new()
    foreach ($m in $Mu.GypBefehl.Matches($t)) { $befehle.Add(@{ Text = $m.Groups['c'].Value; Index = $m.Index }) }
    foreach ($m in $Mu.GypAktion.Matches($t)) {
        $teile = [System.Collections.Generic.List[string]]::new()
        foreach ($s in $Mu.GypText.Matches($m.Groups['c'].Value)) { $teile.Add($s.Groups['t'].Value) }
        if ($teile.Count -gt 0) { $befehle.Add(@{ Text = [string]::Join(' ', $teile.ToArray()); Index = $m.Index }) }
    }
    foreach ($b in $befehle) {
        $cmd = ([string]$b.Text).Replace('\"', '"').Replace("\'", "'")
        if ([string]::IsNullOrWhiteSpace($cmd)) { continue }
        Find-ProjektReferenzen -Z $Z -Text $cmd
        if ($null -ne $Z) { foreach ($ziel in (Get-ProjektBefehlZiele -Befehl $cmd)) { Add-ProjektGeladen -Z $Z -D $D -Text $ziel.Pfad -Endung $ziel.Endung -Auto $true } }
        $bw = Get-ProjektBewertung -Text $cmd -Gruppe 'Befehl' -Zusatz @(Get-ProjektPolsterZusatz -Text $cmd)
        $schwere = Get-ProjektStufe -Punkte $bw.Punkte -Zuschlag 1
        if ($null -eq $schwere) { continue }
        Get-ProjektRoh -D $D -Kategorie 'Paket-Skript' -Schwere $schwere -Titel 'Auffaelliger Befehl in binding.gyp' `
            -Beschreibung ('Beim Bauen dieses Pakets (z. B. bei "npm install") fuehrt node-gyp aus ' + $D.Name + ' einen auffaelligen Befehl aus: ' + $bw.Beschreibung + '.') `
            -Wert (Get-ProjektSichtbar $cmd) -Empfehlung '"npm install" in diesem Projekt nicht ausfuehren, bis das Paket geprueft ist. Die Datei binding.gyp in Quarantaene verschieben oder das Paket entfernen.' `
            -Aktion (Get-ProjektAktionDatei -D $D) -Name $D.Name -Zeile (Get-ProjektZeileAusIndex -D $D -Index $b.Index) -Bewertung $bw
    }
}

function Start-ProjektVorlesen {
    param([Parameter(Mandatory = $true)][hashtable]$Z)
    $o = [System.StringComparison]::Ordinal
    if (-not [string]::Equals([string]$ExecutionContext.SessionState.LanguageMode, 'FullLanguage', $o)) { return }
    $liste = [System.Collections.Generic.List[object]]::new()
    $versatz = [System.Collections.Generic.Dictionary[string,int[]]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $kopf = [long]$script:ProjektVorlesenKopf
    $g = 0
    foreach ($phase in $script:ProjektPhasen) {
        $pl = $Z.Phasen[$phase.Name]
        $versatz[[string]$phase.Name] = [int[]]@($g, $pl.Count)
        for ($i = 0; $i -lt $pl.Count; $i++) {
            $E = $pl[$i]
            $a = [string]$E.A
            $n = [long]$E.F.Length
            if ([string]::Equals($a, 'Verknuepfung', $o)) { $n = -1 }
            elseif ([string]::Equals($a, 'Getarnt', $o) -or [string]::Equals($a, 'Programm', $o)) {
                if ($Z.Schnell) { $n = -1 } else { $n = [Math]::Min($n, $kopf) }
            }
            $p = [string]$E.F.FullName
            if ($n -ge 0 -and -not $p.StartsWith('\\', $o)) { $liste.Add([object[]]@([int]$g, $p, [long]$n)) }
            $g++
        }
    }
    if ($liste.Count -lt [int]$script:ProjektVorlesenAb) { return }
    $anzahl = [int]$script:ProjektVorlesenThreads
    if ($anzahl -le 0) { $anzahl = [Math]::Max(2, [Math]::Min(8, [int][Math]::Floor([Environment]::ProcessorCount / 2))) }
    $vl = @{
        Pool = $null; Schlange = $null; Haupt = [int[]]@(-1); Liste = $liste; Gefuettert = 0
        Fenster = [Math]::Max(1, [int]$script:ProjektVorlesenFenster); Versatz = $versatz
        Jobs = ([System.Collections.Generic.List[object]]::new())
    }
    $Z.Vorlesen = $vl
    try {
        $iss = [System.Management.Automation.Runspaces.InitialSessionState]::Create()
        $iss.LanguageMode = [System.Management.Automation.PSLanguageMode]::FullLanguage
        $vl.Pool = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspacePool(1, $anzahl, $iss, $Host)
        $vl.Pool.Open()
        $vl.Schlange = [System.Collections.Concurrent.BlockingCollection[object]]::new()
        for ($k = 0; $k -lt $anzahl; $k++) {
            $ps = [System.Management.Automation.PowerShell]::Create()
            $ps.RunspacePool = $vl.Pool
            [void]$ps.AddScript($script:ProjektVorleserText).AddArgument($vl.Schlange).AddArgument($vl.Haupt)
            $vl.Jobs.Add(@{ PS = $ps; H = $ps.BeginInvoke() })
        }
        $bis = [Math]::Min($liste.Count, $vl.Fenster)
        while ($vl.Gefuettert -lt $bis) { $vl.Schlange.Add($liste[$vl.Gefuettert]); $vl.Gefuettert++ }
        $Z.Vorleser = $anzahl
        $Z.VorlesenDateien = $liste.Count
        Write-WaechterStatus -Typ Detail ('Vorlesen: ' + $liste.Count + ' Dateien, ' + $anzahl + ' Leser')
    } catch {
        Write-WaechterStatus -Typ Detail ('Vorlesen nicht moeglich, der Scan laeuft ohne: ' + $_.Exception.Message)
        Stop-ProjektVorlesen -Z $Z
        $Z.Vorleser = 0
    }
}

function Stop-ProjektVorlesen {
    param([Parameter(Mandatory = $true)][hashtable]$Z)
    $vl = $Z.Vorlesen
    if ($null -eq $vl) { return }
    $Z.Vorlesen = $null
    $vl.Haupt[0] = [int]::MaxValue
    $fehler = 0; $offen = 0
    try { if ($null -ne $vl.Schlange) { $vl.Schlange.CompleteAdding() } }
    catch { Write-WaechterStatus -Typ Detail ('Vorlesen beenden: ' + $_.Exception.Message) }
    $frist = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($j in $vl.Jobs) {
        $fertig = $false
        try {
            $warten = [int][Math]::Max(0, [long]$script:ProjektVorlesenWarteMs - $frist.ElapsedMilliseconds)
            $fertig = $j.H.AsyncWaitHandle.WaitOne($warten)
        } catch { Write-WaechterStatus -Typ Detail ('Vorlesen beenden: ' + $_.Exception.Message) }
        if (-not $fertig) {
            $offen++
            try { [void]$j.PS.BeginStop($null, $null) } catch { Write-WaechterStatus -Typ Detail ('Vorlesen anhalten: ' + $_.Exception.Message) }
            continue
        }
        try { foreach ($x in $j.PS.EndInvoke($j.H)) { $fehler += [int]$x } }
        catch { Write-WaechterStatus -Typ Detail ('Vorlesen beenden: ' + $_.Exception.Message) }
        try { $j.PS.Dispose() } catch { Write-WaechterStatus -Typ Detail ('Vorlesen aufraeumen: ' + $_.Exception.Message) }
    }
    if ($offen -eq 0) {
        try {
            if ($null -ne $vl.Pool) { $vl.Pool.Dispose() }
            if ($null -ne $vl.Schlange) { $vl.Schlange.Dispose() }
        } catch { Write-WaechterStatus -Typ Detail ('Vorlesen aufraeumen: ' + $_.Exception.Message) }
    } else {
        Write-WaechterStatus -Typ Detail ('Vorlesen: ' + $offen + ' Leser nach ' + $script:ProjektVorlesenWarteMs + ' ms noch nicht fertig, abgehaengt')
    }
    $Z.VorlesenFehler = $fehler
    $Z.VorlesenOffen = $offen
}

function Find-ProjektPhase {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][string]$Phase, [System.Collections.Generic.List[object]]$Liste)
    $phasenDateien = $Liste
    if ($null -eq $phasenDateien) { $phasenDateien = $Z.Phasen[$Phase] }
    $vl = $Z.Vorlesen
    $vBasis = 0; $vAnzahl = 0
    if ($null -ne $vl -and $null -eq $Liste) {
        $vx = $null
        if ($vl.Versatz.TryGetValue($Phase, [ref]$vx)) { $vBasis = $vx[0]; $vAnzahl = $vx[1] }
    }
    for ($i = 0; $i -lt $phasenDateien.Count; $i++) {
        if ($Z.Ende) { return }
        if ($Z.Budget -gt 0 -and $Z.Uhr.Elapsed.TotalSeconds -ge $Z.Budget) { $Z.ZeitAbbruch = $true; $Z.Ende = $true; return }
        $E = $phasenDateien[$i]
        if ($i -lt $vAnzahl) {
            $vg = $vBasis + $i
            $vl.Haupt[0] = $vg
            $vListe = $vl.Liste
            $vEnde = $vg + $vl.Fenster
            while ($vl.Gefuettert -lt $vListe.Count -and [int]$vListe[$vl.Gefuettert][0] -lt $vEnde) { $vl.Schlange.Add($vListe[$vl.Gefuettert]); $vl.Gefuettert++ }
        }
        $Z.Geprueft++
        $E.R.Geprueft++
        $ms = $Z.Uhr.ElapsedMilliseconds
        if (($ms - $Z.LetzterFortschritt) -ge 150) {
            $Z.LetzterFortschritt = $ms
            $proz = 5 + [int][Math]::Floor(94.0 * $Z.Geprueft / [Math]::Max(1, $Z.Gesamt))
            Write-WaechterStatus -Typ Fortschritt -Text ($Phase + ': ' + $E.F.FullName) -Prozent ([Math]::Min(99, $proz))
        }
        try { Find-ProjektDatei -Z $Z -E $E }
        catch { Write-ProjektElementFehler -Z $Z -Pruefung ('Projektdatei pruefen (' + $Phase + ')') -Pfad $E.F.FullName -Fehler $_ }
    }
}

function Get-ProjektDateiKontext {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$E, [AllowNull()][hashtable]$Inhalt)
    $f = $E.F
    $endung = $f.Extension.ToLowerInvariant()
    if (-not [string]::IsNullOrEmpty([string]$E.Endung)) { $endung = [string]$E.Endung }
    $von = [string]$E.Quelle
    $D = @{
        Pfad = $f.FullName; Name = $f.Name; Endung = $endung; Art = $E.A; Info = $f
        Text = $null; Bytes = $null; Laenge = 0; Kodierung = $null; Hash = $null; Starts = $null
        Roh = ([System.Collections.Generic.List[object]]::new()); Abgedeckt = ([System.Collections.Generic.HashSet[int]]::new())
        Forschung = $false; Wurzel = $E.W; R = $E.R; Modus = [int]$E.M; Tiefe = [int]$E.Tiefe
        GeladenVon = $von; Auto = [bool]$E.Auto; Zuschlag = 0
    }
    if ($D.Auto -and -not [string]::IsNullOrEmpty($von)) { $D.Zuschlag = 1 }
    if ($null -ne $Inhalt) { $D.Text = $Inhalt.Text; $D.Bytes = $Inhalt.Bytes; $D.Laenge = $Inhalt.Laenge; $D.Kodierung = $Inhalt.Kodierung }
    $ordner = $f.DirectoryName
    $fo = $false
    if (-not $Z.Forschung.TryGetValue($ordner, [ref]$fo)) {
        $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
        $fo = $Mu.Forschung.IsMatch($ordner)
        $Z.Forschung[$ordner] = $fo
    }
    $D.Forschung = [bool]$fo
    return $D
}

function Find-ProjektDatei {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$E)
    $a = [string]$E.A
    $o = [System.StringComparison]::Ordinal
    if ([string]::Equals($a, 'Getarnt', $o)) { Find-ProjektGetarnt -Z $Z -E $E; return }
    if ([string]::Equals($a, 'Programm', $o)) {
        if (-not $Z.Schnell -or [int]$E.Tiefe -gt 0 -or $Z.Referenzen.Contains([string]$E.F.Name)) { Find-ProjektProgramm -Z $Z -E $E }
        return
    }
    if ([string]::Equals($a, 'Verknuepfung', $o)) { Find-ProjektVerknuepfung -Z $Z -E $E; return }
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $max = [long]$Z.MaxText
    if ($null -ne $E.Max) { $max = [long]$E.Max }
    $Z.UhrLesen.Start()
    try { $inh = Get-ProjektTextInhalt -Pfad $E.F.FullName -MaxBytes $max } finally { $Z.UhrLesen.Stop() }
    if ($inh.ZuGross) { $Z.ZuGross++; return }
    if ($null -ne $inh.Fehler) { $Z.Unlesbar++; Write-ProjektElementFehler -Z $Z -Pruefung 'Projektdatei lesen' -Pfad $E.F.FullName -Fehler ([string]$inh.Fehler); return }
    $Z.BytesGelesen += [long]$inh.Laenge
    if ($inh.IstBinaer) {
        if ([string]::Equals($a, 'GitHook', $o)) {
            $D = Get-ProjektDateiKontext -Z $Z -E $E -Inhalt $inh
            Find-ProjektGitHook -D $D -Z $Z -Binaer
            Get-ProjektFundeAusgabe -Z $Z -D $D
        } elseif ([string]::Equals($a, 'PythonPth', $o)) {
            try { $inh.Text = $Mu.Utf8Streng.GetString($inh.Bytes, 0, [int]$inh.Laenge); $inh.Kodierung = 'UTF8' }
            catch { $inh.Text = $Mu.Ansi.GetString($inh.Bytes, 0, [int]$inh.Laenge); $inh.Kodierung = 'ANSI' }
            $D = Get-ProjektDateiKontext -Z $Z -E $E -Inhalt $inh
            Find-ProjektPth -D $D -Z $Z -Binaer
            if ($D.Roh.Count -gt 0) { Get-ProjektFundeAusgabe -Z $Z -D $D }
        }
        return
    }
    $t = [string]$inh.Text
    if ($t.Length -eq 0) { return }
    $D = Get-ProjektDateiKontext -Z $Z -E $E -Inhalt $inh
    $gruppe = 'Allgemein'
    $gx = $null
    if (-not [string]::IsNullOrEmpty([string]$D.Endung) -and $Mu.Gruppen.TryGetValue([string]$D.Endung, [ref]$gx) -and $null -ne $gx) { $gruppe = [string]$gx }
    $D.Gruppe = $gruppe
    $kod = [string]$inh.Kodierung
    $nurAscii = (([string]::Equals($kod, 'UTF8', $o) -and [long]$inh.Laenge -eq $t.Length) -or ([string]::Equals($kod, 'UTF8BOM', $o) -and ([long]$inh.Laenge - 3) -eq $t.Length))
    $unsichtbar = (-not $nurAscii -and $t.IndexOfAny($Mu.UnsichtbarZeichen) -ge 0)
    $polster = $false
    if (-not ([string]::Equals($a, 'NurUnsichtbar', $o) -or [string]::Equals($a, 'Html', $o))) {
        $polster = (($t.IndexOf([char]9) -ge 0 -or $t.IndexOf($Mu.PolsterLeer, $o) -ge 0) -and $Mu.Polster.IsMatch($t))
    }
    $allgemein = $true
    $verweise = $true
    if ([string]::Equals($a, 'Quelltext', $o)) {
        if ([string]::Equals([string]$D.Endung, '.cs', $o)) { Find-ProjektUnity -D $D }
    } elseif ([string]::Equals($a, 'NurUnsichtbar', $o)) {
        $allgemein = $false; $verweise = $false
    } elseif ([string]::Equals($a, 'Html', $o)) {
        $allgemein = $false; $unsichtbar = $false
    } elseif ([string]::Equals($a, 'Skript', $o)) {
        if ($polster) { Find-ProjektPolsterFunde -D $D -Gruppe $gruppe }
        Find-ProjektKodiert -D $D -Gruppe $gruppe
        Find-ProjektSkript -D $D -Z $Z
        $polster = $false
    } elseif ([string]::Equals($a, 'Python', $o) -or [string]::Equals($a, 'PythonAuto', $o)) {
        if ($polster) { Find-ProjektPolsterFunde -D $D -Gruppe $gruppe }
        Find-ProjektPython -D $D -Z $Z
        $polster = $false
    } elseif ([string]::Equals($a, 'Requirements', $o)) { Find-ProjektRequirements -D $D; $allgemein = $false; $verweise = $false }
    elseif ([string]::Equals($a, 'MsBuild', $o)) {
        if ([string]::Equals([string]$D.Endung, '.vcxproj', $o) -and (Test-ProjektTreiberProjekt -D $D)) { [void]$Z.TreiberOrdner.Add([string]$D.Info.DirectoryName) }
        Find-ProjektMsBuild -D $D -Z $Z
    }
    elseif ([string]::Equals($a, 'VsCode', $o) -or [string]::Equals($a, 'VsCodeWorkspace', $o)) { Find-ProjektVsCode -D $D -Z $Z }
    elseif ([string]::Equals($a, 'PaketJson', $o) -or [string]::Equals($a, 'Composer', $o) -or [string]::Equals($a, 'NodeModulPaket', $o)) {
        Find-ProjektPaket -D $D -Z $Z
        if ([string]::Equals($a, 'NodeModulPaket', $o)) { $allgemein = $false }
    }
    elseif ([string]::Equals($a, 'BindingGyp', $o)) { Find-ProjektBindingGyp -D $D -Z $Z; $allgemein = $false }
    elseif ([string]::Equals($a, 'PyProject', $o)) { Find-ProjektPyProject -D $D -Z $Z }
    elseif ([string]::Equals($a, 'CMake', $o)) { Find-ProjektCMake -D $D -Z $Z }
    elseif ([string]::Equals($a, 'Make', $o) -or [string]::Equals($a, 'Gradle', $o) -or [string]::Equals($a, 'BuildRs', $o)) { Find-ProjektBuildSkript -D $D -Z $Z }
    elseif ([string]::Equals($a, 'Unreal', $o)) { Find-ProjektUnreal -D $D -Z $Z }
    elseif ([string]::Equals($a, 'GitKonfig', $o)) { Find-ProjektGitKonfig -D $D -Z $Z }
    elseif ([string]::Equals($a, 'GitHook', $o)) { Find-ProjektGitHook -D $D -Z $Z; $allgemein = $false }
    elseif ([string]::Equals($a, 'GitAttribute', $o)) { Find-ProjektGitAttribute -D $D }
    elseif ([string]::Equals($a, 'GitModule', $o)) { Find-ProjektGitModule -D $D }
    elseif ([string]::Equals($a, 'VsStart', $o)) { Find-ProjektVsStart -D $D -Z $Z }
    elseif ([string]::Equals($a, 'PythonPth', $o)) { Find-ProjektPth -D $D -Z $Z }
    elseif ([string]::Equals($a, 'HuskyHook', $o)) { Find-ProjektHuskyHook -D $D -Z $Z }
    elseif ([string]::Equals($a, 'Maven', $o)) { Find-ProjektMaven -D $D -Z $Z }
    elseif ([string]::Equals($a, 'NuGetKonfig', $o)) { Find-ProjektNuGetKonfig -D $D -Z $Z }
    elseif ([string]::Equals($a, 'NpmKonfig', $o)) { Find-ProjektNpmKonfig -D $D -Z $Z }
    elseif ([string]::Equals($a, 'YarnKonfig', $o)) { Find-ProjektYarnKonfig -D $D -Z $Z }
    if ($allgemein) {
        if ($polster) { Find-ProjektPolsterFunde -D $D -Gruppe $gruppe }
        if (-not [string]::Equals($a, 'Skript', $o) -and $t.Length -ge 64) { Find-ProjektKodiert -D $D -Gruppe $gruppe }
    }
    if ($verweise -and ([string]::Equals($a, 'MsBuild', $o) -or $Mu.VerweisGruppen.Contains($gruppe) -or $Mu.HtmlEndungen.Contains([string]$D.Endung) -or [string]::Equals([string]$D.Endung, '.sh', $o))) {
        Find-ProjektVerweise -Z $Z -D $D
    }
    if ($unsichtbar) { Find-ProjektUnsichtbar -D $D }
    if (-not $nurAscii -and ($t.IndexOf([char]0xDB40) -ge 0 -or $t.IndexOfAny($Mu.VariantenZeichen) -ge 0)) { Find-ProjektUnsichtbarDaten -D $D }
    if ($D.Roh.Count -gt 0) { Get-ProjektFundeAusgabe -Z $Z -D $D }
}

function Get-ProjektFundSchwere {
    param([Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][hashtable]$R)
    $schwere = [string]$R.Schwere
    if (-not [string]::IsNullOrEmpty([string]$D.GeladenVon) -and [int]$D.Zuschlag -ne 0 -and (Get-WaechterSchwereRang $schwere) -gt (Get-WaechterSchwereRang 'Info')) {
        $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen ([int]$D.Zuschlag) -Minimum 'Info'
    }
    $forschung = ([bool]$D.Forschung -and (Get-WaechterSchwereRang $schwere) -gt 2 -and [Array]::IndexOf([string[]]@($R.Indikatoren), 'mehrdeutiger-name') -lt 0)
    if ($forschung) { $schwere = 'Mittel' }
    return @{ Schwere = $schwere; Forschung = $forschung }
}

function Get-ProjektFund {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$D, [Parameter(Mandatory = $true)][hashtable]$R)
    $sw = Get-ProjektFundSchwere -D $D -R $R
    $schwere = [string]$sw.Schwere
    $beschr = [string]$R.Beschreibung
    $von = [string]$D.GeladenVon
    if (-not [string]::IsNullOrEmpty($von)) {
        $eigen = ''
        try { $eigen = [string]$D.Info.Extension } catch { $eigen = '' }
        if ($D.Auto) { $beschr += ' Diese Datei startet automatisch (beim Oeffnen, Bauen oder Installieren): ' + $von + ' laedt oder startet sie.' }
        else { $beschr += ' ' + $von + ' laedt oder startet diese Datei.' }
        if (-not [string]::Equals($eigen, [string]$D.Endung, [System.StringComparison]::OrdinalIgnoreCase)) {
            $endungText = $eigen; if ([string]::IsNullOrEmpty($endungText)) { $endungText = '(keine)' }
            $beschr += ' Ihre Endung ' + (ConvertTo-WaechterAnzeigeText $endungText) + ' passt nicht dazu, wie sie verwendet wird (als ' + $D.Endung + ').'
        }
    }
    if ($sw.Forschung) { $beschr = $beschr + ' ' + $script:ProjektForschungHinweis }
    $daten = Get-ProjektDaten -D $D -Zusatz $R.Daten
    if (-not [string]::IsNullOrEmpty($von)) { $daten.GeladenVon = $von; $daten.GeladenAls = [string]$D.Endung }
    $f = New-WaechterFund -Modul 'Projekte' -Kategorie $R.Kategorie -Schwere $schwere -Titel $R.Titel -Beschreibung $beschr -Ort $D.Pfad `
        -Wert $R.Wert -Empfehlung $R.Empfehlung -Aktion $R.Aktion -Name $R.Name -Zeile $R.Zeile -Indikatoren $R.Indikatoren -Punkte ([int]$R.Punkte) -Daten $daten
    $Z.Funde.Add($f)
    $Z.FundeGesamt++
}

function Get-ProjektFundeAusgabe {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$D)
    if ($D.Roh.Count -eq 0) { return }
    $Z.UhrMelden.Start()
    try { Get-ProjektFundeAusgabeIntern -Z $Z -D $D } finally { $Z.UhrMelden.Stop() }
}

function Get-ProjektFundeAusgabeIntern {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [Parameter(Mandatory = $true)][hashtable]$D)
    $K = $Z.Kontext
    $sortiert = [System.Collections.Generic.List[object]]::new()
    foreach ($r in $D.Roh) {
        $zr = 0; if ($null -ne $r.Zeile) { $zr = [int]$r.Zeile }
        $pos = $sortiert.Count
        while ($pos -gt 0) {
            $v = $sortiert[$pos - 1]
            $zv = 0; if ($null -ne $v.Zeile) { $zv = [int]$v.Zeile }
            if ($v.Rang -gt $r.Rang -or ($v.Rang -eq $r.Rang -and $zv -le $zr)) { break }
            $pos--
        }
        $sortiert.Insert($pos, $r)
    }
    $offen = [System.Collections.Generic.List[object]]::new()
    $schweren = [System.Collections.Generic.List[string]]::new()
    foreach ($r in $sortiert) {
        $s = [string](Get-ProjektFundSchwere -D $D -R $r).Schwere
        if (Test-WaechterGemeldet -Kontext $K -Art Datei -Schluessel $D.Pfad -Schwere $s) { continue }
        $offen.Add($r); $schweren.Add($s)
    }
    if ($offen.Count -eq 0) { $D.Roh.Clear(); return }
    $anzahl = 0
    while ($anzahl -lt $offen.Count) {
        if ($anzahl -ge $script:ProjektMaxFundeJeDatei) { break }
        if ($Z.FundeGesamt -ge $script:ProjektMaxFundeGesamt) { $Z.Ende = $true; $Z.LimitErreicht = $true; break }
        Get-ProjektFund -Z $Z -D $D -R $offen[$anzahl]
        [void](Register-WaechterGemeldet -Kontext $K -Art Datei -Schluessel $D.Pfad -Schwere $schweren[$anzahl])
        $anzahl++
    }
    if ($anzahl -gt 0) { [void]$Z.EigeneOrte.Add([string]$D.Pfad) }
    if ($anzahl -lt $offen.Count -and -not $Z.Ende) {
        if ($Z.FundeGesamt -ge $script:ProjektMaxFundeGesamt) { $Z.Ende = $true; $Z.LimitErreicht = $true; return }
        $zeilen = [System.Collections.Generic.List[string]]::new()
        $erste = $null
        for ($j = $anzahl; $j -lt $offen.Count; $j++) {
            $x = $offen[$j]
            if ($null -ne $x.Zeile) {
                if ($null -eq $erste) { $erste = [int]$x.Zeile }
                if ($zeilen.Count -lt 20 -and -not $zeilen.Contains([string]$x.Zeile)) { $zeilen.Add([string]$x.Zeile) }
            }
        }
        $rest = $offen.Count - $anzahl
        $beschr = 'In dieser Datei gibt es ' + $rest + ' weitere auffaellige Stelle(n)'
        if ($zeilen.Count -gt 0) { $beschr += ' (Zeile ' + ($zeilen -join ', ') + ')' }
        $beschr += ', die nicht einzeln gemeldet werden. Die wichtigsten Stellen stehen in den anderen Funden zu dieser Datei.'
        $sammel = @{
            Kategorie = $offen[$anzahl].Kategorie; Schwere = $offen[$anzahl].Schwere; Titel = 'Weitere auffaellige Stellen in dieser Datei'
            Beschreibung = $beschr; Wert = $null; Empfehlung = 'Die ganze Datei pruefen. Nach dem Bereinigen der gemeldeten Stellen erneut scannen.'
            Aktion = $null; Name = 'Weitere Stellen'; Zeile = $erste; Indikatoren = [string[]]@('weitere-stellen'); Punkte = 0; Daten = $null
        }
        Get-ProjektFund -Z $Z -D $D -R $sammel
        [void](Register-WaechterGemeldet -Kontext $K -Art Datei -Schluessel $D.Pfad -Schwere ([string](Get-ProjektFundSchwere -D $D -R $sammel).Schwere))
        [void]$Z.EigeneOrte.Add([string]$D.Pfad)
    }
}

function Get-ProjektHinweis {
    param([Parameter(Mandatory = $true)][hashtable]$Z, [string]$Kategorie = 'Scan-Hinweis', [string]$Ort, [string]$Name, [string]$Titel, [string]$Beschreibung,
        [string]$Empfehlung, [string]$Indikator)
    $f = New-WaechterFund -Modul 'Projekte' -Kategorie $Kategorie -Schwere 'Info' -Titel $Titel -Beschreibung $Beschreibung -Ort $Ort -Name $Name `
        -Empfehlung $Empfehlung -Indikatoren @($Indikator) -Daten @{ Quelle = 'Projektscan' }
    $Z.Funde.Add($f)
}

function Find-ProjektAbschluss {
    param([Parameter(Mandatory = $true)][hashtable]$Z)
    foreach ($r in $Z.Wurzeln) {
        $rest = 0
        if ($Z.ProgrammRest.ContainsKey($r.Pfad)) { $rest = [int]$Z.ProgrammRest[$r.Pfad] }
        if ($rest -gt 0) {
            Get-ProjektHinweis -Z $Z -Kategorie 'Binaerdatei' -Ort $r.Pfad -Name 'Unsignierte Programme' -Titel 'Weitere unsignierte Programme im Projektordner' `
                -Beschreibung ('In diesem Ordner liegen ' + $rest + ' weitere Programmdateien ohne digitale Signatur. Bei selbst gebauten oder kleinen Werkzeugen ist das normal; sie werden deshalb nicht einzeln aufgefuehrt.') `
                -Empfehlung 'Nur Programme starten, deren Herkunft du kennst.' -Indikator 'programm-unsigniert'
        }
        $offen = $r.Gesamt - $r.Geprueft
        if (-not $r.Abgebrochen -and $offen -le 0) { continue }
        $grenze = [string]$Z.Budget + ' s'
        $text = $null
        if ([string]::Equals([string]$r.Grund, 'MaxDateien', [System.StringComparison]::Ordinal)) {
            $text = 'Der Projektscan von ' + $r.Pfad + ' wurde nach ' + $r.Geprueft + ' Dateien abgebrochen, weil der Ordner mehr als ' + $script:ProjektMaxDateien + ' passende Dateien enthaelt. Bitte kleinere Projektordner einzeln pruefen.'
        } elseif ($r.Abgebrochen) {
            $text = 'Der Projektscan von ' + $r.Pfad + ' wurde wegen des Zeitlimits (' + $grenze + ') nach ' + $r.Geprueft + ' Dateien abgebrochen (die Dateisuche war noch nicht fertig) - fuer eine vollstaendige Pruefung den Projektscan (Menue 2) nutzen.'
        } else {
            $text = 'Der Projektscan von ' + $r.Pfad + ' wurde wegen des Zeitlimits (' + $grenze + ') nach ' + $r.Geprueft + ' von ' + $r.Gesamt + ' Dateien abgebrochen - fuer eine vollstaendige Pruefung den Projektscan (Menue 2) nutzen.'
        }
        if ($Z.LimitErreicht -and -not $Z.ZeitAbbruch -and -not $r.Abgebrochen) { continue }
        Get-ProjektHinweis -Z $Z -Ort $r.Pfad -Name 'Unvollstaendig' -Titel 'Projektscan nicht vollstaendig' -Beschreibung $text `
            -Empfehlung 'Den Projektscan fuer diesen Ordner ohne Zeitlimit starten (Menue 2 bzw. -Modus ProjektScan).' -Indikator 'scan-unvollstaendig'
    }
    if ($Z.NurOnline -gt 0) { Write-WaechterStatus -Typ Info ([string]$Z.NurOnline + ' Dateien liegen nur online und wurden nicht geprueft.') }
    if ($Z.MassenOrdner -gt 0) {
        if ($Z.Schnell) { Write-WaechterStatus -Typ Info ([string]$Z.MassenOrdner + ' Ordner nur gezielt geprueft (Schnellscan, Binaerdateien nicht geprueft).') }
        else { Write-WaechterStatus -Typ Info ([string]$Z.MassenOrdner + ' Ordner gezielt geprueft (node_modules, packages, Build-Ausgaben).') }
    }
    if ($Z.LimitErreicht) {
        Get-ProjektHinweis -Z $Z -Ort 'Projekte' -Name 'Fundgrenze' -Titel 'Zu viele Funde - Projektscan beendet' `
            -Beschreibung ('Der Projektscan hat nach ' + $script:ProjektMaxFundeGesamt + ' Funden aufgehoert. Weitere Dateien wurden nicht mehr geprueft. Das deutet auf sehr viele auffaellige Dateien hin (z. B. eine Sammlung von Werkzeugen oder Proben).') `
            -Empfehlung 'Die gemeldeten Funde bearbeiten und danach einzelne Projektordner gezielt erneut pruefen.' -Indikator 'fundgrenze'
    }
}

function Invoke-WaechterProjekte {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    Write-WaechterStatus -Typ Fortschritt -Text 'Projektdateien suchen' -Prozent 0
    $null = Get-ProjektMuster
    $Z = Get-ProjektZustand -Kontext $Kontext
    try {
        $cache = $Kontext.Cache
        if ($null -ne $cache) { $cache['Projekte.Referenzen'] = $Z.Referenzen }
    } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'Referenzen fuer Bibliotheken' -Fehler $_ }
    $t0 = $Z.Uhr.Elapsed.TotalSeconds
    $null = Invoke-WaechterPruefung -Pruefung 'C0 Projektdateien suchen' -Block { Find-ProjektDateiListe -Z $Z }
    $Z.ZeitAufzaehlung = $Z.Uhr.Elapsed.TotalSeconds - $t0
    Write-WaechterStatus -Typ Detail ('Dateisuche: ' + [Math]::Round($Z.ZeitAufzaehlung, 1) + ' s')
    $null = Invoke-WaechterPruefung -Pruefung 'C0 Vorlesen starten' -Block { Start-ProjektVorlesen -Z $Z }
    try {
        foreach ($phase in $script:ProjektPhasen) {
            if ($Z.Ende) { break }
            $anzahl = $Z.Phasen[$phase.Name].Count
            if ($anzahl -eq 0) { continue }
            $beginn = $Z.Uhr.Elapsed.TotalSeconds
            $null = Invoke-WaechterPruefung -Pruefung $phase.Name -Block { Find-ProjektPhase -Z $Z -Phase $phase.Name }
            $dauer = $Z.Uhr.Elapsed.TotalSeconds - $beginn
            $Z.PhasenZeit[$phase.Name] = $dauer
            Write-WaechterStatus -Typ Detail ($phase.Name + ': ' + $anzahl + ' Dateien, ' + [Math]::Round($dauer, 1) + ' s')
        }
    } finally { Stop-ProjektVorlesen -Z $Z }
    if (-not $Z.Ende -and $Z.Geladen.Count -gt 0) {
        $beginn = $Z.Uhr.Elapsed.TotalSeconds
        $null = Invoke-WaechterPruefung -Pruefung 'C0 Geladene Dateien' -Block { Find-ProjektPhase -Z $Z -Phase 'C0 Geladene Dateien' -Liste $Z.Geladen }
        $dauer = $Z.Uhr.Elapsed.TotalSeconds - $beginn
        $Z.PhasenZeit['C0 Geladene Dateien'] = $dauer
        Write-WaechterStatus -Typ Detail ('C0 Geladene Dateien: ' + $Z.Geladen.Count + ' Dateien, ' + [Math]::Round($dauer, 1) + ' s')
    }
    $null = Invoke-WaechterPruefung -Pruefung 'C0 Dateinamen' -Block { Find-ProjektNamen -Z $Z }
    $null = Invoke-WaechterPruefung -Pruefung 'C0 Abschluss' -Block { Find-ProjektAbschluss -Z $Z }
    Write-WaechterStatus -Typ Fortschritt -Text 'Projektpruefung fertig' -Prozent 100
    $gesamt = $Z.Uhr.Elapsed.TotalSeconds
    $lesen = $Z.UhrLesen.Elapsed.TotalSeconds
    $melden = $Z.UhrMelden.Elapsed.TotalSeconds
    $script:ProjektLetzteMessung = [pscustomobject]@{
        Ordner = $Z.Ordner; Dateien = $Z.Gesamt; Geprueft = $Z.Geprueft; MBGelesen = [Math]::Round($Z.BytesGelesen / 1MB, 1)
        Aufzaehlung = [Math]::Round($Z.ZeitAufzaehlung, 2); Lesen = [Math]::Round($lesen, 2); Melden = [Math]::Round($melden, 2)
        Pruefen = [Math]::Round([Math]::Max(0.0, $gesamt - $Z.ZeitAufzaehlung - $lesen - $melden), 2); Gesamt = [Math]::Round($gesamt, 2)
        Phasen = $Z.PhasenZeit; MassenOrdner = $Z.MassenOrdner; NurOnline = $Z.NurOnline; Links = $Z.Links; Geladen = $Z.Geladen.Count
        Namen = $Z.Namen.Count; Funde = $Z.Funde.Count; Fehler = $Z.Fehler; ZuGross = $Z.ZuGross
        Vorleser = $Z.Vorleser; VorlesenDateien = $Z.VorlesenDateien; VorlesenFehler = $Z.VorlesenFehler; VorlesenOffen = $Z.VorlesenOffen
    }
    Write-WaechterStatus -Typ Detail ('Projektscan: ' + $Z.Geprueft + ' von ' + $Z.Gesamt + ' Dateien geprueft (' + $script:ProjektLetzteMessung.MBGelesen + ' MB gelesen, ' + $Z.Ordner + ' Ordner), ' + $Z.Funde.Count + ' Funde, ' + [Math]::Round($gesamt, 1) + ' s (Aufzaehlung ' + [Math]::Round($Z.ZeitAufzaehlung, 1) + ' s, Lesen ' + [Math]::Round($lesen, 1) + ' s, Melden ' + [Math]::Round($melden, 1) + ' s; zu gross: ' + $Z.ZuGross + ', unlesbar: ' + $Z.Unlesbar + ', Fehler: ' + $Z.Fehler + ', nur online: ' + $Z.NurOnline + ', Links: ' + $Z.Links + ', geladen: ' + $Z.Geladen.Count + ')')
    return $Z.Funde.ToArray()
}

function Get-ProjektBereinigungErgebnis {
    param([string]$Ergebnis, [string]$Text, [AllowNull()][string]$Sicherung, [AllowNull()][string]$SicherungsId, [AllowNull()][string]$Pfad)
    return [pscustomobject]@{ Ergebnis = $Ergebnis; Text = $Text; Sicherung = $Sicherung; SicherungsId = $SicherungsId; Pfad = $Pfad }
}

function Get-ProjektKontextWert {
    param([AllowNull()][object]$Kontext, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Kontext) { return $null }
    try {
        if ($Kontext -is [System.Collections.IDictionary]) { if ($Kontext.Contains($Name)) { return $Kontext[$Name] }; return $null }
        $eig = $Kontext.PSObject.Properties[$Name]
        if ($null -ne $eig) { return $eig.Value }
    } catch { return $null }
    return $null
}

function Get-ProjektSystemOrdner {
    $liste = [System.Collections.Generic.List[string]]::new()
    $quellen = [System.Collections.Generic.List[string]]::new()
    $ohnePruefung = [Environment+SpecialFolderOption]::DoNotVerify
    foreach ($ordner in @([Environment+SpecialFolder]::Windows, [Environment+SpecialFolder]::ProgramFiles, [Environment+SpecialFolder]::ProgramFilesX86)) {
        try { $quellen.Add([string][Environment]::GetFolderPath($ordner, $ohnePruefung)) }
        catch { Write-WaechterElementFehler -Kontext $null -Pruefung 'Systemordner bestimmen' -Fehler $_ }
    }
    $umgebung = $null
    try { $umgebung = Get-WaechterSystemUmgebung }
    catch { if (Test-WaechterZeitlimitFehler $_) { throw }; Write-WaechterElementFehler -Kontext $null -Pruefung 'Systemordner bestimmen' -Fehler $_ }
    if ($null -ne $umgebung) {
        foreach ($v in @('SystemRoot', 'windir', 'ProgramFiles', 'ProgramFiles(x86)', 'ProgramW6432')) {
            $w = $null
            if ($umgebung.Werte.TryGetValue($v, [ref]$w)) { $quellen.Add([string]$w) }
        }
    }
    foreach ($q in $quellen) {
        if ([string]::IsNullOrWhiteSpace($q)) { continue }
        $n = $null
        try { $n = [System.IO.Path]::GetFullPath($q).TrimEnd('\') }
        catch { Write-WaechterElementFehler -Kontext $null -Pruefung 'Systemordner bestimmen' -Fehler ($q + ': ' + $_.Exception.Message); continue }
        if ($n.Length -lt 4) { continue }
        if (-not $liste.Contains($n)) { $liste.Add($n) }
    }
    if ($liste.Count -eq 0) { $liste.Add('C:\Windows'); $liste.Add('C:\Program Files'); $liste.Add('C:\Program Files (x86)') }
    return ,$liste
}

function Get-ProjektSichererPfad {
    param([AllowNull()][string]$Pfad)
    $erg = @{ Pfad = $null; Ergebnis = 'fehler'; Text = $null }
    if ([string]::IsNullOrWhiteSpace($Pfad)) { $erg.Text = 'Kein Dateipfad angegeben.'; return $erg }
    $o = [System.StringComparison]::Ordinal
    $roh = $Pfad.Trim($script:WaechterAsciiLeerraum).Trim([char]34)
    if (Test-WaechterNetzwerkPfad $roh) { $erg.Text = 'Dateien im Netzwerk werden nicht bereinigt (' + $script:WaechterNetzwerkPfadGrund + '): ' + $roh; return $erg }
    $n = $roh.Replace([char]'/', [char]'\')
    if ($n.StartsWith('\\', $o) -or $n.StartsWith('\??\', $o) -or $script:WaechterNtPraefixRegex.IsMatch($n) -or $n.StartsWith('\Device\', [System.StringComparison]::OrdinalIgnoreCase)) {
        $erg.Text = 'Geraetepfade (\\?\ und \\.\) werden aus Sicherheitsgruenden nicht bereinigt: ' + $roh; return $erg
    }
    if ([System.Text.RegularExpressions.Regex]::IsMatch($n, '~\d', [System.Text.RegularExpressions.RegexOptions]::None, $script:WaechterRegexZeitlimit)) { $erg.Text = 'Kurze 8.3-Pfadnamen werden aus Sicherheitsgruenden nicht angenommen: ' + $roh; return $erg }
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($n)) { $erg.Text = 'Kein lokaler, absoluter Dateipfad: ' + $roh; return $erg }
    if ($n.IndexOf([char]':', 2) -ge 0) { $erg.Text = 'Alternative Datenstroeme werden nicht bereinigt: ' + $roh; return $erg }
    $pr = Get-WaechterNetzwerkPruefung -Pfad $n
    if (-not $pr.Ok) { $erg.Text = 'Datei wird nicht bereinigt (' + [string]$pr.Grund + '): ' + $roh; return $erg }
    $voll = [string]$pr.Normiert
    if ([string]::IsNullOrEmpty($voll)) { $erg.Text = 'Kein lokaler, absoluter Dateipfad: ' + $roh; return $erg }
    foreach ($s in (Get-ProjektSystemOrdner)) {
        if ($voll.StartsWith($s + '\', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($voll, $s, [System.StringComparison]::OrdinalIgnoreCase)) {
            $erg.Text = 'Dateien unter ' + $s + ' werden nie bereinigt (dort liegen keine Projekte): ' + $voll
            return $erg
        }
    }
    $ziel = ConvertTo-WaechterSicheresZiel $voll
    if ($null -eq $ziel -or -not [string]::Equals($ziel, $voll, $o)) { $erg.Text = 'Der Pfad ist als Ziel einer Aenderung nicht zulaessig (unzulaessige oder mehrdeutige Zeichen): ' + $voll; return $erg }
    $erg.Ergebnis = 'uebersprungen'
    if ($pr.NurOnline) { $erg.Text = 'Die Datei liegt nur online und wird nicht geoeffnet (' + $script:WaechterNurOnlineGrund + '): ' + $voll; return $erg }
    if (-not $pr.Existiert) { $erg.Text = 'Datei nicht gefunden: ' + $voll; return $erg }
    if (Test-WaechterAusgeschlossen -Pfad $voll) { $erg.Text = 'Der Pfad ist ausgeschlossen (eigene Dateien, Berichte oder Quarantaene): ' + $voll; return $erg }
    $umleitung = Get-WaechterUmleitung -Pfad $voll
    if ($null -ne $umleitung) { $erg.Text = 'Im Pfad liegt eine Umleitung (Junction oder symbolischer Link): ' + $umleitung + '. Aus Sicherheitsgruenden nichts geaendert.'; return $erg }
    $attr = $null
    try { $attr = Get-WaechterPfadAttribute -Pfad $voll }
    catch { $erg.Text = 'Dateiattribute nicht lesbar: ' + $voll + ' (' + $_.Exception.Message + ')'; return $erg }
    if ($null -eq $attr) { $erg.Text = 'Datei nicht gefunden: ' + $voll; return $erg }
    $a = [int]$attr
    if (($a -band 0x10) -ne 0) { $erg.Text = 'Der Pfad ist ein Ordner, keine Datei: ' + $voll; return $erg }
    if (($a -band 0x400) -ne 0) { $erg.Text = 'Die Datei ist ein Link (Reparse-Point) und wird aus Sicherheitsgruenden nicht geaendert: ' + $voll; return $erg }
    if (Test-WaechterNurOnline $a) { $erg.Text = 'Die Datei liegt nur online und wird nicht geoeffnet (' + $script:WaechterNurOnlineGrund + '): ' + $voll; return $erg }
    $erg.Pfad = $voll; $erg.Ergebnis = $null
    return $erg
}

function Get-ProjektBytesAusText {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][string]$Kodierung)
    $enc = $null; $bom = $null
    if ([string]::Equals($Kodierung, 'UTF8BOM', [System.StringComparison]::OrdinalIgnoreCase)) { $enc = New-Object System.Text.UTF8Encoding($false); $bom = [byte[]]@(0xEF, 0xBB, 0xBF) }
    elseif ([string]::Equals($Kodierung, 'UTF8', [System.StringComparison]::OrdinalIgnoreCase)) { $enc = New-Object System.Text.UTF8Encoding($false) }
    elseif ([string]::Equals($Kodierung, 'UTF16LE', [System.StringComparison]::OrdinalIgnoreCase)) { $enc = New-Object System.Text.UnicodeEncoding($false, $false); $bom = [byte[]]@(0xFF, 0xFE) }
    elseif ([string]::Equals($Kodierung, 'UTF16BE', [System.StringComparison]::OrdinalIgnoreCase)) { $enc = New-Object System.Text.UnicodeEncoding($true, $false); $bom = [byte[]]@(0xFE, 0xFF) }
    elseif ([string]::Equals($Kodierung, 'ANSI', [System.StringComparison]::OrdinalIgnoreCase)) { $enc = [System.Text.Encoding]::GetEncoding(1252) }
    else { throw ('Unbekannte Kodierung: ' + $Kodierung) }
    $daten = $enc.GetBytes($Text)
    if ($null -eq $bom) { return ,$daten }
    $alle = [byte[]]::new($bom.Length + $daten.Length)
    [Array]::Copy($bom, 0, $alle, 0, $bom.Length)
    [Array]::Copy($daten, 0, $alle, $bom.Length, $daten.Length)
    return ,$alle
}

function Get-ProjektAusschnittPasst {
    param([AllowNull()][string]$Ist, [AllowNull()][string]$Soll)
    if ($null -eq $Ist) { $Ist = '' }
    if ($null -eq $Soll) { $Soll = '' }
    if ([string]::Equals($Ist, $Soll, [System.StringComparison]::Ordinal)) { return $true }
    return ($Soll.Length -ge $script:ProjektMaxAusschnitt -and $Ist.Length -gt $Soll.Length -and $Ist.StartsWith($Soll, [System.StringComparison]::Ordinal))
}

function Get-ProjektTextMitAenderungen {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][System.Collections.Generic.List[object]]$Aenderungen)
    $sb = New-Object System.Text.StringBuilder ($Text.Length)
    $pos = 0
    foreach ($a in $Aenderungen) {
        if ($a.S -lt $pos -or $a.E -lt $a.S -or $a.E -gt $Text.Length) { throw 'Ueberlappende oder ungueltige Aenderung.' }
        [void]$sb.Append($Text, $pos, $a.S - $pos)
        [void]$sb.Append([string]$a.T)
        $pos = $a.E
    }
    [void]$sb.Append($Text, $pos, $Text.Length - $pos)
    return $sb.ToString()
}

function Get-ProjektZeileGanz {
    param([Parameter(Mandatory = $true)][hashtable]$D, [int]$S, [int]$E)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $t = [string]$D.Text
    $starts = Get-ProjektZeilenStarts -D $D
    $zs = $starts[(Get-ProjektZeileAusIndex -D $D -Index $S) - 1]
    $le = $t.IndexOfAny([char[]]@([char]13, [char]10), $E)
    if ($le -lt 0) { $le = $t.Length }
    $vor = $t.Substring($zs, $S - $zs).Trim($script:WaechterAsciiLeerraum)
    $nach = $t.Substring($E, $le - $E).Trim($script:WaechterAsciiLeerraum)
    if (($vor.Length -gt 0 -and $Mu.ScheinbarLeer.IsMatch($vor)) -or ($nach.Length -gt 0 -and $Mu.ScheinbarLeer.IsMatch($nach))) { return $null }
    if ($vor.Length -ne 0 -or $nach.Length -ne 0) { return @($S, $E) }
    $ende = $le
    if ($ende -lt $t.Length) {
        if ($t[$ende] -eq [char]13 -and ($ende + 1) -lt $t.Length -and $t[$ende + 1] -eq [char]10) { $ende += 2 } else { $ende += 1 }
    }
    return @($zs, $ende)
}

function Get-ProjektPlanZeilen {
    param([hashtable]$D, [hashtable]$Details, [string]$Modus, [int]$Zeile, [AllowNull()][string]$Ausschnitt)
    $Mu = $script:ProjektMuster; if ($null -eq $Mu) { $Mu = Get-ProjektMuster }
    $erg = @{ Neu = $null; Von = 0; Bis = 0; Fehler = $null; Ergebnis = 'fehler'; Stelle = $null }
    $zeilen = [System.Collections.Generic.SortedSet[int]]::new()
    try { foreach ($z in @($Details['Zeilen'])) { [void]$zeilen.Add([int]$z) } } catch { $erg.Fehler = 'Details.Zeilen ist keine Liste von Zeilennummern.'; return $erg }
    if ($zeilen.Count -eq 0 -or $zeilen.Count -gt $script:ProjektMaxZeilenJeAktion) { $erg.Fehler = 'Details.Zeilen ist leer oder zu lang.'; return $erg }
    $starts = Get-ProjektZeilenStarts -D $D
    $erg.Ergebnis = 'uebersprungen'
    if ($zeilen.Min -lt 1 -or $zeilen.Max -gt $starts.Count) { $erg.Fehler = 'Die angegebenen Zeilen gibt es in der Datei nicht - bitte neu scannen.'; return $erg }
    if (-not $zeilen.Contains($Zeile)) { $erg.Fehler = 'Details.Zeile gehoert nicht zu Details.Zeilen - die Fundstelle passt nicht.'; return $erg }
    if (-not (Get-ProjektAusschnittPasst -Ist (Get-ProjektZeilenText -D $D -Zeile $Zeile) -Soll $Ausschnitt)) { $erg.Fehler = 'Die Fundstelle (Zeile/Ausschnitt) passt nicht zur Datei - bitte neu scannen.'; return $erg }
    $t = [string]$D.Text
    $aend = [System.Collections.Generic.List[object]]::new()
    if ([string]::Equals($Modus, 'ZeilenEntfernen', [System.StringComparison]::OrdinalIgnoreCase)) {
        foreach ($z in $zeilen) {
            $a = $starts[$z - 1]
            $e = $t.Length; if ($z -lt $starts.Count) { $e = $starts[$z] }
            if ($e -gt $a) { $aend.Add(@{ S = $a; E = $e; T = '' }) }
        }
    } elseif ([string]::Equals($Modus, 'AnhangEntfernen', [System.StringComparison]::OrdinalIgnoreCase)) {
        $spalte = 0
        try { $spalte = [int]$Details['Spalte'] } catch { $spalte = 0 }
        if ($spalte -lt 1) { $erg.Ergebnis = 'fehler'; $erg.Fehler = 'Details.Spalte fehlt oder ist ungueltig.'; return $erg }
        foreach ($z in $zeilen) {
            $b = Get-ProjektZeilenBereich -D $D -Zeile $z
            $a = $b[0] + $spalte - 1
            $j = $a
            while ($j -lt $b[1] -and ($t[$j] -eq [char]' ' -or $t[$j] -eq [char]9)) { $j++ }
            $davorLeer = ($a -gt $b[0] -and ($t[$a - 1] -eq [char]' ' -or $t[$a - 1] -eq [char]9))
            if ($a -ge $b[1] -or $j -ge $b[1] -or $davorLeer -or (Get-ProjektLeerraumBreite $t.Substring($a, $j - $a)) -lt $script:ProjektPolsterBreite) {
                $erg.Fehler = 'In Zeile ' + $z + ' beginnt ab Spalte ' + $spalte + ' kein langer Leerraum mit verstecktem Text - die Fundstelle passt nicht. Bitte neu scannen.'
                return $erg
            }
            $aend.Add(@{ S = $a; E = $b[1]; T = '' })
        }
    } else {
        if ($Details.ContainsKey('Sprache')) {
            $sprache = ([string]$Details['Sprache']).Trim($script:WaechterAsciiLeerraum)
            if ($sprache.Length -gt 0 -and -not $Mu.Lex.ContainsKey($sprache)) { $erg.Ergebnis = 'fehler'; $erg.Fehler = 'Details.Sprache ist unbekannt - abgelehnt.'; return $erg }
            $D.LexFamilie = $sprache
        }
        if ($Details.ContainsKey('Datendatei')) {
            $dd = $Details['Datendatei']
            if (-not ($dd -is [bool])) { $erg.Ergebnis = 'fehler'; $erg.Fehler = 'Details.Datendatei ist kein Wahrheitswert - abgelehnt.'; return $erg }
            $D.BidiDaten = [bool]$dd
        }
        $menge = [System.Collections.Generic.HashSet[int]]::new()
        $angaben = @()
        if ($null -ne $Details['Zeichen']) { $angaben = @($Details['Zeichen']) }
        if ($angaben.Count -eq 0) { foreach ($c in $Mu.UnsichtbarZeichen) { [void]$menge.Add([int]$c) } }
        foreach ($x in $angaben) {
            $s = ([string]$x).Trim($script:WaechterAsciiLeerraum)
            $code = -1
            if ($s.Length -eq 6 -and $s.StartsWith('U+', [System.StringComparison]::OrdinalIgnoreCase)) { try { $code = [Convert]::ToInt32($s.Substring(2), 16) } catch { $code = -1 } }
            if ($code -lt 0 -or [Array]::IndexOf($Mu.UnsichtbarZeichen, [char]$code) -lt 0) {
                $erg.Ergebnis = 'fehler'; $erg.Fehler = 'Details.Zeichen enthaelt eine ungueltige Angabe oder ein sichtbares Zeichen (' + $s + ') - abgelehnt.'
                return $erg
            }
            [void]$menge.Add($code)
        }
        $angabenStellen = @()
        if ($null -ne $Details['Stellen']) { $angabenStellen = @($Details['Stellen']) }
        if ($angabenStellen.Count -eq 0) { $erg.Ergebnis = 'fehler'; $erg.Fehler = 'Details.Stellen fehlt - bitte neu scannen.'; return $erg }
        if ($angabenStellen.Count -gt $script:ProjektMaxStellenJeAktion) { $erg.Ergebnis = 'fehler'; $erg.Fehler = 'Details.Stellen ist zu lang - abgelehnt.'; return $erg }
        $regelStellen = [System.Collections.Generic.HashSet[int]]::new()
        foreach ($s in (Get-ProjektUnsichtbarStellen -D $D)) { [void]$regelStellen.Add([int]$s.I) }
        $entfernen = [System.Collections.Generic.SortedSet[int]]::new()
        $inv = [System.Globalization.CultureInfo]::InvariantCulture
        foreach ($x in $angabenStellen) {
            $s = [string]$x
            $anzeige = [string](ConvertTo-WaechterAnzeigeText (Get-WaechterKurztext $s 40))
            $m = $Mu.StelleAngabe.Match($s)
            $nr = 0; $spalte = 0; $code = -1
            if ($m.Success) {
                try {
                    $nr = [int]::Parse($m.Groups[1].Value, [System.Globalization.NumberStyles]::None, $inv)
                    $spalte = [int]::Parse($m.Groups[2].Value, [System.Globalization.NumberStyles]::None, $inv)
                    $code = [Convert]::ToInt32($m.Groups[3].Value, 16)
                } catch { $code = -1 }
            }
            $erg.Ergebnis = 'fehler'
            if ($code -lt 0) { $erg.Fehler = 'Details.Stellen enthaelt eine ungueltige Angabe (' + $anzeige + ') - abgelehnt.'; return $erg }
            if (-not $zeilen.Contains($nr)) { $erg.Fehler = 'Die Stelle ' + $anzeige + ' liegt nicht in Details.Zeilen - abgelehnt.'; return $erg }
            if (-not $menge.Contains($code)) { $erg.Fehler = 'Das Zeichen der Stelle ' + $anzeige + ' steht nicht in Details.Zeichen - abgelehnt.'; return $erg }
            $b = Get-ProjektZeilenBereich -D $D -Zeile $nr
            if ($null -eq $b -or $spalte -lt 1 -or ($b[0] + $spalte - 1) -ge $b[1]) { $erg.Fehler = 'Die Stelle ' + $anzeige + ' gibt es in der Datei nicht - abgelehnt.'; return $erg }
            $i = $b[0] + $spalte - 1
            if ([int]$t[$i] -ne $code) { $erg.Fehler = 'An der Stelle ' + $anzeige + ' steht ein anderes Zeichen - abgelehnt.'; return $erg }
            if (-not $regelStellen.Contains($i)) { $erg.Fehler = 'Die Stelle ' + $anzeige + ' ist nach den Regeln kein Fund - abgelehnt.'; return $erg }
            if (-not $entfernen.Add($i)) { $erg.Fehler = 'Die Stelle ' + $anzeige + ' steht doppelt in Details.Stellen - abgelehnt.'; return $erg }
        }
        $erg.Ergebnis = 'uebersprungen'
        foreach ($i in $entfernen) { $aend.Add(@{ S = $i; E = ($i + 1); T = '' }) }
    }
    if ($aend.Count -eq 0) { $erg.Fehler = 'An der Fundstelle gibt es nichts mehr zu entfernen.'; return $erg }
    $erg.Neu = Get-ProjektTextMitAenderungen -Text $t -Aenderungen $aend
    $erg.Von = $aend[0].S
    $erg.Bis = $aend[$aend.Count - 1].E
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($z in $zeilen) { if ($liste.Count -ge 10) { $liste.Add('...'); break }; $liste.Add([string]$z) }
    $erg.Stelle = 'Zeile ' + ($liste -join ', ')
    $erg.Ergebnis = 'ok'
    return $erg
}

function Get-ProjektPlanXml {
    param([hashtable]$D, [hashtable]$Details, [string]$Modus, [int]$Zeile, [AllowNull()][string]$Ausschnitt)
    $erg = @{ Neu = $null; Von = 0; Bis = 0; Fehler = $null; Ergebnis = 'fehler'; Stelle = $null }
    $xpath = [string]$Details['XPath']
    $attribut = [string]$Details['Attribut']
    $x = $null
    try { $x = Get-ProjektXmlAnalyse -Text $D.Text } catch { $erg.Fehler = 'Die Datei ist kein gueltiges XML: ' + $_.Exception.Message; return $erg }
    if ($null -eq $x) { $erg.Fehler = 'Die XML-Struktur ist nicht eindeutig lesbar.'; return $erg }
    $knoten = $null
    try { $knoten = $x.Doc.SelectNodes($xpath, $x.Ns) } catch { $erg.Fehler = 'Der XPath ist ungueltig: ' + $xpath; return $erg }
    if ($null -eq $knoten -or $knoten.Count -ne 1) {
        $anz = 0; if ($null -ne $knoten) { $anz = $knoten.Count }
        $erg.Fehler = 'Der XPath trifft nicht genau ein Element (' + $anz + ' Treffer): ' + $xpath
        return $erg
    }
    $k = $knoten[0]
    if ($k.NodeType -ne [System.Xml.XmlNodeType]::Element) { $erg.Fehler = 'Der XPath trifft kein Element: ' + $xpath; return $erg }
    if ([string]::Equals($Modus, 'AttributLeeren', [System.StringComparison]::OrdinalIgnoreCase) -and [string]::IsNullOrEmpty($attribut)) { $erg.Fehler = 'Details.Attribut fehlt.'; return $erg }
    $idx = Get-ProjektXmlIndex -X $x -Knoten $k
    if ($idx -lt 0) { $erg.Fehler = 'Die Textstelle des Elements wurde nicht gefunden.'; return $erg }
    $p = $x.Pos[$idx]
    $erg.Ergebnis = 'uebersprungen'
    if ($p.Z -ne $Zeile -or -not [string]::Equals([string](Get-ProjektXmlAusschnitt -Knoten $k -Attribut $attribut), [string]$Ausschnitt, [System.StringComparison]::Ordinal)) {
        $erg.Fehler = 'Die Fundstelle (Zeile/Ausschnitt) passt nicht zur Datei - bitte neu scannen.'
        return $erg
    }
    $bereich = Get-ProjektXmlBereich -D $D -P $p
    $erg.Ergebnis = 'fehler'
    if ($null -eq $bereich) { $erg.Fehler = 'Die Textstelle des Elements wurde nicht gefunden.'; return $erg }
    $t = [string]$D.Text
    $aend = [System.Collections.Generic.List[object]]::new()
    if ([string]::Equals($Modus, 'ElementEntfernen', [System.StringComparison]::OrdinalIgnoreCase)) {
        $se = Get-ProjektZeileGanz -D $D -S $bereich.Start -E $bereich.Ende
        if ($null -eq $se) { $erg.Fehler = $script:ProjektFehlerScheinbarLeer; return $erg }
        $aend.Add(@{ S = $se[0]; E = $se[1]; T = '' })
    } elseif ([string]::Equals($Modus, 'InhaltLeeren', [System.StringComparison]::OrdinalIgnoreCase)) {
        if ($bereich.EndTagStart -le $bereich.StartTagEnde) { $erg.Ergebnis = 'uebersprungen'; $erg.Fehler = 'Das Element ist bereits leer.'; return $erg }
        $aend.Add(@{ S = $bereich.StartTagEnde; E = $bereich.EndTagStart; T = '' })
    } else {
        $tag = $t.Substring($bereich.Start, $bereich.StartTagEnde - $bereich.Start)
        $rx = New-Object System.Text.RegularExpressions.Regex(('\s' + [System.Text.RegularExpressions.Regex]::Escape($attribut) + '\s*=\s*(?:"([^"]*)"|''([^'']*)'')'),
            [System.Text.RegularExpressions.RegexOptions]::None, $script:WaechterRegexZeitlimit)
        $treffer = $rx.Matches($tag)
        if ($treffer.Count -ne 1) { $erg.Fehler = 'Das Attribut "' + $attribut + '" wurde nicht eindeutig gefunden.'; return $erg }
        $g = $treffer[0].Groups[1]
        if (-not $g.Success) { $g = $treffer[0].Groups[2] }
        if ($g.Length -eq 0) { $erg.Ergebnis = 'uebersprungen'; $erg.Fehler = 'Das Attribut ist bereits leer.'; return $erg }
        $aend.Add(@{ S = ($bereich.Start + $g.Index); E = ($bereich.Start + $g.Index + $g.Length); T = '' })
    }
    $erg.Neu = Get-ProjektTextMitAenderungen -Text $t -Aenderungen $aend
    $erg.Von = $aend[0].S
    $erg.Bis = $aend[0].E
    $erg.Stelle = 'Zeile ' + $Zeile + ', ' + $xpath
    $erg.Ergebnis = 'ok'
    return $erg
}

function Get-ProjektPlanJson {
    param([hashtable]$D, [hashtable]$Details, [string]$Modus, [int]$Zeile, [AllowNull()][string]$Ausschnitt)
    $erg = @{ Neu = $null; Von = 0; Bis = 0; Fehler = $null; Ergebnis = 'fehler'; Stelle = $null }
    $pfadText = [string]$Details['JsonPfad']
    $teile = $null
    try { $teile = Get-ProjektJsonPfadTeile -Pfad $pfadText } catch { $erg.Fehler = 'Der JsonPfad ist ungueltig: ' + $pfadText; return $erg }
    $baum = $null
    try { $baum = Get-ProjektJsonBaum -Text $D.Text } catch { $erg.Fehler = 'Die Datei ist kein lesbares JSON: ' + $_.Exception.Message; return $erg }
    $r = Get-ProjektJsonAufloesen -Wurzel $baum -Teile $teile.ToArray()
    $erg.Ergebnis = 'uebersprungen'
    if ($null -eq $r) { $erg.Fehler = 'Die Fundstelle (' + $pfadText + ') gibt es in der Datei nicht - bitte neu scannen.'; return $erg }
    $eintrag = $r.Eintrag
    $v = $eintrag.V
    $t = [string]$D.Text
    if ((Get-ProjektZeileAusIndex -D $D -Index $eintrag.NS) -ne $Zeile) { $erg.Fehler = 'Die Fundstelle (Zeile) passt nicht zur Datei - bitte neu scannen.'; return $erg }
    $aend = [System.Collections.Generic.List[object]]::new()
    if ([string]::Equals($Modus, 'WertLeeren', [System.StringComparison]::OrdinalIgnoreCase)) {
        if (-not [string]::Equals($v.T, 's', [System.StringComparison]::OrdinalIgnoreCase)) { $erg.Ergebnis = 'fehler'; $erg.Fehler = 'WertLeeren geht nur bei Text-Werten.'; return $erg }
        if (-not (Get-ProjektAusschnittPasst -Ist ([string]$v.W) -Soll $Ausschnitt)) { $erg.Fehler = 'Die Fundstelle (Ausschnitt) passt nicht zur Datei - bitte neu scannen.'; return $erg }
        if (($v.E - $v.S) -le 2) { $erg.Fehler = 'Der Wert ist bereits leer.'; return $erg }
        $aend.Add(@{ S = $v.S; E = $v.E; T = '""' })
    } else {
        if (-not (Get-ProjektAusschnittPasst -Ist ($t.Substring($v.S, $v.E - $v.S)) -Soll $Ausschnitt)) { $erg.Fehler = 'Die Fundstelle (Ausschnitt) passt nicht zur Datei - bitte neu scannen.'; return $erg }
        $s = $eintrag.NS
        $e = $v.E
        if ($eintrag.Komma -ge 0) {
            $e = $eintrag.Komma + 1
            $se = Get-ProjektZeileGanz -D $D -S $s -E $e
            if ($null -eq $se) { $erg.Ergebnis = 'fehler'; $erg.Fehler = $script:ProjektFehlerScheinbarLeer; return $erg }
            $s = $se[0]; $e = $se[1]
        } elseif ($r.Index -gt 0 -and $r.Eltern.K[$r.Index - 1].Komma -ge 0) {
            $s = $r.Eltern.K[$r.Index - 1].Komma
        } else {
            $se = Get-ProjektZeileGanz -D $D -S $s -E $e
            if ($null -eq $se) { $erg.Ergebnis = 'fehler'; $erg.Fehler = $script:ProjektFehlerScheinbarLeer; return $erg }
            $s = $se[0]; $e = $se[1]
        }
        $aend.Add(@{ S = $s; E = $e; T = '' })
    }
    $erg.Ergebnis = 'fehler'
    $erg.Neu = Get-ProjektTextMitAenderungen -Text $t -Aenderungen $aend
    $erg.Von = $aend[0].S
    $erg.Bis = $aend[0].E
    $erg.Stelle = 'Zeile ' + $Zeile + ', ' + $pfadText
    $erg.Ergebnis = 'ok'
    return $erg
}

function Get-ProjektBereinigungFehler {
    param([Parameter(Mandatory = $true)][hashtable]$Plan, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    if ([string]::Equals($Text, [string]$Plan.Alt, [System.StringComparison]::Ordinal)) { return 'Die Aenderung haette nichts veraendert.' }
    $d = $Plan.Details
    if ([string]::Equals($Plan.Methode, 'XmlElement', [System.StringComparison]::OrdinalIgnoreCase)) {
        $x = $null
        try { $x = Get-ProjektXmlAnalyse -Text $Text } catch { return ('Nach der Aenderung waere die Datei kein gueltiges XML mehr: ' + $_.Exception.Message) }
        if ($null -eq $x) { return 'Nach der Aenderung ist die XML-Struktur nicht mehr eindeutig lesbar.' }
        if ([string]::Equals($Plan.Modus, 'ElementEntfernen', [System.StringComparison]::OrdinalIgnoreCase)) {
            if ($x.Alle.Count -ge [int]$Plan.ElementeVorher) { return 'Das Element wurde nicht entfernt.' }
        } else {
            $k = $null
            try { $k = $x.Doc.SelectNodes([string]$d['XPath'], $x.Ns) } catch { $k = $null }
            if ($null -eq $k -or $k.Count -ne 1) { return 'Nach der Aenderung trifft der XPath nicht mehr genau ein Element.' }
            if ([string]::Equals($Plan.Modus, 'InhaltLeeren', [System.StringComparison]::OrdinalIgnoreCase) -and ([string]$k[0].InnerText).Length -ne 0) { return 'Der Inhalt wurde nicht geleert.' }
            if ([string]::Equals($Plan.Modus, 'AttributLeeren', [System.StringComparison]::OrdinalIgnoreCase) -and ([string]$k[0].GetAttribute([string]$d['Attribut'])).Length -ne 0) { return 'Das Attribut wurde nicht geleert.' }
        }
    } elseif ([string]::Equals($Plan.Methode, 'JsonSchluessel', [System.StringComparison]::OrdinalIgnoreCase)) {
        $baum = $null
        try { $baum = Get-ProjektJsonBaum -Text $Text } catch { return ('Nach der Aenderung waere die Datei kein gueltiges JSON mehr: ' + $_.Exception.Message) }
        if ($Plan.StrengLesbar) {
            try { Test-ProjektJsonStreng -Text (Get-ProjektJsonStreng -Text $Text) } catch { return ('Nach der Aenderung ist die Datei fuer einen strengen JSON-Leser nicht mehr lesbar: ' + $_.Exception.Message) }
        }
        if ([string]::Equals($Plan.Modus, 'WertLeeren', [System.StringComparison]::OrdinalIgnoreCase)) {
            $r = Get-ProjektJsonAufloesen -Wurzel $baum -Teile (Get-ProjektJsonPfadTeile -Pfad ([string]$d['JsonPfad'])).ToArray()
            if ($null -eq $r -or -not [string]::Equals($r.Knoten.T, 's', [System.StringComparison]::OrdinalIgnoreCase) -or ([string]$r.Knoten.W).Length -ne 0) { return 'Der Wert wurde nicht geleert.' }
        }
    }
    return $null
}

function Get-ProjektBereinigungPlan {
    param([AllowNull()][object]$Fund)
    $plan = @{ Ok = $false; Ergebnis = 'fehler'; Text = $null; Pfad = $null; Methode = $null; Modus = $null; Zeile = 0; Stelle = $null
        Alt = $null; Neu = $null; Kodierung = $null; Hash = $null; Von = 0; Bis = 0; Delta = 0; Details = $null; FundId = $null
        ElementeVorher = 0; StrengLesbar = $false }
    if ($null -eq $Fund) { $plan.Text = 'Kein Fund angegeben.'; return $plan }
    $aktion = $null
    try { $aktion = ConvertTo-WaechterHashtable $Fund.Aktion } catch { $aktion = $null }
    try { $plan.FundId = [string]$Fund.Id } catch { $plan.FundId = $null }
    if ($null -eq $aktion -or -not ($aktion -is [hashtable]) -or -not [string]::Equals([string]$aktion['Typ'], 'DateiBereinigen', [System.StringComparison]::OrdinalIgnoreCase)) {
        $plan.Ergebnis = 'uebersprungen'
        $plan.Text = 'Fuer diesen Fund gibt es keine Bereinigung einzelner Stellen (Aktion ist nicht DateiBereinigen).'
        return $plan
    }
    $fehler = Test-WaechterAktion -Aktion $aktion
    if ($fehler) { $plan.Text = 'Ungueltige Aktion: ' + $fehler; return $plan }
    $det = $aktion['Details']
    $plan.Details = $det
    $methode = [string]$aktion['Methode']
    $modi = [System.Collections.Generic.Dictionary[string,string[]]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $modi['XmlElement'] = [string[]]@('ElementEntfernen', 'InhaltLeeren', 'AttributLeeren')
    $modi['JsonSchluessel'] = [string[]]@('WertLeeren', 'EintragEntfernen')
    $modi['Zeilen'] = [string[]]@('ZeilenEntfernen', 'AnhangEntfernen', 'ZeichenEntfernen')
    $erlaubt = $null
    if (-not $modi.TryGetValue($methode, [ref]$erlaubt)) { $plan.Text = 'Unbekannte Methode "' + $methode + '".'; return $plan }
    $modus = [string]$det['Modus']
    if ([string]::IsNullOrWhiteSpace($modus)) { $modus = $erlaubt[0] }
    $modusText = $modus.Trim($script:WaechterAsciiLeerraum)
    $treffer = $null
    foreach ($m in $erlaubt) { if ([string]::Equals($m, $modusText, [System.StringComparison]::OrdinalIgnoreCase)) { $treffer = $m; break } }
    if ($null -eq $treffer) { $plan.Text = 'Unbekannter Modus "' + $modus + '" fuer die Methode ' + $methode + '.'; return $plan }
    foreach ($m in $modi.Keys) { if ([string]::Equals($m, $methode, [System.StringComparison]::OrdinalIgnoreCase)) { $methode = $m; break } }
    $plan.Methode = $methode
    $plan.Modus = $treffer
    $zeile = 0
    try { $zeile = [int]$det['Zeile'] } catch { $plan.Text = 'Details.Zeile ist keine Zahl.'; return $plan }
    $plan.Zeile = $zeile
    $soll = ([string]$det['DateiHash']).Trim($script:WaechterAsciiLeerraum).ToLowerInvariant()
    if ($soll -cnotmatch '^[0-9a-f]{64}$') { $plan.Text = 'Details.DateiHash ist kein SHA256-Wert.'; return $plan }
    $pp = Get-ProjektSichererPfad -Pfad ([string]$aktion['Pfad'])
    if ($null -ne $pp.Ergebnis) { $plan.Ergebnis = $pp.Ergebnis; $plan.Text = $pp.Text; return $plan }
    $pfad = $pp.Pfad
    $plan.Pfad = $pfad
    $inh = Get-ProjektTextInhalt -Pfad $pfad -MaxBytes $script:ProjektMaxBereinigungBytes
    if ($inh.ZuGross) { $plan.Text = 'Die Datei ist zu gross fuer eine Bereinigung (mehr als 16 MB).'; return $plan }
    if ($null -ne $inh.Fehler -or $null -eq $inh.Bytes) { $plan.Text = 'Datei nicht lesbar: ' + $inh.Fehler; return $plan }
    if (-not [string]::Equals((Get-ProjektBytesHash -Bytes $inh.Bytes -Laenge $inh.Laenge), $soll, [System.StringComparison]::Ordinal)) { $plan.Ergebnis = 'uebersprungen'; $plan.Text = $script:ProjektGeaendertText; return $plan }
    $lesen = Read-WaechterTextDatei -Pfad $pfad -MaxBytes $script:ProjektMaxBereinigungBytes
    if ($lesen.Fehler -or $lesen.IstBinaer -or $lesen.ZuGross -or $null -eq $lesen.Text) { $plan.Text = 'Die Datei ist keine lesbare Textdatei.'; return $plan }
    $kodierung = [string]$lesen.Kodierung
    if (-not [string]::Equals((Get-ProjektBytesHash -Bytes (Get-ProjektBytesAusText -Text $lesen.Text -Kodierung $kodierung)), $soll, [System.StringComparison]::Ordinal)) {
        $plan.Text = 'Die Datei laesst sich nicht verlustfrei als Text lesen und wieder schreiben (Kodierung ' + $kodierung + '). Nichts geaendert - bitte von Hand pruefen.'
        return $plan
    }
    $plan.Kodierung = $kodierung
    $plan.Hash = $soll
    $plan.Alt = [string]$lesen.Text
    $endung = ''
    try { $endung = [System.IO.Path]::GetExtension($pfad).ToLowerInvariant() } catch { $endung = '' }
    $D = @{ Text = [string]$lesen.Text; Starts = $null; Pfad = $pfad; Endung = $endung; Art = $null }
    $ausschnitt = [string]$det['Ausschnitt']
    $teil = $null
    try {
        if ([string]::Equals($methode, 'Zeilen', [System.StringComparison]::OrdinalIgnoreCase)) { $teil = Get-ProjektPlanZeilen -D $D -Details $det -Modus $treffer -Zeile $zeile -Ausschnitt $ausschnitt }
        elseif ([string]::Equals($methode, 'XmlElement', [System.StringComparison]::OrdinalIgnoreCase)) {
            $teil = Get-ProjektPlanXml -D $D -Details $det -Modus $treffer -Zeile $zeile -Ausschnitt $ausschnitt
            if ($null -eq $teil.Fehler) { $plan.ElementeVorher = (Get-ProjektXmlAnalyse -Text $D.Text).Alle.Count }
        } else {
            $teil = Get-ProjektPlanJson -D $D -Details $det -Modus $treffer -Zeile $zeile -Ausschnitt $ausschnitt
            if ($null -eq $teil.Fehler) { try { Test-ProjektJsonStreng -Text (Get-ProjektJsonStreng -Text $D.Text); $plan.StrengLesbar = $true } catch { if (Test-WaechterZeitlimitFehler $_) { throw }; $plan.StrengLesbar = $false } }
        }
    } catch {
        $plan.Text = 'Die Aenderung konnte nicht berechnet werden: ' + $_.Exception.Message
        return $plan
    }
    if ($null -ne $teil.Fehler) { $plan.Ergebnis = $teil.Ergebnis; $plan.Text = $teil.Fehler; return $plan }
    $plan.Neu = [string]$teil.Neu
    $plan.Von = [int]$teil.Von
    $plan.Bis = [int]$teil.Bis
    $plan.Delta = $plan.Neu.Length - $plan.Alt.Length
    $plan.Stelle = $teil.Stelle
    $pruef = Get-ProjektBereinigungFehler -Plan $plan -Text $plan.Neu
    if ($null -ne $pruef) { $plan.Text = $pruef + ' Nichts geaendert.'; return $plan }
    $plan.Ok = $true
    $plan.Ergebnis = 'ok'
    return $plan
}

function Add-ProjektVorschauZeilen {
    param([Parameter(Mandatory = $true)][System.Text.StringBuilder]$Sb, [Parameter(Mandatory = $true)][hashtable]$D, [int]$Von, [int]$Bis)
    if ([string]::IsNullOrEmpty([string]$D.Text)) { [void]$Sb.AppendLine('     (Datei ist danach leer)'); return }
    $starts = Get-ProjektZeilenStarts -D $D
    $erste = [Math]::Max(1, $Von)
    $letzte = [Math]::Min($starts.Count, $Bis)
    $anzahl = 0
    for ($z = $erste; $z -le $letzte; $z++) {
        if ($anzahl -ge 20) { [void]$Sb.AppendLine('     ... (' + ($letzte - $z + 1) + ' weitere Zeilen)'); break }
        $anzeige = [string](ConvertTo-WaechterAnzeigeText (Get-ProjektSichtbar (Get-ProjektZeilenText -D $D -Zeile $z)))
        if ($anzeige.Length -gt 300) { $anzeige = $anzeige.Substring(0, 300) + ' ...' }
        [void]$Sb.AppendLine(('{0,6}| {1}' -f $z, $anzeige))
        $anzahl++
    }
}

function Get-ProjektVorschauText {
    param([Parameter(Mandatory = $true)][hashtable]$Plan)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('Datei: ' + $Plan.Pfad)
    [void]$sb.AppendLine('Stelle: ' + $Plan.Stelle + ' - Methode ' + $Plan.Methode + ' (' + $Plan.Modus + ')')
    $alt = @{ Text = [string]$Plan.Alt; Starts = $null }
    $neu = @{ Text = [string]$Plan.Neu; Starts = $null }
    $a1 = Get-ProjektZeileAusIndex -D $alt -Index $Plan.Von
    $a2 = Get-ProjektZeileAusIndex -D $alt -Index ([Math]::Max($Plan.Von, $Plan.Bis - 1))
    $n1 = Get-ProjektZeileAusIndex -D $neu -Index $Plan.Von
    $n2 = Get-ProjektZeileAusIndex -D $neu -Index ([Math]::Max($Plan.Von, $Plan.Bis + $Plan.Delta - 1))
    [void]$sb.AppendLine('--- vorher ---')
    Add-ProjektVorschauZeilen -Sb $sb -D $alt -Von ($a1 - 1) -Bis ($a2 + 1)
    [void]$sb.AppendLine('--- nachher ---')
    Add-ProjektVorschauZeilen -Sb $sb -D $neu -Von ($n1 - 1) -Bis ($n2 + 1)
    [void]$sb.Append('Vor der Aenderung wird die Datei gesichert (Quarantaene\Sicherungen); die Aenderung kann wiederhergestellt werden.')
    return $sb.ToString()
}

function Get-WaechterProjektBereinigungVorschau {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowNull()][object]$Fund, [AllowNull()][psobject]$Kontext)
    $plan = $null
    try { $plan = Get-ProjektBereinigungPlan -Fund $Fund }
    catch { return [pscustomobject]@{ Machbar = $false; Text = $null; Fehler = ('Vorschau nicht moeglich: ' + $_.Exception.Message) } }
    if (-not $plan.Ok) { return [pscustomobject]@{ Machbar = $false; Text = [string]$plan.Text; Fehler = [string]$plan.Text } }
    return [pscustomobject]@{ Machbar = $true; Text = (Get-ProjektVorschauText -Plan $plan); Fehler = $null }
}

function Get-ProjektBereinigungNachpruefung {
    param([Parameter(Mandatory = $true)][hashtable]$Plan, [Parameter(Mandatory = $true)][string]$SollHash)
    if ((Get-WaechterDateiHash -Pfad $Plan.Pfad) -ne $SollHash) { return 'Die geschriebene Datei hat nicht den erwarteten Inhalt.' }
    $l = Read-WaechterTextDatei -Pfad $Plan.Pfad -MaxBytes $script:ProjektMaxBereinigungBytes
    if ($l.Fehler -or $null -eq $l.Text) { return 'Die geschriebene Datei ist nicht lesbar.' }
    if (-not [string]::Equals([string]$l.Text, [string]$Plan.Neu, [System.StringComparison]::Ordinal)) { return 'Der gelesene Inhalt weicht vom geplanten ab.' }
    return (Get-ProjektBereinigungFehler -Plan $Plan -Text ([string]$l.Text))
}

function Set-ProjektAttributeZurueck {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][System.IO.FileAttributes]$Attribute)
    try { [System.IO.File]::SetAttributes($Pfad, $Attribute); return '' }
    catch { return (' Die Datei-Attribute (' + [string]$Attribute + ') liessen sich nicht wiederherstellen: ' + [string]$_.Exception.Message + ' Setz sie bei Bedarf selbst wieder.') }
}

function Remove-ProjektTempDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    if (-not [System.IO.File]::Exists($Pfad)) { return '' }
    try { [System.IO.File]::Delete($Pfad); return '' }
    catch { return (' Die temporaere Datei liess sich nicht loeschen (' + $Pfad + '): ' + [string]$_.Exception.Message + ' Du kannst sie selbst loeschen.') }
}

function Set-ProjektBereinigungDatei {
    param([Parameter(Mandatory = $true)][hashtable]$Plan, [Parameter(Mandatory = $true)][string]$SicherungsId)
    $pfad = [string]$Plan.Pfad
    $ordner = [System.IO.Path]::GetDirectoryName($pfad)
    $temp = [System.IO.Path]::Combine($ordner, ([System.IO.Path]::GetFileName($pfad) + '.waechter-' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.tmp'))
    $sollHash = Get-ProjektBytesHash -Bytes (Get-ProjektBytesAusText -Text $Plan.Neu -Kodierung $Plan.Kodierung)
    $schutz = [int]([System.IO.FileAttributes]::ReadOnly -bor [System.IO.FileAttributes]::Hidden -bor [System.IO.FileAttributes]::System)
    $attr = $null
    $attrGeaendert = $false
    $ersetzt = $false
    try {
        if ([System.IO.File]::Exists($temp)) { throw 'Temporaere Datei existiert bereits.' }
        Write-WaechterTextDatei -Pfad $temp -Text $Plan.Neu -Kodierung $Plan.Kodierung
        if ((Get-WaechterDateiHash -Pfad $temp) -ne $sollHash) { throw 'Die neue Datei wurde nicht korrekt geschrieben.' }
        $pp = Get-ProjektSichererPfad -Pfad $pfad
        if ($null -ne $pp.Ergebnis) { throw $pp.Text }
        if ((Get-WaechterDateiHash -Pfad $pfad) -ne $Plan.Hash) { throw $script:ProjektGeaendertText }
        $attr = [System.IO.File]::GetAttributes($pfad)
        if (([int]$attr -band $schutz) -ne 0) {
            [System.IO.File]::SetAttributes($pfad, [System.IO.FileAttributes]([int]$attr -band (-bnot $schutz)))
            $attrGeaendert = $true
        }
        [System.IO.File]::Replace($temp, $pfad, [NullString]::Value)
        $ersetzt = $true
    } catch {
        $meldung = $_.Exception.Message
        $hinweis = ''
        if (-not $ersetzt -and $attrGeaendert) { $hinweis += Set-ProjektAttributeZurueck -Pfad $pfad -Attribute $attr }
        $hinweis += Remove-ProjektTempDatei -Pfad $temp
        return @{ Ok = $false; Text = ('Schreiben fehlgeschlagen: ' + $meldung); Unveraendert = (-not $ersetzt); Zurueckgesetzt = $false; RueckText = $null; Hinweis = $hinweis }
    }
    $pruef = Get-ProjektBereinigungNachpruefung -Plan $Plan -SollHash $sollHash
    if ($null -ne $pruef) {
        $jetzt = Get-WaechterDateiHash -Pfad $pfad
        $rueck = Restore-WaechterSicherung -Id $SicherungsId -ErwarteterZielHash $jetzt
        $hinweis = ''
        if ($attrGeaendert) { $hinweis += Set-ProjektAttributeZurueck -Pfad $pfad -Attribute $attr }
        return @{ Ok = $false; Text = $pruef; Unveraendert = $false; Zurueckgesetzt = [bool]$rueck.Erfolg; RueckText = [string]$rueck.Text; Hinweis = $hinweis }
    }
    $hinweis = ''
    if ($attrGeaendert) { $hinweis += Set-ProjektAttributeZurueck -Pfad $pfad -Attribute $attr }
    return @{ Ok = $true; Text = $null; Unveraendert = $false; Zurueckgesetzt = $false; RueckText = $null; Hinweis = $hinweis }
}

function Invoke-WaechterProjektBereinigung {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowNull()][object]$Fund, [AllowNull()][psobject]$Kontext, [switch]$Bestaetigt)
    $plan = $null
    try { $plan = Get-ProjektBereinigungPlan -Fund $Fund }
    catch { return (Get-ProjektBereinigungErgebnis -Ergebnis 'fehler' -Text ('Bereinigung nicht moeglich: ' + $_.Exception.Message)) }
    if (-not $plan.Ok) { return (Get-ProjektBereinigungErgebnis -Ergebnis $plan.Ergebnis -Text $plan.Text -Pfad $plan.Pfad) }
    $ok = [bool]$Bestaetigt
    if (-not $ok) { $ok = [bool](Get-ProjektKontextWert -Kontext $Kontext -Name 'Bestaetigt') }
    if (-not $ok) {
        $fragen = Test-WaechterInteraktiv
        $f = Get-ProjektKontextWert -Kontext $Kontext -Name 'Fragen'
        if ($null -ne $f -and -not [bool]$f) { $fragen = $false }
        if (-not $fragen) {
            return (Get-ProjektBereinigungErgebnis -Ergebnis 'uebersprungen' -Text 'Keine Bestaetigung: Bereinigen nur mit -Bestaetigt oder nach Rueckfrage in der Konsole. Nichts geaendert.' -Pfad $plan.Pfad)
        }
        foreach ($zeile in (Get-ProjektVorschauText -Plan $plan).Split([char]10)) { Write-WaechterStatus -Typ Info $zeile.TrimEnd([char]13) }
        if (-not (Read-WaechterJaNein -Frage 'Diese Stelle jetzt entfernen (die Datei wird vorher gesichert)?')) {
            return (Get-ProjektBereinigungErgebnis -Ergebnis 'uebersprungen' -Text 'Vom Benutzer abgelehnt - nichts geaendert.' -Pfad $plan.Pfad)
        }
    }
    $sicherung = $null
    try { $sicherung = Save-WaechterSicherung -Pfad $plan.Pfad -Grund ('Bereinigung ' + $plan.Methode + '/' + $plan.Modus + ' (' + $plan.Stelle + ')') -FundId $plan.FundId }
    catch { return (Get-ProjektBereinigungErgebnis -Ergebnis 'fehler' -Text ('Sicherung fehlgeschlagen - nichts geaendert: ' + $_.Exception.Message) -Pfad $plan.Pfad) }
    $sId = [string]$sicherung.Id
    $sPfad = [string]$sicherung.KopiePfad
    if ([string]$sicherung.Sha256 -ne $plan.Hash) {
        return (Get-ProjektBereinigungErgebnis -Ergebnis 'fehler' -Text 'Die Datei wurde waehrend der Bereinigung veraendert (die Sicherung passt nicht zum Scan) - nichts geaendert.' -Sicherung $sPfad -SicherungsId $sId -Pfad $plan.Pfad)
    }
    $schreib = Set-ProjektBereinigungDatei -Plan $plan -SicherungsId $sId
    $hinweis = [string]$schreib.Hinweis
    if (-not $schreib.Ok) {
        $text = $null
        if ($schreib.Unveraendert) { $text = $schreib.Text + ' Die Datei ist unveraendert.' }
        elseif ($schreib.Zurueckgesetzt) { $text = 'Pruefung nach dem Schreiben fehlgeschlagen (' + $schreib.Text + ') - die Datei wurde aus der Sicherung zurueckgesetzt.' }
        else { $text = 'Pruefung nach dem Schreiben fehlgeschlagen (' + $schreib.Text + ') und das Zuruecksetzen ist gescheitert: ' + $schreib.RueckText + ' Sicherung: ' + $sPfad }
        $text += $hinweis
        Write-WaechterProtokoll -Aktion 'Bereinigen-Fehler' -Text ('{0} | {1}/{2} | {3} | Fund {4} | {5}' -f $plan.Pfad, $plan.Methode, $plan.Modus, $plan.Stelle, $plan.FundId, $text)
        return (Get-ProjektBereinigungErgebnis -Ergebnis 'fehler' -Text $text -Sicherung $sPfad -SicherungsId $sId -Pfad $plan.Pfad)
    }
    Write-WaechterProtokoll -Aktion 'Bereinigen' -Text ('{0} | {1}/{2} | {3} | Fund {4} | Sicherung {5}{6}' -f $plan.Pfad, $plan.Methode, $plan.Modus, $plan.Stelle, $plan.FundId, $sId, $hinweis)
    return (Get-ProjektBereinigungErgebnis -Ergebnis 'ok' -Text ('Stelle entfernt (' + $plan.Stelle + '). Die Datei wurde vorher gesichert: ' + $sPfad + $hinweis) -Sicherung $sPfad -SicherungsId $sId -Pfad $plan.Pfad)
}
