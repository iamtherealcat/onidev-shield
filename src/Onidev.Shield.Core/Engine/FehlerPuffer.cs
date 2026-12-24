namespace Onidev.Shield.Core.Engine;

internal sealed class FehlerPuffer
{
    public const int MaxZeichenJeZeile = 8 * 1024;

    private readonly int _maxKopfZeilen;
    private readonly int _maxSchwanzZeilen;
    private readonly long _maxKopfZeichen;
    private readonly long _maxSchwanzZeichen;
    private readonly List<string> _kopf = [];
    private readonly Queue<string> _schwanz = new();
    private long _kopfZeichen;
    private long _schwanzZeichen;
    private bool _kopfVoll;

    public FehlerPuffer(int maxZeilen, long maxZeichen)
    {
        maxZeilen = Math.Max(1, maxZeilen);
        maxZeichen = Math.Max(1, maxZeichen);
        _maxKopfZeilen = Math.Max(1, maxZeilen * 3 / 4);
        _maxSchwanzZeilen = maxZeilen - _maxKopfZeilen;
        _maxKopfZeichen = Math.Max(1, maxZeichen * 3 / 4);
        _maxSchwanzZeichen = maxZeichen - _maxKopfZeichen;
    }

    public int Gesamt { get; private set; }

    public int Ausgelassen { get; private set; }

    public void Hinzufuegen(string zeile)
    {
        ArgumentNullException.ThrowIfNull(zeile);
        Gesamt++;
        if (zeile.Length > MaxZeichenJeZeile)
        {
            zeile = string.Concat(zeile.AsSpan(0, MaxZeichenJeZeile), " … [gekürzt]");
        }
        if (!_kopfVoll)
        {
            if (_kopf.Count < _maxKopfZeilen && _kopfZeichen + zeile.Length <= _maxKopfZeichen)
            {
                _kopf.Add(zeile);
                _kopfZeichen += zeile.Length;
                return;
            }
            _kopfVoll = true;
        }
        if (_maxSchwanzZeilen == 0 || zeile.Length > _maxSchwanzZeichen)
        {
            Ausgelassen++;
            return;
        }
        _schwanz.Enqueue(zeile);
        _schwanzZeichen += zeile.Length;
        while (_schwanz.Count > _maxSchwanzZeilen || _schwanzZeichen > _maxSchwanzZeichen)
        {
            _schwanzZeichen -= _schwanz.Dequeue().Length;
            Ausgelassen++;
        }
    }

    public string[] Zeilen()
    {
        var ergebnis = new string[_kopf.Count + _schwanz.Count];
        _kopf.CopyTo(ergebnis);
        _schwanz.CopyTo(ergebnis, _kopf.Count);
        return ergebnis;
    }
}
