namespace Onidev.Shield.Core.Modelle;

public enum EngineModus
{
    Scan,
    ProjektScan,
    Status,
    Vorschau,
    Quarantaene,
    QuarantaeneListe,
    Wiederherstellen,
    KomplettScan,
}

public enum SignaturStatus
{
    Unbekannt,
    Gueltig,
    Ungueltig,
    Fehlt,
}

public enum AktionTyp
{
    Keine,
    RegistryWert,
    RegistrySchluessel,
    Datei,
    GeplanteAufgabe,
    Dienst,
    DateiBereinigen,
    Unbekannt,
}

public enum ModulStatus
{
    Wartet,
    Laeuft,
    Fertig,
    Fehler,
}

public enum LogStufe
{
    Info,
    Warnung,
    Fehler,
}

public enum AktionErgebnis
{
    Ok,
    Fehler,
    Uebersprungen,
    Unbekannt,
}

public static class AktionTypHelfer
{
    private static readonly AktionTyp[] Benannte =
    [
        AktionTyp.Keine, AktionTyp.RegistryWert, AktionTyp.RegistrySchluessel, AktionTyp.Datei, AktionTyp.GeplanteAufgabe,
        AktionTyp.Dienst, AktionTyp.DateiBereinigen, AktionTyp.Unbekannt,
    ];

    public static AktionTyp Parse(string? text)
    {
        var t = text.AsSpan().Trim();
        if (t.IsEmpty)
        {
            return AktionTyp.Keine;
        }
        foreach (var typ in Benannte)
        {
            if (t.Equals(typ.ToString(), StringComparison.OrdinalIgnoreCase))
            {
                return typ;
            }
        }
        return AktionTyp.Unbekannt;
    }

    public static bool IstAusfuehrbar(AktionTyp typ) => typ != AktionTyp.Keine;

    public static string Anzeige(AktionTyp typ) => typ switch
    {
        AktionTyp.RegistryWert => "Registry-Wert",
        AktionTyp.RegistrySchluessel => "Registry-Schlüssel",
        AktionTyp.Datei => "Datei",
        AktionTyp.GeplanteAufgabe => "Geplante Aufgabe",
        AktionTyp.Dienst => "Dienst",
        AktionTyp.DateiBereinigen => "Datei bereinigen",
        AktionTyp.Keine => "Keine Aktion",
        _ => "Sonstige Aktion",
    };
}

public static class StatusTextHelfer
{
    public static ModulStatus ModulStatusLesen(string? text)
    {
        var t = text.AsSpan().Trim();
        if (t.Equals("laeuft", StringComparison.OrdinalIgnoreCase) || t.Equals("läuft", StringComparison.OrdinalIgnoreCase))
        {
            return ModulStatus.Laeuft;
        }
        if (t.Equals("fertig", StringComparison.OrdinalIgnoreCase))
        {
            return ModulStatus.Fertig;
        }
        if (t.Equals("fehler", StringComparison.OrdinalIgnoreCase))
        {
            return ModulStatus.Fehler;
        }
        return ModulStatus.Wartet;
    }

    public static LogStufe LogStufeLesen(string? text)
    {
        var t = text.AsSpan().Trim();
        if (t.Equals("warnung", StringComparison.OrdinalIgnoreCase) || t.Equals("warning", StringComparison.OrdinalIgnoreCase))
        {
            return LogStufe.Warnung;
        }
        if (t.Equals("fehler", StringComparison.OrdinalIgnoreCase) || t.Equals("error", StringComparison.OrdinalIgnoreCase))
        {
            return LogStufe.Fehler;
        }
        return LogStufe.Info;
    }

    public static AktionErgebnis AktionErgebnisLesen(string? text)
    {
        var t = text.AsSpan().Trim();
        if (t.Equals("ok", StringComparison.OrdinalIgnoreCase))
        {
            return AktionErgebnis.Ok;
        }
        if (t.Equals("fehler", StringComparison.OrdinalIgnoreCase))
        {
            return AktionErgebnis.Fehler;
        }
        if (t.Equals("uebersprungen", StringComparison.OrdinalIgnoreCase) || t.Equals("übersprungen", StringComparison.OrdinalIgnoreCase))
        {
            return AktionErgebnis.Uebersprungen;
        }
        return AktionErgebnis.Unbekannt;
    }

    public static SignaturStatus? SignaturLesen(string? text)
    {
        var t = text.AsSpan().Trim();
        if (t.IsEmpty)
        {
            return null;
        }
        if (t.Equals("gueltig", StringComparison.OrdinalIgnoreCase) || t.Equals("gültig", StringComparison.OrdinalIgnoreCase))
        {
            return SignaturStatus.Gueltig;
        }
        if (t.Equals("ungueltig", StringComparison.OrdinalIgnoreCase) || t.Equals("ungültig", StringComparison.OrdinalIgnoreCase))
        {
            return SignaturStatus.Ungueltig;
        }
        if (t.Equals("fehlt", StringComparison.OrdinalIgnoreCase))
        {
            return SignaturStatus.Fehlt;
        }
        return SignaturStatus.Unbekannt;
    }
}
