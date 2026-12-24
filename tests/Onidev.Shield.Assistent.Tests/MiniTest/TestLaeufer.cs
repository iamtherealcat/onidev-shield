using System.Diagnostics;
using System.Reflection;

namespace Onidev.Shield.Assistent.Tests.MiniTest;

public static class TestLaeufer
{
    public static async Task<int> AusfuehrenAsync(Assembly assembly, string[] filter)
    {
        ArgumentNullException.ThrowIfNull(assembly);
        ArgumentNullException.ThrowIfNull(filter);

        var tests = assembly.GetTypes()
            .Where(t => t.IsClass && !t.IsAbstract)
            .SelectMany(t => t.GetMethods(BindingFlags.Public | BindingFlags.Instance | BindingFlags.Static)
                .Select(m => (Typ: t, Methode: m, Attribut: m.GetCustomAttribute<TestAttribute>())))
            .Where(x => x.Attribut is not null)
            .Where(x => filter.Length == 0 || filter.Any(f =>
                $"{x.Typ.Name}.{x.Methode.Name}".Contains(f, StringComparison.OrdinalIgnoreCase)
                || string.Equals(x.Attribut!.Kategorie, f, StringComparison.OrdinalIgnoreCase)))
            .OrderBy(x => x.Typ.Name, StringComparer.Ordinal)
            .ThenBy(x => x.Methode.MetadataToken)
            .ToList();

        Console.OutputEncoding = System.Text.Encoding.UTF8;
        var filterText = filter.Length == 0 ? string.Empty : $", Filter: {string.Join(" ", filter.Select(f => "\"" + f + "\""))}";
        Schreiben(ConsoleColor.Magenta, $"onidev shield - assistent-tests ({tests.Count} Tests{filterText})");
        Console.WriteLine();

        var gesamt = Stopwatch.StartNew();
        var fehler = new List<string>();
        var uebersprungen = 0;
        string? aktuelleKlasse = null;

        foreach (var (typ, methode, attribut) in tests)
        {
            if (aktuelleKlasse != typ.Name)
            {
                aktuelleKlasse = typ.Name;
                Schreiben(ConsoleColor.DarkGray, typ.Name);
            }

            var uhr = Stopwatch.StartNew();
            Exception? ausnahme = null;
            try
            {
                await EinzelnAusfuehrenAsync(typ, methode, attribut!.ZeitlimitMs).ConfigureAwait(false);
            }
            catch (Exception ex)
            {
                ausnahme = ex is TargetInvocationException { InnerException: { } inner } ? inner : ex;
            }
            uhr.Stop();

            if (ausnahme is null)
            {
                Schreiben(ConsoleColor.Green, $"  OK      {methode.Name} ({uhr.ElapsedMilliseconds} ms)");
            }
            else if (ausnahme is TestUebersprungen skip)
            {
                uebersprungen++;
                Schreiben(ConsoleColor.DarkYellow, $"  SKIP    {methode.Name}: {skip.Message}");
            }
            else
            {
                var name = $"{typ.Name}.{methode.Name}";
                fehler.Add(name);
                Schreiben(ConsoleColor.Red, $"  FEHLER  {methode.Name} ({uhr.ElapsedMilliseconds} ms)");
                var text = ausnahme is PruefFehler ? ausnahme.Message : ausnahme.ToString();
                foreach (var zeile in text.Split('\n'))
                {
                    Schreiben(ConsoleColor.DarkRed, "          " + zeile.TrimEnd('\r'));
                }
            }
        }

        gesamt.Stop();
        Console.WriteLine();
        if (fehler.Count == 0)
        {
            var skipText = uebersprungen > 0 ? $", davon {uebersprungen} übersprungen" : string.Empty;
            Schreiben(ConsoleColor.Green, $"Alle {tests.Count} Tests bestanden{skipText} ({gesamt.Elapsed.TotalSeconds:F1} s).");
            return tests.Count == 0 ? 1 : 0;
        }

        Schreiben(ConsoleColor.Red, $"{fehler.Count} von {tests.Count} Tests fehlgeschlagen ({gesamt.Elapsed.TotalSeconds:F1} s):");
        foreach (var f in fehler)
        {
            Schreiben(ConsoleColor.Red, "  - " + f);
        }
        return 1;
    }

    private static async Task EinzelnAusfuehrenAsync(Type typ, MethodInfo methode, int zeitlimitMs)
    {
        var instanz = methode.IsStatic ? null : Activator.CreateInstance(typ);
        try
        {
            var ergebnis = methode.Invoke(instanz, null);
            if (ergebnis is Task task)
            {
                var fertig = await Task.WhenAny(task, Task.Delay(zeitlimitMs)).ConfigureAwait(false);
                if (fertig != task)
                {
                    throw new PruefFehler($"Zeitlimit von {zeitlimitMs} ms überschritten.");
                }
                await task.ConfigureAwait(false);
            }
        }
        finally
        {
            switch (instanz)
            {
                case IAsyncDisposable ad:
                    await ad.DisposeAsync().ConfigureAwait(false);
                    break;
                case IDisposable d:
                    d.Dispose();
                    break;
            }
        }
    }

    private static void Schreiben(ConsoleColor farbe, string text)
    {
        var alt = Console.ForegroundColor;
        Console.ForegroundColor = farbe;
        Console.WriteLine(text);
        Console.ForegroundColor = alt;
    }
}
