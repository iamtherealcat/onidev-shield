[CmdletBinding()]
param(
    [string]$Modus = 'Scan',
    [string[]]$ProjektPfade,
    [string]$Tage = '30',
    [switch]$Schnell,
    [switch]$OhneBericht,
    [switch]$OhneProjekte,
    [switch]$MitDefender,
    [string]$Ausgabe = 'Konsole',
    [string]$DatenOrdner,
    [string[]]$Ids,
    [string]$BerichtPfad,
    [switch]$Bestaetigt,
    [switch]$KeineFragen,
    [string[]]$Ausschluesse,
    [Parameter(ValueFromRemainingArguments = $true)][object[]]$Rest
)

$ErrorActionPreference = 'Continue'
$gesamtUhr = [System.Diagnostics.Stopwatch]::StartNew()
$jsonStream = [string]::Equals($Ausgabe, 'JsonStream', [System.StringComparison]::OrdinalIgnoreCase)

$psModulOrdner = $null
try { $psModulOrdner = [System.IO.Path]::Combine($PSHOME, 'Modules') } catch { $psModulOrdner = $null }
if ([string]::IsNullOrEmpty($psModulOrdner)) { $psModulOrdner = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell\v1.0\Modules') }
[Environment]::SetEnvironmentVariable('PSModulePath', $psModulOrdner, [EnvironmentVariableTarget]::Process)

foreach ($libName in @('Common', 'Schutz')) {
    $libDatei = [System.IO.Path]::Combine([System.IO.Path]::Combine($PSScriptRoot, 'lib'), $libName + '.ps1')
    try {
        if (-not [System.IO.File]::Exists($libDatei)) { throw 'Datei fehlt.' }
        . $libDatei
    } catch {
        [Console]::Error.WriteLine('FEHLER: lib\' + $libName + '.ps1 konnte nicht geladen werden: ' + $_.Exception.Message)
        exit 1
    }
}

if ($jsonStream) {
    Set-WaechterAusgabe -Ausgabe JsonStream
    $WarningPreference = 'SilentlyContinue'
    $VerbosePreference = 'SilentlyContinue'
    $InformationPreference = 'SilentlyContinue'
    $ProgressPreference = 'SilentlyContinue'
    $DebugPreference = 'SilentlyContinue'
    function Write-Host {
        param([Parameter(Position = 0, ValueFromPipeline = $true, ValueFromRemainingArguments = $true)][object]$Object,
              [switch]$NoNewline, [object]$Separator, [object]$ForegroundColor, [object]$BackgroundColor)
        process {
            $teile = [System.Collections.Generic.List[string]]::new()
            foreach ($o in $Object) { $teile.Add([string]$o) }
            $trenner = ' '; if ($null -ne $Separator) { $trenner = [string]$Separator }
            $t = $teile.ToArray() -join $trenner
            if (-not [string]::IsNullOrWhiteSpace($t)) { Send-WaechterEreignis -Typ 'log' -Daten ([ordered]@{ stufe = 'info'; text = $t }) }
        }
    }
} elseif (-not [string]::Equals($Ausgabe, 'Konsole', [System.StringComparison]::OrdinalIgnoreCase)) {
    [Console]::Error.WriteLine("FEHLER: Ungueltige -Ausgabe '$Ausgabe' (erlaubt: Konsole, JsonStream).")
    exit 2
}

function Stop-WaechterMitParameterFehler {
    param([string]$Text)
    [Console]::Error.WriteLine('FEHLER: ' + $Text)
    Send-WaechterEreignis -Typ 'log' -Daten ([ordered]@{ stufe = 'fehler'; text = $Text })
    exit 2
}

function Stop-WaechterMitLaufzeitFehler {
    param([string]$Text)
    [Console]::Error.WriteLine('FEHLER: ' + $Text)
    Send-WaechterEreignis -Typ 'log' -Daten ([ordered]@{ stufe = 'fehler'; text = $Text })
    exit 1
}

$script:WaechterVorStartMeldungen = [System.Collections.Generic.List[object]]::new()

function Add-WaechterVorStartMeldung {
    param([Parameter(Mandatory = $true)][ValidateSet('Info', 'Ok', 'Warnung', 'Fehler', 'Detail')][string]$Typ,
          [Parameter(Mandatory = $true)][string]$Text)
    $script:WaechterVorStartMeldungen.Add([pscustomobject]@{ Typ = $Typ; Text = $Text })
}

function Send-WaechterVorStartMeldungen {
    foreach ($m in @($script:WaechterVorStartMeldungen.ToArray())) { Write-WaechterStatus -Typ $m.Typ $m.Text }
    $script:WaechterVorStartMeldungen.Clear()
}

$istAdmin = [bool](Test-WaechterAdmin)
if ($istAdmin -and $script:WaechterTestModusAktiv) {
    Set-WaechterTestModus -Aus
    Add-WaechterVorStartMeldung -Typ Warnung -Text 'WAECHTER_TESTMODUS ist gesetzt - im Admin-Lauf ignoriert. Diese Variable gehoert nur in Testlaeufe; bitte aus den Umgebungsvariablen entfernen.'
}

$modi = @('Scan', 'ProjektScan', 'KomplettScan', 'Status', 'Vorschau', 'Quarantaene', 'QuarantaeneListe', 'Wiederherstellen')
if ($null -ne $Rest -and @($Rest).Count -gt 0) {
    Stop-WaechterMitParameterFehler ('Unbekannte Parameter: ' + ((@($Rest) | ForEach-Object { [string]$_ }) -join ' '))
}
$modusKanonisch = $null
foreach ($m in $modi) { if ([string]::Equals($m, $Modus, [System.StringComparison]::OrdinalIgnoreCase)) { $modusKanonisch = $m } }
if ($null -eq $modusKanonisch) { Stop-WaechterMitParameterFehler ("Ungueltiger -Modus '$Modus'. Erlaubt: " + ($modi -join ', ')) }
$Modus = $modusKanonisch

$tageZahl = 0
if (-not [int]::TryParse($Tage, [ref]$tageZahl) -or $tageZahl -lt 1 -or $tageZahl -gt 3650) {
    Stop-WaechterMitParameterFehler "Ungueltiger Wert fuer -Tage '$Tage' (erlaubt: 1 bis 3650)."
}

$idListe = Split-WaechterListe $Ids
foreach ($id in $idListe) {
    if (-not (Test-WaechterFundIdFormat $id)) { Stop-WaechterMitParameterFehler ("Ungueltige Id '" + (Get-WaechterKurztext $id 100) + "' (erlaubt: A-Z, a-z, 0-9 und '-', hoechstens 80 Zeichen).") }
}
$pfadListe = Split-WaechterListe $ProjektPfade
if ($OhneProjekte -and $Modus -ne 'Scan') { Stop-WaechterMitParameterFehler "-OhneProjekte gibt es nur im Modus Scan (Modus $Modus)." }
if ($OhneProjekte -and $pfadListe.Count -gt 0) { Stop-WaechterMitParameterFehler '-OhneProjekte und -ProjektPfade schliessen sich aus.' }
if ($MitDefender -and $Modus -ne 'KomplettScan') { Stop-WaechterMitParameterFehler "-MitDefender gibt es nur im Modus KomplettScan (Modus $Modus)." }
$projektWahl = Resolve-WaechterProjektPfade -Pfade ([string[]]$pfadListe)
$gueltigePfade = [System.Collections.Generic.List[string]]::new()
foreach ($g in $projektWahl.Gueltig) { $gueltigePfade.Add($g) }
foreach ($h in $projektWahl.Hinweise) { Add-WaechterVorStartMeldung -Typ Warnung -Text $h }
if ($pfadListe.Count -gt 0 -and $gueltigePfade.Count -eq 0) {
    Stop-WaechterMitParameterFehler ('Keiner der angegebenen Projektpfade ist verwendbar: ' + ($projektWahl.Hinweise -join ' | '))
}

$ausschlussWahl = Resolve-WaechterAusschluesse -Eintraege ([string[]]@(Split-WaechterListe $Ausschluesse))
if ($null -ne $ausschlussWahl.Fehler) { Stop-WaechterMitParameterFehler $ausschlussWahl.Fehler }

if (@('Vorschau', 'Quarantaene', 'Wiederherstellen') -contains $Modus -and $jsonStream -and $idListe.Count -eq 0) {
    Stop-WaechterMitParameterFehler "Modus $Modus benoetigt -Ids (mehrere mit '|' getrennt)."
}
if (@('Quarantaene', 'Wiederherstellen') -contains $Modus -and $jsonStream -and -not $Bestaetigt) {
    Stop-WaechterMitParameterFehler "Modus $Modus im JsonStream-Modus nur mit -Bestaetigt (die GUI holt die Bestaetigung ein)."
}
if (-not [string]::IsNullOrWhiteSpace($BerichtPfad)) {
    $berichtWahl = Resolve-WaechterBerichtPfad -Pfad $BerichtPfad
    if (-not $berichtWahl.Ok) { Stop-WaechterMitParameterFehler $berichtWahl.Fehler }
    $BerichtPfad = $berichtWahl.Pfad
}

$datenWahl = Resolve-WaechterDatenOrdner -DatenOrdner $DatenOrdner -BerichtPfad $BerichtPfad -IstAdmin $istAdmin `
    -AdminStandardOrdner (Get-WaechterStandardDatenOrdner -Admin) -BenutzerStandardOrdner (Get-WaechterStandardDatenOrdner)
foreach ($m in @($datenWahl.Meldungen)) { Add-WaechterVorStartMeldung -Typ $m.Typ -Text $m.Text }
if ($datenWahl.ExitCode -ne 0) {
    foreach ($m in @($datenWahl.Meldungen)) {
        if (-not [string]::Equals([string]$m.Typ, 'Warnung', [System.StringComparison]::Ordinal)) { continue }
        [Console]::Error.WriteLine('WARNUNG: ' + [string]$m.Text)
        Send-WaechterEreignis -Typ 'log' -Daten ([ordered]@{ stufe = 'warnung'; text = [string]$m.Text })
    }
}
if ($datenWahl.ExitCode -eq 2) { Stop-WaechterMitParameterFehler $datenWahl.Fehler }
if ($datenWahl.ExitCode -ne 0) { Stop-WaechterMitLaufzeitFehler $datenWahl.Fehler }
$DatenOrdner = $datenWahl.Pfad
if (-not [string]::IsNullOrWhiteSpace([string]$datenWahl.BerichtPfad)) { $BerichtPfad = [string]$datenWahl.BerichtPfad }

$kontextParameter = @{
    Modus = $Modus; Tage = $tageZahl; ProjektPfade = [string[]]$gueltigePfade.ToArray(); Schnell = [bool]$Schnell
    DatenOrdner = $DatenOrdner; Ausgabe = 'Konsole'; KeineFragen = [bool]$KeineFragen; Bestaetigt = [bool]$Bestaetigt
    Ausschluesse = [string[]]$ausschlussWahl.Gueltig; OhneStandardProjekte = [bool]$OhneProjekte
}
if ($jsonStream) { $kontextParameter['Ausgabe'] = 'JsonStream' }
$Kontext = New-WaechterKontext @kontextParameter
foreach ($a in $Kontext.Ausschlusspfade) { Add-WaechterVorStartMeldung -Typ Info -Text ('Ausgeschlossen (wird nicht gescannt): ' + $a) }

$umgebungRisiken = Get-WaechterProzessUmgebungRisiken
foreach ($r in $umgebungRisiken) {
    Add-WaechterVorStartMeldung -Typ Warnung -Text ('Gefaehrliche Umgebungsvariable im Scanner-Prozess: ' + $r.Name + ' = ' + (Get-WaechterKurztext $r.Wert 160) + ' - Ergebnisse dieses Laufs sind nicht vertrauenswuerdig.')
}

function Show-WaechterBanner {
    if ($jsonStream) { return }
    try { $Host.UI.RawUI.WindowTitle = $script:WaechterTitel } catch { }
    $linie = '=' * 66
    Microsoft.PowerShell.Utility\Write-Host ''
    Microsoft.PowerShell.Utility\Write-Host $linie -ForegroundColor DarkCyan
    Microsoft.PowerShell.Utility\Write-Host ('  ' + $script:WaechterTitel + '   v' + $script:WaechterVersion) -ForegroundColor Cyan
    Microsoft.PowerShell.Utility\Write-Host ('  ' + $script:WaechterCreator + ' | ' + $script:WaechterGitHub + ' | ' + $script:WaechterEmail) -ForegroundColor DarkGray
    Microsoft.PowerShell.Utility\Write-Host ('  Modus: ' + $Kontext.Modus + '   Rechner: ' + $Kontext.Computername + '   ' + $Kontext.Windows) -ForegroundColor Gray
    Microsoft.PowerShell.Utility\Write-Host $linie -ForegroundColor DarkCyan
}

function Show-WaechterAdminHinweis {
    if ($Kontext.IstAdmin) { Write-WaechterStatus -Typ Ok 'Laeuft mit Administratorrechten: alle Pruefungen moeglich.'; return }
    Write-WaechterStatus -Typ Warnung 'Ohne Admin-Rechte: einige Pruefungen sind eingeschraenkt (Defender-Ausschluesse, Sicherheits-Ereignisprotokolle, Kommandozeilen erhoehter Prozesse, WMI-Abonnements, Dienste/HKLM in Quarantaene).'
    if (-not $jsonStream) { Write-WaechterStatus -Typ Info 'Fuer einen vollstaendigen Scan im Startmenue (Start-Waechter.cmd) Punkt 5 "Als Admin neu starten" waehlen.' }
}

$ladeFehler = [System.Collections.Generic.List[object]]::new()
$modulOrdner = [System.IO.Path]::Combine($PSScriptRoot, 'modules')
$modulErwartet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($modulLadeName in $script:WaechterModulDateien) { [void]$modulErwartet.Add($modulLadeName + '.ps1') }
$modulVorzeitig = 'Datei beendet das Laden vorzeitig (break oder continue auf oberster Ebene).'
foreach ($modulLadeName in $script:WaechterModulDateien) {
    $modulLadeDatei = [System.IO.Path]::Combine($modulOrdner, $modulLadeName + '.ps1')
    if (-not [System.IO.File]::Exists($modulLadeDatei)) {
        $ladeFehler.Add([pscustomobject]@{ Name = $modulLadeName; Datei = $modulLadeDatei; Fehler = 'Datei fehlt.' })
        continue
    }
    $modulFertig = $false; $modulGefangen = $false; $modulGrund = $null
    try {
        try {
            foreach ($modulEinmal in 1) { . $modulLadeDatei; $modulFertig = $true }
            $modulGefangen = $true
        } catch {
            $modulGrund = $_.Exception.Message; $modulGefangen = $true
        } finally {
            if (-not $modulGefangen) { throw $modulVorzeitig }
        }
    } catch { $modulGrund = $modulVorzeitig }
    if ($null -eq $modulGrund -and -not $modulFertig) { $modulGrund = $modulVorzeitig }
    if ($null -ne $modulGrund) { $ladeFehler.Add([pscustomobject]@{ Name = $modulLadeName; Datei = $modulLadeDatei; Fehler = $modulGrund }) }
}
if ([System.IO.Directory]::Exists($modulOrdner)) {
    try {
        foreach ($modulOrdnerDatei in [System.IO.Directory]::GetFiles($modulOrdner)) {
            $modulOrdnerName = [System.IO.Path]::GetFileName($modulOrdnerDatei)
            if (-not $modulErwartet.Contains($modulOrdnerName)) { Add-WaechterVorStartMeldung -Typ Warnung -Text ('Unbekannte Datei im Modulordner wird nicht geladen: ' + $modulOrdnerDatei) }
        }
    } catch { }
}

$modulTabelle = @(
    [pscustomobject]@{ Name = 'Persistenz';   Funktion = 'Invoke-WaechterPersistenz';   Weitere = [string[]]@() }
    [pscustomobject]@{ Name = 'System';       Funktion = 'Invoke-WaechterSystem';       Weitere = [string[]]@() }
    [pscustomobject]@{ Name = 'Projekte';     Funktion = 'Invoke-WaechterProjekte';     Weitere = [string[]]@() }
    [pscustomobject]@{ Name = 'Bibliotheken'; Funktion = 'Invoke-WaechterBibliotheken'; Weitere = [string[]]@('Get-WaechterKomplettScanWurzeln') }
)

function Test-WaechterFunktion {
    param([string]$Name)
    return ($null -ne (Get-Command -Name $Name -CommandType Function -ErrorAction SilentlyContinue))
}

foreach ($tabellenEintrag in $modulTabelle) {
    $schonLadeFehler = $false
    foreach ($vorhandenerFehler in $ladeFehler) {
        if ([string]::Equals([string]$vorhandenerFehler.Name, [string]$tabellenEintrag.Name, [System.StringComparison]::OrdinalIgnoreCase)) { $schonLadeFehler = $true; break }
    }
    if ($schonLadeFehler) { continue }
    $fehlendeFunktion = $null
    if (-not (Test-WaechterFunktion $tabellenEintrag.Funktion)) { $fehlendeFunktion = 'Einstiegsfunktion ' + $tabellenEintrag.Funktion + ' fehlt.' }
    else {
        foreach ($weitereFunktion in $tabellenEintrag.Weitere) {
            if (-not (Test-WaechterFunktion $weitereFunktion)) { $fehlendeFunktion = 'Funktion ' + $weitereFunktion + ' fehlt.'; break }
        }
    }
    if ($null -eq $fehlendeFunktion) { continue }
    $ladeFehler.Add([pscustomobject]@{ Name = $tabellenEintrag.Name; Datei = [System.IO.Path]::Combine($modulOrdner, $tabellenEintrag.Name + '.ps1'); Fehler = $fehlendeFunktion })
}

$scanModi = @('Scan', 'ProjektScan', 'KomplettScan')
if ($scanModi -notcontains $Modus) {
    foreach ($lf in $ladeFehler) { Add-WaechterVorStartMeldung -Typ Fehler -Text ('Moduldatei nicht geladen: ' + $lf.Datei + ' - ' + $lf.Fehler) }
}

$komplettOhneBibliotheken = $false
$komplettWurzelAbbruch = $null
$komplettEinschraenkung = $null
$projekteLadeFehler = $false
$komplettWurzeln = $null

function Test-WaechterKomplettWurzelRueckgabe {
    param([AllowNull()][object]$Rueckgabe)
    if ($null -eq $Rueckgabe) { return $false }
    if ($Rueckgabe -is [string] -or $Rueckgabe -is [System.Collections.IEnumerable]) { return $false }
    try {
        return ($null -ne $Rueckgabe.PSObject.Properties['Projektwurzeln'] -and $null -ne $Rueckgabe.PSObject.Properties['Alle'])
    } catch { return $false }
}

if ($Modus -eq 'KomplettScan') {
    foreach ($lf in $ladeFehler) {
        if ([string]::Equals([string]$lf.Name, 'Bibliotheken', [System.StringComparison]::OrdinalIgnoreCase)) { $komplettOhneBibliotheken = $true }
        elseif ([string]::Equals([string]$lf.Name, 'Projekte', [System.StringComparison]::OrdinalIgnoreCase)) { $projekteLadeFehler = $true }
    }
    if (-not $komplettOhneBibliotheken) {
        $wurzelFunktion = 'Get-WaechterKomplettScanWurzeln'
        $wurzelVorzeitig = 'Aufruf endete vorzeitig (break, continue oder exit).'
        $wurzelFertig = $false; $wurzelGefangen = $false
        try {
            try {
                foreach ($wurzelEinmal in 1) {
                    if ($gueltigePfade.Count -gt 0) { $komplettWurzeln = Get-WaechterKomplettScanWurzeln -ProjektPfade ([string[]]$gueltigePfade.ToArray()) }
                    else { $komplettWurzeln = Get-WaechterKomplettScanWurzeln }
                    $wurzelFertig = $true
                }
                $wurzelGefangen = $true
            } catch {
                $wurzelGefangen = $true
                $wurzelText = 'unbekannter Fehler'; $wurzelStelle = ''
                try { $wurzelBeschreibung = Get-WaechterFehlerBeschreibung -Fehler $_; $wurzelText = [string]$wurzelBeschreibung.Text; $wurzelStelle = [string]$wurzelBeschreibung.Stelle } catch { }
                $komplettWurzelAbbruch = [pscustomobject]@{ Text = ($wurzelFunktion + ': ' + $wurzelText); Stelle = $wurzelStelle }
            } finally {
                if (-not $wurzelGefangen) { throw $wurzelVorzeitig }
            }
        } catch {
            if ($null -eq $komplettWurzelAbbruch) { $komplettWurzelAbbruch = [pscustomobject]@{ Text = ($wurzelFunktion + ': ' + $wurzelVorzeitig); Stelle = '' } }
        }
        if ($null -eq $komplettWurzelAbbruch) {
            $wurzelMangel = $null
            if (-not $wurzelFertig) { $wurzelMangel = $wurzelVorzeitig }
            elseif ($null -eq $komplettWurzeln) { $wurzelMangel = 'keine Rueckgabe.' }
            elseif (-not (Test-WaechterKomplettWurzelRueckgabe $komplettWurzeln)) { $wurzelMangel = 'Rueckgabe ist kein einzelnes Objekt mit Projektwurzeln und Alle.' }
            if ($null -ne $wurzelMangel) { $komplettWurzelAbbruch = [pscustomobject]@{ Text = ($wurzelFunktion + ': ' + $wurzelMangel); Stelle = '' } }
        }
    }
}
if ($komplettOhneBibliotheken -or $null -ne $komplettWurzelAbbruch) {
    $ersatzQuelle = 'die angegebenen Pfade'
    if ($gueltigePfade.Count -eq 0) {
        $ersatzQuelle = 'die Standard-Projektordner'
        $kontextParameter['ProjektPfade'] = ConvertTo-WaechterPfadArray (Get-WaechterStandardProjektPfade)
    }
    if (-not $projekteLadeFehler) {
        $komplettEinschraenkung = 'KomplettScan eingeschraenkt: modules\Bibliotheken.ps1 ist nicht nutzbar. Projekte prueft nur ' + $ersatzQuelle + '; Bibliotheken, NuGet-Pakete und Erweiterungen werden nicht geprueft.'
        if ($MitDefender) { $komplettEinschraenkung += ' Die Defender-Pruefung entfaellt.' }
    }
    $kontextParameter['BibliotheksWurzeln'] = [string[]]@()
    $kontextParameter['MitDefender'] = $false
    $Kontext = New-WaechterKontext @kontextParameter
} elseif ($Modus -eq 'KomplettScan') {
    foreach ($h in $komplettWurzeln.Hinweise) {
        if (-not [string]::IsNullOrWhiteSpace([string]$h)) { Add-WaechterVorStartMeldung -Typ Warnung -Text ([string]$h) }
    }
    $kontextParameter['ProjektPfade'] = ConvertTo-WaechterPfadArray $komplettWurzeln.Projektwurzeln
    $kontextParameter['BibliotheksWurzeln'] = ConvertTo-WaechterPfadArray $komplettWurzeln.Alle
    $kontextParameter['MitDefender'] = [bool]$MitDefender
    $Kontext = New-WaechterKontext @kontextParameter
}

foreach ($netzWurzel in $Kontext.NetzwerkPfade) {
    $netzText = [string]$netzWurzel
    if ([string]::IsNullOrWhiteSpace($netzText)) { continue }
    $schonGemeldet = $false
    foreach ($vorMeldung in $script:WaechterVorStartMeldungen) { if (([string]$vorMeldung.Text).Contains($netzText)) { $schonGemeldet = $true; break } }
    if (-not $schonGemeldet) { Add-WaechterVorStartMeldung -Typ Warnung -Text ('Wurzel uebersprungen: ' + $netzText + ' - ' + $script:WaechterNetzwerkPfadGrund) }
}
if ($null -ne $Kontext -and $null -ne $Kontext.PSObject.Properties['Hinweise']) {
    foreach ($kontextHinweis in $Kontext.Hinweise) {
        $hinweisText = [string]$kontextHinweis
        if ([string]::IsNullOrWhiteSpace($hinweisText)) { continue }
        $schonGemeldet = $false
        foreach ($vorMeldung in $script:WaechterVorStartMeldungen) { if ([string]::Equals([string]$vorMeldung.Text, $hinweisText, [System.StringComparison]::Ordinal)) { $schonGemeldet = $true; break } }
        if (-not $schonGemeldet) { Add-WaechterVorStartMeldung -Typ Warnung -Text $hinweisText }
    }
}

function Get-WaechterFundTitelKurz {
    param($Fund)
    return ('[{0}] {1}  ({2})' -f $Fund.Schwere, $Fund.Titel, (Get-WaechterKurztext $Fund.Ort 90))
}

function Invoke-WaechterScanLauf {
    $namen = @('Persistenz', 'System', 'Projekte')
    if ($Kontext.Modus -eq 'ProjektScan') { $namen = @('Projekte') }
    elseif ($Kontext.Modus -eq 'KomplettScan') { $namen = @('Projekte', 'Bibliotheken') }
    elseif ($OhneProjekte) { $namen = @('Persistenz', 'System') }
    $module = @($modulTabelle | Where-Object { $namen -contains $_.Name })

    Send-WaechterEreignis -Typ 'start' -Daten ([ordered]@{ version = $script:WaechterVersion; modus = $Kontext.Modus; istAdmin = $Kontext.IstAdmin; zeit = (Get-WaechterZeitText $Kontext.Startzeit); module = [string[]]@($module | ForEach-Object { $_.Name }) })
    Show-WaechterBanner
    Send-WaechterVorStartMeldungen
    Show-WaechterAdminHinweis
    if ($Kontext.Modus -eq 'KomplettScan') {
        $mitDefenderText = 'nein'; if ($Kontext.MitDefender) { $mitDefenderText = 'ja' }
        Write-WaechterStatus -Typ Info ('KomplettScan-Wurzeln: ' + ($Kontext.BibliotheksWurzeln -join '; ') + '   Projektwurzeln: ' + ($Kontext.ProjektPfade -join '; ') + '   Defender-Pruefung: ' + $mitDefenderText)
        if ($null -ne $komplettEinschraenkung) { Write-WaechterStatus -Typ Warnung $komplettEinschraenkung }
        elseif (-not $komplettOhneBibliotheken -and $null -eq $komplettWurzelAbbruch -and $Kontext.BibliotheksWurzeln.Count -eq 0) { Write-WaechterStatus -Typ Warnung 'Keine KomplettScan-Wurzel gefunden (angegebene bzw. Standard-Wurzeln fehlen).' }
    } elseif ($module | Where-Object { $_.Name -eq 'Projekte' }) {
        $quelle = 'Standardordner'; if ($Kontext.ProjektPfadeExplizit) { $quelle = 'angegeben' }
        Write-WaechterStatus -Typ Info ('Projektordner (' + $quelle + '): ' + ($Kontext.ProjektPfade -join '; '))
    }

    $sammlung = New-WaechterFundSammlung
    $modulInfos = [System.Collections.Generic.List[object]]::new()
    $unvollNichtGeladen = [System.Collections.Generic.List[string]]::new()
    $unvollAbgebrochen = [System.Collections.Generic.List[string]]::new()

    $script:WaechterAktuellesModul = 'Engine'
    foreach ($r in $umgebungRisiken) {
        $f = New-WaechterFund -Modul Engine -Kategorie 'Engine-Umgebung' -Schwere Kritisch -Titel ('Gefaehrliche Umgebungsvariable im Scanner-Prozess: ' + $r.Name) `
            -Beschreibung 'Diese Variable laedt fremden Code in .NET-Programme, auch in PowerShell und in diesen Scanner. Schadsoftware nutzt das, um sich in Programme einzuklinken und Ergebnisse zu verfaelschen. Die Ergebnisse dieses Laufs sind deshalb nicht vertrauenswuerdig.' `
            -Ort 'Engine:Prozessumgebung' -Name $r.Name -Wert $r.Wert -Indikatoren @('engine-umgebung') -OhneWhitelist `
            -Empfehlung 'Variable unter HKCU\Environment bzw. HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment entfernen (Systemsteuerung > Umgebungsvariablen), neu anmelden und erneut scannen. Den Scanner nur ueber Start-Waechter.cmd oder die App starten.'
        [void](Add-WaechterFundSammlung -Sammlung $sammlung -Fund $f)
    }
    foreach ($lf in $ladeFehler) {
        $f = New-WaechterFund -Modul Engine -Kategorie 'Engine-Fehler' -Schwere Mittel -Titel ('Moduldatei konnte nicht geladen werden: ' + [System.IO.Path]::GetFileName($lf.Datei)) `
            -Beschreibung 'Ein Teil des Scanners konnte nicht geladen werden. Die zugehoerigen Pruefungen fehlen in diesem Bericht.' -Ort $lf.Datei -Wert $lf.Fehler -OhneWhitelist `
            -Empfehlung 'Scanner-Dateien pruefen bzw. neu herunterladen; tools\Fix-Encoding.ps1 ausfuehren.'
        [void](Add-WaechterFundSammlung -Sammlung $sammlung -Fund $f)
        Write-WaechterStatus -Typ Fehler ('Moduldatei nicht geladen: ' + $lf.Datei + ' - ' + $lf.Fehler)
    }
    $modulLadeFehler = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($lf in $ladeFehler) { if (-not $modulLadeFehler.ContainsKey([string]$lf.Name)) { $modulLadeFehler.Add([string]$lf.Name, $lf) } }
    $nutzbar = 0
    foreach ($eintrag in $module) {
        if ($null -ne $komplettWurzelAbbruch -and [string]::Equals([string]$eintrag.Name, 'Bibliotheken', [System.StringComparison]::Ordinal)) { continue }
        if (-not $modulLadeFehler.ContainsKey($eintrag.Name) -and (Test-WaechterFunktion $eintrag.Funktion)) { $nutzbar++ }
    }

    foreach ($eintrag in $module) {
        $modulLf = $null
        if ($modulLadeFehler.TryGetValue($eintrag.Name, [ref]$modulLf)) {
            $ladeText = 'Moduldatei nicht geladen: modules\' + $eintrag.Name + '.ps1 - ' + (Get-WaechterKurztext ([string]$modulLf.Fehler) 500)
            $modulInfos.Add([ordered]@{ Name = $eintrag.Name; Status = 'fehler'; DauerMs = [long]0; Anzahl = 0; Fehler = $ladeText; PruefFehler = 0 })
            Send-WaechterEreignis -Typ 'modul' -Daten ([ordered]@{ name = $eintrag.Name; status = 'fehler'; dauerMs = [long]0; anzahl = 0; fehler = $ladeText })
            $unvollNichtGeladen.Add([string]$eintrag.Name)
            continue
        }
        if ($Kontext.Modus -eq 'KomplettScan' -and $eintrag.Name -eq 'Projekte' -and $Kontext.ProjektPfade.Count -eq 0) {
            $modulInfos.Add([ordered]@{ Name = $eintrag.Name; Status = 'fertig'; DauerMs = [long]0; Anzahl = 0; Fehler = $null; PruefFehler = 0 })
            Send-WaechterEreignis -Typ 'modul' -Daten ([ordered]@{ name = $eintrag.Name; status = 'fertig'; dauerMs = [long]0; anzahl = 0; fehler = $null })
            Write-WaechterStatus -Typ Info 'Keine Projektwurzel: Modul Projekte hat nichts zu pruefen.'
            continue
        }
        $wurzelAbbruchHier = ($null -ne $komplettWurzelAbbruch -and [string]::Equals([string]$eintrag.Name, 'Bibliotheken', [System.StringComparison]::Ordinal))
        $script:WaechterAktuellesModul = $eintrag.Name
        if (-not $wurzelAbbruchHier) {
            Send-WaechterEreignis -Typ 'modul' -Daten ([ordered]@{ name = $eintrag.Name; status = 'laeuft'; dauerMs = $null; anzahl = $null; fehler = $null })
            Write-WaechterStatus -Typ Schritt ('Modul ' + $eintrag.Name + ' ...')
        }
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $zaehler = @{ Anzahl = 0; Ungueltig = 0; Fehlerstrom = 0; ErsterFehler = $null; Nativ = 0; NativErster = $null }
        $status = 'fertig'; $fehlerText = $null; $abbruch = $false
        $pruefFehlerVorher = $script:WaechterPruefFehler.Count
        $modulPruefung = 'Modul ' + $eintrag.Name
        if ($wurzelAbbruchHier) {
            $status = 'fehler'; $abbruch = $true
            $fehlerText = [string]$komplettWurzelAbbruch.Text + [string]$komplettWurzelAbbruch.Stelle
            $script:WaechterPruefFehler.Add([pscustomobject]@{ Modul = $eintrag.Name; Pruefung = $modulPruefung; Fehler = [string]$komplettWurzelAbbruch.Text })
            Write-WaechterStatus -Typ Warnung ("Pruefung '{0}' fehlgeschlagen: {1}{2}" -f $modulPruefung, (ConvertTo-WaechterAnzeigeText ([string]$komplettWurzelAbbruch.Text)), [string]$komplettWurzelAbbruch.Stelle)
        } elseif (-not (Test-WaechterFunktion $eintrag.Funktion)) {
            $status = 'fehler'; $fehlerText = ('Einstiegsfunktion ' + $eintrag.Funktion + ' fehlt.')
        } else {
            try {
                & $eintrag.Funktion -Kontext $Kontext 2>&1 | ForEach-Object {
                    if ($null -eq $_) { return }
                    if ($_ -is [System.Management.Automation.ErrorRecord]) {
                        if (([string]$_.FullyQualifiedErrorId).StartsWith('NativeCommandError', [System.StringComparison]::Ordinal)) {
                            $zaehler.Nativ++
                            if ($null -eq $zaehler.NativErster) { $zaehler.NativErster = $_ }
                            return
                        }
                        $zaehler.Fehlerstrom++
                        if ($null -eq $zaehler.ErsterFehler) { $zaehler.ErsterFehler = $_ }
                        Write-WaechterElementFehler -Kontext $Kontext -Pruefung $modulPruefung -Fehler $_
                        return
                    }
                    $aufnahme = Add-WaechterFundSammlung -Sammlung $sammlung -Fund $_
                    if ($aufnahme -eq 'ungueltig') { $zaehler.Ungueltig++ }
                    elseif ($aufnahme -ne 'doppelt') { $zaehler.Anzahl++ }
                }
            } catch {
                $status = 'fehler'; $abbruch = $true
                $abbruchFehler = Get-WaechterFehlerBeschreibung -Fehler $_
                $fehlerText = [string]$abbruchFehler.Text + [string]$abbruchFehler.Stelle
                $script:WaechterPruefFehler.Add([pscustomobject]@{ Modul = $eintrag.Name; Pruefung = $modulPruefung; Fehler = [string]$abbruchFehler.Text })
                Write-WaechterStatus -Typ Warnung ("Pruefung '{0}' fehlgeschlagen: {1}{2}" -f $modulPruefung, (ConvertTo-WaechterAnzeigeText ([string]$abbruchFehler.Text)), [string]$abbruchFehler.Stelle)
            }
        }
        $uhr.Stop()
        Complete-WaechterFortschritt
        if ($zaehler.Nativ -gt 0) {
            Write-WaechterElementFehler -Kontext $Kontext -Pruefung $modulPruefung -Fehler ('Ein externes Programm schrieb ' + $zaehler.Nativ + ' Zeile(n) auf stderr, erste: ' + (Get-WaechterFehlerstromText -Fehler $zaehler.NativErster))
        }
        $fehlerstromGesamt = $zaehler.Fehlerstrom + $zaehler.Nativ
        if (-not $abbruch -and $fehlerstromGesamt -gt 0) {
            $pfText = $null
            if ($null -ne $zaehler.ErsterFehler) { $pfText = [string](Get-WaechterFehlerBeschreibung -Fehler $zaehler.ErsterFehler).Text }
            else { $pfText = 'stderr eines externen Programms: ' + [string](Get-WaechterFehlerBeschreibung -Fehler $zaehler.NativErster).Text }
            if ($fehlerstromGesamt -gt 1) { $pfText += (' (insgesamt ' + $fehlerstromGesamt + ' Fehler)') }
            $script:WaechterPruefFehler.Add([pscustomobject]@{ Modul = $eintrag.Name; Pruefung = $modulPruefung; Fehler = $pfText })
        }
        Write-WaechterElementFehlerSumme -Kontext $Kontext
        $pruefFehler = $script:WaechterPruefFehler.Count - $pruefFehlerVorher
        $script:WaechterAktuellesModul = 'Engine'
        if ($status -eq 'fehler') {
            if ($abbruch) { $unvollAbgebrochen.Add([string]$eintrag.Name) } else { $unvollNichtGeladen.Add([string]$eintrag.Name) }
            $f = New-WaechterFund -Modul Engine -Kategorie 'Engine-Fehler' -Schwere Info -Titel ('Modul ' + $eintrag.Name + ' wurde nicht vollstaendig ausgefuehrt') `
                -Beschreibung 'Bei diesem Teil des Scans ist ein interner Fehler aufgetreten. Die Ergebnisse dieses Moduls koennen unvollstaendig sein.' `
                -Ort ('Engine:Modul:' + $eintrag.Name) -Wert $fehlerText -OhneWhitelist -Empfehlung 'Scan spaeter wiederholen; bleibt der Fehler, bitte melden.'
            [void](Add-WaechterFundSammlung -Sammlung $sammlung -Fund $f)
            Write-WaechterStatus -Typ Fehler ('Modul ' + $eintrag.Name + ': ' + $fehlerText)
        }
        if ($zaehler.Ungueltig -gt 0) {
            $f = New-WaechterFund -Modul Engine -Kategorie 'Engine-Fehler' -Schwere Info -Titel ('Modul ' + $eintrag.Name + ' lieferte ungueltige Objekte') `
                -Beschreibung 'Ein Modul hat Daten geliefert, die keine gueltigen Funde sind (oder eine Id ausserhalb von A-Z, a-z, 0-9, - mit hoechstens 80 Zeichen). Diese wurden verworfen.' `
                -Ort ('Engine:Modul:' + $eintrag.Name) -Wert ([string]$zaehler.Ungueltig + ' ungueltige Objekte') -OhneWhitelist -Empfehlung 'Hinweis fuer Entwickler: Modul darf nur New-WaechterFund-Objekte ausgeben.'
            [void](Add-WaechterFundSammlung -Sammlung $sammlung -Fund $f)
            Write-WaechterStatus -Typ Warnung ('Modul ' + $eintrag.Name + ': ' + $zaehler.Ungueltig + ' ungueltige Objekte verworfen.')
        }
        if ($pruefFehler -gt 0) { Write-WaechterStatus -Typ Warnung ('Modul ' + $eintrag.Name + ': ' + $pruefFehler + ' Einzelpruefung(en) fehlgeschlagen (siehe Log).') }
        $modulDauer = [long]$uhr.ElapsedMilliseconds
        if ($wurzelAbbruchHier) { $modulDauer = [long]0 }
        $info = [ordered]@{ Name = $eintrag.Name; Status = $status; DauerMs = $modulDauer; Anzahl = $zaehler.Anzahl; Fehler = $fehlerText; PruefFehler = $pruefFehler }
        $modulInfos.Add($info)
        Send-WaechterEreignis -Typ 'modul' -Daten ([ordered]@{ name = $eintrag.Name; status = $status; dauerMs = $info.DauerMs; anzahl = $info.Anzahl; fehler = $fehlerText })
        $farbe = 'Ok'; if ($status -ne 'fertig') { $farbe = 'Warnung' }
        Write-WaechterStatus -Typ $farbe ('Modul {0}: {1} Fund(e) in {2:N1} s' -f $eintrag.Name, $zaehler.Anzahl, ($info.DauerMs / 1000.0))
    }
    if ($nutzbar -eq 0) {
        $modulNamen = [string[]]@($module | ForEach-Object { [string]$_.Name })
        Stop-WaechterMitLaufzeitFehler ('Kein Modul dieses Scans konnte geladen werden (' + ($modulNamen -join ', ') + '). Dein PC wurde nicht geprueft. Installier die Scanner-Dateien bzw. die App neu und starte den Scan erneut.')
    }

    $sortiert = @($sammlung.Liste.ToArray() | Sort-Object -Property @{ Expression = 'SchwereRang'; Descending = $true }, @{ Expression = 'Modul'; Descending = $false }, @{ Expression = 'Kategorie'; Descending = $false }, @{ Expression = 'Ort'; Descending = $false })
    $zaehlung = Get-WaechterZaehlung $sortiert
    $dauer = [long]$gesamtUhr.ElapsedMilliseconds

    $jsonPfad = $null; $htmlPfad = $null
    if (-not $OhneBericht) {
        try {
            $jsonPfad = Export-WaechterBerichtJson -Funde $sortiert -Kontext $Kontext -Module $modulInfos.ToArray() -DauerMs $dauer
            if (Test-WaechterFunktion 'New-WaechterBericht') {
                $zielHtml = [System.IO.Path]::ChangeExtension($jsonPfad, '.html')
                try {
                    $r = New-WaechterBericht -Funde $sortiert -Kontext $Kontext -Module $modulInfos.ToArray() -DauerMs $dauer -JsonPfad $jsonPfad -HtmlPfad $zielHtml
                    if ($r -and [System.IO.File]::Exists([string]$r)) { $htmlPfad = [string]$r }
                } catch { Write-WaechterStatus -Typ Warnung ('HTML-Bericht konnte nicht erstellt werden: ' + $_.Exception.Message) }
            }
        } catch { Write-WaechterStatus -Typ Fehler ('Bericht konnte nicht gespeichert werden: ' + $_.Exception.Message) }
    }

    Show-WaechterZusammenfassung -Funde $sortiert -Zaehlung $zaehlung -ModulInfos $modulInfos -JsonPfad $jsonPfad -HtmlPfad $htmlPfad -DauerMs $dauer
    if ($unvollNichtGeladen.Count -gt 0 -or $unvollAbgebrochen.Count -gt 0) {
        $unvollTeile = [System.Collections.Generic.List[string]]::new()
        if ($unvollNichtGeladen.Count -gt 0) { $unvollTeile.Add('nicht geladen: ' + ($unvollNichtGeladen.ToArray() -join ', ')) }
        if ($unvollAbgebrochen.Count -gt 0) { $unvollTeile.Add('abgebrochen: ' + ($unvollAbgebrochen.ToArray() -join ', ')) }
        Write-WaechterStatus -Typ Warnung ('Scan unvollstaendig: ' + ($unvollTeile.ToArray() -join '; '))
    }
    Send-WaechterEreignis -Typ 'ende' -Daten ([ordered]@{ modus = $Kontext.Modus; anzahlFunde = $sortiert.Count; zaehlung = $zaehlung; berichtHtml = $htmlPfad; berichtJson = $jsonPfad; dauerMs = [long]$gesamtUhr.ElapsedMilliseconds })

    if ($Kontext.Fragen) {
        [void](Invoke-WaechterBerichtAngebot -HtmlPfad $htmlPfad -IstAdmin ([bool]$Kontext.IstAdmin))
        $handelbar = @($sortiert | Where-Object { (Test-WaechterFundMitAktion $_) -and $_.SchwereRang -ge 2 })
        if ($handelbar.Count -gt 0 -and (Test-WaechterFunktion 'Invoke-WaechterQuarantaene')) {
            if (Read-WaechterJaNein ("Es gibt {0} Fund(e) mit moeglicher Aktion. Jetzt Quarantaene/Bereinigung starten (jede Aktion wird einzeln bestaetigt)?" -f $handelbar.Count)) {
                Invoke-WaechterQuarantaene -Kontext $Kontext -Funde $handelbar
            }
        }
    }
}

