using System.Diagnostics;
using System.Globalization;
using System.Text;
using Microsoft.Win32;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Engine;

public static class EngineArgumente
{
    public const char ListenTrenner = '|';

    internal const string KurzerOrdner = @"C:\Program Files\ONIDEV\Shield";

    public static IReadOnlyList<string> Erzeugen(string skriptPfad, string datenOrdner, EngineAuftrag auftrag)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(skriptPfad);
        ArgumentException.ThrowIfNullOrWhiteSpace(datenOrdner);
        ArgumentNullException.ThrowIfNull(auftrag);
        if (Infrastruktur.PfadPruefung.NetzwerkGrund(skriptPfad) is { } skriptNetz)
        {
            throw new ArgumentException($"Die Engine liegt im Netzwerk und wird nicht gestartet: {skriptNetz}.");
        }
        if (Infrastruktur.PfadPruefung.NetzwerkGrund(datenOrdner) is { } datenNetz)
        {
            throw new ArgumentException($"Der Datenordner liegt im Netzwerk und wird nicht verwendet: {datenNetz}.");
        }
        if (EnginePfadFehler(skriptPfad) is { } zuLang)
        {
            throw new ArgumentException(zuLang);
        }
        if (DatenOrdnerFehler(datenOrdner) is { } datenZuLang)
        {
            throw new ArgumentException(datenZuLang);
        }
        if (auftrag.OhneProjekte && auftrag.Modus != EngineModus.Scan)
        {
            throw new ArgumentException("-OhneProjekte gibt es nur im Modus Scan.");
        }
        if (auftrag.MitDefender && auftrag.Modus != EngineModus.KomplettScan)
        {
            throw new ArgumentException("-MitDefender gibt es nur im Modus KomplettScan.");
        }

        var args = new List<string>(20)
        {
            "-NoProfile",
            "-NonInteractive",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
            PfadNormalisieren(skriptPfad),
            "-Ausgabe",
            "JsonStream",
            "-DatenOrdner",
            PfadNormalisieren(datenOrdner),
            "-Modus",
            auftrag.Modus.ToString(),
        };

        switch (auftrag.Modus)
        {
            case EngineModus.Scan:
                {
                    var pfade = PfadListe(auftrag.ProjektPfade);
                    if (auftrag.OhneProjekte)
                    {
                        if (pfade.Length > 0)
                        {
                            throw new ArgumentException(
                                "-OhneProjekte (\"Projektordner einbeziehen\" aus) und -ProjektPfade schließen sich aus.");
                        }
                        args.Add("-OhneProjekte");
                    }
                    else if (pfade.Length > 0)
                    {
                        args.Add("-ProjektPfade");
                        args.Add(pfade);
                    }
                }
                if (auftrag.Tage is { } tage)
                {
                    if (tage < 1)
                    {
                        throw new ArgumentOutOfRangeException(nameof(auftrag), "Tage muss mindestens 1 sein.");
                    }
                    args.Add("-Tage");
                    args.Add(tage.ToString(CultureInfo.InvariantCulture));
                }
                if (auftrag.Schnell)
                {
                    args.Add("-Schnell");
                }
                break;

            case EngineModus.ProjektScan:
                {
                    var pfade = PfadListe(auftrag.ProjektPfade);
                    if (pfade.Length == 0)
                    {
                        throw new ArgumentException("ProjektScan benötigt mindestens einen Projektordner.", nameof(auftrag));
                    }
                    args.Add("-ProjektPfade");
                    args.Add(pfade);
                    break;
                }

            case EngineModus.KomplettScan:
                {
                    var pfade = PfadListe(auftrag.ProjektPfade);
                    if (pfade.Length == 0)
                    {
                        throw new ArgumentException("Der Komplett-Scan benötigt mindestens einen Ordner.");
                    }
                    args.Add("-ProjektPfade");
                    args.Add(pfade);
                    if (auftrag.MitDefender)
                    {
                        args.Add("-MitDefender");
                    }
                    break;
                }

            case EngineModus.Vorschau:
                args.Add("-Ids");
                args.Add(IdListe(auftrag.Ids, quarantaeneIds: false));
                BerichtAnhaengen(args, auftrag);
                break;

            case EngineModus.Quarantaene:
                BestaetigungPruefen(auftrag);
                args.Add("-Ids");
                args.Add(IdListe(auftrag.Ids, quarantaeneIds: false));
                args.Add("-Bestaetigt");
                BerichtAnhaengen(args, auftrag);
                break;

            case EngineModus.Wiederherstellen:
                BestaetigungPruefen(auftrag);
                args.Add("-Ids");
                args.Add(IdListe(auftrag.Ids, quarantaeneIds: true));
                args.Add("-Bestaetigt");
                break;

            case EngineModus.Status:
            case EngineModus.QuarantaeneListe:
                break;

            default:
                throw new ArgumentOutOfRangeException(nameof(auftrag), auftrag.Modus, "Unbekannter Modus.");
        }

