using System.Diagnostics;
using System.Net;
using System.Net.Http;
using System.Reflection;
using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;
using System.Windows.Threading;
using Onidev.Shield.Assistent.Darstellung;
using Onidev.Shield.Assistent.Einstellungen;
using Onidev.Shield.Assistent.Gespraech;
using Onidev.Shield.Assistent.Oberflaeche;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Tests.MiniTest;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Tests;

public sealed class OberflaecheTests : IDisposable
{
    private const string TestSchluessel = "sk-ant-test-0000";
    private const string TestSchluessel2 = "sk-ant-test-0001";
    private const string FundId = "PERS-1a2b3c4d";
    private static readonly TimeSpan Zeitlimit = TimeSpan.FromSeconds(10);
    private static readonly char Rlo = (char)0x202E;

    private readonly TestOrdner _ordner = new("oberflaeche");

    public void Dispose() => _ordner.Dispose();

    private static ZugEnde Fertig => new(ZugEndeGrund.Fertig);

    private static ZugEnde WerkzeugeNoetig => new(ZugEndeGrund.WerkzeugErgebnisseNoetig);

    private string SchluesselDatei => Path.Combine(_ordner.Pfad, "ONIDEV", "Shield", "assistent", SchluesselSpeicher.DateiName);

    private sealed class UiAufbau
    {
        private readonly IAssistentTransport _transport;

        public UiAufbau(string basis, IAssistentTransport? transport = null, bool einwilligung = true, bool schluessel = true)
        {
            Quelle = new TestDatenQuelle
            {
                Bericht = TestDaten.Bericht(TestDaten.Fund(FundId, "Kritisch", titel: "Updater im Autostart")),
            };
            Transport = new FakeTransport();
            _transport = transport ?? Transport;
            var speicher = new SichererSpeicher(basis, "ONIDEV", "Shield", "assistent");
            Schluessel = new SchluesselSpeicher(speicher);
            EinstellungsSpeicher = new AssistentEinstellungenSpeicher(speicher);
            EinstellungsDatei = Path.Combine(speicher.Ordner, AssistentEinstellungenSpeicher.DateiName);
            if (einwilligung)
            {
                EinstellungsSpeicher.Speichern(new AssistentEinstellungen
                {
                    EinwilligungGegeben = true,
                    EinwilligungVersion = AssistentViewModel.EinwilligungsVersion,
                    EinwilligungZeit = DateTimeOffset.Now,
                });
            }
            if (schluessel)
            {
                Schluessel.Speichern(TestSchluessel);
            }
            Vm = NeuesViewModel();
        }

        public TestDatenQuelle Quelle { get; }

        public FakeTransport Transport { get; }

        public FakeSitzung Sitzung => Transport.Sitzung;

        public SchluesselSpeicher Schluessel { get; }

        public AssistentEinstellungenSpeicher EinstellungsSpeicher { get; }

        public string EinstellungsDatei { get; }

        public AssistentViewModel Vm { get; }

        public AssistentViewModel NeuesViewModel() => new(
            new GespraechsSteuerung(_transport, new WerkzeugKatalog(Quelle, new FakeDateisystem())),
            Schluessel,
            EinstellungsSpeicher,
            Dispatcher.CurrentDispatcher);

        public void Senden(string frage)
        {
            Vm.Eingabe = frage;
            Pruefe.Wahr(Vm.SendenBefehl.CanExecute(null), frage);
            Vm.SendenBefehl.Execute(null);
        }

        public Task FertigAsync(int eintraege, string beschreibung) =>
            Warten.BisAsync(() => !Vm.Laeuft && Vm.Eintraege.Count == eintraege, beschreibung);
    }

    [Test(Kategorie = "ui")]
    public void SeiteZeigtAlleEintragsartenOhneBindungsfehler()
    {
        Sta.Ausfuehren(async () =>
        {
            var bindung = PresentationTraceSources.DataBindingSource;
            PresentationTraceSources.Refresh();
            var altesNiveau = bindung.Switch.Level;
            var sammler = new BindungsFehlerSammler();
            bindung.Listeners.Add(sammler);
            bindung.Switch.Level = SourceLevels.Warning;
            try
            {
                var t = new UiAufbau(_ordner.Pfad);
                t.Sitzung
                    .Zug(new TextDelta("**Ich** sehe mir " + FundId + " an."),
                        new WerkzeugAufruf("toolu_01", WerkzeugKatalog.FundDetails, "{\"id\":\"" + FundId + "\"}"), WerkzeugeNoetig)
                    .Zug(new ServerWerkzeugSchritt("Sucht im Web: updater.exe"),
                        new TextDelta("Mehr dazu bei [Microsoft Learn](https://learn.microsoft.com/de-de/windows)."),
                        new ZugEnde(ZugEndeGrund.Abgelehnt) { Kategorie = "cyber" });
                var seite = new AssistentSeite(t.Vm);
                Pruefe.Wahr(ReferenceEquals(t.Vm, seite.ViewModel));
                Pruefe.Wahr(ReferenceEquals(t.Vm, seite.DataContext));
                Pruefe.Gleich(GespraechsSteuerung.MaxFrageZeichen, seite.EingabeFeld.MaxLength);
                Layout(seite);

                var beispiele = Nachfahren(seite).OfType<Button>()
                    .Where(b => b.Content is string s && t.Vm.BeispielFragen.Contains(s))
                    .ToList();
                Pruefe.Gleich(3, beispiele.Count);
                Pruefe.Wahr(beispiele.All(b => ReferenceEquals(b.Command, t.Vm.BeispielFrageBefehl)), "Befehl über RelativeSource gebunden");

                beispiele[0].Command.Execute(beispiele[0].CommandParameter);
                await t.FertigAsync(6, "Antwort mit allen Eintragsarten");
                Layout(seite);

                Pruefe.Folge(
                    [
                        "NutzerEintragViewModel", "AntwortEintragViewModel", "SchrittEintragViewModel", "SchrittEintragViewModel",
                        "AntwortEintragViewModel", "HinweisEintragViewModel",
                    ],
                    t.Vm.Eintraege.Select(e => e.GetType().Name));
                Pruefe.Gleich<SitzungsEingabe>(new FrageEingabe(t.Vm.BeispielFragen[0]), t.Sitzung.Eingaben[0]);

                var elemente = Nachfahren(seite).ToList();
                var texte = elemente.OfType<TextBlock>().Where(b => b.Visibility == Visibility.Visible).Select(b => b.Text).ToList();
                Pruefe.Gleich(1, texte.Count(s => s == "Du"));
                Pruefe.Gleich(1, texte.Count(s => s == "Claude"), "Rollenzeile nur am ersten Abschnitt der Antwort");
                Pruefe.Gleich(2, texte.Count(s => s == "Abgelehnt."));
                Pruefe.Gleich(1, texte.Count(s => s == "Claude hat diese Anfrage abgelehnt (Kategorie „cyber“: Cybersicherheit)."));

                var anzeigen = elemente.OfType<MarkdownAnzeige>().ToList();
                Pruefe.Gleich(2, anzeigen.Count);
                Pruefe.Enthaelt("Ich sehe mir " + FundId + " an.", DokumentText(anzeigen[0]));
                Pruefe.Enthaelt("Microsoft Learn (learn.microsoft.com)", DokumentText(anzeigen[1]), "Der echte Host steht neben dem Linktext.");

                var zeilen = elemente.OfType<VerweisZeile>().ToList();
                Pruefe.Folge(["Sieht Fund " + FundId + " nach", "Sucht im Web: updater.exe"], zeilen.Select(z => z.VerweisText));

                var wiederholen = elemente.OfType<Button>().Single(b => Equals(b.Content, "Mit Claude Opus 5.5 erneut fragen"));
                Pruefe.Gleich(Visibility.Visible, wiederholen.Visibility);
                Pruefe.Wahr(wiederholen.Command.CanExecute(null));

                var links = anzeigen.SelectMany(a => Links(a.Document)).Concat(zeilen.SelectMany(Links)).ToList();
                Pruefe.Gleich(3, links.Count);
                Pruefe.Wahr(links.All(l => l.NavigateUri is null), "Kein Link navigiert selbst.");
                Pruefe.Folge([FundId, FundId], links.Select(l => l.Tag).OfType<FundVerweis>().Select(f => f.Id));
                Pruefe.Gleich("https://learn.microsoft.com/de-de/windows", links.Select(l => l.Tag).OfType<Uri>().Single().AbsoluteUri);

                List<string> fehler;
                lock (sammler.Meldungen)
                {
                    fehler = sammler.Meldungen.Where(m => m.Contains("Error", StringComparison.Ordinal)).ToList();
                }
                Pruefe.Gleich(0, fehler.Count, string.Join(Environment.NewLine, fehler));
                seite.Dispose();
            }
            finally
            {
                bindung.Listeners.Remove(sammler);
                bindung.Switch.Level = altesNiveau;
            }
        });
    }

