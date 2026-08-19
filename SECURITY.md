# Security Policy

## Reporting a vulnerability

Please **do not open a public issue.** Use GitHub's private reporting instead:

**[Report a vulnerability](https://github.com/adeelahsaanawan/shortgun-keyboard/security/advisories/new)**

You can expect an initial response within a few days. Please include the macOS
version, the app version, and the steps needed to reproduce the problem.

## What is in scope

This app observes keyboard events system-wide and runs outside the App Sandbox,
so it takes the following especially seriously:

- Anything that causes keyboard data to be stored, logged, buffered or
  transmitted. The app is designed so that this cannot happen — it never reads
  key codes or characters — so a report of this kind is treated as critical.
- Anything that lets the event tap alter, block or inject keyboard input. The
  tap is created `.listenOnly` precisely to make this impossible.
- Privilege escalation, or code execution through imported audio files.
- Tampering with the update or release artifacts.

## Verifying a release

Every release ships a `SHA256SUMS` file:

```bash
shasum -a 256 -c SHA256SUMS
```

Check the signature of what you installed:

```bash
codesign -dvv "/Applications/ShotGun Keyboard.app"
spctl -a -vvv -t exec "/Applications/ShotGun Keyboard.app"
```

## Auditing the privacy claim

The entire keyboard-facing surface is one file of roughly eighty lines:
[`ShotGunKeyboard/Core/KeyboardMonitor.swift`](ShotGunKeyboard/Core/KeyboardMonitor.swift).
It is deliberately small so that the claim can be checked rather than trusted.
