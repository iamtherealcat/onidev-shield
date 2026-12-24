# ONIDEV Shield – Engine-Protokoll (GUI <-> Scan-Engine)

Protokollversion 1. Verbindliche Schnittstelle zwischen der WPF-GUI (C#, `Onidev.Shield.Core`) und der
Scan-Engine "Waechter" (PowerShell 5.1, `engine\Waechter.ps1`). Beide Seiten halten sich exakt an
dieses Dokument. Aenderungen nur hier.

## 1. Prozessaufruf

```
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "<AppDir>\engine\Waechter.ps1"
    -Ausgabe JsonStream
    -DatenOrdner "%LOCALAPPDATA%\ONIDEV\Shield"
    -Modus <Modus>
    [modusabhaengige Parameter]
```

- `-ExecutionPolicy Bypass` gilt nur fuer diesen einen Prozess, nichts am System wird umgestellt.
- Listen-Parameter (`-Ids`, `-ProjektPfade`) uebergibt die GUI als EINEN String, Eintraege getrennt
  durch `|` (kommt in Windows-Pfaden nicht vor). Die Engine teilt jeden erhaltenen String an `|` auf.
  So funktioniert auch der Konsolenaufruf mit echten Arrays weiter.
- Die GUI uebergibt Argumente ueber `ProcessStartInfo.ArgumentList` (korrektes Quoting).
- Abbruch: Die GUI beendet den Prozessbaum (`Process.Kill(entireProcessTree: true)`). Scans sind rein
  lesend, ein Abbruch hinterlaesst daher keine halben Aenderungen.

| Modus | Zusaetzliche Parameter | Ereignisse (Reihenfolge) |
|---|---|---|
| `Scan` | `[-ProjektPfade "a\|b"] [-OhneProjekte] [-Tage <int>] [-Schnell]` | start, (modul, fortschritt*, log*, fund*)*, ende |
| `ProjektScan` | `[-ProjektPfade "a\|b"]` (ohne: Standard-Projektordner, 6.9) | start, modul, fortschritt*, fund*, ende |
| `KomplettScan` | `[-ProjektPfade "a\|b"] [-MitDefender]` (ohne Pfade: Standard-Wurzeln, 6.16) | start, (modul, fortschritt*, log*, fund*)*, ende |
| `Status` | – | start, status, ende |
| `Vorschau` | `-Ids "id1\|id2" [-BerichtPfad <json>]` | start, vorschau*, ende |
| `Quarantaene` | `-Ids "id1\|id2" -Bestaetigt [-BerichtPfad <json>]` | start, aktion*, ende |
| `QuarantaeneListe` | – | start, quarantaeneEintrag*, ende |
| `Wiederherstellen` | `-Ids "q1\|q2" -Bestaetigt` | start, aktion*, ende |

- Ohne `-BerichtPfad` nimmt die Engine den neuesten JSON-Bericht in `<DatenOrdner>\Berichte\`.
  Die GUI uebergibt `-BerichtPfad` trotzdem IMMER (6.1).
- `-OhneProjekte` (nur `Scan`): kein Modul `Projekte`, `start.module` ohne `Projekte`, Standard-Projektordner werden
  nicht gelesen. Die GUI sendet es, wenn „Projektordner einbeziehen“ aus ist. Zusammen mit `-ProjektPfade`: Exitcode 2.
- `-MitDefender` gibt es nur bei `KomplettScan`. In jedem anderen Modus: Exitcode 2.
- `Quarantaene` / `Wiederherstellen` ohne `-Bestaetigt` im JsonStream-Modus: Fehler, Exitcode 2.
  Die Bestaetigung holt die GUI selbst per Dialog ein, nachdem sie die Vorschau angezeigt hat.
- **Pfad-Parameter:** `-ProjektPfade`, `-BerichtPfad` und `-DatenOrdner` prueft die Engine zuerst
  nach 6.17 und fasst sie erst danach an (kein Exists und kein GetFullPath vorher). Umgebungsvariablen ersetzt sie genau
  einmal. Steht danach noch ein `%` im Pfad, gilt der Eintrag als nicht verwendbar (Folgen wie unten). Danach arbeitet
  sie nur mit dem geprueften, normalisierten Pfad.
  - `-ProjektPfade`: Eintraege im Netz, mit Link ins Netz oder nicht pruefbar werden uebersprungen. Direkt nach `start`
    kommt je Eintrag ein `log` mit `stufe` `warnung` und Grund. Ist kein Eintrag verwendbar: Exitcode 2.
  - `-BerichtPfad`: Netzwerkpfad, Link ins Netz, nicht pruefbar, relativer Pfad oder Datei nur online: Exitcode 2, die
    Datei wird nie geoeffnet. Im Admin-Lauf zusaetzlich nur ein Dateiname direkt in `<DatenOrdner>\Berichte\` (5.).
  - `-DatenOrdner` im Netz: Exitcode 2. Liegt der Standard-Datenordner im Netz (z.B. umgeleitetes Profil): Exitcode 1.
- `Quarantaene` deckt alle Aktionstypen ab, auch `DateiBereinigen` (versteckte Befehle aus
  Projektdateien entfernen, vorher gesichert, wiederherstellbar).
- `log`-Ereignisse koennen in JEDEM Modus zwischen `start` und `ende` vorkommen, auch wo die Tabelle sie nicht nennt.
- Randfaelle und Praezisierungen: Abschnitt 6 (verbindlich, geht bei Widerspruechen vor).

## 2. Ausgabeformat

- stdout, UTF-8 ohne BOM. Die Engine setzt im JsonStream-Modus `[Console]::OutputEncoding` auf UTF-8.
- Jedes Ereignis ist genau EINE Zeile: Praefix `@@AF@@` + kompaktes JSON-Objekt.
- Zeilen ohne Praefix sind freier Log-Text (GUI zeigt sie gedimmt im Terminal-Log).
- stderr = Fehlertext (GUI zeigt ihn rot).
- Im JsonStream-Modus keine interaktiven Abfragen (`Read-Host` verboten) und keine Farbausgabe.
- Exitcode: 0 = ok, 1 = Laufzeitfehler, 2 = ungueltige Parameter. Bei Exitcode 1/2 kann `ende` fehlen (6.2).
- Feldnamen wie unten. Die GUI liest Gross-/Kleinschreibung-unabhaengig, PascalCase aus
  `ConvertTo-Json` ist also in Ordnung. Zeitwerte ISO 8601 lokal (`yyyy-MM-ddTHH:mm:ss`).
  Fehlende Werte = `null`. Zusaetzliche Felder sind erlaubt, die GUI ignoriert Unbekanntes.

## 3. Ereignisse

### start
```json
{"typ":"start","version":"1.0.0","modus":"Scan","istAdmin":false,"zeit":"2026-12-06T01:23:45","module":["Persistenz","System","Projekte"]}
```

### modul
```json
{"typ":"modul","name":"Persistenz","status":"laeuft","dauerMs":null,"anzahl":null,"fehler":null}
{"typ":"modul","name":"Persistenz","status":"fertig","dauerMs":5230,"anzahl":4,"fehler":null}
```
`status`: `laeuft` | `fertig` | `fehler`

Moduldatei nicht ladbar (fehlt, kaputt oder ohne Einstiegsfunktion):
- Scan-Modi: Jedes Modul des Laufs (aus `start.module`) mit nicht ladbarer Datei bekommt genau ein `modul`-Ereignis
  mit `status` `fehler`, ohne vorheriges `laeuft`. Darin sind `dauerMs` 0 und `anzahl` 0, und `fehler` lautet
  `Moduldatei nicht geladen: modules\<Name>.ps1 - <Grund>`.
- Jede nicht ladbare Datei ergibt ausserdem ein `log` mit `stufe` `fehler` und einen `ENG`-Fund `Mittel`
  (Kategorie `Engine-Fehler`).
- Die uebrigen Module laufen weiter. Die GUI zeigt den Scan als unvollstaendig.
- Ist kein Modul des Laufs nutzbar, endet der Lauf nach `start` und den `modul`-Ereignissen mit Exitcode 1, ohne
  Bericht und ohne `ende`.
- Eine Datei, die laedt, deren Einstiegsfunktion aber fehlt, gilt genauso als nicht ladbar. Es gibt kein `laeuft`,
  `dauerMs` ist 0, der Fund ist `Mittel`, dazu kommt das `log`. Der Grund im Text nennt die fehlende
  Einstiegsfunktion.
- Nicht ladbar ist auch eine Datei, die das Laden mit `break` oder `continue` auf oberster Ebene vorzeitig verlaesst,
  auch zu einer fremden Sprungmarke. Grund: `Datei beendet das Laden vorzeitig (break oder continue auf oberster
  Ebene).` Die anderen Dateien laden normal weiter. `exit` und `return` beenden nur die eigene Datei. Fehlt
  danach die Einstiegsfunktion, gilt der Punkt davor.
- `KomplettScan` mit nicht nutzbarem `Bibliotheken.ps1`. Nicht nutzbar heisst: nicht ladbar wie oben oder
  ohne `Get-WaechterKomplettScanWurzeln`. Ohne diese Funktion gilt die Datei in allen Modi als nicht ladbar.
  - Die Engine sendet trotzdem `start`. `Bibliotheken` bekommt `status` `fehler` wie oben.
  - `Projekte` laeuft mit Ersatz-Wurzeln: den angegebenen `-ProjektPfade`, sonst den Standard-Projektordnern.
  - Direkt nach dem `log` mit den KomplettScan-Wurzeln kommt ein `log` mit `stufe` `warnung`:
    `KomplettScan eingeschraenkt: modules\Bibliotheken.ps1 ist nicht nutzbar. Projekte prueft nur die Standard-Projektordner; Bibliotheken, NuGet-Pakete und Erweiterungen werden nicht geprueft.`
    Mit `-ProjektPfade` steht dort `die angegebenen Pfade` statt `die Standard-Projektordner`. Mit `-MitDefender`
    folgt ` Die Defender-Pruefung entfaellt.`
  - Im Bericht ist `MitDefender` dann false, die Bibliotheks-Wurzeln sind leer. Exitcode 0.
  - Ist auch `Projekte.ps1` nicht ladbar, gilt der Fall "kein Modul des Laufs nutzbar" (Exitcode 1, ohne diese
    Warnung).
  - Wirft `Get-WaechterKomplettScanWurzeln`, liefert es `$null` oder kein einzelnes Objekt mit `Projektwurzeln` und
    `Alle`, oder endet der Aufruf vorzeitig (`break`, `continue`, `exit`), gilt dasselbe: `start`, Ersatz-Wurzeln, die
    Warnung oben, Exitcode 0. `Bibliotheken` bekommt genau ein `modul` mit `status` `fehler` (ohne `laeuft`, `dauerMs`
    0, `anzahl` 0) und zaehlt als Laufzeitabbruch (7.2). `fehler` lautet je nach Fall:
    - `Get-WaechterKomplettScanWurzeln: <Meldung> (<Datei>, Zeile <N>)`
    - `Get-WaechterKomplettScanWurzeln: keine Rueckgabe.`
    - `Get-WaechterKomplettScanWurzeln: Rueckgabe ist kein einzelnes Objekt mit Projektwurzeln und Alle.`
    - `Get-WaechterKomplettScanWurzeln: Aufruf endete vorzeitig (break, continue oder exit).`
- Andere Modi melden die nicht ladbare Datei nur als `log` mit `stufe` `fehler` direkt nach `start`.

Abschlusszeile: Hat in einem Scan-Modus mindestens ein Modul des Laufs `status` `fehler`, kommt direkt vor `ende` genau
ein `log` mit `stufe` `warnung`, zum Beispiel:
`Scan unvollstaendig: nicht geladen: Persistenz, System; abgebrochen: Projekte`
- `nicht geladen`: Das Modul ist nie gelaufen (Ladefehler, fehlende Einstiegsfunktion).
- `abgebrochen`: Das Modul ist mit einem Laufzeitfehler abgebrochen (7.2).
- Die Namen stehen in der Reihenfolge des Laufs. Ein leerer Teil entfaellt.
- Keine Zeile, wenn der Lauf mit Exitcode 1 ohne `ende` endet, wenn ein Ladefehler nur eine Datei ausserhalb des Laufs
  betrifft oder wenn ein Modul fertig wurde und nur einzelne Pruefungen fehlschlugen.
- Die Zusammenfassungszeile je Modul (`Modul <Name>: <N> Fund(e) in <T> s`) hat bei `status` `fehler` die `stufe`
  `warnung`. Den Fehler selbst meldet das `log` mit `stufe` `fehler` davor.

### fortschritt
```json
{"typ":"fortschritt","modul":"Projekte","text":"Durchsuche D:\\Projekte\\beispiel ...","prozent":42}
```
`prozent`: 0–100 oder `null` (unbestimmt).

### log
```json
{"typ":"log","stufe":"warnung","text":"Ohne Admin-Rechte: Defender-Ausschluesse nicht lesbar"}
```
`stufe`: `info` | `warnung` | `fehler`

### fund
```json
{"typ":"fund","fund":{ "...": "Fund-Objekt, siehe Abschnitt 4" }}
```
Wird SOFORT gesendet, sobald ein Modul den Fund erzeugt (Live-Anzeige in der GUI).

### status
```json
{"typ":"status","istAdmin":false,
 "defender":{"echtzeit":true,"verhalten":true,"manipulationsschutz":false,"cloud":false,"pua":false,
             "probenUebermittlung":false,"signaturVersion":"1.463.622.0","signaturAlterTage":0,
             "letzterSchnellscan":"2026-12-05T12:00:00","letzterVollscan":null,"aktiveBedrohungen":0},
 "letzterScan":"2026-12-06T01:30:00",
 "letzterScanFunde":{"Kritisch":0,"Hoch":2,"Mittel":5,"Niedrig":1,"Info":7},
 "quarantaeneAnzahl":3,"engineVersion":"1.0.0",
 "letzterKomplettScan":"2026-12-06T02:10:00",
 "letzterKomplettScanFunde":{"Kritisch":0,"Hoch":0,"Mittel":1,"Niedrig":0,"Info":4}}
```
Nicht ermittelbare Werte (z.B. ohne Admin) = `null`. `letzterKomplettScan` / `letzterKomplettScanFunde` stammen aus
dem neuesten Bericht mit Modus `KomplettScan` (sonst null, 6.16).

### vorschau
```json
{"typ":"vorschau","id":"PROJ-1a2b3c4d","titel":"Versteckter PreBuildEvent-Befehl","aktionTyp":"DateiBereinigen",
 "ort":"D:\\Projekte\\beispiel\\beispiel.vcxproj","text":"Folgender Abschnitt wird entfernt:\n...","fehler":null}
```
`text` = exakt das, was geloescht, verschoben oder geaendert wuerde (bei `DateiBereinigen` der zu
entfernende Ausschnitt mit Kontextzeilen, bei Registry Schluessel + Wert). Unbekannte Id:
`text` = null, `fehler` = Grund.

### aktion
```json
{"typ":"aktion","id":"PERS-3fa9c1d2","ergebnis":"ok","text":"Registry-Wert gesichert und entfernt",
 "sicherung":"C:\\Users\\...\\Quarantaene\\q-20261206-0001","quarantaeneId":"q-20261206-0001"}
```
`ergebnis`: `ok` | `fehler` | `uebersprungen`

### quarantaeneEintrag
```json
{"typ":"quarantaeneEintrag","quarantaeneId":"q-20261206-0001","fundId":"PERS-3fa9c1d2",
 "titel":"Versteckter Autostart ueber Winlogon","aktionTyp":"RegistryWert",
 "ort":"HKCU:\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Winlogon",
 "zeitpunkt":"2026-12-06T01:40:00","wiederherstellbar":true}
```

### ende
```json
{"typ":"ende","modus":"Scan","anzahlFunde":19,"zaehlung":{"Kritisch":0,"Hoch":2,"Mittel":5,"Niedrig":1,"Info":11},
 "berichtHtml":"C:\\...\\Berichte\\Bericht_20261206_013000.html",
 "berichtJson":"C:\\...\\Berichte\\Bericht_20261206_013000.json","dauerMs":183000}
```
Modi ohne Scan (`Status`, `Vorschau`, `Quarantaene`, `QuarantaeneListe`, `Wiederherstellen`): `anzahlFunde`,
`zaehlung`, `berichtHtml`, `berichtJson` = null. `Scan` / `ProjektScan` / `KomplettScan` mit `-OhneBericht`: nur die
Berichtspfade = null.

## 4. Fund-Objekt

```json
{
  "id": "PERS-3fa9c1d2",
  "modul": "Persistenz",
  "kategorie": "Winlogon",
  "schwere": "Kritisch",
  "titel": "Versteckter Autostart ueber Winlogon",
  "beschreibung": "Leicht verstaendliche Erklaerung fuer Laien.",
  "ort": "HKCU:\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Winlogon",
  "wert": "explorer.exe,C:\\Windows\\System32\\conhost.exe --headless ... (gekuerzt)",
  "empfehlung": "In Quarantaene verschieben",
  "zeile": null,
  "indikatoren": ["conhost-headless", "hidden", "FromBase64String"],
  "aktion": {"typ": "RegistryWert", "schluessel": "HKCU:\\...\\Winlogon", "name": "Shell"},
  "zeit": "2026-12-06T01:23:45"
}
```

- `id`: stabil zwischen Laeufen und je Lauf eindeutig: Praefix `PERS` / `SYS` / `PROJ` / `BIB` / `ENG`, `-`, Hex-Hash
  (SHA256 aus Kategorie, Ort, Name, Zeile, Wert). Engine 1.0.0 verwendet 16 Hex-Zeichen, die Beispiele hier sind
  gekuerzt. Die Laenge des Hash-Teils ist NICHT Teil des Vertrags. Bei einer Kollision mit anderem Inhalt haengt die
  Engine `-2`, `-3` ... an.
  Die GUI behandelt die Id als undurchsichtigen Text; vor der Uebergabe an die Engine prueft sie nur den Zeichensatz
  `^[A-Za-z0-9-]{1,80}$` (Schutz der Kommandozeile).
- `modul`: `Persistenz` | `System` | `Projekte` | `Bibliotheken` | `Engine`
- `schwere`: `Kritisch` | `Hoch` | `Mittel` | `Niedrig` | `Info`
- `aktion.typ`: `Keine` | `RegistryWert` | `RegistrySchluessel` | `Datei` | `GeplanteAufgabe` |
  `Dienst` | `DateiBereinigen`. Weitere Felder je Typ sind Engine-intern; die GUI zeigt nur `typ`
  und reicht die `id` an die Engine weiter.
- `zeile`: Zeilennummer bei Datei-/Projekt-Funden, sonst null.
- `indikatoren`: optional, Liste getroffener Indikatoren.
- Zusaetzliche optionale Felder: `name`, `schwereRang`, `punkte`, `whitelist`, `daten` (siehe 6.13), `gekuerzt` (6.15),
  `sha256`, `signatur`, `signierer`, `dateityp` (6.16).

## 5. Datenordner (`-DatenOrdner`)

```
<DatenOrdner>\Berichte\            Bericht_yyyyMMdd_HHmmss.html / .json   (Engine)
<DatenOrdner>\Quarantaene\         Engine-intern (Sicherungen, Metadaten, protokoll.log)
```

- **Nicht-Admin-Lauf:** `-DatenOrdner "%LOCALAPPDATA%\ONIDEV\Shield"`.
- **Admin-Lauf** (die GUI laeuft selbst als Administrator): `-DatenOrdner "%ProgramData%\ONIDEV\Shield"`.
  Die Engine legt diesen Ordner mit geschuetzter ACL an (SYSTEM und Administratoren Vollzugriff, Benutzer nur lesen)
  und prueft Besitzer und ACL bei jedem Admin-Lauf. Einen Datenordner, den Nicht-Admins beschreiben koennen, lehnt
  ein Admin-Lauf ab (Exitcode 2, Grund in stderr). Grund: Ein Admin-Lauf darf keinen Berichten oder
  Quarantaene-Daten vertrauen, die jedes Programm des Benutzers aendern kann.
- **Ersatzordner:** Ist der Standard-Admin-Datenordner blockiert (fremder Besitzer, offene ACL, Link),
  legt die Initialisierung ihn beiseite und nimmt `<Basis>\ONIDEV-<16 Hex>\Shield` unter derselben Basis. Jede
  andere Abweichung endet mit Exitcode 1. Die Engine meldet den Wechsel mit beiden Pfaden als `log` mit `stufe`
  `warnung` direkt nach `start` (bei Exitcode 1 oder 2 zusaetzlich auf stderr). `-BerichtPfad` gilt nur aus dem
  tatsaechlich verwendeten Ordner. Im beiseite gelegten Ordner liest und schreibt die Engine nichts.
  Die Warnung endet mit dem Satz `Dieser Lauf nutzt den geschuetzten Ersatzordner <Pfad>.` Daran erkennt die GUI den
  Ersatzordner. Sie sucht Berichte dann auch dort und uebergibt `-BerichtPfad` nur aus diesem Ordner. Der Wortlaut
  des Satzes ist Teil des Vertrags und darf nicht geaendert werden.
- **Eigener Admin-Datenordner** (Admin-Lauf mit anderem `-DatenOrdner`): Die Engine prueft zusaetzlich jeden Eintrag in
  `Berichte\` und `Quarantaene\` (Besitzer und ACL wie beim Ordner; Reparse-Punkte werden abgelehnt und nie
  durchlaufen). Fremder Inhalt oder mehr als 20000 Eintraege: Exitcode 2. Einen in diesem Lauf angelegten Ordner
  entfernt sie dann wieder.
- **Ohne `-DatenOrdner`** (z.B. Start ueber `Start-Waechter.cmd`) waehlt die Engine nach denselben Regeln selbst:
  Nicht-Admin `LocalApplicationData`, Admin `CommonApplicationData` (ueber `GetFolderPath`, nie ueber
  Umgebungsvariablen) + `\ONIDEV\Shield`. In ihren eigenen Programmordner schreibt sie nie.
- `Logs\` und `einstellungen.json` der GUI bleiben immer pro Benutzer unter `%LOCALAPPDATA%\ONIDEV\Shield`.
- Admin-Aktionen gibt es nur, wenn die GUI selbst als Administrator laeuft ("Als Administrator neu starten").
  Kein `runas`-Kindprozess: dessen stdout laesst sich nicht umleiten.

## 6. Praezisierungen und Randfaelle (verbindlich, Stand Engine 1.0.0)

1. **Bericht fuer Aktionen:** Die GUI uebergibt bei `Vorschau` und `Quarantaene` IMMER `-BerichtPfad` = `berichtJson`
   aus dem `ende`-Ereignis des Scans, dessen Funde sie gerade anzeigt. Auch `ProjektScan` schreibt einen Bericht,
   "der neueste" waere sonst evtl. der falsche. Bericht-Datei existiert nicht: Exitcode 2. Ohne `-BerichtPfad` und
   ohne jeden Bericht: Exitcode 1.
2. **Fehlerende:** Bei Exitcode 1 oder 2 kann `ende` fehlen. Die GUI behandelt "Prozess beendet ohne `ende`" als
   Fehler und zeigt stderr bzw. das letzte `log` mit `stufe` = `fehler`.
3. **Exitcode 0 bei Aktionen** heisst nur "Lauf vollstaendig". Ob jede Aktion geklappt hat, steht im jeweiligen
   `aktion`-Ereignis (`ok` / `fehler` / `uebersprungen` + `text`). Zusaetzlich kann ein `log` kommen.
4. **`aktion` bei `Quarantaene`:** `id` = Fund-Id; `quarantaeneId` = neue Quarantaene-Id bei `ok`, sonst null.
   Id nicht im Bericht: `fehler` ("Id nicht im Bericht gefunden."). Ziel seit dem Scan veraendert oder verschwunden:
   `uebersprungen` mit Grund (es wird nie etwas anderes entfernt als der gescannte Fund).
5. **`aktion` bei `Wiederherstellen`:** `quarantaeneId` = die angefragte Quarantaene-Id (immer gesetzt; die GUI ordnet
   darueber zu). `id` = Fund-Id, falls bekannt, sonst ebenfalls die Quarantaene-Id. Unbekannte Quarantaene-Id:
   `fehler`. Existiert das Ziel inzwischen wieder: nichts wird ueberschrieben, `fehler` mit Erklaerung.
6. **Quarantaene-Id:** Format `q-yyyyMMdd-NNNN` (z.B. `q-20261206-0001`); die GUI behandelt sie als undurchsichtigen
   Text. `QuarantaeneListe` liefert die Eintraege, die aktiv sind oder sich noch wiederherstellen lassen (z.B.
   nach einer abgebrochenen Aktion), neueste zuerst.
7. **Fund-Ids:** je Lauf eindeutig; je Id genau ein `fund`-Ereignis, es gibt kein Aktualisierungs-Ereignis. Die GUI
   dedupliziert trotzdem defensiv nach `id`. Bei zusammengefuehrten Doppelfunden kann der Bericht eine hoehere Schwere
   zeigen als das `fund`-Ereignis. Nach `ende` ist `berichtJson` massgeblich; die GUI uebernimmt die Funde dann aus dem
   Bericht (die Ids bleiben gleich).
8. **Modi ohne Scan** (`Status`, `Vorschau`, `Quarantaene`, `QuarantaeneListe`, `Wiederherstellen`): `start.module` =
   `[]`; im `ende` sind `anzahlFunde`, `zaehlung`, `berichtHtml`, `berichtJson` = null.
9. **`ProjektScan` ohne `-ProjektPfade`:** scannt die Standard-Projektordner (Exitcode 0, kein Parameterfehler).
   Die GUI uebergibt die Pfade trotzdem immer explizit. `ProjektScan` schreibt wie `Scan` einen
   Bericht (JSON + HTML).
10. **Aktion `Keine`** (z.B. WMI-Eintraege, Defender-Einstellungen, laufende Prozesse, reine Hinweise): kein
    Quarantaene-Knopf; die GUI zeigt stattdessen `empfehlung` als Anleitung.
11. **Status:** `letzterScan` / `letzterScanFunde` stammen aus dem neuesten Bericht eines vollstaendigen Scans (Modus
    `Scan`); gibt es keinen, aus dem neuesten `ProjektScan`-Bericht. KomplettScan-Berichte zaehlen hier nie, sie
    haben eigene Felder (16.).
12. **Selbstausschluss:** Nur die eigenen, bekannten Dateien von App und Engine werden nicht gescannt (sie enthalten
    Erkennungsmuster). Unbekannte Dateien im App-Ordner werden gescannt.
13. **Zusaetzliche Fund-Felder** (optional, wie alle Felder in PascalCase): `name` (Registry-Wertname, Aufgabenname,
    XML-Element ...), `schwereRang` (Zahl, hoeher = schwerer; zum Sortieren), `punkte` (interne Bewertung),
    `whitelist` (null oder Hinweis, warum der Eintrag als bekannt/legitim gilt; die GUI darf ihn als "bekannt"
    kennzeichnen), `daten` (Engine-intern, nicht anzeigen).
14. **Admin-Datenordner:** siehe Abschnitt 5.
15. **Laengen im Ereignisstrom:** Im `fund`-Ereignis kappt die Engine Textfelder: `titel` 200, `name` 500,
    `ort` 2000, `beschreibung` / `empfehlung` je 2000, `wert` 8000 Zeichen, `indikatoren` hoechstens 30 Eintraege zu je
    300 Zeichen. Wurde etwas gekappt, steht `gekuerzt` = true im Ereignis. Der Bericht (JSON) enthaelt die vollen
    Werte; Aktionen arbeiten immer mit dem Bericht. So bleibt jede Zeile weit unter 1 MB. Laengere Zeilen verwirft die
    GUI als defekt.
16. **`KomplettScan`** (GUI-Tab "Complete Scan"): prueft nur Entwicklungsbereiche, also Visual-Studio-Projekte,
    Bibliotheken (DLL, EXE, LIB, .node, .pyd ...), NuGet-Pakete sowie Visual-Studio- und VS-Code-Erweiterungen.
    Rein lesend wie jeder Scan.
    - **Wurzeln:** `-ProjektPfade`; die GUI uebergibt sie immer explizit, vorbelegt mit den Standard-Wurzeln. Ohne
      Pfade nimmt die Engine die Standard-Wurzeln: `<Profil>\source\repos`, `<Dokumente>\Visual Studio *\Projects`,
      `<Profil>\.nuget\packages`, `<LocalAppData>\Microsoft\VisualStudio\*\Extensions`, `<Profil>\.vscode\extensions`
      (ueber `GetFolderPath`, nicht ueber Umgebungsvariablen). Fehlende Ordner werden still uebersprungen.
    - **Einordnung je Wurzel (Engine):** Liegt die Wurzel in `.nuget\packages`, `...\VisualStudio\*\Extensions` oder
      `.vscode\extensions` (oder darunter), ist sie eine Bibliothekswurzel: nur Modul `Bibliotheken`. Jede andere
      Wurzel ist eine Projektwurzel: Module `Projekte` UND `Bibliotheken`.
    - **Ablauf:** `start.module` = `["Projekte","Bibliotheken"]` in dieser Reihenfolge. Ohne Projektwurzel meldet
      `Projekte` sofort `fertig` mit `anzahl` 0.
    - **`-MitDefender`:** Danach laesst `Bibliotheken` Windows Defender die Wurzeln nur pruefen, ohne Aktion
      (`MpCmdRun.exe -Scan -ScanType 3 -File <Wurzel> -DisableRemediation`). Jeder Treffer wird ein Fund:
      `kategorie` `Defender-Treffer`, `schwere` `Kritisch`, `name` = Bedrohungsname, `aktion.typ` `Datei` bei
      bekanntem Dateipfad, sonst `Keine`. Ist Defender nicht verfuegbar oder aus, kommt ein `log` mit `stufe`
      `warnung`, kein Fehler. Waehrenddessen `fortschritt` mit `prozent` = null. Defender bekommt nur Wurzeln, unter
      denen die eigene Aufzaehlung keinen Link ins Netz gefunden hat (17.), weil Defender solchen Links folgen koennte.
      Sonst laeuft Defender fuer diese Wurzel nicht, und ein `log` mit `stufe` `warnung` nennt den Link als Text.
    - **Zusaetzliche Fund-Felder** (optional, auch fuer andere Module erlaubt): `sha256` (64 Hex-Zeichen, klein) fuer
      gepruefte Binaerdateien; `signatur` = `Gueltig` | `Ungueltig` | `Fehlt` | `Unbekannt`; `signierer` (Name aus dem
      Zertifikat oder null); `dateityp` (z.B. `PE32`, `PE32+`, `.NET`, `COFF-Archiv`, `Skript`). Die GUI zeigt
      `sha256` mit Kopier-Knopf.
    - **Aktionen:** `Datei` (Datei in Quarantaene) oder `Keine` (reiner Hinweis, z.B. unsignierte vorkompilierte
      DLL). `Bibliotheken` erzeugt kein `DateiBereinigen`; das bleibt beim Modul `Projekte`.
    - **Bericht und Status:** Bericht wie bei `Scan` (JSON + HTML, `-OhneBericht` moeglich), `ende.modus` =
      `KomplettScan`. `Status` liefert `letzterKomplettScan` / `letzterKomplettScanFunde` aus dem neuesten
      KomplettScan-Bericht; `letzterScan` (11.) bleibt beim Modus `Scan`.
    - **Leistung:** Dateikoepfe statt ganzer Dateien lesen, Zwischenspeicher nach Pfad + Groesse + Aenderungszeit,
      Junctions und Symlinks nicht verfolgen, `fortschritt` hoechstens etwa alle 250 ms.
17. **Netzwerkpfade:** Die Engine greift nie auf Netzwerkpfade zu. Gemeint sind UNC (`\\server\...`),
    `\\?\UNC\...`, WebDAV (`\\host@SSL\...`, `\\host@port\...`), `//...`, URL-Pfade (`file:`, `http:`) und Laufwerke vom
    Typ Netzwerk. Das gilt fuer Pfade aus Funddaten (Autostart-Befehle, Konfigurationen) ebenso wie fuer Wurzeln.
    Solche Wurzeln werden uebersprungen; das `log` (`stufe` `warnung`) dazu kommt direkt nach `start` und vor dem ersten
    `modul`-, `fortschritt`- oder `fund`-Ereignis, ohne Doppelte; daran erkennt die GUI diese Hinweise.
    Pfad-Parameter regelt Abschnitt 1. Pfade aus Funddaten erscheinen nur als Text,
    mit dem Hinweis "Netzwerkpfad, nicht geprueft". Die Pruefung kommt vor jeder Normalisierung, weil GetFullPath
    sonst 8.3-Namen auf dem Ziel aufloest. Grund: Jeder Zugriff kann eine NTLM-Anmeldung an einen fremden Host
    ausloesen und den Scan haengen lassen. Dasselbe gilt fuer die GUI und den Assistenten.
    - **Formen:** Netzwerkpfad ist jeder Pfad, der mit zwei Trennern beginnt (`\\`, `//`, `\/`, `/\`), ausser den
      lokalen Formen `\\?\X:\`, `\\.\X:\` und `\\?\Volume{...}\` auf einem Laufwerk, das kein Netzlaufwerk ist. Dazu
      kommen `\??\UNC\...`, `\\?\GLOBALROOT\Device\Mup\...`, `\Device\Mup\...`, jeder Pfad, der mit einem URL-Schema
      beginnt (zwei oder mehr Zeichen vor dem Doppelpunkt, z.B. `file:`, `http:`), und Laufwerke vom Typ Netzwerk.
      `\\localhost\...` und `\\127.0.0.1\...` zaehlen ebenfalls dazu. Alle Vergleiche ordinal (Pflichtregel).
    - **Links ins Netz:** Vor dem ersten Zugriff prueft die Engine den Pfad von der Laufwerkswurzel abwaerts. Ist ein
      Bestandteil ein Link (Symlink, Junction, Bereitstellungspunkt), liest sie nur Attribute und Link-Daten und folgt
      dem Link nie. Zeigt er ins Netz, gilt der ganze Pfad als Netzwerkpfad. Zeigt er auf ein lokales Ziel, wird dieses
      genauso geprueft, hoechstens 8 Ebenen tief; tiefer gilt als nicht pruefbar und wird uebersprungen. Ergebnisse je
      Ordner werden zwischengespeichert (Schluessel ordinal, ohne Gross-/Kleinschreibung). Wurzeln werden einmal so
      geprueft; in der Aufzaehlung genuegt dann die naechste Regel, ohne Extra-Pruefung je Datei.
    - **Aufzaehlung:** Die Engine steigt nie in Link-Ordner ab und oeffnet keine Link-Dateien. Ein Link mit Ziel im Netz
      in einer gescannten Wurzel wird ein Fund: `kategorie` `Netzwerk-Link`, `schwere` `Mittel`, `wert` = Ziel als
      Text, `aktion.typ` `Keine`, Empfehlung ohne Befehl. Dedupe wie bei Dateien ueber den Vollpfad des Links.
    - **Nur-online-Dateien:** Dateien mit Attribut Offline (0x1000), RecallOnOpen (0x40000) oder RecallOnDataAccess
      (0x400000), z.B. OneDrive-Platzhalter, werden nie geoeffnet, weil schon das Lesen einen Download ausloest. Je
      Modul am Ende ein `log` mit `stufe` `info`: "N Dateien liegen nur online und wurden nicht geprueft."
    - **Tests:** Keine echten Links auf Netzwerkziele und keine Zugriffe auf Netzwerkpfade, auch nicht auf
      `example.invalid` oder 203.0.113.x: Bei einem Fehler im Code wuerde der Test wirklich ins Netz greifen. Die
      Formpruefung wird als reine Textfunktion getestet, Link-Daten und Laufwerkstyp ueber Stubs.
    - **Autostarts aus dem Netz:** Ein Autostart, Dienst oder geplanter Task, dessen Programm oder Skript auf einem
      Netzwerkpfad liegt, ist selbst ein Fund mit mindestens `Hoch` ("Startet aus dem Netz, nicht geprueft"), nie
      "verwaist". Dasselbe gilt fuer `.url`-, `.lnk`- und andere Dateien im Autostart-Ordner mit Ziel im Netz.
18. **Befehle in Empfehlungen:** Kopierbare Befehle in `empfehlung` enthalten Funddaten nur ueber den
    Common-Helfer fuer PowerShell-Literale. Der Helfer verdoppelt alle Einfach-Anfuehrungszeichen, auch U+2018 bis
    U+201B, die PowerShell ebenfalls als Anfuehrungszeichen liest. Bei Steuerzeichen (U+0000 bis U+001F, U+007F bis
    U+009F), Zeilentrennern (U+2028, U+2029) oder Bidi-Steuerzeichen (U+061C, U+200E, U+200F, U+202A bis U+202E,
    U+2066 bis U+2069) entsteht kein Befehl, sondern nur ein Text: Steuerzeichen wirken beim Einfuegen in die Konsole
    als Tasten, Bidi-Zeichen verfaelschen den angezeigten Befehl. Pfade immer mit `-LiteralPath`.
19. **Fehlalarme:** Eine Ausnahme braucht einen positiven Beleg, dass der Fund harmlos ist. Ordner- oder
    Dateinamen allein (`vendor`, `node_modules`, `third_party`, `packages`, `bin`, `obj`, `CMakeFiles`) sind nie ein
    Beleg, weil sich Lieferketten-Schadcode genau dort versteckt. Jede Ausnahme bekommt zwei Testfaelle: Der
    harmlose Fall bleibt still, eine boesartige Variante am selben Ort wird weiter gemeldet. Kann ein Modul
    Zeichenketten oder Kommentare einer Sprache nicht sicher erkennen, gilt die strengere Regel.
    - **Bidi-Steuerzeichen** (U+202A bis U+202E, U+2066 bis U+2069) in Code-Dateien bleiben immer ein Fund, egal in
      welchem Ordner; nicht in derselben Zeichenkette bzw. demselben Kommentar geschlossen mindestens `Hoch`
      (Trojan Source). In Uebersetzungs- und Datendateien (`.resx`, `.po`, `.xlf`, `.json`) kein Fund, wenn sie
      geschlossen sind.
    - **Nullbreite-Zeichen** (U+200B, U+200C, U+200D, U+2060, U+FEFF) in Bezeichnern oder ausserhalb von
      Zeichenketten und Kommentaren bleiben ein Fund. Kein Fund: U+FEFF als erstes Zeichen der Datei; U+200C und
      U+200D in Zeichenketten, Kommentaren oder Textdateien (Emoji-Folgen, Persisch, indische Schriften). U+200B und
      U+2060 in Zeichenketten: hoechstens `Niedrig`.
    - **CMake-Ausgaben** (`*.bin` unter `CMakeFiles\`, z.B. `CMakeDetermineCompilerABI_*.bin`, `CompilerId*`): Die
      Stufe richtet sich nach der `CMakeCache.txt` desselben Build-Ordners (Pfade mit vereinheitlichten Trennern,
      ordinal, ohne Gross-/Kleinschreibung verglichen).
      - `CMAKE_CACHEFILE_DIR` nennt genau diesen Ordner, der Build lief also hier: kein Fund.
      - Die Datei traegt die CMake-ABI-Marker (`INFO:sizeof_dptr`) und ihr PDB-Pfad liegt unter `CMAKE_CACHEFILE_DIR`:
        `Info`, wenn `CMAKE_CACHEFILE_DIR` in einem auf diesem PC registrierten Benutzerprofil liegt (ProfileList, ohne
        Public und Default), sonst `Niedrig` ("CMake-Testprogramm aus einem anderen Build-Ordner; CMake fuehrt es nicht
        aus").
      - Sonst bleibt es ein Fund mit seiner Schwere.
      - Die Stufe senkt nur die Grundschwere (unsigniert bzw. selbst signiert). Andere Merkmale behalten ihre Schwere:
        doppelte Endung, ungueltige oder veraenderte Signatur, versteckte Datei. Verwendet ein Build-Befehl oder Skript
        im Projekt die Datei, gilt die Stufe gar nicht, weil "CMake fuehrt es nicht aus" dann nicht mehr stimmt.
      `Projekte` und `Bibliotheken` nutzen dafuer dieselbe Funktion (`Get-ProjektCMakeEinstufung -Pfad <Datei>`,
      Rueckgabe `$null` ausserhalb von `CMakeFiles\`, sonst ein Objekt mit `Stufe` = `Still` | `Info` | `Niedrig` |
      `Fund` und `Grund`).
    - **Testsignierte Treiber:** hoechstens `Info`, nie ausblenden, und nur wenn alles zutrifft: Der Signierer ist ein
      WDK-Testzertifikat (`WDKTestCert ...`), im selben Projekt liegt ein Treiberprojekt (vcxproj mit
      WDK-Treibereinstellungen), und die `.sys` liegt in dessen Build-Ausgabe. Sonst bleibt die Schwere.
20. **Massenordner:** `node_modules`, `packages`, `bin`, `obj`, `build`, `out`,
    `target`, `Debug`, `Release` und aehnliche werden nicht nach Namen ausgelassen, sondern gezielt geprueft: das,
    was beim Bauen, Installieren oder Oeffnen von selbst laeuft, und Binaerdateien.
    - `node_modules`: je Paket die `package.json` (Skripte `preinstall`, `install`, `postinstall`, `prepare`), die
      Dateien, die diese Skripte direkt aufrufen, und `binding.gyp`.
    - `packages` (NuGet): `build\` und `buildTransitive\` (`.props`, `.targets`) sowie `tools\` (`init.ps1`,
      `install.ps1`, `uninstall.ps1`).
    - Build-Ausgaben (`bin`, `obj`, `build`, `out`, `target`, `Debug`, `Release`): Skripte (`.ps1`, `.bat`, `.cmd`,
      `.vbs`, `.js`). Zwischendateien wie `.obj`, `.pdb`, `.ilk`, `.tlog`, `.idb`, `.ipch`, `.cache` entfallen.
    - Binaerdateien (`.exe`, `.dll`, `.sys`, `.node`, `.bin` ...) in all diesen Ordnern nur ueber den Kopf: im `Scan`
      durch `Projekte`, im `KomplettScan` durch `Bibliotheken`.
    - Je Modul ein `log` mit `stufe` `info`: "N Ordner gezielt geprueft (node_modules, packages, Build-Ausgaben)."
    - `-Schnell` (nur `Scan`): Alles, was von selbst laeuft, wird auch im Schnellscan geprueft: Paket-Skripte samt
      verschachtelter `node_modules` und `@scope`-Pakete, die Dateien, die diese Skripte direkt aufrufen (egal in
      welchem Unterordner des Pakets), `binding.gyp`, NuGet `build\`, `buildTransitive\` und `tools\`, und Skripte, die
      ein Build-Ereignis oder eine Projektdatei verwendet. Es entfaellt nur die vollstaendige Aufzaehlung aller uebrigen
      Dateien (Kopfpruefung der Binaerdateien, sonstige Skripte in Build-Ausgaben). Das `info`-Log sagt das dann:
      "N Ordner nur gezielt geprueft (Schnellscan, Binaerdateien nicht geprueft)."
    - Vom Nutzer gewaehlte Ausschluesse (`-Ausschluesse`, volle Pfade) bleiben ganz ausgelassen.
21. **Sichtbare Texte** (`titel`, `beschreibung`, `empfehlung`, `log`-Texte, Fehlermeldungen): einfache Sprache fuer Laien.
    Die Engine schreibt ae, oe, ue und ss statt Umlauten, die GUI zeigt die Texte unveraendert an. Neue Texte stehen in
    der Du-Form wie die GUI; aeltere Texte verwenden teils noch "Sie". Tests und GUI vergleichen einzelne Texte: Wer
    einen Text aendert, sucht vorher nach ihm. Indikatoren, Ids, Feldnamen und Protokollschluessel sind immer ASCII.

## 7. Pflichtregeln fuer Code (Engine, GUI, Assistent)

1. **Vergleiche ordinal.** Kulturabhaengige Vergleiche ignorieren unsichtbare Zeichen (U+00AD, U+200B, U+202E, U+2066
   ...): `"a"+[char]0x202E+"b" -ceq "ab"` ist `$true`. So lassen sich Whitelists, Praefixe und Schluessel umgehen.
   - PowerShell, kulturabhaengig: `-eq`, `-ne`, `-ceq`, `-ieq`, `-contains`, `-notcontains`, `-in`, `-notin`,
     `switch`, `@{}`-Schluessel, `Group-Object`, `Sort-Object -Unique`, `Select-Object -Unique` sowie `StartsWith`,
     `EndsWith`, `IndexOf` und `Compare` ohne `StringComparison`. `-contains` und `-in` vergleichen auch bei einem
     HashSet oder Dictionary mit `OrdinalIgnoreCase` kulturabhaengig; ordinal sind nur `.Contains()` und
     `.ContainsKey()` der Sammlung selbst.
   - Stattdessen: `[string]::Equals(a, b, [StringComparison]::OrdinalIgnoreCase)`, `StartsWith`/`EndsWith`/`IndexOf`
     mit `[StringComparison]::OrdinalIgnoreCase`, Sammlungen mit `[StringComparer]::OrdinalIgnoreCase` und deren
     `.Contains()`/`.ContainsKey()`, Muster mit `-cmatch`. Regex ist nicht betroffen.
   - C#: dieselben Methoden immer mit `StringComparison.Ordinal*`, Sammlungen mit `StringComparer.Ordinal*`. Nur reine
     Anzeige-Sortierung darf kulturabhaengig sein.
2. **Kein stilles Scheitern.** Kann eine sicherheitsrelevante Datei, ein Registry-Wert oder ein Protokoll nicht
   gelesen oder geparst werden, wird das ein Fund (`Mittel`, "nicht auswertbar") oder mindestens ein `log` mit
   `stufe` `warnung`, nie ein stilles Ueberspringen. `ConvertFrom-Json` in PowerShell 5.1 scheitert an Schluesseln,
   die sich nur in Gross-/Kleinschreibung unterscheiden. Fuer fremde JSON-Dateien einen Parser nehmen, der
   sie getrennt haelt, z.B. `System.Web.Script.Serialization.JavaScriptSerializer` mit `MaxJsonLength` =
   `[int]::MaxValue`.
   - Nicht abbrechende Fehler (Fehlerstrom, z.B. `Get-Item` ohne `-ErrorAction`, `Write-Error`) zaehlen genauso.
     `Invoke-WaechterPruefung` und der Orchestrator sammeln sie ein und melden sie; eine Pruefung mit solchen Fehlern
     gilt nicht als erfolgreich.
   - Ein `catch` um eine ganze Pruefung, eine Quelle oder ein Element ist nie leer. Er ruft `Write-WaechterElementFehler`
     (Common): Der erste Fehler je Pruefung wird ein `log` mit `stufe` `warnung` samt Meldung und Stelle, weitere werden
     gezaehlt, die Summe meldet der Orchestrator nach dem Modul. Leere `catch`-Bloecke nur fuer harmlose Ersatzwerte
     (Anzeigetext, Zwischenspeicher).
   - Jede Quelle eines Moduls (z.B. hosts, Proxy, Firewall, Browser-Richtlinien) laeuft in einem eigenen `try`. Ein
     Fehler kostet nur diese Quelle (`Write-WaechterElementFehler`), nie die folgenden. Sonst kann ein praeparierter
     Wert alle spaeteren Pruefungen eines Moduls ausschalten.
   - Kein Modul und kein Helfer setzt `$ErrorActionPreference` auf `'Stop'`, auch nicht lokal. `Invoke-WaechterPruefung`
     leitet den Fehlerstrom mit `2>&1` um; dann bricht schon die erste stderr-Zeile eines externen Programms die
     Pruefung ab. Abbrechende Fehler gezielt mit `-ErrorAction Stop` am einzelnen Aufruf im `try`. Erwartete Zustaende
     (z.B. `Get-WinEvent` ohne Treffer, fehlender Registry-Wert) werden gezielt abgefangen, nicht pauschal mit
     `-ErrorAction SilentlyContinue`, weil das auch echte Fehler verschluckt.
3. **Listen in PowerShell** nur ueber `[System.Collections.Generic.List[object]]::new()`. Funktionen mit
   `return ,$liste` nie in `@()` einwickeln.
4. **Flags, die .NET Framework nicht kennt** (z.B. `FileAttributes` 0x40000 und 0x400000), als Zahl pruefen
   (`[int]$a -band 0x441000`), nie eine Zahl in den Enum umwandeln: PowerShell 5.1 bricht dabei ab.
5. **Netzwerkpfade** nach 6.17, **Befehle in Empfehlungen** nach 6.18, **Fehlalarme** nach 6.19.
6. **Tests** schreiben nie in echte Autostart-Orte, Zertifikatsspeicher, Dienste oder Systemeinstellungen. Erlaubt
   sind eigene Testschluessel unter `HKCU:\Software\` (z.B. `WaechterTest`), die der Test danach entfernt,
   Testordner und Stubs. Testdaten sind harmlos: `Write-Output test`, `example.invalid` und 203.0.113.x nur als Text,
   Fake-MZ/PE-Koepfe.
7. **Gepruefter Pfad = benutzter Pfad.** Was die Engine prueft, muss genau das sein, was Windows oeffnet oder startet.
   - Pfade und Befehle nur um `"` und ASCII-Leerraum kuerzen (`$script:WaechterAsciiLeerraum`). Nie um `'` oder
     U+2018 bis U+201B, und nie mit `Trim()` ohne Argument, das auch U+00A0, U+2000 bis U+200A und U+3000 entfernt. All
     diese Zeichen sind in Windows-Namen erlaubt; wer sie abschneidet, bewertet z.B. einen signierten Koeder `upd.exe`
     statt des gestarteten `upd.exe'`. Ausnahme: reine Ja/Nein-Pruefungen, die dadurch nur strenger werden
     (z.B. `Test-WaechterNetzwerkPfad`).
   - .NET `GetFullPath` (und damit `File.Open` usw.) entfernt am Pfadende auch U+0085 und U+00A0, Windows selbst nicht.
     Solche Pfade gelten als nicht pruefbar, die Datei-Helfer lesen sie nicht. Ein Autostart, dessen Ziel die Engine
     nicht pruefen kann (Netz, solche Zeichen am Ende), ist selbst ein Fund mit mindestens `Hoch`.
   - **Umgebungsvariablen:** Ein Wert kann woertlich `%NAME%` enthalten; jede weitere Ersetzung
     trifft dann einen anderen Pfad. Deshalb:
     - Ersetzt wird genau einmal, an der Quelle, und nur dort, wo Windows selbst ersetzt: Registry-Werte vom Typ
       REG_EXPAND_SZ, Aktionen geplanter Tasks, `ImagePath` von Diensten. Ist unklar, ob Windows an einer Stelle
       ersetzt (z.B. REG_SZ in Run-Schluesseln), bewertet die Engine beide Lesarten und nimmt die schwerere.
     - Nur `Expand-WaechterUmgebung` (Common) ersetzt, mit einer eigenen Tabelle nach den Regeln von Windows.
       `ExpandEnvironmentVariables` steht nirgends in `lib`, `modules` und `Waechter.ps1`, ein AST-Test prueft das. Kein
       anderer Helfer ersetzt (Pfad aus Befehl, Normalisierung, Signatur, System- und Benutzerpfad-Pruefung). Einzige
       Ausnahme ist `Test-WaechterNetzwerkPfad`, weil es dadurch nur strenger wird.
     - Dateinamen aus dem Dateisystem (Autostart-Ordner, Profile, Aufzaehlung) werden nie ersetzt.
     - Ein nach der Ersetzung verbleibendes `%NAME%` ist woertlicher Text. Laesst es sich noch einmal aufloesen
       (verschachtelte Variable), bekommt der Fund den Indikator `verschachtelte-variable` und mindestens `Mittel`.
       Das gilt fuer das gestartete Ziel und fuer Argumente, die die Engine als gestarteten oder geladenen Pfad
       auswertet (z.B. die DLL von rundll32, das Skript eines Interpreters). Steht sie nur in einem sonstigen Argument,
       gilt `Niedrig` mit demselben Indikator.
   - Mehrdeutige Namen: Endet ein Bestandteil auf Punkt, Leerzeichen, U+0085 oder U+00A0, ist der Pfad nicht
     pruefbar. Das gilt an jeder Stelle im Pfad, auch mitten im Weg. Dort kuerzt Windows beim Zugriff ueber
     den vollen Pfad nur teilweise. Spricht aber ein Programm den Ordner selbst an (Exists, CreateDirectory legt
     Elternordner einzeln an), wird gekuerzt und der Nachbar getroffen. Geprueft wird der Rohtext vor jeder
     Normalisierung. Autostart-Ziele und aufgezaehlte Dateien oder Ordner mit mehrdeutigem Namen sind ein Fund
     mit mindestens `Hoch`, Indikator `mehrdeutiger-name`, und werden nie still uebersprungen. Pfad-Parameter mit
     mehrdeutigem Namen sind nicht verwendbar (wie ein uebriges `%`, Abschnitt 1). Ein schreibendes Ziel mit
     mehrdeutigem Namen wird abgelehnt.
   - Bekannte Ordner (Windows, System32, Programme, ProgramData, AppData, Autostart-Ordner) kommen aus
     `[Environment]::GetFolderPath` bzw. `[Environment]::SystemDirectory`, nie aus `$env:SystemRoot`, `$env:windir`,
     `$env:ProgramFiles`, `$env:APPDATA` o.ae. Diese lassen sich ueber `HKCU\Environment` fuer jeden Prozess des
     Benutzers umbiegen, auch fuer erhoehte. Ausnahme Temp: Programme finden ihn selbst ueber `TEMP`. Geprueft werden
     `<LocalAppData>\Temp` und `$env:TEMP`, beide, wenn sie verschieden sind (Vergleich nach `GetFullPath`, ordinal ohne
     Gross-/Kleinschreibung). Zeigt `TEMP` auf einen Netzwerkpfad, wird er nicht angefasst (6.17).
8. **Keine Schadcode-Muster im Klartext.** Weder Engine noch Tests noch Beispieldaten enthalten eine
   vollstaendige Schadcode-Zeile (z.B. versteckter, kodierter PowerShell-Aufruf oder Download-und-Ausfuehren). Sonst
   stuft Defender oder AMSI unsere eigenen Dateien als Schadcode ein, loescht sie oder blockiert die Engine beim Start.
   - Erkennungsmuster (Regex, Schluesselwort-Listen) werden beim Laden aus Bruchstuecken zusammengesetzt, die einzeln
     harmlos sind. Die Erkennung bleibt dabei unveraendert.
   - Testdaten entstehen zur Laufzeit im Testordner und werden danach geloescht. Was liegen bleiben muss, wird wie die
     Quarantaene XOR-verschleiert gespeichert.
   - In Fundtexten, Empfehlungen und Berichten erscheinen solche Werte nur gekuerzt oder ueber
     `ConvertTo-WaechterAnzeigeText`. Die vollstaendigen Werte stehen nur in den Funddaten (`daten`).
9. **Keine Provider-Cmdlets auf Dateipfaden.** `Join-Path`, `Split-Path`, `Resolve-Path` und
   `Convert-Path` loesen PowerShell-Laufwerke auf.
   - Bei `\\?\`- und `\\.\`-Pfaden werfen sie "drive is null" oder liefern still `$null` bzw. einen leeren Text
     (`Split-Path -Leaf`).
   - Bei Laufwerken, die es im Prozess nicht gibt, kommt nur ein nicht abbrechender Fehler und `$null`. Beispiele:
     verbundene Laufwerke im Admin-Lauf, `Q:\` aus einem Registry-Wert.
   - Stattdessen gelten `[System.IO.Path]::Combine`, `GetDirectoryName`, `GetFileName` und `GetExtension`.
     `Test-Path`, `Get-Item`, `Get-ChildItem` und die uebrigen Item-Cmdlets nur mit `-LiteralPath`.
   - Das gilt auch fuer eigene feste Pfade: `$PSScriptRoot` beginnt mit `\\?\`, wenn die App sehr tief liegt
     (Pfad ueber 260 Zeichen).
   - Die GUI uebergibt Pfade ohne `\\?\`-Praefix, solange sie kuerzer als 260 Zeichen sind.
   - Ein AST-Test prueft die Regel.
