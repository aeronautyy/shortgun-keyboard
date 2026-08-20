//
//  KeyboardHook.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using System.Runtime.InteropServices;

namespace ShotGunKeyboard.Core;

/// <summary>
/// Watches for key presses system-wide and reports only <em>that</em> one happened.
///
/// <para><b>Privacy.</b> The hook is a passive <c>WH_KEYBOARD_LL</c> observer: it
/// always calls the next hook in the chain and never returns a non-zero value,
/// so it cannot swallow, alter or delay a keystroke.</para>
///
/// <para>Unlike the macOS build, which never looks at the key code at all, this
/// one does read the virtual-key code — Windows offers no auto-repeat flag, so
/// there is no other way to tell a held key from a fast typist. The code is used
/// for exactly two decisions and then discarded:</para>
///
/// <list type="number">
///   <item>whether that same key is already held down, to suppress auto-repeat;</item>
///   <item>whether it is a modifier, to honour the "sound for modifier keys" setting.</item>
/// </list>
///
/// <para>All that survives a keystroke is one bit in <see cref="_isDown"/> saying
/// the key is currently held — the same thing any program can read at any time
/// from <c>GetAsyncKeyState</c> without any permission. No ordering is kept, no
/// history, no characters, nothing written to disk and nothing transmitted. The
/// only output of this class is a parameterless callback.</para>
/// </summary>
public sealed class KeyboardHook : IDisposable
{
    private const int WH_KEYBOARD_LL = 13;
    private const int HC_ACTION = 0;
    private const int WM_KEYDOWN = 0x0100;
    private const int WM_KEYUP = 0x0101;
    private const int WM_SYSKEYDOWN = 0x0104;
    private const int WM_SYSKEYUP = 0x0105;

    private delegate IntPtr HookProc(int nCode, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    private struct KbdLlHookStruct
    {
        public uint VkCode;
        public uint ScanCode;
        public uint Flags;
        public uint Time;
        public IntPtr ExtraInfo;
    }

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr SetWindowsHookEx(int idHook, HookProc lpfn, IntPtr hMod, uint dwThreadId);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnhookWindowsHookEx(IntPtr hhk);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr GetModuleHandle(string? lpModuleName);

    /// <summary>Raised on the hook thread for every qualifying key press.</summary>
    public Action? OnKeyPress;

    public bool IsRunning => _hook != IntPtr.Zero;

    public bool PlayForModifiers { get; set; } = true;
    public bool PlayOnKeyRepeat { get; set; }

    private IntPtr _hook = IntPtr.Zero;

    /// <summary>
    /// Held on a field, not passed inline: the delegate is handed to unmanaged
    /// code, and letting the GC collect it crashes the process the next time a
    /// key is pressed. This is the classic way to get this wrong.
    /// </summary>
    private HookProc? _callback;

    /// <summary>Which keys are currently held. One bit each, no ordering, no history.</summary>
    private readonly bool[] _isDown = new bool[256];

    /// <summary>
    /// Installs the hook. Must be called from a thread that pumps messages —
    /// a low-level hook is dispatched through the installing thread's message
    /// queue, and never fires without one.
    /// </summary>
    public bool Start()
    {
        if (IsRunning) return true;

        _callback = HookCallback;
        Array.Clear(_isDown);
        _hook = SetWindowsHookEx(WH_KEYBOARD_LL, _callback, GetModuleHandle(null), 0);

        if (_hook == IntPtr.Zero)
        {
            _callback = null;
            return false;
        }
        return true;
    }

    public void Stop()
    {
        if (_hook != IntPtr.Zero)
        {
            UnhookWindowsHookEx(_hook);
            _hook = IntPtr.Zero;
        }
        _callback = null;
        Array.Clear(_isDown);
    }

    private IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
    {
        // Anything slow here delays every keystroke on the machine, so the work
        // is limited to a couple of comparisons and a queue push.
        if (nCode == HC_ACTION)
        {
            var message = (int)wParam;

            if (message is WM_KEYDOWN or WM_SYSKEYDOWN)
            {
                var data = Marshal.PtrToStructure<KbdLlHookStruct>(lParam);
                var vk = data.VkCode;

                if (vk < 256)
                {
                    var repeating = _isDown[vk];
                    _isDown[vk] = true;

                    var allowed = (!repeating || PlayOnKeyRepeat)
                                  && (PlayForModifiers || !IsModifier(vk));
                    if (allowed) OnKeyPress?.Invoke();
                }
            }
            else if (message is WM_KEYUP or WM_SYSKEYUP)
            {
                var data = Marshal.PtrToStructure<KbdLlHookStruct>(lParam);
                if (data.VkCode < 256) _isDown[data.VkCode] = false;
            }
        }

        // Always pass the event on, untouched.
        return CallNextHookEx(_hook, nCode, wParam, lParam);
    }

    private static bool IsModifier(uint vk) => vk switch
    {
        0x10 or 0x11 or 0x12 => true,               // Shift, Control, Alt
        0x14 => true,                               // Caps Lock
        0x5B or 0x5C => true,                       // Left / Right Windows
        >= 0xA0 and <= 0xA5 => true,                // L/R Shift, Control, Alt
        0x90 or 0x91 => true,                       // Num Lock, Scroll Lock
        _ => false,
    };

    public void Dispose() => Stop();
}
