using System.Buffers.Binary;
using System.Text;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class PfadPruefungTests
{
    private const string Guid1 = "Volume{0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0}";

    private static string? Form(string? pfad, StubPfadSystem? sys = null) => PfadPruefung.Grund(pfad, sys ?? new StubPfadSystem(), linksPruefen: false);

    private static string? MitLinks(string? pfad, StubPfadSystem sys) => PfadPruefung.Grund(pfad, sys, linksPruefen: true);

    [Test]
    public void UncUndGeraeteformenSindNetzwerk()
    {
        string[] netz =
        [
            @"\\server\share", @"\\server\share\ordner", "//server/share", @"\/server\share", @"/\server\share",
            @"\\localhost\c$", @"\\127.0.0.1\c$\x", @"\\host@SSL\DavWWWRoot\x", @"\\host@8080\x", @"\\[::1]\c$",
            @"\\?\UNC\server\share", @"\\?\unc\server\share", @"\\.\UNC\server\share", @"\??\UNC\server\share", @"\??\unc\server",
            @"\\?\GLOBALROOT\Device\Mup\server\share", @"\\?\GLOBALROOT\Device\HarddiskVolume1\x", @"\Device\Mup\server\share",
            "/Device/Mup/server", @"\device\lanmanredirector\x",
            "file://server/share", "file:///C:/x", "file:C:\\x", "http://server/x", "https://server/x", "webdav://x",
            @"\\.\pipe\x", "\\\\?\\C\u200B:\\x", "\\\\?\\\u200BC:\\x", "  \"\\\\server\\share\"  ",
        ];
        foreach (var p in netz)
        {
            Pruefe.NichtNull(Form(p), p);
            Pruefe.NichtNull(MitLinks(p, new StubPfadSystem()), p);
        }
        Pruefe.Enthaelt("UNC", Form(@"\\server\share"));
        Pruefe.Enthaelt("URL", Form("https://server/x"));
        Pruefe.Enthaelt("Gerätepfad", Form(@"\\?\GLOBALROOT\Device\Mup\server\share"));
    }

    [Test]
    public void GeraetepfadMitPunktPunktWirdWieWindowsNormalisiert()
    {
        var sys = new StubPfadSystem();
        sys.Voll[@"\\.\C:\..\UNC\server\share"] = @"\\.\UNC\server\share";
        Pruefe.Enthaelt("UNC", Form(@"\\.\C:\..\UNC\server\share", sys));
        sys.Voll[@"\\.\C:\x\..\y"] = @"\\.\C:\y";
        Pruefe.Null(Form(@"\\.\C:\x\..\y", sys));
        Pruefe.Wahr(PfadPruefung.IstNetzwerkForm(@"\\.\C:\..\UNC\server\share"));
        Pruefe.Wahr(PfadPruefung.IstNetzwerkpfad(@"\\.\C:\..\UNC\server\share"));
    }

    [Test]
    public void LokaleFormenSindKeinNetzwerk()
    {
        string?[] lokal =
        [
            null, "", "   ", @"C:\x", "c:/x/y", @"C:\", @"C:\Program Files\x", "\"C:\\x\"", @"\\?\C:\x", @"\\?\c:\x", @"\\?\C:",
            @"\\.\C:\x", @"\\?\" + Guid1 + @"\x", @"\\?\" + Guid1, @"\??\C:\x",
        ];
        foreach (var p in lokal)
        {
            Pruefe.Null(Form(p), p ?? "null");
            Pruefe.Null(MitLinks(p, new StubPfadSystem()), p ?? "null");
        }
        Pruefe.Falsch(PfadPruefung.IstNetzwerkpfad(null));
        Pruefe.Falsch(PfadPruefung.IstNetzwerkForm(" "));
    }

    [Test]
    public void LaufwerkeNachTypUndZuordnung()
    {
        var sys = new StubPfadSystem();
        sys.Typen['Z'] = DriveType.Network;
        sys.Typen['U'] = DriveType.Unknown;
        sys.Dos["R:"] = @"\Device\LanmanRedirector\;R:000000000001a2b3\server\share";
        sys.Dos["M:"] = @"\Device\Mup\;M:0000000000012345\server\share";
        sys.Dos["W:"] = @"\Device\WebDavRedirector\;W:0000000000012345\server\DavWWWRoot";
        sys.Dos["V:"] = @"\Device\FremderRedirector\;V:0000000000012345\server\share";
        sys.Dos["S:"] = @"\??\UNC\server\share";
        sys.Dos["T:"] = @"\??\C:\lokal";
        sys.Dos["Q:"] = @"\??\Q:\";
        sys.Dos["A:"] = @"\??\B:\x";
        sys.Dos["B:"] = @"\DosDevices\UNC\server\x";
        sys.Dos["G:"] = @"\GLOBAL??\Z:\x";
        sys.Dos[Guid1] = @"\??\UNC\server\x";

        foreach (var p in new[] { @"Z:\x", "z:/x", @"\\?\Z:\x", @"\??\z:\x", "Z:", "Z:relativ" })
        {
            Pruefe.Enthaelt("Netzlaufwerk Z:", Form(p, sys), p);
        }
        Pruefe.Enthaelt("unbekannten Typ", Form(@"U:\x", sys));
        foreach (var l in new[] { 'R', 'M', 'W', 'V' })
        {
            Pruefe.Enthaelt($"Netzlaufwerk {l}:", Form(l + @":\x", sys), l.ToString());
        }
        Pruefe.Enthaelt("Laufwerk S: zeigt auf", Form(@"S:\x", sys));
        Pruefe.Enthaelt("Laufwerk S: zeigt auf", Form(@"\\?\S:\x", sys));
        Pruefe.Null(Form(@"T:\x", sys), "subst auf einen lokalen Ordner");
        Pruefe.NichtNull(Form(@"Q:\x", sys), "subst auf sich selbst (endet, nicht pruefbar)");
        Pruefe.NichtNull(Form(@"A:\x", sys), "Kette A: -> B: -> UNC");
        Pruefe.Enthaelt("Netzlaufwerk Z:", Form(@"G:\x", sys));
        Pruefe.NichtNull(Form(@"\\?\" + Guid1 + @"\x", sys), "Volume mit Ziel im Netz");
        Pruefe.Null(Form(@"D:\x", sys));
    }

    [Test]
    public void RelativePfadeWieWindowsNormalisiert()
    {
        var sys = new StubPfadSystem();
        sys.Typen['Z'] = DriveType.Network;
        sys.Voll[@"ordner\x"] = @"\\server\share\cwd\ordner\x";
        sys.Voll[@"ordner\y"] = @"C:\cwd\ordner\y";
        sys.Voll[@"\ohne\laufwerk"] = @"Z:\ohne\laufwerk";
        sys.Voll["C:relativ"] = @"C:\cwd\relativ";
        sys.Voll[@"1:\x"] = @"1:\x";
        sys.Voll["kaputt"] = null;

        Pruefe.Enthaelt("UNC", Form(@"ordner\x", sys), "Arbeitsverzeichnis im Netz");
        Pruefe.Null(Form(@"ordner\y", sys));
        Pruefe.Enthaelt("Netzlaufwerk Z:", Form(@"\ohne\laufwerk", sys));
        Pruefe.Null(Form("C:relativ", sys));
        Pruefe.Enthaelt("nicht auswertbar", Form(@"1:\x", sys));
        Pruefe.Enthaelt("nicht auswertbar", Form("kaputt", sys));
        Pruefe.Enthaelt("NUL", Form("C:\\x\0y", sys));
    }

    [Test]
    public void SymlinkInsNetzOhneDarunterZuLesen()
    {
        var sys = new StubPfadSystem().Verknuepfung(@"C:\a\link", PfadPruefung.TagSymlink, @"\??\UNC\server\share\x");
        var grund = MitLinks(@"C:\a\link\unter\datei.txt", sys);
        Pruefe.Enthaelt("Link ins Netz", grund);
        Pruefe.Enthaelt(@"C:\a\link", grund);
        Pruefe.Falsch(sys.Zugriffe.Any(z => z.Contains("unter", StringComparison.OrdinalIgnoreCase)), string.Join(" | ", sys.Zugriffe));
        Pruefe.Falsch(sys.Zugriffe.Any(z => z.Contains("server", StringComparison.OrdinalIgnoreCase)), string.Join(" | ", sys.Zugriffe));
        Pruefe.Null(Form(@"C:\a\link\unter\datei.txt", sys));
        Pruefe.Enthaelt("Link ins Netz", MitLinks(@"C:\a\link", sys));
    }

    [Test]
    public void LokaleLinksWerdenWeiterGeprueft()
    {
        var sys = new StubPfadSystem()
            .Verknuepfung(@"C:\a\j", PfadPruefung.TagJunction, @"\??\D:\ziel")
            .Ordner(@"D:\ziel\tief");
        Pruefe.Null(MitLinks(@"C:\a\j\tief\x", sys));
        Pruefe.Wahr(sys.Zugriffe.Contains(@"\\?\D:\ziel\tief"), "Das Ziel wird von seiner Wurzel abwärts geprüft.");

        sys.Verknuepfung(@"D:\ziel\tief", PfadPruefung.TagSymlink, @"\??\UNC\server\x");
        Pruefe.Enthaelt(@"Link ins Netz: ""D:\ziel\tief""", MitLinks(@"C:\a\j\tief\x", sys));

        var z = new StubPfadSystem().Verknuepfung(@"C:\a\z", PfadPruefung.TagSymlink, @"\??\Z:\daten");
        z.Typen['Z'] = DriveType.Network;
        Pruefe.Enthaelt("Netzlaufwerk Z:", MitLinks(@"C:\a\z\x", z));
    }

    [Test]
    public void LinkKettenSindBegrenzt()
    {
        var genau = new StubPfadSystem().Ordner(@"C:\ende");
        for (var i = 0; i < PfadPruefung.MaxLinkEbenen; i++)
        {
            var ziel = i < PfadPruefung.MaxLinkEbenen - 1 ? $@"\??\C:\l{i + 1}" : @"\??\C:\ende";
            genau.Verknuepfung($@"C:\l{i}", PfadPruefung.TagJunction, ziel);
        }
        Pruefe.Null(MitLinks(@"C:\l0\x", genau));

        var zuviel = new StubPfadSystem().Ordner(@"C:\ende");
        for (var i = 0; i <= PfadPruefung.MaxLinkEbenen; i++)
        {
            var ziel = i < PfadPruefung.MaxLinkEbenen ? $@"\??\C:\l{i + 1}" : @"\??\C:\ende";
            zuviel.Verknuepfung($@"C:\l{i}", PfadPruefung.TagJunction, ziel);
        }
        Pruefe.Enthaelt($"Mehr als {PfadPruefung.MaxLinkEbenen} Link-Ebenen", MitLinks(@"C:\l0\x", zuviel));

        var schleife = new StubPfadSystem().Verknuepfung(@"C:\schleife", PfadPruefung.TagSymlink, @"\??\C:\schleife");
        Pruefe.Enthaelt("Link-Ebenen", MitLinks(@"C:\schleife\x", schleife));
    }

    [Test]
    public void RelativeSymlinks()
    {
        var sys = new StubPfadSystem()
            .Ordner(@"C:\b")
            .Ordner(@"C:\c")
            .Verknuepfung(@"C:\a\rel", PfadPruefung.TagSymlink, @"..\b", relativ: true)
            .Verknuepfung(@"C:\a\wurzel", PfadPruefung.TagSymlink, @"\c", relativ: true)
            .Verknuepfung(@"C:\a\raus", PfadPruefung.TagSymlink, @"..\..\UNC\server\share", relativ: true)
            .Verknuepfung(@"C:\a\zumnetz", PfadPruefung.TagSymlink, @".\..\netz", relativ: true)
            .Verknuepfung(@"C:\netz", PfadPruefung.TagSymlink, @"\??\UNC\server\x");
        Pruefe.Null(MitLinks(@"C:\a\rel\x", sys));
        Pruefe.Wahr(sys.Zugriffe.Contains(@"\\?\C:\b\x"), string.Join(" | ", sys.Zugriffe));
        Pruefe.Null(MitLinks(@"C:\a\wurzel\x", sys));
        Pruefe.Enthaelt("nicht auswertbar", MitLinks(@"C:\a\raus\x", sys), "über die Laufwerkswurzel hinaus");
        Pruefe.Enthaelt("Link ins Netz", MitLinks(@"C:\a\zumnetz\x", sys));
    }

    [Test]
    public void BesondereLinkZiele()
    {
        var sys = new StubPfadSystem()
            .Verknuepfung(@"C:\a\mup", PfadPruefung.TagSymlink, @"\Device\Mup\server\share")
            .Verknuepfung(@"C:\a\volume", PfadPruefung.TagJunction, @"\Device\HarddiskVolume2\x")
            .Verknuepfung(@"C:\a\ohne", PfadPruefung.TagSymlink, @"C:\ohne-praefix")
            .Verknuepfung(@"C:\a\leer", PfadPruefung.TagJunction, "");
        Pruefe.Enthaelt("Link ins Netz", MitLinks(@"C:\a\mup\x", sys));
        Pruefe.NichtNull(MitLinks(@"C:\a\volume\x", sys), "NT-Gerätepfad ohne Laufwerk: nicht prüfbar");
        Pruefe.Enthaelt("nicht auswertbar", MitLinks(@"C:\a\ohne\x", sys));
        Pruefe.Enthaelt("nicht auswertbar", MitLinks(@"C:\a\leer\x", sys));
    }

    [Test]
    public void UnlesbaresIstNichtPruefbar()
    {
        var sys = new StubPfadSystem();
        sys.Eintraege[@"\\?\C:\kaputt"] = new EintragInfo(EintragZustand.Vorhanden, FileAttributes.Directory | FileAttributes.ReparsePoint);
        sys.Eintraege[@"\\?\C:\gesperrt"] = new EintragInfo(EintragZustand.Unlesbar, 0, "Zugriff verweigert");
        sys.Ordner(@"C:\a").Eintraege[@"\\?\C:\a\fremd"] = new EintragInfo(EintragZustand.Vorhanden, FileAttributes.Directory | FileAttributes.ReparsePoint);
        sys.Links[@"\\?\C:\a\fremd"] = new LinkDaten(0xA0000019, @"\??\C:\x", false);
        Pruefe.Enthaelt("nicht lesbar", MitLinks(@"C:\kaputt\x", sys));
        Pruefe.Enthaelt("Zugriff verweigert", MitLinks(@"C:\gesperrt\x", sys));
        Pruefe.Enthaelt("unbekannter Art (0xA0000019)", MitLinks(@"C:\a\fremd\x", sys));
    }

    [Test]
    public void FehlenderBestandteilUndPlatzhalter()
    {
        var sys = new StubPfadSystem();
        Pruefe.Null(MitLinks(@"C:\gibt\es\nicht", sys));
        Pruefe.Folge([@"\\?\C:\gibt"], sys.Zugriffe, "Unter einem fehlenden Ordner kann kein Link liegen.");

        var cloud = new StubPfadSystem().Ordner(@"C:\a");
        cloud.Eintraege[@"\\?\C:\a\cloud"] = new EintragInfo(EintragZustand.Vorhanden, FileAttributes.Directory | FileAttributes.ReparsePoint);
        cloud.Links[@"\\?\C:\a\cloud"] = new LinkDaten(0x9000601A, string.Empty, false);
        Pruefe.Null(MitLinks(@"C:\a\cloud\x", cloud));
        Pruefe.Wahr(cloud.Zugriffe.Contains(@"\\?\C:\a\cloud\x"));
    }

    [Test]
    public void BereitstellungspunktUndSubst()
    {
        var mnt = new StubPfadSystem().Verknuepfung(@"C:\mnt", PfadPruefung.TagJunction, @"\??\" + Guid1 + @"\");
        mnt.Dos[Guid1] = @"\Device\HarddiskVolume7";
        Pruefe.Null(MitLinks(@"C:\mnt\x\y", mnt));
        Pruefe.Wahr(mnt.Zugriffe.Contains(@"\\?\" + Guid1 + @"\x"), string.Join(" | ", mnt.Zugriffe));
        mnt.Verknuepfung(@"\\?\" + Guid1 + @"\x", PfadPruefung.TagSymlink, @"\??\UNC\server\x");
        Pruefe.Enthaelt("Link ins Netz", MitLinks(@"C:\mnt\x\y", mnt));

        var subst = new StubPfadSystem()
            .Ordner(@"C:\echt")
            .Verknuepfung(@"C:\echt\j", PfadPruefung.TagJunction, @"\??\UNC\server\share");
        subst.Dos["S:"] = @"\??\C:\echt";
        Pruefe.Null(Form(@"S:\j\x", subst), "Die Form allein sieht den Link nicht.");
        Pruefe.Enthaelt("Link ins Netz", MitLinks(@"S:\j\x", subst));
        Pruefe.Null(MitLinks(@"S:\", subst));
        Pruefe.Wahr(subst.Zugriffe.Contains(@"\\?\C:\echt"), string.Join(" | ", subst.Zugriffe));
    }

    [Test]
    public void ReparseDatenLesen()
    {
        var sym = WindowsPfadSystem.Lesen(SymlinkPuffer(@"\??\UNC\server\share", @"\\server\share", 0));
        Pruefe.Gleich(new LinkDaten(PfadPruefung.TagSymlink, @"\??\UNC\server\share", false), sym);
        Pruefe.Wahr(sym!.IstNamensverweis);
        var rel = WindowsPfadSystem.Lesen(SymlinkPuffer(@"..\x", @"..\x", 1));
        Pruefe.Gleich(new LinkDaten(PfadPruefung.TagSymlink, @"..\x", true), rel);
        var junction = WindowsPfadSystem.Lesen(JunctionPuffer(@"\??\C:\ziel", @"C:\ziel"));
        Pruefe.Gleich(new LinkDaten(PfadPruefung.TagJunction, @"\??\C:\ziel", false), junction);

        var cloud = new byte[8];
        BinaryPrimitives.WriteUInt32LittleEndian(cloud, 0x9000601A);
        var c = Pruefe.NichtNull(WindowsPfadSystem.Lesen(cloud));
        Pruefe.Falsch(c.IstNamensverweis);
        Pruefe.Gleich(string.Empty, c.Ziel);

        Pruefe.Null(WindowsPfadSystem.Lesen([1, 2, 3]));
        Pruefe.Null(WindowsPfadSystem.Lesen(SymlinkPuffer(@"\??\C:\x", "x", 0).AsSpan(0, 19)));
        Pruefe.Null(WindowsPfadSystem.Lesen(JunctionPuffer(@"\??\C:\x", "x").AsSpan(0, 15)));
        var ungerade = SymlinkPuffer(@"\??\C:\x", "x", 0);
        BinaryPrimitives.WriteUInt16LittleEndian(ungerade.AsSpan(10), 3);
        Pruefe.Null(WindowsPfadSystem.Lesen(ungerade));
        var zuLang = JunctionPuffer(@"\??\C:\x", "x");
        BinaryPrimitives.WriteUInt16LittleEndian(zuLang.AsSpan(10), 2000);
        Pruefe.Null(WindowsPfadSystem.Lesen(zuLang));
    }

    [Test]
    public void EchteJunctionWirdGelesenUndLokalBewertet()
    {
        using var ordner = new TestOrdner("Pfad Junction");
        var ziel = Path.Combine(ordner.Pfad, "ziel");
        Directory.CreateDirectory(Path.Combine(ziel, "unter"));
        var link = Path.Combine(ordner.Pfad, "link");
        if (!TestLinks.JunctionAnlegen(link, ziel))
        {
            throw new TestUebersprungen("Junction konnte nicht angelegt werden.");
        }
        try
        {
            var daten = Pruefe.NichtNull(WindowsPfadSystem.Instanz.Link(@"\\?\" + link));
            Pruefe.Gleich(PfadPruefung.TagJunction, daten.Tag);
            Pruefe.Falsch(daten.Relativ);
            Pruefe.Wahr(daten.Ziel.StartsWith(@"\??\", StringComparison.Ordinal)
                        && daten.Ziel.TrimEnd('\\').EndsWith(ziel, StringComparison.OrdinalIgnoreCase), daten.Ziel);
            var eintrag = WindowsPfadSystem.Instanz.Eintrag(@"\\?\" + link);
            Pruefe.Gleich(EintragZustand.Vorhanden, eintrag.Zustand);
            Pruefe.Wahr(eintrag.Attribute.HasFlag(FileAttributes.ReparsePoint));
            Pruefe.Null(WindowsPfadSystem.Instanz.Link(@"\\?\" + ziel), "Ein gewöhnlicher Ordner hat keine Link-Daten.");
            Pruefe.Gleich(EintragZustand.Fehlt, WindowsPfadSystem.Instanz.Eintrag(@"\\?\" + Path.Combine(ziel, "fehlt")).Zustand);

            Pruefe.Null(PfadPruefung.NetzwerkGrund(Path.Combine(link, "unter", "datei.txt")));
            Pruefe.Falsch(PfadPruefung.IstNetzwerkpfad(link));
            Pruefe.Null(EngineArgumente.PfadFehler(link));
        }
        finally
        {
            TestLinks.LinkEntfernen(link);
        }
        Pruefe.Wahr(Directory.Exists(Path.Combine(ziel, "unter")), "Nur der Link wurde entfernt.");
    }

    [Test]
    public void EchteLokalePfade()
    {
        Pruefe.Falsch(PfadPruefung.IstNetzwerkpfad(Path.GetTempPath()));
        Pruefe.Falsch(PfadPruefung.IstNetzwerkpfad(Environment.SystemDirectory));
        Pruefe.Falsch(PfadPruefung.IstNetzwerkpfad(Path.Combine(Environment.SystemDirectory, "gibt-es-nicht", "x.txt")));
        Pruefe.Wahr(PfadPruefung.IstNetzwerkpfad(@"\\server\share\x"));
        Pruefe.Wahr(PfadPruefung.IstNetzwerkForm("\\\\?\\UNC\\server\\share"));
        Pruefe.Enthaelt("UNC", PfadPruefung.NetzwerkFormGrund(@"\\server\share"));
    }

    private static byte[] SymlinkPuffer(string ersatz, string anzeige, uint flags)
    {
        var e = Encoding.Unicode.GetBytes(ersatz);
        var a = Encoding.Unicode.GetBytes(anzeige);
        var puffer = new byte[20 + a.Length + e.Length];
        BinaryPrimitives.WriteUInt32LittleEndian(puffer, PfadPruefung.TagSymlink);
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(4), (ushort)(puffer.Length - 8));
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(8), (ushort)a.Length);
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(10), (ushort)e.Length);
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(12), 0);
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(14), (ushort)a.Length);
        BinaryPrimitives.WriteUInt32LittleEndian(puffer.AsSpan(16), flags);
        a.CopyTo(puffer, 20);
        e.CopyTo(puffer, 20 + a.Length);
        return puffer;
    }

    private static byte[] JunctionPuffer(string ersatz, string anzeige)
    {
        var e = Encoding.Unicode.GetBytes(ersatz);
        var a = Encoding.Unicode.GetBytes(anzeige);
        var puffer = new byte[16 + e.Length + 2 + a.Length + 2];
        BinaryPrimitives.WriteUInt32LittleEndian(puffer, PfadPruefung.TagJunction);
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(4), (ushort)(puffer.Length - 8));
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(8), 0);
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(10), (ushort)e.Length);
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(12), (ushort)(e.Length + 2));
        BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(14), (ushort)a.Length);
        e.CopyTo(puffer, 16);
        a.CopyTo(puffer, 16 + e.Length + 2);
        return puffer;
    }
}

internal sealed class StubPfadSystem : IPfadSystem
{
    public Dictionary<char, DriveType> Typen { get; } = [];

    public Dictionary<string, string> Dos { get; } = new(StringComparer.OrdinalIgnoreCase);

    public Dictionary<string, string?> Voll { get; } = new(StringComparer.Ordinal);

    public Dictionary<string, EintragInfo> Eintraege { get; } = new(StringComparer.OrdinalIgnoreCase);

    public Dictionary<string, LinkDaten?> Links { get; } = new(StringComparer.OrdinalIgnoreCase);

    public List<string> Zugriffe { get; } = [];

    public DriveType LaufwerkTyp(char laufwerk) =>
        Typen.TryGetValue(char.ToUpperInvariant(laufwerk), out var t) ? t : DriveType.Fixed;

    public string? DosZiel(string name) => Dos.TryGetValue(name, out var z) ? z : null;

    public string? VollerPfad(string pfad) => Voll.TryGetValue(pfad, out var v) ? v : WindowsPfadSystem.Instanz.VollerPfad(pfad);

    public EintragInfo Eintrag(string pfad)
    {
        Zugriffe.Add(pfad);
        return Eintraege.TryGetValue(pfad, out var e) ? e : new EintragInfo(EintragZustand.Fehlt, 0);
    }

    public LinkDaten? Link(string pfad)
    {
        Zugriffe.Add("link:" + pfad);
        return Links.TryGetValue(pfad, out var l) ? l : null;
    }

    public StubPfadSystem Ordner(string pfad)
    {
        var lang = Lang(pfad);
        var wurzelEnde = lang.IndexOf('\\', 4);
        if (wurzelEnde < 0)
        {
            return this;
        }
        var aktuell = lang[..(wurzelEnde + 1)];
        foreach (var teil in lang[(wurzelEnde + 1)..].Split('\\', StringSplitOptions.RemoveEmptyEntries))
        {
            aktuell = aktuell.EndsWith('\\') ? aktuell + teil : aktuell + "\\" + teil;
            Eintraege.TryAdd(aktuell, new EintragInfo(EintragZustand.Vorhanden, FileAttributes.Directory));
        }
        return this;
    }

    public StubPfadSystem Verknuepfung(string pfad, uint tag, string ziel, bool relativ = false)
    {
        var lang = Lang(pfad);
        var eltern = lang[..lang.LastIndexOf('\\')];
        Ordner(eltern);
        Eintraege[lang] = new EintragInfo(EintragZustand.Vorhanden, FileAttributes.Directory | FileAttributes.ReparsePoint);
        Links[lang] = new LinkDaten(tag, ziel, relativ);
        return this;
    }

    private static string Lang(string pfad) => pfad.StartsWith(@"\\?\", StringComparison.Ordinal) ? pfad : @"\\?\" + pfad;
}
