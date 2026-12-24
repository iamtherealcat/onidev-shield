using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;
using Onidev.Shield.Assistent.Daten;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal sealed class WerkzeugKatalog
{
    public const string ScanUebersicht = "scan_uebersicht";
    public const string FundeAuflisten = "funde_auflisten";
    public const string FundDetails = "fund_details";
    public const string DateiPruefen = "datei_pruefen";
    public const string DateiAusschnitt = "datei_ausschnitt";
    public const string QuarantaeneListe = "quarantaene_liste";

    internal const string KeinScanText = "Es gibt noch keinen Scan-Bericht.";
    internal const string KeinKomplettScanText = "Noch kein KomplettScan vorhanden.";
    internal const int StandardLimit = 20;
    internal const int MaxLimit = 50;
    private const int MaxOrtZeichen = 200;
    private const int MaxQuarantaeneEintraege = 100;

    private static readonly string[] SchwereNamen = ["Kritisch", "Hoch", "Mittel", "Niedrig", "Info"];
    private static readonly string[] BerichtArtNamen = [nameof(BerichtArt.Scan), nameof(BerichtArt.KomplettScan)];

    private static readonly EingabeFeld PfadFeld = new("pfad", FeldTyp.Text,
        @"Vollständiger Pfad genau wie im Feld ort, z. B. C:\Users\Name\AppData\Roaming\programm.exe.", Pflicht: true)
    {
        MaxLaenge = PfadText.MaxLaenge,
    };

    private readonly ZwischenspeicherQuelle _quelle;
    private readonly IDateisystemZugriff _fs;
    private readonly SichererDateizugriff _zugriff;

    public WerkzeugKatalog(IScanDatenQuelle quelle)
        : this(quelle, WindowsDateisystem.Instanz)
    {
    }

    internal WerkzeugKatalog(IScanDatenQuelle quelle, IDateisystemZugriff dateisystem)
    {
        ArgumentNullException.ThrowIfNull(quelle);
        _quelle = quelle as ZwischenspeicherQuelle ?? new ZwischenspeicherQuelle(quelle);
        _fs = dateisystem ?? throw new ArgumentNullException(nameof(dateisystem));
        _zugriff = new SichererDateizugriff(_fs);
        Definitionen =
        [
            new(ScanUebersicht,
                "Überblick über den neuesten Scan-Bericht, den neuesten KomplettScan-Bericht (Complete Scan: Visual-Studio-Projekte, Bibliotheken, NuGet-Pakete und Erweiterungen) und den Zustand des PCs: Zeitpunkt und Modus der Scans, Anzahl der Funde je Schweregrad und je Modul, Windows-Defender-Status, Admin-Rechte und Anzahl der Quarantäne-Einträge. Keine Eingaben. Ruf das zuerst auf.",
                []),
            new(FundeAuflisten,
                "Listet Funde aus dem neuesten Scan-Bericht oder, mit bericht = KomplettScan, aus dem neuesten KomplettScan-Bericht, sortiert nach Schwere (Kritisch zuerst). Liefert je Fund id, schwere, modul, kategorie, titel und ort. Alle Angaben zu einem Fund liefert fund_details.",
                [
                    new("schwere", FeldTyp.TextListe, "Nur diese Schweregrade, z. B. [\"Kritisch\", \"Hoch\"]. Weglassen für alle.")
                    {
                        Erlaubt = SchwereNamen,
                        MaxAnzahl = 5,
                    },
                    new("modul", FeldTyp.Text, "Nur Funde dieses Moduls (Name wie in scan_uebersicht, Groß-/Kleinschreibung egal).")
                    {
                        MaxLaenge = 100,
                    },
                    new("suchtext", FeldTyp.Text,
                        "Nur Funde, deren Id, Titel, Beschreibung, Ort, Wert, Name oder Kategorie diesen Text enthält (Groß-/Kleinschreibung egal, höchstens 200 Zeichen).")
                    {
                        MaxLaenge = 200,
                    },
                    new("limit", FeldTyp.Ganzzahl, "Höchstens so viele Funde (1 bis 50, Standard 20).")
                    {
                        Minimum = 1,
                        Maximum = MaxLimit,
                    },
                    new("bericht", FeldTyp.Text, "Welcher Bericht: Scan (Standard) oder KomplettScan.") { Erlaubt = BerichtArtNamen },
                ]),
            new(FundDetails,
                "Alle Angaben zu einem Fund aus dem neuesten Scan- oder KomplettScan-Bericht: Beschreibung, Ort, Wert, Indikatoren, Empfehlung, Hash, Signatur und Dateityp. Ohne bericht wird zuerst im Scan-Bericht gesucht, dann im KomplettScan-Bericht.",
                [
                    new("id", FeldTyp.Text, "Fund-Id, z. B. PERS-1a2b3c4d.", Pflicht: true) { MaxLaenge = IdPruefung.MaxFundIdLaenge },
                    new("bericht", FeldTyp.Text, "Nur in diesem Bericht suchen: Scan oder KomplettScan. Weglassen für beide.") { Erlaubt = BerichtArtNamen },
                ]),
            new(DateiPruefen,
                "Prüft eine Datei, die als ort eines Fundes im neuesten Scan- oder KomplettScan-Bericht oder in der Quarantäne-Liste steht: Größe, Zeiten, Attribute, SHA-256, PE-Kopf (Typ, Architektur, Abschnitte, Overlay) und Authenticode-Signatur mit Signierer. Andere Pfade, Netzwerkpfade, Verknüpfungen und Dateien, die nur online liegen, werden nicht gelesen. Die Datei wird nie ausgeführt.",
                [PfadFeld]),
            new(DateiAusschnitt,
                "Liest höchstens 8 KB Text aus einer Textdatei (Skript, Konfiguration, Aufgaben-XML), die als ort eines Fundes (Scan- oder KomplettScan-Bericht) oder in der Quarantäne-Liste steht. Binärdateien werden nicht gelesen. Unsichtbare Zeichen erscheinen als ⟦U+XXXX⟧.",
                [
                    PfadFeld,
                    new("ab_zeile", FeldTyp.Ganzzahl, "Erste Zeile des Ausschnitts (ab 1, Standard 1).")
                    {
                        Minimum = 1,
                        Maximum = 100_000_000,
                    },
                ]),
            new(QuarantaeneListe,
                "Listet die Einträge der Quarantäne: was verschoben oder deaktiviert wurde, von welchem Fund, ursprünglicher Ort, Zeitpunkt und ob es wiederherstellbar ist. Keine Eingaben.",
                []),
        ];
    }

    public IReadOnlyList<WerkzeugDefinition> Definitionen { get; }

    public void NeueFrage() => _quelle.Leeren();

    public async Task<WerkzeugErgebnis> AusfuehrenAsync(string name, string? eingabeJson, CancellationToken abbruch)
    {
        ArgumentNullException.ThrowIfNull(name);
        WerkzeugDefinition? definition = null;
        foreach (var d in Definitionen)
        {
            if (string.Equals(d.Name, name, StringComparison.Ordinal))
            {
                definition = d;
                break;
            }
        }
        if (definition is null)
        {
            return WerkzeugErgebnis.Fehler($"Unbekanntes Werkzeug „{Kurz(UnsichtbareZeichen.SichtbarMachen(name), 40)}“.");
        }
        if (!EingabePruefung.Pruefen(eingabeJson, definition.Felder, out var eingabe, out var fehler))
        {
            return WerkzeugErgebnis.Fehler(fehler ?? "Ungültige Eingabe.");
        }
        try
        {
            return name switch
            {
                ScanUebersicht => await UebersichtAsync(abbruch).ConfigureAwait(true),
                FundeAuflisten => await FundeAsync(eingabe, abbruch).ConfigureAwait(true),
                FundDetails => await DetailsAsync(eingabe, abbruch).ConfigureAwait(true),
                DateiPruefen => await DateiPruefenAsync(eingabe, abbruch).ConfigureAwait(true),
                DateiAusschnitt => await AusschnittAsync(eingabe, abbruch).ConfigureAwait(true),
                QuarantaeneListe => await QuarantaeneAsync(abbruch).ConfigureAwait(true),
                _ => WerkzeugErgebnis.Fehler("Unbekanntes Werkzeug."),
            };
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            return WerkzeugErgebnis.Fehler(Kurz(Geheimnisfilter.Schwaerzen(ex.Message), 300));
        }
    }

    public static string SchrittText(string name, string? eingabeJson)
    {
        switch (name)
        {
            case ScanUebersicht:
                return "Sieht die Scan-Übersicht nach";
            case FundeAuflisten:
                return string.Equals(FeldLesen(eingabeJson, "bericht"), nameof(BerichtArt.KomplettScan), StringComparison.Ordinal)
                    ? "Sieht die Funde des KomplettScans durch"
                    : "Sieht die Funde durch";
            case FundDetails:
                var id = FeldLesen(eingabeJson, "id");
                return IdPruefung.IstGueltigeFundId(id) ? $"Sieht Fund {id} nach" : "Sieht einen Fund nach";
            case DateiPruefen:
                return DateiName(FeldLesen(eingabeJson, "pfad")) is { } datei ? $"Prüft die Datei {datei}" : "Prüft eine Datei";
            case DateiAusschnitt:
                return DateiName(FeldLesen(eingabeJson, "pfad")) is { } text ? $"Liest einen Ausschnitt aus {text}" : "Liest einen Ausschnitt aus einer Datei";
            case QuarantaeneListe:
                return "Sieht die Quarantäne nach";
            default:
                return $"Nutzt das Werkzeug {Kurz(UnsichtbareZeichen.SichtbarMachen(name), 40)}";
        }
    }

    public static string WebsucheText(string? anfrage) =>
        string.IsNullOrWhiteSpace(anfrage)
            ? "Sucht im Web"
            : $"Sucht im Web: {Kurz(UnsichtbareZeichen.SichtbarMachen(anfrage.Trim()).Replace('\n', ' '), 80)}";

    private async Task<WerkzeugErgebnis> UebersichtAsync(CancellationToken abbruch)
    {
        var berichteAufgabe = BerichteSicherAsync(abbruch);
        var status = await _quelle.StatusLadenAsync(abbruch).ConfigureAwait(true);
        var berichte = await berichteAufgabe.ConfigureAwait(true);
        var daten = new JsonObject { ["bericht"] = berichte.Scan is { } scan ? BerichtObjekt(scan) : null };
        if (berichte.Scan is null)
        {
            daten["berichtHinweis"] = FehltText(BerichtArt.Scan, berichte.Lesefehler);
        }
        daten["komplettScan"] = berichte.KomplettScan is { } komplett ? BerichtObjekt(komplett) : null;
        if (berichte.KomplettScan is null)
        {
            daten["komplettScanHinweis"] = FehltText(BerichtArt.KomplettScan, berichte.Lesefehler);
        }
        daten["status"] = StatusObjekt(status);
        return WerkzeugErgebnis.Daten(daten);
    }

    private static JsonObject BerichtObjekt(BerichtDaten bericht)
    {
        var module = bericht.Funde
            .GroupBy(f => string.IsNullOrWhiteSpace(f.Modul) ? "unbekannt" : f.Modul!, StringComparer.OrdinalIgnoreCase)
            .Select(g => (Name: g.Key, Anzahl: g.Count()))
            .OrderByDescending(m => m.Anzahl)
            .ThenBy(m => m.Name, StringComparer.Ordinal);
        var modulListe = new JsonArray();
        foreach (var (modulName, anzahl) in module)
        {
            modulListe.Add(new JsonObject { ["modul"] = modulName, ["anzahl"] = anzahl });
        }
        var objekt = new JsonObject
        {
            ["datei"] = bericht.DateiName,
            ["zeit"] = Zeit(bericht.Zeit),
            ["modus"] = bericht.Modus,
            ["demoDaten"] = bericht.IstDemo,
            ["anzahlFunde"] = bericht.Funde.Count,
            ["zaehlung"] = Zaehlung(bericht.Zaehlung),
            ["module"] = modulListe,
        };
        if (bericht.Hinweis is { } hinweis)
        {
            objekt["hinweis"] = hinweis;
        }
        return objekt;
    }

    private static JsonObject StatusObjekt(StatusDaten s)
    {
        if (!s.Verfuegbar)
        {
            return new JsonObject { ["verfuegbar"] = false, ["fehler"] = s.Fehler };
        }
        var objekt = new JsonObject
        {
            ["verfuegbar"] = true,
            ["istAdmin"] = s.IstAdmin,
            ["engineVersion"] = s.EngineVersion,
            ["letzterScan"] = Zeit(s.LetzterScan),
            ["letzterScanFunde"] = s.LetzterScanFunde is { } z1 ? Zaehlung(z1) : null,
            ["letzterKomplettScan"] = Zeit(s.LetzterKomplettScan),
            ["letzterKomplettScanFunde"] = s.LetzterKomplettScanFunde is { } z2 ? Zaehlung(z2) : null,
            ["quarantaeneAnzahl"] = s.QuarantaeneAnzahl,
        };
        if (s.Defender is { } d)
        {
            objekt["defender"] = new JsonObject
            {
                ["echtzeitschutz"] = d.Echtzeit,
                ["verhaltensueberwachung"] = d.Verhalten,
                ["manipulationsschutz"] = d.Manipulationsschutz,
                ["cloudschutz"] = d.Cloud,
                ["puaSchutz"] = d.Pua,
                ["probenUebermittlung"] = d.ProbenUebermittlung,
                ["signaturVersion"] = d.SignaturVersion,
                ["signaturAlterTage"] = d.SignaturAlterTage,
                ["letzterSchnellscan"] = Zeit(d.LetzterSchnellscan),
                ["letzterVollscan"] = Zeit(d.LetzterVollscan),
                ["aktiveBedrohungen"] = d.AktiveBedrohungen,
            };
        }
        return objekt;
    }

    private async Task<WerkzeugErgebnis> FundeAsync(GepruefteEingabe eingabe, CancellationToken abbruch)
    {
        var art = ArtLesen(eingabe) ?? BerichtArt.Scan;
        var berichte = await BerichteSicherAsync(abbruch).ConfigureAwait(true);
        if (berichte.Von(art) is not { } bericht)
        {
            return WerkzeugErgebnis.Fehler(FehltText(art, berichte.Lesefehler));
        }
        var schwere = eingabe.Liste("schwere");
        var modul = eingabe.Text("modul")?.Trim();
        var suchtext = eingabe.Text("suchtext")?.Trim();
        var limit = (int)(eingabe.Zahl("limit") ?? StandardLimit);

        IEnumerable<Fund> treffer = bericht.Funde;
        if (schwere is { Count: > 0 })
        {
            treffer = treffer.Where(f => schwere.Contains(SchweregradHelfer.Name(f.Schwere), StringComparer.Ordinal));
        }
        if (!string.IsNullOrEmpty(modul))
        {
            treffer = treffer.Where(f => string.Equals(f.Modul?.Trim(), modul, StringComparison.OrdinalIgnoreCase));
        }
        if (!string.IsNullOrEmpty(suchtext))
        {
            treffer = treffer.Where(f => Enthaelt(f, suchtext));
        }
        var liste = treffer
            .OrderBy(f => (int)f.Schwere)
            .ThenByDescending(f => f.SchwereRang ?? int.MinValue)
            .ThenBy(f => f.Id, StringComparer.Ordinal)
            .ToList();
        var ausgabe = new JsonArray();
        foreach (var f in liste.Take(limit))
        {
            var eintrag = new JsonObject
            {
                ["id"] = f.Id,
                ["schwere"] = SchweregradHelfer.Name(f.Schwere),
                ["modul"] = f.Modul,
                ["kategorie"] = f.Kategorie,
                ["titel"] = f.Titel,
                ["ort"] = OrtKuerzen(f.Ort),
            };
            if (f.IstBekannt)
            {
                eintrag["bekannt"] = true;
            }
            ausgabe.Add(eintrag);
        }
        return WerkzeugErgebnis.Daten(new JsonObject
        {
            ["bericht"] = bericht.DateiName,
            ["berichtArt"] = ArtName(art),
            ["treffer"] = liste.Count,
            ["angezeigt"] = ausgabe.Count,
            ["funde"] = ausgabe,
        });
    }

    private static bool Enthaelt(Fund f, string suchtext)
    {
        static bool Hat(string? feld, string text) => feld is not null && feld.Contains(text, StringComparison.OrdinalIgnoreCase);
        return Hat(f.Id, suchtext) || Hat(f.Titel, suchtext) || Hat(f.Beschreibung, suchtext) || Hat(f.Ort, suchtext)
            || Hat(f.Wert, suchtext) || Hat(f.Name, suchtext) || Hat(f.Kategorie, suchtext);
    }

    internal static string? OrtKuerzen(string? ort)
    {
        if (ort is null || ort.Length <= MaxOrtZeichen)
        {
            return ort;
        }
        var vorn = 120;
        if (char.IsHighSurrogate(ort[vorn - 1]))
        {
            vorn--;
        }
        var hinten = ort.Length - 79;
        if (char.IsLowSurrogate(ort[hinten]))
        {
            hinten++;
        }
        return string.Concat(ort.AsSpan(0, vorn), "…", ort.AsSpan(hinten));
    }

    private async Task<WerkzeugErgebnis> DetailsAsync(GepruefteEingabe eingabe, CancellationToken abbruch)
    {
        var id = eingabe.Text("id")?.Trim() ?? "";
        if (!IdPruefung.IstGueltigeFundId(id))
        {
            return WerkzeugErgebnis.Fehler("Ungültige Fund-Id. Erwartet wird zum Beispiel PERS-1a2b3c4d.");
        }
        var berichte = await BerichteSicherAsync(abbruch).ConfigureAwait(true);
        BerichtArt[] arten = ArtLesen(eingabe) is { } gewuenscht ? [gewuenscht] : [BerichtArt.Scan, BerichtArt.KomplettScan];
        var durchsucht = new List<BerichtArt>(arten.Length);
        var fehlt = new List<BerichtArt>(arten.Length);
        foreach (var art in arten)
        {
            if (berichte.Von(art) is not { } bericht)
            {
                fehlt.Add(art);
                continue;
            }
            durchsucht.Add(art);
            if (FundSuchen(bericht, id) is { } fund)
            {
                return WerkzeugErgebnis.Daten(new JsonObject
                {
                    ["bericht"] = bericht.DateiName,
                    ["berichtArt"] = ArtName(art),
                    ["fund"] = fund,
                });
            }
        }
        if (durchsucht.Count == 0)
        {
            if (arten.Length == 1)
            {
                return WerkzeugErgebnis.Fehler(FehltText(arten[0], berichte.Lesefehler));
            }
            return WerkzeugErgebnis.Fehler(berichte.Lesefehler is { } lesefehler
                ? "Kein lesbarer Scan- oder KomplettScan-Bericht gefunden. " + LesefehlerText(lesefehler)
                : "Es gibt noch keinen Scan-Bericht und keinen KomplettScan-Bericht.");
        }
        var meldung = durchsucht.Count == 1
            ? $"Einen Fund {id} gibt es im neuesten {BerichtName(durchsucht[0])} nicht."
            : $"Einen Fund {id} gibt es weder im neuesten Scan-Bericht noch im neuesten KomplettScan-Bericht.";
        foreach (var art in fehlt)
        {
            meldung += " " + FehltText(art, berichte.Lesefehler);
        }
        return WerkzeugErgebnis.Fehler(meldung);
    }

    private static JsonObject? FundSuchen(BerichtDaten bericht, string id)
    {
        if (bericht.RohFunde.TryGetValue(id, out var roh) && DatenHuelle.AusElement(roh) is JsonObject rohObjekt)
        {
            var ohneDaten = new JsonObject();
            foreach (var (name, wert) in rohObjekt.ToList())
            {
                if (!name.Equals("daten", StringComparison.OrdinalIgnoreCase))
                {
                    rohObjekt.Remove(name);
                    ohneDaten[name] = wert;
                }
            }
            return ohneDaten;
        }
        var typisiert = bericht.Funde.FirstOrDefault(f => string.Equals(f.Id, id, StringComparison.Ordinal));
        return typisiert is null ? null : FundObjekt(typisiert);
    }

    private static JsonObject FundObjekt(Fund f)
    {
        var indikatoren = new JsonArray();
        foreach (var i in f.Indikatoren ?? [])
        {
            indikatoren.Add(i);
        }
        return new JsonObject
        {
            ["id"] = f.Id,
            ["modul"] = f.Modul,
            ["kategorie"] = f.Kategorie,
            ["schwere"] = SchweregradHelfer.Name(f.Schwere),
            ["schwereRang"] = f.SchwereRang,
            ["titel"] = f.Titel,
            ["beschreibung"] = f.Beschreibung,
            ["ort"] = f.Ort,
            ["wert"] = f.Wert,
            ["name"] = f.Name,
            ["zeile"] = f.Zeile,
            ["empfehlung"] = f.Empfehlung,
            ["indikatoren"] = indikatoren,
            ["aktion"] = f.Aktion?.TypText,
            ["zeit"] = Zeit(f.Zeit),
            ["whitelist"] = f.Whitelist,
            ["sha256"] = f.Sha256,
            ["signatur"] = f.SignaturText,
            ["signierer"] = f.Signierer,
            ["dateityp"] = f.Dateityp,
            ["gekuerzt"] = f.Gekuerzt,
        };
    }

    private async Task<WerkzeugErgebnis> DateiPruefenAsync(GepruefteEingabe eingabe, CancellationToken abbruch)
    {
        var (pfad, fehler) = await PfadFreigebenAsync(eingabe.Text("pfad"), abbruch).ConfigureAwait(true);
        if (fehler is not null)
        {
            return fehler;
        }
        return await Task.Run(() =>
        {
            var pruefung = _zugriff.Pruefen(pfad!);
            switch (pruefung.Status)
            {
                case ZugriffStatus.Fehlt:
                    return WerkzeugErgebnis.Daten(new JsonObject
                    {
                        ["pfad"] = pruefung.Pfad,
                        ["existiert"] = false,
                        ["hinweis"] = pruefung.Meldung,
                    });
                case ZugriffStatus.NurOnline:
                    return NurOnlineErgebnis(pruefung);
                case ZugriffStatus.Abgelehnt:
                    return WerkzeugErgebnis.Fehler(pruefung.Meldung ?? "Nicht geprüft.");
            }
            using var datei = _zugriff.Oeffnen(pruefung);
            return WerkzeugErgebnis.Daten(DateiAnalyse.Analysieren(datei, pruefung.Pfad, abbruch));
        }, abbruch).ConfigureAwait(true);
    }

    private async Task<WerkzeugErgebnis> AusschnittAsync(GepruefteEingabe eingabe, CancellationToken abbruch)
    {
        var (pfad, fehler) = await PfadFreigebenAsync(eingabe.Text("pfad"), abbruch).ConfigureAwait(true);
        if (fehler is not null)
        {
            return fehler;
        }
        var abZeile = eingabe.Zahl("ab_zeile") ?? 1;
        return await Task.Run(() =>
        {
            var pruefung = _zugriff.Pruefen(pfad!);
            switch (pruefung.Status)
            {
                case ZugriffStatus.Fehlt:
                case ZugriffStatus.Abgelehnt:
                    return WerkzeugErgebnis.Fehler(pruefung.Meldung ?? "Nicht geprüft.");
                case ZugriffStatus.NurOnline:
                    return NurOnlineErgebnis(pruefung);
            }
            if (TextAusschnitt.EndungPruefen(pruefung.Pfad) is { } binaer)
            {
                return WerkzeugErgebnis.Fehler(binaer);
            }
            using var datei = _zugriff.Oeffnen(pruefung);
            return WerkzeugErgebnis.Daten(TextAusschnitt.Lesen(datei, pruefung.Pfad, abZeile, abbruch));
        }, abbruch).ConfigureAwait(true);
    }

    private static WerkzeugErgebnis NurOnlineErgebnis(ZugriffPruefung pruefung) =>
        WerkzeugErgebnis.Daten(new JsonObject
        {
            ["pfad"] = pruefung.Pfad,
            ["existiert"] = true,
            ["nurOnline"] = true,
            ["attribute"] = DateiAnalyse.AttributListe(pruefung.Attribute),
            ["hinweis"] = SichererDateizugriff.NurOnlineMeldung,
        });

    private async Task<(string? Pfad, WerkzeugErgebnis? Fehler)> PfadFreigebenAsync(string? roh, CancellationToken abbruch)
    {
        var text = PfadText.RandEntfernen(roh);
        if (text.Length == 0)
        {
            return (null, WerkzeugErgebnis.Fehler("Kein Pfad angegeben."));
        }
        if (NetzwerkPfade.IstNetzwerkForm(text))
        {
            var meldung = !NetzwerkPfade.IstNetzwerkText(text) && PfadText.HatGeraeteNamen(text)
                ? NetzwerkPfade.GeraeteMeldung
                : NetzwerkPfade.Meldung;
            return (null, WerkzeugErgebnis.Fehler(meldung));
        }
        if (!PfadText.Kanonisch(text, out var kanonisch, out var fehler))
        {
            return (null, WerkzeugErgebnis.Fehler(fehler ?? "Ungültiger Pfad."));
        }
        if (_fs.LaufwerkPruefen(kanonisch[0]) == LaufwerksArt.Netz)
        {
            return (null, WerkzeugErgebnis.Fehler(NetzwerkPfade.Meldung));
        }

        var berichte = await BerichteSicherAsync(abbruch).ConfigureAwait(true);
        var freigabe = new PfadFreigabe(FundOrte(berichte.Scan).Concat(FundOrte(berichte.KomplettScan)));
        if (freigabe.Nachschlagen(kanonisch, out var echt))
        {
            return (echt, null);
        }
        var quarantaene = await _quelle.QuarantaeneLadenAsync(abbruch).ConfigureAwait(true);
        freigabe.Hinzufuegen(quarantaene.Eintraege.Select(e => e.Ort));
        if (freigabe.Nachschlagen(kanonisch, out echt))
        {
            return (echt, null);
        }
        return (null, WerkzeugErgebnis.Fehler(PfadFreigabe.NichtFreigegeben));
    }

    private async Task<WerkzeugErgebnis> QuarantaeneAsync(CancellationToken abbruch)
    {
        var q = await _quelle.QuarantaeneLadenAsync(abbruch).ConfigureAwait(true);
        if (!q.Verfuegbar)
        {
            return WerkzeugErgebnis.Daten(new JsonObject { ["verfuegbar"] = false, ["fehler"] = q.Fehler });
        }
        var liste = new JsonArray();
        foreach (var e in q.Eintraege.Take(MaxQuarantaeneEintraege))
        {
            liste.Add(new JsonObject
            {
                ["quarantaeneId"] = e.QuarantaeneId,
                ["fundId"] = e.FundId,
                ["titel"] = e.Titel,
                ["aktion"] = e.Aktion,
                ["ort"] = e.Ort,
                ["zeitpunkt"] = Zeit(e.Zeitpunkt),
                ["wiederherstellbar"] = e.Wiederherstellbar,
            });
        }
        return WerkzeugErgebnis.Daten(new JsonObject
        {
            ["verfuegbar"] = true,
            ["anzahl"] = q.Eintraege.Count,
            ["eintraege"] = liste,
        });
    }

    private async Task<BerichtStand> BerichteSicherAsync(CancellationToken abbruch)
    {
        try
        {
            return await _quelle.BerichteLadenAsync(abbruch).ConfigureAwait(true);
        }
        catch (InvalidDataException ex)
        {
            return new BerichtStand { Lesefehler = ex.Message };
        }
    }

    private static string FehltText(BerichtArt art, string? lesefehler) => lesefehler is null
        ? KeinBerichtText(art)
        : $"Kein lesbarer {BerichtName(art)} gefunden. {LesefehlerText(lesefehler)}";

    private static string LesefehlerText(string lesefehler) => "Ein Bericht ließ sich nicht lesen: " + lesefehler;

    private static IEnumerable<string?> FundOrte(BerichtDaten? bericht) =>
        bericht is null ? [] : bericht.Funde.Select(f => f.Ort);

    private static BerichtArt? ArtLesen(GepruefteEingabe eingabe) =>
        eingabe.Text("bericht") switch
        {
            nameof(BerichtArt.Scan) => BerichtArt.Scan,
            nameof(BerichtArt.KomplettScan) => BerichtArt.KomplettScan,
            _ => null,
        };

    private static string ArtName(BerichtArt art) =>
        art == BerichtArt.KomplettScan ? nameof(BerichtArt.KomplettScan) : nameof(BerichtArt.Scan);

    private static string BerichtName(BerichtArt art) => art == BerichtArt.KomplettScan ? "KomplettScan-Bericht" : "Scan-Bericht";

    private static string KeinBerichtText(BerichtArt art) => art == BerichtArt.KomplettScan ? KeinKomplettScanText : KeinScanText;

    private static JsonObject Zaehlung(SchwereZaehlung z) => new()
    {
        ["Kritisch"] = z.Kritisch,
        ["Hoch"] = z.Hoch,
        ["Mittel"] = z.Mittel,
        ["Niedrig"] = z.Niedrig,
        ["Info"] = z.Info,
    };

    private static string? Zeit(DateTime? zeit) =>
        zeit is { } z ? z.ToString(z.Kind == DateTimeKind.Utc ? "yyyy-MM-dd'T'HH:mm:ss'Z'" : "yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture) : null;

    private static string? FeldLesen(string? json, string feld)
    {
        if (string.IsNullOrWhiteSpace(json) || json.Length > EingabePruefung.MaxEingabeZeichen)
        {
            return null;
        }
        try
        {
            using var dokument = JsonDocument.Parse(json, new JsonDocumentOptions { MaxDepth = 4 });
            return dokument.RootElement.ValueKind == JsonValueKind.Object
                && dokument.RootElement.TryGetProperty(feld, out var wert) && wert.ValueKind == JsonValueKind.String
                ? wert.GetString()
                : null;
        }
        catch (JsonException)
        {
            return null;
        }
    }

    private static string? DateiName(string? pfad)
    {
        var text = PfadText.RandEntfernen(pfad);
        if (text.Length == 0)
        {
            return null;
        }
        var trenner = text.LastIndexOfAny(['\\', '/']);
        var name = trenner >= 0 ? text[(trenner + 1)..] : text;
        name = UnsichtbareZeichen.SichtbarMachen(name);
        return name.Length == 0 ? null : Kurz(name, 60);
    }

    private static string Kurz(string text, int max) =>
        text.Length <= max ? text : string.Concat(text.AsSpan(0, char.IsHighSurrogate(text[max - 1]) ? max - 1 : max), "…");
}
