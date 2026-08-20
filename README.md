<div align="center">

<img src="docs/screenshots/menu-bar.png" width="330" alt="ShotGun Keyboard menu bar panel">

# ShotGun Keyboard

**Give every keystroke a sound effect — on macOS and Windows.**

A native menu bar / tray utility that plays a sound the instant you press a key,
in every application, without ever getting in the way of your typing.

[![macOS](https://img.shields.io/badge/macOS-13%2B-black)](https://www.apple.com/macos/)
[![Windows](https://img.shields.io/badge/Windows-10%2B-0078D4)](https://www.microsoft.com/windows)
[![Swift](https://img.shields.io/badge/Swift-5-orange)](https://swift.org)
[![Universal](https://img.shields.io/badge/binary-Apple%20silicon%20%2B%20Intel-blue)]()
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

</div>

---

Type in Safari, VS Code, Terminal, Notes, Explorer or Finder — every key press
fires the sound you picked. Choose a shotgun blast, a mechanical switch, a
typewriter, a laser, an arcade coin, or import your own audio.

**One key press = one sound.**

## Contents

- [Install](#install) · [Features](#features) · [Screenshots](#screenshots)
- [Permissions](#permissions) · [Privacy](#privacy)
- [How it works](#how-it-works) · [Performance](#performance)
- [Building from source](#building-from-source) · [The sounds](#the-sounds) · [Releasing](#releasing)

---

## Install

Grab the build for your platform from
[Releases](https://github.com/aeronautyy/shortgun-keyboard/releases).

### macOS

Open `ShotGun-Keyboard-*.dmg` and drag **ShotGun Keyboard** to your Applications
folder.

On first launch the app asks for **Accessibility** access — it cannot detect key
presses without it. The built-in setup page walks you through granting it and
switches itself on the moment you tick the box.

> [!NOTE]
> If macOS says *"ShotGun Keyboard can't be opened because Apple cannot check it
> for malicious software"*, this build is not notarised. Right-click the app in
> Applications, choose **Open**, then **Open** again. You only need to do this
> once.

**Requirements:** macOS 13 Ventura or later. Universal binary — Apple silicon
and Intel.

### Windows

Download and run `ShotGun-Keyboard-*-Setup.exe` from
[Releases](https://github.com/aeronautyy/shortgun-keyboard/releases). It
installs ShotGun Keyboard for the current user, adds Start-menu shortcuts for
the app and its uninstaller, and registers it in **Settings → Apps → Installed
apps**. It needs no .NET download.

No permission prompt is needed — Windows lets an ordinary program observe the
keyboard, which is precisely why the [privacy section](#privacy) below matters.

> [!NOTE]
> SmartScreen will show *"Windows protected your PC"* the first time, because
> the executable is not signed with a code-signing certificate. Click **More
> info** → **Run anyway**.

**Requirements:** Windows 10 (1607) or later, 64-bit. No .NET install needed —
the runtime is bundled.

---

## Features

| | |
|---|---|
| **Works everywhere** | A listen-only event tap sees key presses in every application, without altering them. |
| **One master switch** | Turning it off removes the event tap and releases the audio device entirely. |
| **34 sounds, 10 packs** | Shotgun · Mechanical Keyboard · Typewriter · Pistol · Laser · Sci-Fi · Drum Kit · Bubble Pop · Click · Arcade. |
| **Random mode** | Draws a different sound from the active pack on every key press. |
| **Pitch variation** | Detunes each hit by up to ±5% so fast typing never sounds like a loop. |
| **Custom sounds** | Import WAV, AIFF, MP3, M4A, CAF or FLAC. Preview, rename and delete them in place. |
| **Independent volume** | Affects keyboard sounds only — your system volume is never touched. |
| **Instant previews** | Audition any sound from the library, the menu, or by releasing the volume slider. |
| **Launch at login** | Built on `SMAppService`, the current supported API. |
| **Remembers everything** | Every preference and imported sound persists across launches. |
| **Genuinely private** | The app never reads *which* key you pressed. See [Privacy](#privacy). |

---

## Screenshots

<div align="center">

<img src="docs/screenshots/library.png" width="88%" alt="Sound library">

*Browse ten packs, preview any sound, and pick the one your keystrokes make.*

<br>

<img src="docs/screenshots/settings.png" width="88%" alt="Settings">

*Every preference in one place, in a native macOS settings layout.*

<br>

<img src="docs/screenshots/privacy.png" width="88%" alt="Privacy page">

*The app states exactly what it does with your keystrokes — and what it cannot do.*

</div>

---

## Permissions

macOS will not let any application observe the keyboard without explicit
approval. ShotGun Keyboard accepts **either** of the following — only one is
needed:

| Permission | Where to grant it |
|---|---|
| **Accessibility** *(recommended)* | System Settings › Privacy & Security › Accessibility |
| **Input Monitoring** *(alternative)* | System Settings › Privacy & Security › Input Monitoring |

The in-app **Permissions** page explains this in place, shows the live status of
both, and links straight to the correct System Settings pane.

Rather than trusting `AXIsProcessTrusted()`, the app simply **retries creating
the event tap** every couple of seconds — easing off to every ten after the
first half-minute — and reports itself as *On* the moment that succeeds. Those
TCC queries can disagree with what macOS will actually permit, so the capability
itself is treated as the source of truth. Sounds therefore start working the
instant you flick the switch, with no relaunch.

### If the toggle is on but the app still says permission is missing

This is almost always the **code signature**. macOS identifies an application by
its *designated requirement*. For an ad-hoc signed build that requirement is a
`cdhash`, which changes on every single build — so a stored grant silently stops
matching and does nothing.

Check what you have:

```bash
codesign -dvv "/Applications/ShotGun Keyboard.app" 2>&1 | grep -E "Authority|Signature"
```

`Signature=adhoc` is the problem case. A build signed with a real certificate
gets a stable requirement instead:

```
designated => identifier "com.forzuna.ShotGunKeyboard" and anchor apple generic
              and certificate leaf[subject.CN] = "…"
```

To clear a stale grant and start over:

```bash
tccutil reset Accessibility com.forzuna.ShotGunKeyboard
tccutil reset ListenEvent   com.forzuna.ShotGunKeyboard
```

Quitting and reopening the app also helps — macOS often only gives a freshly
launched process the access granted while an older one was running. There is a
**Quit & Reopen** button on the Permissions page for exactly this.

---

## Privacy

**This is not a keylogger, and it is built so that it cannot become one.**

- Key presses are **never** saved, buffered, counted or logged.
- Nothing is transmitted. The app makes **no network connections whatsoever**.
- Typed words and sentences are never reconstructed or analysed.
- **The app never reads which key was pressed.** The event callback reads exactly
  two things: the event *type* (key down or modifier change) and the *auto-repeat
  flag*. It never asks the event for its key code or its characters.
- The tap is created `.listenOnly`, so macOS forbids it from modifying or
  blocking input. Your keystrokes pass through untouched.
- Turning keyboard sounds off removes the tap entirely — the app then receives
  nothing at all.

### Where the two platforms differ

macOS gives the event tap an auto-repeat flag, so the Mac build can filter held
keys **without ever looking at the key code**. Windows provides no such flag.
The Windows build therefore does read the virtual-key code, and uses it for
exactly two decisions before discarding it:

1. whether that same key is already held down, to suppress auto-repeat;
2. whether it is a modifier, to honour the "sound for modifier keys" setting.

All that survives a keystroke is one bit saying the key is currently held — the
same thing any program can read at any time from `GetAsyncKeyState`, with no
permission at all. No ordering is kept, no characters are produced, nothing is
written to disk and nothing is transmitted.

This is the one place the two versions are not identical, and it is written down
here rather than glossed over.

### Read it yourself

The entire keyboard-facing surface is one short file per platform, kept small on
purpose so the claim can be checked rather than trusted:

- macOS — [`ShotGunKeyboard/Core/KeyboardMonitor.swift`](ShotGunKeyboard/Core/KeyboardMonitor.swift)
- Windows — [`Windows/ShotGunKeyboard.Windows/Core/KeyboardHook.cs`](Windows/ShotGunKeyboard.Windows/Core/KeyboardHook.cs)

---

## How it works

### Keyboard detection

A `CGEvent` tap at `.cgSessionEventTap` listening for `keyDown` and
`flagsChanged`, running on **its own high-priority thread with its own run
loop**. Sharing the main run loop would let a busy UI delay callbacks far enough
for macOS to disable the tap as unresponsive; if the system disables it anyway,
the callback re-enables it.

Modifier keys are resolved by comparing the event's modifier bit-mask against the
previous one — a mask that gained bits is a press, one that lost bits is a
release, and releases stay silent. Only the mask is examined, never which
physical key produced it.

### Audio

`AVAudioEngine` driving a pool of **16 `AVAudioPlayerNode` voices**, connected
once at startup and left in the playing state. Triggering a sound is a single
`scheduleBuffer` call — there is no engine start-up, node start-up, decoding or
format conversion anywhere on the hot path.

- Every sound is decoded **once** into a 48 kHz stereo float buffer, exactly the
  format the graph is wired for.
- Per-sound gain is baked into the samples at load time rather than applied to
  the node, because node volume is capped at `1.0` and could never lift a quiet
  imported file up to the level of the built-ins.
- Pitch variants are **pre-rendered** at load — five resampled copies for short
  sounds — so variation costs nothing at play time and needs no pitch-shifting
  unit in the graph.
- Voices are handed out by *which one has been silent longest*, which is what
  lets sounds overlap during fast typing instead of cutting each other off.
- All engine work happens on one serial, user-interactive queue. The keyboard tap
  callback only performs a `queue.async`, so it can never stall input.

An `AVAudioEngineConfigurationChange` observer rebuilds the graph when the output
device changes — headphones plugged in, display disconnected, sample-rate switch.

### The Windows build

Same architecture, native to the platform. A passive `WH_KEYBOARD_LL` hook that
always forwards every keystroke, and an NAudio `MixingSampleProvider` fed by
buffers decoded once at load. The hook callback only pushes onto a queue —
anything slow in a low-level hook delays typing for the whole machine — and a
dedicated worker thread does the mixing.

Output prefers **WASAPI shared mode** for low latency and falls back to
**WaveOut** on devices that refuse it. The sound library is compiled into the
executable as an embedded resource, which is why the app is a single file with
nothing to install.

Both platforms play byte-identical audio: the WAV files are generated once by
`Tools/generate_sounds.py` and shared by both projects, rather than duplicated.

---

## Performance

Measured on an Apple silicon MacBook Pro:

| | |
|---|---|
| Cost per key press, on the tap thread | **0.5 – 1.7 µs** |
| Decoding the entire 34-sound library | **8.4 ms** (0.2 ms per sound) |
| Audio buffer latency added by the app | **~10.7 ms** (one 512-frame IO cycle at 48 kHz) |
| CPU while idle in the menu bar | **0.0 %** |
| Memory (`phys_footprint`) | **32 MB** |
| Simultaneous overlapping sounds | **16** |
| Disk image | **1.4 MB** |

Switching the master toggle off stops the event tap *and* the audio engine,
releasing the output device — confirmed by watching
`kAudioDevicePropertyDeviceIsRunningSomewhere` return to false. A disabled app
costs essentially nothing.

> [!TIP]
> **Bluetooth output adds its own delay.** AirPods and similar devices introduce
> 100–200 ms of latency inside the device itself, which no application can avoid.
> If sounds feel behind your typing, switch to built-in or wired output.

---

## Building from source

```bash
git clone https://github.com/aeronautyy/shortgun-keyboard.git
cd shortgun-keyboard
```

### macOS

```bash
open ShotGunKeyboard.xcodeproj      # then press ⌘R
./Scripts/build_app.sh --install --run   # or from the command line
```

### Windows

Needs the [.NET 8 SDK](https://dotnet.microsoft.com/download). The project
cross-compiles, so this works from macOS and Linux too:

```bash
./Scripts/build_windows.sh          # runs the tests, publishes, zips into dist/
```

or directly:

```bash
dotnet run  --project Windows/ShotGunKeyboard.Tests -c Release
dotnet publish Windows/ShotGunKeyboard.Windows -c Release -r win-x64 -o publish
```

The result is one self-contained `ShotGunKeyboard.exe` with the .NET runtime,
the sound library and the icon all inside it.

To create the Windows installer on Windows, install Inno Setup and run:

```powershell
winget install JRSoftware.InnoSetup
.\Scripts\build_windows_installer.ps1
```

This writes `dist/ShotGun-Keyboard-<version>-Setup.exe`.

### Code signing

The project builds out of the box with ad-hoc signing, no Apple account needed.
**But you should set up a certificate anyway:** macOS frequently refuses to
honour an Accessibility grant for an ad-hoc signed app, and that is the one
permission this app cannot work without.

```bash
python3 Tools/setup_signing.py
```

This picks a certificate out of your keychain and writes
`Config/Signing.local.xcconfig`, which is git-ignored — so no certificate details
ever enter the repository. A free Apple ID added in Xcode (*Settings ›
Accounts*) issues a suitable **Apple Development** certificate.

### Running the tests

```bash
./Scripts/run_tests.sh                              # macOS  — 18 checks
dotnet run --project Windows/ShotGunKeyboard.Tests  # Windows — 28 checks
```

The macOS suite covers audio decoding and level matching, pitch variant
generation, custom-sound importing, trigger cost under rapid typing, and the
keyboard event filtering rules.

The Windows suite targets plain `net8.0` rather than `net8.0-windows`, so the
platform-agnostic half — the catalogue, settings persistence, gain matching and
resampling — can be exercised from any machine, including a Mac. CI runs it on a
Windows runner as well, then launches the published app and checks it survives.

Neither suite plays audio, and neither posts a keyboard event to the system.

### Project layout

```
ShotGunKeyboard/
  App/       ShotGunKeyboardApp.swift   @main, MenuBarExtra scene
             AppDelegate.swift          launch, accessory activation policy
  Core/      AppController.swift        wires settings, keyboard tap and audio together
             KeyboardMonitor.swift      the CGEvent tap — read this for privacy
             Preferences.swift          UserDefaults-backed settings
             Permissions.swift          Accessibility + Input Monitoring status
             LaunchAtLogin.swift        SMAppService wrapper
  Audio/     SoundEngine.swift          voice pool, buffers, low-latency playback
             SoundCatalog.swift         packs, manifest, custom pack
             SoundImporter.swift        import, decode and level-match user audio
  UI/        MenuBarPanel.swift         the menu bar interface
             MainWindowView.swift       window shell and sidebar
             LibraryView.swift          pack and sound browser
             SettingsView.swift · PermissionsView.swift · PrivacyView.swift
             AboutView.swift · DesignSystem.swift · WindowManager.swift
  Resources/ Sounds/ (10 packs + packs.json) · Assets.xcassets
Windows/
  ShotGunKeyboard.Windows/
    Program.cs                       entry point, single instance, crash reporting
    Core/      KeyboardHook.cs       the low-level hook — read this for privacy
               AppController.cs      wires settings, hook and audio together
               AppSettings.cs        JSON settings in %APPDATA%
               LaunchAtLogin.cs      per-user Run key
    Audio/     SoundEngine.cs        NAudio mixer, worker thread, buffer cache
               SoundCatalog.cs       packs read from embedded resources
               CachedSound.cs        decoded buffers and pitch variants
               Dsp.cs                gain, resampling, level matching
               SoundImporter.cs      import, decode and level-match user audio
    UI/        TrayContext.cs · PanelForm.cs · MainWindow.cs · Theme.cs
  ShotGunKeyboard.Tests/             shared-logic suite, runs on any OS
Config/      Signing.xcconfig             ad-hoc defaults; local overrides are git-ignored
Tests/       FunctionalTests/main.swift   headless macOS test suite
Tools/       generate_sounds.py · dsp.py · make_icon.swift · make_ico.py
             generate_xcodeproj.py · setup_signing.py
Scripts/     build_app.sh · make_release.sh · run_tests.sh · build_windows.sh
```

`Tools/generate_xcodeproj.py` regenerates `project.pbxproj` from whatever is on
disk — run it after adding a source file rather than hand-editing the project.

### Design notes

- **No App Sandbox.** A sandboxed process cannot create a `CGEvent` tap. This is
  stated explicitly in the entitlements file rather than left to a default.
- **`LSUIElement`**, so there is no Dock icon and no window at launch. The app
  adopts a regular activation policy only while its window is open — so that
  window gets normal focus and menu behaviour — then reverts on close.
- The window is a hand-managed `NSWindow` rather than a SwiftUI `Window` scene,
  so it can never open by itself at launch.

---

## The sounds

Every built-in effect is **synthesised from scratch** by a script in this
repository. There are no sampled recordings and no third-party licensing.

```bash
python3 Tools/generate_sounds.py
```

Standard library only, no dependencies. It writes the WAV files and
`packs.json`, and computes a per-sound playback gain so that a soft tick and a
shotgun blast sit at comparable perceived levels — the raw spread is roughly
20 dB, and matching compresses it to about 8 dB while keeping the shotgun
punchier.

`Tools/dsp.py` holds the synthesis toolkit: oscillators, FM, biquad filters,
envelopes, saturation and early reflections. To add a pack, write the generator
functions and append an entry to the `PACKS` list in `generate_sounds.py`.

The application icon is drawn in code too:

```bash
swift Tools/make_icon.swift
```

### Custom sounds

Choose **Import Custom Sound…** from the menu, or **Import Sound…** in the
library. Imported files are copied to
`~/Library/Application Support/ShotGun Keyboard/CustomSounds/` and appear as a
**My Sounds** pack that behaves like any other, random mode included. Each import
is analysed and given a playback gain so it sits at the same level as the
built-ins, even if the source file is very quiet. Playback uses the first five
seconds; longer files are clipped, with a notice.

---

## Releasing

```bash
./Scripts/make_release.sh              # build and package into dist/
./Scripts/make_release.sh --notarize   # …and notarise with Apple
```

Produces a drag-to-Applications `.dmg`, a `.zip` of the same app, and
`SHA256SUMS`.

### Distributing to other people

Gatekeeper only trusts downloads signed with a **Developer ID Application**
certificate *and* notarised by Apple, which requires the paid Apple Developer
Program. Without it the app still runs, but everyone who downloads it sees a
"cannot be checked for malicious software" warning and must right-click › Open
the first time.

With the certificate installed, `make_release.sh` detects it automatically and
re-signs the app before packaging. To notarise, store credentials once:

```bash
xcrun notarytool store-credentials ShotGunKeyboard \
    --apple-id you@example.com --team-id XXXXXXXXXX \
    --password <app-specific-password>
```

then run with `--notarize`. The script submits, waits, staples the ticket to the
disk image and validates it, so the download opens with no warning at all.

Check where you stand at any time:

```bash
spctl -a -vvv -t exec "/Applications/ShotGun Keyboard.app"
```

`accepted` means it is ready to publish; `rejected` means it is not.

---

## Troubleshooting

**Sounds lag behind my typing.**
Check your output device — Bluetooth headphones add 100–200 ms of their own.

**Holding a key machine-guns.**
That is *Sound while a key repeats*, off by default. See Settings › Behaviour.

**Launch at login will not stick.**
macOS requires approval for login items. Settings › Startup › *Open System
Settings…* takes you straight to the list.

**No sound at all, and the app says On.**
Confirm the correct output device is selected, then check that the volume slider
in the menu is not at zero — it is independent of system volume.

---

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) for
setup, conventions and how to add a sound pack.

Two rules worth knowing before you start:

- **Sounds are synthesised, not sampled.** New packs go in
  `Tools/generate_sounds.py` so the assets stay reproducible and licence-free.
- **The app must never read which key was pressed.** Features that would require
  key codes cannot be accepted, however appealing — the privacy guarantee is
  worth more than the feature.

Every pull request runs the build and the full test suite on CI, and needs review
from the repository owner before it can be merged.

Found a security problem? Please follow [SECURITY.md](SECURITY.md) rather than
opening a public issue.

## License

Released under the [MIT License](LICENSE).

---

<div align="center">

**Made by [Adeel Ahsan](https://aeronautyy.com)**

[aeronautyy.com](https://aeronautyy.com)

</div>
