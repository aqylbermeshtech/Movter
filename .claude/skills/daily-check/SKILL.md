---
name: daily-check
description: Checks the health of the Movter codebase — rule scan, build, tests, and a manual audit of recent changes. Use when the user asks for a daily check, codebase audit, rule compliance scan, or clean-code check, or before a PR.
---

# Daily check

Find what broke and what is drifting. Report it; do not fix, commit, or push unless the user asks.

## 1. Rule scan

```bash
python3 .claude/skills/daily-check/scripts/check-codebase.py
```

Errors fail the run, and there should be none. Warnings mark known debt, so compare them with the last report instead of listing them all. The scan covers layer imports, `try!`, forced casts, `print`, insecure URLs, secrets in git, service calls and navigation in the wrong layer, raw fonts and colors, file and line length, `TODO`, and commented-out code.

## 2. Build and tests

```bash
.claude/skills/daily-check/scripts/run-tests.sh
```

This takes a few minutes, so run it in the background. It uses the iPhone 17 simulator; set `MOVTER_TEST_DEVICE` for another one. If a test fails, run it alone once to see whether it is flaky, and report both results.

## 3. Manual audit

Read the files changed in the last week (`git log --since="1 week ago" --name-only`) and in the working tree. Check them against `agents/rules/clean-code-rules.md`, and `agents/context/design-system.md` for UI. Look for what the scan cannot see:

- async results used after the cell, card, or query changed
- load then save where `mutateArray` is needed
- a bug fix with no regression test
- a view that copies one in `Movter/Shared`
- a claim in `README.md` or `CLAUDE.md` that is no longer true

## 4. Report

1. **Status:** Healthy, Needs attention, or Broken, with the test and error counts.
2. **Must fix:** errors, failed tests, and real bugs, with `file:line`.
3. **Drift:** new warnings since the last report, and the one refactor that would help most.
4. **Next:** ask which of these to fix.

Save it to `agents/audit/daily-check-<date>.md` only if the user wants a record.
