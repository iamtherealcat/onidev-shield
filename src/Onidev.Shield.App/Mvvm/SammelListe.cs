using System.Collections;
using System.Collections.Specialized;
using System.ComponentModel;

namespace Onidev.Shield.App.Mvvm;

public sealed class SammelListe<T> : IList<T>, IList, IReadOnlyList<T>, INotifyCollectionChanged, INotifyPropertyChanged
    where T : class
{
    private static readonly NotifyCollectionChangedEventArgs ResetArgs = new(NotifyCollectionChangedAction.Reset);
    private static readonly PropertyChangedEventArgs CountArgs = new(nameof(Count));
    private static readonly PropertyChangedEventArgs IndexerArgs = new("Item[]");

    private readonly List<T> _liste = [];

    public SammelListe(int kapazitaet = int.MaxValue, int ueberhang = 0)
    {
        Kapazitaet = Math.Max(1, kapazitaet);
        Ueberhang = Math.Clamp(ueberhang, 0, Kapazitaet - 1);
    }

    public int Kapazitaet { get; }

    public int Ueberhang { get; }

    public int EinzelnBis { get; init; } = 8;

    public event NotifyCollectionChangedEventHandler? CollectionChanged;

    public event PropertyChangedEventHandler? PropertyChanged;

    public int Count => _liste.Count;

    public T this[int index] => _liste[index];

    T IList<T>.this[int index]
    {
        get => _liste[index];
        set => throw new NotSupportedException();
    }

    object? IList.this[int index]
    {
        get => _liste[index];
        set => throw new NotSupportedException();
    }

    public void Hinzufuegen(T element)
    {
        ArgumentNullException.ThrowIfNull(element);
        if (_liste.Count + 1 > Kapazitaet)
        {
            _liste.Add(element);
            Kuerzen();
            ResetMelden();
            return;
        }
        _liste.Add(element);
        CollectionChanged?.Invoke(this, new NotifyCollectionChangedEventArgs(NotifyCollectionChangedAction.Add, element, _liste.Count - 1));
        ZahlMelden();
    }

    public void HinzufuegenAlle(IReadOnlyList<T> elemente)
    {
        ArgumentNullException.ThrowIfNull(elemente);
        if (elemente.Count == 0)
        {
            return;
        }
        var kuerzen = _liste.Count + elemente.Count > Kapazitaet;
        if (!kuerzen && elemente.Count <= EinzelnBis)
        {
            foreach (var e in elemente)
            {
                Hinzufuegen(e);
            }
            return;
        }
        _liste.AddRange(elemente);
        if (kuerzen)
        {
            Kuerzen();
        }
        ResetMelden();
    }

    public void Leeren()
    {
        if (_liste.Count == 0)
        {
            return;
        }
        _liste.Clear();
        ResetMelden();
    }

    public void Ersetzen(IEnumerable<T> elemente)
    {
        ArgumentNullException.ThrowIfNull(elemente);
        _liste.Clear();
        _liste.AddRange(elemente);
        if (_liste.Count > Kapazitaet)
        {
            Kuerzen();
        }
        ResetMelden();
    }

    private void Kuerzen()
    {
        var weg = _liste.Count - Kapazitaet + Ueberhang;
        if (weg > 0)
        {
            _liste.RemoveRange(0, Math.Min(weg, _liste.Count));
        }
    }

    private void ResetMelden()
    {
        CollectionChanged?.Invoke(this, ResetArgs);
        ZahlMelden();
    }

    private void ZahlMelden()
    {
        PropertyChanged?.Invoke(this, CountArgs);
        PropertyChanged?.Invoke(this, IndexerArgs);
    }

    public int IndexOf(T item) => _liste.IndexOf(item);

    public bool Contains(T item) => _liste.Contains(item);

    public void CopyTo(T[] array, int arrayIndex) => _liste.CopyTo(array, arrayIndex);

    public List<T>.Enumerator GetEnumerator() => _liste.GetEnumerator();

    IEnumerator<T> IEnumerable<T>.GetEnumerator() => _liste.GetEnumerator();

    IEnumerator IEnumerable.GetEnumerator() => _liste.GetEnumerator();

    bool ICollection<T>.IsReadOnly => true;

    bool IList.IsReadOnly => true;

    bool IList.IsFixedSize => false;

    bool ICollection.IsSynchronized => false;

    object ICollection.SyncRoot => ((ICollection)_liste).SyncRoot;

    void ICollection<T>.Add(T item) => Hinzufuegen(item);

    void ICollection<T>.Clear() => Leeren();

    bool ICollection<T>.Remove(T item) => throw new NotSupportedException();

    void IList<T>.Insert(int index, T item) => throw new NotSupportedException();

    void IList<T>.RemoveAt(int index) => throw new NotSupportedException();

    int IList.Add(object? value) => throw new NotSupportedException();

    void IList.Clear() => Leeren();

    bool IList.Contains(object? value) => value is T t && _liste.Contains(t);

    int IList.IndexOf(object? value) => value is T t ? _liste.IndexOf(t) : -1;

    void IList.Insert(int index, object? value) => throw new NotSupportedException();

    void IList.Remove(object? value) => throw new NotSupportedException();

    void IList.RemoveAt(int index) => throw new NotSupportedException();

    void ICollection.CopyTo(Array array, int index) => ((ICollection)_liste).CopyTo(array, index);
}
