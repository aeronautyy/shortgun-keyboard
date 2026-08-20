# Windows UX and Distribution Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a usable Windows UI, a self-contained installer, and matching public download links.

**Architecture:** `MainWindow` will move Settings from absolute coordinates to a padded, auto-scrolling flow layout and make the Library allocate list columns and actions from available width. An Inno Setup definition packages the published EXE. The website hosts the installer under `public/downloads` and presents platform-aware copy.

**Tech Stack:** .NET 8 Windows Forms, Inno Setup 6, Next.js 16, Cloudflare Workers.

**Spec:** `docs/superpowers/specs/2026-08-20-windows-release-design.md`

## Global Constraints

- Preserve passive keyboard-hook behavior and all audio semantics.
- Keep the app self-contained; customers must not need .NET installed.
- Do not claim SmartScreen signing; the installer and executable remain unsigned.
- Leave the website worktree's existing untracked `.claude/` directory untouched.

---

### Task 1: Responsive Windows Forms layout

**Files:**
- Modify: `Windows/ShotGunKeyboard.Windows/UI/MainWindow.cs`
- Test: manual inspection at 100% and 150% scaling

- [ ] Replace the Settings tab's direct absolute child placement with a `Panel` docked to fill and padded by 24 pixels.
- [ ] Place each title/description pair in a vertically flowing, autosizing group and retain the existing setting callbacks.
- [ ] Make the Library action row wrap when width is constrained and recalculate sound-list columns from the available client width.
- [ ] Publish and inspect the Library and Settings tabs at 100% and 150% scaling.

### Task 2: Installer packaging

**Files:**
- Create: `Windows/ShotGunKeyboard.Windows/Installer/ShotGunKeyboard.iss`
- Modify: `Scripts/build_windows.sh`

- [ ] Add an Inno Setup definition that installs `ShotGunKeyboard.exe`, creates a Start-menu shortcut, and creates an uninstaller.
- [ ] Make the Windows build script publish before compiling the installer and write a versioned installer plus SHA-256 checksum to `dist/`.
- [ ] Build the installer, install it, and launch its installed executable.

### Task 3: Public download page and release

**Files:**
- Modify: `app/tools/shotgun-keyboard/page.tsx`
- Modify: `app/tools/shotgun-keyboard/layout.tsx`
- Create: `public/downloads/ShotGun-Keyboard-1.0.0-Setup.exe`

- [ ] Add a Windows download button and platform-aware setup section, while retaining the macOS DMG CTA.
- [ ] Update metadata and structured data to name both macOS and Windows and correct the repository owner.
- [ ] Build the website, deploy it, and attach the exact installer and checksum to the GitHub release.
