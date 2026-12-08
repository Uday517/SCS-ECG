# FINDINGS — review notes after making the demo, 7 Dec 2026

Branch: `feat/demo-ready-monitor`, based on `main` @ `7471a10`.
Author of this note: the assistant working for Uday.

**Nothing here has been changed in somebody else's file without saying so.**
The rule for this branch was: build the missing safety functions and the demo
around the existing modules, do not rewrite a teammate's work, and write down
what looks wrong so the team can decide together.

---

## 1. What this branch adds (the short version)

| Area | File(s) | Status |
|---|---|---|
| Alarm state machine (ack, silence + re-raise, 3 s clear delay, priorities, technical alarms) | `src/alarm/alarm_*.m` | implemented, tested |
| Safety supervisor (watchdog, stale data, safe state hook) and start-up self-test | `src/alarm/supervisor_step.m`, `src/alarm/self_test.m` | implemented, tested |
| Event log + CSV export with patient context (FR-14, FR-17, SR-09) | `src/alarm/event_log_*.m` | implemented, tested |
| VF rule (issue #3), calibrated on real records | `src/alarm/vf_chaos.m` + `rhythm_rules` | implemented, tested |
| Irregular / PVC labels (FR-06) | `rhythm_rules` + `qrs_ms` in `detect_qrs` | implemented, tested |
| Real audible alarm, three patterns by priority | `src/ui/alarm_tone.m`, `alarm_audio_step.m` | implemented, tested |
| Monitor on real patients: list, roles, ack/silence, freeze/scroll, log, export | `src/ui/ecg_monitor.m` | implemented, tested headless + screenshots |
| Curated PTB-XL demonstration set, local cache, offline start-up | `src/signal/demo_*.m` | implemented, tested |
| PTB-XL import, WFDB reader, review browser (Sourabh's branch) | `src/signal/read_wfdb.m`, `load_ptbxl`, `patient_browser` | merged, tested |
| Detector evidence on annotated data (MIT-BIH, AAMI DS1/DS2) | `src/signal/mitbih_*.m`, `validate_detector.m` | Se 0.983 / PPV 0.990, tested |
| Analysis lead chosen per record | `src/signal/pick_lead.m` | implemented, tested |
| The wall, enforced | `test/test_wall.m` | no path from `src/alarm` or `src/processing` to `src/ml` |
| Traceability matrix, mechanically checked | `test/test_traceability.m`, specification section 12 | every requirement cited or explicitly listed |
| STAMP/STPA control analysis | safety analysis section 7 | added |
| Tests | 14 new files, `run_all_tests` 29 -> 215 checks | green |

Run it:

```matlab
setup
demo_fetch           % one time, needs network
run_all_tests        % OK: 174 checks passed.
ecg_monitor          % the bedside monitor, real patients
patient_browser      % review the whole dataset
alarm_sound_check    % plays the three alarm patterns once
```

## 2. Problems found — please discuss before M3

Each item names the file, what is wrong, and a suggested fix. Severity is my
judgement, not a team decision.

### 2.1 Blocking for a clean demo / merge

**(a) `src/ui/ecg_monitor.zip` is a binary in git.** 9.7 kB archive added with
the ECG_UI merge. `AGENTS.md` rule 5 forbids binary artefacts, and nobody can
review a zip in a diff. *Suggested:* delete it in a separate commit (git keep
history) and keep the source `.m` files. I did not delete it — it is someone
else's file.

**(b) `src/ui/run_tests.m` cannot run.** It calls functions and signatures
that do not exist in this repository:

| call | what exists |
|---|---|
| `ecg_generate(...)` | `generate_ecg(...)` |
| `classify_rhythm(...)` | `detect_qrs` + `rhythm_rules` |
| `alarm_init()` | now exists (this branch), but it was not there before |
| `alarm_step(S, t, ...)` | `alarm_update(st, rhythm, cfg, tNow)` |
| `alarm_silence(S, 10, L)` | `alarm_silence(st, cfg, tNow, role)` |
| `default_limits()` | does not exist |
| `apply_limit_change(...)` | does not exist |
| `detect_qrs(ecg_generate('nsr',10,2), 250)` | second argument must be a config struct, not 250 |
| `ecg_generate('nsr_then_asystole', ...)` | no such scenario |

So `run_tests` errors on its first line. It also duplicates what
`run_all_tests` already does, with different names. *Suggested:* delete it, or
port the two unique checks (alarm timing over a whole 40 s run, limit-change
rejection) into `test/` where the merge gate runs them. I ported the equivalent
checks into `test_alarm_state.m` and they pass.

**(c) Two alarm implementations and two config systems.**
`src/ui/alarm_step.m` implements the alarm decision with a different state
struct and different field names (`L.stale_s`, `L.silence_s`, `L.hr_high`), and
`role_monitor.m` has its *own* `cfg` struct (lines 37-49) with thresholds that
must stay in step with `config.m` (NFR-05 violation). Two implementations of a
safety function is exactly what SR-11 asks us not to do: a reviewer cannot
prove both. *Suggested:* `alarm_step.m` becomes a thin wrapper over
`alarm_update` or is deleted; `role_monitor` reads `config()`.

**(d) `build_ui.m` scenario names do not exist.** The drop-down offers
`'normal','tachy','brady','asystole','vf'`, but `generate_ecg` understands
`"normal","bradycardia","tachycardia","asystole","lead_off"` (now also
`irregular","pvc","vf","noisy"`). `"tachy"` and `"brady"` fall into the
`else` branch and generate a **normal rhythm at the spinner rate**, so the two
named buttons do not do what they say. *Suggested:* use the canonical names,
or have `generate_ecg` reject an unknown rhythm instead of silently defaulting
— the second is the safer long-term fix.

**(e) `role_policy.m`: nurse may run scenarios.** `showScenario = true` for
the nurse, while UC-08 gives scenario selection to the tester/lecturer only.
Not dangerous in a simulator, but the permission table is a safety artefact
(SR-04) and should match the specification. *Suggested:* decide whether the
scenario strip is a tester function or a staff function and update UC-08 or
the policy, not both.

### 2.2 Safety-relevant behaviour I had to decide

**(f) Acknowledge silences the sound for ever while the condition persists.**
That is what Design Specification §9.2 says (ACTIVE → ACKNOWLEDGED: "audio
off"), and I implemented the specification, not my opinion. IEC 60601-1-8-style
monitors re-arm the sound after an acknowledgement interval, because a nurse
who acknowledges and walks away has silenced a life-threatening alarm. The
silence path (`SILENCED → ACTIVE`) does re-arm, so the difference between the
two buttons is currently "sound never returns" vs "sound returns in 120 s".
*Suggested:* add `ack_rearm_time` (default 120 s, bounds 30-300) to §7.4 and to
`config.m`, make ACK behave like SILENCED but keep the alarm in the
acknowledged state, and re-check the PFD argument. **This is a spec decision,
so I did not make it silently.**

**(g) `signal_quality` threshold classified a clean bradycardia as POOR.**
With `quality_mains_ratio = 0.1`, a 45 bpm trace (fewer QRS → less 5-40 Hz
power) reads as 0.126 and becomes POOR, which (correctly) suppresses the rate
alarm, so bradycardia would never alarm in the demo. I changed the *config
value* to 0.5 (measured: normal 0.077, bradycardia 0.126, mains-contaminated
trace 7.8). The detector itself is untouched. *Suggested:* owner of issue #2
calibrates this properly on PTB-XL and documents the numbers.

**(h) `preprocess_ecg` is not what the specification says.** §7.3 specifies a
0.5-40 Hz Butterworth band-pass and a 50 Hz notch; the code uses a causal
moving-average baseline remover and a 3-point smoother, with a comment saying
so (issue #1). I did **not** change it: the detector's absolute floor
(`qrs_floor`) is calibrated against this chain, and swapping the filter without
re-tuning and re-testing the detector is how a safety function silently
degrades. *Suggested:* owner of #1 replaces the chain, then re-runs
`test_detector`, `test_fiducial`, `test_noise` and re-calibrates `qrs_floor`.

**(i) Two different silence semantics in the repository.** `role_monitor.m`
computes `silencedUntil` itself; `alarm_silence` does it in the alarm manager.
Only the alarm manager version is on the safety path. *Suggested:* delete the
duplicate.

**(j) `safety_calcs.m` reproduces the numbers of the safety-analysis
document.** `run_tests` then asserts `abs(R.pfd_monthly-1.82e-4) < 1e-6`, i.e.
it checks that the code still prints what the document printed. That proves
nothing about the device and creates a second source of truth for SIL/PFD
figures. I did not touch it, but it should not live in `src/` with the product
code. *Suggested:* move to `doc/` as a worked example, or delete.

### 2.3 Gaps that remain (honest list)

| Requirement | State | Note |
|---|---|---|
| FR-16 intervals PR/QRS/QT | not implemented | priority "could"; needs a real delineation algorithm, not a guess |
| FR-19 advisory classification | stub | `classify_ecg` returns `"unknown"`; the screen says "classifier not trained" instead of inventing a label (issue #6) |
| FR-20 forecast | not implemented | issue #7, and §7.6 defines it as RR/rhythm, not waveform |
| FR-02 PTB-XL import | on branch `feat/ptbxl-import`, unmerged | see below |
| FR-04 nurse may change limits inside the physician range | nurse cannot change limits at all | safer than the spec, but a deviation to record |
| NFR-02 30 min endurance | not run | `session_step` measured: mean 1.2 ms, p95 2.6 ms, max 22 ms per 40 ms tick |
| Issue #1, #2, #4 | untouched | signal processing owner |
| Issue #5 partial | my `ecg_monitor` implements the role views, history, event list | but `build_ui`/`role_monitor` still exist beside it |
| Issue #6, #7 | untouched | ML owner |
| Issue #9 traceability | this branch cites requirements in code and tests | a formal matrix is still missing |

### 2.4 The PTB-XL branch — merged, with two findings from the integration

`origin/feat/ptbxl-import` (Sourabh, 29 files, +1236 lines) adds a WFDB reader,
`fetch_ptbxl`, `load_ptbxl`, `patient_review`, a patient browser and screenshots.
It is now **merged** into this branch (commit `db39114`), after being tested.

**Cost of the merge:** four textual conflicts, all additive (AGENTS, README,
run_all_tests, validate_config — keep both sides) and one real adaptation:
`session_record` was written against the old session struct and must reset
`loopStart`, `tickCount`, `beats`, `rhythm`, `lastBeatT`, the alarm, the audio
and the freeze cursor, otherwise the playback clock and the asystole timer carry
over from the previous scenario. `run_all_tests` is green.

**Finding (a) — the VF rule was wrong on real data, and the merge exposed it.**
Press Play on PTB-XL record 1 (a *normal* ECG) and the monitor raised
`HIGH PRIORITY ALARM: VF`. Cause: the rule I calibrated on the synthetic VF
trace used "2-12 Hz share >= 0.70 and entropy >= 0.70"; a real record sits at
0.70 and entropy 0.77, i.e. exactly on the threshold. Measured on twelve real
PTB-XL records: band share <= 0.702, entropy up to 0.89 (the synthetic VF has
0.86, so entropy does not separate at all). Fixed by using the band share alone
at **0.85** (real <= 0.70, synthetic VF 0.99) with the amplitude and duration
guards; entropy stays in the report but is no longer a criterion  -  it would
only create false negatives. Regression tests: a slow-wave sinus rhythm reaches
0.77 and must not alarm, and a check on twelve downloaded records is in
FINDINGS §3. This is the kind of defect the synthetic-only test set cannot see;
any future threshold must be checked against real records.

**Finding (b) — the false asystole on low-voltage records is not one number.**
`qrs_floor` at 2e-3 misses the QRS of record 1 (3 of 11 beats). Dropping it to
5e-4 recovers them (11/11, HR 64) and changes nothing on the synthetic set. But
on a **noise-only** trace it is worse, not better:

| `qrs_floor` | record 1 | normal | brady | asystole | 0.05 mV noise | 0.10 mV noise |
|---|---|---|---|---|---|---|
| 2e-3 (now) | 3 | 12 | 8 | 0 | 0 | 1 |
| 5e-4 | 11 | 12 | 8 | 0 | 1 | **44** |

44 false beats turn a noisy flat line into a "rhythm" and can mask a real
asystole  -  the exact hazard SR-06 and H10 exist for. So the fix is not a
constant: it needs a noise-relative threshold or search-back validated on
MIT-BIH (issue #4, signal owner). The browser still flags every record below
`cfg.low_voltage_mv` (0.63 mV for record 1) in its banner, so under-sensing
stays visible.

**Mitigated at the source instead:** the monitor now chooses its analysis lead
per record (II, V1, V5; most beats with a plausible rhythm, ties to II). On the
four low-amplitude records we measured, lead II found 0-3 of the beats and V1
found 11-17 of them, so those records now show a rate. One lead feeds display
and alarms (SR-07), the choice is logged, and the detector itself is unchanged
- which is why issue #4 is still listed as open.

### 2.5 Small things

- `AGENTS.md` said "16 checks", `README.md` said 29 and Sourabh's branch said 45. Now 149.
- `doc/screenshots/*.png` are binary artefacts in the PTB-XL branch (1.5 MB).
  Acceptable as documentation, but they will grow; consider Git LFS or a
  `docs/` site. (Pre-existing decision, not mine.)
- `role_monitor.m` line 366 calls `getSeg(cnt, 3*cfg.fs)` inside the beat
  detector — that is a 3 s scan per sample window, i.e. O(n²) work in the timer
  callback. Fine at 25 Hz, but it is a latency risk if someone raises the tick
  rate.
- `role_monitor.m` `updateAlarm` treats "no beat for 6 s" as `hr = NaN`, which
  also hides the asystole cause; the alarm manager version in
  `src/alarm/` does not have that problem.
- `event_log_table`/`export` were written here; if issue #8 already had an
  agreed format, use that instead.

---

## 3. Decisions I made that the team should confirm

1. **Alarm priorities** (config, not literals): asystole and VF high; rate
   limits medium; electrode-off medium; no-signal, stall and self-test failure
   high. IEEE 60601-1-8 would put lead-off lower, but a monitor that cannot see
   the patient is a hazard (SR-01), so it alarms above "informational".
2. **Acknowledge/Silence act on the audible group**, not on one alarm; the
   state remains per alarm. One press must quiet the unit.
3. **A rate is only alarmed when the signal is usable and the RR dispersion is
   plausible** (`vf_rr_cv`): a "heart rate" computed from a fibrillating trace
   is not a rate. Asystole and VF are never gated by quality (SR-06).
4. **VF rule:** 2-12 Hz band carries ≥ 70 % of the 0.5-40 Hz power, spectral
   entropy ≥ 0.70, amplitude ≥ 0.15 mV, at least 3 s of trace. The RR
   dispersion is reported but not required, because a QRS detector locks onto
   the dominant fibrillation wave and produces a regular pseudo-rhythm. All
   thresholds are calibrated on the synthetic generator only.
5. **Lead-off is modelled as a saturated (±5 mV) trace**, not a zero line,
   because a zero line is indistinguishable from asystole and the demo must
   show the two different alarms. The flat-trace-is-asystole case is still
   tested (H10).
6. **`self_test` runs at start-up** with the display and sound checks when the
   figure is visible; a missing audio device does not stop the monitor, it is
   reported on screen and in the self-test result (FR-18).
7. **The model generator now knows VF, PVC, irregular and noisy** — this is
   Chandana's module (`src/signal/`), changed additively because FR-01 and
   FR-06 need those rhythms and the alarm tests need an oracle. Please review.
8. **`detect_qrs` now returns `qrs_ms`** (QRS width at 15 % of peak) because
   the PVC rule in §7.5 needs the width and nothing else provided it. This is
   Uday's file (commit 1df41e2), so it is in-scope for this branch; the
   measurement should be reviewed by the signal owner.

---

## 4. What changed once the new evidence was taken as given

The documents were brought into line with what is now known, rather than left
promising what the code does not do:

| Gives us | What it changed |
|---|---|
| MIT-BIH score (Se 0.983 / PPV 0.990 on unseen records) | Verification section now cites measured evidence instead of synthetic-only claims; the pre-processing and QRS sections describe the chain that exists (moving average, adaptive SPKI/NPKI), and the specified Butterworth is named as issue #1 rather than described as implemented |
| The monitor runs on recorded patients | Assumption "single lead (lead II)" replaced by "one lead per record, chosen from II/V1/V5"; the demonstration set and its exceptions are stated |
| The wall is a test, not a promise | SR-11/SR-13 traceability rows point at `test_wall`, which reads the source and fails if anything under `src/alarm` or `src/processing` mentions the advisory layer |
| Requirements are tagged in code and tests | The traceability matrix is in the specification and `test_traceability` fails if a requirement is cited nowhere, or if the inspection-only list grows |
| The classifier is still a stub | Stated as such in the assumptions and in the UI ("advisory: n/a"), instead of an untrained label |
| The acknowledgment semantics are a decision | Written up in the STAMP/STPA section as a deliberate specification choice, not an oversight |

## 5. What I would do next, in order

1. Decide (f): re-arm the sound after acknowledgement, or keep the spec.
2. Delete `ecg_monitor.zip`, `run_tests.m`, `alarm_step.m`, `safety_calcs.m`
   from `src/` (or move the last to `doc/`), and stop `role_monitor` from
   reading its own config.
3. Issue #1: replace the pre-processing chain, re-calibrate `qrs_floor`, keep
   `test_fiducial` and `test_mitbih` green.
4. Issue #4: search-back, now tunable against MIT-BIH instead of by guesswork.
5. Issue #6: train the classifier; the advisory badge is already wired to
   `classify_ecg` and refuses to display a label when the input is
   out-of-distribution (SR-13).
6. Issue #9: the matrix exists; the test report that goes with it is still to
   be written.

---

## 5. What the current exercise sheets still ask for (LT08, TL07, lecture 8)

Read together with the two documents that exist, these are the deliverable
gaps that are **not** software bugs and that this branch does not close:

| Exercise asks for | State in the repository | Where it belongs |
|---|---|---|
| Domain model: use cases, use-case texts, UML (use case, sequence, collaboration, activity) | use-case table + four formal texts + one sequence and one collaboration diagram in the specification | `doc/HIS_SCS_Design_Specification.tex` §3–4, §8.5 |
| Design model for the architecture | module table, interfaces, two state machines, timing budget | specification §8–9 |
| Classical hazard analysis (FMEA, FTA, ETA) | FMEA, qualitative FTA, ETA and LOPA are present | safety analysis |
| **STAMP/STPA summary and application** | only named as "future work" (safety analysis, line 629) | safety analysis — **missing** |
| Safety plan | safety plan section present; the STAMP "system safety plan" checklist (traceability of constraints to code, hazard audit log) is not | safety analysis + issue #9 |
| Mathematical model for monitoring/analysis | sections 7.1–7.6, now updated to what the code actually does | specification §7 |
| Updated project plan / estimation | plan exists; effort and schedule were not revised after the demo branch | project plan |
| Simulink principles (LT08 task 1) | nothing in the repository | team presentation, not the code |

The shortest path to a defensible M3 submission is therefore: (1) add the
STAMP/STPA section and the control-structure diagram to the safety analysis,
(2) turn the requirement tags that are now in the code and in the tests into
the traceability matrix (issue #9), (3) update the project plan's remaining
effort against what is actually left above.
