using System.Windows.Input;

namespace Onidev.Shield.App.Mvvm;

public sealed class AsyncRelayCommand : ICommand
{
    private readonly Func<object?, Task> _ausfuehren;
    private readonly Func<object?, bool>? _kann;
    private int _laufend;

    public AsyncRelayCommand(Func<Task> ausfuehren, Func<bool>? kann = null)
    {
        ArgumentNullException.ThrowIfNull(ausfuehren);
        _ausfuehren = _ => ausfuehren();
        _kann = kann is null ? null : _ => kann();
    }

    public AsyncRelayCommand(Func<object?, Task> ausfuehren, Func<object?, bool>? kann = null)
    {
        _ausfuehren = ausfuehren ?? throw new ArgumentNullException(nameof(ausfuehren));
        _kann = kann;
    }

    public static Action<Exception>? Fehlerbehandlung { get; set; }

    public bool ErlaubtParallel { get; init; }

    public bool Laeuft => _laufend > 0;

    public event EventHandler? CanExecuteChanged;

    public bool CanExecute(object? parameter) => (ErlaubtParallel || _laufend == 0) && (_kann?.Invoke(parameter) ?? true);

    public async void Execute(object? parameter) => await AusfuehrenAsync(parameter);

    public async Task AusfuehrenAsync(object? parameter = null)
    {
        if (!CanExecute(parameter))
        {
            return;
        }
        _laufend++;
        Aktualisieren();
        try
        {
            await _ausfuehren(parameter);
        }
        catch (OperationCanceledException)
        {
        }
        catch (Exception ex) when (Fehlerbehandlung is not null && ex is not OutOfMemoryException)
        {
            Fehlerbehandlung(ex);
        }
        finally
        {
            _laufend--;
            Aktualisieren();
        }
    }

    public void Aktualisieren() => CanExecuteChanged?.Invoke(this, EventArgs.Empty);
}