function Show-WaechterZusammenfassung {
    param($Funde, $Zaehlung, $ModulInfos, $JsonPfad, $HtmlPfad, [long]$DauerMs)
    if ($jsonStream) { return }
    $linie = '-' * 66
    Microsoft.PowerShell.Utility\Write-Host ''
    Microsoft.PowerShell.Utility\Write-Host $linie -ForegroundColor DarkCyan
    Microsoft.PowerShell.Utility\Write-Host ('  Zusammenfassung  ({0:N1} s)' -f ($DauerMs / 1000.0)) -ForegroundColor Cyan
    $farben = @{ Kritisch = 'Magenta'; Hoch = 'Red'; Mittel = 'Yellow'; Niedrig = 'Gray'; Info = 'DarkGray' }
    foreach ($s in @('Kritisch', 'Hoch', 'Mittel', 'Niedrig', 'Info')) {
        Microsoft.PowerShell.Utility\Write-Host ('    {0,-9} {1,5}' -f $s, $Zaehlung[$s]) -ForegroundColor $farben[$s]
    }
    $wichtig = @($Funde | Where-Object { $_.SchwereRang -ge 2 } | Select-Object -First 15)
    if ($wichtig.Count -gt 0) {
        Microsoft.PowerShell.Utility\Write-Host '  Wichtigste Funde:' -ForegroundColor Cyan
        foreach ($f in $wichtig) { Microsoft.PowerShell.Utility\Write-Host ('    ' + (Get-WaechterFundTitelKurz $f)) -ForegroundColor $farben[[string]$f.Schwere] }
    } else {
        Microsoft.PowerShell.Utility\Write-Host '  Keine verdaechtigen Funde (Mittel oder hoeher).' -ForegroundColor Green
    }
    foreach ($mi in $ModulInfos) { Microsoft.PowerShell.Utility\Write-Host ('  Modul {0,-11} {1,-7} {2,7:N1} s  {3} Fund(e)' -f $mi.Name, $mi.Status, ($mi.DauerMs / 1000.0), $mi.Anzahl) -ForegroundColor DarkGray }
    if ($JsonPfad) { Microsoft.PowerShell.Utility\Write-Host ('  Bericht (JSON): ' + $JsonPfad) -ForegroundColor Gray }
    if ($HtmlPfad) { Microsoft.PowerShell.Utility\Write-Host ('  Bericht (HTML): ' + $HtmlPfad) -ForegroundColor Gray }
    Microsoft.PowerShell.Utility\Write-Host $linie -ForegroundColor DarkCyan
}

