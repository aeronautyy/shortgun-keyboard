# Contributing to ShotGun Keyboard

Thanks for your interest. Bug reports, sound packs and pull requests are all
welcome.

## Getting set up

```bash
git clone https://github.com/adeelahsaanawan/shortgun-keyboard.git
cd shortgun-keyboard
python3 Tools/setup_signing.py     # optional but strongly recommended
open ShotGunKeyboard.xcodeproj
```

`setup_signing.py` points the build at a code-signing certificate from your
keychain and writes `Config/Signing.local.xcconfig`, which is git-ignored. Without
it the project builds ad-hoc, which works — but macOS often refuses to honour an
Accessibility grant for an ad-hoc app, and that is the one permission this app
cannot run without. A free Apple ID added in Xcode › Settings › Accounts is
enough.

## Before you open a pull request

```bash
./Scripts/run_tests.sh
```

All checks must pass. If you added or removed a source file, regenerate the
project:

```bash
python3 Tools/generate_xcodeproj.py
```

CI enforces this — a stale `project.pbxproj` fails the build, because a source
file that is not in the project is silently never compiled.

## How the project is structured

`Tools/generate_xcodeproj.py` builds `project.pbxproj` from whatever is on disk.
Edit the tree and re-run it rather than hand-editing the project file; this keeps
diffs readable and avoids merge conflicts in a format nobody enjoys resolving.

Signing settings live in `Config/Signing.xcconfig`, never in the project file, so
no contributor's certificate is ever committed.

## The privacy rule

This is the one non-negotiable constraint.

The app reads exactly two things from each keyboard event: the event **type** and
the **auto-repeat flag**. It never reads the key code or the characters, and it
never stores, buffers, counts or transmits anything.

Pull requests that would require reading key codes will not be merged, however
appealing the feature. "A different sound for the space bar" is the usual
request, and the answer is no — the guarantee is worth more than the feature.

Any change to `Core/KeyboardMonitor.swift` gets read closely.

## Adding a sound pack

Sounds are **synthesised, not sampled**. There is no third-party audio in this
repository and it should stay that way, so no licence ever has to be tracked.

1. Write generator functions in `Tools/generate_sounds.py` using the toolkit in
   `Tools/dsp.py` — oscillators, FM, biquad filters, envelopes, saturation and
   early reflections.
2. Append an entry to the `PACKS` list at the bottom of the file with an `id`,
   `name`, SF Symbol `symbol` and a one-line `blurb`.
3. Run `python3 Tools/generate_sounds.py`. It writes the WAV files and
   `packs.json`, and works out a playback gain so your pack sits at the same
   perceived level as the rest.
4. Commit the generated `.wav` files along with your generator changes.

Aim for short transients. Anything past roughly 300 ms starts to feel laggy when
typing quickly.

## Style

Match the surrounding code. A few conventions worth naming:

- Comments explain **why**, not what. If a line needs a comment to say what it
  does, the line is usually the thing to fix.
- Anything touching the keyboard tap or the audio hot path should say what it
  costs and why it is arranged that way.
- Keep the audio thread allocation-free and lock-free.

## Reporting a bug

Use the issue templates. For "no sound at all", check the app's **Permissions**
page first — it resolves nearly every report.

## Security

Please do not open a public issue for a security problem. See
[SECURITY.md](SECURITY.md).
