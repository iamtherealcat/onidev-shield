using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.App.Services;

public enum EnginePruefArt
{
    InOrdnung,
    DatenImEngineOrdner,
    Abweichung,
    KeinManifest,
}

public sealed record EnginePruefErgebnis(
    EnginePruefArt Art,
    bool Blockiert,
    string Titel,
    string Text,
    IReadOnlyList<string> Dateien,
    string? Ordner)
{
    public static EnginePruefErgebnis InOrdnung { get; } = new(EnginePruefArt.InOrdnung, false, string.Empty, string.Empty, [], null);

    public bool IstFehler => Art is EnginePruefArt.Abweichung or EnginePruefArt.KeinManifest;

    public static EnginePruefErgebnis Abweichung(string text) =>
        new(EnginePruefArt.Abweichung, true, "Engine-Dateien verändert", text, [], null);

    public static EnginePruefErgebnis KeinManifest(string text) =>
        new(EnginePruefArt.KeinManifest, true, "Engine nicht prüfbar", text, [], null);

    public static EnginePruefErgebnis AusKern(ManifestPruefung pruefung)
    {
        ArgumentNullException.ThrowIfNull(pruefung);
        if (pruefung.Fehler is { } fehler)
        {
            return Abweichung(fehler);
        }
        return pruefung.DatenDateien.Count > 0
            ? DatenImEngineOrdner(pruefung.DatenDateien, pruefung.EngineOrdner, blockiert: false)
            : InOrdnung;
    }

    public static EnginePruefErgebnis DatenImEngineOrdner(IReadOnlyList<string> dateien, string engineOrdner, bool blockiert)
    {
        ArgumentNullException.ThrowIfNull(dateien);
        var bereiche = dateien
            .Select(d => d.Replace('/', '\\').TrimStart('\\'))
            .Select(d => d.Contains('\\', StringComparison.Ordinal) ? d[..d.IndexOf('\\', StringComparison.Ordinal)] + "\\" : d)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .Order(StringComparer.OrdinalIgnoreCase)
            .ToArray();
        var menge = dateien.Count == 1 ? "liegt eine Datei" : "liegen " + Format.Anzahl(dateien.Count, "Datei", "Dateien");
        var text = $"Im Engine-Ordner {menge} mit Berichten oder Quarantäne-Daten "
                   + $"({string.Join(", ", bereiche)}). Sie stammen von einem Engine-Aufruf ohne eigenen Datenordner und gehören nicht zu den "
                   + "Programmdateien. Verschiebe diese Ordner an einen eigenen Ort, zum Beispiel in deine Dokumente. Lösch die Quarantäne-Sicherungen nicht. "
                   + (blockiert
                       ? "Bis dahin startet die Engine nicht."
                       : "Die Programmdateien der Engine sind unverändert, es wird normal gescannt.");
        return new EnginePruefErgebnis(EnginePruefArt.DatenImEngineOrdner, blockiert, "Daten im Engine-Ordner", text, dateien, engineOrdner);
    }
}