function Invoke-WaechterStatusModus {
    Send-WaechterEreignis -Typ 'start' -Daten ([ordered]@{ version = $script:WaechterVersion; modus = 'Status'; istAdmin = $Kontext.IstAdmin; zeit = (Get-WaechterZeitText $Kontext.Startzeit); module = [string[]]@() })
    Show-WaechterBanner
    Send-WaechterVorStartMeldungen
    $defender = [ordered]@{ echtzeit = $null; verhalten = $null; manipulationsschutz = $null; cloud = $null; pua = $null; probenUebermittlung = $null
                            signaturVersion = $null; signaturAlterTage = $null; letzterSchnellscan = $null; letzterVollscan = $null; aktiveBedrohungen = $null }
    if (Test-WaechterFunktion 'Get-WaechterDefenderStatus') {
        try {
            $d = Get-WaechterDefenderStatus -Kontext $Kontext
            if ($d -is [System.Collections.IDictionary]) { foreach ($k in @($d.Keys)) { $defender[[string]$k] = $d[$k] } }
            elseif ($null -ne $d) { foreach ($p in $d.PSObject.Properties) { $defender[$p.Name] = $p.Value } }
        } catch { Write-WaechterStatus -Typ Warnung ('Defender-Status nicht ermittelbar: ' + $_.Exception.Message) }
    }
    $scanStand = Get-WaechterBerichtStand -Modi @('Scan', 'ProjektScan')
    $komplettStand = Get-WaechterBerichtStand -Modi @('KomplettScan')
    $qAnzahl = $null
    if (Test-WaechterFunktion 'Get-WaechterQuarantaeneListe') {
        try { $qAnzahl = @(Get-WaechterQuarantaeneListe -Kontext $Kontext).Count } catch { Write-WaechterStatus -Typ Warnung ('Quarantaene-Liste nicht lesbar: ' + $_.Exception.Message) }
    }
    $status = [ordered]@{ istAdmin = $Kontext.IstAdmin; defender = $defender; letzterScan = $scanStand.Startzeit; letzterScanFunde = $scanStand.Funde
                          quarantaeneAnzahl = $qAnzahl; engineVersion = $script:WaechterVersion
                          letzterKomplettScan = $komplettStand.Startzeit; letzterKomplettScanFunde = $komplettStand.Funde }
    Send-WaechterEreignis -Typ 'status' -Daten $status
    if (-not $jsonStream) {
        Write-WaechterStatus -Typ Info ('Admin: ' + $Kontext.IstAdmin + '   Letzter Scan: ' + $scanStand.Startzeit + '   Letzter KomplettScan: ' + $komplettStand.Startzeit + '   Quarantaene-Eintraege: ' + $qAnzahl)
        foreach ($k in $defender.Keys) { Write-WaechterStatus -Typ Info ('Defender ' + $k + ': ' + $defender[$k]) }
    }
    Send-WaechterEreignis -Typ 'ende' -Daten ([ordered]@{ modus = 'Status'; anzahlFunde = $null; zaehlung = $null; berichtHtml = $null; berichtJson = $null; dauerMs = [long]$gesamtUhr.ElapsedMilliseconds })
}

