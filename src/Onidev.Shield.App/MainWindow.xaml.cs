using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Services;
using Onidev.Shield.App.ViewModels;

namespace Onidev.Shield.App;

public partial class MainWindow : Window
{
    private const int WmSettingChange = 0x001A;

    private readonly ShellViewModel _shell;
    private readonly AppKontext _kontext;
    private bool _schliessenBestaetigt;
    private bool _rueckfrageOffen;

    public MainWindow(ShellViewModel shell, AppKontext kontext)
    {
        _shell = shell;
        _kontext = kontext;
        InitializeComponent();
        DataContext = shell;
        ContentRendered += (_, _) =>
        {
            Startmessung.ErsterFrameErreicht();
            kontext.Log.Info($"Erster Frame {Startmessung.ErsterFrameMs?.ToString("0", Format.De) ?? "?"} ms nach Prozessstart (OnStartup nach {Startmessung.BisOnStartupMs?.ToString("0", Format.De) ?? "?"} ms).");
        };
        kontext.Dialoge.Geoeffnet += (_, _) => Dispatcher.BeginInvoke(DialogFokussieren, DispatcherPriority.Loaded);
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        _kontext.Darstellung.TitelleisteSetzen(this);
        if (PresentationSource.FromVisual(this) is HwndSource quelle)
        {
            quelle.AddHook(Fensternachricht);
        }
    }

    private IntPtr Fensternachricht(IntPtr hwnd, int nachricht, IntPtr wParam, IntPtr lParam, ref bool behandelt)
    {
        if (nachricht == WmSettingChange && lParam != IntPtr.Zero
            && string.Equals(Marshal.PtrToStringUni(lParam), "ImmersiveColorSet", StringComparison.Ordinal))
        {
            Dispatcher.BeginInvoke(_kontext.Darstellung.WindowsGeaendert, DispatcherPriority.Background);
        }
        return IntPtr.Zero;
    }

    protected override void OnPreviewKeyDown(KeyEventArgs e)
    {
        ArgumentNullException.ThrowIfNull(e);
        var strg = (Keyboard.Modifiers & ModifierKeys.Control) != 0;
        var taste = e.Key == Key.System ? e.SystemKey : e.Key;
        if (strg && taste == Key.F12)
        {
            _shell.DevOverlay.Sichtbar = !_shell.DevOverlay.Sichtbar;
            e.Handled = true;
        }
        else if (_kontext.Dialoge.Offen)
        {
            if (taste == Key.Escape)
            {
                _kontext.Dialoge.AktuellenSchliessen(false);
                e.Handled = true;
            }
            else if (strg && taste is >= Key.D1 and <= Key.D6 or >= Key.NumPad1 and <= Key.NumPad6)
            {
                e.Handled = true;
            }
        }
        else if (strg && taste is >= Key.D1 and <= Key.D6)
        {
            _shell.SeiteZeigen(taste - Key.D1);
            e.Handled = true;
        }
        else if (strg && taste is >= Key.NumPad1 and <= Key.NumPad6)
        {
            _shell.SeiteZeigen(taste - Key.NumPad1);
            e.Handled = true;
        }
        base.OnPreviewKeyDown(e);
    }

    protected override void OnClosing(CancelEventArgs e)
    {
        ArgumentNullException.ThrowIfNull(e);
        var beschaeftigt = _kontext.Engine.ScanLaeuft || _kontext.Engine.AenderungLaeuft;
        if (!_schliessenBestaetigt && beschaeftigt && IsVisible && !_kontext.SystemZugriff.NeustartLaeuft)
        {
            e.Cancel = true;
            if (!_rueckfrageOffen)
            {
                _ = RueckfrageUndSchliessenAsync();
            }
            return;
        }
        base.OnClosing(e);
    }

    private async Task RueckfrageUndSchliessenAsync()
    {
        _rueckfrageOffen = true;
        try
        {
            if (await _shell.BeendenVorbereitenAsync(neustart: false))
            {
                _schliessenBestaetigt = true;
                Close();
            }
        }
        finally
        {
            _rueckfrageOffen = false;
        }
    }

    private void DialogFokussieren()
    {
        var knopf = Suchen<Button>(DialogEbene, b => b.Name == "abbrechen" && b.IsVisible) ?? Suchen<Button>(DialogEbene, b => b.IsVisible);
        knopf?.Focus();
    }

    private static T? Suchen<T>(DependencyObject wurzel, Func<T, bool> bedingung)
        where T : DependencyObject
    {
        for (var i = 0; i < VisualTreeHelper.GetChildrenCount(wurzel); i++)
        {
            var kind = VisualTreeHelper.GetChild(wurzel, i);
            if (kind is T t && bedingung(t))
            {
                return t;
            }
            if (Suchen(kind, bedingung) is { } treffer)
            {
                return treffer;
            }
        }
        return null;
    }
}
