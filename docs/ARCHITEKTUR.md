# ONIDEV Shield – Architektur

Wie Oberfläche und Engine aufgebaut sind, welche Daten sie austauschen und welche Regeln ein Engine-Modul einhalten
muss. Bauen, Testen und Konventionen stehen in [ENTWICKLUNG.md](ENTWICKLUNG.md), das genaue Protokoll in
[ENGINE-PROTOKOLL.md](ENGINE-PROTOKOLL.md).

**Inhalt:**
[1. Überblick](#1-überblick) ·
[2. Oberfläche](#2-oberfläche) ·
[3. Engine](#3-engine) ·
[4. Fund-Objekt](#4-fund-objekt) ·
[5. Datenordner, Bericht und Quarantäne](#5-datenordner-bericht-und-quarantäne) ·
[6. Regeln für Module](#6-regeln-für-module) ·
[7. Was geprüft wird](#7-was-geprüft-wird) ·
[8. Schweregrade und Whitelist](#8-schweregrade-und-whitelist) ·
[9. Schutz an der Schnittstelle](#9-schutz-an-der-schnittstelle)

## 1. Überblick

```
┌───────────────────── OnidevShield.exe (WPF, .NET 10, x64) ─────────────────────┐
│  Onidev.Shield.App         Views, ViewModels (eigenes MVVM), Services          │
│  Onidev.Shield.Assistent   Seite „Claude fragen“                               │
│  Onidev.Shield.Core        Engine-Anbindung, Modelle, Berichte, Einstellungen  │
└──────────────────────────────┬─────────────────────────────────────────────────┘
       Prozessstart je Auftrag │  ▲  stdout: eine Zeile je Ereignis, "@@AF@@" + JSON
                               ▼  │  stderr: Fehlertext, Exitcode 0/1/2
┌──────────────── powershell.exe 5.1, engine\Waechter.ps1 ───────────────────────┐
│  lib\      Common.ps1, Schutz.ps1, Nativ.ps1                                   │
│  modules\  Persistenz, System, Projekte, Bibliotheken,                         │
│            QuarantaeneBericht, Bericht                                         │
└────────────────────────────────────────────────────────────────────────────────┘
```

Die Oberfläche startet für jeden Auftrag einen eigenen Engine-Prozess und liest dessen Ausgabe Zeile für Zeile. Ein
Abbruch beendet den Prozessbaum. Weil Scans nur lesen, bleiben dabei keine halben Änderungen zurück.

Die Engine läuft auch ohne Oberfläche: `engine\Start-Waechter.cmd` zeigt ein Menü, `engine\Waechter.ps1` lässt sich
direkt in der Konsole aufrufen. Beide Wege benutzen dieselben Module.

## 2. Oberfläche

| Projekt | Inhalt |
|---|---|
| `src\Onidev.Shield.Core` | Alles ohne WPF: `Engine\` (Prozessstart, Protokoll, Manifest), `Modelle\`, `Berichte\`, `Einstellungen\`, `Infrastruktur\` (Pfade, Logs, sichere Dateien) |
| `src\Onidev.Shield.App` | WPF-App: `Views\`, `ViewModels\`, `Services\`, `Controls\`, `Themes\`, eigenes MVVM in `Mvvm\`, Messläufe in `Diagnose\` |
| `src\Onidev.Shield.Assistent` | „Claude fragen“: Anbindung an Anthropic (`Gespraech\`), nur lesende Werkzeuge (`Werkzeuge\`), verschlüsselter Speicher (`Sicherheit\`), Seite (`Oberflaeche\`) |

Die wichtigsten Klassen der Engine-Anbindung in `Core\Engine\`:

| Klasse | Aufgabe |
|---|---|
| `EngineClient` | startet den Prozess, liest stdout und stderr, bricht ab, meldet das Ergebnis |
| `EngineArgumente` | baut die Argumentliste und die bereinigte Umgebung |
| `EngineManifest` | vergleicht die Engine-Dateien vor jedem Start mit den eingebetteten SHA256-Werten |
| `ZeilenLeser`, `EreignisParser`, `TolerantJson` | machen aus stdout Ereignisse; Zeilen über 1 MiB gelten als defekt |
| `ScanBewertung` | entscheidet, ob ein Scan vollständig, unvollständig oder fehlgeschlagen ist |
| `DatenOrdnerStand` | merkt sich, welcher Datenordner im Admin-Lauf gilt |
| `KomplettScanWurzeln` | Standardordner für „Complete Scan“ |

In der App verteilt `EngineDienst` die Ereignisse gebündelt auf den UI-Thread. `ScanSitzung` hält einen laufenden Scan,
`FundAktionsAblauf` führt durch Vorschau, Bestätigung und Aktion.

Zeitlimits der Oberfläche: Status, Quarantäneliste und Vorschau 90 Sekunden, Quarantäne und Wiederherstellen
10 Minuten. Scans haben kein Limit. Kommt zwei Minuten lang kein Ereignis, zeigt die App einen Hinweis.

## 3. Engine

### Dateien

```
engine\
  Waechter.ps1                    Ablauf eines Laufs, Parameter, Ereignisse start/modul/status/vorschau/aktion/ende
  Start-Waechter.cmd              Menü für die Konsole
  lib\Common.ps1                  gemeinsame Funktionen für alle Module
  lib\Schutz.ps1                  Datenordner, Pfad-Parameter, Sammeln der Funde
  lib\Nativ.ps1                   wenige Windows-API-Aufrufe, wird nur bei Bedarf geladen
  modules\Persistenz.ps1          Autostarts und Nutzlasten in der Registry
  modules\System.ps1              Defender, Prozesse, Dateien, Netzwerk, Browser, Ereignisprotokolle
  modules\Projekte.ps1            versteckte Befehle in Projektordnern, Bereinigung einzelner Stellen
  modules\Bibliotheken.ps1        Binärdateien, NuGet-Pakete, Erweiterungen von VS und VS Code
  modules\QuarantaeneBericht.ps1  Vorschau, Quarantäne, Liste, Wiederherstellung
  modules\Bericht.ps1             HTML-Bericht
  tests\                          Testläufer und Tests, wird nicht ausgeliefert
  tools\Fix-Encoding.ps1          setzt die Kodierung der .ps1-Dateien, wird nicht ausgeliefert
```

Die Modulliste ist fest (`$script:WaechterModulDateien` in `Common.ps1`). Andere Dateien im Ordner `modules\` werden nie
geladen, nur gemeldet.

### Ablauf eines Scans

1. `Waechter.ps1` setzt `PSModulePath` auf den Systemordner, lädt `Common.ps1` und `Schutz.ps1` und prüft die Parameter.
   Ungültige Parameter enden mit Exitcode 2.
2. `Resolve-WaechterDatenOrdner` wählt und prüft den Datenordner. Danach entsteht der Kontext (`New-WaechterKontext`).
3. Die Moduldateien werden einzeln geladen. Eine kaputte Datei wird gemeldet, die übrigen laufen weiter.
4. Je Modul des Laufs ruft die Engine die Einstiegsfunktion auf und sammelt die Funde. Jeder Fund geht sofort als
   Ereignis an die Oberfläche. Doppelte Funde werden zusammengeführt.
5. Die Funde werden nach Schwere sortiert und als JSON-Bericht gespeichert, daneben ein HTML-Bericht.
6. Zum Schluss kommt das Ereignis `ende`, in der Konsole eine Zusammenfassung.

| Modus | Module |
|---|---|
| `Scan` | Persistenz, System, Projekte (mit `-OhneProjekte` nur die ersten zwei) |
| `ProjektScan` | Projekte |
| `KomplettScan` | Projekte, Bibliotheken |
| `Status`, `Vorschau`, `Quarantaene`, `QuarantaeneListe`, `Wiederherstellen` | kein Scan |

### Parameter von `Waechter.ps1`

| Parameter | Bedeutung |
|---|---|
| `-Modus` | siehe oben, Standard `Scan` |
| `-Ausgabe` | `Konsole` (Standard) oder `JsonStream` für die Oberfläche |
| `-DatenOrdner` | absoluter Ordner für Berichte und Quarantäne; ohne Angabe wählt die Engine selbst |
| `-ProjektPfade` | Projektordner, mehrere mit `\|` getrennt; Standard: Desktop, Downloads, Dokumente, `source\repos` |
| `-Ausschluesse` | absolute Ordner, die kein Modul liest |
| `-Tage` | Zeitraum für „neu“ bei Dateien und Ereignissen, 1 bis 3650, Standard 30 |
| `-Schnell` | geringere Tiefe und kleinere Limits |
| `-OhneProjekte` | nur bei `Scan`: ohne Modul Projekte |
| `-MitDefender` | nur bei `KomplettScan`: lässt Windows Defender die Ordner zusätzlich prüfen |
| `-OhneBericht` | keinen Bericht schreiben |
| `-Ids` | Fund-Ids oder Quarantäne-Ids, mit `\|` getrennt |
| `-BerichtPfad` | Bericht, auf den sich Vorschau und Quarantäne beziehen |
| `-Bestaetigt` | ändernde Modi ohne Rückfrage; im `JsonStream` Pflicht |
| `-KeineFragen` | Konsole ohne Rückfragen |

Unbekannte Parameter enden mit Exitcode 2.

## 4. Fund-Objekt

Funde entstehen nur über `New-WaechterFund`. Die Funktion bildet die Id, wendet die Whitelist an, kürzt lange Werte,
macht unsichtbare Zeichen sichtbar und sendet das Ereignis. Welche Felder die Oberfläche bekommt, steht in
[ENGINE-PROTOKOLL.md, Abschnitt 4](ENGINE-PROTOKOLL.md#4-fund-objekt).

Die Id hängt an `Kategorie`, `Ort`, `Name`, `Zeile` und `Wert`. Damit sie zwischen zwei Läufen gleich bleibt, haben
diese Felder je Objektart eine feste Form:

| Objekt | `Ort` | `Name` | `Wert` |
|---|---|---|---|
| Registry-Wert | Schlüssel als `HKCU:\Software\...` | Wertname, leer für den Standardwert | Daten als Text |
| Registry-Schlüssel | Schlüssel | leer | kurze Zusammenfassung |
| Datei | voller Pfad | Dateiname | Befehl, Ausschnitt oder leer |
| Geplante Aufgabe | Pfad und Name der Aufgabe | Name der Aufgabe | Aktionen |
| Dienst | `HKLM:\SYSTEM\CurrentControlSet\Services\<Name>` | Dienstname | Programmpfad oder ServiceDll |
| Prozess | Programmpfad | Prozessname | Befehlszeile |
| Projektdatei | voller Pfad | Element oder Schlüssel, z. B. `scripts.postinstall` | Ausschnitt, dazu `Zeile` |

### Aktionen

Eine Aktion entsteht nur über `New-WaechterAktion` und wird erst nach der Bestätigung ausgeführt.

| Typ | Was passiert |
|---|---|
| `Keine` | nur ein Hinweis, die Empfehlung beschreibt das Vorgehen von Hand |
| `RegistryWert` | Wert sichern, dann löschen oder auf den Sollwert setzen |
| `RegistrySchluessel` | Schlüssel mit allen Unterschlüsseln sichern, dann löschen |
| `Datei` | Datei verschleiert sichern, dann am Originalort löschen |
| `GeplanteAufgabe` | Definition sichern, Aufgabe deaktivieren |
| `Dienst` | Starttyp merken, Dienst deaktivieren und stoppen |
| `DateiBereinigen` | Datei sichern, dann eine einzelne Stelle entfernen |

`DateiBereinigen` kennt drei Methoden: `XmlElement` (über einen XPath), `JsonSchluessel` (über einen Pfad wie
`tasks[0].command`) und `Zeilen`. Hat sich eine Datei oder ein Wert seit dem Scan verändert, wird die Aktion
übersprungen.

## 5. Datenordner, Bericht und Quarantäne

```
<DatenOrdner>\
  Berichte\Bericht_yyyyMMdd_HHmmss.json    alle Funde mit vollen Werten, Grundlage für Aktionen
  Berichte\Bericht_yyyyMMdd_HHmmss.html    derselbe Bericht zum Lesen
  Quarantaene\protokoll.log
  Quarantaene\q-yyyyMMdd-NNNN\             ein Ordner je Aktion
    eintrag.json                           Übersicht, Status, Prüfsummen
    original.quarantaene                   genaue Originaldaten, verschleiert
  Quarantaene\Sicherungen\s-...\           Kopien ganzer Dateien, verschleiert, mit meta.json
```

- Ohne Adminrechte ist der Datenordner `%LOCALAPPDATA%\ONIDEV\Shield`, im Admin-Lauf `%ProgramData%\ONIDEV\Shield` mit
  geschützten Rechten. Regeln und Ersatzordner: [ENGINE-PROTOKOLL.md, Abschnitt 5](ENGINE-PROTOKOLL.md#5-datenordner--datenordner).
- In den eigenen Programmordner schreibt die Engine nie.
- Kopf des JSON-Berichts: `Format` (`Waechter-Bericht`), `FormatVersion` (1), `Produkt`, `EngineVersion`, `Erstellt`,
  `Startzeit`, `Modus`, `Computer`, `Benutzer`, `IstAdmin`, `Windows`, `Tage`, `Schnell`, `ProjektPfade`,
  `BibliotheksWurzeln`, `MitDefender`, `DauerMs`, `Zaehlung`, `Module`, `Funde`.
- Der HTML-Bericht enthält nur ein eigenes Skript für Suche und Filter, das per CSP-Hash festgelegt ist, und lädt nichts
  nach. Texte aus Funden werden HTML-kodiert.
- Reihenfolge bei jeder Änderung: Sicherung schreiben und prüfen, Eintrag schreiben, erst dann das Original ändern.
- Wiederherstellen überschreibt nichts. Ist der Platz belegt, meldet die Engine einen Fehler.
- „Verschleiert“ heißt XOR, nicht verschlüsselt. Es verhindert, dass eine Datei versehentlich startet oder ein
  Virenscanner die Sicherung löscht. Vertraulich wird der Inhalt dadurch nicht.

## 6. Regeln für Module

### Einstiegsfunktionen

| Datei | Funktionen |
|---|---|
| `Persistenz.ps1` | `Invoke-WaechterPersistenz` |
| `System.ps1` | `Invoke-WaechterSystem`, `Get-WaechterDefenderStatus` |
| `Projekte.ps1` | `Invoke-WaechterProjekte`, `Get-WaechterProjektBereinigungVorschau`, `Invoke-WaechterProjektBereinigung` |
| `Bibliotheken.ps1` | `Invoke-WaechterBibliotheken`, `Get-WaechterKomplettScanWurzeln` |
| `QuarantaeneBericht.ps1` | `Get-WaechterVorschau`, `Invoke-WaechterAktion`, `Get-WaechterQuarantaeneListe`, `Invoke-WaechterWiederherstellung`, `Invoke-WaechterQuarantaene` |
| `Bericht.ps1` | `New-WaechterBericht` |

Jede Funktion bekommt den Kontext (`-Kontext`). Darin stehen unter anderem Modus, `IstAdmin`, `Tage`, `Stichtag`,
`Schnell`, `ProjektPfade`, das Zeitbudget für Projekte (`Scan` 240 Sekunden, mit `-Schnell` 90, sonst unbegrenzt), die
Ordner und ein Zwischenspeicher. Module lesen den Kontext nur.

### Vertrag

1. Beim Laden passiert nichts: Eine Moduldatei enthält nur Funktionen und Konstanten mit `$script:`.
2. Die Einstiegsfunktion eines Scan-Moduls gibt nur Fund-Objekte in die Pipeline. Rückgaben wie die von `HashSet.Add`
   mit `[void]` unterdrücken.
3. stdout gehört dem Protokoll. Kein `Write-Host`, kein `Read-Host`, kein `[Console]::Write`. Status, Warnungen und
   Fortschritt laufen über `Write-WaechterStatus`.
4. Jede einzelne Prüfung läuft so, dass ihr Fehler das Modul nicht beendet (`Invoke-WaechterPruefung` oder ein eigenes
   `try` mit `Write-WaechterElementFehler`). Kein Fehler wird still verschluckt.
5. Alle Module teilen sich den Skriptbereich. Eigene Funktionen tragen deshalb ein Präfix (`Find-Persistenz*`,
   `Get-System*`, ...). `Waechter` im Namen ist für `lib\` und die Einstiegsfunktionen reserviert.
6. Was ein früheres Modul gemeldet hat, wird nicht noch einmal gemeldet (`Register-WaechterGemeldet`,
   `Test-WaechterGemeldet`).
7. Gefundene Inhalte sind Daten. Sie werden nie ausgeführt, geladen oder importiert.
8. Was ohne Adminrechte nicht lesbar ist, ergibt einen Hinweis im Protokoll und keinen Fund.

### Wichtige Funktionen in `Common.ps1`

| Bereich | Funktionen |
|---|---|
| Befehle bewerten | `Test-WaechterBefehl`, `Test-WaechterKodierterBlob`, `Find-WaechterUnsichtbareZeichen` |
| Pfade | `ConvertTo-WaechterNormPfad`, `Get-WaechterPfad`, `Test-WaechterAusgeschlossen`, `Test-WaechterNetzwerkPfad`, `Get-WaechterPfadAusBefehl`, `Resolve-WaechterProgrammPfad` |
| Dateien | `Get-WaechterDateien`, `Read-WaechterTextDatei`, `Get-WaechterPEInfo`, `Get-WaechterSignatur`, `Get-WaechterDateiHash` |
| Registry | `Get-WaechterRegistryWerte`, `Get-WaechterRegistryWert`, `Get-WaechterRegistryUnterschluessel` |
| Umgebungsvariablen | `Expand-WaechterUmgebung`, `Get-WaechterUmgebungLesarten` |
| Zwischenspeicher | `Get-WaechterCache`, `Get-WaechterProzessListe`, `Get-WaechterDienstListe`, `Get-WaechterAufgabenListe` |
| Schwere | `Get-WaechterMaxSchwere`, `Step-WaechterSchwere`, `Get-WaechterSchwereAusPunkten` |
| Sicherung | `Save-WaechterSicherung`, `Restore-WaechterSicherung`, `Write-WaechterProtokoll` |
| Bericht | `Export-WaechterBerichtJson`, `Import-WaechterBerichtJson`, `Get-WaechterNeuesterBericht` |

Verbindliche Regeln zu Textvergleichen, Pfaden, Umgebungsvariablen und Fehlern stehen in
[ENGINE-PROTOKOLL.md, Abschnitt 7](ENGINE-PROTOKOLL.md#7-pflichtregeln-fuer-code-engine-gui-assistent).

## 7. Was geprüft wird

Die Kennungen (`A4`, `B6`, `C1` ...) tauchen in Warnungen im Protokoll und im Quelltext auf.

**Persistenz**

| Kennung | Bereich |
|---|---|
| A0, A14 | Ketten: Befehle, die aus der Registry oder aus Dateien nachladen |
| A1, A2 | Winlogon, Anmeldeskript, Umgebungsvariablen |
| A3 | Nutzlasten in CLSID-Schlüsseln und großen Registry-Werten |
| A4, A5 | Run-Schlüssel, Autostart-Ordner und deren Umleitung |
| A6, A7, A8 | geplante Aufgaben, Dienste und Treiber, WMI-Abonnements |
| A9, A10, A11 | IFEO und Bedienungshilfen, DLL-Injektion, Systemerweiterungen (LSA, Druckmonitore, Netsh) |
| A12 | COM- und Shell-Hijacking |
| A13, A15 | Konsolen-AutoRun, PowerShell-Profile, Active Setup |

**System**

| Kennung | Bereich |
|---|---|
| B1, B2 | Zustand, Richtlinien, Ausschlüsse und Verlauf von Windows Defender |
| B3 | laufende Prozesse |
| B4, B5 | getarnte Dateien, DLL-Sideloading |
| B6, B7 | hosts-Datei, Proxy, Firewall |
| B8 | Browser-Richtlinien, -Verknüpfungen und -Erweiterungen, Discord |
| B9 | Ereignisprotokolle |
| B10, B11 | Skript-Schutz, Benutzerkonten, Stammzertifikate |
| B12, B13 | Fernwartungsprogramme, Treiber |

**Projekte**

| Kennung | Bereich |
|---|---|
| C1, C2 | MSBuild-Dateien, VS Code und Visual Studio |
| C3 | Paket-Skripte (npm, Composer, `pyproject.toml`, NuGet) |
| C4 | Python |
| C5, C7 | versteckter Code, kodierte Blöcke, unsichtbare Zeichen |
| C6 | Skriptdateien |
| C8 | Git-Hooks und Git-Konfiguration |
| C9 | Editor-Autostart und Build-Skripte (CMake, Make, Gradle, Maven, Unreal) |
| C10, C11 | getarnte Programme, Programmdateien, Verknüpfungen |

**Bibliotheken** prüft vorkompilierte Binärdateien (Tarnung, Signatur, gepackter Inhalt, auffällige Importe und
Zeichenketten), NuGet-Quellen, -Skripte und -Build-Dateien, Erweiterungen, Python-Pfaddateien und auf Wunsch zusätzlich
mit Windows Defender.

## 8. Schweregrade und Whitelist

`Test-WaechterBefehl` vergibt Punkte für einzelne Merkmale eines Befehls, etwa ein verstecktes Fenster, kodierten Inhalt
oder einen Download. Daraus wird eine Schwere:

| Punkte | Schwere |
|---|---|
| ab 80 | Kritisch |
| ab 50 | Hoch |
| ab 25 | Mittel |
| ab 10 | Niedrig |
| darunter | Info |

- Es zählt das Maximum aus der Grundschwere der Prüfstelle und der Schwere aus den Punkten.
- Eine Stufe höher: startet von selbst, liegt unsigniert im Benutzerordner, ist versteckt oder hängt mit einem anderen
  Fund zusammen.
- Eine Stufe tiefer: gültige Signatur eines bekannten Herstellers, Autostart deaktiviert, nur ein altes Ereignis. Eine
  Signatur senkt auffällige Befehle aber nicht unter die Schwere, die sich aus den Punkten ergibt.
- „Kritisch“ braucht belastbare Merkmale. Im Zweifel gilt eine Stufe weniger, und die Beschreibung sagt, was zu prüfen
  ist.

Die Whitelist liegt zentral in `Common.ps1` (`$script:WaechterWhitelist`). Eine Regel nennt Muster für Ort, Name, Wert
oder Signierer; alle angegebenen Muster müssen passen. Ein Treffer verschwindet nicht: Er bleibt als `Info` mit dem Grund
sichtbar und hat keine Aktion. Neue Regeln brauchen eng gefasste Muster und zwei Tests: Der harmlose Fall wird erkannt,
eine bösartige Variante am selben Ort wird weiter gemeldet.

## 9. Schutz an der Schnittstelle

| Mechanismus | Wo |
|---|---|
| Der Build bettet die SHA256-Werte aller Engine-Dateien als Ressource `Onidev.Shield.EngineManifest` ein. Vor jedem Start lehnt die App fehlende, geänderte und zusätzliche Dateien ab. | Target `EngineManifestErzeugen` in `Onidev.Shield.App.csproj`, `EngineManifest.cs` |
| PowerShell wird immer über den festen Systempfad gestartet, mit bereinigter Umgebung und `ProcessStartInfo.ArgumentList`. | `EngineArgumente.cs`, `AppPfade.cs` |
| Ids werden vor der Übergabe auf `^[A-Za-z0-9-]{1,80}$` geprüft. | `IdPruefung.cs` |
| Ein Admin-Lauf vertraut nur dem geschützten Datenordner. | `Schutz.ps1`, `Common.ps1`, `Datenordner.cs` |
| „Als Administrator neu starten“ gibt es nur, wenn die App unter `%ProgramFiles%` liegt. Läuft sie von woanders mit Adminrechten, warnt sie. | `InstallationsOrt.cs`, `ShellViewModel.cs` |
| Als Administrator öffnet die App Berichte, Ordner und Links über den Explorer des Benutzers, also ohne Adminrechte. | `AussenStart.cs`, `SystemDienst.cs`, `OhneAdminrechte.cs` |
| Logs und Einstellungen folgen keinen Links. | `SichereDatei.cs`, `EinstellungenSpeicher.cs`, `GuiLog.cs` |
| Schließen und Neustart unterbrechen keine laufende Änderung. | `ShellViewModel.cs`, `EngineDienst.cs` |
| Fehlt eine Prüfung, gilt der Scan nie als sauber. | `ScanVollstaendigkeit.cs`, `ScanSitzung.cs`, `DashboardViewModel.cs` |
| Die Engine greift nie auf Netzwerkpfade zu. | `Test-WaechterNetzwerkPfad` in `Common.ps1`, `PfadPruefung.cs` |
| Demo-Daten (`tools\MockEngine.ps1`) gibt es nur in Debug-Builds. | `Onidev.Shield.App.csproj`, `Build.ps1` prüft das Paket |

Bekannte Lücken stehen in [SECURITY.md](../SECURITY.md).
