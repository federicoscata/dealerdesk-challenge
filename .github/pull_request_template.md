## What and why

<!-- The change in a few lines, and the ticket it implements. -->

## Checklist

- [ ] `make clean && make WERROR=1 test && make test-rollback` pass locally
- [ ] CI is green
- [ ] Every changed file under `tests/golden/*/expected/` is listed below with its reason
- [ ] Non-fleet quotes, invoices and data files are unchanged (or the difference is listed and intended)
- [ ] Data written by this version still loads and saves correctly in the original binary, a2ba708 (`make test-rollback`)
- [ ] New decisions are recorded in `docs/DECISIONS.md`
- [ ] Staff-visible changes and anything staff must do differently are in `CHANGELOG.md`

## Golden snapshot changes

<!-- scenario -> reason, or "none" -->
