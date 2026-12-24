using System.Text.Json.Nodes;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal sealed record WerkzeugErgebnis(string Inhalt, bool IstFehler)
{
    public static WerkzeugErgebnis Fehler(string meldung) =>
        new(new JsonObject
        {
            ["hinweis"] = DatenHuelle.Hinweis,
            ["daten"] = null,
            ["fehler"] = DatenHuelle.Kuerzen(UnsichtbareZeichen.SichtbarMachen(meldung), 2000),
        }.ToJsonString(DatenHuelle.AusgabeOptionen), true);

    public static WerkzeugErgebnis Daten(JsonNode? daten) => new(DatenHuelle.Verpacken(daten), false);
}
