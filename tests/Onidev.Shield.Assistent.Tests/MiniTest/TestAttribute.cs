namespace Onidev.Shield.Assistent.Tests.MiniTest;

[AttributeUsage(AttributeTargets.Method, AllowMultiple = false)]
public sealed class TestAttribute : Attribute
{
    public int ZeitlimitMs { get; init; } = 60_000;

    public string? Kategorie { get; init; }
}

public sealed class PruefFehler : Exception
{
    public PruefFehler(string nachricht)
        : base(nachricht)
    {
    }

    public PruefFehler()
    {
    }

    public PruefFehler(string nachricht, Exception inner)
        : base(nachricht, inner)
    {
    }
}

public sealed class TestUebersprungen : Exception
{
    public TestUebersprungen(string grund)
        : base(grund)
    {
    }

    public TestUebersprungen()
    {
    }

    public TestUebersprungen(string grund, Exception inner)
        : base(grund, inner)
    {
    }
}
