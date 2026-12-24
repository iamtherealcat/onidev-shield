using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public enum LogArt
{
    Info,
    Warnung,
    Fehler,
    Text,
    Stderr,
    Gui,
    Fund,
    Fortschritt,
}

public sealed class LogZeile
{
    public LogZeile(LogArt art, string text, DateTime? zeit = null)
    {
        Art = art;
        Text = text ?? string.Empty;
        Zeit = Format.Uhrzeit(zeit ?? DateTime.Now);
        Anzeige = Zeit + "  " + Text;
    }

    public LogArt Art { get; }

    public string Text { get; }

    public string Zeit { get; }

    public string Anzeige { get; }

    public Ton Ton => Art switch
    {
        LogArt.Warnung => Ton.Hoch,
        LogArt.Fehler or LogArt.Stderr => Ton.Kritisch,
        _ => Ton.Neutral,
    };

    public static LogArt Aus(LogStufe stufe) => stufe switch
    {
        LogStufe.Warnung => LogArt.Warnung,
        LogStufe.Fehler => LogArt.Fehler,
        _ => LogArt.Info,
    };

    public override string ToString() => Anzeige;
}

public sealed class LogViewModel : ObservableObject
{
    public const int Kapazitaet = 5000;

    public SammelListe<LogZeile> Zeilen { get; } = new(Kapazitaet, Kapazitaet / 10) { EinzelnBis = 12 };

    public long ZeilenGesamt { get; private set; }

    public void Hinzufuegen(LogArt art, string text) => Hinzufuegen(new LogZeile(art, text));

    public void Hinzufuegen(LogZeile zeile)
    {
        Zeilen.Hinzufuegen(zeile);
        ZeilenGesamt++;
    }

    public void Hinzufuegen(IReadOnlyList<LogZeile> zeilen)
    {
        if (zeilen.Count == 0)
        {
            return;
        }
        Zeilen.HinzufuegenAlle(zeilen);
        ZeilenGesamt += zeilen.Count;
    }

    public void Leeren()
    {
        Zeilen.Leeren();
        ZeilenGesamt = 0;
    }

    public string AlsText() => string.Join(Environment.NewLine, Zeilen.Select(z => z.ToString()));
}
