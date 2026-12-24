using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using Microsoft.Win32;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Services;

public sealed class DarstellungDienst
{
    private const string PersonalisierungSchluessel = @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize";
    private const int DwmDunkelNeu = 20;
    private const int DwmDunkelAlt = 19;
    private const uint SwpOhneGroesse = 0x0001, SwpOhneOrt = 0x0002, SwpOhneZ = 0x0004, SwpOhneAktivierung = 0x0010, SwpRahmen = 0x0020;

    private readonly GuiLog _log;
    private ResourceDictionary? _hell;
    private ResourceDictionary? _dunkel;

    public DarstellungDienst(GuiLog log)
    {
        _log = log;
    }

    public Darstellung Gewaehlt { get; private set; } = Darstellung.System;

    public bool IstDunkel { get; private set; }

    public event EventHandler? Geaendert;

    public void Anwenden(Darstellung darstellung)
    {
        Gewaehlt = darstellung;
        Aktualisieren();
    }

    public void WindowsGeaendert()
    {
        if (Gewaehlt == Darstellung.System)
        {
            Aktualisieren();
        }
    }

    private void Aktualisieren()
    {
        var dunkel = Gewaehlt switch
        {
            Darstellung.Hell => false,
            Darstellung.Dunkel => true,
            _ => WindowsIstDunkel(),
        };
        var app = Application.Current;
        if (app is null)
        {
            return;
        }
        var liste = app.Resources.MergedDictionaries;
        if (_hell is null && liste.Count > 0 && liste[0].Contains("AF.IstDunkel") && liste[0]["AF.IstDunkel"] is false)
        {
            _hell = liste[0];
        }
        var ziel = dunkel ? (_dunkel ??= Laden("Dunkel")) : (_hell ??= Laden("Hell"));
        if (liste.Count == 0)
        {
            liste.Add(ziel);
        }
        else if (!ReferenceEquals(liste[0], ziel))
        {
            liste[0] = ziel;
        }
        var geaendert = IstDunkel != dunkel;
        IstDunkel = dunkel;
        foreach (Window fenster in app.Windows)
        {
            TitelleisteSetzen(fenster);
        }
        if (geaendert)
        {
            _log.Info("Darstellung: " + (dunkel ? "dunkel" : "hell") + " (" + Gewaehlt + ").");
        }
        Geaendert?.Invoke(this, EventArgs.Empty);
    }

    private static ResourceDictionary Laden(string name) =>
        (ResourceDictionary)Application.LoadComponent(new Uri("/OnidevShield;component/Themes/" + name + ".xaml", UriKind.Relative));

    public static bool WindowsIstDunkel()
    {
        try
        {
            using var schluessel = Registry.CurrentUser.OpenSubKey(PersonalisierungSchluessel, writable: false);
            return schluessel?.GetValue("AppsUseLightTheme") is int wert && wert == 0;
        }
        catch (Exception ex) when (ex is System.Security.SecurityException or UnauthorizedAccessException or System.IO.IOException)
        {
            return false;
        }
    }

    public void TitelleisteSetzen(Window fenster)
    {
        ArgumentNullException.ThrowIfNull(fenster);
        var hwnd = new WindowInteropHelper(fenster).Handle;
        if (hwnd == IntPtr.Zero)
        {
            return;
        }
        var wert = IstDunkel ? 1 : 0;
        try
        {
            if (DwmSetWindowAttribute(hwnd, DwmDunkelNeu, ref wert, sizeof(int)) != 0)
            {
                _ = DwmSetWindowAttribute(hwnd, DwmDunkelAlt, ref wert, sizeof(int));
            }
            SetWindowPos(hwnd, IntPtr.Zero, 0, 0, 0, 0, SwpOhneGroesse | SwpOhneOrt | SwpOhneZ | SwpOhneAktivierung | SwpRahmen);
            if (fenster.IsActive)
            {
                _ = SendMessage(hwnd, 0x0086 , IntPtr.Zero, IntPtr.Zero);
                _ = SendMessage(hwnd, 0x0086, new IntPtr(1), IntPtr.Zero);
            }
        }
        catch (Exception ex) when (ex is DllNotFoundException or EntryPointNotFoundException)
        {
        }
    }

    [DllImport("dwmapi.dll", ExactSpelling = true)]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribut, ref int wert, int groesse);

    [DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetWindowPos(IntPtr hwnd, IntPtr nach, int x, int y, int cx, int cy, uint flags);

    [DllImport("user32.dll", EntryPoint = "SendMessageW", ExactSpelling = true)]
    private static extern IntPtr SendMessage(IntPtr hwnd, uint nachricht, IntPtr w, IntPtr l);
}
