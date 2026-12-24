using System.Security.Principal;

namespace Onidev.Shield.Core.Infrastruktur;

public static class AdminInfo
{
    public static bool IstAdmin()
    {
        try
        {
            using var identitaet = WindowsIdentity.GetCurrent();
            return new WindowsPrincipal(identitaet).IsInRole(WindowsBuiltInRole.Administrator);
        }
        catch (Exception ex) when (ex is System.Security.SecurityException or UnauthorizedAccessException)
        {
            return false;
        }
    }
}
