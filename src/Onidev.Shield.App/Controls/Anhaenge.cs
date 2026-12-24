using System.Windows;

namespace Onidev.Shield.App.Controls;

public static class Symbol
{
    public static readonly DependencyProperty GlyphProperty = DependencyProperty.RegisterAttached(
        "Glyph", typeof(string), typeof(Symbol), new FrameworkPropertyMetadata(null));

    public static string? GetGlyph(DependencyObject element) => (string?)element.GetValue(GlyphProperty);

    public static void SetGlyph(DependencyObject element, string? wert) => element.SetValue(GlyphProperty, wert);
}

public static class Platzhalter
{
    public static readonly DependencyProperty TextProperty = DependencyProperty.RegisterAttached(
        "Text", typeof(string), typeof(Platzhalter), new FrameworkPropertyMetadata(null));

    public static string? GetText(DependencyObject element) => (string?)element.GetValue(TextProperty);

    public static void SetText(DependencyObject element, string? wert) => element.SetValue(TextProperty, wert);
}

public static class Animationen
{
    private static bool _aktiv = SystemParameters.ClientAreaAnimation;

    public static event EventHandler? AktivChanged;

    public static bool Aktiv
    {
        get => _aktiv;
        set
        {
            if (_aktiv != value)
            {
                _aktiv = value;
                AktivChanged?.Invoke(null, EventArgs.Empty);
            }
        }
    }
}
