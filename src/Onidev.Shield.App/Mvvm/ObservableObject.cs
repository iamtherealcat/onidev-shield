using System.Collections.Concurrent;
using System.ComponentModel;
using System.Runtime.CompilerServices;

namespace Onidev.Shield.App.Mvvm;

public abstract class ObservableObject : INotifyPropertyChanged
{
    private static readonly ConcurrentDictionary<string, PropertyChangedEventArgs> ArgsCache = new(StringComparer.Ordinal);

    public event PropertyChangedEventHandler? PropertyChanged;

    protected bool Setzen<T>(ref T feld, T wert, [CallerMemberName] string? name = null)
    {
        if (EqualityComparer<T>.Default.Equals(feld, wert))
        {
            return false;
        }
        feld = wert;
        Melden(name);
        return true;
    }

    protected void Melden([CallerMemberName] string? name = null)
    {
        var handler = PropertyChanged;
        if (handler is null)
        {
            return;
        }
        handler(this, ArgsCache.GetOrAdd(name ?? string.Empty, static n => new PropertyChangedEventArgs(n)));
    }

    protected void MeldenAlle(params string[] namen)
    {
        foreach (var n in namen)
        {
            Melden(n);
        }
    }
}
