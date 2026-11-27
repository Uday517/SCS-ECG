# CLAUDE.md

This repository is a MATLAB implementation of a Medical Digital Twin of the heart's
electrical activity (HIS Safety Critical Systems lab project, deadline 22 Jan 2027).

**Read `AGENTS.md` first** — it contains the non-negotiables, commands, conventions and
the definition of done. The short version:

- Interfaces are frozen; the design specification (`doc/HIS_SCS_Design_Specification.pdf`)
  is the source of truth.
- No numeric literals outside `src/config/config.m`.
- The alarm path (`src/alarm/`) is deterministic and must never call `src/ml/`.
- Run `run_all_tests` before proposing a change; there is no CI for MATLAB.
- Never invent thresholds, SIL values, failure rates, dates or references.
- Do not add toolboxes, dependencies, or restructure the repo.
- **LaTeX: you edit and you build.** Change the `.tex`, run `./doc/check.sh`, fix every
  error, then commit `.tex` and `.pdf` together. Never hand an unbuilt `.tex` back.

Project skills live in `.claude/skills/`:
`matlab-module`, `docs-latex`, `safety-traceability`.
