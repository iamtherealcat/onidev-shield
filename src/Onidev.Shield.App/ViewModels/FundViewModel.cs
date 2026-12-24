using System.IO;
using System.Text;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public enum FundStatus
{
    Offen,
    Arbeitet,
    Erledigt,
    Fehlgeschlagen,
}

public sealed class FundViewModel : ObservableObject
{
    public const string DefenderKategorie = "Defender-Treffer";

    private FundStatus _status;
    private string? _berichtPfad;
    private bool _ausLaufendemScan;
    private string? _ergebnisText;

    public FundViewModel(Fund fund, string? berichtPfad, bool ausLaufendemScan, string modulAnzeige)
    {
        Fund = fund ?? throw new ArgumentNullException(nameof(fund));
        _berichtPfad = berichtPfad;
        _ausLaufendemScan = ausLaufendemScan;

        Titel = string.IsNullOrWhiteSpace(fund.Titel) ? "Ohne Titel" : fund.Titel.Trim();
        SchwereText = SchweregradHelfer.Name(fund.Schwere);
        ModulAnzeige = modulAnzeige;
        Indikatoren = fund.Indikatoren?.Where(i => !string.IsNullOrWhiteSpace(i)).Select(i => i.Trim()).ToArray() ?? [];
        DateiName = DateiNameErmitteln(fund);
        OrtKurz = DateiName is null ? KurzOrt(fund.Ort) : fund.Zeile is { } z ? $"{DateiName}:{z}" : DateiName;
        Suchtext = SuchtextBauen(fund, Indikatoren, modulAnzeige);
    }

    public Fund Fund { get; }

    public string Id => Fund.Id;

    public string Titel { get; }

    public string? Beschreibung => string.IsNullOrWhiteSpace(Fund.Beschreibung) ? null : Fund.Beschreibung.Trim();

    public string? Ort => Fund.Ort;

    public string? Wert => Fund.Wert;

    public bool HatWert => !string.IsNullOrEmpty(Fund.Wert);

    public string? Empfehlung => string.IsNullOrWhiteSpace(Fund.Empfehlung) ? null : Fund.Empfehlung.Trim();

    public Schweregrad Schwere => Fund.Schwere;

    public string SchwereText { get; }

    public Ton SchwereTon => TonFarbe.AusSchwere(Fund.Schwere);

    public string? Modul => Fund.Modul;

    public string ModulAnzeige { get; }

    public string KategorieText => string.IsNullOrWhiteSpace(Fund.Kategorie) ? ModulAnzeige : Fund.Kategorie.Trim();

    public bool IstDefenderTreffer => string.Equals(Fund.Kategorie?.Trim(), DefenderKategorie, StringComparison.OrdinalIgnoreCase);

    public IReadOnlyList<string> Indikatoren { get; }

    public bool HatIndikatoren => Indikatoren.Count > 0;

    public string? ZeileText => Fund.Zeile is { } z ? z.ToString(Format.De) : null;

    public string? DateiName { get; }

    public bool HatDatei => DateiName is not null;

    public string OrtKurz { get; }

    public string ZeitText => Fund.Zeit is { } t ? Format.Zeitpunkt(t) : "Unbekannt";

    public string? Name => string.IsNullOrWhiteSpace(Fund.Name) ? null : Fund.Name.Trim();

    public string? Sha256 => Fund.HatSha256 ? Fund.Sha256 : null;

    public bool HatSha256 => Fund.HatSha256;

    public string? SignaturText => Fund.Signatur switch
    {
        SignaturStatus.Gueltig => "Gültig",
        SignaturStatus.Ungueltig => "Ungültig",
        SignaturStatus.Fehlt => "Nicht signiert",
        SignaturStatus.Unbekannt => "Unbekannt",
        _ => null,
    };

    public Ton SignaturTon => Fund.Signatur switch
    {
        SignaturStatus.Gueltig => Ton.Ok,
        SignaturStatus.Ungueltig => Ton.Kritisch,
        SignaturStatus.Fehlt => Ton.Hoch,
        _ => Ton.Neutral,
    };

    public string? Signierer => string.IsNullOrWhiteSpace(Fund.Signierer) ? null : Fund.Signierer.Trim();

    public string? Dateityp => string.IsNullOrWhiteSpace(Fund.Dateityp) ? null : Fund.Dateityp.Trim();

    public bool HatBinaerAngaben => SignaturText is not null || Signierer is not null || Dateityp is not null;

    public bool Gekuerzt => Fund.Gekuerzt;

    public AktionTyp AktionTyp => Fund.AktionTyp;

    public bool AktionMoeglich => AktionTypHelfer.IstAusfuehrbar(Fund.AktionTyp);

    public bool IstBereinigen => Fund.AktionTyp == AktionTyp.DateiBereinigen;

    public string AktionText => IstBereinigen ? "Befehl entfernen" : "In Quarantäne verschieben";

    public string AktionKurzText => IstBereinigen ? "Befehl entfernen" : "In Quarantäne";

    public string? BerichtPfad
    {
        get => _berichtPfad;
        set
        {
            if (Setzen(ref _berichtPfad, value))
            {
                AktionsZustandMelden();
            }
        }
    }

