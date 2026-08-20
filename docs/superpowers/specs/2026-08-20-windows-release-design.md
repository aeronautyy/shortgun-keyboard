# Windows UX and Distribution Design

## Goal

Make the Windows settings and library layouts resilient at normal and 150% display scaling, package the self-contained Windows application as an installer, and expose the release from the project website and GitHub.

## Desktop UI

The Settings tab will use an auto-scrolling content panel with padding and a table-style vertical layout rather than absolute placement directly on a `TabPage`. Each setting will retain its title and description as a grouped unit, so text cannot overlap or clip at common DPI values.

The Library tab will use responsive list columns and a wrapping action bar. Its sound list and buttons will remain usable at the documented minimum window size and at 150% scaling.

## Windows Installer

An Inno Setup script will install the self-contained x64 executable into the per-machine Program Files location, create Start-menu and uninstall entries, and preserve the app's per-user settings. The installer will carry an explicit unsigned-SmartScreen notice in its release notes rather than attempting to bypass Windows protections.

## Website and Release

The Tools page will offer distinct macOS and Windows downloads, Windows install guidance, platform-specific specifications, and links to the canonical `aeronautyy/shortgun-keyboard` repository. The installer will be copied into the site's static download directory and attached to a GitHub release with a SHA-256 checksum.

## Validation

The Windows app must pass the existing 28 checks, build with `-warnaserror`, and be visually inspected at 100% and 150% scaling. The installer must install and launch the app. The site must build successfully before deployment.
