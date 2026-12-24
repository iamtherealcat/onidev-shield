using System.Collections.Specialized;
using System.ComponentModel;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Threading;
using Onidev.Shield.Assistent.Darstellung;

namespace Onidev.Shield.Assistent.Oberflaeche;

public sealed partial class AssistentSeite : UserControl, IDisposable
{
    private readonly AssistentViewModel _vm;
    private bool _fokusAusstehend;
    private bool _amEnde = true;
    private bool _entsorgt;

    internal AssistentSeite(AssistentViewModel vm)
    {
        _vm = vm ?? throw new ArgumentNullException(nameof(vm));
        InitializeComponent();
        DataContext = vm;
        vm.FundOeffnenAngefordert += FundWeitergeben;
        vm.LinkOeffnenAngefordert += LinkWeitergeben;
        vm.EingabeFokusAngefordert += FokusAnfordern;
        vm.PropertyChanged += ViewModelGeaendert;
        vm.Eintraege.CollectionChanged += EintraegeGeaendert;
        AddHandler(MarkdownAnzeige.FundLinkGeklicktEvent, new EventHandler<FundLinkEventArgs>(FundLinkGeklickt));
        AddHandler(MarkdownAnzeige.WebLinkGeklicktEvent, new EventHandler<WebLinkEventArgs>(WebLinkGeklickt));
        IsVisibleChanged += SichtbarkeitGeaendert;
    }

    public event Action<string>? FundOeffnenAngefordert;

    public event Action<Uri>? LinkOeffnenAngefordert;

    public AssistentViewModel ViewModel => _vm;

    public void FrageZuFund(string fundId, string titel) => _vm.FrageZuFund(fundId, titel);

    public void Dispose()
    {
        if (_entsorgt)
        {
            return;
        }
        _entsorgt = true;
        _vm.FundOeffnenAngefordert -= FundWeitergeben;
        _vm.LinkOeffnenAngefordert -= LinkWeitergeben;
        _vm.EingabeFokusAngefordert -= FokusAnfordern;
        _vm.PropertyChanged -= ViewModelGeaendert;
        _vm.Eintraege.CollectionChanged -= EintraegeGeaendert;
        IsVisibleChanged -= SichtbarkeitGeaendert;
        SchluesselFeld.Clear();
        _vm.Dispose();
    }

    private void FundWeitergeben(string fundId) => FundOeffnenAngefordert?.Invoke(fundId);

    private void LinkWeitergeben(Uri uri) => LinkOeffnenAngefordert?.Invoke(uri);

    private void FundLinkGeklickt(object? sender, FundLinkEventArgs e)
    {
        e.Handled = true;
        _vm.FundLinkAnfordern(e.FundId);
    }

    private void WebLinkGeklickt(object? sender, WebLinkEventArgs e)
    {
        e.Handled = true;
        _vm.LinkAnfordern(e.Ziel);
    }

    private void EingabeFeld_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter && (Keyboard.Modifiers & (ModifierKeys.Shift | ModifierKeys.Control | ModifierKeys.Alt)) == 0)
        {
            e.Handled = true;
            if (_vm.SendenBefehl.CanExecute(null))
            {
                _vm.SendenBefehl.Execute(null);
            }
        }
    }

    private void SchluesselSpeichern_Click(object sender, RoutedEventArgs e) => SchluesselUebernehmen();

    private void SchluesselFeld_KeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter)
        {
            e.Handled = true;
            SchluesselUebernehmen();
        }
    }

    private void SchluesselUebernehmen()
    {
        if (_vm.SchluesselSpeichern(SchluesselFeld.Password))
        {
            SchluesselFeld.Clear();
        }
    }

    private void ViewModelGeaendert(object? sender, PropertyChangedEventArgs e)
    {
        if (string.Equals(e.PropertyName, nameof(AssistentViewModel.SchluesselPanelSichtbar), StringComparison.Ordinal)
            && !_vm.SchluesselPanelSichtbar)
        {
            SchluesselFeld.Clear();
        }
    }

    private void EintraegeGeaendert(object? sender, NotifyCollectionChangedEventArgs e)
    {
        if (e.Action == NotifyCollectionChangedAction.Reset
            || (e.NewItems is { Count: > 0 } neu && neu[0] is NutzerEintragViewModel))
        {
            _amEnde = true;
        }
    }

    private void VerlaufScroller_ScrollChanged(object sender, ScrollChangedEventArgs e)
    {
        if (e.ExtentHeightChange == 0 && e.ViewportHeightChange == 0)
        {
            _amEnde = VerlaufScroller.VerticalOffset >= VerlaufScroller.ScrollableHeight - 8;
            return;
        }
        if (_amEnde)
        {
            VerlaufScroller.ScrollToEnd();
        }
    }

    private void FokusAnfordern()
    {
        if (IsVisible)
        {
            EingabeFokussieren();
        }
        else
        {
            _fokusAusstehend = true;
        }
    }

    private void SichtbarkeitGeaendert(object sender, DependencyPropertyChangedEventArgs e)
    {
        if (!IsVisible)
        {
            return;
        }
        if (_fokusAusstehend || !IsKeyboardFocusWithin)
        {
            _fokusAusstehend = false;
            EingabeFokussieren();
        }
    }

    private void EingabeFokussieren() =>
        Dispatcher.InvokeAsync(() =>
        {
            if (_entsorgt || !EingabeFeld.IsVisible)
            {
                return;
            }
            EingabeFeld.Focus();
            Keyboard.Focus(EingabeFeld);
            EingabeFeld.CaretIndex = EingabeFeld.Text.Length;
        }, DispatcherPriority.Input);
}
