namespace Onidev.Shield.Core.Modelle;

public sealed class SchwereZaehlung
{
    private readonly int[] _werte = new int[5];

    public int this[Schweregrad schwere]
    {
        get => _werte[(int)schwere];
        set => _werte[(int)schwere] = Math.Max(0, value);
    }

    public int Kritisch => this[Schweregrad.Kritisch];

    public int Hoch => this[Schweregrad.Hoch];

    public int Mittel => this[Schweregrad.Mittel];

    public int Niedrig => this[Schweregrad.Niedrig];

    public int Info => this[Schweregrad.Info];

    public int Summe
    {
        get
        {
            var summe = 0;
            foreach (var w in _werte)
            {
                summe += w;
            }
            return summe;
        }
    }

    public bool HatHandlungsbedarf => Kritisch > 0 || Hoch > 0;

    public static SchwereZaehlung Aus(IEnumerable<Fund> funde)
    {
        ArgumentNullException.ThrowIfNull(funde);
        var z = new SchwereZaehlung();
        foreach (var f in funde)
        {
            z._werte[(int)f.Schwere]++;
        }
        return z;
    }

    public static SchwereZaehlung Aus(IEnumerable<KeyValuePair<string, int>> werte)
    {
        ArgumentNullException.ThrowIfNull(werte);
        var z = new SchwereZaehlung();
        foreach (var (name, anzahl) in werte)
        {
            if (SchweregradHelfer.TryParse(name, out var s))
            {
                z[s] = anzahl;
            }
        }
        return z;
    }

    public SchwereZaehlung Kopie()
    {
        var z = new SchwereZaehlung();
        Array.Copy(_werte, z._werte, _werte.Length);
        return z;
    }

    public override string ToString() =>
        $"Kritisch={Kritisch}, Hoch={Hoch}, Mittel={Mittel}, Niedrig={Niedrig}, Info={Info}";
}
