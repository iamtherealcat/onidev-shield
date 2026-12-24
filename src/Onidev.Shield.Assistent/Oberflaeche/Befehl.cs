using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;

namespace Onidev.Shield.Assistent.Oberflaeche;

public sealed class Befehl : ICommand
{
    private readonly Action<object?> _ausfuehren;
    private readonly Func<object?, bool>? _kann;

    internal Befehl(Action ausfuehren, Func<bool>? kann = null)
        : this(_ => ausfuehren(), kann is null ? null : _ => kann())
    {
        ArgumentNullException.ThrowIfNull(ausfuehren);
    }

    internal Befehl(Action<object?> ausfuehren, Func<object?, bool>? kann = null)
    {
        _ausfuehren = ausfuehren ?? throw new ArgumentNullException(nameof(ausfuehren));
        _kann = kann;
    }

    public event EventHandler? CanExecuteChanged;

    public bool CanExecute(object? parameter) => _kann?.Invoke(parameter) ?? true;

    public void Execute(object? parameter)
    {
        if (CanExecute(parameter))
        {
            _ausfuehren(parameter);
        }
    }

    internal void Aktualisieren() => CanExecuteChanged?.Invoke(this, EventArgs.Empty);
}

public abstract class BeobachtbaresObjekt : INotifyPropertyChanged
{
    private protected BeobachtbaresObjekt()
    {
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    private protected void Melden([CallerMemberName] string? name = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));

    private protected bool Setzen<T>(ref T feld, T wert, [CallerMemberName] string? name = null)
    {
        if (EqualityComparer<T>.Default.Equals(feld, wert))
        {
            return false;
        }
        feld = wert;
        Melden(name);
        return true;
    }
}
