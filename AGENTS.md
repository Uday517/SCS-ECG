# AGENTS.md — how to work in this repository

Instructions for human contributors **and** for AI coding assistants (Claude Code,
Cursor, Copilot, ChatGPT projects, etc.). If you are an assistant: read this file,
then `doc/HIS_SCS_Design_Specification.pdf` before changing code.

## What this repository is

A Matlab implementation of a **Medical Digital Twin of the heart's electrical activity**
for the HIS *Safety Critical Systems* lab project (WS 2026/2027). It acquires ECG
signals, analyses them, and presents them as a bedside monitor. The classifier is
**advisory only** and must never influence an alarm.

Deadline: **22 January 2027, 12:00**. Milestones M1–M6 are in the plan.

## Non-negotiables

1. **Interfaces are frozen.** If a change requires a different payload, update the
   design specification first, then the interface table in `README.md`.
2. **No numeric literal in code.** Every threshold, timeout and rate lives in
   `src/config/config.m` and is validated by `validate_config` (NFR-05, SR-03).
3. **The alarm path is deterministic.** `src/alarm/*` may not call `src/ml/*`,
   directly or indirectly (SR-11, SR-13).
4. **No new toolboxes** without agreement: base MATLAB + Signal Processing +
   (optionally) Statistics and Machine Learning, Deep Learning.
5. **No binary artefacts in git**: no `.mat`, `.mlx`, `.mlapp`, `.asv`, no PTB-XL data.
6. **Tests must pass** before a commit is pushed: `run_all_tests`.
7. **Documents live in `doc/`** (LaTeX + PDF). Do not delete or renumber them.

## Layout

| Path | Contents |
|---|---|
| `doc/` | plan, literature review, design specification, safety analysis, briefing (`.tex` + `.pdf`); `screenshots/` for the README |
| `src/signal/` | synthetic generator, PTB-XL import |
| `src/processing/` | filters, QRS detection, heart rate, signal quality |
| `src/alarm/` | rhythm rules, alarm state machine, supervisor |
| `src/ui/` | role-based interface (programmatic `uifigure`, not `.mlapp`) |
| `src/ml/` | advisory classifier and forecaster |
| `src/config/` | the single source of truth for numbers |
| `test/` | checks called by `run_all_tests` |

## Commands

```matlab
setup            % paths + toolbox check
run_all_tests    % 187 checks; the merge gate
demo_fetch       % one-time: download the demo records, build the local cache
ecg_monitor      % the bedside monitor used for the demonstration
demo_sequence    % engine rehearsal: every rhythm, asystole and VF included
alarm_sound_check % play the three alarm patterns once
validate_detector % MIT-BIH score of the QRS detector (needs mitbih_fetch once)
run_demo         % end-to-end smoke run
run_demo(true)   % with a plot
```

```bash
doc/build.sh     # rebuild every PDF (needs TeX Live / MacTeX)
```

## MATLAB conventions

- One public function per file; the file name equals the function name.
- `lowerCamelCase` for functions and variables, `UpperCamelCase` only for classes.
- Prefer pure functions. State is passed in and out as a struct, not as a global.
- No `eval`, no `assignin`, no `global`, no `cd` inside functions.
- Errors carry an identifier: `error('alarm:noConfig', ...)`.
- Every non-obvious block cites a requirement: `% SR-02: highest priority`.
- Guard empty inputs explicitly (`isempty`) — the detector may return zero beats.
- Comments in English, sentences, no commented-out code.

## Tests

- Add `test/test_<feature>.m` returning the number of checks passed.
- Register it in `run_all_tests.m`.
- Tests must be deterministic: seed any randomness (`rng(0)`).
- A safety-relevant change needs a test that fails before and passes after.

## Documents

- LaTeX sources and PDFs live side by side in `doc/`.
- After editing a `.tex`, rebuild with `doc/build.sh`; CI also rebuilds on push and
  commits the PDFs back, and every tag `v*` publishes a release with the PDFs attached.
- Keep the Harvard style of the bibliography; do not add `[TBC]` markers.
- If a requirement changes, update **both** the specification and the safety analysis.

## Documents are edited by assistants

The team does not edit LaTeX by hand. If a `.tex` must change, the assistant changes it,
builds it, verifies it and commits it — it never returns the file with instructions for a
human to build.

```
./doc/check.sh      # builds all six documents; fails on errors, undefined refs, wide boxes
```

Rules: run `git pull --ff-only` first (CI commits PDFs), fix every error before committing,
commit `.tex` and `.pdf` together, and report the exact final line of `check.sh`
(`All documents build clean.`) or the first error.

## Git

- Branches: `feat/<thing>`, `fix/<thing>`, `docs/<thing>`.
- Commits: `feat(alarm): raise asystole alarm within 2 s (FR-08)`.
- One reviewer who did not write the code, per pull request (safety requirement).
- `main` is always runnable; tags `v0.1`, `v1.0`, … at the milestones.

## Definition of done

- [ ] `run_all_tests` passes
- [ ] no hard-coded numbers outside `config.m`
- [ ] interfaces unchanged, or the spec and README updated
- [ ] requirement IDs cited in the code comments and in the commit message
- [ ] if behaviour changed: a test was added or updated
- [ ] if the document changed: `doc/build.sh` run and PDFs committed

## For AI assistants specifically

- Read the design specification before proposing code; cite the section you relied on.
- **Never invent thresholds, SIL values, failure rates or dates.** They are in
  `config.m` or in the documents; if something is missing, ask.
- Do not restructure the repository, rename modules or "clean up" the documents.
- Do not add dependencies, toolboxes, packages or CI services.
- Keep diffs small; one concern per change.
- When you cannot verify something (e.g. no MATLAB available), say so explicitly
  instead of claiming it works.
