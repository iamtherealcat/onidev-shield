# ONIDEV Shield – Entwicklung

Bauen, Testen, Konventionen und Release. Der Aufbau von Oberfläche und Engine steht in
[ARCHITEKTUR.md](ARCHITEKTUR.md), die Schnittstelle zwischen beiden in [ENGINE-PROTOKOLL.md](ENGINE-PROTOKOLL.md).

**Inhalt:**
[1. Voraussetzungen](#1-voraussetzungen) ·
[2. Bauen](#2-bauen) ·
[3. Testen](#3-testen) ·
[4. Konventionen](#4-konventionen) ·
[5. Performance](#5-performance) ·
[6. Stolperfallen in der Engine](#6-stolperfallen-in-der-engine) ·
[7. Release](#7-release)

## 1. Voraussetzungen

- Windows 10 oder 11 (x64) mit Windows PowerShell 5.1
- .NET SDK 10 oder neuer, Ziel ist `net10.0-windows`
- optional Visual Studio 2026 mit der Workload „.NET-Desktopentwicklung“. Fehlt sie, bricht das Laden mit `MSB4236` ab.

Das einzige NuGet-Paket ist `Anthropic` 13.17.0 im Projekt `Onidev.Shield.Assistent`. Beim ersten Bauen holt
`dotnet restore` es von nuget.org, danach liegt es im lokalen Cache.

## 2. Bauen

### Während der Entwicklung

```powershell
dotnet build OnidevShield.slnx -c Debug
dotnet build OnidevShield.slnx -c Release
dotnet run --project src\Onidev.Shield.App
```

In Visual Studio `OnidevShield.slnx` öffnen und `Onidev.Shield.App` als Startprojekt wählen.

Der Build kopiert `engine\` ohne Tests und Werkzeuge neben die EXE und bettet das SHA256-Manifest ein. Wer eine
Engine-Datei ändert, muss deshalb neu bauen, sonst lehnt die App die Engine ab.

| MSBuild-Eigenschaft | Wirkung |
|---|---|
| `-p:EngineQuelle=<Ordner>` | andere Engine verwenden, Standard ist `engine\` |
| `-p:EngineOptional=true` | Release-Build ohne Engine erlauben; ohne diesen Schalter bricht er ab |

Ein Debug-Build läuft auch ohne Engine und zeigt dann, dass sie fehlt.

### Startschalter

Diese Schalter gibt es nur in Debug-Builds und nie mit Adminrechten:

| Schalter | Wirkung |
|---|---|
| `--mock [Pfad]` | Demo-Daten aus `tools\MockEngine.ps1` statt der Engine; jede Seite ist als Demo markiert |
| `--screenshot [Ordner]` | speichert alle Seiten mit Demo-Daten als PNG und beendet sich |
| `--screenshot --echt` | dasselbe mit der echten Engine |
| `--diagnose [Ordner]` | misst Startzeit, Leerlauf, Speicher, einen Scan und eine Flut von Ereignissen |

`Strg+F12` blendet Bildrate, Engine-Ereignisse, Bindungsfehler und Speicher ein.

### Fertiges Paket: `build\Build.ps1`

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File build\Build.ps1
```

`build\Build.cmd` macht dasselbe per Doppelklick und reicht Parameter weiter.

| Parameter | Wirkung |
|---|---|
| `-Konfiguration Release\|Debug` | Standard `Release` |
| `-OhneTests` | überspringt die Kern- und Engine-Tests |
| `-EngineQuelle <Ordner>` | andere Engine, Standard `engine\` |
| `-ArtefaktOrdner <Ordner>` | Zwischenergebnisse, Standard `artifacts\` |
| `-Probe` | legt das Paket unter `artifacts\probe\` ab und lässt `dist\` in Ruhe |
| `-SelfContained` | packt die .NET-Laufzeit mit ein; die Runtime-Packs müssen lokal vorhanden sein |

Schritte: Vorbereitung, Engine-Paket, Build, Kern-Tests, Engine-Tests, Publish, Paket prüfen, Zusammenfassung.

- Das Ergebnis liegt in `dist\ONIDEV-SHIELD\` (Debug: `dist\ONIDEV-SHIELD-Debug\`).
- Das Skript arbeitet ohne Netzwerk. Fehlt das NuGet-Paket im Cache, vorher einmal
  `dotnet restore OnidevShield.slnx` ausführen.
- Schlägt ein Test fehl, wird nichts veröffentlicht.
- „Paket prüfen“ kontrolliert die Pflichtdateien, das Manifest und dass keine Demo-Engine enthalten ist, und startet die
  ausgelieferte Engine kurz mit `-Modus Status`.
- Exitcode 0 = alles in Ordnung, 1 = ein Schritt ist fehlgeschlagen, 2 = falsche Parameter oder Voraussetzungen.
- Die Tests des Projekts `Onidev.Shield.Assistent.Tests` laufen hier nicht mit, siehe unten.

Das Paket braucht auf dem Zielrechner die .NET Desktop Runtime 10 (x64). ReadyToRun schaltet das Skript nur ein, wenn
alle nötigen Packs lokal vorhanden sind.

## 3. Testen

`dotnet test` zeigt nichts an: Beide Testprojekte sind Konsolenprogramme mit einem eigenen kleinen Testläufer.

```powershell
dotnet run --project tests\Onidev.Shield.Core.Tests
dotnet run --project tests\Onidev.Shield.Assistent.Tests
powershell -NoProfile -ExecutionPolicy Bypass -File engine\tests\Invoke-WaechterTests.ps1
```

### C#-Tests

```powershell
dotnet run --project tests\Onidev.Shield.Core.Tests -- EreignisParser
dotnet run --project tests\Onidev.Shield.Core.Tests -- e2e
```

- Der Filter ist ein Teil von `Klasse.Methode` oder eine Kategorie. Exitcode 1 bei Fehlern.
- `e2e` läuft gegen `tools\MockEngine.ps1`, `waechter` gegen die echte Engine (nur lesend). Eine andere Engine gibt
  `$env:AF_WAECHTER = 'D:\Projekte\engine\Waechter.ps1'` an.
- Ein echter System-Scan gehört nicht zum normalen Lauf. Er startet nur mit `$env:AF_ECHTER_SCAN = '1'`.
- Für Protokollfehler spielt die Test-DLL selbst die Engine (`FalscheEngine.cs`): übergroße Zeilen, Fehlertext ohne Ende,
  hängende Prozesse, fehlende Module.
- Liegt das Repo so tief, dass der Pfad der Test-EXE zu lang wird, hilft
  `dotnet exec tests\Onidev.Shield.Core.Tests\bin\Debug\net10.0-windows\Onidev.Shield.Core.Tests.dll`.

### Engine-Tests

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File engine\tests\Invoke-WaechterTests.ps1 -Gruppe Common -Name *Fund* -Ausfuehrlich
```

- Gruppen: `Common`, `Schutz`, `Engine`, `Persistenz`, `System`, `Projekte`, `Bibliotheken`, `QuarantaeneBericht`,
  `Bericht`, `Qualitaet`. Der Exitcode ist die Anzahl der Fehlschläge.
- Zwei Tests messen die Laufzeit eines echten Scans. Auf langsamen oder ausgelasteten Rechnern erlaubt
  `$env:WAECHTER_TEST_ZEITFAKTOR = '4'` die vierfache Zeit (1 bis 9, Standard 1).
- Testdaten entstehen zur Laufzeit unter `engine\tests\fixtures\` und `HKCU:\Software\WaechterTest` und werden danach
  gelöscht.

```powershell
Register-WaechterTest -Gruppe 'Persistenz' -Name 'Run-Wert mit verstecktem Befehl' -Skript {
    $schluessel = New-WaechterTestRegistrySchluessel -Name 'Run'
    $befehl = Join-WaechterTestText @('powershell -w hid', 'den -nop -c "Write-Output test"')
    Set-WaechterTestRegistryWert -Schluessel $schluessel -Name 'Updater' -Wert $befehl
    $kontext = New-WaechterKontext -Modus Scan -Schnell
    $funde = @(Find-PersistenzRunWerte -Kontext $kontext -Schluessel $schluessel)
    Assert-WaechterGleich -Erwartet 1 -Ist $funde.Count
    Assert-WaechterFund -Fund $funde[0] -Modul 'Persistenz'
}
```

Regeln für neue Tests:

- Nie echte Autostart-Orte, Aufgaben, Dienste, Zertifikate oder Defender-Einstellungen ändern. Prüffunktionen nehmen den
  Ort deshalb als Parameter.
- Nur harmlose Testdaten: `Write-Output test`, `example.invalid`, Adressen aus `203.0.113.0/24`, winzige PE-Köpfe ohne
  Code. Auffällige Wörter erst zur Laufzeit zusammensetzen (`Join-WaechterTestText`).
- Zu jeder Erkennung gehört ein Fehlalarm-Test mit einem normalen, ähnlichen Fall.

`.github\workflows\ci.yml` baut die Lösung und führt alle drei Testläufe auf GitHub aus. Der Lauf wird von Hand gestartet.

## 4. Konventionen

### PowerShell

- Zielplattform ist Windows PowerShell 5.1. Nicht verwenden: `?:`, `??`, `?.`, `&&`, `||`,
  `ForEach-Object -Parallel`, `class`, `enum`, `using namespace`, `ConvertFrom-Json -AsHashtable`.
- `.ps1`-Dateien sind UTF-8 mit BOM, sonst liest PowerShell 5.1 Umlaute falsch. `engine\tools\Fix-Encoding.ps1` setzt
  den BOM, mit `-Pruefen` prüft es nur. `.cmd`-Dateien sind reines ASCII mit CRLF.
- Texte der Engine sind deutsch mit `ae`, `oe`, `ue` und `ss`. Oberfläche und Dokumentation verwenden echte Umlaute.
- Keine Module von außen, keine Downloads, kein Netzwerkzugriff.
- Gefundene Inhalte nie ausführen: kein `Invoke-Expression`, kein `Import-Module`, kein `Add-Type` auf Fundstücke, XML
  ohne DTD.
- Dateien zum Lesen öffnen, Item-Cmdlets nur mit `-LiteralPath`, Links in Ordnern nicht folgen.
- Ändern dürfen nur die Funktionen für Quarantäne und Bereinigung, und nur nach Bestätigung.

Weitere verbindliche Regeln, zum Beispiel zu Textvergleichen, stehen in
[ENGINE-PROTOKOLL.md, Abschnitt 7](ENGINE-PROTOKOLL.md#7-pflichtregeln-fuer-code-engine-gui-assistent).

### C# und XAML

- Gemeinsame Einstellungen stehen in `Directory.Build.props`. Alle Projekte setzen `TreatWarningsAsErrors`.
- `Onidev.Shield.Core` enthält kein WPF.
- Keine weiteren NuGet-Pakete ohne guten Grund. MVVM, Testläufer und der tolerante JSON-Leser sind eigener Code.
- Netzwerk nutzt nur „Claude fragen“, und nur nach Zustimmung. Keine Telemetrie.
- C#, XAML und Markdown sind UTF-8 ohne BOM, siehe `.editorconfig`.

### Lösungsdatei

`OnidevShield.slnx` kennt keine Platzhalter. Neue Dateien in `engine\`, `docs\`, `build\` oder `tools\` müssen dort von Hand
eingetragen werden.

Neue Engine-Module brauchen außerdem einen Eintrag in `$script:WaechterModulDateien` und
`$script:WaechterEigeneEngineDateien` (`engine\lib\Common.ps1`) und in den Pflichtdateien von `build\BuildHilfen.ps1` und
`src\Onidev.Shield.App\Onidev.Shield.App.csproj`.

### Protokoll

Änderungen am Protokoll zuerst in [ENGINE-PROTOKOLL.md](ENGINE-PROTOKOLL.md) eintragen. Neue Felder sind erlaubt,
vorhandene behalten Namen und Bedeutung.

## 5. Performance

Engine:

- Dateien nur über `Get-WaechterDateien` suchen. Es beachtet Tiefe, Zeitlimit, Ausschlüsse und Links. Kein
  `Get-ChildItem -Recurse` über Benutzer- oder Projektordner.
- Nur lesen, was nötig ist: Textdateien bis zum Größenlimit, Programme nur über den Dateikopf, Hashes nur für Funde.
- Muster einmal je Lauf mit `New-WaechterRegex` bauen und vorher billig filtern (`Test-WaechterEnthaeltWort`).
- Signaturen nur gezielt prüfen (`Get-WaechterSignatur`, mit Zwischenspeicher). CIM und teure Cmdlets einmal je Lauf.
- `List[object]`, `HashSet` und `StringBuilder` statt `@() +=` und Textverkettung in Schleifen.
- Richtwerte: Persistenz unter 20 Sekunden, System unter 60 Sekunden, 1 GB Quelltext unter 2 Minuten.

Oberfläche:

- Der UI-Thread wartet nie auf die Engine. Ereignisse kommen gebündelt an, Listen bekommen je Bündel höchstens eine
  Änderung (`SammelListe`).
- Keine Dauer-Animationen, damit die CPU im Leerlauf ruht.
- `--diagnose` zeigt „UNGÜLTIG“ und endet mit Exitcode 1, wenn bei der Ereignisflut Funde verloren gehen.

## 6. Stolperfallen in der Engine

- `HashSet.Add`, `StringBuilder.Append`, `New-Item` und ähnliche Aufrufe geben etwas zurück. Ohne `[void]` landet es in der
  Ausgabe des Moduls.
- PowerShell macht aus Listen mit einem Element ein einzelnes Objekt. Beim Empfangen `@(...)` verwenden. Funktionen, die
  mit `return ,$liste` enden, aber nicht noch einmal in `@()` packen.
- `ConvertTo-Json` hat in PowerShell 5.1 nur Tiefe 2 und schreibt Datumswerte unlesbar. Deshalb `Export-WaechterJson` und
  Zeiten als Text (`Get-WaechterZeitText`).
- Aktionen kommen aus dem JSON-Bericht zurück: Zahlen sind dann `Int64`, Listen `object[]`.
- `Get-ItemProperty` ersetzt Umgebungsvariablen in Registry-Werten. `Get-WaechterRegistryWerte` tut das nicht.
- Befehlszeilen nicht selbst zerlegen, dafür gibt es `Get-WaechterPfadAusBefehl` und `Get-WaechterPfadeAusBefehl`.
- Windows Defender kann Dateien während des Scans sperren oder löschen. Das ist ein Fehler im Protokoll, kein Fund.
- AMSI blockiert Skripte mit wörtlichen Schadmustern. Erkennungsmuster werden deshalb aus Teilen zusammengesetzt.

## 7. Release

1. Version setzen: `Version`, `AssemblyVersion` und `FileVersion` in `Directory.Build.props`,
   `$script:WaechterVersion` in `engine\lib\Common.ps1`, neuer Eintrag in [CHANGELOG.md](../CHANGELOG.md).
2. `dotnet run --project tests\Onidev.Shield.Assistent.Tests` ausführen.
3. `build\Build.cmd` ausführen. Es zählt nur ein Lauf mit „ERGEBNIS: ERFOLGREICH“.
4. Paket nach `C:\Program Files\ONIDEV\Shield\` kopieren und von Hand prüfen: Status, Scan, „Complete Scan“, Bericht,
   Quarantäne und Wiederherstellung mit einem selbst angelegten, harmlosen Testeintrag, Neustart als Administrator.
5. `dist\ONIDEV-SHIELD\` als `ONIDEV-SHIELD-<Version>-win-x64.zip` packen, mit `Get-FileHash -Algorithm SHA256` die
   Prüfsumme bilden und beides veröffentlichen. Debug-Pakete nicht weitergeben.
