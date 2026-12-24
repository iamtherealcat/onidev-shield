using System.Windows.Threading;
using Onidev.Shield.Assistent.Daten;
using Onidev.Shield.Assistent.Einstellungen;
using Onidev.Shield.Assistent.Gespraech;
using Onidev.Shield.Assistent.Oberflaeche;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent;

public static class AssistentFabrik
{
    public static AssistentSeite Erzeugen(EngineAufruf engine, Func<string?> berichteOrdner)
    {
        ArgumentNullException.ThrowIfNull(engine);
        ArgumentNullException.ThrowIfNull(berichteOrdner);
        var dispatcher = Dispatcher.CurrentDispatcher;
        var quelle = new ScanDatenQuelle(berichteOrdner, engine, dispatcher);
        var schluessel = SchluesselSpeicher.Standard();
        var transport = new MessagesTransport(schluessel, GespraechsSpeicher.Standard());
        var steuerung = new GespraechsSteuerung(transport, new WerkzeugKatalog(quelle));
        var vm = new AssistentViewModel(steuerung, schluessel, AssistentEinstellungenSpeicher.Standard(), dispatcher);
        return new AssistentSeite(vm);
    }
}
