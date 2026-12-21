# Security policy

## Reporting a vulnerability

Please **do not open a public issue** for a security problem. Use
[**Report a vulnerability**](../../security/advisories/new) on the *Security* tab of this
repository, which reaches the maintainer privately. Include what an attacker could do, the steps to
reproduce it and the version of Relay (*About* in the menu).

You should get an answer within a week. Once a fix is released, the advisory is published with
credit to you, if you wish.

## Supported versions

Only the latest release gets fixes: the app updates itself, so please update before reporting.

## What Relay does with your data

- Permissions: none at install; Relay asks before adding HTTP hooks to `~/.claude/settings.json` (a backup is kept).
- Data: usage is read from Claude Code's local transcripts (`~/.claude/projects`); the hook server listens on 127.0.0.1 only and needs a secret token.
- Updates are downloaded from this repository's GitHub releases and installed only if the new app
  is signed with the same certificate as the running one.
