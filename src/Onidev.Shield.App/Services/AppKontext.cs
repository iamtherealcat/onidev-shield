using System.IO;
using System.Reflection;
using System.Windows.Threading;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.ViewModels;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Services;

public sealed class AppKontext
{
    private AppKontext(StartOptionen optionen, AppPfade pfade, GuiLog log, bool istAdmin, Dispatcher dispatcher)
    {
        Optionen = optionen;
        Pfade = pfade;
        Log = log;
        IstAdmin = istAdmin;
        Version = VersionLesen();
        IstDemo = optionen.Mock;

        var appOrdner = AppOrdner;
        var erwartet = Path.Combine(appOrdner, EngineLocator.EngineOrdner, EngineLocator.EngineDatei);
        var fundort = optionen.Mock
            ? new EngineFundort(optionen.MockPfad is { } p && File.Exists(p) ? p : EngineLocator.MockSuchen(appOrdner), IstMock: true, erwartet)
            : EngineLocator.Finden(appOrdner, mockErlaubt: false);

        Toasts = new ToastDienst(dispatcher, log) { AutomatischSchliessen = !optionen.IstEntwicklungslauf };
        Dialoge = new DialogDienst();
        SystemZugriff = new SystemDienst(log, Toasts, Dialoge, istAdmin, gesperrt: optionen.IstEntwicklungslauf);
        var manifest = fundort.IstMock ? null : EngineManifest.AusRessource(typeof(AppKontext).Assembly);
        Engine = new EngineDienst(fundort, AppPfade.PowerShellPfad(), pfade.DatenOrdner, log, dispatcher,
            manifest, Path.Combine(appOrdner, EngineLocator.EngineOrdner), adminLauf: istAdmin);
        Einstellungen = new EinstellungenDienst(optionen.IstEntwicklungslauf ? null : pfade.EinstellungenDatei, log, dispatcher);
        GuiEinstellungen = new GuiEinstellungenDienst(
            optionen.IstEntwicklungslauf ? null : Path.Combine(pfade.BenutzerOrdner, "gui-einstellungen.json"), log, dispatcher);
        Darstellung = new DarstellungDienst(log);
        Navigation = new NavigationDienst();

        string? letzterSpeicherFehler = null;
        void SpeicherFehlerZeigen(object? sender, string text)
        {
            if (!string.Equals(text, letzterSpeicherFehler, StringComparison.Ordinal))
            {
                letzterSpeicherFehler = text;
                Toasts.Zeigen("Einstellungen nicht gespeichert", text, ToastArt.Warnung);
            }
        }
        Einstellungen.SpeicherFehler += SpeicherFehlerZeigen;
        GuiEinstellungen.SpeicherFehler += SpeicherFehlerZeigen;
        if (pfade.Warnung is { } ordnerWarnung)
        {
            log.Warnung(ordnerWarnung);
        }

        SicherheitsWarnung = AdminOrtPruefen(istAdmin, appOrdner);
        if (SicherheitsWarnung is not null)
        {
            log.Warnung(SicherheitsWarnung);
        }
        foreach (var hinweis in optionen.Hinweise)
        {
            log.Warnung(hinweis);
        }
        log.Info($"Start: Version {Version}, Admin {istAdmin}, Daten {pfade.DatenOrdner}, Engine {fundort.SkriptPfad ?? "fehlt"}{(IstDemo ? " (DEMO-DATEN)" : string.Empty)}.");
    }

    public static string AppOrdner => LangerPfad.Normalform(AppContext.BaseDirectory);

    public StartOptionen Optionen { get; }

    public AppPfade Pfade { get; }

    public GuiLog Log { get; }

    public bool IstAdmin { get; }

    public bool IstDemo { get; }

    public string Version { get; }

    public string? SicherheitsWarnung { get; }

    public EngineDienst Engine { get; }

    public DialogDienst Dialoge { get; }

    public ToastDienst Toasts { get; }

    public SystemDienst SystemZugriff { get; }

    public EinstellungenDienst Einstellungen { get; }

    public GuiEinstellungenDienst GuiEinstellungen { get; }

    public DarstellungDienst Darstellung { get; }

    public NavigationDienst Navigation { get; }

    public static AppKontext Erzeugen(StartOptionen optionen, Dispatcher dispatcher)
    {
        ArgumentNullException.ThrowIfNull(optionen);
        var istAdmin = AdminInfo.IstAdmin();
        AppPfade pfade;
        if (optionen.IstEntwicklungslauf)
        {
            var basis = Path.Combine(Path.GetTempPath(), optionen.ScreenshotOrdner is not null ? "OnidevShield-Screenshot" : "OnidevShield-Diagnose");
            pfade = new AppPfade(Path.Combine(basis, "daten"), Path.Combine(basis, "benutzer"));
            DemoBerichteEntfernen(pfade.BerichteOrdner);
            DemoBerichteEntfernen(pfade.QuarantaeneOrdner);
        }
        else if (optionen.Mock)
        {
            pfade = new AppPfade(Path.Combine(Path.GetTempPath(), "OnidevShield-Demo"));
        }
        else
        {
            pfade = AppPfade.Standard(istAdmin);
        }
        pfade.Anlegen();
        var log = new GuiLog(pfade.LogsOrdner);
        return new AppKontext(optionen, pfade, log, istAdmin, dispatcher);
    }

    private static void DemoBerichteEntfernen(string ordner)
    {
        if (!Directory.Exists(ordner) || !Path.GetFullPath(ordner).StartsWith(Path.GetFullPath(Path.GetTempPath()), StringComparison.OrdinalIgnoreCase))
        {
            return;
        }
        try
        {
            SichereAusgabe.PfadPruefen(ordner);
        }
        catch (IOException)
        {
            return;
        }
        var optionen = new EnumerationOptions
        {
            RecurseSubdirectories = true,
            AttributesToSkip = FileAttributes.ReparsePoint,
            IgnoreInaccessible = true,
        };
        foreach (var datei in Directory.EnumerateFiles(ordner, "*", optionen))
        {
            try
            {
                File.Delete(datei);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
            }
        }
    }

    private static string? AdminOrtPruefen(bool istAdmin, string appOrdner) =>
        istAdmin ? InstallationsOrt.AdminWarnung(appOrdner, InstallationsOrt.GeschuetzteOrdner()) : null;

    private static string VersionLesen()
    {
        var info = Assembly.GetExecutingAssembly().GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion;
        if (string.IsNullOrWhiteSpace(info))
        {
            return Assembly.GetExecutingAssembly().GetName().Version?.ToString(3) ?? "1.0.0";
        }
        var plus = info.IndexOf('+', StringComparison.Ordinal);
        return plus > 0 ? info[..plus] : info;
    }
}
