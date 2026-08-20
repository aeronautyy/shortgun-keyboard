# Windows verification checklist

CI builds the app on Windows, launches it, and checks it survives startup — but
a GitHub runner has no speakers and nobody typing on it. These are the things
that can only be confirmed by a person at a real machine.

Run through this before publishing a Windows release.

## Getting a build

Either download `shotgun-keyboard-windows` from the artifacts of the latest
[CI run](https://github.com/aeronautyy/shortgun-keyboard/actions), or build it:

```powershell
git clone https://github.com/aeronautyy/shortgun-keyboard.git
cd shortgun-keyboard
dotnet publish Windows\ShotGunKeyboard.Windows -c Release -r win-x64 -o publish
.\publish\ShotGunKeyboard.exe
```

Needs the [.NET 8 SDK](https://dotnet.microsoft.com/download). SmartScreen will
warn on first run because the executable is unsigned — **More info** → **Run
anyway**.

## The checklist

### Startup

- [ ] The app starts with no error dialog
- [ ] A keyboard icon appears in the notification area (check the overflow "^" too)
- [ ] The window opens by itself on the very first run, and not on later runs
- [ ] No `crash.log` in `%APPDATA%\ShotGun Keyboard`

### The core promise

- [ ] **Typing anywhere makes a sound** — try Notepad, a browser, Explorer
- [ ] Typing is not slowed, delayed or swallowed; characters all arrive, in order
- [ ] Typing a fast burst produces a sound for **every** key, overlapping rather
      than cutting each other off
- [ ] Holding a key down does **not** machine-gun (auto-repeat is filtered)
- [ ] Enabling *Sound while a key repeats* in Settings makes holding a key repeat
- [ ] Sound latency feels immediate — no perceptible gap after the keypress

> If sounds lag, check the output device first. Bluetooth headphones add
> 100–200 ms of their own, exactly as on macOS.

### Tray and panel

- [ ] Left-clicking the tray icon opens the panel near the clock
- [ ] Clicking elsewhere dismisses it; Escape also closes it
- [ ] The On/Off button turns sounds off immediately, and back on
- [ ] Right-clicking the tray icon shows the menu
- [ ] The Sound submenu lists all 10 packs, each with its sounds
- [ ] Picking a sound from that submenu plays it and makes it current
- [ ] Nothing in the panel is clipped or overlapping at 100% and at 150% scaling

### Library and settings

- [ ] The library lists 10 packs and 34 sounds
- [ ] **Preview** plays the highlighted sound without changing the selection
- [ ] **Use this sound** changes what typing produces
- [ ] The volume slider changes keyboard-sound loudness only — the Windows
      volume mixer and other apps are unaffected
- [ ] Random mode gives a different sound from the pack on successive keys
- [ ] Turning off *Sound for modifier keys* silences Shift, Ctrl, Alt and Win

### Importing

- [ ] **Import…** accepts a `.wav` and an `.mp3`
- [ ] An imported sound appears under **My Sounds** and plays when typing
- [ ] A very quiet source file is boosted to roughly the level of the built-ins
- [ ] Rename and Delete both work; Delete removes the file from
      `%APPDATA%\ShotGun Keyboard\CustomSounds`

### Persistence and startup

- [ ] Quit and relaunch: sound, pack, volume and random mode are all remembered
- [ ] *Start with Windows* adds the entry — check with:
      `reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "ShotGun Keyboard"`
- [ ] Unticking it removes the entry again
- [ ] Launching a second copy says it is already running rather than doubling
      every sound

### Behaving well

- [ ] Idle CPU sits near zero in Task Manager while not typing
- [ ] Memory is stable after a few minutes of heavy typing (no steady climb)
- [ ] Turning sounds off releases the audio device — the app disappears from the
      Windows volume mixer
- [ ] Unplugging or switching the output device does not kill audio permanently

## If something is wrong

`%APPDATA%\ShotGun Keyboard\crash.log` holds any unhandled exception. Include it
in a bug report along with the Windows version and whether the machine is x64 or
ARM.
