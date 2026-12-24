using System.Text;
using Onidev.Shield.Assistent.Einstellungen;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Tests.MiniTest;

namespace Onidev.Shield.Assistent.Tests;

public sealed class SchluesselSpeicherTests : IDisposable
{
    private const string TestSchluessel = "sk-ant-test-0000";
    private const string TestSchluessel2 = "sk-ant-test-0001";

    private readonly TestOrdner _ordner = new("schluessel");

    public void Dispose() => _ordner.Dispose();

    private SichererSpeicher Speicher() => new(_ordner.Pfad, "ONIDEV", "Shield", "assistent");

    private string SchluesselDatei => Path.Combine(_ordner.Pfad, "ONIDEV", "Shield", "assistent", "schluessel.dat");

    [Test]
    public void RundreiseMitTestschluessel()
    {
        var speicher = new SchluesselSpeicher(Speicher());
        Pruefe.Null(speicher.Laden());
        Pruefe.Null(speicher.Endung());

        speicher.Speichern(TestSchluessel);

        Pruefe.Wahr(File.Exists(SchluesselDatei));
        Pruefe.Gleich(TestSchluessel, speicher.Laden());
        Pruefe.Gleich("…0000", speicher.Endung());
        Pruefe.Gleich(TestSchluessel, new SchluesselSpeicher(Speicher()).Laden());
    }

    [Test]
    public void DateiEnthaeltKeinenKlartext()
    {
        new SchluesselSpeicher(Speicher()).Speichern(TestSchluessel);
        var bytes = File.ReadAllBytes(SchluesselDatei);

        Pruefe.Gleich("AFS1", Encoding.ASCII.GetString(bytes, 0, 4));
        Pruefe.Wahr(bytes.Length > 4 + TestSchluessel.Length);
        Pruefe.Falsch(Enthaelt(bytes, Encoding.UTF8.GetBytes(TestSchluessel)), "UTF-8-Klartext in der Datei");
        Pruefe.Falsch(Enthaelt(bytes, Encoding.Unicode.GetBytes(TestSchluessel)), "UTF-16-Klartext in der Datei");
        Pruefe.Falsch(Enthaelt(bytes, Encoding.UTF8.GetBytes("test-0000")), "Teil des Schluessels in der Datei");
    }

    [Test]
    public void ErsetzenUndKeineReste()
    {
        var speicher = new SchluesselSpeicher(Speicher());
        speicher.Speichern(TestSchluessel);
        speicher.Speichern(TestSchluessel2);

        Pruefe.Gleich(TestSchluessel2, speicher.Laden());
        Pruefe.Gleich("…0001", speicher.Endung());
        var ordner = Path.GetDirectoryName(SchluesselDatei)!;
        var namen = Directory.GetFiles(ordner).Select(p => Path.GetFileName(p)).ToList();
        Pruefe.Gleich(1, namen.Count, "Keine .neu-Reste neben der Schlüsseldatei.");
        Pruefe.Gleich("schluessel.dat", namen[0]);
    }

    [Test]
    public void FormatpruefungOffline()
    {
        Pruefe.Gleich("Bitte trag einen Schlüssel ein.", SchluesselSpeicher.FormatFehler(null));
        Pruefe.Gleich("Bitte trag einen Schlüssel ein.", SchluesselSpeicher.FormatFehler("   "));
        Pruefe.Gleich("Der Schlüssel muss mit „sk-ant-“ beginnen.", SchluesselSpeicher.FormatFehler("abc-test-00000000"));
        Pruefe.Gleich("Der Schlüssel muss mit „sk-ant-“ beginnen.", SchluesselSpeicher.FormatFehler("SK-ANT-test-0000"));
        Pruefe.BeginntMit("Der Schlüssel enthält unerlaubte Zeichen.", SchluesselSpeicher.FormatFehler("sk-ant-te st-0000"));
        Pruefe.BeginntMit("Der Schlüssel enthält unerlaubte Zeichen.", SchluesselSpeicher.FormatFehler("sk-ant-täst-0000"));
        Pruefe.BeginntMit("Der Schlüssel enthält unerlaubte Zeichen.", SchluesselSpeicher.FormatFehler("sk-ant-" + (char)0x200B + "test-0000"));
        Pruefe.Gleich("Der Schlüssel ist zu kurz.", SchluesselSpeicher.FormatFehler("sk-ant-test"));
        Pruefe.Gleich("Der Schlüssel ist zu lang.", SchluesselSpeicher.FormatFehler("sk-ant-" + new string('0', 600)));
        Pruefe.Null(SchluesselSpeicher.FormatFehler(TestSchluessel));
        Pruefe.Null(SchluesselSpeicher.FormatFehler("  " + TestSchluessel + "  "));
    }

