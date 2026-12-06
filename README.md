# Relay

**Pace your AI limits, run your agents together.**
A menu bar app for Claude Code: how much of your 5-hour window is left, every session live,
permission requests answered from a card, break reminders — and a workspace that runs several
coding agents side by side. For macOS 14+. Native (Swift, SwiftUI, SwiftTerm), **free and open source** (MIT).

**[Download Relay](https://github.com/Lightmaster00/relay/releases/latest/download/Relay.dmg)** · [All releases](https://github.com/Lightmaster00/relay/releases)

![Icon](Branding/icon-256.png)

## Features

- **Usage in the menu bar**: a ring and the % left of the current 5-hour window, how long until it resets,
  whether you're ahead of or under pace, and when you'd hit the limit at this rate. Today and last 7 days.
  Relay reads Claude Code's local transcripts (`~/.claude/projects`); nothing leaves your Mac.
- **Sessions, live**: each Claude Code session, named after what it's doing — working, needs you, finished.
- **Answer from a card**: when Claude asks for permission, a card shows the command: *Allow*, *Always*,
  *Deny*, or hand it back to the terminal. Notifications when an agent needs you or is done.
- **Workspace** (⌃⌥⌘W): Claude Code, Codex or a shell in any project, side by side; each pane shows its
  agent's state; ⌘1…⌘9 jumps between panes. The agents keep running when the window is closed.
- **Breaks**: after 50 minutes of activity (configurable), a gentle card suggests a break; stepping away
  a few minutes counts as one.

## Connecting Claude Code

Relay asks before adding **HTTP hooks** to `~/.claude/settings.json` (a backup is kept as
`settings.json.relay-backup`). Claude Code then posts its events to `http://127.0.0.1:47823/relay/hook`
with a secret token. If Relay isn't running, the requests fail silently and Claude Code works exactly as before.
Disconnect any time in *Settings › Claude Code*.

About limits: Anthropic doesn't publish token limits, so by default Relay estimates yours from your
busiest past window. You can set your own number in *Settings › Usage*.

## Shortcuts

| Shortcut | Action |
|----------|--------|
| ⌃⌥⌘A | Open the Relay panel |
| ⌃⌥⌘W | Open the workspace |
| ⌘1 … ⌘9 | Go to a pane (in the workspace) |
| ⏎ | Allow (on a permission card) |

## Development

```bash
./build.sh install   # build, install /Applications/Relay.app and relaunch
./build.sh test      # automated tests
./build.sh dmg       # build/Relay.dmg
./build.sh setup-signing   # once: lets GitHub sign and publish releases by itself
```

Releases: change `CFBundleShortVersionString` in `Resources/Info.plist` and push.

## License

MIT
