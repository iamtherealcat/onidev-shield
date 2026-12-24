namespace Onidev.Shield.Assistent;

public sealed record AssistentModell(string Id, string Name, string Anzeige)
{
    public override string ToString() => Anzeige;
}

public static class AssistentModelle
{
    public const string Effort = "high";

    public static AssistentModell Fable { get; } = new("claude-fable-5-2", "Claude Fable 5.2", "Claude Fable 5.2, stärkstes Modell");

    public static AssistentModell Opus { get; } = new("claude-opus-5-5", "Claude Opus 5.5", "Claude Opus 5.5, günstiger");

    public static AssistentModell Standard => Fable;

    public static IReadOnlyList<AssistentModell> Alle { get; } = [Fable, Opus];

    public static AssistentModell? Finden(string? id)
    {
        foreach (var m in Alle)
        {
            if (string.Equals(m.Id, id, StringComparison.Ordinal))
            {
                return m;
            }
        }
        return null;
    }
}