    [Test]
    public void FalschesFormatWirdNichtGespeichertUndNichtGezeigt()
    {
        var speicher = new SchluesselSpeicher(Speicher());
        var ex = Pruefe.Wirft<ArgumentException>(() => speicher.Speichern("sk-ant-te st-geheim"));
        Pruefe.EnthaeltNicht("geheim", ex.Message);
        Pruefe.Falsch(File.Exists(SchluesselDatei));
    }

    [Test]
    public void JunctionAufOnidevEbeneWirdNichtVerfolgt()
    {
        var ziel = Directory.CreateDirectory(_ordner.Datei("ziel")).FullName;
        var link = _ordner.Datei("ONIDEV");
        TestLinks.JunctionAnlegen(link, ziel);
        try
        {
            var speicher = new SchluesselSpeicher(Speicher());
            var ex = Pruefe.Wirft<IOException>(() => speicher.Speichern(TestSchluessel));
            Pruefe.Enthaelt("Verknüpfungspunkt", ex.Message);
            Pruefe.Wirft<IOException>(() => speicher.Laden());
            Pruefe.Wirft<IOException>(() => speicher.Loeschen());
            Pruefe.Gleich(0, Directory.GetFileSystemEntries(ziel, "*", SearchOption.AllDirectories).Length, "Im Ziel der Junction darf nichts entstehen.");
        }
        finally
        {
            TestLinks.LinkEntfernen(link);
        }
    }

    [Test]
    public void JunctionAufAssistentEbeneWirdNichtVerfolgt()
    {
        var ziel = Directory.CreateDirectory(_ordner.Datei("ziel")).FullName;
        Directory.CreateDirectory(Path.Combine(_ordner.Pfad, "ONIDEV", "Shield"));
        var link = Path.Combine(_ordner.Pfad, "ONIDEV", "Shield", "assistent");
        TestLinks.JunctionAnlegen(link, ziel);
        try
        {
            var speicher = new SchluesselSpeicher(Speicher());
            var ex = Pruefe.Wirft<IOException>(() => speicher.Speichern(TestSchluessel));
            Pruefe.Enthaelt("Verknüpfungspunkt", ex.Message);
            Pruefe.Gleich(0, Directory.GetFileSystemEntries(ziel, "*", SearchOption.AllDirectories).Length, "Im Ziel der Junction darf nichts entstehen.");

            var einstellungen = new AssistentEinstellungenSpeicher(Speicher());
            Pruefe.Wirft<IOException>(() => einstellungen.Speichern(new AssistentEinstellungen { EinwilligungGegeben = true }));
            Pruefe.Falsch(einstellungen.Laden().EinwilligungGegeben);
            Pruefe.Gleich(0, Directory.GetFileSystemEntries(ziel, "*", SearchOption.AllDirectories).Length);
        }
        finally
        {
            TestLinks.LinkEntfernen(link);
        }
    }

    [Test]
    public void Loeschen()
    {
        var speicher = new SchluesselSpeicher(Speicher());
        Pruefe.Falsch(speicher.Loeschen());
        speicher.Speichern(TestSchluessel);
        Pruefe.Wahr(speicher.Loeschen());
        Pruefe.Falsch(File.Exists(SchluesselDatei));
        Pruefe.Null(speicher.Laden());
        Pruefe.Null(speicher.Endung());
        Pruefe.Falsch(speicher.Loeschen());
    }

