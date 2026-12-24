using System.Net.Http;
using System.Net.Sockets;
using System.Text.Json;
using Anthropic.Exceptions;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Gespraech;

internal enum FehlerArt
{
    Unbekannt,
    KeinSchluessel,
    NichtVerfuegbar,
    SchluesselUngueltig,
    KeineBerechtigung,
    NichtGefunden,
    AnfrageUngueltig,
    ZuGross,
    ZuVieleAnfragen,
    Ueberlastet,
    KeineVerbindung,
    Zeitueberschreitung,
    ZuVieleSchritte,
    BudgetErschoepft,
    AntwortAbgebrochen,
    Abrechnung,
}

internal sealed class AssistentTransportFehler : Exception
{
    public AssistentTransportFehler()
    {
    }

    public AssistentTransportFehler(string message)
        : base(Geheimnisfilter.Schwaerzen(message))
    {
        EigeneMeldung = true;
    }

    public AssistentTransportFehler(string message, Exception innerException)
        : base(Geheimnisfilter.Schwaerzen(message), innerException)
    {
        EigeneMeldung = true;
    }

    public AssistentTransportFehler(FehlerArt art, string? detail = null, Exception? innere = null)
        : base(Geheimnisfilter.Schwaerzen(detail ?? FehlerAbbildung.Text(art)), innere)
    {
        Art = art;
        EigeneMeldung = detail is not null;
    }

    public FehlerArt Art { get; } = FehlerArt.Unbekannt;

    public bool EigeneMeldung { get; }
}

internal static class FehlerAbbildung
{
    public static FehlerArt AusStatusCode(int status) => status switch
    {
        400 => FehlerArt.AnfrageUngueltig,
        401 => FehlerArt.SchluesselUngueltig,
        402 => FehlerArt.Abrechnung,
        403 => FehlerArt.KeineBerechtigung,
        404 => FehlerArt.NichtGefunden,
        408 => FehlerArt.Zeitueberschreitung,
        413 => FehlerArt.ZuGross,
        429 => FehlerArt.ZuVieleAnfragen,
        504 => FehlerArt.Zeitueberschreitung,
        529 => FehlerArt.Ueberlastet,
        >= 500 and <= 599 => FehlerArt.Ueberlastet,
        _ => FehlerArt.Unbekannt,
    };

    public static FehlerArt AusAusnahme(Exception ex)
    {
        ArgumentNullException.ThrowIfNull(ex);
        for (var e = ex; e is not null; e = e.InnerException)
        {
            switch (e)
            {
                case AssistentTransportFehler t:
                    return t.Art;
                case AnthropicBadRequestException:
                    return FehlerArt.AnfrageUngueltig;
                case AnthropicUnauthorizedException:
                    return FehlerArt.SchluesselUngueltig;
                case AnthropicPaymentRequiredException:
                    return FehlerArt.Abrechnung;
                case AnthropicForbiddenException:
                    return FehlerArt.KeineBerechtigung;
                case AnthropicNotFoundException:
                    return FehlerArt.NichtGefunden;
                case AnthropicContentTooLargeException:
                    return FehlerArt.ZuGross;
                case AnthropicRateLimitException:
                    return FehlerArt.ZuVieleAnfragen;
                case AnthropicRequestTimeoutException or AnthropicGatewayTimeoutException:
                    return FehlerArt.Zeitueberschreitung;
                case AnthropicOverloadedException or AnthropicServiceUnavailableException:
                    return FehlerArt.Ueberlastet;
                case AnthropicApiException api:
                    var art = AusStatusCode((int)api.StatusCode);
                    return art != FehlerArt.Unbekannt ? art : AusFehlerTyp(api);
                case AnthropicServiceException dienst:
                    return AusFehlerTyp(dienst);
                case AnthropicIOException:
                    return FehlerArt.KeineVerbindung;
                case AnthropicInvalidDataException:
                    return FehlerArt.AntwortAbgebrochen;
                case HttpRequestException { StatusCode: { } status }:
                    return AusStatusCode((int)status);
                case SocketException:
                    return FehlerArt.KeineVerbindung;
                case TimeoutException:
                    return FehlerArt.Zeitueberschreitung;
                case HttpRequestException or HttpIOException:
                    return FehlerArt.KeineVerbindung;
            }
        }
        return FehlerArt.Unbekannt;
    }

    public static string Meldung(Exception ex, AssistentModell? modell = null)
    {
        ArgumentNullException.ThrowIfNull(ex);
        if (ex is AssistentTransportFehler { EigeneMeldung: true } eigen)
        {
            return eigen.Message;
        }
        var art = AusAusnahme(ex);
        var text = Text(art, modell);
        if (art is FehlerArt.AnfrageUngueltig or FehlerArt.Abrechnung or FehlerArt.KeineBerechtigung or FehlerArt.NichtGefunden
                or FehlerArt.ZuGross or FehlerArt.ZuVieleAnfragen
            && AnthropicGrund(ex) is { } grund)
        {
            text += " Anthropic meldet: „" + grund + "“.";
        }
        return text;
    }

