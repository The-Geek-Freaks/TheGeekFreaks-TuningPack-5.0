using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
using Microsoft.Win32.SafeHandles;

namespace TGF
{
    // One finite request, owned by the open power window. No service or plan edits.
    public sealed class PowerSession : IDisposable
    {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct Reason
        {
            public uint Version, Flags;
            [MarshalAs(UnmanagedType.LPWStr)] public string Text;
            // Allocate the full REASON_CONTEXT union, including the detailed variant.
            public IntPtr Reserved1, Reserved2;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct LastInput { public uint Size, Tick; }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern SafeFileHandle PowerCreateRequest(ref Reason context);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool PowerSetRequest(SafeFileHandle h, int kind);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool PowerClearRequest(SafeFileHandle h, int kind);
        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool GetLastInputInfo(ref LastInput value);

        private const int Display = 0, SystemRequired = 1;
        private readonly object gate = new object();
        private readonly Stopwatch clock = new Stopwatch();
        private readonly TimeSpan duration;
        private SafeFileHandle handle;
        private Timer timer;
        private bool hasSystem, hasDisplay;

        public static double IdleSeconds()
        {
            LastInput input = new LastInput { Size = (uint)Marshal.SizeOf(typeof(LastInput)) };
            if (!GetLastInputInfo(ref input)) throw new Win32Exception(Marshal.GetLastWin32Error());
            uint elapsed = unchecked((uint)Environment.TickCount - input.Tick);
            // GetLastInputInfo can report a future tick. Never treat that as days of inactivity.
            return elapsed > Int32.MaxValue ? 0.0 : elapsed / 1000.0;
        }

        public PowerSession(int seconds, bool keepDisplay)
        {
            if (seconds < 1 || seconds > 86400) throw new ArgumentOutOfRangeException("seconds");
            duration = TimeSpan.FromSeconds(seconds);
            Reason reason = new Reason { Flags = 1, Text = "TGF 5.0.1 - Awake" };
            handle = PowerCreateRequest(ref reason);
            try
            {
                if (handle.IsInvalid || !PowerSetRequest(handle, SystemRequired))
                    throw new Win32Exception(Marshal.GetLastWin32Error());
                hasSystem = true;
                if (keepDisplay)
                {
                    if (!PowerSetRequest(handle, Display)) throw new Win32Exception(Marshal.GetLastWin32Error());
                    hasDisplay = true;
                }
                clock.Start();
                timer = new Timer(delegate { Dispose(); }, null, seconds * 1000, Timeout.Infinite);
            }
            catch { Dispose(); throw; }
        }

        public bool Active { get { lock (gate) return hasSystem; } }
        public bool DisplayRequested { get { lock (gate) return hasDisplay; } }
        public int RemainingSeconds
        {
            get { lock (gate) return hasSystem ? Math.Max(0, (int)Math.Ceiling((duration - clock.Elapsed).TotalSeconds)) : 0; }
        }

        public void Dispose()
        {
            lock (gate)
            {
                if (timer != null) { timer.Dispose(); timer = null; }
                if (handle == null) return;
                // The handle is closed even when Windows has already cleared a request after sleep.
                try
                {
                    if (hasDisplay) PowerClearRequest(handle, Display);
                    if (hasSystem) PowerClearRequest(handle, SystemRequired);
                }
                finally
                {
                    hasSystem = hasDisplay = false;
                    handle.Dispose();
                    handle = null;
                }
            }
        }
    }
}