    [Test]
    public void KaputteDateiWirdGemeldet()
    {
        var speicher = new SchluesselSpeicher(Speicher());
        speicher.Speichern(TestSchluessel);

        File.WriteAllBytes(SchluesselDatei, Encoding.ASCII.GetBytes("XXXX1234"));
        var ex1 = Pruefe.Wirft<InvalidDataException>(() => speicher.Laden());
        Pruefe.Enthaelt("beschädigt", ex1.Message);

        var blob = new byte[64];
        Encoding.ASCII.GetBytes("AFS1").CopyTo(blob, 0);
        File.WriteAllBytes(SchluesselDatei, blob);
        var ex2 = Pruefe.Wirft<InvalidDataException>(() => speicher.Endung());
        Pruefe.Enthaelt("nicht lesbar", ex2.Message);
    }

    [Test]
    public void UmgebungsvariablenWerdenIgnoriert()
    {
        var alt = Environment.GetEnvironmentVariable("ANTHROPIC_API_KEY");
        Environment.SetEnvironmentVariable("ANTHROPIC_API_KEY", TestSchluessel2);
        try
        {
            var speicher = new SchluesselSpeicher(Speicher());
            Pruefe.Null(speicher.Laden());
            Pruefe.Null(speicher.Endung());
        }
        finally
        {
            Environment.SetEnvironmentVariable("ANTHROPIC_API_KEY", alt);
        }

        var dll = File.ReadAllBytes(typeof(SchluesselSpeicher).Assembly.Location);
        Pruefe.Falsch(Enthaelt(dll, Encoding.Unicode.GetBytes("ANTHROPIC")), "ANTHROPIC im Assistent-Assembly");
        Pruefe.Falsch(Enthaelt(dll, Encoding.UTF8.GetBytes("GetEnvironmentVariable")), "GetEnvironmentVariable im Assistent-Assembly");
        Pruefe.Falsch(Enthaelt(dll, Encoding.UTF8.GetBytes("ExpandEnvironmentVariables")), "ExpandEnvironmentVariables im Assistent-Assembly");
    }

    [Test]
    public void StandardortUnterLocalAppData()
    {
        var basis = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData, Environment.SpecialFolderOption.DoNotVerify);
        Pruefe.Gleich(Path.Combine(Path.GetFullPath(basis), "ONIDEV", "Shield", "assistent"), SichererSpeicher.Standard().Ordner);
    }

    [Test]
    public void EinstellungenRundreise()
    {
        var speicher = new AssistentEinstellungenSpeicher(Speicher());
        var leer = speicher.Laden();
        Pruefe.Falsch(leer.EinwilligungGegeben);
        Pruefe.Wahr(leer.WebsucheErlaubt);
        Pruefe.Null(leer.Modell);

        speicher.Speichern(new AssistentEinstellungen
        {
            EinwilligungGegeben = true,
            EinwilligungZeit = new DateTimeOffset(2026, 12, 6, 10, 0, 0, TimeSpan.FromHours(1)),
            Modell = AssistentModelle.Opus.Id,
            WebsucheErlaubt = false,
        });

        var geladen = new AssistentEinstellungenSpeicher(Speicher()).Laden();
        Pruefe.Wahr(geladen.EinwilligungGegeben);
        Pruefe.Gleich("claude-opus-5-5", geladen.Modell);
        Pruefe.Falsch(geladen.WebsucheErlaubt);
        Pruefe.Gleich(new DateTimeOffset(2026, 12, 6, 10, 0, 0, TimeSpan.FromHours(1)), geladen.EinwilligungZeit);
        var datei = Path.Combine(_ordner.Pfad, "ONIDEV", "Shield", "assistent", "einstellungen.json");
        Pruefe.EnthaeltNicht("sk-ant", File.ReadAllText(datei));
    }

    [Test]
    public void KaputteEinstellungenErgebenStandardwerte()
    {
        var speicher = new AssistentEinstellungenSpeicher(Speicher());
        speicher.Speichern(new AssistentEinstellungen { EinwilligungGegeben = true, WebsucheErlaubt = false });
        var datei = Path.Combine(_ordner.Pfad, "ONIDEV", "Shield", "assistent", "einstellungen.json");
        File.WriteAllText(datei, "{ kaputt");

        var geladen = speicher.Laden();
        Pruefe.Falsch(geladen.EinwilligungGegeben);
        Pruefe.Wahr(geladen.WebsucheErlaubt);
    }

    private static bool Enthaelt(byte[] heuhaufen, byte[] nadel) => heuhaufen.AsSpan().IndexOf(nadel) >= 0;
}