    private static FehlerArt AusFehlerTyp(AnthropicServiceException dienst) => FehlerTyp(dienst) switch
    {
        "invalid_request_error" => FehlerArt.AnfrageUngueltig,
        "authentication_error" => FehlerArt.SchluesselUngueltig,
        "billing_error" => FehlerArt.Abrechnung,
        "permission_error" => FehlerArt.KeineBerechtigung,
        "not_found_error" => FehlerArt.NichtGefunden,
        "request_too_large" => FehlerArt.ZuGross,
        "rate_limit_error" => FehlerArt.ZuVieleAnfragen,
        "timeout_error" => FehlerArt.Zeitueberschreitung,
        "api_error" or "overloaded_error" => FehlerArt.Ueberlastet,
        _ => FehlerArt.Unbekannt,
    };

    private static string? FehlerTyp(AnthropicServiceException dienst)
    {
        try
        {
            return dienst.Type?.Raw();
        }
        catch (Exception ex) when (ex is AnthropicException or InvalidOperationException or KeyNotFoundException or JsonException)
        {
            return null;
        }
    }

    private static string? AnthropicGrund(Exception ex)
    {
        for (var e = ex; e is not null; e = e.InnerException)
        {
            if (e is not AnthropicServiceException dienst)
            {
                continue;
            }
            string? text;
            try
            {
                text = dienst.ApiMessage;
            }
            catch (Exception lesen) when (lesen is AnthropicException or InvalidOperationException or KeyNotFoundException or JsonException)
            {
                text = null;
            }
            if (string.IsNullOrWhiteSpace(text))
            {
                return null;
            }
            var sichtbar = UnsichtbareZeichen.SichtbarMachen(text.Trim()).Replace('\n', ' ').Replace('\t', ' ');
            if (sichtbar.Length > 300)
            {
                sichtbar = sichtbar[..(char.IsHighSurrogate(sichtbar[299]) ? 299 : 300)] + "…";
            }
            return Geheimnisfilter.Schwaerzen(sichtbar);
        }
        return null;
    }

    public static string Text(FehlerArt art, AssistentModell? modell = null) => art switch
    {
        FehlerArt.KeinSchluessel => "Es ist noch kein Schlüssel eingetragen. Trag deinen Anthropic-Schlüssel ein, dann kannst du fragen.",
        FehlerArt.NichtVerfuegbar => "Die Verbindung zu Claude ist gerade nicht verfügbar.",
        FehlerArt.SchluesselUngueltig => "Der Schlüssel ist ungültig. Öffne „Schlüssel verwalten“, prüf ihn auf der Schlüssel-Seite von Anthropic und trag ihn neu ein.",
        FehlerArt.KeineBerechtigung => "Keine Berechtigung: Dein Schlüssel darf diese Anfrage nicht stellen, oder das Modell ist für dein Konto nicht freigeschaltet.",
        FehlerArt.NichtGefunden => "Das gewählte Modell ist für dein Konto nicht verfügbar oder Anthropic kennt es nicht (Fehler 404).",
        FehlerArt.AnfrageUngueltig => "Anthropic hat die Anfrage als ungültig abgelehnt (Fehler 400)."
            + (modell == AssistentModelle.Fable
                ? " Claude Fable 5.2 setzt eine Datenaufbewahrung von 30 Tagen voraus. Erlaubt dein Konto das nicht, nimm Claude Opus 5.5."
                : ""),
        FehlerArt.ZuGross => "Die Anfrage ist zu groß. Starte ein neues Gespräch.",
        FehlerArt.ZuVieleAnfragen => "Zu viele Anfragen. Warte einen Moment und versuch es dann noch einmal.",
        FehlerArt.Ueberlastet => "Anthropic ist gerade überlastet. Versuch es in ein paar Minuten noch einmal.",
        FehlerArt.KeineVerbindung => "Keine Verbindung zu Anthropic. Prüf deine Internetverbindung.",
        FehlerArt.Zeitueberschreitung => "Anthropic hat nicht rechtzeitig geantwortet. Versuch es noch einmal.",
        FehlerArt.ZuVieleSchritte => "Claude hat zu viele Werkzeugschritte gebraucht. Stell die Frage enger.",
        FehlerArt.BudgetErschoepft => "Die Antwort hat die Längengrenze erreicht und ist unvollständig. Stell die Frage enger.",
        FehlerArt.AntwortAbgebrochen => "Die Antwort wurde unterbrochen.",
        FehlerArt.Abrechnung => "Anthropic meldet ein Problem mit der Abrechnung (Fehler 402). Prüf Guthaben und Zahlungsdaten deines Anthropic-Kontos.",
        _ => "Bei der Anfrage an Anthropic ist ein unerwarteter Fehler aufgetreten.",
    };

    public static string AblehnungsText(string? kategorie)
    {
        var k = kategorie?.Trim();
        if (string.IsNullOrEmpty(k))
        {
            return "Claude hat diese Anfrage abgelehnt (Kategorie ohne Angabe).";
        }
        var sichtbar = UnsichtbareZeichen.SichtbarMachen(k);
        if (sichtbar.Length > 40)
        {
            sichtbar = sichtbar[..(char.IsHighSurrogate(sichtbar[39]) ? 39 : 40)] + "…";
        }
        var bedeutung = k switch
        {
            "cyber" => "Cybersicherheit",
            "bio" => "biologische Risiken",
            "general_harms" => "allgemeine Schäden",
            "reasoning_extraction" => "Auslesen des Denkvorgangs",
            _ => null,
        };
        return bedeutung is null
            ? $"Claude hat diese Anfrage abgelehnt (Kategorie „{sichtbar}“)."
            : $"Claude hat diese Anfrage abgelehnt (Kategorie „{sichtbar}“: {bedeutung}).";
    }
}
