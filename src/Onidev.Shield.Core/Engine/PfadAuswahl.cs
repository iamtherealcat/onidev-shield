using System.Globalization;

namespace Onidev.Shield.Core.Engine;

public sealed record VerworfenerPfad(string Pfad, string Grund);

public sealed record PfadAuswahl(IReadOnlyList<string> Verwendbar, IReadOnlyList<VerworfenerPfad> Verworfen)
{
    private static readonly CultureInfo De = CultureInfo.GetCultureInfo("de-DE");

    public bool KeinerVerwendbar => Verwendbar.Count == 0;

    public string? Meldung
    {
        get
        {
            if (KeinerVerwendbar && Verworfen.Count == 0)
            {
                return "Es ist kein Ordner ausgewählt, der Scan startet deshalb nicht. Wähl mindestens einen Ordner aus.";
            }
            if (Verworfen.Count == 0)
            {
                return null;
            }
            var gruende = string.Join(" ", Verworfen.Take(3).Select(v => v.Grund));
            if (Verworfen.Count > 3)
            {
                gruende += $" Dazu {(Verworfen.Count - 3).ToString("N0", De)} weitere.";
            }
            if (KeinerVerwendbar)
            {
                return "Keiner der ausgewählten Ordner lässt sich prüfen, der Scan startet deshalb nicht. "
                       + "Wähl mindestens einen vorhandenen Ordner auf einem lokalen Laufwerk aus. " + gruende;
            }
            var anzahl = Verworfen.Count == 1 ? "Ein Ordner wird" : $"{Verworfen.Count.ToString("N0", De)} Ordner werden";
            return $"{anzahl} nicht geprüft, der Scan läuft mit den übrigen. {gruende}";
        }
    }
}
