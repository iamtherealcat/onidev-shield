using System.Text;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class ZeilenLeserTests
{
    private static async Task<List<GeleseneZeile>> AlleLesen(Stream strom, int maxBytes, int puffer = 64)
    {
        var leser = new ZeilenLeser(strom, maxBytes, puffer);
        var zeilen = new List<GeleseneZeile>();
        while (await leser.LesenAsync() is { } z)
        {
            zeilen.Add(z);
        }
        return zeilen;
    }

    private static Task<List<GeleseneZeile>> AlleLesen(byte[] daten, int maxBytes, int puffer = 64) =>
        AlleLesen(new MemoryStream(daten), maxBytes, puffer);

    [Test]
    public async Task ZeilenendenWieStreamReader()
    {
        const string text = "a\nb\r\nc\rd\r\n\r\ne\n\nf";
        var erwartet = new List<string>();
        using (var sr = new StringReader(text))
        {
            while (sr.ReadLine() is { } z)
            {
                erwartet.Add(z);
            }
        }
        foreach (var puffer in new[] { 16, 17, 64 })
        {
            var ist = await AlleLesen(Encoding.UTF8.GetBytes(text), 1000, puffer);
            Pruefe.Folge(erwartet, ist.Select(z => z.Text));
            Pruefe.Falsch(ist.Any(z => z.ZuLang));
        }
        var tropfend = await AlleLesen(new TroepfelStrom(Encoding.UTF8.GetBytes(text)), 1000, 16);
        Pruefe.Folge(erwartet, tropfend.Select(z => z.Text));
    }

    [Test]
    public async Task LetzteZeileOhneZeilenende()
    {
        Pruefe.Folge(["a", "b"], (await AlleLesen("a\nb"u8.ToArray(), 100)).Select(z => z.Text));
        Pruefe.Folge(["a"], (await AlleLesen("a\n"u8.ToArray(), 100)).Select(z => z.Text));
        Pruefe.Folge(["a"], (await AlleLesen("a\r"u8.ToArray(), 100)).Select(z => z.Text));
        Pruefe.Folge([""], (await AlleLesen("\n"u8.ToArray(), 100)).Select(z => z.Text));
        Pruefe.Gleich(0, (await AlleLesen([], 100)).Count);
    }

    [Test]
    public async Task MehrbyteZeichenUndUngueltigesUtf8()
    {
        const string text = "Prüfung äöüß € \U0001D11E";
        var bytes = Encoding.UTF8.GetBytes(text + "\n");
        var tropfend = await AlleLesen(new TroepfelStrom(bytes), 1000, 16);
        Pruefe.Gleich(text, tropfend.Single().Text);

        var kaputt = await AlleLesen([0x61, 0xFF, 0x62, 0xC3, 0x0A, 0xE2, 0x82], 100);
        Pruefe.Folge(["a�b�", "�"], kaputt.Select(z => z.Text));
    }

    [Test]
    public async Task ZuLangeZeileWirdBisZumZeilenendeUeberlesen()
    {
        var daten = Encoding.ASCII.GetBytes(new string('x', 5000) + "\r\nnext\n" + new string('y', 1000) + "\n" + new string('z', 1001));
        var zeilen = await AlleLesen(daten, 1000, 64);
        Pruefe.Gleich(4, zeilen.Count);
        Pruefe.Wahr(zeilen[0].ZuLang);
        Pruefe.Gleich(5000L, zeilen[0].Bytes);
        Pruefe.Gleich(ZeilenLeser.VorschauBytes, zeilen[0].Text.Length);
        Pruefe.Gleich("next", zeilen[1].Text);
        Pruefe.Falsch(zeilen[1].ZuLang, "Nach einer zu langen Zeile geht es normal weiter.");
        Pruefe.Falsch(zeilen[2].ZuLang, "Genau maxBytes ist erlaubt.");
        Pruefe.Gleich(1000, zeilen[2].Text.Length);
        Pruefe.Wahr(zeilen[3].ZuLang, "Auch die letzte Zeile ohne Zeilenende wird begrenzt.");
        Pruefe.Gleich(1001L, zeilen[3].Bytes);
    }

    [Test(ZeitlimitMs = 120_000)]
    public async Task RiesenzeileOhneUmbruchBrauchtKaumSpeicher()
    {
        const long laenge = 256L << 20;
        var vorher = GC.GetTotalAllocatedBytes(precise: true);
        var zeilen = await AlleLesen(new ErzeugerStrom(laenge), EngineKonfiguration.StandardMaxZeilenBytes, 64 * 1024);
        var allokiert = GC.GetTotalAllocatedBytes(precise: true) - vorher;
        var z = zeilen.Single();
        Pruefe.Wahr(z.ZuLang);
        Pruefe.Gleich(laenge, z.Bytes);
        Pruefe.Gleich(new string('A', ZeilenLeser.VorschauBytes), z.Text);
        Pruefe.Kleiner(allokiert, 16L << 20, "256 MB ohne Zeilenumbruch dürfen nicht im Speicher landen.");
        Console.WriteLine($"          256 MB ohne Zeilenumbruch: {allokiert >> 10:N0} KB allokiert.");
    }

    [Test]
    public void FehlerPufferBehaeltAnfangUndEnde()
    {
        var p = new FehlerPuffer(8, 1_000_000);
        for (var i = 0; i < 100; i++)
        {
            p.Hinzufuegen("z" + i);
        }
        Pruefe.Gleich(100, p.Gesamt);
        Pruefe.Gleich(92, p.Ausgelassen);
        Pruefe.Folge(["z0", "z1", "z2", "z3", "z4", "z5", "z98", "z99"], p.Zeilen());

        var wenig = new FehlerPuffer(2000, 1 << 20);
        wenig.Hinzufuegen("eins");
        wenig.Hinzufuegen("zwei");
        Pruefe.Folge(["eins", "zwei"], wenig.Zeilen());
        Pruefe.Gleich(0, wenig.Ausgelassen);
    }

    [Test]
    public void FehlerPufferBegrenztZeichen()
    {
        var p = new FehlerPuffer(1000, 100);
        for (var i = 0; i < 50; i++)
        {
            p.Hinzufuegen(i.ToString("D10", System.Globalization.CultureInfo.InvariantCulture));
        }
        var zeilen = p.Zeilen();
        Pruefe.Wahr(zeilen.Sum(z => z.Length) <= 100, "Höchstens 100 Zeichen.");
        Pruefe.Gleich(50, p.Gesamt);
        Pruefe.Gleich(50 - zeilen.Length, p.Ausgelassen);
        Pruefe.Gleich("0000000000", zeilen[0]);
        Pruefe.Gleich("0000000049", zeilen[^1]);

        var lang = new FehlerPuffer(10, 1 << 20);
        lang.Hinzufuegen(new string('x', 20_000));
        var gekuerzt = lang.Zeilen().Single();
        Pruefe.Wahr(gekuerzt.Length < 8300 && gekuerzt.EndsWith("[gekürzt]", StringComparison.Ordinal), gekuerzt.Length.ToString(System.Globalization.CultureInfo.InvariantCulture));
    }

    private sealed class TroepfelStrom(byte[] daten) : Stream
    {
        private int _pos;

        public override bool CanRead => true;

        public override bool CanSeek => false;

        public override bool CanWrite => false;

        public override long Length => daten.Length;

        public override long Position { get => _pos; set => throw new NotSupportedException(); }

        public override int Read(byte[] buffer, int offset, int count) => Read(buffer.AsSpan(offset, count));

        public override int Read(Span<byte> buffer)
        {
            if (_pos >= daten.Length || buffer.IsEmpty)
            {
                return 0;
            }
            buffer[0] = daten[_pos++];
            return 1;
        }

        public override ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default) =>
            ValueTask.FromResult(Read(buffer.Span));

        public override void Flush()
        {
        }

        public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();

        public override void SetLength(long value) => throw new NotSupportedException();

        public override void Write(byte[] buffer, int offset, int count) => throw new NotSupportedException();
    }

    private sealed class ErzeugerStrom(long laenge) : Stream
    {
        private readonly long _laenge = laenge;
        private long _rest = laenge;

        public override bool CanRead => true;

        public override bool CanSeek => false;

        public override bool CanWrite => false;

        public override long Length => _laenge;

        public override long Position { get => _laenge - _rest; set => throw new NotSupportedException(); }

        public override int Read(byte[] buffer, int offset, int count) => Read(buffer.AsSpan(offset, count));

        public override int Read(Span<byte> buffer)
        {
            var n = (int)Math.Min(_rest, buffer.Length);
            buffer[..n].Fill((byte)'A');
            _rest -= n;
            return n;
        }

        public override ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default) =>
            ValueTask.FromResult(Read(buffer.Span));

        public override void Flush()
        {
        }

        public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();

        public override void SetLength(long value) => throw new NotSupportedException();

        public override void Write(byte[] buffer, int offset, int count) => throw new NotSupportedException();
    }
}
