using System.Windows.Input;

namespace Onidev.Shield.App.Mvvm;

public sealed class RelayCommand : ICommand
{
    private readonly Action<object?> _ausfuehren;
    private readonly Func<object?, bool>? _kann;

    public RelayCommand(Action ausfuehren, Func<bool>? kann = null)
    {
        ArgumentNullException.ThrowIfNull(ausfuehren);
        _ausfuehren = _ => ausfuehren();
        _kann = kann is null ? null : _ => kann();
    }

    public RelayCommand(Action<object?> ausfuehren, Func<object?, bool>? kann = null)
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

    public void Aktualisieren() => CanExecuteChanged?.Invoke(this, EventArgs.Empty);
}
