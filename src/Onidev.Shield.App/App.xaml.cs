using System.Globalization;
using System.Windows;
using System.Windows.Markup;
using System.Windows.Threading;
using Onidev.Shield.App.Controls;
#if DEBUG
using Onidev.Shield.App.Diagnose;
#endif
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.App.ViewModels;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App;

public partial class App : Application
{
    private const string Produkt = EinstellungenViewModel.Produkt;

    private AppKontext? _kontext;
    private ShellViewModel? _shell;
    private int _fehlerDialoge;
    private bool _gestartet;
    private bool _entwicklungslauf;

    protected override async void OnStartup(StartupEventArgs e)
    {
        Startmessung.OnStartupErreicht();
        base.OnStartup(e);

        try
        {
            await StartenAsync(e.Args);
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            StartFehlgeschlagen(ex);
        }
    }

    private async Task StartenAsync(string[] argumente)
    {
        var de = Format.De;
        CultureInfo.DefaultThreadCurrentCulture = de;
        CultureInfo.DefaultThreadCurrentUICulture = de;
        CultureInfo.CurrentCulture = de;
        CultureInfo.CurrentUICulture = de;
        FrameworkElement.LanguageProperty.OverrideMetadata(typeof(FrameworkElement),
            new FrameworkPropertyMetadata(XmlLanguage.GetLanguage(de.IetfLanguageTag)));

        DispatcherUnhandledException += BeimUnbehandeltenFehler;
        AppDomain.CurrentDomain.UnhandledException += (_, a) => _kontext?.Log.Fehler("Unbehandelte Ausnahme (AppDomain).", a.ExceptionObject as Exception);
        TaskScheduler.UnobservedTaskException += (_, a) =>
        {
            _kontext?.Log.Fehler("Unbeobachtete Task-Ausnahme.", a.Exception);
            a.SetObserved();
        };

        var optionen = StartOptionen.Lesen(argumente);
        _entwicklungslauf = optionen.IstEntwicklungslauf;
        if (optionen.ScreenshotOrdner is not null)
        {
            Animationen.Aktiv = false;
        }

        _kontext = AppKontext.Erzeugen(optionen, Dispatcher);
#if DEBUG
        BindungsFehlerListener.Registrieren(_kontext.Log);
#endif
        AsyncRelayCommand.Fehlerbehandlung = FehlerZeigen;

        _kontext.GuiEinstellungen.Laden();
        _kontext.Darstellung.Anwenden(_kontext.GuiEinstellungen.Aktuell.Darstellung);
        await _kontext.Einstellungen.LadenAsync();

        var shell = new ShellViewModel(_kontext, Dispatcher);
        _shell = shell;
        var fenster = new MainWindow(shell, _kontext);
        MainWindow = fenster;

#if DEBUG
        if (optionen.IstEntwicklungslauf)
        {
            _gestartet = true;
            var code = optionen.ScreenshotOrdner is { } screenshots
                ? await ScreenshotLauf.AusfuehrenAsync(fenster, shell, _kontext, screenshots)
                : await DiagnoseLauf.AusfuehrenAsync(fenster, shell, _kontext, optionen.DiagnoseOrdner!);
            Environment.ExitCode = code;
            Shutdown(code);
            return;
        }
#endif

        fenster.Show();
        _gestartet = true;
        shell.Navigation.Zeigen(shell.Dashboard);
        if (_kontext.Einstellungen.LadeHinweis is { } hinweis)
        {
            _kontext.Toasts.Zeigen("Einstellungen", hinweis, ToastArt.Warnung);
        }
        if (_kontext.GuiEinstellungen.LadeHinweis is { } darstellung)
        {
            _kontext.Toasts.Zeigen("Darstellung", darstellung, ToastArt.Warnung);
        }
        foreach (var h in optionen.Hinweise)
        {
            _kontext.Toasts.Zeigen("Startoptionen", h, ToastArt.Warnung);
        }
        _ = LetzteBerichteLadenAsync(shell);
    }

    private async Task LetzteBerichteLadenAsync(ShellViewModel shell)
    {
        try
        {
            await shell.LetzteBerichteLadenAsync();
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            _kontext?.Log.Fehler("Gespeicherte Berichte ließen sich nicht laden.", ex);
        }
    }

    private void StartFehlgeschlagen(Exception ex)
    {
        _kontext?.Log.Fehler("Start fehlgeschlagen.", ex);
        if (_gestartet)
        {
            FehlerZeigen(ex);
            return;
        }
        if (_entwicklungslauf)
        {
            Environment.ExitCode = 1;
            Shutdown(1);
            return;
        }
        string? notLog = null;
        if (_kontext is null || _kontext.Pfade.Warnung is not null)
        {
            notLog = NotLog.Schreiben(NotLog.StandardOrdner, "Start fehlgeschlagen: " + ex, AdminInfo.IstAdmin(), out _);
        }
        var protokoll = notLog is not null ? $"Die Details stehen in {notLog}.\n\n"
            : _kontext is { Pfade.Warnung: null } k ? $"Die Details stehen im Protokoll unter {k.Pfade.LogsOrdner}.\n\n"
            : string.Empty;
        MessageBox.Show(
            $"{Produkt} konnte nicht starten.\n\n{ex.Message}\n\n{protokoll}Starte die App erneut. Tritt der Fehler wieder auf, installiere die App neu.",
            Produkt, MessageBoxButton.OK, MessageBoxImage.Error);
        Environment.ExitCode = 1;
        Shutdown(1);
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _shell?.Claude.Dispose();
        if (_kontext is { } k)
        {
            k.Engine.AllesAbbrechen(TimeSpan.FromSeconds(3), TimeSpan.FromSeconds(20));
            k.Einstellungen.SofortSpeichern();
            k.GuiEinstellungen.SofortSpeichern();
            k.Log.Info("Beendet.");
            k.Log.DisposeAsync().AsTask().Wait(TimeSpan.FromSeconds(2));
        }
        base.OnExit(e);
    }

    private void BeimUnbehandeltenFehler(object sender, DispatcherUnhandledExceptionEventArgs e)
    {
        e.Handled = true;
        if (!_gestartet)
        {
            StartFehlgeschlagen(e.Exception);
            return;
        }
        FehlerZeigen(e.Exception);
    }

    private void FehlerZeigen(Exception ex)
    {
        _kontext?.Log.Fehler("Unerwarteter Fehler.", ex);
        if (_kontext is null || _fehlerDialoge >= 3 || MainWindow is not { IsVisible: true })
        {
            return;
        }
        _fehlerDialoge++;
        _ = Dispatcher.InvokeAsync(async () =>
        {
            try
            {
                await _kontext.Dialoge.MeldenAsync("Unerwarteter Fehler",
                    "Die App läuft weiter. Die Details stehen im Protokoll. Tritt der Fehler wieder auf, starte die App neu.\n\n" + ex.Message,
                    DialogArt.Fehler, ex.ToString());
            }
            finally
            {
                _fehlerDialoge--;
            }
        });
    }
}
