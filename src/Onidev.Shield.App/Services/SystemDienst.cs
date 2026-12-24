using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using Onidev.Shield.App.ViewModels;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Services;

public sealed class SystemDienst
{
    private const int FehlerAbgebrochen = 1223;

    private static readonly Guid DownloadsId = new("374DE290-123F-4565-9164-39C4925E467B");

    private readonly GuiLog _log;
    private readonly ToastDienst _toasts;
    private readonly DialogDienst _dialoge;
    private readonly AussenStart _aussen;

    public SystemDienst(GuiLog log, ToastDienst toasts, DialogDienst dialoge, bool istAdmin, bool gesperrt)
    {
        _log = log;
        _toasts = toasts;
        _dialoge = dialoge;
        _aussen = new AussenStart(new ProzessStarter(), istAdmin);
        IstAdmin = istAdmin;
        Gesperrt = gesperrt;
    }

    public bool Gesperrt { get; }

    public bool IstAdmin { get; }

    public bool NeustartLaeuft { get; private set; }

    public bool LinkOeffnen(string adresse) =>
        AussenStart.AdresseAblehnen(adresse, out var uri) is { } grund
            ? Ablehnen("Adresse", adresse, grund)
            : Starten(uri!.AbsoluteUri, "die Adresse", adresse);

    public bool LinkOeffnen(Uri adresse)
    {
        ArgumentNullException.ThrowIfNull(adresse);
        return LinkOeffnen(adresse.OriginalString);
    }

    public bool DateiOeffnen(string datei)
    {
        if (string.IsNullOrWhiteSpace(datei))
        {
            return false;
        }
        if (AussenStart.DateiAblehnen(datei) is { } grund)
        {
            return Ablehnen("Datei", datei, grund);
        }
        if (!File.Exists(datei))
        {
            _toasts.Zeigen("Datei nicht gefunden", datei, ToastArt.Warnung);
            return false;
        }
        return Starten(Path.GetFullPath(datei), "die Datei", datei);
    }

    public bool OrdnerOeffnen(string ordner)
    {
        if (string.IsNullOrWhiteSpace(ordner))
        {
            return false;
        }
        if (AussenStart.OrtAblehnen(ordner) is { } grund)
        {
            return Ablehnen("Ordner", ordner, grund);
        }
        if (!Directory.Exists(ordner))
        {
            _toasts.Zeigen("Ordner noch nicht vorhanden", "Die Engine legt ihn beim ersten Scan an: " + ordner, ToastArt.Info);
            return false;
        }
        return Starten(Path.GetFullPath(ordner), "den Ordner", ordner);
    }

    public bool InExplorerZeigen(string datei)
    {
        if (string.IsNullOrWhiteSpace(datei))
        {
            return false;
        }
        if (AussenStart.OrtAblehnen(datei) is { } grund)
        {
            return Ablehnen("Ort", datei, grund);
        }
        if (!File.Exists(datei) && !Directory.Exists(datei))
        {
            _toasts.Zeigen("Nicht gefunden", datei, ToastArt.Warnung);
            return false;
        }
        if (GesperrtMelden("Im Explorer zeigen: " + datei))
        {
            return false;
        }
        var explorer = Path.Combine(AppPfade.WindowsOrdner(), "explorer.exe");
        return Auswerten(_aussen.ImExplorerZeigen(explorer, Path.GetFullPath(datei)), "den Ort", datei);
    }

    public bool Kopieren(string? text, string was = "Text")
    {
        if (string.IsNullOrEmpty(text))
        {
            return false;
        }
        if (GesperrtMelden("Kopieren: " + was))
        {
            return false;
        }
        for (var versuch = 0; versuch < 5; versuch++)
        {
            try
            {
                Clipboard.SetDataObject(text, copy: true);
                _toasts.Zeigen("Kopiert", was + " ist in der Zwischenablage.", ToastArt.Erfolg, TimeSpan.FromSeconds(2.5));
                return true;
            }
            catch (ExternalException)
            {
                Thread.Sleep(40);
            }
        }
        _toasts.Zeigen("Kopieren nicht möglich", "Die Zwischenablage ist gerade belegt. Versuch es gleich noch einmal.", ToastArt.Warnung);
        return false;
    }

