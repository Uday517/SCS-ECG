---
name: matlab-module
description: Add or change a MATLAB module in SCS-ECG (signal, processing, alarm, ui, ml) while keeping the frozen interfaces, the config-only rule and the test gate.
---

# matlab-module

Use when the task is "implement / fix / extend" one of the modules in `src/`.

## Steps

1. Read the relevant section of `doc/HIS_SCS_Design_Specification.pdf`
   (7 maths, 8 architecture, 9 behaviour, 10 real-time) and the interface table
   in `README.md`.
2. Identify the requirement IDs the change serves (FR-xx, SR-xx). If none exists,
   stop and ask — the behaviour is not specified yet.
3. Check `src/config/config.m`: if a new number is needed, add it there **and**
   to `validate_config` with its bounds, never inline in the module.
4. Implement in the module's folder. Keep one public function per file.
5. Add or update `test/test_<feature>.m` and register it in `run_all_tests.m`.
6. Run `setup; run_all_tests` (and `run_demo` if the pipeline changed). Report the
   output; if MATLAB is unavailable, say so and do not claim success.
7. Commit as `feat(<module>): <what> (FR-xx)` and open a PR for review by a non-author.

## Do not

- change a struct field name or payload (frozen interface)
- call `src/ml/` from `src/alarm/`
- add a toolbox or a file dependency outside the repo
- hard-code a threshold, even "temporarily"