function Get-WaechterBerichtFuerAktion {
    $pfad = $BerichtPfad
    if ([string]::IsNullOrWhiteSpace($pfad)) { $pfad = Get-WaechterNeuesterBericht }
    if ([string]::IsNullOrWhiteSpace($pfad)) { Stop-WaechterMitLaufzeitFehler ('Kein Bericht gefunden in ' + (Get-WaechterPfad -Art Berichte) + '. Bitte zuerst scannen.') }
    try { return (Import-WaechterBerichtJson -Pfad $pfad) }
    catch { Stop-WaechterMitLaufzeitFehler ('Bericht nicht lesbar: ' + $_.Exception.Message) }
}

function Get-WaechterAktionsStatusTyp {
    param([AllowNull()][object]$Ergebnis)
    $e = [string]$Ergebnis
    if ([string]::Equals($e, 'ok', [System.StringComparison]::OrdinalIgnoreCase)) { return 'Ok' }
    if ([string]::Equals($e, 'fehler', [System.StringComparison]::OrdinalIgnoreCase)) { return 'Fehler' }
    return 'Warnung'
}

function Assert-WaechterAktionsFunktion {
    param([Parameter(Mandatory = $true)][string[]]$Namen)
    foreach ($n in $Namen) {
        if (-not (Test-WaechterFunktion $n)) { Stop-WaechterMitLaufzeitFehler ('Funktion ' + $n + ' fehlt (modules\QuarantaeneBericht.ps1 nicht geladen?). Modus ' + $Kontext.Modus + ' nicht moeglich.') }
    }
}

