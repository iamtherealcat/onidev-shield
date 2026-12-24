using System.Reflection;
using System.Runtime.InteropServices;

namespace Onidev.Shield.App.Services;

internal static class OhneAdminrechte
{
    private const int CsidlDesktop = 0;
    private const int SwcDesktop = 8;
    private const int SwfoNeedDispatch = 1;
    private const uint SvgioBackground = 0;
    private const int SwShowNormal = 1;

    private static readonly Guid ClsidShellWindows = new("9BA05972-F6A8-11CF-A442-00A0C90A8F39");
    private static readonly Guid SidTopLevelBrowser = new("4C96BE40-915C-11CF-99D3-00AA004AE837");
    private static readonly Guid IidShellBrowser = new("000214E2-0000-0000-C000-000000000046");
    private static readonly Guid IidDispatch = new("00020400-0000-0000-C000-000000000046");

    private static readonly TimeSpan Zeitlimit = TimeSpan.FromSeconds(5);

    public static bool Ausfuehren(string datei, string? argumente, out string? fehler) =>
        AufStaThread(shell =>
        {
            shell.GetType().InvokeMember("ShellExecute", BindingFlags.InvokeMethod, null, shell,
                [datei, argumente ?? string.Empty, string.Empty, "open", SwShowNormal]);
        }, out fehler);

    public static bool Pruefen(out string? fehler) => AufStaThread(_ => { }, out fehler);

    private static bool AufStaThread(Action<object> aktion, out string? fehler)
    {
        string? f = null;
        var ok = false;
        var thread = new Thread(() =>
        {
            try
            {
                ok = MitShell(aktion, out f);
            }
            catch (Exception ex) when (ex is COMException or InvalidCastException or InvalidOperationException or ArgumentException
                                           or MissingMemberException or TargetInvocationException or NotSupportedException
                                           or UnauthorizedAccessException or TypeLoadException)
            {
                f = (ex is TargetInvocationException { InnerException: { } inner } ? inner : ex).Message;
            }
        })
        {
            IsBackground = true,
            Name = "Öffnen ohne Adminrechte",
        };
        thread.SetApartmentState(ApartmentState.STA);
        thread.Start();
        if (!thread.Join(Zeitlimit))
        {
            fehler = "Windows hat nicht rechtzeitig geantwortet.";
            return false;
        }
        fehler = f;
        return ok;
    }

    private static bool MitShell(Action<object> aktion, out string? fehler)
    {
        fehler = null;
        var objekte = new List<object>();
        try
        {
            var typ = Type.GetTypeFromCLSID(ClsidShellWindows, throwOnError: true)!;
            var fensterListe = Activator.CreateInstance(typ) ?? throw new InvalidOperationException("ShellWindows nicht verfügbar.");
            objekte.Add(fensterListe);

            object ort = CsidlDesktop;
            object? wurzel = null;
            var hr = ((IShellWindowsCom)fensterListe).FindWindowSW(ref ort, ref wurzel, SwcDesktop, out _, SwfoNeedDispatch, out var desktop);
            if (hr != 0 || desktop is null)
            {
                fehler = "Der Windows-Desktop (Explorer) wurde nicht gefunden.";
                return false;
            }
            objekte.Add(desktop);

            var sid = SidTopLevelBrowser;
            var iid = IidShellBrowser;
            Marshal.ThrowExceptionForHR(((IServiceProviderCom)desktop).QueryService(ref sid, ref iid, out var browser));
            if (browser is null)
            {
                fehler = "Der Desktop-Browser der Shell ist nicht verfügbar.";
                return false;
            }
            objekte.Add(browser);

            Marshal.ThrowExceptionForHR(((IShellBrowserCom)browser).QueryActiveShellView(out var ansicht));
            if (ansicht is null)
            {
                fehler = "Die Desktop-Ansicht der Shell ist nicht verfügbar.";
                return false;
            }
            objekte.Add(ansicht);

            var idisp = IidDispatch;
            Marshal.ThrowExceptionForHR(ansicht.GetItemObject(SvgioBackground, ref idisp, out var ordnerAnsicht));
            if (ordnerAnsicht is null)
            {
                fehler = "Die Ordneransicht des Desktops ist nicht verfügbar.";
                return false;
            }
            objekte.Add(ordnerAnsicht);

            var shell = ordnerAnsicht.GetType().InvokeMember("Application", BindingFlags.GetProperty, null, ordnerAnsicht, null);
            if (shell is null)
            {
                fehler = "Das Shell-Objekt ist nicht verfügbar.";
                return false;
            }
            objekte.Add(shell);

            aktion(shell);
            return true;
        }
        finally
        {
            for (var i = objekte.Count - 1; i >= 0; i--)
            {
                if (Marshal.IsComObject(objekte[i]))
                {
                    Marshal.ReleaseComObject(objekte[i]);
                }
            }
        }
    }

    [ComImport]
    [Guid("85CB6900-4D95-11CF-960C-0080C7F4EE85")]
    [InterfaceType(ComInterfaceType.InterfaceIsDual)]
    private interface IShellWindowsCom
    {
        void Platzhalter1();

        void Platzhalter2();

        void Platzhalter3();

        void Platzhalter4();

        void Platzhalter5();

        void Platzhalter6();

        void Platzhalter7();

        void Platzhalter8();

        [PreserveSig]
        int FindWindowSW(ref object pvarLoc, ref object? pvarLocRoot, int swClass, out int phwnd, int swfwOptions,
            [MarshalAs(UnmanagedType.IDispatch)] out object? ppdispOut);
    }

    [ComImport]
    [Guid("6D5140C1-7436-11CE-8034-00AA006009FA")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IServiceProviderCom
    {
        [PreserveSig]
        int QueryService(ref Guid guidService, ref Guid riid, [MarshalAs(UnmanagedType.IUnknown)] out object? ppvObject);
    }

    [ComImport]
    [Guid("000214E2-0000-0000-C000-000000000046")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IShellBrowserCom
    {
        void Platzhalter1();

        void Platzhalter2();

        void Platzhalter3();

        void Platzhalter4();

        void Platzhalter5();

        void Platzhalter6();

        void Platzhalter7();

        void Platzhalter8();

        void Platzhalter9();

        void Platzhalter10();

        void Platzhalter11();

        void Platzhalter12();

        [PreserveSig]
        int QueryActiveShellView(out IShellViewCom? ppshv);
    }

    [ComImport]
    [Guid("000214E3-0000-0000-C000-000000000046")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IShellViewCom
    {
        void Platzhalter1();

        void Platzhalter2();

        void Platzhalter3();

        void Platzhalter4();

        void Platzhalter5();

        void Platzhalter6();

        void Platzhalter7();

        void Platzhalter8();

        void Platzhalter9();

        void Platzhalter10();

        void Platzhalter11();

        void Platzhalter12();

        [PreserveSig]
        int GetItemObject(uint uItem, ref Guid riid, [MarshalAs(UnmanagedType.IDispatch)] out object? ppv);
    }
}
