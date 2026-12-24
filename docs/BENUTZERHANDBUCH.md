# ONIDEV Shield – Benutzerhandbuch

Dieses Handbuch erklärt die Bedienung ohne Fachwissen. Die Bezeichnungen in „Anführungszeichen“ sind genau so in der
App zu sehen.

**Inhalt:**
[1. Was ONIDEV Shield macht](#1-was-onidev-shield-macht) ·
[2. Erste Schritte](#2-erste-schritte) ·
[3. Die Oberfläche](#3-die-oberfläche) ·
[4. Schweregrade](#4-schweregrade-und-was-zu-tun-ist) ·
[5. Quarantäne und Wiederherstellung](#5-quarantäne-und-wiederherstellung) ·
[6. Projekt-Scan](#6-projekt-scan-versteckte-befehle-in-heruntergeladenen-projekten) ·
[7. Admin-Modus](#7-admin-modus) ·
[8. Defender-Einstellungen](#8-defender-einstellungen-prüfen) ·
[9. Nach einer Infektion](#9-nach-einer-infektion) ·
[10. Häufige Fragen](#10-häufige-fragen) ·
[11. Speicherorte](#11-speicherorte-der-daten) ·
[12. Claude fragen](#12-claude-fragen)

---

## 1. Was ONIDEV Shield macht

ONIDEV Shield sucht auf deinem Windows-PC nach Spuren, die Schadsoftware gern hinterlässt und die normale
Virenscanner oft übersehen:

- **Persistenz** – Einträge, mit denen sich ein Programm bei jedem Start von Windows oder bei jeder Anmeldung selbst
  wieder startet (Autostarts, geplante Aufgaben, Dienste und versteckte Stellen in der Registry).
- **System** – ob Windows Defender richtig eingestellt ist, ob Ausnahmen eingetragen wurden, ob Programme als Bild
  getarnt sind, ob Proxy oder hosts-Datei verbogen wurden.
- **Projekte** – ob heruntergeladene Projekte (z. B. von GitHub, „Cheats“, Tools) Befehle enthalten, die beim
  Öffnen oder Bauen heimlich mitlaufen.

Wichtig: ONIDEV Shield **ersetzt keinen Virenscanner**. Lass Windows Defender (oder deinen Virenscanner) immer
eingeschaltet. ONIDEV Shield ist eine zusätzliche Prüfung.

## 2. Erste Schritte

1. **Installieren.** Den Ordner `ONIDEV-SHIELD` nach `C:\Program Files\ONIDEV\Shield\` kopieren (dafür fragt
   Windows nach Administratorrechten). Dieser Ort ist wichtig: Normale Programme können dort nichts verändern.
   Fehlt die **.NET Desktop Runtime 10 (x64)**, meldet Windows das beim ersten Start mit einem Link zu Microsoft.
2. **Starten.** `OnidevShield.exe` doppelklicken. Die App startet ohne Administratorrechte – das reicht für den
   ersten Überblick.
3. **Übersicht ansehen.** Oben steht der Schutzstatus. Steht dort „Die Engine fehlt“, ist die Installation
   unvollständig oder verändert worden – siehe [Häufige Fragen](#10-häufige-fragen).
4. **Ersten Scan starten.** Auf der Übersicht „Neuen Scan starten“ klicken (oder auf der Seite „Scan“ „Scan starten“).
   Ein Vollscan dauert meist einige Minuten. Du kannst währenddessen weiterarbeiten; „Abbrechen“ bricht ab, ohne etwas
   zu verändern.
5. **Funde lesen.** Nach dem Scan stehen die Funde auf der Seite „Scan“, die gefährlichsten oben. Ein Klick auf einen
   Fund zeigt die Erklärung, den Ort und die Empfehlung.
6. **Handeln – oder nicht.** Bei „Kritisch“ und „Hoch“ lies [Abschnitt 4](#4-schweregrade-und-was-zu-tun-ist). Nichts
   wird ohne deine Bestätigung verändert, und vorher wird immer gesichert.

Tipp: Mach nach dem ersten Scan einen zweiten **als Administrator** (siehe [Admin-Modus](#7-admin-modus)). Erst dann
sind auch die systemweiten Orte geprüft.

## 3. Die Oberfläche

Links ist die Navigation mit sechs Seiten: „Übersicht“, „Scan“, „Complete Scan“, „Quarantäne“, „Claude fragen“ und
„Einstellungen“. Mit `Strg+1` bis `Strg+6` springst du direkt dorthin, `Esc` schließt Dialoge. In Dialogen steht der
Fokus immer auf „Abbrechen“ – ein versehentliches Enter ändert also nichts. In der Navigation steht außerdem
„Als Administrator neu starten“ (siehe [Admin-Modus](#7-admin-modus)).

### Übersicht

Der Überblick auf einen Blick.

- **Schutzstatus** – ob alles in Ordnung ist oder es Handlungsbedarf gibt, mit „Neuen Scan starten“ und
  „Aktualisieren“. Fehlt die Engine oder wurde sie verändert, steht dort „Die Engine fehlt“.
- **Unvollständiger Scan** – Ist eine Prüfung der Engine fehlgeschlagen (etwa weil eine Moduldatei fehlt oder nicht
  geladen werden kann), steht im Statusband „Letzter Scan unvollständig“ bzw. „Complete Scan unvollständig“, nie
  „Alles in Ordnung“ – auch dann nicht, wenn der Scan nichts gefunden hat. Die Meldung nennt die fehlenden Prüfungen.
  Starte den Scan erneut; bleibt der Fehler, installier die App neu. Ein fehlgeschlagener oder abgebrochener letzter
  Scan wird genauso gemeldet („… fehlgeschlagen“, „… abgebrochen“). Lässt sich keine einzige Prüfung laden, bricht
  die Engine den Scan ab: Dann steht dort „Letzter Scan fehlgeschlagen“ mit den fehlenden Prüfungen, den Grund zeigt
  die Seite „Scan“.
- **Karte „Windows Defender“** – zeigt Echtzeitschutz, Verhaltensüberwachung, Manipulationsschutz, Cloudschutz,
  Schutz vor unerwünschten Apps, Probenübermittlung und Signaturen. „Windows-Sicherheit öffnen“ führt direkt in die
  Defender-Einstellungen (siehe [Abschnitt 8](#8-defender-einstellungen-prüfen)).
- **„Letzter Scan“** – die Funde je Schweregrad; „Bericht öffnen“ zeigt den Bericht im Browser.
- **„Funde mit Entscheidungsbedarf“** – die wichtigsten offenen Funde; „Quarantäne öffnen“ springt zur Quarantäne.

### Scan

Hier läuft der Scan von Persistenz, System und – wenn gewünscht – deinen Projektordnern.

- **„Scanart“** – „Vollscan“ prüft alles, „Schnellscan“ nur die wichtigsten Orte (schneller, weniger gründlich).
  „Projektordner einbeziehen“ nimmt die Projektordner aus „Einstellungen“ → „Scan“ mit in den Scan. Wie weit der Scan
  in Protokollen und bei neuen Dateien zurückschaut, legt dort der „Zeitraum“ fest.
- **„Scan starten“**, **„Abbrechen“** und **„Bericht öffnen“** (öffnet den HTML-Bericht im Browser).
- **„Ergebnis je Bereich“** zeigt, welcher Teil gelaufen ist und was er gefunden hat.
- Schlägt ein Teil fehl, heißt der Scan danach „Unvollständig“: Ein Hinweis über der Fundliste nennt die fehlenden
  Prüfungen samt Grund. Eine leere Fundliste bedeutet dann nur, dass die Prüfungen, die gelaufen sind, nichts gefunden
  haben – starte den Scan erneut.
- Lässt sich keine einzige Prüfung laden, heißt der Scan „Fehlgeschlagen“: Der Hinweis nennt die fehlenden Prüfungen
  und den Grund. Die leere Fundliste („Keine Funde bis zum Fehler …“) heißt dann nicht, dass dein PC sauber ist.
- **„Protokoll anzeigen“** klappt das Protokoll des Scans auf; „Protokoll kopieren“ kopiert es in die Zwischenablage.
- **Funde** – Oben filterst du nach Schweregrad („Alle“, „Kritisch“, „Hoch“, „Mittel“, „Niedrig“, „Info“) oder suchst
  mit „Suchen“; „Filter zurücksetzen“ zeigt wieder alles. Ein Klick auf einen Fund öffnet die Details:
  - Beschreibung und „Empfehlung“ in einfachen Worten,
  - der „Ort“ (Registry-Schlüssel, Datei oder Aufgabe) mit „Kopieren“ und „Im Explorer zeigen“,
  - „Wert, versteckte Zeichen sichtbar gemacht“ – der verdächtige Inhalt, gefahrlos als Text angezeigt (er wird nie
    ausgeführt); unsichtbare Zeichen erscheinen als Code, z. B. `<U+200B>`,
  - „Merkmale“ – was den Verdacht begründet,
  - die Aktionen „In Quarantäne verschieben“ bzw. „Befehl entfernen“ (siehe [Abschnitt 5](#5-quarantäne-und-wiederherstellung))
    und „Claude fragen“ (siehe [Abschnitt 12](#12-claude-fragen)). Steht dort „Für diesen Fund gibt es keine
    automatische Aktion. Die Empfehlung beschreibt, was du selbst tun kannst.“, folge der Empfehlung von Hand.

Aktionen gehen erst, wenn der Scan vollständig abgeschlossen ist. Die Engine braucht dafür den Bericht.

Gespeicherte Berichte öffnest du über „Bericht öffnen“ (Übersicht, Scan, Complete Scan und in den Fund-Details). Beim
Start lädt die App die neuesten zwölf Berichte.

### Complete Scan

Prüft Entwicklungsordner gründlich: Projekte, Bibliotheken, NuGet-Pakete und Erweiterungen von Visual Studio und
VS Code. Details in [Abschnitt 6](#6-projekt-scan-versteckte-befehle-in-heruntergeladenen-projekten).

- Die Ordnerliste bearbeitest du mit „Ordner hinzufügen“ und „Entfernen“; „Standardordner wiederherstellen“ setzt sie
  zurück.
- „Zusätzlich mit Windows Defender prüfen (dauert länger)“ lässt die Dateien zusätzlich von Defender prüfen.
- **„Complete Scan starten“** startet die Prüfung; die Funde haben dieselben Details und Aktionen wie auf der Seite
  „Scan“.

### Quarantäne

- Die Liste zeigt alles, was verschoben oder bereinigt wurde, mit Zeitpunkt und Ort.
- **„Wiederherstellen“** holt einen Eintrag zurück, „Ort kopieren“ kopiert seinen Ort, „Aktualisieren“ lädt die Liste
  neu. Einträge, die sich nicht wiederherstellen lassen, sind als solche gekennzeichnet (siehe
  [Abschnitt 5](#5-quarantäne-und-wiederherstellung)).

### Claude fragen

Fragen zu Funden an Claude von Anthropic – freiwillig und nur mit deinem eigenen Schlüssel. Siehe
[Abschnitt 12](#12-claude-fragen).

### Einstellungen

- **„Darstellung“** – „Hell“, „Dunkel“ oder „Wie Windows“ (folgt dem App-Modus aus den Windows-Einstellungen).
- **„Scan“** – „Zeitraum“ („Letzte 7 Tage“, „Letzte 14 Tage“, „Letzte 30 Tage“, „Letzte 90 Tage“, „Letztes Jahr“) und
  die „Projektordner“ für „Projektordner einbeziehen“ (mit „Ordner hinzufügen“ und „Entfernen“).
- **„Engine und Daten“** – Zustand und Pfad der Engine sowie die Ordner für Daten und Protokolle. Die App prüft vor
  jedem Start der Engine die Prüfsummen (SHA256) aller Engine-Dateien.
- **„Claude“** – „Schlüssel verwalten“ (siehe [Abschnitt 12](#12-claude-fragen)).
- **„Über“** – ONIDEV Shield mit Version, entwickelt von Oni, GitHub iamtherealcat, E-Mail iamtherealcat@web.de.

## 4. Schweregrade und was zu tun ist

| Schweregrad | Bedeutung | Was du tun solltest |
|---|---|---|
| **Kritisch** | Sehr wahrscheinlich aktive Schadsoftware, z. B. ein versteckter Autostart, der Code nachlädt, oder ein als Bild getarntes Programm, das gestartet wird. | Sofort handeln, siehe unten. |
| **Hoch** | Sehr wahrscheinlich bösartig, oder eine wichtige Schutzfunktion ist aus. | Zeitnah prüfen und meist entfernen, siehe unten. |
| **Mittel** | Verdächtig, aber oft auch harmlos (z. B. ein unbekanntes Programm im Autostart). | Ansehen: Kennst du das Programm? Wenn nicht, im Zweifel in die Quarantäne – es ist wiederherstellbar. |
| **Niedrig** | Hinweis, kein akutes Risiko (z. B. ein verwaister Autostart, Schutz vor unerwünschten Apps aus). | Bei Gelegenheit aufräumen oder Einstellung ändern. |
| **Info** | Nur zur Kenntnis, z. B. bekannte legitime Einträge oder Hinweise zum Scan. | Nichts. |

### Bei „Kritisch“

1. **Ruhe bewahren, nichts Neues installieren** und keine unbekannten Programme starten.
2. **Fund lesen:** Beschreibung, Ort und „Merkmale“ erklären, warum der Eintrag gefährlich ist.
3. **„In Quarantäne verschieben“** bzw. **„Befehl entfernen“**, die Vorschau prüfen, das Häkchen setzen und bestätigen.
   Ist eine Datei gesperrt, weil das Programm läuft: Windows neu starten und die Aktion wiederholen.
4. **Neu scannen.** Kommt der Eintrag wieder, gibt es einen zweiten Mechanismus, der ihn neu anlegt – dann den Scan
   **als Administrator** wiederholen und alle zusammenhängenden Funde behandeln.
5. **Konten absichern** – siehe [Abschnitt 9](#9-nach-einer-infektion). Ein kritischer Fund bedeutet: Passwörter,
   die auf diesem PC eingegeben oder gespeichert wurden, gelten als gestohlen.
6. Betrifft ein kritischer Fund systemweite Orte (Dienste, HKLM, WMI, Defender-Ausschlüsse) oder mehrere Stellen
   gleichzeitig, war die Schadsoftware vermutlich mit Adminrechten aktiv: dann ist eine **Neuinstallation** der
   sichere Weg (Abschnitt 9).

### Bei „Hoch“

1. Fund lesen. Ist der Eintrag als bekannt markiert oder erkennst du ein Programm, das du selbst installiert hast
   (Name, Hersteller, Ort passen), ist es oft harmlos.
2. Ist eine **Schutzfunktion aus** (z. B. Echtzeit- oder Manipulationsschutz): in Windows-Sicherheit wieder
   einschalten (Abschnitt 8) und herausfinden, warum sie aus war – Schadsoftware schaltet sie gern ab.
3. Kennst du den Eintrag nicht: in die Quarantäne. Stellt sich später heraus, dass etwas fehlt, holst du ihn mit
   „Wiederherstellen“ zurück.
4. Im Zweifel den Bericht („Bericht öffnen“) einer Person zeigen, der du vertraust – er enthält allerdings Pfade und
   deinen Benutzernamen. Oder „Claude fragen“ (Abschnitt 12).

## 5. Quarantäne und Wiederherstellung

**So läuft eine Aktion ab:**

1. Beim Fund auf „In Quarantäne verschieben“ bzw. „Befehl entfernen“ klicken.
2. Es öffnet sich **„Vorschau: genau das wird geändert“**: was gesichert wird, was danach anders ist, ob
   Adminrechte nötig sind und ob es wiederherstellbar ist. Lehnt die Engine die Aktion schon vorher ab, erscheint
   „Keine Vorschau“ mit dem Grund – dann wurde nichts verändert.
3. Erst wenn du **„Ich habe die Vorschau geprüft.“** anhakst, lässt sich bestätigen. „Abbrechen“ ändert nichts.
4. Ergebnis: „In Quarantäne verschoben“, „Befehl entfernt“, „Übersprungen“ (z. B. weil sich der Eintrag seit dem Scan
   verändert hat – dann neu scannen) oder „Aktion fehlgeschlagen“ (mit Grund).

**Was genau passiert:**

| Art des Funds | Aktion |
|---|---|
| Registry-Wert oder -Schlüssel | wird exakt gesichert, dann entfernt |
| Datei | wird verschleiert in die Quarantäne kopiert (kann dort nicht versehentlich gestartet werden), erst danach am Originalort entfernt |
| Geplante Aufgabe | wird gesichert und **deaktiviert**, nicht gelöscht |
| Dienst | Starttyp wird gemerkt, dann deaktiviert und gestoppt (nur als Administrator) |
| Versteckter Befehl in einer Projektdatei | die Datei wird gesichert, dann wird nur die betroffene Stelle entfernt |

**Sicher auch bei Absturz oder Stromausfall:** Die Engine schreibt zuerst die Sicherung und den Quarantäne-Eintrag
auf die Festplatte und prüft die Sicherung; erst danach ändert sie das Original. Bricht eine Aktion mittendrin ab, steht
der Eintrag trotzdem in der Quarantäne und lässt sich wiederherstellen. Die App führt nie zwei Änderungen gleichzeitig
aus und wartet beim Schließen, bis eine laufende Änderung fertig ist. Nicht wiederherstellbar ist ein Eintrag nur,
wenn seine Sicherung fehlt oder beschädigt ist (z. B. von Hand gelöscht) – die Seite „Quarantäne“ zeigt das an.

**Wiederherstellen:** Seite „Quarantäne“ → Eintrag wählen → „Wiederherstellen“ → bestätigen. Der Eintrag kommt an
seinen alten Ort zurück. Existiert dort inzwischen etwas Neues, wird es **nie überschrieben** – die App meldet das,
und du entscheidest selbst. Wiederherstellen ist für **Fehlalarme** gedacht: Hole nichts zurück, was als „Kritisch“
gemeldet war, nur weil ein Programm danach nicht mehr startet.

**Grenzen von Version 1.0:**

- **OneDrive und andere Cloud-Ordner:** Dateien, die ein Cloud-Dienst als Platzhalter oder nur online speichert, kann
  Version 1.0 nicht in die Quarantäne nehmen. Die Engine bricht dann sicher ab, ändert nichts und nennt den Grund
  (z. B. „Die Datei ist ein Link oder Platzhalter - aus Sicherheitsgruenden keine Aktion.“). Prüfe solche Dateien von
  Hand.
- **Registry-Werte mit NUL-Zeichen im Namen:** Die App zeigt das Zeichen als `<U+0000>`. Windows liest solche Namen auf
  vielen Wegen nur bis zu diesem Zeichen; eine geprüfte Entfernung dafür gibt es in Version 1.0 nicht. Solche Werte
  werden gemeldet – verschiebe sie nicht in die Quarantäne, sondern lass sie von jemandem prüfen, der sich mit der
  Registry auskennt.
- **Dateien sind während der Aktion nicht vollständig gesperrt:** Zwischen Sicherung und Entfernen könnte ein anderes
  Programm die Datei noch austauschen. Beende vorher Programme, denen du nicht traust, und scanne danach noch einmal.
- **Wiederhergestellte Dateien verlieren die Internet-Markierung:** Windows merkt sich bei Downloads, dass sie aus dem
  Internet stammen, und warnt vor dem Start. Nach dem Wiederherstellen fehlt diese Markierung. Hole nur Dateien zurück,
  denen du vertraust.

## 6. Projekt-Scan: versteckte Befehle in heruntergeladenen Projekten

Ein beliebter Trick: Ein Projekt auf GitHub sieht harmlos aus, enthält aber einen Befehl, der **beim Öffnen oder
Bauen automatisch** ausgeführt wird – oft mit hunderten Leerzeichen nach rechts aus dem sichtbaren Bereich
geschoben oder mit unsichtbaren Zeichen getarnt. Der Projekt-Scan findet solche Stellen:

| Wo | Was gefunden wird |
|---|---|
| **Visual-Studio-Projekte** (`.csproj`, `.vcxproj`, `.props`, `.targets`, `Directory.Build.props`) | Build-Ereignisse und Build-Aufgaben, die beim Bauen Befehle starten oder Code nachladen |
| **VS Code** (`.vscode\tasks.json`, `settings.json`) | Aufgaben mit `"runOn": "folderOpen"` – sie laufen schon beim Öffnen des Ordners; umgebogene Terminal- oder Programmpfade |
| **npm** (`package.json`) | `preinstall`/`postinstall`/`prepare`-Skripte, die bei `npm install` laufen |
| **Python** (`setup.py`, `__init__.py`, `*.py`) | verschleierter Code, der beim Import oder bei der Installation läuft |
| **Git** (`.git\hooks`, `.git\config`) | aktive Hooks und Konfigurationen, die Git oder VS Code automatisch ausführen |
| überall | Code hinter langen Leerzeichenfolgen, unsichtbare Unicode-Zeichen, als Bild getarnte Programme, verdächtige Skripte und Verknüpfungen |

**So gehst du vor:**

1. Seite „Complete Scan“ → „Ordner hinzufügen“ → den Ordner mit den heruntergeladenen Projekten wählen. (Alternativ:
   den Ordner unter „Einstellungen“ → „Scan“ → „Projektordner“ eintragen und auf der Seite „Scan“ „Projektordner
   einbeziehen“ anhaken.)
2. „Complete Scan starten“. Der Scan liest die Dateien nur – nichts wird gestartet.
3. Einen Fund öffnen. „Wert, versteckte Zeichen sichtbar gemacht“ zeigt die Zeile mit dem versteckten Teil.
4. **„Befehl entfernen“**: Die Vorschau zeigt die betroffenen Zeilen vorher und nachher. Nach Bestätigung wird die
   Datei gesichert und nur diese Stelle entfernt; der Rest des Projekts bleibt, wie er ist. Rückgängig über
   „Quarantäne“ → „Wiederherstellen“.

**Grundregeln für fremde Projekte:**

- Ein Projekt **erst scannen, dann öffnen** – Visual Studio, VS Code und `npm install` können Befehle schon beim Öffnen
  bzw. Installieren ausführen.
- In VS Code bei der Frage, ob du den Autoren der Dateien in diesem Ordner vertraust, für fremde Ordner **nicht
  vertrauen** wählen – der Ordner öffnet sich dann im **eingeschränkten Modus**, ohne Aufgaben und Erweiterungen
  auszuführen.
- Projekte, die nur aus einer fertigen `.exe` „ohne Quellcode“ bestehen, oder „Cheats“, die Defender-Ausnahmen
  verlangen, sind fast immer Schadsoftware.
- Ein gefundener versteckter Befehl in einem Projekt, das du **schon gebaut oder geöffnet** hast, heißt: Der Befehl
  ist vermutlich schon gelaufen. Dann zusätzlich einen Vollscan als Administrator machen.

## 7. Admin-Modus

Ohne Adminrechte prüft ONIDEV Shield alles, was dein Benutzerkonto lesen darf – das deckt die meisten Autostarts
und alle Projektordner ab. Manche Orte sind aber nur für Administratoren lesbar oder änderbar.

**Den Admin-Modus brauchst du,**

- für einen **vollständigen Scan**: geplante Aufgaben anderer Konten, Dienste, systemweite Registry (HKLM),
  Sicherheits-Ereignisprotokoll, Defender-Ausschlüsse;
- für **Aktionen an systemweiten Funden**: Dienste, Einträge unter HKLM, Aufgaben, die nicht deinem Konto gehören.
  Die Vorschau sagt dir, wenn Adminrechte nötig sind.

**So geht's:** „Als Administrator neu starten“ in der Navigation. Die App fragt zuerst nach („Mit Administratorrechten
neu starten?“), dann fragt Windows per Benutzerkontensteuerung; danach startet die App mit Adminrechten neu. Läuft gerade
ein Scan, fragt die App, ob sie ihn dafür abbrechen soll. Verschiebt die Engine gerade etwas in die Quarantäne oder
stellt etwas wieder her, wartet die App das Ende ab („Danach neu starten“) – eine Änderung wird nie mittendrin
abgebrochen. Dasselbe gilt beim Schließen der App.

**Gut zu wissen:**

- Im Admin-Modus speichert die App Berichte und Quarantäne in einem **geschützten Ordner** (siehe Abschnitt 11), den
  normale Programme nicht verändern können. Berichte und Quarantäne aus dem normalen Modus erscheinen dort nicht.
- Gespeicherte Berichte zeigt die App im Admin-Modus erst, wenn die Engine den geschützten Ordner geprüft hat. Das
  passiert beim Start von selbst (Statusabfrage der Übersicht) und dauert nur einen Moment.
- Hält ein Programm ohne Adminrechte den geschützten Ordner fest (z. B. als Arbeitsordner), nutzt die Engine einen
  **geschützten Ersatzordner** daneben (`%ProgramData%\ONIDEV-<16 Zeichen>\Shield`). Die App zeigt dann das Band
  „Datenordner blockiert“ mit beiden Ordnern und liest Berichte und Quarantäne aus dem Ersatzordner. Prüf, welches
  Programm den Ordner festhält. Aktionen an Funden gehen nur mit Berichten aus dem gerade gültigen Ordner; sonst sagt
  dir die App, dass du zuerst neu scannen sollst.
- Starte die App als Administrator nur aus `C:\Program Files\ONIDEV\Shield\`. Liegt sie in einem Ordner, in den
  jedes Programm schreiben kann (z. B. Downloads oder Desktop), bietet sie den Neustart mit Adminrechten gar nicht erst
  an und sagt dir, warum („Neustart mit Administratorrechten nicht möglich“). Wurde sie von dort trotzdem als Administrator
  gestartet, warnt sie mit dem Band „Unsicherer Installationsort“. Grund: Schadsoftware könnte dort die App-Dateien
  austauschen und so Adminrechte erschleichen.
- Im Admin-Modus öffnet die App Berichte, Ordner und Links nicht selbst, sondern über den normalen Windows-Explorer
  deiner Sitzung, also ohne Adminrechte. Klappt das nicht, öffnet sie nichts und sagt es dir.
- Arbeite danach wieder ohne Adminrechte weiter – den Admin-Modus nur für Scan und Aufräumen nutzen.

## 8. Defender-Einstellungen prüfen

Die Karte „Windows Defender“ auf der Übersicht zeigt den Zustand. Schadsoftware schaltet gern Teile davon ab. So
stellst du alles richtig ein („Windows-Sicherheit öffnen“ führt direkt zu Schritt 1):

1. **Windows-Sicherheit** öffnen → **Viren- & Bedrohungsschutz** → unter „Einstellungen für Viren- &
   Bedrohungsschutz“ auf **Einstellungen verwalten**. Dort einschalten:
   - **Echtzeitschutz** – muss immer an sein.
   - **Cloudbasierter Schutz** („Cloudschutz“) – erkennt neue Schadsoftware viel schneller.
   - **Automatische Übermittlung von Beispielen** („Probenübermittlung“) – verdächtige Dateien werden zur Prüfung an
     Microsoft geschickt; nötig, damit der Cloudschutz neue Schadsoftware sicher blockieren kann.
   - **Manipulationsschutz** – verhindert, dass Programme Defender heimlich abschalten. Ist er aus, ohne dass du das
     warst: ernstes Warnzeichen.
2. Weiter unten auf derselben Seite: **Ausschlüsse** → „Ausschlüsse hinzufügen oder entfernen“. Hier sollte nichts
   stehen, was du nicht selbst eingetragen hast. Ausnahmen für ganze Laufwerke, `C:\Users`, `powershell.exe` oder
   Temp-Ordner sind typisch für Schadsoftware → entfernen.
3. **App- & Browsersteuerung** → **Zuverlässigkeitsbasierter Schutz** → „Einstellungen für zuverlässigkeitsbasierten
   Schutz“ → **Potenziell unerwünschte Apps blockieren** einschalten, mit „Apps blockieren“ und „Downloads blockieren“
   („Schutz vor unerwünschten Apps“). Das stoppt Adware, Miner und „Bundles“.
4. Zurück in **Viren- & Bedrohungsschutz** → **Schutzupdates** → „Nach Updates suchen“, wenn die „Signaturen“ älter
   als ein, zwei Tage sind.

Lassen sich Einstellungen nicht ändern oder springen sie zurück, steuert sie eine Richtlinie – auf einem privaten PC
ist das verdächtig. Dann einen Vollscan als Administrator machen.

## 9. Nach einer Infektion

Hat ONIDEV Shield (oder Defender) echte Schadsoftware gefunden, reicht Aufräumen allein nicht: Was auf dem PC
eingegeben oder gespeichert war, kann gestohlen sein.

1. **Passwörter von einem anderen, sauberen Gerät aus ändern – am besten vom Handy**, nicht vom betroffenen PC.
   Reihenfolge: zuerst das **E-Mail-Konto** (darüber lassen sich alle anderen Passwörter zurücksetzen), dann
   Online-Banking und Bezahldienste, dann Passwort-Manager, Microsoft-/Google-/Apple-Konto, Discord, Steam und alle
   weiteren. Jedes Konto bekommt ein **eigenes** neues Passwort.
2. **Zwei-Faktor-Anmeldung (2FA) einschalten**, wo immer es geht – am besten mit einer Authenticator-App statt SMS.
3. **Überall abmelden:** In den Konten „Auf allen Geräten abmelden“ bzw. aktive Sitzungen beenden (gestohlene
   Anmelde-Cookies funktionieren sonst trotz neuem Passwort weiter). Wiederherstellungs-E-Mail und
   -Telefonnummer prüfen.
4. **Hatte die Schadsoftware Adminrechte** (kritische Funde an systemweiten Orten, Defender-Ausschlüsse,
   abgeschalteter Manipulationsschutz, Dienste oder WMI-Einträge) – **Windows neu installieren**. Nach so einem
   Befall kann niemand garantieren, dass alles gefunden wurde.
   - Vorher nur **persönliche Dateien** sichern: Fotos, Dokumente, Musik, Spielstände.
   - **Keine `.exe`-Dateien und keine anderen Programme vom alten System übernehmen** – auch keine Installer,
     Skripte (`.ps1`, `.bat`, `.cmd`, `.vbs`, `.js`), Verknüpfungen oder Projektordner mit fertigen Programmen.
     Programme später frisch von den offiziellen Seiten herunterladen.
   - Den Installations-USB-Stick auf einem **sauberen** PC erstellen und bei der Installation das Systemlaufwerk
     vollständig löschen („Diesen PC zurücksetzen“ mit „Eigene Dateien beibehalten“ genügt nicht).
5. **Andere Geräte prüfen**, auf denen dieselben Passwörter benutzt wurden oder auf die Dateien vom betroffenen PC
   kopiert wurden.
6. Bei Verdacht auf Missbrauch von Bankkonto oder Identität: Bank informieren und gegebenenfalls Anzeige bei der
   Polizei erstatten.

## 10. Häufige Fragen

**Brauche ich trotzdem noch Defender?**
Ja. ONIDEV Shield kennt keine Virensignaturen und blockiert nichts in Echtzeit. Es findet Spuren und
Fehleinstellungen, die Defender übersieht – beide zusammen schützen am besten.

**Kann ONIDEV Shield etwas kaputt machen?**
Ein Scan ändert nichts. Geändert wird nur nach Vorschau und deiner Bestätigung, und vorher wird immer gesichert.
Fehlt danach etwas, holst du es über „Quarantäne“ → „Wiederherstellen“ zurück.

**Warum steht auf der Übersicht „Die Engine fehlt“?**
Die App findet die Scan-Engine nicht oder deren Dateien wurden verändert (die App prüft vor jedem Start die
Prüfsummen). Ändere nichts im Ordner `engine\`. Abhilfe: das Programmpaket neu nach
`C:\Program Files\ONIDEV\Shield\` kopieren. Kommt die Meldung danach wieder, hat womöglich ein anderes Programm
die Dateien verändert – dann einen Defender-Vollscan machen.

**Ein Fund betrifft ein Programm, das ich kenne. Fehlalarm?**
Möglich. Schau auf den Namen, den Ort und die Beschreibung. Ist es wirklich dein Programm aus einer vertrauenswürdigen
Quelle, lass den Fund einfach stehen. Wurde es versehentlich verschoben: „Wiederherstellen“.

**Warum kann ich bei einem Fund nichts anklicken?**
Entweder gibt es für diesen Fund keine automatische Aktion, der Scan wurde nicht vollständig abgeschlossen, oder die
Aktion braucht Adminrechte. Die ersten beiden Gründe stehen beim Fund, fehlende Adminrechte nennt die Vorschau.

**Eine Aktion wurde „Übersprungen“.**
Der Eintrag hat sich seit dem Scan verändert oder ist schon weg. Neu scannen und den Fund erneut prüfen.

**Eine Datei lässt sich nicht verschieben.**
Sie wird gerade benutzt, meist weil das Programm läuft. Windows neu starten und die Aktion gleich danach wiederholen.
Liegt sie in OneDrive oder einem anderen Cloud-Ordner, siehe [Grenzen von Version 1.0](#5-quarantäne-und-wiederherstellung).

**Wiederherstellen klappt nicht.**
Am alten Ort gibt es inzwischen etwas mit demselben Namen. ONIDEV Shield überschreibt das nie – entscheide selbst, ob
du das Vorhandene vorher umbenennst.

**Wie lange dauert ein Scan?**
Ein Vollscan ohne Projektordner meist wenige Minuten, ein „Schnellscan“ deutlich weniger. Große Projektordner können
länger dauern. „Abbrechen“ bricht jederzeit ab, ohne etwas zu verändern.

**Darf ich Berichte weitergeben?**
Ja, an Personen, denen du vertraust. Berichte enthalten Pfade, deinen Benutzernamen und den Computernamen.

**Wie deinstalliere ich ONIDEV Shield?**
Vorher alles Benötigte aus der Quarantäne wiederherstellen. Dann den Programmordner löschen und bei Bedarf die
Datenordner aus Abschnitt 11.

## 11. Speicherorte der Daten

ONIDEV Shield speichert nur auf deinem PC. Ins Internet geht nur etwas, wenn du auf der Seite „Claude fragen“
zustimmst und eine Frage stellst (siehe [Abschnitt 12](#12-claude-fragen)).

| Was | Normaler Modus | Admin-Modus |
|---|---|---|
| Berichte (`Berichte\Bericht_JJJJMMTT_HHMMSS.html` und `.json`) | `%LOCALAPPDATA%\ONIDEV\Shield\Berichte\` | `%ProgramData%\ONIDEV\Shield\Berichte\` |
| Quarantäne (je Eintrag ein Ordner `q-JJJJMMTT-NNNN` mit Sicherung und Beschreibung, dazu ein Protokoll) | `%LOCALAPPDATA%\ONIDEV\Shield\Quarantaene\` | `%ProgramData%\ONIDEV\Shield\Quarantaene\` |
| Logs der App | `%LOCALAPPDATA%\ONIDEV\Shield\Logs\` | ebenfalls `%LOCALAPPDATA%\ONIDEV\Shield\Logs\` |
| Einstellungen (`einstellungen.json`) | `%LOCALAPPDATA%\ONIDEV\Shield\` | ebenfalls `%LOCALAPPDATA%\ONIDEV\Shield\` |
| Claude fragen: Schlüssel (`schluessel.dat`) und Verlauf (`gespraeche\`), verschlüsselt | `%LOCALAPPDATA%\ONIDEV\Shield\assistent\` | ebenfalls `%LOCALAPPDATA%\ONIDEV\Shield\assistent\` |

- `%LOCALAPPDATA%` ist meist `C:\Users\<Name>\AppData\Local`, `%ProgramData%` meist `C:\ProgramData`. Die Ordner
  zeigt „Einstellungen“ → „Engine und Daten“.
- Den Admin-Ordner legt die Engine mit geschützten Rechten an: Nur SYSTEM und Administratoren dürfen schreiben,
  normale Benutzer nur lesen. Ein Admin-Lauf lehnt einen Datenordner ab, den normale Programme verändern könnten. Ist
  er blockiert, nutzt die Engine den geschützten Ersatzordner `%ProgramData%\ONIDEV-<16 Zeichen>\Shield` (siehe
  [Admin-Modus](#7-admin-modus)); „Einstellungen“ → „Engine und Daten“ zeigt dann diesen Ordner.
- Dateien in der Quarantäne sind verschleiert gespeichert und können nicht versehentlich gestartet werden. Lösche
  die Quarantäne nicht von Hand, solange du Einträge vielleicht noch wiederherstellen willst.

## 12. Claude fragen

Auf der Seite „Claude fragen“ (oder mit „Claude fragen“ bei einem Fund) kannst du Claude, eine KI von Anthropic, um
eine Einschätzung bitten. Das ist freiwillig; alles andere in ONIDEV Shield funktioniert ohne. Claude kann nur lesen und
erklären – es verändert nichts auf deinem PC.

- **Schlüssel:** Du brauchst einen eigenen Schlüssel von Anthropic (beginnt mit `sk-ant-`). Du gibst ihn nur in der
  App ein („Dein Schlüssel von Anthropic“ → „Schlüssel speichern“, später „Einstellungen“ → „Claude“ → „Schlüssel
  verwalten“). Die App speichert ihn mit Windows (DPAPI) verschlüsselt für dein Windows-Konto und liest ihn nie aus
  Umgebungsvariablen.
- **Modell:** Voreingestellt ist **Claude Fable 5.2** (das stärkste Modell). Es setzt voraus, dass in deinem
  Anthropic-Konto eine Datenaufbewahrung von 30 Tagen eingestellt ist. Ist das nicht so, nimm **Claude Opus 5.5**
  (günstiger); lehnt Anthropic eine Frage an Fable 5.2 ab, bietet die App „Mit Claude Opus 5.5 erneut fragen“ an.
- **Verlauf:** Die Gespräche liegen nur auf deinem PC, verschlüsselt für dein Windows-Konto. „Gespräch löschen“ bzw.
  „Neues Gespräch“ entfernt den Verlauf hier.
- **Websuche:** Mit „Websuche erlauben“ (voreingestellt an) darf Claude im Internet nachsehen, höchstens 5 Suchen pro
  Anfrage. Die Suche läuft bei Anthropic. Ohne Häkchen sucht Claude nicht.
- **Was an Anthropic geht:** Jede Frage geht zusammen mit dem bisherigen Gespräch und Daten aus deinen Scans
  (Dateipfade, Registry-Einträge, Hashes, Ausschnitte aus Dateien) an Anthropic und wird dort nach Anthropics Regeln
  verarbeitet. Pfade können deinen Benutzernamen enthalten.
- **Zustimmung:** Vor der ersten Frage zeigt die App diesen Hinweis und fragt mit „Zustimmen“ oder „Abbrechen“. Ändert
  sich der Text des Hinweises (z. B. mit einer neuen Version), fragt die App erneut.

---

ONIDEV Shield by Oni · GitHub https://github.com/iamtherealcat · iamtherealcat@web.de
