using System.Diagnostics;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace Onidev.Shield.Core.Engine;

internal sealed partial class JobObjekt : IDisposable
{
    private const int JobObjectExtendedLimitInformation = 9;
    private const uint JobObjectLimitKillOnJobClose = 0x00002000;

    private readonly JobHandle _handle;

    private JobObjekt(JobHandle handle)
    {
        _handle = handle;
    }

    public static int LetzterFehler { get; private set; }

    public static JobObjekt? Erzeugen()
    {
        var handle = CreateJobObjectW(IntPtr.Zero, null);
        if (handle.IsInvalid)
        {
            LetzterFehler = Marshal.GetLastPInvokeError();
            handle.Dispose();
            return null;
        }
        var info = new ErweiterteGrenzen();
        info.Basis.LimitFlags = JobObjectLimitKillOnJobClose;
        if (!SetInformationJobObject(handle, JobObjectExtendedLimitInformation, ref info, (uint)Marshal.SizeOf<ErweiterteGrenzen>()))
        {
            LetzterFehler = Marshal.GetLastPInvokeError();
            handle.Dispose();
            return null;
        }
        return new JobObjekt(handle);
    }

    public bool Zuweisen(Process prozess)
    {
        ArgumentNullException.ThrowIfNull(prozess);
        try
        {
            if (AssignProcessToJobObject(_handle, prozess.SafeHandle))
            {
                return true;
            }
            LetzterFehler = Marshal.GetLastPInvokeError();
            return false;
        }
        catch (InvalidOperationException)
        {
            return false;
        }
    }

    public bool Beenden(uint exitCode)
    {
        if (_handle.IsClosed || _handle.IsInvalid)
        {
            return false;
        }
        return TerminateJobObject(_handle, exitCode);
    }

    public void Dispose() => _handle.Dispose();

    internal static bool EaAbbrechen(SafeHandle handle)
    {
        ArgumentNullException.ThrowIfNull(handle);
        if (handle.IsClosed || handle.IsInvalid)
        {
            return false;
        }
        var ok = false;
        try
        {
            handle.DangerousAddRef(ref ok);
            return CancelIoEx(handle.DangerousGetHandle(), IntPtr.Zero);
        }
        catch (ObjectDisposedException)
        {
            return false;
        }
        finally
        {
            if (ok)
            {
                handle.DangerousRelease();
            }
        }
    }

    [LibraryImport("kernel32.dll", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    private static partial JobHandle CreateJobObjectW(IntPtr lpJobAttributes, string? lpName);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool SetInformationJobObject(JobHandle hJob, int jobObjectInfoClass, ref ErweiterteGrenzen lpJobObjectInfo, uint cbJobObjectInfoLength);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool AssignProcessToJobObject(JobHandle hJob, SafeProcessHandle hProcess);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool TerminateJobObject(JobHandle hJob, uint uExitCode);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool CancelIoEx(IntPtr hFile, IntPtr lpOverlapped);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool CloseHandle(IntPtr hObject);

    internal sealed class JobHandle : SafeHandleZeroOrMinusOneIsInvalid
    {
        public JobHandle()
            : base(ownsHandle: true)
        {
        }

        protected override bool ReleaseHandle() => CloseHandle(handle);
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct BasisGrenzen
    {
        public long PerProcessUserTimeLimit;
        public long PerJobUserTimeLimit;
        public uint LimitFlags;
        public nuint MinimumWorkingSetSize;
        public nuint MaximumWorkingSetSize;
        public uint ActiveProcessLimit;
        public nuint Affinity;
        public uint PriorityClass;
        public uint SchedulingClass;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct EaZaehler
    {
        public ulong ReadOperationCount;
        public ulong WriteOperationCount;
        public ulong OtherOperationCount;
        public ulong ReadTransferCount;
        public ulong WriteTransferCount;
        public ulong OtherTransferCount;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ErweiterteGrenzen
    {
        public BasisGrenzen Basis;
        public EaZaehler IoInfo;
        public nuint ProcessMemoryLimit;
        public nuint JobMemoryLimit;
        public nuint PeakProcessMemoryUsed;
        public nuint PeakJobMemoryUsed;
    }
}
