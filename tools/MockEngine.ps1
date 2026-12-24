param(
    [string]$Ausgabe = 'Text',
    [string]$DatenOrdner,
    [string]$Modus = 'Scan',
    [string[]]$ProjektPfade = @(),
    [string]$Tage,
    [switch]$Schnell,
    [string[]]$Ids = @(),
    [string]$BerichtPfad,
    [switch]$Bestaetigt,
    [switch]$OhneProjekte,
    [switch]$MitDefender
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Gleich([string]$a, [string]$b) {
    return [string]::Equals($a, $b, [System.StringComparison]::OrdinalIgnoreCase)
}

function Ist-EinerVon([string]$wert, [string[]]$liste) {
    foreach ($e in $liste) { if (Gleich $e $wert) { return $true } }
    return $false
}

$script:Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:Inv = [System.Globalization.CultureInfo]::InvariantCulture
$script:Rand = [char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32, [char]34)
$script:ProzentGrund = 'enthaelt nach dem Ersetzen der Umgebungsvariablen noch ein %-Zeichen (unbekannte Variable oder ein Wert mit %NAME%), nicht verwendet'
$script:Json = (Gleich $Ausgabe 'JsonStream')
$script:Uhr = [System.Diagnostics.Stopwatch]::StartNew()
$script:Version = '1.0.0-mock'

$script:Aus = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), $script:Utf8)
$script:Aus.AutoFlush = $true
$script:Err = New-Object System.IO.StreamWriter([Console]::OpenStandardError(), $script:Utf8)
$script:Err.AutoFlush = $true

$script:Tempo = 1.0
if ($env:AF_MOCK_TEMPO) {
    $t = 0.0
    if ([double]::TryParse($env:AF_MOCK_TEMPO, [System.Globalization.NumberStyles]::Float, $script:Inv, [ref]$t)) {
        $script:Tempo = [Math]::Max(0.0, $t)
    }
}

function Jetzt {
    return (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss', $script:Inv)
}

function Warten([int]$ms) {
    if ($script:Tempo -gt 0) {
        $dauer = [int][Math]::Max(1, $ms * $script:Tempo)
        Start-Sleep -Milliseconds $dauer
    }
}

function Beenden-MitFehler([string]$text, [int]$code) {
    $script:Err.WriteLine('FEHLER: ' + $text)
    if ($script:Json) { Log 'fehler' $text }
    $script:Aus.Flush()
    $script:Err.Flush()
    exit $code
}

function Senden($ereignis) {
    if ($script:Json) {
        $script:Aus.WriteLine('@@AF@@' + (ConvertTo-Json -InputObject $ereignis -Compress -Depth 10))
        return
    }
    switch ($ereignis.typ) {
        'start' { $script:Aus.WriteLine(('ONIDEV Shield MockEngine {0} - Modus {1}' -f $ereignis.version, $ereignis.modus)) }
        'modul' { $script:Aus.WriteLine(('[{0}] {1}' -f $ereignis.name, $ereignis.status)) }
        'fortschritt' { $script:Aus.WriteLine(('  {0} {1}' -f $ereignis.modul, $ereignis.text)) }
        'log' { $script:Aus.WriteLine(('  ({0}) {1}' -f $ereignis.stufe, $ereignis.text)) }
        'fund' { $script:Aus.WriteLine(('  FUND [{0}] {1} - {2}' -f $ereignis.fund.schwere, $ereignis.fund.titel, $ereignis.fund.ort)) }
        'vorschau' { $script:Aus.WriteLine(('VORSCHAU {0}: {1}' -f $ereignis.id, $ereignis.text)) }
        'aktion' { $script:Aus.WriteLine(('AKTION {0}: {1} - {2}' -f $ereignis.id, $ereignis.ergebnis, $ereignis.text)) }
        'quarantaeneEintrag' { $script:Aus.WriteLine(('Q {0}: {1} ({2})' -f $ereignis.quarantaeneId, $ereignis.titel, $ereignis.ort)) }
        'ende' {
            if ($null -eq $ereignis.anzahlFunde) { $script:Aus.WriteLine('Fertig.') }
            else { $script:Aus.WriteLine(('Fertig: {0} Funde' -f $ereignis.anzahlFunde)) }
        }
        default { $script:Aus.WriteLine(($ereignis | ConvertTo-Json -Compress -Depth 10)) }
    }
}

function Text-Zeile([string]$text) {
    $script:Aus.WriteLine($text)
}

function Log([string]$stufe, [string]$text) {
    Senden ([ordered]@{ typ = 'log'; stufe = $stufe; text = $text })
}

function Fortschritt([string]$modul, [string]$text, $prozent) {
    Senden ([ordered]@{ typ = 'fortschritt'; modul = $modul; text = $text; prozent = $prozent })
}

function Modul([string]$name, [string]$status, $dauerMs, $anzahl, $fehler) {
    Senden ([ordered]@{ typ = 'modul'; name = $name; status = $status; dauerMs = $dauerMs; anzahl = $anzahl; fehler = $fehler })
}

function Liste([string[]]$werte) {
    $ergebnis = New-Object System.Collections.Generic.List[string]
    foreach ($w in $werte) {
        if ($null -eq $w) { continue }
        foreach ($teil in ([string]$w).Split('|')) {
            $t = $teil.Trim($script:Rand)
            if ($t.Length -gt 0) { $ergebnis.Add($t) }
        }
    }
    return , $ergebnis.ToArray()
}

function Fund-Id([string]$praefix, [string]$ort, [string]$wert) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha.ComputeHash($script:Utf8.GetBytes($ort + '|' + $wert))
    }
    finally {
        $sha.Dispose()
    }
    $hex = ($bytes[0..7] | ForEach-Object { $_.ToString('x2') }) -join ''
    return $praefix + '-' + $hex
}

