using System.Collections;
using System.Globalization;
using System.Windows;
using System.Windows.Data;

namespace Onidev.Shield.App.Converters;

public sealed class BoolZuSichtbarkeit : IValueConverter
{
    private static readonly object Sichtbar = Visibility.Visible;
    private static readonly object Weg = Visibility.Collapsed;

    public bool Umkehren { get; set; }

    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        (value is true) ^ Umkehren ? Sichtbar : Weg;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        (value is Visibility.Visible) ^ Umkehren;
}

public sealed class NichtLeerZuSichtbarkeit : IValueConverter
{
    private static readonly object Sichtbar = Visibility.Visible;
    private static readonly object Weg = Visibility.Collapsed;

    public bool Umkehren { get; set; }

    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var leer = value switch
        {
            null => true,
            string s => string.IsNullOrWhiteSpace(s),
            int i => i == 0,
            long l => l == 0,
            double d => d == 0,
            ICollection c => c.Count == 0,
            _ => false,
        };
        return leer ^ Umkehren ? Weg : Sichtbar;
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class Nicht : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) => value is not true;

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) => value is not true;
}

public sealed class Abzug : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        var wert = value is double d && double.IsFinite(d) ? d : 0;
        var abzug = parameter switch
        {
            double p => p,
            string s when double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out var p) => p,
            _ => 0,
        };
        return Math.Max(0, wert - abzug);
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}
