<p align="center"><img src="Resources/AppIcon.png" width="160" alt="Capitalize icon"></p>

# Capitalize

A tiny macOS menu bar app that changes the case of selected text, in any app, with the Caps Lock key.

| Select text, then…           | Result                                   |
| ---------------------------- | ---------------------------------------- |
| Press Caps Lock (on)         | `UPPERCASE`                              |
| Press Caps Lock (off)        | `lowercase`                              |
| Double-press                 | `Title Case`                             |
| Triple-press                 | `Sentence case`                          |
| More presses (optional)      | `camelCase`, `PascalCase`, `snake_case`, `kebab-case`, `CONSTANT_CASE` |

With nothing selected, Caps Lock behaves normally. The converted text stays selected, so you can keep pressing.

## Features

- **Instant**: a single press converts straight away; a quick second press upgrades it to Title Case.
- **Smart capitalisation**: keeps acronyms (`NASA`) and names (`iPhone`); Title Case leaves small words lowercase ("The Lord of the Rings").
- **Keeps formatting**: bold, italics, fonts and colours survive in rich-text apps (Notes, Pages, Mail, Word, TextEdit).
- **Caps Lock can turn itself back off**: optional mode where each press flips UPPERCASE ⇄ lowercase and you don't keep typing in capitals.
- **A small label** shows the new format above the text.
- **Per-app control**: exclude apps (games, terminals…) from the menu bar or Settings, and choose whether to use the clipboard in apps that don't share their selection.
- **Convert Selection menu** with every format.
- **Automatic updates** via [Sparkle](https://sparkle-project.org).
- Never touches password fields. Your clipboard is restored after every conversion, and temporary contents are marked so clipboard managers ignore them.

## Install

Download the latest `.dmg` from [Releases](https://github.com/sourabhsoni0104/Capitalize/releases), or build it yourself (macOS 13+, Xcode):

```sh
./build.sh install   # builds, copies to /Applications, launches
```

On first launch macOS asks for **Accessibility** access
(System Settings → Privacy & Security → Accessibility). Turn on Capitalize. It starts working as soon as access is granted.

> Release builds aren't notarized yet. If macOS says the app can't be opened, go to
> System Settings → Privacy & Security and click **Open Anyway**.

## How it works

1. A global event monitor watches Caps Lock. Presses within the double-press window (350 ms by default) form a burst; the first press of a burst saves the original text so later presses convert from it.
2. The selection is read through the Accessibility API, plus a ⌘C copy when formatting needs keeping. Apps that don't expose their selection fall back to ⌘C alone.
3. The result is pasted back with ⌘V, re-selected, and your clipboard is restored.

## Development

```sh
swift test                 # unit tests for every case format
./build.sh                 # builds build/Capitalize.app only
./scripts/make-dmg.sh      # packages build/Capitalize-<version>.dmg
./scripts/make-icon.sh     # regenerates Resources/AppIcon.icns
```

Logs: `log stream --predicate 'subsystem == "com.sourabhsoni.Capitalize"' --level debug`

### Releasing

Push a tag such as `v1.1.0`. The [release workflow](.github/workflows/release.yml) tests, builds, packages the DMG, generates the Sparkle `appcast.xml` and publishes a GitHub release. Optional repository secrets turn on signing and notarization:

| Secret | Purpose |
| --- | --- |
| `DEVELOPER_ID_P12`, `DEVELOPER_ID_P12_PASSWORD` | base64 "Developer ID Application" certificate (needs the Apple Developer Program) |
| `NOTARY_APPLE_ID`, `NOTARY_TEAM_ID`, `NOTARY_PASSWORD` | notarization (app-specific password) |
| `SPARKLE_PRIVATE_KEY` | signs updates; export with `.build/artifacts/sparkle/Sparkle/bin/generate_keys --account capitalize -x key.txt` |

A Homebrew cask template lives in [`packaging/homebrew`](packaging/homebrew/capitalize.rb).