    [Test(Kategorie = "ui")]
    public void SeiteFolgtDemSeitenrasterDerApp()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            t.Sitzung.Zug(new TextDelta("Antwort"), Fertig);
            var seite = new AssistentSeite(t.Vm);
            await AbarbeitenAsync();
            t.Senden("Frage");
            await t.FertigAsync(2, "Frage und Antwort");

            Layout(seite, 1400, 900);
            var titel = Nachfahren(seite).OfType<TextBlock>().Single(b => b.Text == "Claude fragen");
            var untertitel = Nachfahren(seite).OfType<TextBlock>().Single(b => b.Text == AssistentViewModel.UntertitelText);
            Pruefe.Gleich("Frag Claude, was ein Fund bedeutet und was du tun kannst.", AssistentViewModel.UntertitelText);
            var titelBlock = Pruefe.IstTyp<FrameworkElement>(VisualTreeHelper.GetParent(titel));
            Pruefe.Wahr(ReferenceEquals(titelBlock, VisualTreeHelper.GetParent(untertitel)), "Titel und Untertitel bilden den Kopf wie in der App.");
            var kopf = Pruefe.IstTyp<FrameworkElement>(VisualTreeHelper.GetParent(titelBlock));
            Pruefe.Gleich(new Point(32, 32), Ecke(kopf, seite), "Kopf oben links am Seitenrand");
            Pruefe.Gleich(32.0, Ecke(titel, seite).X, "Titel links am Seitenrand");
            Pruefe.Gleich(32.0, Ecke(untertitel, seite).X, "Untertitel links am Seitenrand");
            Pruefe.Gleich(Visibility.Visible, untertitel.Visibility);
            Pruefe.Gleich(4.0, Math.Round(untertitel.TranslatePoint(new Point(0, 0), titel).Y - titel.ActualHeight, 1),
                "Untertitel 4 unter dem Titel wie im Seitenkopf der App");
            Pruefe.Gleich(760.0, Math.Round(kopf.ActualWidth, 1), "Kopf so breit wie die Spalte");

            var eingabe = Pruefe.IstTyp<FrameworkElement>(VisualTreeHelper.GetParent(seite.EingabeFeld));
            Pruefe.Gleich(32.0, Ecke(eingabe, seite).X);
            Pruefe.Gleich(760.0, Math.Round(eingabe.ActualWidth, 1));
            var unten = Pruefe.IstTyp<FrameworkElement>(VisualTreeHelper.GetParent(eingabe));
            Pruefe.Gleich(900.0 - 32, Math.Round(unten.TranslatePoint(new Point(0, unten.ActualHeight), seite).Y, 1), "Seitenrand unten");

            var frage = Nachfahren(seite).OfType<ContentPresenter>().Single(p => p.Content is NutzerEintragViewModel);
            Pruefe.Gleich(32.0, Ecke(frage, seite).X, "Verlauf in derselben Spalte wie Kopf und Eingabe");
            Pruefe.Gleich(760.0, Math.Round(frage.ActualWidth, 1), "Verlauf so breit wie die Eingabe");
            Pruefe.Gleich(1400.0, Math.Round(seite.VerlaufScroller.ActualWidth, 1), "Die Bildlaufleiste steht am rechten Rand der Seite.");

