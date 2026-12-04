# Instructions for AI coding agents

All rules for working on DealerDesk are in [CLAUDE.md](CLAUDE.md); they
apply to every tool (Claude Code, GitHub Copilot, Cursor, others). The short
version:

- The code is the specification, not the README or the Help screen.
- Non-fleet quotes, invoices and data files must not change by a single
  byte; the only accepted exception is the version number in the screen
  header. Data written by a new version must survive the original binary
  saving it.
- Do not fix visible behaviour the ticket does not ask for; document it.
- C89 only. English only. No `Co-Authored-By` trailers.
- Before every commit: `make clean && make WERROR=1 test && make test-rollback`.
  Commit only after the human approved the diff.
- Verify, don't infer: every claim in a commit message, `docs/DECISIONS.md`
  or `NOTES.md` cites the command or test that proves it.

How-tos: adding a test is described in
[.claude/skills/golden-scenario/SKILL.md](.claude/skills/golden-scenario/SKILL.md);
the commit gate in [.claude/commands/ship-change.md](.claude/commands/ship-change.md).
Decisions and their reasons are in [docs/DECISIONS.md](docs/DECISIONS.md).
