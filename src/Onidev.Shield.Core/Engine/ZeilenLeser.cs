using System.Text;

namespace Onidev.Shield.Core.Engine;

internal readonly record struct GeleseneZeile(string Text, bool ZuLang, long Bytes);

internal sealed class ZeilenLeser
{
    public const int VorschauBytes = 256;

    private const int StartKapazitaet = 4096;

    private static readonly Encoding Utf8 = new UTF8Encoding(encoderShouldEmitUTF8Identifier: false, throwOnInvalidBytes: false);

    private readonly Stream _strom;
    private readonly int _maxBytes;
    private readonly byte[] _lesePuffer;
    private int _lesePos;
    private int _leseEnde;
    private byte[] _zeile = new byte[StartKapazitaet];
    private int _zeilenLaenge;
    private long _zeilenBytes;
    private bool _crOffen;
    private bool _ende;

    public ZeilenLeser(Stream strom, int maxBytes, int pufferGroesse = 64 * 1024)
    {
        ArgumentNullException.ThrowIfNull(strom);
        ArgumentOutOfRangeException.ThrowIfLessThan(maxBytes, 1);
        ArgumentOutOfRangeException.ThrowIfLessThan(pufferGroesse, 16);
        _strom = strom;
        _maxBytes = maxBytes;
        _lesePuffer = new byte[pufferGroesse];
    }

    public async ValueTask<GeleseneZeile?> LesenAsync(CancellationToken abbruch = default)
    {
        while (true)
        {
            if (_lesePos == _leseEnde)
            {
                if (_ende)
                {
                    return null;
                }
                var n = await _strom.ReadAsync(_lesePuffer.AsMemory(), abbruch).ConfigureAwait(false);
                if (n <= 0)
                {
                    _ende = true;
                    return _zeilenBytes > 0 ? Abschliessen() : null;
                }
                _lesePos = 0;
                _leseEnde = n;
            }

            if (_crOffen)
            {
                _crOffen = false;
                if (_lesePuffer[_lesePos] == (byte)'\n')
                {
                    _lesePos++;
                    continue;
                }
            }

            var daten = _lesePuffer.AsSpan(_lesePos, _leseEnde - _lesePos);
            var i = daten.IndexOfAny((byte)'\n', (byte)'\r');
            if (i < 0)
            {
                Anhaengen(daten);
                _lesePos = _leseEnde;
                continue;
            }
            Anhaengen(daten[..i]);
            _crOffen = daten[i] == (byte)'\r';
            _lesePos += i + 1;
            return Abschliessen();
        }
    }

    private void Anhaengen(ReadOnlySpan<byte> teil)
    {
        if (teil.IsEmpty)
        {
            return;
        }
        var vorher = _zeilenBytes;
        _zeilenBytes += teil.Length;
        if (_zeilenBytes > _maxBytes)
        {
            if (_zeilenLaenge < VorschauBytes && vorher <= _maxBytes)
            {
                var n = Math.Min(VorschauBytes - _zeilenLaenge, teil.Length);
                Platz(_zeilenLaenge + n);
                teil[..n].CopyTo(_zeile.AsSpan(_zeilenLaenge));
                _zeilenLaenge += n;
            }
            return;
        }
        Platz(_zeilenLaenge + teil.Length);
        teil.CopyTo(_zeile.AsSpan(_zeilenLaenge));
        _zeilenLaenge += teil.Length;
    }

    private void Platz(int benoetigt)
    {
        if (benoetigt <= _zeile.Length)
        {
            return;
        }
        var neu = (int)Math.Min(Math.Max((long)_zeile.Length * 2, benoetigt), Math.Max(_maxBytes, benoetigt));
        Array.Resize(ref _zeile, neu);
    }

    private GeleseneZeile Abschliessen()
    {
        var bytes = _zeilenBytes;
        var zuLang = bytes > _maxBytes;
        var laenge = zuLang ? Math.Min(_zeilenLaenge, VorschauBytes) : _zeilenLaenge;
        var text = laenge == 0 ? string.Empty : Utf8.GetString(_zeile, 0, laenge);
        _zeilenLaenge = 0;
        _zeilenBytes = 0;
        if (_zeile.Length > 256 * 1024)
        {
            _zeile = new byte[StartKapazitaet];
        }
        return new GeleseneZeile(text, zuLang, bytes);
    }
}