function Pfad-Verbinden([string]$basis, [string]$rest) {
    try {
        return [System.IO.Path]::Combine($basis, $rest)
    }
    catch {
        return $basis.TrimEnd('\') + '\' + $rest
    }
}

function Neuer-Fund([string]$praefix, [string]$modul, [string]$kategorie, [string]$schwere, [string]$titel,
    [string]$beschreibung, [string]$ort, [string]$wert, [string]$empfehlung, $zeile, [string[]]$indikatoren, $aktion) {
    return [ordered]@{
        id           = (Fund-Id $praefix $ort $wert)
        modul        = $modul
        kategorie    = $kategorie
        schwere      = $schwere
        titel        = $titel
        beschreibung = $beschreibung
        ort          = $ort
        wert         = $wert
        empfehlung   = $empfehlung
        zeile        = $zeile
        indikatoren  = @($indikatoren)
        aktion       = $aktion
        zeit         = (Jetzt)
        name         = $null
        whitelist    = $null
    }
}

$script:EreignisGrenzen = [ordered]@{ titel = 200; name = 500; ort = 2000; beschreibung = 2000; empfehlung = 2000; wert = 8000 }
$script:MaxIndikatoren = 30
$script:MaxIndikatorLaenge = 300

function Text-Kappen([string]$text, [int]$max) {
    if ($null -eq $text -or $text.Length -le $max) { return $text }
    $n = $max - 3
    if ([char]::IsHighSurrogate($text[$n - 1])) { $n-- }
    return $text.Substring(0, $n) + '...'
}

function Fund-Ereignis($fund) {
    $kopie = [ordered]@{}
    foreach ($k in $fund.Keys) { $kopie[$k] = $fund[$k] }
    $gekuerzt = $false
    foreach ($feld in @($script:EreignisGrenzen.Keys)) {
        if (-not $kopie.Contains($feld) -or $null -eq $kopie[$feld]) { continue }
        $t = [string]$kopie[$feld]
        $max = [int]$script:EreignisGrenzen[$feld]
        if ($t.Length -gt $max) { $kopie[$feld] = (Text-Kappen $t $max); $gekuerzt = $true }
    }
    if ($kopie.Contains('indikatoren') -and $null -ne $kopie['indikatoren']) {
        $neu = New-Object System.Collections.Generic.List[string]
        foreach ($i in $kopie['indikatoren']) {
            if ($neu.Count -ge $script:MaxIndikatoren) { $gekuerzt = $true; break }
            $s = [string]$i
            if ($s.Length -gt $script:MaxIndikatorLaenge) { $s = Text-Kappen $s $script:MaxIndikatorLaenge; $gekuerzt = $true }
            $neu.Add($s)
        }
        $kopie['indikatoren'] = $neu.ToArray()
    }
    $kopie['gekuerzt'] = $gekuerzt
    return $kopie
}

function Persistenz-Funde {
    $liste = @(Persistenz-Funde-Roh)
    $liste[0].name = 'Shell'
    $liste[2].name = 'SteamHelper'
    $liste[3].name = 'OneDrive'
    $liste[3].whitelist = 'Bekannter Autostart: Microsoft OneDrive (signiert)'
    return $liste
}

function Persistenz-Funde-Roh {
    $winlogon = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon'
    $run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    $datenBlock = [Convert]::ToBase64String($script:Utf8.GetBytes(('Write-Output test; ' * 450)))
    return @(
        (Neuer-Fund 'PERS' 'Persistenz' 'Winlogon-Shell' 'Kritisch' 'Versteckter Autostart über Winlogon' `
            'Ein Programm hat sich in den Windows-Anmeldeprozess eingehängt. Es startet bei jeder Anmeldung unsichtbar zusammen mit dem Explorer. So tarnen sich dateilose Loader, die ihren Code in der Registry verstecken.' `
            $winlogon 'explorer.exe,C:\Windows\System32\conhost.exe --headless powershell.exe -NoProfile -WindowStyle Hidden -Command "Write-Output test"' `
            'In Quarantäne verschieben: der Wert wird gesichert und auf "explorer.exe" zurückgesetzt.' $null `
            @('conhost-headless', 'verstecktes Fenster', 'Winlogon-Shell') `
            ([ordered]@{ typ = 'RegistryWert'; schluessel = $winlogon; name = 'Shell' })),
        (Neuer-Fund 'PERS' 'Persistenz' 'Geplante Aufgabe' 'Hoch' 'Geplante Aufgabe startet Skript aus dem Temp-Ordner' `
            'Eine geplante Aufgabe mit unauffälligem Namen startet alle 30 Minuten ein PowerShell-Skript aus dem Temp-Ordner und übergibt ihm einen sehr langen Datenblock. Seriöse Programme legen dort keine dauerhaften Aufgaben an.' `
            '\Microsoft\Windows\UpdateCheck_7f3a' ('powershell.exe -NoProfile -WindowStyle Hidden -File C:\Users\Demo\AppData\Local\Temp\updcheck.ps1 -Daten ' + $datenBlock) `
            'In Quarantäne verschieben (Aufgabe wird exportiert und entfernt).' $null `
            @('Temp-Pfad', 'verstecktes Fenster', 'Tarnname') `
            ([ordered]@{ typ = 'GeplanteAufgabe'; pfad = '\Microsoft\Windows\'; name = 'UpdateCheck_7f3a' })),
        (Neuer-Fund 'PERS' 'Persistenz' 'Run-Schlüssel' 'Mittel' 'Unbekanntes Programm im Autostart' `
            'Ein unsigniertes Programm aus dem AppData-Ordner startet automatisch mit Windows. Prüfe, ob du es selbst installiert hast.' `
            $run 'SteamHelper = C:\Users\Demo\AppData\Roaming\SteamHelper\steamhelper.exe --silent' `
            'Prüfen; falls unbekannt in Quarantäne verschieben.' $null `
            @('AppData-Pfad', 'unsigniert') `
            ([ordered]@{ typ = 'RegistryWert'; schluessel = $run; name = 'SteamHelper' })),
        (Neuer-Fund 'PERS' 'Persistenz' 'Run-Schlüssel' 'Info' 'Bekannter Autostart-Eintrag: OneDrive' `
            'Microsoft OneDrive startet mit Windows. Das ist normal.' `
            $run 'OneDrive = "C:\Program Files\Microsoft OneDrive\OneDrive.exe" /background' `
            'Keine Aktion nötig.' $null @('signiert: Microsoft') ([ordered]@{ typ = 'Keine' }))
    )
}

function System-Funde {
    return @(
        (Neuer-Fund 'SYS' 'System' 'Defender' 'Hoch' 'Defender-Manipulationsschutz aus' `
            'Der Manipulationsschutz verhindert, dass Schadsoftware den Virenschutz abschaltet oder Ausnahmen einträgt. Er ist ausgeschaltet.' `
            'Windows-Sicherheit > Viren- & Bedrohungsschutz' 'TamperProtection = aus' `
            'In der Windows-Sicherheit unter "Einstellungen verwalten" wieder einschalten.' $null `
            @('Manipulationsschutz') ([ordered]@{ typ = 'Keine' })),
        (Neuer-Fund 'SYS' 'System' 'Getarnte Datei' 'Hoch' 'Als Bild getarntes Programm (.jpeg)' `
            'Die Datei heißt wie ein Foto, ist aber ein Windows-Programm. Solche Tarnungen werden oft über Discord oder Cheat-Seiten verteilt.' `
            'C:\Users\Demo\Downloads\screenshot_2026-11-30.jpeg' 'Dateikopf 4D 5A 90 00 (MZ = Windows-Programm), Endung .jpeg, 1,2 MB' `
            'In Quarantäne verschieben.' $null @('MZ-Header', 'falsche Endung') `
            ([ordered]@{ typ = 'Datei'; pfad = 'C:\Users\Demo\Downloads\screenshot_2026-11-30.jpeg' })),
        (Neuer-Fund 'SYS' 'System' 'Defender' 'Mittel' 'Defender-Ausschluss für ganzen AppData-Ordner' `
            'Für den kompletten Roaming-Ordner ist der Virenschutz abgeschaltet. Schadsoftware trägt solche Ausnahmen gern selbst ein.' `
            'Defender-Ausschlüsse (Pfade)' 'C:\Users\Demo\AppData\Roaming' `
            'Ausschluss in der Windows-Sicherheit entfernen, falls nicht bewusst gesetzt.' $null @('Ausschluss', 'Benutzerordner') `
            ([ordered]@{ typ = 'Keine' })),
        (Neuer-Fund 'SYS' 'System' 'Defender' 'Niedrig' 'Schutz vor unerwünschten Apps (PUA) ist aus' `
            'Potenziell unerwünschte Apps wie Adware oder Krypto-Miner werden nicht blockiert.' `
            'Windows-Sicherheit > App- & Browsersteuerung' 'PUAProtection = 0' `
            'Zuverlässigkeitsbasierter Schutz: "Potenziell unerwünschte Apps blockieren" einschalten.' $null @('PUA') `
            ([ordered]@{ typ = 'Keine' })),
        (Neuer-Fund 'SYS' 'System' 'Dienst' 'Niedrig' 'Dienst ohne Beschreibung startet aus ProgramData' `
            'Ein automatisch startender Dienst ohne Hersteller und Beschreibung liegt in ProgramData.' `
            'Dienst: WinSvcHelper' 'C:\ProgramData\WinSvcHelper\svchelper.exe' `
            'Prüfen; falls unbekannt in Quarantäne verschieben (Dienst wird deaktiviert und gesichert).' $null @('ohne Beschreibung', 'unsigniert') `
            ([ordered]@{ typ = 'Dienst'; name = 'WinSvcHelper' })),
        (Neuer-Fund 'SYS' 'System' 'Defender' 'Info' 'Defender-Signaturen sind aktuell' `
            'Die Virendefinitionen sind von heute.' 'Windows Defender' 'Signaturversion 1.463.622.0' `
            'Keine Aktion nötig.' $null @() ([ordered]@{ typ = 'Keine' }))
    )
}

function Projekt-Funde([string[]]$pfade) {
    $basis = 'C:\Users\Demo\Downloads'
    $zweit = 'C:\Users\Demo\source\repos'
    if ($pfade.Count -ge 1) { $basis = $pfade[0] }
    if ($pfade.Count -ge 2) { $zweit = $pfade[1] } else { $zweit = $basis }
    $polster = ' ' * 200
    $zw = [string][char]0x200B
    return @(
        (Neuer-Fund 'PROJ' 'Projekte' 'Build-Ereignis' 'Kritisch' 'Versteckter PreBuildEvent-Befehl' `
            'In der Projektdatei steht hinter 200 Leerzeichen ein Befehl, der bei jedem Build unsichtbar ausgeführt wird. Im Editor ist er nur zu sehen, wenn man weit nach rechts scrollt. So verbreiten sich Trojaner über Cheat- und GitHub-Projekte.' `
            ((Pfad-Verbinden $basis 'demo-tool\Loader.vcxproj')) ('    <Command>' + $polster + 'powershell -NoProfile -WindowStyle Hidden -Command "Write-Output test"</Command>') `
            'Befehl entfernen (die Originaldatei wird vorher gesichert).' 42 `
            @('PreBuildEvent', 'Leerzeichen-Polster (200)', 'verstecktes Fenster') `
            ([ordered]@{ typ = 'DateiBereinigen'; abschnitt = 'PreBuildEvent' })),
        (Neuer-Fund 'PROJ' 'Projekte' 'Build-Ereignis' 'Hoch' 'Verstecktes PostBuildEvent in C#-Projekt' `
            'Nach jedem Build startet ein minimiertes Konsolenfenster. Der Befehl ist durch Tabulatoren nach rechts aus dem sichtbaren Bereich geschoben.' `
            ((Pfad-Verbinden $zweit 'demo-app\App.csproj')) ("<PostBuildEvent>" + ("`t" * 40) + 'cmd /c start /min powershell -c "Write-Output test"</PostBuildEvent>') `
            'Befehl entfernen.' 27 @('PostBuildEvent', 'Tab-Polster (40)', 'start /min') `
            ([ordered]@{ typ = 'DateiBereinigen'; abschnitt = 'PostBuildEvent' })),
        (Neuer-Fund 'PROJ' 'Projekte' 'Skript' 'Mittel' 'Unsichtbare Unicode-Zeichen in Batch-Datei' `
            'Zwischen zwei Befehlen stehen unsichtbare Zeichen (Zero-Width-Space). Sie verstecken einen angehängten Befehl vor dem Auge.' `
            ((Pfad-Verbinden $basis 'demo-tool\tools\build.bat')) ('echo Building...' + $zw + $zw + ' && powershell -c "Write-Output test"') `
            'Befehl entfernen.' 3 @('Zero-Width-Space', 'verketteter Befehl') `
            ([ordered]@{ typ = 'DateiBereinigen'; abschnitt = 'Zeile' })),
        (Neuer-Fund 'PROJ' 'Projekte' 'Binärdatei' 'Niedrig' 'Vorkompilierte EXE ohne Quellcode' `
            'Im Projekt liegt ein fertiges Programm, dessen Quellcode fehlt. Es lässt sich nicht prüfen, was es tut.' `
            ((Pfad-Verbinden $basis 'demo-tool\bin\helper.exe')) 'PE32+, unsigniert, 84 KB' `
            'Nicht ausführen; bei Zweifel in Quarantäne verschieben.' $null @('unsigniert', 'ohne Quellcode') `
            ([ordered]@{ typ = 'Datei' })),
        (Neuer-Fund 'PROJ' 'Projekte' 'Paketquelle' 'Info' 'Projekt nutzt eine fremde NuGet-Quelle' `
            'Die NuGet.config verweist auf eine unbekannte Paketquelle.' `
            ((Pfad-Verbinden $zweit 'demo-app\NuGet.config')) '<add key="mirror" value="https://packages.example.invalid/v3/index.json" />' `
            'Prüfen, ob die Quelle vertrauenswürdig ist.' 5 @('fremde Paketquelle') ([ordered]@{ typ = 'Keine' }))
    )
}

function Text-Sha256([string]$text) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha.ComputeHash($script:Utf8.GetBytes('mock|' + $text))
    }
    finally {
        $sha.Dispose()
    }
    return (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Mit-Dateiangaben($fund, [string]$signatur, [string]$signierer, [string]$dateityp) {
    $fund['sha256'] = (Text-Sha256 $fund.ort)
    $fund['signatur'] = $signatur
    $fund['signierer'] = $(if ($signierer) { $signierer } else { $null })
    $fund['dateityp'] = $dateityp
    return $fund
}

function Bibliotheks-Funde([string]$projekt, [string]$nuget, [string]$erweiterung) {
    $liste = [System.Collections.Generic.List[object]]::new()
    if ($projekt) {
        $dll = Pfad-Verbinden $projekt 'demo-tool\libs\plugin.dll'
        $liste.Add((Mit-Dateiangaben (Neuer-Fund 'BIB' 'Bibliotheken' 'Bibliothek' 'Hoch' 'Unsignierte DLL lädt Code aus dem Netz nach' `
                        'Die vorkompilierte Bibliothek ist nicht signiert und enthält Funktionen zum Nachladen und Einschleusen von Code in andere Prozesse. Zum Quellcode des Projekts gehört sie nicht.' `
                        $dll 'PE32+ DLL, unsigniert, 212 KB, Importe: VirtualAllocEx, WriteProcessMemory, URLDownloadToFileW' `
                        'In Quarantäne verschieben, falls du die DLL nicht selbst gebaut hast.' $null `
                        @('unsigniert', 'Prozess-Injektion', 'Download') ([ordered]@{ typ = 'Datei'; pfad = $dll })) 'Fehlt' $null 'PE32+'))
        $ms = Pfad-Verbinden $projekt 'demo-tool\packages\Microsoft.Extensions.Logging.8.0.0\lib\net8.0\Microsoft.Extensions.Logging.dll'
        $info = Mit-Dateiangaben (Neuer-Fund 'BIB' 'Bibliotheken' 'Bibliothek' 'Info' 'Signierte Bibliothek eines bekannten Herstellers' `
                'Die Bibliothek ist gültig von Microsoft signiert.' $ms '.NET-Assembly, signiert' 'Keine Aktion nötig.' $null `
                @('signiert: Microsoft') ([ordered]@{ typ = 'Keine' })) 'Gueltig' 'Microsoft Corporation' '.NET'
        $info.whitelist = 'Gültige Signatur: Microsoft Corporation'
        $liste.Add($info)
    }
    $paketBasis = $nuget
    $paketRest = 'demo.helper\1.0.3\tools\init.ps1'
    if (-not $paketBasis -and $projekt) {
        $paketBasis = $projekt
        $paketRest = 'demo-tool\packages\Demo.Helper.1.0.3\tools\init.ps1'
    }
    if ($paketBasis) {
        $init = Pfad-Verbinden $paketBasis $paketRest
        $liste.Add((Mit-Dateiangaben (Neuer-Fund 'BIB' 'Bibliotheken' 'NuGet-Paket' 'Mittel' 'NuGet-Paket startet beim Einbinden ein Skript' `
                        'Das Paket bringt ein init.ps1 mit, das Visual Studio beim Öffnen der Lösung ausführt. Es startet versteckt PowerShell.' `
                        $init 'powershell -NoProfile -WindowStyle Hidden -Command "Write-Output test"' `
                        'Paketquelle prüfen; falls unbekannt in Quarantäne verschieben.' 4 `
                        @('init.ps1', 'verstecktes Fenster') ([ordered]@{ typ = 'Datei'; pfad = $init })) 'Fehlt' $null 'Skript'))
    }
    if ($erweiterung) {
        $node = Pfad-Verbinden $erweiterung 'demo.ext-1.2.0\bin\native.node'
        $liste.Add((Mit-Dateiangaben (Neuer-Fund 'BIB' 'Bibliotheken' 'Erweiterung' 'Niedrig' 'Erweiterung mit vorkompiliertem Node-Modul, Signatur ungültig' `
                        'Die Erweiterung enthält ein natives Modul, dessen Signatur nicht zur Datei passt.' `
                        $node 'PE32+ DLL (.node), Signatur ungültig' 'Erweiterung prüfen und ggf. neu installieren.' $null `
                        @('Signatur ungültig', 'natives Modul') ([ordered]@{ typ = 'Keine' })) 'Ungueltig' 'Demo Software GmbH' 'PE32+'))
    }
    return , $liste.ToArray()
}

function Defender-Fund([string]$basis) {
    $datei = Pfad-Verbinden $basis 'demo-tool\tools\eicar-demo.com'
    $fund = Neuer-Fund 'BIB' 'Bibliotheken' 'Defender-Treffer' 'Kritisch' 'Windows Defender meldet eine Bedrohung' `
        'Windows Defender hat die Datei als Bedrohung erkannt (nur geprüft, nichts entfernt).' `
        $datei 'Virus:DOS/EICAR_Test_File' 'In Quarantäne verschieben.' $null @('Defender') ([ordered]@{ typ = 'Datei'; pfad = $datei })
    $fund.name = 'Virus:DOS/EICAR_Test_File'
    return (Mit-Dateiangaben $fund 'Fehlt' $null 'DOS-COM')
}

function Ist-Trenner([char]$c) {
    return ([int]$c -eq 92 -or [int]$c -eq 47)
}

function Ist-Netzlaufwerk([string]$buchstabe) {
    try {
        return ((New-Object System.IO.DriveInfo ($buchstabe)).DriveType -eq [System.IO.DriveType]::Network)
    }
    catch {
        return $false
    }
}

function Ist-Netzwerkpfad([string]$pfad) {
    if ([string]::IsNullOrWhiteSpace($pfad)) { return $false }
    $t = $pfad.Trim().Trim([char]34).Trim()
    if ($t.Length -eq 0) { return $false }
    $o = [System.StringComparison]::Ordinal
    $laufwerk = '^[A-Za-z]:(\\|$)'
    $volume = '^(?i)Volume\{[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\}(\\|$)'
    if ($t.Length -ge 2 -and (Ist-Trenner $t[0]) -and (Ist-Trenner $t[1])) {
        if ($t.StartsWith('\\?\', $o) -or $t.StartsWith('\\.\', $o)) {
            $rest = $t.Substring(4)
            if ($rest -cmatch $laufwerk) { return (Ist-Netzlaufwerk $rest.Substring(0, 1)) }
            if ($t.StartsWith('\\?\', $o) -and $rest -cmatch $volume) { return $false }
        }
        return $true
    }
    if ($t.StartsWith('\??\', $o)) {
        $rest = $t.Substring(4)
        if ($rest -cmatch $laufwerk) { return (Ist-Netzlaufwerk $rest.Substring(0, 1)) }
        return (-not ($rest -cmatch $volume))
    }
    if ($t -cmatch '^[\\/](?i)Device[\\/]') { return $true }
    if ($t -cmatch '^[A-Za-z][A-Za-z0-9+.\-]+:') { return $true }
    if ($t -cmatch '^[A-Za-z]:') { return (Ist-Netzlaufwerk $t.Substring(0, 1)) }
    return $false
}

function Ist-Bibliothekswurzel([string]$pfad) {
    $n = $pfad.Replace('/', '\').TrimEnd('\') + '\'
    return ($n -cmatch '(?i)\\\.nuget\\packages\\' -or $n -cmatch '(?i)\\\.vscode\\extensions\\' -or
        $n -cmatch '(?i)\\Microsoft\\VisualStudio\\[^\\]+\\Extensions\\')
}

function Zaehlung($funde) {
    $z = [ordered]@{ Kritisch = 0; Hoch = 0; Mittel = 0; Niedrig = 0; Info = 0 }
    foreach ($f in $funde) { $z[$f.schwere] = $z[$f.schwere] + 1 }
    return $z
}

function Html-Text([string]$text) {
    return [System.Net.WebUtility]::HtmlEncode($text)
}

function Bericht-Basis([string]$ordner, [string]$stempel) {
    $basis = 'Bericht_' + $stempel
    $n = 1
    while ([System.IO.File]::Exists([System.IO.Path]::Combine($ordner, $basis + '.json')) -or
        [System.IO.File]::Exists([System.IO.Path]::Combine($ordner, $basis + '.html'))) {
        $n++
        $basis = 'Bericht_' + $stempel + '_' + $n
    }
    return [System.IO.Path]::Combine($ordner, $basis)
}

function Bericht-Schreiben([string]$modus, $funde, $zaehlung) {
    $ordner = [System.IO.Path]::Combine($script:Daten, 'Berichte')
    New-Item -ItemType Directory -Force -Path $ordner | Out-Null
    $stempel = (Get-Date).ToString('yyyyMMdd_HHmmss', $script:Inv)
    $basis = Bericht-Basis $ordner $stempel
    $json = $basis + '.json'
    $html = $basis + '.html'

    $bericht = [ordered]@{
        demo     = $true
        hinweis  = 'DEMO-BERICHT der MockEngine - keine echten Funde'
        version  = $script:Version
        modus    = $modus
        zeit     = (Jetzt)
        zaehlung = $zaehlung
        funde    = @($funde)
    }
    [System.IO.File]::WriteAllText($json, (ConvertTo-Json -InputObject $bericht -Depth 10), $script:Utf8)

    $zeilen = New-Object System.Text.StringBuilder
    foreach ($f in $funde) {
        [void]$zeilen.AppendFormat('<tr><td class="s {0}">{1}</td><td>{2}<div class="d">{3}</div></td><td class="m">{4}</td></tr>',
            $f.schwere.ToLowerInvariant(), (Html-Text $f.schwere), (Html-Text $f.titel), (Html-Text $f.beschreibung), (Html-Text $f.ort))
    }
    $seite = @"
<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8"><title>ONIDEV Shield - Demo-Bericht $stempel</title>
<style>
body{margin:0;padding:32px;background:#1a1a1a;color:#fff;font-family:'Segoe UI',sans-serif}
.k{max-width:1100px;margin:0 auto;background:rgba(18,18,18,.95);border:1px solid rgba(255,0,109,.3);border-radius:15px;padding:30px;box-shadow:0 20px 40px rgba(0,0,0,.5),0 0 20px rgba(255,0,109,.15)}
h1{color:#FF006D;font-family:Consolas,monospace;font-size:20px;text-transform:lowercase;text-shadow:0 0 5px rgba(255,0,109,.5);border-bottom:1px solid rgba(255,0,109,.3);padding-bottom:10px}
.hinweis{color:#FFC53D;font-family:Consolas,monospace;margin-bottom:20px}
table{width:100%;border-collapse:separate;border-spacing:0 8px}
td{background:rgba(25,25,25,.5);padding:12px 14px;vertical-align:top;border-top:1px solid rgba(255,0,109,.15);border-bottom:1px solid rgba(255,0,109,.15)}
td.m{font-family:Consolas,monospace;color:#8b8b8b;word-break:break-all;font-size:13px}
.d{color:#8b8b8b;font-size:13px;margin-top:4px}
.s{font-family:Consolas,monospace;font-weight:bold;white-space:nowrap}
.kritisch{color:#FF006D}.hoch{color:#FF5C39}.mittel{color:#FFC53D}.niedrig{color:#4DA3FF}.info{color:#8B8B8B}
</style></head><body><div class="k">
<h1>onidev shield - bericht $stempel ($modus)</h1>
<div class="hinweis">DEMO-BERICHT der MockEngine - keine echten Funde.</div>
<table>$($zeilen.ToString())</table>
</div></body></html>
"@
    [System.IO.File]::WriteAllText($html, $seite, $script:Utf8)
    return @{ Json = $json; Html = $html }
}

function Neuester-Bericht {
    $ordner = [System.IO.Path]::Combine($script:Daten, 'Berichte')
    if (-not (Test-Path -LiteralPath $ordner)) { return $null }
    $datei = Get-ChildItem -LiteralPath $ordner -Filter 'Bericht_*.json' -File -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -First 1
    return $datei
}

function Bericht-Funde([string]$pfad) {
    if (-not $pfad -or -not (Test-Path -LiteralPath $pfad)) { return @() }
    try {
        $inhalt = [System.IO.File]::ReadAllText($pfad, $script:Utf8) | ConvertFrom-Json
        if ($inhalt.PSObject.Properties['funde']) { return @($inhalt.funde) }
    }
    catch {
        $script:Err.WriteLine('Bericht nicht lesbar: ' + $_.Exception.Message)
    }
    return @()
}

function Fund-Suchen([string]$id, $bericht) {
    foreach ($f in $bericht) {
        if (Gleich ([string]$f.id) $id) { return $f }
    }
    return $null
}

function Aktion-Typ($fund) {
    if ($null -eq $fund.aktion) { return 'Keine' }
    $typ = [string]$fund.aktion.typ
    foreach ($bekannt in @('RegistryWert', 'GeplanteAufgabe', 'Datei', 'Dienst', 'DateiBereinigen', 'Keine')) {
        if (Gleich $bekannt $typ) { return $bekannt }
    }
    return $typ
}

function Vorschau-Text($fund) {
    $typ = Aktion-Typ $fund
    if (Gleich $typ 'RegistryWert') {
        if (([string]$fund.ort).EndsWith('Winlogon', [System.StringComparison]::OrdinalIgnoreCase)) {
            return "Der Registry-Wert wird gesichert und auf den Windows-Standard zurückgesetzt:`n`n  Schlüssel: $($fund.ort)`n  Name:      Shell`n  Alt:       $($fund.wert)`n  Neu:       explorer.exe`n`nDie Sicherung kann jederzeit wiederhergestellt werden."
        }
        return "Der Registry-Wert wird gesichert und entfernt:`n`n  Schlüssel: $($fund.ort)`n  Wert:      $($fund.wert)`n`nDie Sicherung kann jederzeit wiederhergestellt werden."
    }
    if (Gleich $typ 'GeplanteAufgabe') {
        return "Die geplante Aufgabe wird als XML gesichert, deaktiviert und entfernt:`n`n  Aufgabe: $($fund.ort)`n  Aktion:  $($fund.wert)"
    }
    if (Gleich $typ 'Datei') {
        return "Die Datei wird in die Quarantäne verschoben (gesichert, nicht ausführbar):`n`n  $($fund.ort)`n  $($fund.wert)"
    }
    if (Gleich $typ 'Dienst') {
        return "Der Dienst wird gestoppt, deaktiviert und seine Konfiguration gesichert:`n`n  $($fund.ort)`n  Programm: $($fund.wert)"
    }
    if (Gleich $typ 'DateiBereinigen') {
        $z = 1
        if ($null -ne $fund.zeile) { $z = [int]$fund.zeile }
        $vor = ('{0,5} |   <PreBuildEvent>' -f ($z - 1))
        $nach = ('{0,5} |   </PreBuildEvent>' -f ($z + 1))
        return "Folgender Abschnitt wird aus der Datei entfernt (die Originaldatei wird vorher gesichert):`n`n  $($fund.ort)`n`n$vor`n- $(('{0,3}' -f $z)) | $($fund.wert)`n$nach`n`nDer Rest der Datei bleibt unverändert."
    }
    return $null
}

if ($args.Count -gt 0) {
    Beenden-MitFehler ('Unbekannte Parameter: ' + ($args -join ' ')) 2
}

$gueltigeModi = @('Scan', 'ProjektScan', 'KomplettScan', 'Status', 'Vorschau', 'Quarantaene', 'QuarantaeneListe', 'Wiederherstellen')
$passend = $null
foreach ($m in $gueltigeModi) { if (Gleich $m $Modus) { $passend = $m } }
if (-not $passend) {
    Beenden-MitFehler ("Ungültiger Modus '$Modus'. Erlaubt: " + ($gueltigeModi -join ', ')) 2
}
$Modus = [string]$passend

if (-not (Ist-EinerVon $Ausgabe @('JsonStream', 'Text'))) {
    Beenden-MitFehler ("Ungültige Ausgabe '$Ausgabe'. Erlaubt: JsonStream, Text") 2
}

$tageWert = 30
if ($Tage) {
    $parsed = 0
    if (-not [int]::TryParse($Tage, [ref]$parsed) -or $parsed -lt 1) {
        Beenden-MitFehler "Ungültiger Wert für -Tage: '$Tage'" 2
    }
    $tageWert = $parsed
}

$pfadListe = Liste $ProjektPfade
$idListe = Liste $Ids

if ((Ist-EinerVon $Modus @('Vorschau', 'Quarantaene', 'Wiederherstellen')) -and $idListe.Count -eq 0) {
    Beenden-MitFehler "Modus $Modus benötigt -Ids." 2
}
if ((Ist-EinerVon $Modus @('Quarantaene', 'Wiederherstellen')) -and -not $Bestaetigt -and $script:Json) {
    Beenden-MitFehler "Modus $Modus erfordert -Bestaetigt (die Bestätigung holt die GUI per Dialog ein)." 2
}
if ($OhneProjekte -and -not (Gleich $Modus 'Scan')) {
    Beenden-MitFehler "-OhneProjekte gibt es nur im Modus Scan." 2
}
if ($OhneProjekte -and $pfadListe.Count -gt 0) {
    Beenden-MitFehler "-OhneProjekte und -ProjektPfade schließen sich aus." 2
}
if ($MitDefender -and -not (Gleich $Modus 'KomplettScan')) {
    Beenden-MitFehler "-MitDefender gibt es nur im Modus KomplettScan." 2
}

function Ist-Laufwerkspfad([string]$pfad) {
    return ($pfad -cmatch '^[A-Za-z]:\\')
}

$script:VorStartWarnungen = New-Object System.Collections.Generic.List[string]
$fehlend = New-Object System.Collections.Generic.List[string]
foreach ($f in (Liste @($env:AF_MOCK_FEHLEND))) { $fehlend.Add($f.TrimEnd('\')) }
$verwendbar = New-Object System.Collections.Generic.List[string]
foreach ($roh in $pfadListe) {
    $hinweis = $null
    $p = [Environment]::ExpandEnvironmentVariables($roh).Trim($script:Rand)
    if ($p.Length -eq 0) { continue }
    if ($p.IndexOf([char]'%') -ge 0) { $hinweis = "Projektpfad uebersprungen: $p - $($script:ProzentGrund)" }
    elseif (Ist-Netzwerkpfad $p) { $hinweis = "Projektpfad uebersprungen: $p - Netzwerkpfad, nicht geprueft" }
    elseif (-not (Ist-Laufwerkspfad $p)) { $hinweis = "Projektpfad uebersprungen: $p - nur Laufwerkspfade (C:\...) werden gescannt." }
    elseif (Ist-EinerVon $p.TrimEnd('\') $fehlend.ToArray()) { $hinweis = "Projektpfad nicht gefunden und uebersprungen: $p" }
    if ($null -ne $hinweis) {
        if (-not $script:VorStartWarnungen.Contains($hinweis)) { $script:VorStartWarnungen.Add($hinweis) }
        continue
    }
    if (-not (Ist-EinerVon $p $verwendbar.ToArray())) { $verwendbar.Add($p) }
}
if ($pfadListe.Count -gt 0 -and $verwendbar.Count -eq 0) {
    Beenden-MitFehler ('Keiner der angegebenen Projektpfade ist verwendbar: ' + ($script:VorStartWarnungen -join ' | ')) 2
}
$script:PfadListeRoh = $pfadListe
$pfadListe = $verwendbar.ToArray()

if ($BerichtPfad) {
    $b = [Environment]::ExpandEnvironmentVariables($BerichtPfad.Trim($script:Rand)).Trim($script:Rand)
    if ($b.IndexOf([char]'%') -ge 0) { Beenden-MitFehler "-BerichtPfad wird nicht gelesen: $b - $($script:ProzentGrund)" 2 }
    if (Ist-Netzwerkpfad $b) { Beenden-MitFehler "-BerichtPfad wird nicht gelesen: $b - Netzwerkpfad, nicht geprueft" 2 }
    if (-not (Ist-Laufwerkspfad $b)) { Beenden-MitFehler "-BerichtPfad wird nicht gelesen: $b - nur Laufwerkspfade (C:\...) sind erlaubt." 2 }
    if (-not [System.IO.File]::Exists($b)) { Beenden-MitFehler "Bericht nicht gefunden: $b" 2 }
    if (([int][System.IO.File]::GetAttributes($b) -band 0x441000) -ne 0) {
        Beenden-MitFehler "-BerichtPfad wird nicht gelesen: $b - Datei liegt nur online, nicht geprueft" 2
    }
    $BerichtPfad = $b
}

if ($DatenOrdner) {
    $d = [Environment]::ExpandEnvironmentVariables($DatenOrdner.Trim($script:Rand)).Trim($script:Rand)
    if ($d.IndexOf([char]'%') -ge 0) { Beenden-MitFehler "-DatenOrdner wird nicht verwendet: $d - $($script:ProzentGrund). Nur lokale Ordner ohne % sind erlaubt." 2 }
    if (Ist-Netzwerkpfad $d) { Beenden-MitFehler "-DatenOrdner wird nicht verwendet: $d - Netzwerkpfad, nicht geprueft. Nur lokale Ordner ohne % sind erlaubt." 2 }
    if (-not (Ist-Laufwerkspfad $d)) { Beenden-MitFehler "-DatenOrdner muss ein absoluter Pfad sein: $d" 2 }
    $script:Daten = $d
}
else {
    $lokal = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
    if (-not $lokal) { Beenden-MitFehler 'Standard-Datenordner nicht ermittelbar. Bitte -DatenOrdner angeben.' 1 }
    $script:Daten = [System.IO.Path]::Combine($lokal, 'ONIDEV\Shield')
    if ($script:Daten.IndexOf([char]'%') -ge 0) {
        Beenden-MitFehler "Standard-Datenordner wird nicht verwendet: $($script:Daten) - $($script:ProzentGrund). Bitte -DatenOrdner mit einem lokalen Ordner angeben." 1
    }
    if ((Ist-Netzwerkpfad $script:Daten) -or -not (Ist-Laufwerkspfad $script:Daten)) {
        Beenden-MitFehler "Standard-Datenordner wird nicht verwendet: $($script:Daten) - Netzwerkpfad, nicht geprueft. Bitte -DatenOrdner mit einem lokalen Ordner angeben." 1
    }
}

$istAdmin = $false
try {
    $istAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
catch {
    $istAdmin = $false
}

function Start-Ereignis([string[]]$module) {
    Senden ([ordered]@{
            typ      = 'start'
            version  = $script:Version
            modus    = $Modus
            istAdmin = $istAdmin
            zeit     = (Jetzt)
            module   = @($module)
            mock     = [ordered]@{
                datenOrdner  = $script:Daten
                projektPfade = @($script:PfadListeRoh)
                ids          = @($idListe)
                tage         = $tageWert
                schnell      = [bool]$Schnell
                berichtPfad  = $BerichtPfad
                bestaetigt   = [bool]$Bestaetigt
                ohneProjekte = [bool]$OhneProjekte
                mitDefender  = [bool]$MitDefender
            }
        })
    foreach ($w in $script:VorStartWarnungen) { Log 'warnung' $w }
}

function Ende-Ereignis($anzahl, $zaehlung, $html, $json) {
    Senden ([ordered]@{
            typ         = 'ende'
            modus       = $Modus
            anzahlFunde = $anzahl
            zaehlung    = $zaehlung
            berichtHtml = $html
            berichtJson = $json
            dauerMs     = [long]$script:Uhr.ElapsedMilliseconds
        })
}

function Modus-Stress([int]$anzahlFunde, [int]$anzahlLog) {
    Start-Ereignis @('Stress')
    Modul 'Stress' 'laeuft' $null $null $null
    $script:Aus.AutoFlush = $false
    $stufen = @('Kritisch', 'Hoch', 'Mittel', 'Niedrig', 'Info')
    $zeit = Jetzt
    $fundVorlage = '{{"id":"STRESS-{0:D6}","modul":"{3}","kategorie":"Stress","schwere":"{1}","titel":"Stress-Fund Nummer {0}","beschreibung":"Automatisch erzeugter Testfund fuer den Stresstest.","ort":"HKCU:\\Software\\Stress\\Eintrag{0}","wert":"Write-Output test {0}","empfehlung":"Keine Aktion noetig.","zeile":null,"indikatoren":["stress","test"],"aktion":{{"typ":"Keine"}},"zeit":"{2}"}}'
    $berichtFunde = New-Object System.Text.StringBuilder
    $logVorlage = '@@AF@@{{"typ":"log","stufe":"{1}","text":"Stress-Logzeile {0}: pruefe HKCU\\Software\\Stress\\Eintrag{0}"}}'
    $module = @('Persistenz', 'System', 'Projekte')
    $gesamt = [Math]::Max($anzahlFunde, $anzahlLog)
    $z = [ordered]@{ Kritisch = 0; Hoch = 0; Mittel = 0; Niedrig = 0; Info = 0 }
    $f = 0
    $l = 0
    for ($i = 0; $i -lt $gesamt; $i++) {
        if ($l -lt $anzahlLog) {
            if (($l % 2) -eq 0) {
                $stufe = 'info'
                if (($l % 50) -eq 0) { $stufe = 'warnung' }
                $script:Aus.WriteLine(($logVorlage -f $l, $stufe))
            }
            else {
                $script:Aus.WriteLine(('Lese Registry-Zweig HKCU\Software\Stress\Eintrag{0} ...' -f $l))
            }
            $l++
        }
        if ($f -lt $anzahlFunde -and (($i * $anzahlFunde) / $gesamt) -ge $f) {
            $s = $stufen[$f % 5]
            $z[$s] = $z[$s] + 1
            $fundJson = $fundVorlage -f $f, $s, $zeit, $module[$f % 3]
            $script:Aus.WriteLine('@@AF@@{"typ":"fund","fund":' + $fundJson + '}')
            if ($berichtFunde.Length -gt 0) { [void]$berichtFunde.Append(',') }
            [void]$berichtFunde.Append($fundJson)
            $f++
        }
        if (($i % 500) -eq 0) {
            $script:Aus.WriteLine(('@@AF@@{{"typ":"fortschritt","modul":"Stress","text":"Ereignis {0} von {1}","prozent":{2}}}' -f $i, $gesamt, [int](100 * $i / $gesamt)))
            $script:Aus.Flush()
        }
    }
    while ($f -lt $anzahlFunde) {
        $s = $stufen[$f % 5]
        $z[$s] = $z[$s] + 1
        $fundJson = $fundVorlage -f $f, $s, $zeit, $module[$f % 3]
        $script:Aus.WriteLine('@@AF@@{"typ":"fund","fund":' + $fundJson + '}')
        if ($berichtFunde.Length -gt 0) { [void]$berichtFunde.Append(',') }
        [void]$berichtFunde.Append($fundJson)
        $f++
    }
    $script:Aus.Flush()
    $script:Aus.AutoFlush = $true
    $bericht = Stress-Bericht-Schreiben $berichtFunde $z $anzahlFunde
    Modul 'Stress' 'fertig' ([long]$script:Uhr.ElapsedMilliseconds) $anzahlFunde $null
    Ende-Ereignis $anzahlFunde $z $bericht.Html $bericht.Json
}

function Stress-Bericht-Schreiben($fundeJson, $zaehlung, [int]$anzahl) {
    $ordner = [System.IO.Path]::Combine($script:Daten, 'Berichte')
    New-Item -ItemType Directory -Force -Path $ordner | Out-Null
    $stempel = (Get-Date).ToString('yyyyMMdd_HHmmss', $script:Inv)
    $basis = Bericht-Basis $ordner $stempel
    $json = $basis + '.json'
    $html = $basis + '.html'
    $kopf = ConvertTo-Json -Compress -Depth 5 -InputObject ([ordered]@{
            demo     = $true
            hinweis  = 'DEMO-BERICHT der MockEngine (Stressmodus) - keine echten Funde'
            version  = $script:Version
            modus    = 'Scan'
            zeit     = (Jetzt)
            zaehlung = $zaehlung
        })
    $text = $kopf.Substring(0, $kopf.Length - 1) + ',"funde":[' + $fundeJson.ToString() + ']}'
    [System.IO.File]::WriteAllText($json, $text, $script:Utf8)
    $seite = '<!DOCTYPE html><html lang="de"><head><meta charset="utf-8"><title>ONIDEV Shield - Demo-Bericht ' + $stempel +
        '</title></head><body><h1>onidev shield - bericht ' + $stempel + ' (Stresstest)</h1><p>DEMO-BERICHT der MockEngine: ' +
        $anzahl + ' Stress-Funde, keine echten Funde.</p></body></html>'
    [System.IO.File]::WriteAllText($html, $seite, $script:Utf8)
    return @{ Json = $json; Html = $html }
}

function Modul-Schritte([string]$name, [string[]]$schritte, $funde, [int]$schrittMs) {
    $n = $schritte.Count
    $fundIndex = 0
    for ($i = 0; $i -lt $n; $i++) {
        Fortschritt $name $schritte[$i] ([int](100 * $i / $n))
        Warten $schrittMs
        $soll = [int][Math]::Ceiling(($i + 1) * $funde.Count / $n)
        while ($fundIndex -lt $soll -and $fundIndex -lt $funde.Count) {
            Senden ([ordered]@{ typ = 'fund'; fund = (Fund-Ereignis $funde[$fundIndex]) })
            $fundIndex++
            Warten 60
        }
    }
}

function Modul-Ausfuehren([string]$name, [string[]]$schritte, $funde, [int]$schrittMs) {
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    Modul $name 'laeuft' $null $null $null
    Modul-Schritte $name $schritte $funde $schrittMs
    Fortschritt $name 'abgeschlossen' 100
    Modul $name 'fertig' ([long]$uhr.ElapsedMilliseconds) $funde.Count $null
}

function Modus-Scan {
    if ($env:AF_MOCK_STRESS) {
        $teile = $env:AF_MOCK_STRESS.Split(',')
        $sf = 5000
        $sl = 20000
        if ($teile.Count -ge 1) { [void][int]::TryParse($teile[0], [ref]$sf) }
        if ($teile.Count -ge 2) { [void][int]::TryParse($teile[1], [ref]$sl) }
        Modus-Stress $sf $sl
        return
    }

    if ($OhneProjekte) {
        Start-Ereignis @('Persistenz', 'System')
    }
    else {
        Start-Ereignis @('Persistenz', 'System', 'Projekte')
    }
    Text-Zeile ('MockEngine ' + $script:Version + ' - Demo-Daten, es wird nichts am System geprüft oder geändert.')
    if (-not $istAdmin) {
        Log 'warnung' 'Ohne Admin-Rechte: Defender-Ausschlüsse und System-Aufgaben nur eingeschränkt lesbar.'
    }
    Log 'info' ("Zeitraum: letzte $tageWert Tage" + $(if ($Schnell) { ' (Schnellscan)' } else { '' }))
    if ($OhneProjekte) {
        Log 'info' 'Projektordner werden nicht einbezogen (-OhneProjekte).'
    }

    $schrittMs = 420
    if ($Schnell) { $schrittMs = 200 }

    $alle = New-Object System.Collections.ArrayList

    $p = @(Persistenz-Funde)
    Modul-Ausfuehren 'Persistenz' @(
        'Prüfe Run- und RunOnce-Schlüssel ...',
        'Prüfe Winlogon (Shell, Userinit) ...',
        'Prüfe geplante Aufgaben ...',
        'Prüfe WMI-Ereignisabonnements ...',
        'Prüfe Autostart-Ordner ...') $p $schrittMs
    [void]$alle.AddRange($p)
    Text-Zeile 'Persistenz: 214 Autostart-Einträge geprüft.'

    $s = @(System-Funde)
    Modul-Ausfuehren 'System' @(
        'Lese Defender-Status ...',
        'Prüfe Defender-Ausschlüsse ...',
        ("Prüfe Downloads der letzten $tageWert Tage ..."),
        'Prüfe Dateiköpfe (getarnte Programme) ...',
        'Prüfe Dienste ...',
        'Prüfe Hosts-Datei und Proxy ...') $s $schrittMs
    [void]$alle.AddRange($s)
    Log 'fehler' 'Zugriff verweigert: C:\Windows\System32\Tasks\Microsoft\Windows\SystemRestore (ohne Admin-Rechte übersprungen)'

    if (-not $OhneProjekte) {
        $schritte = New-Object System.Collections.Generic.List[string]
        if ($pfadListe.Count -gt 0) {
            foreach ($pfad in $pfadListe) { $schritte.Add("Durchsuche $pfad ...") }
        }
        else {
            $schritte.Add('Durchsuche Standardorte (Downloads, Desktop) ...')
        }
        $schritte.Add('Prüfe Build-Ereignisse in .vcxproj/.csproj ...')
        $schritte.Add('Prüfe Skripte auf versteckte Befehle ...')
        $pr = @(Projekt-Funde $pfadListe)
        Modul-Ausfuehren 'Projekte' $schritte.ToArray() $pr $schrittMs
        [void]$alle.AddRange($pr)
    }

    $z = Zaehlung $alle
    $bericht = Bericht-Schreiben 'Scan' $alle $z
    Log 'info' ('Bericht gespeichert: ' + $bericht.Html)
    Ende-Ereignis $alle.Count $z $bericht.Html $bericht.Json
}

function Modus-ProjektScan {
    Start-Ereignis @('Projekte')
    if ($pfadListe.Count -eq 0) {
        $script:pfadListe = @('C:\Users\Demo\Downloads', 'C:\Users\Demo\source\repos')
        $pfadListe = $script:pfadListe
        Log 'info' 'Keine Projektordner angegeben: Standard-Projektordner werden geprüft (Demo).'
    }
    $schritte = New-Object System.Collections.Generic.List[string]
    foreach ($pfad in $pfadListe) { $schritte.Add("Durchsuche $pfad ...") }
    $schritte.Add('Prüfe Build-Ereignisse in .vcxproj/.csproj ...')
    $schritte.Add('Prüfe Skripte auf versteckte Befehle ...')
    $pr = @(Projekt-Funde $pfadListe)
    Modul-Ausfuehren 'Projekte' $schritte.ToArray() $pr 380
    $z = Zaehlung $pr
    $bericht = Bericht-Schreiben 'ProjektScan' $pr $z
    Ende-Ereignis $pr.Count $z $bericht.Html $bericht.Json
}

function Modus-KomplettScan {
    Start-Ereignis @('Projekte', 'Bibliotheken')
    Text-Zeile ('MockEngine ' + $script:Version + ' - Demo-Daten, es wird nichts am System geprüft oder geändert.')
    $eingabe = @($pfadListe)
    if ($eingabe.Count -eq 0) {
        Log 'info' 'Keine Wurzeln angegeben: die Standard-Wurzeln werden geprüft (Demo).'
        $eingabe = @('C:\Users\Demo\source\repos', 'C:\Users\Demo\.nuget\packages', 'C:\Users\Demo\.vscode\extensions')
    }
    $wurzeln = [System.Collections.Generic.List[string]]::new()
    $projekt = [System.Collections.Generic.List[string]]::new()
    $bibliothek = [System.Collections.Generic.List[string]]::new()
    foreach ($w in $eingabe) {
        $wurzeln.Add($w)
        if (Ist-Bibliothekswurzel $w) { $bibliothek.Add($w) } else { $projekt.Add($w) }
    }
    $alle = [System.Collections.Generic.List[object]]::new()

    if ($projekt.Count -eq 0) {
        Modul 'Projekte' 'fertig' 0 0 $null
    }
    else {
        $schritte = [System.Collections.Generic.List[string]]::new()
        foreach ($w in $projekt) { $schritte.Add("Durchsuche $w ...") }
        $schritte.Add('Prüfe Build-Ereignisse in .vcxproj/.csproj ...')
        $pr = @(Projekt-Funde $projekt.ToArray())
        Modul-Ausfuehren 'Projekte' $schritte.ToArray() $pr 300
        foreach ($f in $pr) { $alle.Add($f) }
    }

    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    Modul 'Bibliotheken' 'laeuft' $null $null $null
    $nuget = $null
    $erweiterung = $null
    foreach ($w in $bibliothek) {
        if ($null -eq $nuget -and $w -cmatch '(?i)\\\.nuget\\packages(\\|$)') { $nuget = $w }
        elseif ($null -eq $erweiterung -and -not ($w -cmatch '(?i)\\\.nuget\\packages(\\|$)')) { $erweiterung = $w }
    }
    $ersteProjekt = $null
    if ($projekt.Count -gt 0) { $ersteProjekt = $projekt[0] }
    $bib = Bibliotheks-Funde $ersteProjekt $nuget $erweiterung
    $schritte = [System.Collections.Generic.List[string]]::new()
    foreach ($w in $wurzeln) { $schritte.Add("Prüfe Bibliotheken in $w ...") }
    $schritte.Add('Prüfe Signaturen und Dateiköpfe ...')
    Modul-Schritte 'Bibliotheken' $schritte.ToArray() $bib 300
    $anzahl = $bib.Count
    foreach ($f in $bib) { $alle.Add($f) }
    if ($MitDefender) {
        if (Gleich $env:AF_MOCK_DEFENDER 'aus') {
            Log 'warnung' 'Windows Defender ist nicht verfügbar oder ausgeschaltet: die Defender-Prüfung wurde übersprungen (Demo).'
        }
        elseif ($wurzeln.Count -gt 0) {
            foreach ($w in $wurzeln) {
                Fortschritt 'Bibliotheken' ("Windows Defender prüft $w ...") $null
                Warten 400
            }
            $treffer = Defender-Fund $wurzeln[0]
            Senden ([ordered]@{ typ = 'fund'; fund = (Fund-Ereignis $treffer) })
            $alle.Add($treffer)
            $anzahl++
        }
    }
    Fortschritt 'Bibliotheken' 'abgeschlossen' 100
    Modul 'Bibliotheken' 'fertig' ([long]$uhr.ElapsedMilliseconds) $anzahl $null

    $z = Zaehlung $alle
    $bericht = Bericht-Schreiben 'KomplettScan' $alle $z
    Log 'info' ('Bericht gespeichert: ' + $bericht.Html)
    Ende-Ereignis $alle.Count $z $bericht.Html $bericht.Json
}

function Bericht-Mit-Modus([string[]]$modi, [switch]$AusserKomplett) {
    $ordner = [System.IO.Path]::Combine($script:Daten, 'Berichte')
    if (-not (Test-Path -LiteralPath $ordner)) { return $null }
    $dateien = @(Get-ChildItem -LiteralPath $ordner -Filter 'Bericht_*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    $ersatz = $null
    foreach ($d in $dateien) {
        try {
            $inhalt = [System.IO.File]::ReadAllText($d.FullName, $script:Utf8) | ConvertFrom-Json
            $m = [string]$inhalt.modus
            if (Ist-EinerVon $m $modi) { return $inhalt }
            if ($AusserKomplett -and $null -eq $ersatz -and -not (Gleich $m 'KomplettScan')) { $ersatz = $inhalt }
        }
        catch { }
    }
    return $ersatz
}

function Modus-Status {
    Start-Ereignis @()
    Warten 300
    Log 'info' 'Defender-Status gelesen (Demo-Werte).'
    $letzter = $null
    $letzteFunde = $null
    $scan = Bericht-Mit-Modus @('Scan') -AusserKomplett
    if ($null -ne $scan) {
        $letzter = [string]$scan.zeit
        $letzteFunde = $scan.zaehlung
    }
    $komplett = $null
    $komplettFunde = $null
    $k = Bericht-Mit-Modus @('KomplettScan')
    if ($null -ne $k) {
        $komplett = [string]$k.zeit
        $komplettFunde = $k.zaehlung
    }
    $gestern = (Get-Date).AddDays(-1).Date.AddHours(14).ToString('yyyy-MM-ddTHH:mm:ss', $script:Inv)
    Senden ([ordered]@{
            typ               = 'status'
            istAdmin          = $istAdmin
            defender          = [ordered]@{
                echtzeit            = $true
                verhalten           = $true
                manipulationsschutz = $false
                cloud               = $true
                pua                 = $false
                probenUebermittlung = $false
                signaturVersion     = '1.463.622.0'
                signaturAlterTage   = 0
                letzterSchnellscan  = $gestern
                letzterVollscan     = $null
                aktiveBedrohungen   = 0
            }
            letzterScan              = $letzter
            letzterScanFunde         = $letzteFunde
            quarantaeneAnzahl        = @(Demo-Quarantaene).Count
            engineVersion            = $script:Version
            letzterKomplettScan      = $komplett
            letzterKomplettScanFunde = $komplettFunde
        })
    Ende-Ereignis $null $null $null $null
}

function Bericht-Fuer-Aktion {
    if ($BerichtPfad) {
        if (-not (Test-Path -LiteralPath $BerichtPfad -PathType Leaf)) {
            Beenden-MitFehler "Bericht nicht gefunden: $BerichtPfad" 2
        }
        return $BerichtPfad
    }
    $datei = Neuester-Bericht
    if ($null -eq $datei) {
        Beenden-MitFehler 'Es gibt noch keinen Bericht. Bitte zuerst scannen.' 1
    }
    return $datei.FullName
}

function Modus-Vorschau {
    Start-Ereignis @()
    $pfad = Bericht-Fuer-Aktion
    Log 'info' ('Vorschau aus Bericht ' + [System.IO.Path]::GetFileName($pfad) + ' (Demo).')
    $bericht = @(Bericht-Funde $pfad)
    foreach ($id in $idListe) {
        Warten 150
        $fund = Fund-Suchen $id $bericht
        if ($null -eq $fund) {
            Senden ([ordered]@{ typ = 'vorschau'; id = $id; titel = $null; aktionTyp = $null; ort = $null; text = $null; fehler = "Unbekannte Id: $id" })
            continue
        }
        $typ = Aktion-Typ $fund
        $text = Vorschau-Text $fund
        $fehler = $null
        if ($null -eq $text) { $fehler = 'Für diesen Fund gibt es keine automatische Aktion.' }
        Senden ([ordered]@{ typ = 'vorschau'; id = $id; titel = $fund.titel; aktionTyp = $typ; ort = $fund.ort; text = $text; fehler = $fehler })
    }
    Ende-Ereignis $null $null $null $null
}

function Modus-Quarantaene {
    Start-Ereignis @()
    $pfad = Bericht-Fuer-Aktion
    $bericht = @(Bericht-Funde $pfad)
    $nr = 1
    $basis = Get-Random -Minimum 100 -Maximum 9000
    foreach ($id in $idListe) {
        Warten 400
        $fund = Fund-Suchen $id $bericht
        if ($null -eq $fund) {
            Senden ([ordered]@{ typ = 'aktion'; id = $id; ergebnis = 'fehler'; text = 'Id nicht im Bericht gefunden.'; sicherung = $null; quarantaeneId = $null })
            continue
        }
        $typ = Aktion-Typ $fund
        if (Gleich $typ 'Keine') {
            Senden ([ordered]@{ typ = 'aktion'; id = $id; ergebnis = 'uebersprungen'; text = 'Keine automatische Aktion verfügbar.'; sicherung = $null; quarantaeneId = $null })
            continue
        }
        $qid = 'q-' + (Get-Date).ToString('yyyyMMdd', $script:Inv) + '-' + ('{0:D4}' -f ($basis + $nr))
        $text = 'Aktion ausgeführt (Demo).'
        if (Gleich $typ 'RegistryWert') { $text = 'Registry-Wert gesichert und entfernt (Demo).' }
        elseif (Gleich $typ 'GeplanteAufgabe') { $text = 'Geplante Aufgabe gesichert und entfernt (Demo).' }
        elseif (Gleich $typ 'Datei') { $text = 'Datei in die Quarantäne verschoben (Demo).' }
        elseif (Gleich $typ 'Dienst') { $text = 'Dienst deaktiviert und gesichert (Demo).' }
        elseif (Gleich $typ 'DateiBereinigen') { $text = 'Versteckter Befehl entfernt, Originaldatei gesichert (Demo).' }
        Senden ([ordered]@{
                typ           = 'aktion'
                id            = $id
                ergebnis      = 'ok'
                text          = $text
                sicherung     = [System.IO.Path]::Combine($script:Daten, 'Quarantaene', $qid)
                quarantaeneId = $qid
            })
        $nr++
    }
    Ende-Ereignis $null $null $null $null
}

function Demo-Quarantaene {
    $heute = (Get-Date).Date
    $tag = $heute.ToString('yyyyMMdd', $script:Inv)
    $winlogon = @(Persistenz-Funde)[0]
    $jpeg = @(System-Funde)[1]
    $preBuild = @(Projekt-Funde @())[0]
    $eintraege = @(
        [ordered]@{ typ = 'quarantaeneEintrag'; quarantaeneId = 'q-' + $tag + '-0001'; fundId = $winlogon.id
            titel = $winlogon.titel; aktionTyp = 'RegistryWert'; ort = $winlogon.ort
            zeitpunkt = $heute.AddHours(1).AddMinutes(40).ToString('yyyy-MM-ddTHH:mm:ss', $script:Inv); wiederherstellbar = $true
        },
        [ordered]@{ typ = 'quarantaeneEintrag'; quarantaeneId = 'q-' + $tag + '-0002'; fundId = $preBuild.id
            titel = $preBuild.titel; aktionTyp = 'DateiBereinigen'; ort = $preBuild.ort
            zeitpunkt = $heute.AddHours(1).AddMinutes(42).ToString('yyyy-MM-ddTHH:mm:ss', $script:Inv); wiederherstellbar = $true
        },
        [ordered]@{ typ = 'quarantaeneEintrag'; quarantaeneId = 'q-' + $heute.AddDays(-2).ToString('yyyyMMdd', $script:Inv) + '-0007'; fundId = $jpeg.id
            titel = $jpeg.titel; aktionTyp = 'Datei'; ort = $jpeg.ort
            zeitpunkt = $heute.AddDays(-2).AddHours(22).AddMinutes(5).ToString('yyyy-MM-ddTHH:mm:ss', $script:Inv); wiederherstellbar = $false
        }
    )
    return @($eintraege | Sort-Object -Property { [string]$_.zeitpunkt } -Descending)
}

function Modus-QuarantaeneListe {
    Start-Ereignis @()
    Warten 250
    Log 'info' 'Quarantäne gelesen (Demo-Einträge).'
    foreach ($e in @(Demo-Quarantaene)) {
        Senden $e
        Warten 80
    }
    Ende-Ereignis $null $null $null $null
}

function Modus-Wiederherstellen {
    Start-Ereignis @()
    $bekannt = @(Demo-Quarantaene)
    foreach ($id in $idListe) {
        Warten 350
        $eintrag = $null
        foreach ($e in $bekannt) {
            if (Gleich ([string]$e.quarantaeneId) $id) { $eintrag = $e; break }
        }
        if ($null -eq $eintrag) {
            Senden ([ordered]@{ typ = 'aktion'; id = $id; ergebnis = 'fehler'; text = "Unbekannte Quarantäne-Id: $id"; sicherung = $null; quarantaeneId = $id })
        }
        elseif (-not $eintrag.wiederherstellbar) {
            Senden ([ordered]@{ typ = 'aktion'; id = $eintrag.fundId; ergebnis = 'fehler'; text = 'Die Sicherung ist nicht wiederherstellbar (Demo).'; sicherung = $null; quarantaeneId = $id })
        }
        else {
            Senden ([ordered]@{ typ = 'aktion'; id = $eintrag.fundId; ergebnis = 'ok'; text = 'Aus der Quarantäne wiederhergestellt (Demo).'; sicherung = $null; quarantaeneId = $id })
        }
    }
    Ende-Ereignis $null $null $null $null
}

try {
    if (Gleich $Modus 'Scan') { Modus-Scan }
    elseif (Gleich $Modus 'ProjektScan') { Modus-ProjektScan }
    elseif (Gleich $Modus 'KomplettScan') { Modus-KomplettScan }
    elseif (Gleich $Modus 'Status') { Modus-Status }
    elseif (Gleich $Modus 'Vorschau') { Modus-Vorschau }
    elseif (Gleich $Modus 'Quarantaene') { Modus-Quarantaene }
    elseif (Gleich $Modus 'QuarantaeneListe') { Modus-QuarantaeneListe }
    elseif (Gleich $Modus 'Wiederherstellen') { Modus-Wiederherstellen }
    $script:Aus.Flush()
    exit 0
}
catch {
    Beenden-MitFehler ('Laufzeitfehler in der MockEngine: ' + $_.Exception.Message) 1
}