    public bool AlsAdminNeuStarten()
    {
        if (GesperrtMelden("Als Administrator neu starten"))
        {
            return false;
        }
        var exe = Environment.ProcessPath;
        if (string.IsNullOrEmpty(exe))
        {
            _toasts.Zeigen("Neustart nicht möglich", "Der Pfad der App ist unbekannt.", ToastArt.Fehler);
            return false;
        }
        try
        {
            using var _ = Process.Start(new ProcessStartInfo(exe)
            {
                UseShellExecute = true,
                Verb = "runas",
                WorkingDirectory = AppKontext.AppOrdner,
            });
            _log.Info("Neustart mit Administratorrechten angefordert.");
            NeustartLaeuft = true;
            Application.Current?.Shutdown();
            return true;
        }
        catch (Win32Exception ex) when (ex.NativeErrorCode == FehlerAbgebrochen)
        {
            _toasts.Zeigen("Neustart abgebrochen", "Die Windows-Abfrage wurde abgelehnt. Die App läuft ohne Administratorrechte weiter.", ToastArt.Info);
            return false;
        }
        catch (Exception ex) when (ex is Win32Exception or InvalidOperationException)
        {
            _log.Warnung("Neustart als Administrator fehlgeschlagen: " + ex.Message);
            _toasts.Zeigen("Neustart nicht möglich", ex.Message, ToastArt.Fehler);
            return false;
        }
    }

    private bool Starten(string ziel, string was, string anzeige)
    {
        if (GesperrtMelden("Öffnen: " + anzeige))
        {
            return false;
        }
        return Auswerten(_aussen.Oeffnen(ziel), was, anzeige);
    }

    private bool Auswerten(AussenErgebnis ergebnis, string was, string anzeige)
    {
        if (ergebnis.Geoeffnet)
        {
            if (ergebnis.Weg == AussenWeg.DesktopShell)
            {
                _log.Info("Ohne Adminrechte geöffnet: " + anzeige);
            }
            return true;
        }
        if (ergebnis.Weg == AussenWeg.DesktopShell)
        {
            _log.Warnung($"Öffnen ohne Adminrechte nicht möglich, nichts gestartet: {anzeige} ({ergebnis.Fehler})");
            _ = FehlerZeigenAsync(was, anzeige, "Die App läuft mit Administratorrechten und öffnet deshalb nichts selbst. "
                                                 + ergebnis.Fehler);
            return false;
        }
        _log.Warnung($"Konnte nicht geöffnet werden: {anzeige} ({ergebnis.Fehler})");
        _ = FehlerZeigenAsync(was, anzeige, ergebnis.Fehler);
        return false;
    }

    private bool Ablehnen(string art, string ziel, string grund)
    {
        _log.Warnung($"Nicht geöffnet ({art}): {ziel}. {grund}");
        _toasts.Zeigen("Nicht geöffnet", grund, ToastArt.Warnung);
        return false;
    }

    private async Task FehlerZeigenAsync(string was, string pfad, string? grund)
    {
        var text = $"Windows konnte {was} nicht öffnen."
                   + (string.IsNullOrWhiteSpace(grund) ? string.Empty : " " + grund.Trim())
                   + " Du kannst den Pfad kopieren und selbst öffnen.";
        var dialog = new DialogViewModel
        {
            Titel = "Öffnen nicht möglich",
            Text = text,
            OrtTitel = "Pfad",
            Ort = pfad,
            BestaetigenText = "Pfad kopieren",
            AbbrechenText = "Schließen",
            Art = DialogArt.Warnung,
        };
        if (await _dialoge.ZeigenAsync(dialog))
        {
            Kopieren(pfad, "Der Pfad");
        }
    }

    private bool GesperrtMelden(string was)
    {
        if (!Gesperrt)
        {
            return false;
        }
        _log.Info("Entwicklungslauf, gesperrt: " + was);
        return true;
    }

    public static string DownloadsOrdner()
    {
        try
        {
            if (SHGetKnownFolderPath(DownloadsId, 0, IntPtr.Zero, out var pfadZeiger) == 0)
            {
                try
                {
                    var pfad = Marshal.PtrToStringUni(pfadZeiger);
                    if (!string.IsNullOrWhiteSpace(pfad))
                    {
                        return pfad;
                    }
                }
                finally
                {
                    Marshal.FreeCoTaskMem(pfadZeiger);
                }
            }
        }
        catch (Exception ex) when (ex is DllNotFoundException or EntryPointNotFoundException or COMException)
        {
        }
        return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads");
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int SHGetKnownFolderPath([MarshalAs(UnmanagedType.LPStruct)] Guid rfid, uint dwFlags, IntPtr hToken, out IntPtr ppszPath);

    private sealed class ProzessStarter : IAussenStarter
    {
        public void ShellOeffnen(string ziel)
        {
            using var _ = Process.Start(new ProcessStartInfo(ziel) { UseShellExecute = true });
        }

        public void ProgrammStarten(string programm, IReadOnlyList<string> argumente)
        {
            var info = new ProcessStartInfo(programm) { UseShellExecute = false };
            foreach (var a in argumente)
            {
                info.ArgumentList.Add(a);
            }
            using var _ = Process.Start(info);
        }

        public bool UeberDesktopShell(string ziel, string? argumente, out string? fehler) =>
            OhneAdminrechte.Ausfuehren(ziel, argumente, out fehler);
    }
}
