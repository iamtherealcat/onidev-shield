using System.Runtime.InteropServices;
using System.Security.Cryptography;

namespace Onidev.Shield.Assistent.Sicherheit;

internal static unsafe class Dpapi
{
    public static byte[] Schuetzen(ReadOnlySpan<byte> klartext, ReadOnlySpan<byte> entropie)
    {
        fixed (byte* k = klartext)
        fixed (byte* e = entropie)
        {
            var ein = new Nativ.DatenBlob { Groesse = klartext.Length, Daten = k };
            var ent = new Nativ.DatenBlob { Groesse = entropie.Length, Daten = e };
            var aus = default(Nativ.DatenBlob);
            if (!Nativ.CryptProtectData(&ein, null, &ent, IntPtr.Zero, IntPtr.Zero, Nativ.CryptprotectUiForbidden, &aus))
            {
                throw new CryptographicException("Der Schlüssel ließ sich nicht verschlüsseln (Fehler " + Marshal.GetLastPInvokeError() + ").");
            }
            try
            {
                return new ReadOnlySpan<byte>(aus.Daten, aus.Groesse).ToArray();
            }
            finally
            {
                Nativ.LocalFree((IntPtr)aus.Daten);
            }
        }
    }

    public static byte[] Entschluesseln(ReadOnlySpan<byte> geschuetzt, ReadOnlySpan<byte> entropie)
    {
        fixed (byte* g = geschuetzt)
        fixed (byte* e = entropie)
        {
            var ein = new Nativ.DatenBlob { Groesse = geschuetzt.Length, Daten = g };
            var ent = new Nativ.DatenBlob { Groesse = entropie.Length, Daten = e };
            var aus = default(Nativ.DatenBlob);
            if (!Nativ.CryptUnprotectData(&ein, null, &ent, IntPtr.Zero, IntPtr.Zero, Nativ.CryptprotectUiForbidden, &aus))
            {
                throw new CryptographicException("Der gespeicherte Schlüssel ließ sich nicht entschlüsseln (Fehler " + Marshal.GetLastPInvokeError() + ").");
            }
            try
            {
                return new ReadOnlySpan<byte>(aus.Daten, aus.Groesse).ToArray();
            }
            finally
            {
                new Span<byte>(aus.Daten, aus.Groesse).Clear();
                Nativ.LocalFree((IntPtr)aus.Daten);
            }
        }
    }
}
