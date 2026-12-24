using System.Collections.Specialized;
using System.ComponentModel;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace Onidev.Shield.App.Controls;

public static class AutoScroll
{
    public static readonly DependencyProperty AktivProperty = DependencyProperty.RegisterAttached(
        "Aktiv", typeof(bool), typeof(AutoScroll), new PropertyMetadata(false, AktivGeaendert));

    private static readonly DependencyProperty ZustandProperty = DependencyProperty.RegisterAttached(
        "Zustand", typeof(Zustand), typeof(AutoScroll), new PropertyMetadata(null));

    public static bool GetAktiv(DependencyObject d) => (bool)d.GetValue(AktivProperty);

    public static void SetAktiv(DependencyObject d, bool v) => d.SetValue(AktivProperty, v);

    private static void AktivGeaendert(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is not ItemsControl liste)
        {
            return;
        }
        if (e.NewValue is true && liste.GetValue(ZustandProperty) is null)
        {
            var z = new Zustand(liste);
            liste.SetValue(ZustandProperty, z);
            liste.Loaded += z.BeimLaden;
            liste.Unloaded += z.BeimEntladen;
            if (liste.IsLoaded)
            {
                z.Verbinden();
            }
        }
    }

    private sealed class Zustand
    {
        private readonly ItemsControl _liste;
        private readonly DependencyPropertyDescriptor? _quellenBeschreibung =
            DependencyPropertyDescriptor.FromProperty(ItemsControl.ItemsSourceProperty, typeof(ItemsControl));

        private ScrollViewer? _sv;
        private INotifyCollectionChanged? _quelle;
        private bool _amEnde = true;
        private bool _geplant;
        private bool _verbunden;

        public Zustand(ItemsControl liste)
        {
            _liste = liste;
        }

        public void BeimLaden(object sender, RoutedEventArgs e) => Verbinden();

        public void BeimEntladen(object sender, RoutedEventArgs e) => Trennen();

        public void Verbinden()
        {
            if (_verbunden)
            {
                return;
            }
            _verbunden = true;
            _sv = Finden(_liste);
            if (_sv is not null)
            {
                _sv.ScrollChanged += BeimScrollen;
            }
            _quellenBeschreibung?.AddValueChanged(_liste, QuelleGeaendert);
            QuelleSetzen(_liste.ItemsSource as INotifyCollectionChanged);
            ZumEndePlanen();
        }

        public void Trennen()
        {
            if (!_verbunden)
            {
                return;
            }
            _verbunden = false;
            if (_sv is not null)
            {
                _sv.ScrollChanged -= BeimScrollen;
            }
            _quellenBeschreibung?.RemoveValueChanged(_liste, QuelleGeaendert);
            QuelleSetzen(null);
        }

        private void QuelleGeaendert(object? sender, EventArgs e) => QuelleSetzen(_liste.ItemsSource as INotifyCollectionChanged);

        private void QuelleSetzen(INotifyCollectionChanged? neu)
        {
            if (_quelle is not null)
            {
                _quelle.CollectionChanged -= BeiAenderung;
            }
            _quelle = neu;
            if (_quelle is not null)
            {
                _quelle.CollectionChanged += BeiAenderung;
            }
            _amEnde = true;
        }

        private void BeimScrollen(object sender, ScrollChangedEventArgs e)
        {
            if (_sv is null)
            {
                return;
            }
            if (e.ExtentHeightChange == 0 && e.ViewportHeightChange == 0)
            {
                _amEnde = _sv.VerticalOffset >= _sv.ScrollableHeight - 2;
            }
            else if (_amEnde && e.ExtentHeightChange > 0)
            {
                _sv.ScrollToEnd();
            }
        }

        private void BeiAenderung(object? sender, NotifyCollectionChangedEventArgs e) => ZumEndePlanen();

        private void ZumEndePlanen()
        {
            if (!_amEnde || _geplant)
            {
                return;
            }
            _geplant = true;
            _liste.Dispatcher.BeginInvoke(DispatcherPriority.Loaded, () =>
            {
                _geplant = false;
                if (_amEnde)
                {
                    _sv?.ScrollToEnd();
                }
            });
        }

        private static ScrollViewer? Finden(DependencyObject wurzel)
        {
            if (wurzel is ScrollViewer sv)
            {
                return sv;
            }
            var n = VisualTreeHelper.GetChildrenCount(wurzel);
            for (var i = 0; i < n; i++)
            {
                if (Finden(VisualTreeHelper.GetChild(wurzel, i)) is { } gefunden)
                {
                    return gefunden;
                }
            }
            return null;
        }
    }
}
