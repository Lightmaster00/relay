# How Relay is built

Relay is one Swift package (`Package.swift`): an executable target in `Sources/Relay`
and its tests in `Tests/RelayTests`. `build.sh` turns the executable into a signed
`Relay.app` with `Resources/Info.plist`.

## Source files

| File | Lines | Role |
|------|------:|------|
| `App.swift` | 16 | Entry point. |
| `AppDelegate.swift` | 182 | Menu bar item, panels and wiring between the parts. |
| `Breaks.swift` | 128 | Break reminders after continuous activity. |
| `Cards.swift` | 103 | Permission cards: Allow, Always, Deny, back to the terminal. |
| `HookInstaller.swift` | 98 | Adds or removes Relay's hooks in `~/.claude/settings.json`, keeping everything else. |
| `HookServer.swift` | 139 | Minimal HTTP server on 127.0.0.1 for Claude Code's hooks (token checked on every request, 4 MB cap). |
| `HotKeys.swift` | 67 | Global shortcuts through the Carbon hot-key API (needs no Accessibility permission). |
| `Localization+Updates.swift` | 22 | Strings of the update prompts. |
| `Localization.swift` | 193 | Interface strings in English, French, Spanish, German and Japanese, picked from the system language. |
| `MenuPanel.swift` | 203 | Ring gauge in the menu bar and the main panel. |
| `Prefs.swift` | 103 | Settings and workspace panes. |
| `Sessions.swift` | 233 | State of each Claude Code session from its hook events. |
| `Settings.swift` | 187 | Settings window. |
| `Updater.swift` | 313 | In-app updates: reads the latest GitHub release, downloads the `.zip`, checks that the new app satisfies the running app's code-signing requirement, then swaps it in and relaunches. |
| `Usage.swift` | 200 | Reads Claude Code's transcripts and computes the 5-hour window, pace and history. |
| `Util.swift` | 122 | Non-activating panels. |
| `Workspace.swift` | 329 | Workspace window: Claude Code, Codex or a shell per pane (SwiftTerm). |

## Tests

`swift test` runs `RelayTests.swift`. They cover the logic that runs without the
interface; screens are checked by hand.

## Continuous integration

- `.github/workflows/ci.yml`: on every push and pull request, builds the app and runs the tests on a Mac.
- `.github/workflows/release.yml`: on a push to `main` whose `CFBundleShortVersionString` has no
  release yet, tests, builds, signs and publishes `Relay.dmg` (downloads) and `Relay.zip`
  (in-app updates). Without the signing secrets it stops with a notice.

## Updates

`Updater.swift` reads the latest release of this repository, downloads the `.zip`, checks with
`codesign` that the new app satisfies the running app's designated requirement (same certificate),
then replaces the app and relaunches it.