function Invoke-WaechterAktionsModus {
    Send-WaechterEreignis -Typ 'start' -Daten ([ordered]@{ version = $script:WaechterVersion; modus = $Kontext.Modus; istAdmin = $Kontext.IstAdmin; zeit = (Get-WaechterZeitText $Kontext.Startzeit); module = [string[]]@() })
    Show-WaechterBanner
    Send-WaechterVorStartMeldungen
    switch ($Kontext.Modus) {
        'Vorschau'         { Assert-WaechterAktionsFunktion @('Get-WaechterVorschau') }
        'Quarantaene'      { if ($jsonStream -or ($Bestaetigt -and $idListe.Count -gt 0)) { Assert-WaechterAktionsFunktion @('Invoke-WaechterAktion') } else { Assert-WaechterAktionsFunktion @('Invoke-WaechterQuarantaene') } }
        'QuarantaeneListe' { Assert-WaechterAktionsFunktion @('Get-WaechterQuarantaeneListe') }
        'Wiederherstellen' { Assert-WaechterAktionsFunktion @('Invoke-WaechterWiederherstellung') }
    }
    switch ($Kontext.Modus) {
        'Vorschau' {
            $bericht = Get-WaechterBerichtFuerAktion
            $ziel = $idListe
            if ($ziel.Count -eq 0) { $ziel = [string[]]@($bericht.Funde | Where-Object { (Test-WaechterFundMitAktion $_) -and (Test-WaechterFundIdFormat ([string]$_.Id)) } | ForEach-Object { [string]$_.Id }) }
            $gefunden = Find-WaechterFundExakt -Funde $bericht.Funde -Ids $ziel
            foreach ($id in $ziel) {
                $fund = $gefunden[$id]
                if ($null -eq $fund) {
                    Send-WaechterEreignis -Typ 'vorschau' -Daten ([ordered]@{ id = $id; titel = $null; aktionTyp = $null; ort = $null; text = $null; fehler = 'Id nicht im Bericht gefunden.' })
                    Write-WaechterStatus -Typ Warnung ("Id nicht im Bericht gefunden: $id")
                    continue
                }
                $text = $null; $fehler = $null
                try {
                    $v = Get-WaechterVorschau -Fund $fund -Kontext $Kontext
                    $text = $v.Text; $fehler = $v.Fehler
                } catch { $fehler = 'Vorschau fehlgeschlagen: ' + $_.Exception.Message }
                Send-WaechterEreignis -Typ 'vorschau' -Daten ([ordered]@{ id = $fund.Id; titel = $fund.Titel; aktionTyp = $fund.Aktion.Typ; ort = $fund.Ort; text = $text; fehler = $fehler })
                if (-not $jsonStream) {
                    Write-WaechterStatus -Typ Schritt ($fund.Id + ': ' + $fund.Titel)
                    if ($text) { Microsoft.PowerShell.Utility\Write-Host $text }
                    if ($fehler) { Write-WaechterStatus -Typ Warnung $fehler }
                }
            }
        }
        'Quarantaene' {
            $bericht = Get-WaechterBerichtFuerAktion
            if ($jsonStream -or ($Bestaetigt -and $idListe.Count -gt 0)) {
                $gefunden = Find-WaechterFundExakt -Funde $bericht.Funde -Ids $idListe
                foreach ($id in $idListe) {
                    $fund = $gefunden[$id]
                    if ($null -eq $fund) {
                        Send-WaechterEreignis -Typ 'aktion' -Daten ([ordered]@{ id = $id; ergebnis = 'fehler'; text = 'Id nicht im Bericht gefunden.'; sicherung = $null; quarantaeneId = $null })
                        Write-WaechterStatus -Typ Warnung ("Id nicht im Bericht gefunden: $id")
                        continue
                    }
                    $r = $null
                    try { $r = Invoke-WaechterAktion -Fund $fund -Kontext $Kontext }
                    catch { $r = [pscustomobject]@{ Id = $fund.Id; Ergebnis = 'fehler'; Text = ('Aktion fehlgeschlagen: ' + $_.Exception.Message); Sicherung = $null; QuarantaeneId = $null } }
                    if ($null -eq $r) { $r = [pscustomobject]@{ Id = $fund.Id; Ergebnis = 'fehler'; Text = 'Keine Rueckmeldung der Aktion.'; Sicherung = $null; QuarantaeneId = $null } }
                    Send-WaechterEreignis -Typ 'aktion' -Daten ([ordered]@{ id = $fund.Id; ergebnis = [string]$r.Ergebnis; text = [string]$r.Text; sicherung = $r.Sicherung; quarantaeneId = $r.QuarantaeneId })
                    Write-WaechterStatus -Typ (Get-WaechterAktionsStatusTyp $r.Ergebnis) ($fund.Id + ': ' + $r.Text)
                }
            } else {
                $auswahl = @($bericht.Funde | Where-Object { (Test-WaechterFundMitAktion $_) -and (Test-WaechterFundIdFormat ([string]$_.Id)) })
                if ($idListe.Count -gt 0) { $g = Find-WaechterFundExakt -Funde $bericht.Funde -Ids $idListe; $auswahl = @($g.Values) }
                Invoke-WaechterQuarantaene -Kontext $Kontext -Funde $auswahl
            }
        }
        'QuarantaeneListe' {
            $eintraege = @(Get-WaechterQuarantaeneListe -Kontext $Kontext)
            foreach ($e in $eintraege) {
                Send-WaechterEreignis -Typ 'quarantaeneEintrag' -Daten ([ordered]@{ quarantaeneId = $e.QuarantaeneId; fundId = $e.FundId; titel = $e.Titel; aktionTyp = $e.AktionTyp; ort = $e.Ort; zeitpunkt = $e.Zeitpunkt; wiederherstellbar = [bool]$e.Wiederherstellbar })
                Write-WaechterStatus -Typ Info ('{0}  {1}  {2}  {3}' -f $e.QuarantaeneId, $e.Zeitpunkt, $e.AktionTyp, $e.Titel)
            }
            if ($eintraege.Count -eq 0) { Write-WaechterStatus -Typ Info 'Die Quarantaene ist leer.' }
        }
        'Wiederherstellen' {
            if ($jsonStream -or ($Bestaetigt -and $idListe.Count -gt 0)) {
                foreach ($qid in $idListe) {
                    $r = $null
                    try { $r = Invoke-WaechterWiederherstellung -Kontext $Kontext -QuarantaeneId $qid }
                    catch { $r = [pscustomobject]@{ Id = $null; Ergebnis = 'fehler'; Text = ('Wiederherstellung fehlgeschlagen: ' + $_.Exception.Message); Sicherung = $null; QuarantaeneId = $qid } }
                    if ($null -eq $r) { $r = [pscustomobject]@{ Id = $null; Ergebnis = 'fehler'; Text = 'Keine Rueckmeldung.'; Sicherung = $null; QuarantaeneId = $qid } }
                    $fid = $r.Id; if ([string]::IsNullOrEmpty([string]$fid)) { $fid = $qid }
                    Send-WaechterEreignis -Typ 'aktion' -Daten ([ordered]@{ id = $fid; ergebnis = [string]$r.Ergebnis; text = [string]$r.Text; sicherung = $r.Sicherung; quarantaeneId = $qid })
                    Write-WaechterStatus -Typ (Get-WaechterAktionsStatusTyp $r.Ergebnis) ($qid + ': ' + $r.Text)
                }
            } else {
                Invoke-WaechterWiederherstellung -Kontext $Kontext
            }
        }
    }
    Send-WaechterEreignis -Typ 'ende' -Daten ([ordered]@{ modus = $Kontext.Modus; anzahlFunde = $null; zaehlung = $null; berichtHtml = $null; berichtJson = $null; dauerMs = [long]$gesamtUhr.ElapsedMilliseconds })
}

try {
    switch ($Kontext.Modus) {
        'Scan'         { Invoke-WaechterScanLauf }
        'ProjektScan'  { Invoke-WaechterScanLauf }
        'KomplettScan' { Invoke-WaechterScanLauf }
        'Status'       { Invoke-WaechterStatusModus }
        default       { Invoke-WaechterAktionsModus }
    }
} catch {
    $meldung = $_.Exception.Message
    if ($_.InvocationInfo) { $meldung += (' (Zeile ' + $_.InvocationInfo.ScriptLineNumber + ')') }
    Stop-WaechterMitLaufzeitFehler ('Unerwarteter Fehler: ' + $meldung)
}
exit 0