    public bool AusLaufendemScan
    {
        get => _ausLaufendemScan;
        set
        {
            if (Setzen(ref _ausLaufendemScan, value))
            {
                AktionsZustandMelden();
            }
        }
    }

    public FundStatus Status
    {
        get => _status;
        set
        {
            if (Setzen(ref _status, value))
            {
                AktionsZustandMelden();
                MeldenAlle(nameof(StatusText), nameof(StatusTon), nameof(HatStatus), nameof(Arbeitet), nameof(Erledigt), nameof(IstOffen));
            }
        }
    }

    public bool Arbeitet => _status == FundStatus.Arbeitet;

    public bool Erledigt => _status == FundStatus.Erledigt;

    public bool IstOffen => _status is FundStatus.Offen or FundStatus.Fehlgeschlagen;

    public string? ErgebnisText
    {
        get => _ergebnisText;
        set => Setzen(ref _ergebnisText, value);
    }

    public string? StatusText => _status switch
    {
        FundStatus.Arbeitet => "Wird bearbeitet",
        FundStatus.Erledigt => IstBereinigen ? "Bereinigt" : "In Quarantäne",
        FundStatus.Fehlgeschlagen => "Fehlgeschlagen",
        _ => null,
    };

    public bool HatStatus => StatusText is not null;

    public Ton StatusTon => _status switch
    {
        FundStatus.Erledigt => Ton.Ok,
        FundStatus.Fehlgeschlagen => Ton.Kritisch,
        _ => Ton.Neutral,
    };

    public bool KannAktion => AktionMoeglich && !_ausLaufendemScan && _berichtPfad is { Length: > 0 }
                              && _status is FundStatus.Offen or FundStatus.Fehlgeschlagen;

    public string? Whitelist => Fund.IstBekannt ? Fund.Whitelist!.Trim() : null;

    public bool IstBekannt => Fund.IstBekannt;

    public string? AktionHinweis
    {
        get
        {
            if (!AktionMoeglich)
            {
                return "Für diesen Fund gibt es keine automatische Aktion. Die Empfehlung beschreibt, was du selbst tun kannst.";
            }
            if (_ausLaufendemScan)
            {
                return "Aktionen gehen erst, wenn der Scan vollständig abgeschlossen ist. Die Engine braucht dafür den Bericht.";
            }
            if (_berichtPfad is not { Length: > 0 })
            {
                return "Zu diesem Fund fehlt der Bericht. Starte den Scan noch einmal.";
            }
            return _status switch
            {
                FundStatus.Arbeitet => "Die Engine bearbeitet diesen Fund gerade.",
                FundStatus.Erledigt => IstBereinigen
                    ? "Der Befehl wurde entfernt. Du kannst die Datei über die Quarantäne wiederherstellen."
                    : "Der Fund liegt in der Quarantäne. Du kannst ihn dort wiederherstellen.",
                _ => null,
            };
        }
    }

    public string Suchtext { get; }

    public override string ToString() => SchwereText + ": " + Titel;

    private void AktionsZustandMelden() => MeldenAlle(nameof(KannAktion), nameof(AktionHinweis));

    private static string? DateiNameErmitteln(Fund fund)
    {
        var ort = fund.Ort?.Trim();
        if (string.IsNullOrEmpty(ort))
        {
            return null;
        }
        var istPfad = ort.Length > 3 && ((ort[1] == ':' && ort[2] == '\\') || ort.StartsWith(@"\\", StringComparison.Ordinal));
        if (!istPfad)
        {
            return null;
        }
        try
        {
            var name = Path.GetFileName(ort);
            return string.IsNullOrEmpty(name) || !name.Contains('.', StringComparison.Ordinal) ? null : name;
        }
        catch (ArgumentException)
        {
            return null;
        }
    }

    private static string KurzOrt(string? ort)
    {
        if (string.IsNullOrWhiteSpace(ort))
        {
            return "Ohne Ort";
        }
        ort = ort.Trim();
        if (ort.Length <= 56)
        {
            return ort;
        }
        var letzter = ort.LastIndexOf('\\');
        return letzter > 0 && ort.Length - letzter < 48 ? "…" + ort[letzter..] : "…" + ort[^48..];
    }

    private static string SuchtextBauen(Fund f, IReadOnlyList<string> indikatoren, string modulAnzeige)
    {
        var sb = new StringBuilder(256);
        sb.Append(f.Titel).Append('\n').Append(f.Ort).Append('\n').Append(f.Wert).Append('\n')
          .Append(f.Kategorie).Append('\n').Append(f.Modul).Append('\n').Append(modulAnzeige).Append('\n')
          .Append(f.Id).Append('\n').Append(f.Name).Append('\n').Append(f.Signierer).Append('\n').Append(f.Sha256).Append('\n')
          .Append(SchweregradHelfer.Name(f.Schwere));
        foreach (var i in indikatoren)
        {
            sb.Append('\n').Append(i);
        }
        return sb.ToString().ToLower(Format.De);
    }
}