        return args;
    }

    public static string? EnginePfadFehler(string skriptPfad)
    {
        ArgumentNullException.ThrowIfNull(skriptPfad);
        var pfad = PfadNormalisieren(skriptPfad);
        return Infrastruktur.LangerPfad.Pruefen(pfad, out var laenge) switch
        {
            Infrastruktur.LangerPfadBefund.ZuLang => ZuLangText(laenge, pfad),
            Infrastruktur.LangerPfadBefund.Geraeteform =>
                "Windows PowerShell 5.1 kann die Engine unter diesem Pfad nicht laden: Ohne das Präfix \\\\?\\ läse Windows einen "
                + $"anderen Ordner (ein Ordnername endet z. B. auf Punkt oder Leerzeichen): \"{AnzeigePfad(pfad)}\". Verschieb die App in "
                + $"einen anderen Ordner, z. B. nach {KurzerOrdner}, und starte sie dort neu.",
            _ => null,
        };
    }

    public static string? ManifestPfadFehler(string engineOrdner, EngineManifest manifest)
    {
        ArgumentNullException.ThrowIfNull(engineOrdner);
        ArgumentNullException.ThrowIfNull(manifest);
        if (manifest.LaengsterEintrag is not { Length: > 0 } laengster)
        {
            return null;
        }
        var datei = Path.Join(PfadNormalisieren(engineOrdner), laengster);
        return Infrastruktur.LangerPfad.Pruefen(datei, out var laenge) == Infrastruktur.LangerPfadBefund.ZuLang
            ? ZuLangText(laenge, datei)
            : null;
    }

    private static string ZuLangText(int laenge, string datei) =>
        $"Der Installationsordner der App ist zu tief verschachtelt: Windows PowerShell 5.1 lädt die Engine nur aus Pfaden mit "
        + $"höchstens {Infrastruktur.LangerPfad.MaxLaenge - 1} Zeichen, hier sind es {laenge.ToString(CultureInfo.InvariantCulture)} "
        + $"(\"{AnzeigePfad(datei)}\"). Verschieb die App in einen Ordner mit kürzerem Pfad, z. B. nach {KurzerOrdner}, und starte "
        + "sie dort neu.";

    public static string? DatenOrdnerFehler(string datenOrdner)
    {
        ArgumentNullException.ThrowIfNull(datenOrdner);
        var pfad = PfadNormalisieren(datenOrdner);
        return Infrastruktur.LangerPfad.Pruefen(pfad, out var laenge) switch
        {
            Infrastruktur.LangerPfadBefund.ZuLang =>
                $"Der Pfad des Datenordners ist zu lang für Windows PowerShell 5.1 ({laenge.ToString(CultureInfo.InvariantCulture)} Zeichen, "
                + $"höchstens {Infrastruktur.LangerPfad.MaxLaenge - 1} sind möglich): \"{AnzeigePfad(pfad)}\". Die Engine wird deshalb nicht gestartet.",
            Infrastruktur.LangerPfadBefund.Geraeteform =>
                $"Windows PowerShell 5.1 kann den Datenordner in dieser Form nicht verwenden: \"{AnzeigePfad(pfad)}\". Die Engine wird deshalb nicht gestartet.",
            _ => null,
        };
    }

    private static string AnzeigePfad(string pfad) => IdPruefung.Anzeigen(Infrastruktur.LangerPfad.Anzeige(pfad), 400);

    public static ProcessStartInfo StartInfoErzeugen(EngineKonfiguration konfiguration, EngineAuftrag auftrag)
    {
        ArgumentNullException.ThrowIfNull(konfiguration);
        var argumente = Erzeugen(konfiguration.SkriptPfad, konfiguration.DatenOrdner, auftrag);
        var psi = new ProcessStartInfo(konfiguration.PowerShellPfad)
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            RedirectStandardInput = false,
            StandardOutputEncoding = new UTF8Encoding(encoderShouldEmitUTF8Identifier: false),
            StandardErrorEncoding = new UTF8Encoding(encoderShouldEmitUTF8Identifier: false),
            WindowStyle = ProcessWindowStyle.Hidden,
        };
        var verzeichnis = Path.GetDirectoryName(PfadNormalisieren(konfiguration.SkriptPfad));
        if (!string.IsNullOrEmpty(verzeichnis) && Directory.Exists(verzeichnis))
        {
            psi.WorkingDirectory = verzeichnis;
        }
        if (konfiguration.VorArgumente is { } vor)
        {
            foreach (var a in vor)
            {
                psi.ArgumentList.Add(a);
            }
        }
        foreach (var a in argumente)
        {
            psi.ArgumentList.Add(a);
        }
        if (konfiguration.Umgebung is { } umgebung)
        {
            foreach (var (name, wert) in umgebung)
            {
                psi.Environment[name] = wert;
            }
        }
        UmgebungBereinigen(psi.Environment);
        return psi;
    }

    public static IReadOnlyList<string> GesperrteVariablen { get; } =
    [
        "COR_ENABLE_PROFILING",
        "COR_PROFILER",
        "DOTNET_STARTUP_HOOKS",
        "DOTNET_ADDITIONAL_DEPS",
        "DOTNET_SHARED_STORE",
        "APPDOMAIN_MANAGER_ASM",
        "APPDOMAIN_MANAGER_TYPE",
        "WAECHTER_TESTMODUS",
    ];

    public static IReadOnlyList<string> GesperrtePraefixe { get; } = ["COR_", "CORECLR_", "COMPlus_", "WAECHTER_"];

    private static readonly string[] FesteVariablen = ["windir", "SystemRoot", "PSModulePath"];

    public static bool IstGesperrteVariable(string name)
    {
        if (string.IsNullOrEmpty(name))
        {
            return false;
        }
        foreach (var v in GesperrteVariablen)
        {
            if (name.Equals(v, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        foreach (var p in GesperrtePraefixe)
        {
            if (name.StartsWith(p, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        return false;
    }

    public static void UmgebungBereinigen(IDictionary<string, string?> umgebung)
    {
        ArgumentNullException.ThrowIfNull(umgebung);
        foreach (var name in umgebung.Keys.ToList())
        {
            if (IstGesperrteVariable(name) || FesteVariablen.Contains(name, StringComparer.OrdinalIgnoreCase))
            {
                umgebung.Remove(name);
            }
        }
        var windows = Infrastruktur.AppPfade.WindowsOrdner();
        umgebung["windir"] = windows;
        umgebung["SystemRoot"] = windows;
        var maschine = MaschinenModulPfadRoh() is { } roh ? Expandieren(roh, umgebung) : null;
        umgebung["PSModulePath"] = ModulPfadFuer(Environment.SystemDirectory, maschine);
    }

    public static string ModulPfad()
    {
        var maschine = MaschinenModulPfadRoh() is { } roh ? Environment.ExpandEnvironmentVariables(roh) : null;
        return ModulPfadFuer(Environment.SystemDirectory, maschine);
    }

    internal static string ModulPfadFuer(string systemOrdner, string? maschinenWert)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(systemOrdner);
        var pfad = Path.Combine(Path.TrimEndingDirectorySeparator(systemOrdner), "WindowsPowerShell", "v1.0", "Modules");
        return string.Equals(pfad, maschinenWert, StringComparison.OrdinalIgnoreCase) ? pfad + Path.DirectorySeparatorChar : pfad;
    }

    internal static string? MaschinenModulPfadRoh()
    {
        try
        {
            using var schluessel = Registry.LocalMachine.OpenSubKey(@"System\CurrentControlSet\Control\Session Manager\Environment", writable: false);
            return schluessel?.GetValue("PSModulePath", null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string;
        }
        catch (Exception ex) when (ex is System.Security.SecurityException or UnauthorizedAccessException or IOException)
        {
            return null;
        }
    }

    internal static string Expandieren(string text, IDictionary<string, string?> umgebung)
    {
        ArgumentNullException.ThrowIfNull(text);
        ArgumentNullException.ThrowIfNull(umgebung);
        var sb = new StringBuilder(text.Length + 32);
        var i = 0;
        while (i < text.Length)
        {
            var start = text.IndexOf('%', i);
            var ende = start < 0 ? -1 : text.IndexOf('%', start + 1);
            if (start < 0 || ende < 0)
            {
                sb.Append(text, i, text.Length - i);
                break;
            }
            sb.Append(text, i, start - i);
            var name = text.Substring(start + 1, ende - start - 1);
            if (name.Length > 0 && Nachschlagen(umgebung, name) is { } wert)
            {
                sb.Append(wert);
                i = ende + 1;
            }
            else
            {
                sb.Append('%');
                i = start + 1;
            }
        }
        return sb.ToString();
    }

    private static string? Nachschlagen(IDictionary<string, string?> umgebung, string name)
    {
        if (umgebung.TryGetValue(name, out var wert))
        {
            return wert;
        }
        foreach (var (k, v) in umgebung)
        {
            if (string.Equals(k, name, StringComparison.OrdinalIgnoreCase))
            {
                return v;
            }
        }
        return null;
    }

    public static string ListeVerbinden(IEnumerable<string?> eintraege)
    {
        ArgumentNullException.ThrowIfNull(eintraege);
        var gesehen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var sb = new StringBuilder();
        foreach (var roh in eintraege)
        {
            var e = roh is null ? null : Infrastruktur.PfadPruefung.RandEntfernen(roh);
            if (string.IsNullOrEmpty(e))
            {
                continue;
            }
            if (e.Contains(ListenTrenner, StringComparison.Ordinal))
            {
                throw new ArgumentException($"Eintrag enthält das Trennzeichen '{ListenTrenner}': {e}", nameof(eintraege));
            }
            if (!gesehen.Add(e))
            {
                continue;
            }
            if (sb.Length > 0)
            {
                sb.Append(ListenTrenner);
            }
            sb.Append(e);
        }
        return sb.ToString();
    }

    public static string PfadNormalisieren(string pfad)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        var p = Infrastruktur.LangerPfad.Normalform(Infrastruktur.PfadPruefung.RandEntfernen(pfad));
        if (p.Length == 0)
        {
            return p;
        }
        var getrimmt = Path.TrimEndingDirectorySeparator(p);
        if (getrimmt.Length == 2 && getrimmt[1] == ':')
        {
            return getrimmt + Path.DirectorySeparatorChar;
        }
        return getrimmt;
    }

    public static string? PfadFehler(string? pfad) => PfadPruefen(pfad, prozentMelden: true);

    private static string? PfadPruefen(string? pfad, bool prozentMelden)
    {
        if (string.IsNullOrWhiteSpace(pfad))
        {
            return null;
        }
        if (Infrastruktur.PfadPruefung.NetzwerkGrund(pfad) is { } grund)
        {
            return $"Netzwerkpfade werden nicht verwendet: \"{IdPruefung.Anzeigen(Infrastruktur.PfadPruefung.RandEntfernen(pfad), 200)}\" – {grund}.";
        }
        var p = PfadNormalisieren(pfad);
        if (p.Length == 0)
        {
            return null;
        }
        foreach (var c in p)
        {
            if (char.IsControl(c))
            {
                return $"Der Pfad enthält Steuerzeichen: \"{IdPruefung.Anzeigen(p, 200)}\".";
            }
        }
        if (p.Contains(ListenTrenner, StringComparison.Ordinal))
        {
            return $"Der Pfad enthält das Trennzeichen '{ListenTrenner}': \"{IdPruefung.Anzeigen(p, 200)}\".";
        }
        if (prozentMelden && p.Contains('%', StringComparison.Ordinal))
        {
            return $"Der Pfad enthält ein %-Zeichen, das die Engine als Umgebungsvariable liest: \"{IdPruefung.Anzeigen(p, 200)}\".";
        }
        if (!Path.IsPathFullyQualified(p))
        {
            return $"Der Pfad ist nicht vollständig (erwartet z. B. C:\\Ordner): \"{IdPruefung.Anzeigen(p, 200)}\".";
        }
        return null;
    }

    public static PfadAuswahl PfadeAuswaehlen(IEnumerable<string?> pfade, bool nurVorhandene = true)
    {
        ArgumentNullException.ThrowIfNull(pfade);
        var verwendbar = new List<string>();
        var gesehen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var verworfen = new List<VerworfenerPfad>();
        foreach (var roh in pfade)
        {
            if (string.IsNullOrWhiteSpace(roh))
            {
                continue;
            }
            var anzeige = IdPruefung.Anzeigen(Infrastruktur.PfadPruefung.RandEntfernen(roh), 200);
            if (PfadFehler(roh) is { } fehler)
            {
                verworfen.Add(new VerworfenerPfad(anzeige, fehler));
                continue;
            }
            var pfad = PfadNormalisieren(roh);
            if (nurVorhandene && !OrdnerVorhanden(pfad))
            {
                verworfen.Add(new VerworfenerPfad(anzeige, $"Der Ordner \"{IdPruefung.Anzeigen(pfad, 200)}\" wurde nicht gefunden."));
                continue;
            }
            if (gesehen.Add(pfad))
            {
                verwendbar.Add(pfad);
            }
        }
        return new PfadAuswahl(verwendbar, verworfen);
    }

    private static bool OrdnerVorhanden(string pfad)
    {
        try
        {
            return Directory.Exists(pfad);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            return false;
        }
    }

    private static string PfadListe(IEnumerable<string> pfade)
    {
        var liste = new List<string>();
        foreach (var roh in pfade)
        {
            if (PfadPruefen(roh, prozentMelden: false) is { } fehler)
            {
                throw new ArgumentException(fehler + " Entfern den Ordner aus der Auswahl und starte den Scan erneut.");
            }
            if (!string.IsNullOrWhiteSpace(roh))
            {
                liste.Add(PfadNormalisieren(roh));
            }
        }
        return ListeVerbinden(liste);
    }

    private static string IdListe(IReadOnlyList<string> ids, bool quarantaeneIds)
    {
        ArgumentNullException.ThrowIfNull(ids);
        var ungueltig = IdPruefung.Ungueltige(ids, quarantaeneIds);
        if (ungueltig.Count > 0)
        {
            throw new UngueltigeIdException(ungueltig, quarantaeneIds);
        }
        var liste = ListeVerbinden(ids);
        if (liste.Length == 0)
        {
            throw new ArgumentException("Mindestens eine Id ist erforderlich.", nameof(ids));
        }
        return liste;
    }

    private static void BerichtAnhaengen(List<string> args, EngineAuftrag auftrag)
    {
        if (!string.IsNullOrWhiteSpace(auftrag.BerichtPfad))
        {
            if (PfadPruefen(auftrag.BerichtPfad, prozentMelden: false) is { } fehler)
            {
                throw new ArgumentException("Der Bericht des Scans lässt sich nicht verwenden. " + fehler
                    + " Starte einen neuen Scan und wiederhole die Aktion danach.");
            }
            args.Add("-BerichtPfad");
            args.Add(PfadNormalisieren(auftrag.BerichtPfad));
        }
    }

    private static void BestaetigungPruefen(EngineAuftrag auftrag)
    {
        if (!auftrag.Bestaetigt)
        {
            throw new InvalidOperationException(
                $"Modus {auftrag.Modus} darf nur nach ausdrücklicher Bestätigung (-Bestaetigt) aufgerufen werden.");
        }
    }
}
