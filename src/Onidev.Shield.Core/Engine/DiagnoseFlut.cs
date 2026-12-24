using System.Globalization;
using System.Text.Json;

namespace Onidev.Shield.Core.Engine;

public static class DiagnoseFlut
{
    public const int Funde = 5000;

    public const int Logzeilen = 20000;

    private static readonly string[] Praefixe = ["PERS", "SYS", "PROJ"];
    private static readonly string[] Schweren = ["Kritisch", "Hoch", "Mittel", "Niedrig", "Info"];

    public static IReadOnlyList<string> Module { get; } = ["Persistenz", "System", "Projekte"];

    public static IEnumerable<string> Zeilen(int funde = Funde, int logzeilen = Logzeilen)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(funde);
        ArgumentOutOfRangeException.ThrowIfNegative(logzeilen);
        return ZeilenIntern(funde, logzeilen);
    }

    private static IEnumerable<string> ZeilenIntern(int funde, int logzeilen)
    {
        var zeit = DateTime.Now.ToString("yyyy-MM-ddTHH:mm:ss", CultureInfo.InvariantCulture);
        var module = Module.ToArray();
        yield return Ereignis(new { typ = "start", version = "diagnose", modus = "Scan", istAdmin = false, zeit, module });
        foreach (var m in module)
        {
            yield return Ereignis(new { typ = "modul", name = m, status = "laeuft", dauerMs = (int?)null, anzahl = (int?)null, fehler = (string?)null });
        }
        var logProFund = logzeilen / funde;
        var zaehlung = new Dictionary<string, int>(StringComparer.Ordinal);
        var jeModul = new int[module.Length];
        for (var i = 0; i < funde; i++)
        {
            var m = i % module.Length;
            var schwere = Schweren[i % Schweren.Length];
            zaehlung[schwere] = zaehlung.GetValueOrDefault(schwere) + 1;
            jeModul[m]++;
            for (var k = 0; k < logProFund; k++)
            {
                yield return Ereignis(new
                {
                    typ = "log", stufe = k == 0 ? "warnung" : "info", text = $"DIAGNOSE {module[m]}: prüfe Eintrag {i * logProFund + k} (example.invalid)",
                });
            }
            if (i % 50 == 0)
            {
                yield return Ereignis(new { typ = "fortschritt", modul = module[m], text = $"DIAGNOSE Eintrag {i}", prozent = i * 100 / funde });
            }
            yield return Ereignis(new
            {
                typ = "fund",
                fund = new
                {
                    id = $"{Praefixe[m]}-diag{i:x8}",
                    modul = module[m],
                    kategorie = "Diagnose",
                    schwere,
                    titel = $"DIAGNOSE-Fund {i} (keine echte Bedrohung)",
                    beschreibung = "Platzhalter für den Lasttest der Oberfläche.",
                    ort = $@"C:\Diagnose\projekt{i % 97}\datei{i}.txt",
                    wert = "Write-Output test",
                    empfehlung = "Keine Aktion nötig.",
                    zeile = m == 2 ? (int?)(i % 400 + 1) : null,
                    indikatoren = new[] { "diagnose" },
                    aktion = new { typ = "Keine" },
                    zeit,
                },
            });
        }
        for (var m = 0; m < module.Length; m++)
        {
            yield return Ereignis(new { typ = "modul", name = module[m], status = "fertig", dauerMs = 1, anzahl = jeModul[m], fehler = (string?)null });
        }
        yield return Ereignis(new
        {
            typ = "ende",
            modus = "Scan",
            anzahlFunde = funde,
            zaehlung,
            berichtHtml = (string?)null,
            berichtJson = (string?)null,
            dauerMs = 1,
        });
    }

    public static string? Ungueltig(EngineErgebnis? ergebnis, int fundliste, int erwartet = Funde)
    {
        var gruende = new List<string>();
        if (ergebnis is null)
        {
            gruende.Add("Der Lauf hat kein Ergebnis geliefert.");
        }
        else
        {
            if (!ergebnis.Erfolgreich)
            {
                gruende.Add("Der Lauf ist nicht vollständig angekommen: " + ergebnis.Beschreibung);
            }
            if (ergebnis.AnzahlDefekteZeilen > 0)
            {
                gruende.Add(ergebnis.AnzahlDefekteZeilen.ToString(CultureInfo.InvariantCulture) + " Zeilen waren defekt.");
            }
            if (ergebnis.Ende?.AnzahlFunde is { } gemeldet && gemeldet != erwartet)
            {
                gruende.Add(string.Create(CultureInfo.InvariantCulture, $"Das Abschluss-Ereignis nennt {gemeldet} statt {erwartet} Funde."));
            }
        }
        if (fundliste != erwartet)
        {
            gruende.Add(string.Create(CultureInfo.InvariantCulture, $"Die Fundliste hat {fundliste} statt {erwartet} Einträge."));
        }
        return gruende.Count == 0 ? null : string.Join(" ", gruende);
    }

    private static string Ereignis(object inhalt) => EreignisParser.Praefix + JsonSerializer.Serialize(inhalt);
}