            Layout(seite, 600, 900);
            Pruefe.Gleich(32.0, Ecke(titel, seite).X);
            Pruefe.Gleich(32.0, Ecke(untertitel, seite).X);
            Pruefe.Gleich(600.0 - 64, Math.Round(eingabe.ActualWidth, 1));
            seite.Dispose();
        });
    }

    [Test(Kategorie = "ui")]
    public void FrageZuFundFuelltNurDasEingabefeld()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            var seite = new AssistentSeite(t.Vm);
            await AbarbeitenAsync();
            var fokus = 0;
            t.Vm.EingabeFokusAngefordert += () => fokus++;

            seite.FrageZuFund(FundId, "Updater im Autostart");
            var erwartet = "Was hältst du von diesem Fund: Updater im Autostart (" + FundId + ")?";
            Pruefe.Gleich(erwartet, t.Vm.Eingabe);
            Pruefe.Gleich(erwartet, seite.EingabeFeld.Text, "Das Eingabefeld zeigt die Frage.");
            Pruefe.Gleich(1, fokus, "Die Seite soll das Eingabefeld fokussieren.");

            foreach (var falsch in new[] { "", "-Schnell", FundId + " ", FundId + Rlo, "../" + FundId, "PERS_1a2b3c4d", new string('A', 81) })
            {
                seite.FrageZuFund(falsch, "anderer Titel");
            }
            seite.FrageZuFund(null!, "anderer Titel");
            Pruefe.Gleich(erwartet, t.Vm.Eingabe, "Ungültige Ids werden ignoriert.");
            Pruefe.Gleich(1, fokus);

            seite.FrageZuFund(FundId, "Up" + Rlo + "dater\nneu\tx");
            Pruefe.Gleich("Was hältst du von diesem Fund: Up⟦U+202E⟧dater neu x (" + FundId + ")?", t.Vm.Eingabe);

            seite.FrageZuFund(FundId, new string('t', 300));
            Pruefe.Gleich("Was hältst du von diesem Fund: " + new string('t', 200) + "… (" + FundId + ")?", t.Vm.Eingabe);

            seite.FrageZuFund(FundId, "   ");
            Pruefe.Gleich("Was hältst du von diesem Fund: ohne Titel (" + FundId + ")?", t.Vm.Eingabe);
            seite.FrageZuFund(FundId, null!);
            Pruefe.Gleich("Was hältst du von diesem Fund: ohne Titel (" + FundId + ")?", t.Vm.Eingabe);
            Pruefe.Gleich(5, fokus);

            Pruefe.Gleich(0, t.Transport.Starts.Count, "FrageZuFund sendet nicht.");
            Pruefe.Gleich(0, t.Sitzung.Eingaben.Count);
            Pruefe.Gleich(0, t.Vm.Eintraege.Count);

            seite.EingabeFeld.Text = "   ";
            Pruefe.Gleich("   ", t.Vm.Eingabe);
            Pruefe.Falsch(t.Vm.SendenBefehl.CanExecute(null), "Eine leere Frage lässt sich nicht senden.");
            seite.Dispose();
        });
    }

    [Test(Kategorie = "ui")]
    public void EinwilligungVorDerErstenFrage()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad, einwilligung: false);
            var seite = new AssistentSeite(t.Vm);
            await AbarbeitenAsync();
            t.Sitzung.Zug(new TextDelta("Antwort"), Fertig);
            Pruefe.Falsch(t.Vm.EinwilligungGegeben);
            Pruefe.Falsch(t.Vm.EinwilligungOffen);
            Pruefe.Enthaelt("30 Tage", AssistentViewModel.EinwilligungsText);
            Pruefe.Gleich(AssistentViewModel.EinwilligungsText, t.Vm.EinwilligungsAnzeige, "Erste Zustimmung: der normale Text.");

            t.Senden("Erste Frage");
            Pruefe.Wahr(t.Vm.EinwilligungOffen, "Vor der ersten Frage erscheint die Einwilligung.");

            Layout(seite);
            var knoepfe = Nachfahren(seite).OfType<Button>().ToList();
            var zustimmen = knoepfe.Single(b => Equals(b.Content, "Zustimmen"));
            Pruefe.Wahr(ReferenceEquals(t.Vm.EinwilligenBefehl, zustimmen.Command));
            Pruefe.Wahr(knoepfe.Any(b => Equals(b.Content, "Abbrechen") && ReferenceEquals(b.Command, t.Vm.EinwilligungAbbrechenBefehl)));
            Pruefe.Falsch(knoepfe.Any(b => Equals(b.Content, "Verstanden")));
            Pruefe.Gleich("Erste Frage", t.Vm.Eingabe, "Die Frage bleibt im Eingabefeld.");
            Pruefe.Gleich(0, t.Transport.Starts.Count);

            t.Vm.EinwilligungAbbrechenBefehl.Execute(null);
            Pruefe.Falsch(t.Vm.EinwilligungOffen);
            Pruefe.Falsch(t.Vm.EinwilligungGegeben);
            Pruefe.Falsch(File.Exists(t.EinstellungsDatei), "Abbrechen speichert nichts.");
            Pruefe.Gleich(0, t.Transport.Starts.Count);
            Pruefe.Gleich(0, t.Vm.Eintraege.Count);

            t.Senden("Erste Frage");
            Pruefe.Wahr(t.Vm.EinwilligungOffen);
            t.Vm.EinwilligenBefehl.Execute(null);
            Pruefe.Falsch(t.Vm.EinwilligungOffen);
            Pruefe.Wahr(t.Vm.EinwilligungGegeben);
            await t.FertigAsync(2, "Antwort nach der Einwilligung");
            Pruefe.Gleich<SitzungsEingabe>(new FrageEingabe("Erste Frage"), t.Sitzung.Eingaben.Single());
            Pruefe.Gleich("", t.Vm.Eingabe, "Die gesendete Frage verlässt das Eingabefeld.");
            var gespeichert = t.EinstellungsSpeicher.Laden();
            Pruefe.Wahr(gespeichert.EinwilligungGegeben);
            Pruefe.Gleich(AssistentViewModel.EinwilligungsVersion, gespeichert.EinwilligungVersion);
            Pruefe.NichtNull(gespeichert.EinwilligungZeit);

            t.Sitzung.Zug(new TextDelta("Zweite"), Fertig);
            using var spaeter = t.NeuesViewModel();
            Pruefe.Wahr(spaeter.EinwilligungGegeben);
            spaeter.Eingabe = "Zweite Frage";
            spaeter.SendenBefehl.Execute(null);
            Pruefe.Falsch(spaeter.EinwilligungOffen);
            await Warten.BisAsync(() => !spaeter.Laeuft && spaeter.Eintraege.Count == 2, "Antwort ohne erneute Einwilligung");
            seite.Dispose();
        });
    }

    [Test(Kategorie = "ui")]
    public void OhneSchluesselErscheintEineMeldung()
    {
        Sta.Ausfuehren(() =>
        {
            var t = new UiAufbau(_ordner.Pfad, schluessel: false);
            Pruefe.Falsch(t.Vm.HatSchluessel);
            Pruefe.Wahr(t.Vm.SchluesselPanelSichtbar, "Ohne Schlüssel ist der Bereich immer sichtbar.");
            Pruefe.Gleich("Noch kein Schlüssel eingetragen.", t.Vm.SchluesselText);
            Pruefe.Gleich("Schlüssel speichern", t.Vm.SchluesselSpeichernText);

            t.Vm.DetailsBefehl.Execute(null);
            Pruefe.Wahr(t.Vm.DetailsOffen);
            t.Senden("Frage ohne Schlüssel");
            Pruefe.Falsch(t.Vm.DetailsOffen, "Senden schließt die Details.");
            Pruefe.Gleich("Trag zuerst deinen Anthropic-Schlüssel ein.", t.Vm.Meldung);
            Pruefe.Wahr(t.Vm.HatMeldung);
            Pruefe.Gleich("Frage ohne Schlüssel", t.Vm.Eingabe, "Die Frage bleibt stehen.");
            Pruefe.Gleich(0, t.Transport.Starts.Count);
            Pruefe.Gleich(0, t.Vm.Eintraege.Count);

            t.Vm.MeldungSchliessenBefehl.Execute(null);
            Pruefe.Falsch(t.Vm.HatMeldung);
            t.Senden("Frage ohne Schlüssel");
            Pruefe.Wahr(t.Vm.HatMeldung);

            Pruefe.Falsch(t.Vm.SchluesselSpeichern("kein-schluessel"));
            Pruefe.Wahr(t.Vm.HatMeldung, "Ein falscher Schlüssel lässt die Meldung stehen.");

            Pruefe.Wahr(t.Vm.SchluesselSpeichern(TestSchluessel));
            Pruefe.Null(t.Vm.Meldung, "Nach dem Speichern verschwindet die Meldung.");
            Pruefe.Falsch(t.Vm.HatMeldung);
            Pruefe.Wahr(t.Vm.HatSchluessel);
            Pruefe.Falsch(t.Vm.SchluesselPanelSichtbar);
            return Task.CompletedTask;
        });
    }

    [Test(Kategorie = "ui")]
    public void SchluesselBereichSpeichertErsetztUndLoescht()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad, schluessel: false);
            var seite = new AssistentSeite(t.Vm);
            await AbarbeitenAsync();

            foreach (var (eingabe, meldung) in new[]
            {
                ("", "Bitte trag einen Schlüssel ein."),
                ("   ", "Bitte trag einen Schlüssel ein."),
                ("abc-test-0000-0000", "Der Schlüssel muss mit „sk-ant-“ beginnen."),
                ("sk-ant-test 0000", "Der Schlüssel enthält unerlaubte Zeichen. Erlaubt sind A bis Z, a bis z, 0 bis 9, „-“ und „_“."),
                ("sk-ant-t", "Der Schlüssel ist zu kurz."),
            })
            {
                seite.SchluesselFeld.Password = eingabe;
                SchluesselUebernehmen(seite);
                Pruefe.Gleich(meldung, t.Vm.SchluesselFehler, eingabe);
                Pruefe.Wahr(t.Vm.HatSchluesselFehler);
                Pruefe.Gleich(eingabe, seite.SchluesselFeld.Password);
                Pruefe.Falsch(t.Vm.HatSchluessel);
            }
            Pruefe.Falsch(File.Exists(SchluesselDatei), "Nichts gespeichert.");

            seite.SchluesselFeld.Password = "  " + TestSchluessel + " ";
            SchluesselUebernehmen(seite);
            Pruefe.Gleich("", seite.SchluesselFeld.Password, "Nach dem Speichern ist das Feld leer.");
            Pruefe.Null(t.Vm.SchluesselFehler);
            Pruefe.Wahr(t.Vm.HatSchluessel);
            Pruefe.Gleich("Gespeichert ist ein Schlüssel, der auf …0000 endet.", t.Vm.SchluesselText);
            Pruefe.Gleich("Schlüssel ersetzen", t.Vm.SchluesselSpeichernText);
            Pruefe.Falsch(t.Vm.SchluesselPanelSichtbar, "Mit Schlüssel ist der Bereich zu.");
            Pruefe.Gleich(TestSchluessel, t.Schluessel.Laden(), "Gespeichert ohne Leerzeichen am Rand.");
            KeinSchluesselIn(t.Vm);

            t.Vm.SchluesselBereichBefehl.Execute(null);
            Pruefe.Wahr(t.Vm.SchluesselPanelSichtbar);
            seite.SchluesselFeld.Password = TestSchluessel2;
            SchluesselUebernehmen(seite);
            Pruefe.Gleich("", seite.SchluesselFeld.Password);
            Pruefe.Gleich("Gespeichert ist ein Schlüssel, der auf …0001 endet.", t.Vm.SchluesselText);
            Pruefe.Gleich(TestSchluessel2, t.Schluessel.Laden());
            KeinSchluesselIn(t.Vm);

            t.Vm.SchluesselBereichBefehl.Execute(null);
            seite.SchluesselFeld.Password = "sk-ant-t";
            SchluesselUebernehmen(seite);
            Pruefe.Gleich("Der Schlüssel ist zu kurz.", t.Vm.SchluesselFehler);
            Pruefe.Gleich("sk-ant-t", seite.SchluesselFeld.Password, "Die Eingabe bleibt nach dem Fehler stehen.");
            Pruefe.Gleich(TestSchluessel2, t.Schluessel.Laden(), "Der gespeicherte Schlüssel bleibt.");
            t.Vm.SchluesselSchliessenBefehl.Execute(null);
            Pruefe.Falsch(t.Vm.SchluesselPanelSichtbar);
            Pruefe.Gleich("", seite.SchluesselFeld.Password, "Schließen leert das Feld nach einem Fehler.");
            Pruefe.Null(t.Vm.SchluesselFehler);
            Pruefe.Falsch(t.Vm.HatSchluesselFehler);

            t.Vm.SchluesselBereichBefehl.Execute(null);
            seite.SchluesselFeld.Password = "sk-ant-test-00";
            t.Vm.SchluesselSchliessenBefehl.Execute(null);
            Pruefe.Falsch(t.Vm.SchluesselPanelSichtbar);
            Pruefe.Gleich("", seite.SchluesselFeld.Password, "Schließen leert das Feld.");
            Pruefe.Null(t.Vm.SchluesselFehler);

            Pruefe.EnthaeltNicht("platform.claude.com", AssistentViewModel.SchluesselHinweis);
            Pruefe.Enthaelt("auf der Schlüssel-Seite von Anthropic", AssistentViewModel.SchluesselHinweis);
            Layout(seite);
            var seitenKnopf = Nachfahren(seite).OfType<Button>().Single(b => Equals(b.Content, "Schlüssel-Seite öffnen"));
            Pruefe.Wahr(ReferenceEquals(t.Vm.SchluesselSeiteBefehl, seitenKnopf.Command), "Der Link unter dem Hinweis öffnet die Schlüssel-Seite.");

            var links = new List<string>();
            seite.LinkOeffnenAngefordert += u => links.Add(u.AbsoluteUri);
            t.Vm.SchluesselSeiteBefehl.Execute(null);
            Pruefe.Folge(["https://platform.claude.com/settings/keys"], links);

            Pruefe.Wahr(t.Vm.SchluesselLoeschenBefehl.CanExecute(null));
            t.Vm.SchluesselLoeschenBefehl.Execute(null);
            Pruefe.Falsch(t.Vm.HatSchluessel);
            Pruefe.Null(t.Schluessel.Laden());
            Pruefe.Falsch(File.Exists(SchluesselDatei));
            Pruefe.Wahr(t.Vm.SchluesselPanelSichtbar);
            Pruefe.Gleich("Noch kein Schlüssel eingetragen.", t.Vm.SchluesselText);
            Pruefe.Falsch(t.Vm.SchluesselLoeschenBefehl.CanExecute(null));
            seite.Dispose();
        });
    }

    [Test(Kategorie = "ui")]
    public void SpeicherfehlerNennenKeinenSchluessel()
    {
        Sta.Ausfuehren(() =>
        {
            var basis = _ordner.Datei("kaputt");
            _ordner.Schreiben(Path.Combine("kaputt", "ONIDEV", "Shield", "assistent"), "kein Ordner");
            var t = new UiAufbau(basis, einwilligung: false, schluessel: false);
            Pruefe.Falsch(t.Vm.HatSchluessel);
            Pruefe.Gleich("Der gespeicherte Schlüssel ist nicht lesbar. Trag ihn neu ein.", t.Vm.SchluesselText);

            Pruefe.Falsch(t.Vm.SchluesselSpeichern(TestSchluessel));
            Pruefe.BeginntMit("Der Schlüssel ließ sich nicht speichern.", t.Vm.SchluesselFehler);
            Pruefe.EnthaeltNicht("sk-ant", t.Vm.SchluesselFehler);
            Pruefe.Falsch(t.Vm.HatSchluessel);
            KeinSchluesselIn(t.Vm);

            t.Vm.WebsucheErlaubt = false;
            Pruefe.Gleich("Die Einstellung ließ sich nicht speichern. Sie gilt nur, bis du die App schließt.", t.Vm.Meldung);
            Pruefe.Falsch(t.Vm.WebsucheErlaubt);
            return Task.CompletedTask;
        });
    }

    [Test(Kategorie = "ui")]
    public void LinksGehenNurGefiltertAnDieApp()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            var seite = new AssistentSeite(t.Vm);
            var funde = new List<string>();
            var links = new List<string>();
            seite.FundOeffnenAngefordert += funde.Add;
            seite.LinkOeffnenAngefordert += u => links.Add(u.AbsoluteUri);

            t.Vm.FundLinkAnfordern(FundId);
            foreach (var falsch in new[] { "-Schnell", FundId + Rlo, "../x", "" })
            {
                t.Vm.FundLinkAnfordern(falsch);
            }
            t.Vm.LinkAnfordern(new Uri("https://learn.microsoft.com/de-de/windows"));
            t.Vm.LinkAnfordern(new Uri("http://example.com/"));
            foreach (var falsch in new[]
            {
                "file:///C:/Windows/System32/cmd.exe", @"\\server.invalid\share\x.exe", "https://nutzer:kennwort@example.com/",
                Muster.SkriptLink, "ftp://example.com/x", "ms-settings:privacy",
            })
            {
                t.Vm.LinkAnfordern(new Uri(falsch));
            }
            Pruefe.Folge([FundId], funde);
            Pruefe.Folge(["https://learn.microsoft.com/de-de/windows", "http://example.com/"], links);
            funde.Clear();
            links.Clear();

            t.Sitzung
                .Zug(new TextDelta("Siehe " + FundId + ", [Doku](https://learn.microsoft.com/de-de/windows) und [böse](" + Muster.SkriptLink + ")."),
                    new WerkzeugAufruf("toolu_01", WerkzeugKatalog.FundDetails, "{\"id\":\"" + FundId + "\"}"), WerkzeugeNoetig)
                .Zug(new TextDelta("Fertig."), Fertig);
            t.Senden("Frage");
            await t.FertigAsync(4, "Antwort mit Links");
            Layout(seite);
            var elemente = Nachfahren(seite).ToList();
            var anzeige = elemente.OfType<MarkdownAnzeige>().First();
            var antwortLinks = Links(anzeige.Document).ToList();
            Pruefe.Gleich(2, antwortLinks.Count, "Der Skript-Link bleibt Text.");
            Pruefe.Enthaelt("böse (" + Muster.SkriptLink + ")", DokumentText(anzeige));
            var zeilenLink = Links(elemente.OfType<VerweisZeile>().Single()).Single();

            Klicken(antwortLinks[0]);
            Klicken(antwortLinks[1]);
            Klicken(zeilenLink);
            Pruefe.Folge([FundId, FundId], funde);
            Pruefe.Folge(["https://learn.microsoft.com/de-de/windows"], links);

            anzeige.RaiseEvent(new WebLinkEventArgs(MarkdownAnzeige.WebLinkGeklicktEvent, new Uri("file:///C:/Windows/System32/cmd.exe")));
            anzeige.RaiseEvent(new WebLinkEventArgs(MarkdownAnzeige.WebLinkGeklicktEvent, new Uri(@"\\server.invalid\share\x.exe")));
            anzeige.RaiseEvent(new FundLinkEventArgs(MarkdownAnzeige.FundLinkGeklicktEvent, "-Schnell"));
            MarkdownAnzeige.LinkAusloesen(anzeige, new Hyperlink { Tag = new Uri(Muster.SkriptLink) });
            MarkdownAnzeige.LinkAusloesen(anzeige, new Hyperlink { Tag = new Uri("https://nutzer:kennwort@example.com/") });
            MarkdownAnzeige.LinkAusloesen(anzeige, new Hyperlink { Tag = FundId });
            MarkdownAnzeige.LinkAusloesen(anzeige, new Hyperlink { NavigateUri = new Uri("https://example.com/") });
            Pruefe.Folge([FundId, FundId], funde, "Nichts Ungeprüftes kommt bei der App an.");
            Pruefe.Folge(["https://learn.microsoft.com/de-de/windows"], links);

            MarkdownAnzeige.LinkAusloesen(anzeige, new Hyperlink { Tag = new Uri("https://example.com/a") });
            Pruefe.Folge(["https://learn.microsoft.com/de-de/windows", "https://example.com/a"], links);
            seite.Dispose();
        });
    }

    [Test(Kategorie = "ui")]
    public void PufferWirdErstBeimUebernehmenSichtbar()
    {
        Sta.Ausfuehren(() =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            var antwort = new ClaudeAntwort(AssistentModelle.Fable, istFortsetzung: false);
            t.Vm.Steuerung.Verlauf.Hinzufuegen(antwort);
            var eintrag = Pruefe.IstTyp<AntwortEintragViewModel>(t.Vm.Eintraege.Single());
            Pruefe.Wahr(eintrag.Laeuft);
            Pruefe.Wahr(eintrag.ZeigtRolle);
            Pruefe.Gleich("Antwort von Claude Fable 5.2", eintrag.ModellHinweis);
            var textMeldungen = 0;
            eintrag.PropertyChanged += (_, e) =>
            {
                if (string.Equals(e.PropertyName, nameof(AntwortEintragViewModel.Text), StringComparison.Ordinal))
                {
                    textMeldungen++;
                }
            };

            antwort.Puffern("Hallo ");
            antwort.Puffern("Welt");
            Pruefe.Gleich("", eintrag.Text, "Gepufferter Text erscheint erst beim Übernehmen.");
            t.Vm.PufferUebernehmen();
            Pruefe.Gleich("Hallo Welt", eintrag.Text);
            Pruefe.Gleich(1, textMeldungen);
            t.Vm.PufferUebernehmen();
            Pruefe.Gleich(1, textMeldungen, "Ohne neuen Text keine Meldung.");

            antwort.StatusSetzen(AntwortStatus.Fertig);
            Pruefe.Falsch(eintrag.Laeuft);
            Pruefe.Falsch(eintrag.HatStatus);
            t.Vm.PufferUebernehmen();
            antwort.Puffern("!");
            t.Vm.PufferUebernehmen();
            Pruefe.Gleich("Hallo Welt", eintrag.Text, "Fertige Antworten werden nicht mehr abgefragt.");
            Pruefe.Falsch(TaktLaeuft(t.Vm), "Ohne laufende Frage steht der Takt.");
            return Task.CompletedTask;
        });
    }

    [Test(Kategorie = "ui")]
    public void TaktUebernimmtDenPufferUndStoppHaeltAn()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            t.Sitzung.ZugBisAbbruch(new TextDelta("Teil "), new TextDelta("einer Antwort"));
            Pruefe.Falsch(TaktLaeuft(t.Vm));
            t.Senden("Frage");
            await t.Sitzung.Wartet.Task.WaitAsync(Zeitlimit);
            Pruefe.Wahr(t.Vm.Laeuft);
            Pruefe.Wahr(TaktLaeuft(t.Vm), "Während Claude schreibt, läuft der Takt.");
            Pruefe.Falsch(t.Vm.KannModellWaehlen);
            Pruefe.Falsch(t.Vm.KeinLauf);
            Pruefe.Wahr(t.Vm.StoppBefehl.CanExecute(null));
            t.Vm.Eingabe = "nächste Frage";
            Pruefe.Falsch(t.Vm.SendenBefehl.CanExecute(null), "Während einer Antwort wird nicht gesendet.");
            t.Vm.BeispielFrageBefehl.Execute(t.Vm.BeispielFragen[1]);
            Pruefe.Gleich("nächste Frage", t.Vm.Eingabe, "Beispielfragen warten, bis die Antwort fertig ist.");

            var eintrag = t.Vm.Eintraege.OfType<AntwortEintragViewModel>().Single();
            Pruefe.Wahr(eintrag.Laeuft);
            await Warten.BisAsync(() => string.Equals(eintrag.Text, "Teil einer Antwort", StringComparison.Ordinal), "Takt übernimmt den Puffer");
            Pruefe.Wahr(t.Vm.Laeuft);
            Pruefe.Wahr(eintrag.Laeuft);

            t.Vm.StoppBefehl.Execute(null);
            await Warten.BisAsync(() => !t.Vm.Laeuft, "Stopp");
            Pruefe.Gleich("Angehalten.", eintrag.StatusText);
            Pruefe.Wahr(eintrag.HatStatus);
            Pruefe.Gleich("Teil einer Antwort", eintrag.Text);
            var hinweis = Pruefe.IstTyp<HinweisEintragViewModel>(t.Vm.Eintraege[^1]);
            Pruefe.Gleich(GespraechsSteuerung.StoppMeldung, hinweis.Text);
            Pruefe.Falsch(hinweis.IstFehler);
            Pruefe.Falsch(hinweis.HatWiederholung);
            Pruefe.Gleich(1, t.Sitzung.Unterbrechungen);
            Pruefe.Falsch(TaktLaeuft(t.Vm), "Nach dem Stopp steht der Takt.");
            Pruefe.Falsch(t.Vm.StoppBefehl.CanExecute(null));
            Pruefe.Wahr(t.Vm.KannModellWaehlen);
            Pruefe.Wahr(t.Vm.SendenBefehl.CanExecute(null));
        });
    }

    [Test(Kategorie = "ui")]
    public void AblehnungUnterFableBietetOpusAn()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            t.Sitzung
                .Zug(new TextDelta("Dazu "), new ZugEnde(ZugEndeGrund.Abgelehnt) { Kategorie = "cyber" })
                .Zug(new TextDelta("Hier die Einschätzung."), Fertig);
            Pruefe.Gleich(AssistentModelle.Fable, t.Vm.GewaehltesModell);
            t.Senden("Ist updater.exe gefährlich?");
            await t.FertigAsync(3, "Ablehnung");

            var abgelehnt = Pruefe.IstTyp<AntwortEintragViewModel>(t.Vm.Eintraege[1]);
            Pruefe.Gleich("Abgelehnt.", abgelehnt.StatusText);
            var hinweis = Pruefe.IstTyp<HinweisEintragViewModel>(t.Vm.Eintraege[2]);
            Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „cyber“: Cybersicherheit).", hinweis.Text);
            Pruefe.Wahr(hinweis.IstFehler);
            Pruefe.Wahr(hinweis.HatWiederholung);
            Pruefe.Gleich("Mit Claude Opus 5.5 erneut fragen", hinweis.WiederholungsText);
            Pruefe.Wahr(hinweis.WiederholenBefehl.CanExecute(null));

            var seite = new AssistentSeite(t.Vm);
            await AbarbeitenAsync();
            var einstellungenVorher = File.ReadAllText(t.EinstellungsDatei);
            t.Vm.Eingabe = "angefangene Frage";
            hinweis.WiederholenBefehl.Execute(null);
            Pruefe.Falsch(hinweis.HatWiederholung, "Der Knopf verschwindet nach dem Klick.");
            Pruefe.Falsch(hinweis.WiederholenBefehl.CanExecute(null));
            Pruefe.Gleich(AssistentModelle.Fable, t.Vm.GewaehltesModell, "Die Wiederholung ändert die Modellwahl nicht.");
            await t.FertigAsync(5, "Antwort von Opus");

            Pruefe.Gleich("angefangene Frage", t.Vm.Eingabe, "Die Wiederholung lässt das Eingabefeld in Ruhe.");
            Pruefe.Gleich(1, t.Transport.Starts.Count, "Dieselbe Sitzung, nur für diese Antwort mit Opus.");
            Pruefe.Gleich(AssistentModelle.Opus, t.Sitzung.Optionen.Single().Modell);
            Pruefe.Gleich<SitzungsEingabe>(
                new FrageEingabe("Ist updater.exe gefährlich?") { WiederholtMit = AssistentModelle.Opus }, t.Sitzung.Eingaben[1]);
            var opus = Pruefe.IstTyp<AntwortEintragViewModel>(t.Vm.Eintraege[4]);
            Pruefe.Gleich("Hier die Einschätzung.", opus.Text);
            Pruefe.Gleich("Antwort von Claude Opus 5.5", opus.ModellHinweis);
            Pruefe.Falsch(opus.HatStatus);

            var erste = Pruefe.IstTyp<NutzerEintragViewModel>(t.Vm.Eintraege[0]);
            Pruefe.Falsch(erste.IstWiederholung);
            Pruefe.Gleich("", erste.WiederholungsHinweis);
            var wiederholt = Pruefe.IstTyp<NutzerEintragViewModel>(t.Vm.Eintraege[3]);
            Pruefe.Gleich("Ist updater.exe gefährlich?", wiederholt.Text);
            Pruefe.Wahr(wiederholt.IstWiederholung);
            Pruefe.Gleich("Mit Claude Opus 5.5 wiederholt, nur für diese Antwort.", wiederholt.WiederholungsHinweis);
            Layout(seite);
            var vermerke = Nachfahren(seite).OfType<TextBlock>()
                .Where(b => b.Text == wiederholt.WiederholungsHinweis && b.Visibility == Visibility.Visible)
                .ToList();
            Pruefe.Gleich(1, vermerke.Count, "Der Vermerk steht sichtbar bei der wiederholten Frage.");

            Pruefe.Gleich(AssistentModelle.Fable, t.Vm.GewaehltesModell);
            Pruefe.Gleich(einstellungenVorher, File.ReadAllText(t.EinstellungsDatei), "Die Einstellungen bleiben unverändert.");
            using (var spaeter = t.NeuesViewModel())
            {
                Pruefe.Gleich(AssistentModelle.Fable, spaeter.GewaehltesModell);
            }

            hinweis.WiederholenBefehl.Execute(null);
            Pruefe.Gleich(2, t.Sitzung.Eingaben.Count);

            t.Sitzung.Zug(new TextDelta("Wieder von Fable."), Fertig);
            t.Senden("Und jetzt?");
            await t.FertigAsync(7, "Antwort von Fable");
            Pruefe.Gleich(1, t.Transport.Starts.Count);
            Pruefe.Folge([AssistentModelle.Opus, AssistentModelle.Fable], t.Sitzung.Optionen.Select(o => o.Modell));
            Pruefe.Falsch(Pruefe.IstTyp<NutzerEintragViewModel>(t.Vm.Eintraege[5]).IstWiederholung);
            Pruefe.Gleich("Antwort von Claude Fable 5.2", Pruefe.IstTyp<AntwortEintragViewModel>(t.Vm.Eintraege[6]).ModellHinweis);
            seite.Dispose();
        });
    }

    [Test(Kategorie = "ui")]
    public void OhneSitzungErscheintEinHinweisImVerlauf()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            t.Transport.StartFehler = new AssistentTransportFehler(FehlerArt.KeinSchluessel);
            t.Senden("Frage");
            await t.FertigAsync(2, "Hinweis");
            Pruefe.IstTyp<NutzerEintragViewModel>(t.Vm.Eintraege[0]);
            var hinweis = Pruefe.IstTyp<HinweisEintragViewModel>(t.Vm.Eintraege[1]);
            Pruefe.Gleich(FehlerAbbildung.Text(FehlerArt.KeinSchluessel), hinweis.Text);
            Pruefe.Wahr(hinweis.IstFehler);
            Pruefe.Falsch(hinweis.HatWiederholung);
            Pruefe.Null(t.Vm.Meldung);
            Pruefe.Falsch(t.Vm.Steuerung.HatSitzung);
            Pruefe.Gleich("", t.Vm.Eingabe);
            Pruefe.Gleich("Gespräch löschen? Der Verlauf wird hier gelöscht.", t.Vm.LoeschFrage);
        });
    }

    [Test(Kategorie = "ui")]
    public void GespeichertesGespraechErscheintBeimStart()
    {
        Sta.Ausfuehren(async () =>
        {
            var gespeichert = new FakeSitzung();
            var antwort = new ClaudeAntwort(AssistentModelle.Opus, istFortsetzung: false);
            antwort.Puffern("Alte Antwort");
            antwort.StatusSetzen(AntwortStatus.Fertig);
            var transport = new FakeTransport
            {
                Gespeichert = new GeladenesGespraech(gespeichert, [new NutzerNachricht("Alte Frage"), antwort], new NutzungEreignis(500, 50, 0, 0)),
                LadeTor = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously),
            };
            var t = new UiAufbau(_ordner.Pfad, transport: transport);
            var seite = new AssistentSeite(t.Vm);
            Layout(seite);

            Pruefe.Wahr(t.Vm.Laedt);
            Pruefe.Falsch(t.Vm.IstLeer);
            Pruefe.Falsch(t.Vm.HatEintraege);
            Pruefe.Gleich("Das letzte Gespräch wird geladen …", AssistentViewModel.LadeText);
            var ladeHinweis = Nachfahren(seite).OfType<TextBlock>().Single(b => b.Text == AssistentViewModel.LadeText);
            Pruefe.Wahr(Sichtbar(ladeHinweis, seite), "Der Ladehinweis erscheint sofort.");
            Pruefe.Falsch(Nachfahren(seite).OfType<Button>().Any(b => b.Content is string s && t.Vm.BeispielFragen.Contains(s) && Sichtbar(b, seite)));
            t.Vm.Eingabe = "Neue Frage";
            Pruefe.Falsch(t.Vm.SendenBefehl.CanExecute(null), "Während des Ladens ist Senden gesperrt.");
            t.Vm.SendenBefehl.Execute(null);
            Pruefe.Gleich("Neue Frage", t.Vm.Eingabe, "Auch ein direkter Aufruf sendet während des Ladens nichts.");
            Pruefe.Falsch(t.Vm.EinwilligungOffen);
            Pruefe.Gleich(0, transport.Starts.Count);
            Pruefe.Gleich(0, gespeichert.Eingaben.Count);

            transport.LadeTor.SetResult();
            await Warten.BisAsync(() => !t.Vm.Laedt, "Das gespeicherte Gespräch ist geladen.");
            Layout(seite);
            Pruefe.Gleich(1, transport.Ladungen);
            Pruefe.Gleich(2, t.Vm.Eintraege.Count);
            Pruefe.Gleich("Alte Antwort", Pruefe.IstTyp<AntwortEintragViewModel>(t.Vm.Eintraege[1]).Text);
            Pruefe.Falsch(Sichtbar(ladeHinweis, seite));
            Pruefe.Wahr(t.Vm.Steuerung.HatSitzung);
            Pruefe.Wahr(t.Vm.HatVerbrauch);
            Pruefe.Null(t.Vm.Meldung);
            Pruefe.Wahr(t.Vm.SendenBefehl.CanExecute(null), "Nach dem Laden lässt sich wieder senden.");
            Pruefe.Gleich(
                "Gespräch löschen? Der Verlauf wird auf diesem PC gelöscht. Das lässt sich nicht rückgängig machen.",
                t.Vm.LoeschFrage);
            seite.Dispose();

            var kaputt = new FakeTransport { LadeFehler = new InvalidDataException("Die Gesprächsdatei ist beschädigt.") };
            var k = new UiAufbau(_ordner.Pfad, transport: kaputt);
            Pruefe.Gleich("Das gespeicherte Gespräch ließ sich nicht laden. Die Gesprächsdatei ist beschädigt.", k.Vm.Meldung);
            Pruefe.Wahr(k.Vm.IstLeer);
            Pruefe.Falsch(k.Vm.Steuerung.HatSitzung);

            var langsam = new FakeTransport
            {
                LadeFehler = new IOException("Datei gesperrt"),
                LadeTor = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously),
            };
            var l = new UiAufbau(_ordner.Pfad, transport: langsam);
            Pruefe.Null(l.Vm.Meldung);
            Pruefe.Wahr(l.Vm.Laedt);
            langsam.LadeTor.SetResult();
            await Warten.BisAsync(() => !l.Vm.Laedt, "Laden gescheitert");
            Pruefe.Gleich("Das gespeicherte Gespräch ließ sich nicht laden. Datei gesperrt", l.Vm.Meldung);
            Pruefe.Wahr(l.Vm.IstLeer);
            l.Vm.Eingabe = "Neue Frage";
            Pruefe.Wahr(l.Vm.SendenBefehl.CanExecute(null), "Die nächste Frage beginnt ein neues Gespräch.");
        });
    }

    [Test(Kategorie = "ui")]
    public void GeaenderterHinweisWirdEinmalNeuBestaetigt()
    {
        Sta.Ausfuehren(async () =>
        {
            var speicher = new AssistentEinstellungenSpeicher(new SichererSpeicher(_ordner.Pfad, "ONIDEV", "Shield", "assistent"));
            speicher.Speichern(new AssistentEinstellungen { EinwilligungGegeben = true, EinwilligungZeit = DateTimeOffset.Now.AddDays(-3) });
            var t = new UiAufbau(_ordner.Pfad, einwilligung: false);
            var seite = new AssistentSeite(t.Vm);
            await AbarbeitenAsync();
            t.Sitzung.Zug(new TextDelta("Antwort"), Fertig);
            Pruefe.Falsch(t.Vm.EinwilligungGegeben, "Zugestimmt wurde nur einem früheren Text.");
            Pruefe.Gleich(AssistentViewModel.EinwilligungsTextGeaendert, t.Vm.EinwilligungsAnzeige);
            foreach (var teil in new[] { "nur auf diesem PC", "Daten aus deinen Scans", "Ausschnitte aus Dateien", "Claude Fable 5.2", "30 Tagen" })
            {
                Pruefe.Enthaelt(teil, t.Vm.EinwilligungsAnzeige);
            }
            Pruefe.BeginntMit("Der Hinweis zur Datenweitergabe hat sich seit deiner Zustimmung geändert.", t.Vm.EinwilligungsAnzeige);

            t.Senden("Frage nach dem Update");
            Pruefe.Wahr(t.Vm.EinwilligungOffen, "Der neue Text wird einmal bestätigt.");
            Pruefe.Gleich(0, t.Transport.Starts.Count);
            Layout(seite);
            var text = Nachfahren(seite).OfType<TextBlock>().Single(b => b.Text == AssistentViewModel.EinwilligungsTextGeaendert);
            Pruefe.Wahr(Sichtbar(text, seite), "Das Panel zeigt den geänderten Text.");

            t.Vm.EinwilligenBefehl.Execute(null);
            await t.FertigAsync(2, "Antwort nach der neuen Zustimmung");
            Pruefe.Wahr(t.Vm.EinwilligungGegeben);
            Pruefe.Gleich(AssistentViewModel.EinwilligungsText, t.Vm.EinwilligungsAnzeige);
            Pruefe.Gleich(16, AssistentViewModel.EinwilligungsVersion.Length);
            Pruefe.Gleich(AssistentViewModel.EinwilligungsVersion, speicher.Laden().EinwilligungVersion);

            t.Sitzung.Zug(new TextDelta("Zweite"), Fertig);
            using (var spaeter = t.NeuesViewModel())
            {
                Pruefe.Wahr(spaeter.EinwilligungGegeben);
                spaeter.Eingabe = "Zweite Frage";
                spaeter.SendenBefehl.Execute(null);
                Pruefe.Falsch(spaeter.EinwilligungOffen);
                await Warten.BisAsync(() => !spaeter.Laeuft && spaeter.Eintraege.Count == 2, "Antwort ohne erneute Einwilligung");
            }

            var einstellungen = speicher.Laden();
            einstellungen.EinwilligungVersion = "0123456789abcdef";
            speicher.Speichern(einstellungen);
            using var naechste = t.NeuesViewModel();
            Pruefe.Falsch(naechste.EinwilligungGegeben);
            naechste.Eingabe = "Dritte Frage";
            naechste.SendenBefehl.Execute(null);
            Pruefe.Wahr(naechste.EinwilligungOffen);
            Pruefe.Gleich(AssistentViewModel.EinwilligungsTextGeaendert, naechste.EinwilligungsAnzeige);
            seite.Dispose();
        });
    }

    [Test(Kategorie = "ui")]
    public void NeuesGespraechVerbrauchUndLoeschen()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            Pruefe.Wahr(t.Vm.IstLeer);
            Pruefe.Falsch(t.Vm.NeuesGespraechBefehl.CanExecute(null));
            Pruefe.Falsch(t.Vm.GespraechLoeschenBefehl.CanExecute(null));
            Pruefe.Falsch(t.Vm.HatVerbrauch);

            t.Sitzung
                .Zug(new TextDelta("Erste Antwort"), new NutzungEreignis(1000, 300, 150, 50), new NutzungEreignis(0, 40, 0, 0), Fertig)
                .Zug(new TextDelta("Zweite Antwort"), Fertig);
            t.Senden("Erste Frage");
            await t.FertigAsync(2, "erste Antwort");
            Pruefe.Gleich("Verbrauch dieses Gesprächs: 1.200 Tokens Eingabe, 340 Tokens Ausgabe", t.Vm.VerbrauchText);
            Pruefe.Wahr(t.Vm.HatVerbrauch);
            Pruefe.Falsch(t.Vm.IstLeer);
            Pruefe.Wahr(t.Vm.NeuesGespraechBefehl.CanExecute(null));
            Pruefe.Wahr(t.Vm.GespraechLoeschenBefehl.CanExecute(null));

            t.Vm.GespraechLoeschenBefehl.Execute(null);
            Pruefe.Wahr(t.Vm.LoeschBestaetigungOffen);
            Pruefe.Gleich(
                "Gespräch löschen? Der Verlauf wird auf diesem PC gelöscht. Das lässt sich nicht rückgängig machen.",
                t.Vm.LoeschFrage);
            t.Vm.LoeschenAbbrechenBefehl.Execute(null);
            Pruefe.Falsch(t.Vm.LoeschBestaetigungOffen);
            Pruefe.Gleich(0, t.Sitzung.Loeschungen);
            Pruefe.Gleich(2, t.Vm.Eintraege.Count);

            t.Vm.NeuesGespraechBefehl.Execute(null);
            await Warten.BisAsync(() => t.Vm.IstLeer, "neues Gespräch");
            Pruefe.Gleich(1, t.Sitzung.Loeschungen);
            Pruefe.Gleich(1, t.Sitzung.Entsorgungen);
            Pruefe.Null(t.Vm.Meldung);
            Pruefe.Falsch(t.Vm.Steuerung.HatSitzung);
            Pruefe.Gleich("", t.Vm.VerbrauchText);
            Pruefe.Falsch(t.Vm.HatVerbrauch);
            Pruefe.Gleich("Gespräch löschen? Der Verlauf wird hier gelöscht.", t.Vm.LoeschFrage);
            Pruefe.Falsch(t.Vm.NeuesGespraechBefehl.CanExecute(null));

            t.Senden("Zweite Frage");
            await t.FertigAsync(2, "zweite Antwort");
            Pruefe.Gleich(2, t.Transport.Starts.Count, "Neues Gespräch, neue Sitzung.");
            t.Sitzung.LoeschFehler = new IOException("Testfehler");
            t.Vm.GespraechLoeschenBefehl.Execute(null);
            t.Vm.LoeschenBestaetigenBefehl.Execute(null);
            await Warten.BisAsync(() => t.Vm.HatMeldung, "Meldung nach gescheitertem Löschen");
            Pruefe.Gleich("Das Gespräch ließ sich auf diesem PC nicht löschen. Testfehler", t.Vm.Meldung);
            Pruefe.Gleich(2, t.Vm.Eintraege.Count, "Der Verlauf bleibt.");
            Pruefe.Wahr(t.Vm.Steuerung.HatSitzung);

            t.Sitzung.LoeschFehler = null;
            t.Vm.GespraechLoeschenBefehl.Execute(null);
            Pruefe.Wahr(t.Vm.LoeschBestaetigungOffen);
            t.Vm.LoeschenBestaetigenBefehl.Execute(null);
            await Warten.BisAsync(() => t.Vm.IstLeer, "gelöscht");
            Pruefe.Gleich(2, t.Sitzung.Loeschungen);
            Pruefe.Falsch(t.Vm.LoeschBestaetigungOffen);
            Pruefe.Null(t.Vm.Meldung);
            Pruefe.Falsch(t.Vm.Steuerung.HatSitzung);
        });
    }

    [Test(Kategorie = "ui")]
    public void ModellUndWebsucheWerdenGespeichertUndWeitergegeben()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            Pruefe.Gleich(AssistentModelle.Fable, t.Vm.GewaehltesModell, "Standard ist Claude Fable 5.2.");
            Pruefe.Wahr(t.Vm.WebsucheErlaubt);
            Pruefe.Folge([AssistentModelle.Fable, AssistentModelle.Opus], t.Vm.Modelle);
            Pruefe.Folge(["Claude Fable 5.2, stärkstes Modell", "Claude Opus 5.5, günstiger"], t.Vm.Modelle.Select(m => m.ToString()));

            t.Vm.GewaehltesModell = AssistentModelle.Opus;
            t.Vm.WebsucheErlaubt = false;
            t.Vm.GewaehltesModell = null!;
            Pruefe.Gleich(AssistentModelle.Opus, t.Vm.GewaehltesModell, "null wird ignoriert.");
            var gespeichert = t.EinstellungsSpeicher.Laden();
            Pruefe.Gleich("claude-opus-5-5", gespeichert.Modell);
            Pruefe.Falsch(gespeichert.WebsucheErlaubt);
            using (var spaeter = t.NeuesViewModel())
            {
                Pruefe.Gleich(AssistentModelle.Opus, spaeter.GewaehltesModell);
                Pruefe.Falsch(spaeter.WebsucheErlaubt);
            }

            t.Sitzung.Zug(new TextDelta("a"), Fertig).Zug(new TextDelta("b"), Fertig);
            t.Senden("Frage");
            await t.FertigAsync(2, "erste Antwort");
            var start = t.Transport.Starts.Single();
            Pruefe.Gleich(AssistentModelle.Opus, start.Modell);
            Pruefe.Falsch(start.WebsucheErlaubt);

            t.Vm.GewaehltesModell = AssistentModelle.Fable;
            t.Vm.WebsucheErlaubt = true;
            t.Senden("Noch eine Frage");
            await t.FertigAsync(4, "zweite Antwort");
            Pruefe.Gleich(1, t.Transport.Starts.Count);
            var neu = t.Sitzung.Optionen.Single();
            Pruefe.Gleich(AssistentModelle.Fable, neu.Modell);
            Pruefe.Wahr(neu.WebsucheErlaubt);

            var einstellungen = t.EinstellungsSpeicher.Laden();
            einstellungen.Modell = "claude-unbekannt";
            t.EinstellungsSpeicher.Speichern(einstellungen);
            using (var dritte = t.NeuesViewModel())
            {
                Pruefe.Gleich(AssistentModelle.Standard, dritte.GewaehltesModell);
            }
            Pruefe.EnthaeltNicht("sk-ant", File.ReadAllText(t.EinstellungsDatei), "Die Einstellungen enthalten nie den Schlüssel.");
        });
    }

    [Test(Kategorie = "ui")]
    public void EntsorgenBeendetDenLaufUndLeertDasSchluesselfeld()
    {
        Sta.Ausfuehren(async () =>
        {
            var t = new UiAufbau(_ordner.Pfad);
            var seite = new AssistentSeite(t.Vm);
            t.Sitzung.ZugBisAbbruch(new TextDelta("x"));
            t.Senden("Frage");
            await t.Sitzung.Wartet.Task.WaitAsync(Zeitlimit);
            seite.SchluesselFeld.Password = TestSchluessel2;

            seite.Dispose();
            Pruefe.Gleich("", seite.SchluesselFeld.Password);
            await Warten.BisAsync(() => t.Sitzung.Entsorgungen == 1, "Sitzung entsorgt");
            Pruefe.Falsch(t.Vm.Steuerung.Laeuft);
            Pruefe.Gleich(1, t.Sitzung.Unterbrechungen);
            Pruefe.Gleich(0, t.Sitzung.Loeschungen, "Schließen löscht den Verlauf nicht.");
            Pruefe.Falsch(TaktLaeuft(t.Vm));

            seite.Dispose();
            Pruefe.Gleich(1, t.Sitzung.Entsorgungen, "Zweites Dispose tut nichts.");
        });
    }

    private static async Task AbarbeitenAsync() => await Dispatcher.Yield(DispatcherPriority.Background);

    private static void Layout(FrameworkElement element, double breite = 1000, double hoehe = 900)
    {
        element.Measure(new Size(breite, hoehe));
        element.Arrange(new Rect(0, 0, breite, hoehe));
        element.UpdateLayout();
    }

    private static Point Ecke(UIElement element, UIElement seite)
    {
        var punkt = element.TranslatePoint(new Point(0, 0), seite);
        return new Point(Math.Round(punkt.X, 1), Math.Round(punkt.Y, 1));
    }

    private static bool Sichtbar(DependencyObject element, DependencyObject seite)
    {
        for (DependencyObject? e = element; e is not null && !ReferenceEquals(e, seite); e = VisualTreeHelper.GetParent(e))
        {
            if (e is UIElement { Visibility: not Visibility.Visible })
            {
                return false;
            }
        }
        return true;
    }

    private static IEnumerable<DependencyObject> Nachfahren(DependencyObject wurzel)
    {
        var anzahl = VisualTreeHelper.GetChildrenCount(wurzel);
        for (var i = 0; i < anzahl; i++)
        {
            var kind = VisualTreeHelper.GetChild(wurzel, i);
            yield return kind;
            foreach (var n in Nachfahren(kind))
            {
                yield return n;
            }
        }
    }

    private static IEnumerable<Hyperlink> Links(DependencyObject wurzel)
    {
        foreach (var kind in LogicalTreeHelper.GetChildren(wurzel).OfType<DependencyObject>())
        {
            if (kind is Hyperlink link)
            {
                yield return link;
            }
            foreach (var l in Links(kind))
            {
                yield return l;
            }
        }
    }

    private static string DokumentText(MarkdownAnzeige anzeige) =>
        new TextRange(anzeige.Document.ContentStart, anzeige.Document.ContentEnd).Text;

    private static void Klicken(Hyperlink link)
    {
        var peer = ContentElementAutomationPeer.CreatePeerForElement(link);
        Pruefe.IstTyp<IInvokeProvider>(peer?.GetPattern(PatternInterface.Invoke)).Invoke();
    }

    private static bool TaktLaeuft(AssistentViewModel vm) =>
        Pruefe.IstTyp<DispatcherTimer>(typeof(AssistentViewModel)
            .GetField("_takt", BindingFlags.Instance | BindingFlags.NonPublic)?.GetValue(vm)).IsEnabled;

    private static void SchluesselUebernehmen(AssistentSeite seite) =>
        Pruefe.NichtNull(typeof(AssistentSeite).GetMethod("SchluesselUebernehmen", BindingFlags.Instance | BindingFlags.NonPublic))
            .Invoke(seite, null);

    private static void KeinSchluesselIn(AssistentViewModel vm)
    {
        const BindingFlags Alle = BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;
        var texte = typeof(AssistentViewModel).GetProperties(Alle)
            .Where(p => p.PropertyType == typeof(string) && p.GetIndexParameters().Length == 0)
            .Select(p => (p.Name, Wert: (string?)p.GetValue(vm)))
            .Concat(typeof(AssistentViewModel).GetFields(Alle)
                .Where(f => f.FieldType == typeof(string))
                .Select(f => (f.Name, Wert: (string?)f.GetValue(vm))))
            .ToList();
        Pruefe.Wahr(texte.Count >= 10, "Es werden Texte geprüft.");
        foreach (var (name, wert) in texte)
        {
            Pruefe.EnthaeltNicht("sk-ant-test", wert, name);
            Pruefe.EnthaeltNicht("test-000", wert, name);
        }
    }
}
