Follow the repository instructions in AGENTS.md and CLAUDE.md at the root of
this repository. In short: the code is the specification; non-fleet quotes,
invoices and data files stay byte-identical (only the version in the header
may change); data written by a new version must survive the original binary
saving it; C89 and English only; run
`make clean && make WERROR=1 test && make test-rollback` before proposing a
commit. Files under tests/golden/*/expected/ are re-recorded, never edited by
hand, except the wrong lines of a new KNOWN_FAILURE scenario
(see .claude/skills/golden-scenario/SKILL.md).
