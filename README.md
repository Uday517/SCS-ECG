# SCS-ECG — Medical Digital Twin of the heart's electrical activity

Matlab application for the HIS *Safety Critical Systems* lab project (WS 2026/2027):
acquires ECG signals (synthetic generator and recorded PTB-XL data), analyses them,
and presents them as a bedside monitor with simulated displays and buttons.
The classifier is **advisory only** and never touches the alarm path.

**Deadline:** 22 January 2027, 12:00.

## Quick start

```matlab
git clone https://github.com/Uday517/SCS-ECG.git
cd SCS-ECG
setup              % adds paths, checks toolbox licences
run_all_tests      % must print "OK: 150 checks passed."
demo_sequence      % rehearsal: every scenario, the alarm it must produce, timing
ecg_monitor        % the bedside monitor used for the demo (role: physician)
alarm_sound_check  % plays the three alarm patterns once
run_demo           % generate -> detect -> rhythm -> alarm, one line of output
run_demo(true)     % same, with a plot
live_monitor       % the minimal scrolling monitor from the first UI milestone
fetch_ptbxl        % download PTB-XL metadata + one patient record (data/README.md)
patient_browser    % review real patients: filter, labels, play on the session engine
```

## The demo

`ecg_monitor` is a bedside monitor, not a plot: scrolling trace on the ECG paper
grid, sweep speed (12.5 / 25 / 50 mm/s) and gain (5 / 10 / 20 mm/mV), heart rate
from the same beats the alarm uses (SR-07), rhythm and signal quality, an alarm
banner with priority colour **and** shape, an audible alarm that differs by
priority, acknowledge and silence, freeze with 5 minutes of scroll-back, a
simulated role login (physician / nurse / paramedic / patient / relative), a
start-up self-test, settings with validation, and an append-only event log with
CSV export.

The scenario buttons at the bottom are the simulation harness (UC-08):

| Button | What happens | Expected on screen |
|---|---|---|
| Normal | sinus, 75 bpm | green banner, no alarm |
| Brady | 45 bpm | MEDIUM bradycardia after ~4 s, medium-priority sound |
| Tachy | 150 bpm | MEDIUM tachycardia, medium-priority sound |
| Irregular | RR modulated, CV ≈ 0.2 | label "IRREGULAR", no alarm |
| PVC | every 5th beat premature and wide | label "PVC", no alarm |
| VF | 2-10 Hz fibrillation | HIGH VF within ~3 s (a rate alarm may appear first) |
| Asystole | flat line | HIGH ASYSTOLE after 4 s, plus ELECTRODE OFF (H10) |
| Lead-off | saturated ±5 mV | MEDIUM ELECTRODE OFF, no rate shown |
| Noisy | mains contamination | signal POOR, rate alarms suppressed (FR-11) |

`demo_sequence` runs exactly this table through the real engine and fails if a
scenario does not behave, so "is the demo ready?" is a command, not an opinion.
Before the presentation run `alarm_sound_check` once with the room's volume.
The **Silence time** field in Settings lets the physician shorten the 120 s
silence (30-300 s, FR-10) so the automatic re-raise can be shown on stage: set
it to 30, press Silence, and the banner counts down and sounds again.

`README.md` §"Demo runbook" has the press-by-press script.

Running the monitor, and the review of what is still wrong in the repository,
are in [`FINDINGS.md`](FINDINGS.md).
## Scenarios (screenshots)

Captured on MATLAB R2026b. They are in [`doc/screenshots/`](doc/screenshots/);
they were taken from `live_monitor`, `role_monitor` and `patient_browser`, so the
`ecg_monitor` screen looks different (see "The demo" above).

### Synthetic scenarios: `live_monitor`

| Normal (75 bpm, no alarm) | Bradycardia (45 bpm, medium priority) |
|---|---|
| ![Normal](doc/screenshots/monitor_normal.png) | ![Bradycardia](doc/screenshots/monitor_bradycardia.png) |
| **Tachycardia (150 bpm, medium priority)** | **Asystole (flat line, high priority)** |
| ![Tachycardia](doc/screenshots/monitor_tachycardia.png) | ![Asystole](doc/screenshots/monitor_asystole.png) |
| **Lead-off** | |
| ![Lead-off](doc/screenshots/monitor_lead_off.png) | This screenshot predates the technical alarm: electrode-off is now a MEDIUM alarm of its own, listed next to the asystole alarm. |

### Real patients (PTB-XL): `patient_browser`

| Patient 3: normal sinus rhythm, no alarm | Patient 2: sinus bradycardia, 46 bpm |
|---|---|
| ![Patient 3](doc/screenshots/patient_normal.png) | ![Patient 2](doc/screenshots/patient_bradycardia.png) |
| **Patient 351: atrial fibrillation, 158 bpm** | **Patient 17: atrial flutter, 140 bpm** |
| ![Patient 351](doc/screenshots/patient_atrial_fibrillation.png) | ![Patient 17](doc/screenshots/patient_atrial_flutter.png) |
| **Patient 1: false asystole alarm** | **Review mode, filtered to atrial fibrillation** |
| ![Patient 1](doc/screenshots/patient_false_asystole.png) | ![Review](doc/screenshots/patient_review_afib_filter.png) |

Patient 1 is a normal ECG with low voltage (LVOLT). The detector's absolute
`qrs_floor` misses its beats (3 of 11 in that record), so the rate reads `--`
and the rhythm label stays "unknown"; PTB-XL patients 103, 152, 282, 348, 407
and 442 behave the same way. `patient_browser` flags any record below
`cfg.low_voltage_mv` in its banner, so an under-sensed recording cannot be
mistaken for a clinical finding. This is issue #4 (search-back), and it is why
the demo story uses the synthetic generator: every rhythm on the demo screen is
the one the generator was asked for.

Getting that fix right is not "lower one number": dropping `qrs_floor` from
2e-3 to 5e-4 recovers the low-voltage beats, but on a 0.1 mV noise-only trace
it also turns 1 false beat into 44, which would mask a real asystole. The
signal owner needs a relative threshold (search-back / noise-relative floor)
validated on MIT-BIH, not a new constant (FINDINGS.md §2.4).


## Install (MATLAB and toolboxes)

Everyone uses the **same release** — files saved in a newer release do not open in an
older one. Get it from the university licence portal, not from a random download.

| Component | Needed for | Status |
|---|---|---|
| MATLAB (base) | everything | required |
| Signal Processing Toolbox | filtering, `findpeaks`, QRS detection | **required** — `setup` fails without it |
| Statistics and Machine Learning Toolbox | baseline classifier (decision tree / random forest) | required for WP7/ML |
| Deep Learning Toolbox | optional CNN / LSTM variant of the classifier | optional |

Check after installing:

```matlab
ver
license('test','Signal_Toolbox')
license('test','Statistics_Toolbox')
license('test','Deep_Learning_Toolbox')
```

No MATLAB at hand? **MATLAB Online** works with the same campus licence in a browser.
Do not save `.mlx`/`.mat` from Online into the repo: Online is often a newer release.

## Open work

Everything outstanding is tracked as a GitHub issue:
**https://github.com/Uday517/SCS-ECG/issues**

| Area | Issues | Suggested owner | In `feat/demo-ready-monitor` |
|---|---|---|---|
| Signal | #1 band-pass, #2 quality indices, #3 VF, #4 search-back | Zahra | #3 done (VF rule + scenario); #1, #2, #4 open; mains threshold recalibrated |
| UI | #5 role views, history, events | Areesha | done in `ecg_monitor`; the older `build_ui`/`role_monitor` still exist |
| ML | #6 classifier, #7 forecasting | Zoa (module currently unowned) | open; the advisory badge shows "not trained" |
| Alarm | #8 event log + export | Uday | done (log, CSV export, ack/silence, supervisor, self-test) |
| QA | #9 traceability + test report | Ishika | tests 29 → 130; the matrix is still missing |

Pick an issue, comment "taking this", branch as `feat/<short-name>`, open a PR.
Known problems found while building the demo are in [`FINDINGS.md`](FINDINGS.md).

## Layout

```
doc/        plan, literature review, design specification, safety analysis, briefing
src/signal      ECG generator (normal, brady, tachy, irregular, PVC, VF, asystole, noisy, lead-off)
src/processing  filters, QRS detection (with QRS width), heart rate, signal quality
src/alarm       rhythm rules, alarm state machine, supervisor (watchdog, self-test), event log
src/ui          the demo monitor (ecg_monitor), audio alarm, role/access policy, session engine
src/ml          advisory classifier and forecaster
src/config      config.m — every threshold lives here (NFR-05)
test/           checks run by run_all_tests
data/           download instructions only; no data in git
```

The screen is `ecg_monitor`; it renders what `session_*` returns, so the whole
loop can be tested without a figure. `alarm_tone`/`alarm_audio_step` decide the
sound without touching an audio device, which is how the alarm noise is tested.

## Interfaces (do not change without updating the specification)

| Producer → consumer | Payload |
|---|---|
| SignalSource → Processing | `t`, `ecg` [mV], `quality` (GOOD / POOR / LEAD_OFF) |
| Processing → RhythmAnalysis | `t_R`, `RR`, `HR`, `quality`, `n` |
| RhythmAnalysis → AlarmManager | `label`, `asystole`, `vf`, `hr`, `quality` |
| AlarmManager → UI | event `id`, `cause`, `priority`, `t`, `kind` |
| ML → UI | `class`, `confidence`, `forecast`, `od` (advisory only) |

## Workflow

1. **Branch per task**, short-lived: `feat/qrs-detector`, `fix/silence-timeout`.
2. **Run `run_all_tests` before you push.** There is no CI for MATLAB here.
3. **Open a pull request**; at least one person who did not write the code reviews it
   (this is a safety requirement, not politeness — see the plan, section 7).
4. **Commit messages** reference a requirement or issue:
   `feat(alarm): raise asystole alarm within 2 s (FR-08)`.
5. `main` is always runnable. If you break it, fix it the same day.
6. **Tags at milestones**: `v0.1` (M1), `v1.0` (M2), `v1.1` (M3), `v1.2` (M4),
   `v1.3` (M5), `v1.4` (final submission).

### Never commit

Binary or generated artefacts: `.mat`, `.mlx`, `.mlapp`, `.asv`, PTB-XL data,
LaTeX aux files. Prefer `.m` over `.mlx`, and build the UI programmatically
with `uifigure` rather than in App Designer, so that it can be reviewed in a diff.

## Documents

| File | Pages | Contents |
|---|---|---|
| `doc/HIS_SCS_Project_Plan.pdf` | 12 | scope, process, estimates, safety plan, risks, schedule, team |
| `doc/HIS_SCS_Literature_Review.pdf` | 8 | heart cycle, ECG structure, signal processing, digital twins/AI, alarms, standards |
| `doc/HIS_SCS_Design_Specification.pdf` | 18 | requirements, use cases, maths, architecture, UML, behaviour, real-time |
| `doc/HIS_SCS_Safety_Analysis_and_Estimation.pdf` | 16 | hazards, SIL, FMEA/FTA/ETA, effort incl. COCOMO II |
| `doc/HIS_SCS_Team_Briefing.pdf` | 10 | status, expectations, per-person tasks, rotation |

## Documents: build, CI and releases

- **Sources and PDFs** both live in `doc/` (same file name, `.tex` and `.pdf`).
- **Rebuild locally**: `doc/build.sh`; **verify**: `doc/check.sh` (fails on LaTeX errors,
  undefined references and over-wide boxes). Both need TeX Live / MacTeX.
- Nobody edits LaTeX by hand: the assistant that changes a `.tex` runs `doc/check.sh` and
  commits the `.tex` **and** the `.pdf` together (see `AGENTS.md`).
- **CI**: `.github/workflows/docs.yml` builds every document on each push/PR that
  touches `doc/**.tex` and fails on a LaTeX error; the PDFs are attached as build
  artefacts. CI does **not** commit PDFs back — the author commits the `.tex` and the
  rebuilt `.pdf` together, which keeps the diff honest and avoids bot-commit conflicts.
- **Releases**: pushing a tag `v*` (e.g. `v1.0`) triggers `.github/workflows/release.yml`,
  which rebuilds all documents and attaches the PDFs to the release — downloadable from
  the *Releases* page. Tags follow the milestones: `v0.1` M1, `v1.0` M2, `v1.1` M3,
  `v1.2` M4, `v1.3` M5, `v1.4` final.

```bash
git tag v1.0 && git push origin v1.0     # publishes a release with the PDFs
```

## Working with AI assistants

The repository is set up so that an assistant has the same rules as a human:

| File | Read by | Purpose |
|---|---|---|
| `AGENTS.md` | most agents (Codex, Cursor, Copilot, …) | non-negotiables, conventions, definition of done |
| `CLAUDE.md` | Claude Code | short pointer + the critical rules |
| `.claude/skills/matlab-module/` | Claude Code skills | how to change a module safely |
| `.claude/skills/docs-latex/` | Claude Code skills | how to edit and rebuild the documents |
| `.claude/skills/safety-traceability/` | Claude Code skills | hazard → requirement → test discipline |

Rule of thumb for any assistant: **read the specification, do not invent numbers,
do not change interfaces, run the tests, keep the diff small.**

## Team and modules

| Person | Module | Directory |
|---|---|---|
| Saurabh | plan, coordination | `doc/` |
| Ishika | quality, configuration, tests | `test/` |
| Zoa | requirements | `doc/` |
| Akanksha | safety analysis | `doc/` |
| Chandana | signal source | `src/signal/` |
| Zahra | signal processing | `src/processing/` |
| Uday | alarm and supervisor | `src/alarm/` |
| Areesha | user interface | `src/ui/` |

Roles are a division of *attention*, not of responsibility: everyone must be able
to explain the whole pipeline, the SIL argument and the estimate.

## Demo runbook (10 minutes)

Pre-flight, in this order. Do it once before the room fills.

```matlab
setup
run_all_tests        % 150 checks; if this is red, fix it, do not demo
alarm_sound_check    % hear all three patterns, set the speaker volume
demo_sequence        % rehearse: prints what each scenario must produce
close all            % then open the monitor
ecg_monitor
```

`ecg_monitor` takes a few seconds to open on a cold MATLAB (window, self-test,
first grid). It opens as **Physician**; the self-test line must be green.

| # | Press | You should see (and hear) | Say |
|---|---|---|---|
| 1 | Normal | 75 bpm, green banner, no sound | "One deterministic chain: filter, detect, rate, rules. The classifier is advisory and cannot touch the alarm." |
| 2 | Brady | after ~4.5 s: `◆ MEDIUM BRADYCARDIA 45 BPM`, medium pattern | "The rate crosses the low limit; the alarm names the cause, the priority is a colour *and* a shape, and the sound differs by priority." |
| 3 | Tachy | 1.7 s: MEDIUM, HR 150 | "Same rule, other side of the limit." |
| 4 | Acknowledge | sound stops, banner turns amber, `[ACKNOWLEDGED]`, row in the log | "Acknowledge silences the audio, never the visual. Everything is in the append-only log with the role." |
| 5 | Tachy again, then Settings → Silence time 30 → Silence | sound stops, banner counts down `[SILENCED - RE-SOUNDS IN 30 s]`, then the alarm **sounds again** | "Silence is time-limited: a nurse who walks away cannot leave the unit quiet (FR-10, SR-02)." |
| 6 | Irregular | label `IRREGULAR`, no alarm | "Informational: a label, not a treatment trigger." |
| 7 | PVC | label `PVC`, no alarm | "Premature *and* wide — the width comes from the same detector." |
| 8 | Asystole | at 2 s `◆ MEDIUM ELECTRODE OFF`, at 4 s `▲ HIGH ASYSTOLE (+ ELECTRODE OFF)`, high pattern | "H10, the rule that matters: a flat trace is ambiguous, so quality cannot suppress the asystole alarm. Both are listed, the highest is on top." |
| 9 | Lead-off | `◆ MEDIUM ELECTRODE OFF`, HR `---`, trace railed | "Technical alarm, no rate shown: a number from a railed amplifier is not a measurement." |
| 10 | VF | ~1 s `◆ MEDIUM TACHYCARDIA`, at 3 s `▲ HIGH VENTRICULAR FIBRILLATION` | "The rate comes first, the fibrillation rule then wins. Thresholds checked against twelve real records, not only the generator." |
| 11 | Freeze, drag the slider | trace stops, title `FROZEN`, alarms keep running | "Five minutes of history (FR-15). Freezing the picture never freezes the monitoring." |
| 12 | Role → Patient | big HR, plain text `Monitoring - staff have been notified`, no controls, no cause, no grid | "SR-08: the patient sees reassurance, never a diagnosis." |
| 13 | Role → Nurse | controls back, alarm limits greyed out | "SR-04: a nurse handles alarms, only a physician changes limits." |
| 14 | Export log (CSV) | file written | "Every event with timestamp, role and value; SR-09." |
| 15 | `run_all_tests` in the command window | `OK: 150 checks passed.` | "That is the merge gate, including a rehearsal of this exact sequence." |

If asked about real recordings: `patient_browser` (separate window) shows
PTB-XL patients with the cardiologists' labels beside our analysis, and it flags
low-voltage records in its banner where the detector under-senses (issue #4).

If something goes wrong on stage: the monitor keeps running without audio
(`ALARM AUDIO UNAVAILABLE` in the self-test line) and every alarm is visible;
the appendix is `demo_sequence` + `run_all_tests` output.

### Timing you can quote

Measured on this Mac: one analysis tick (10 s window, FFT, detector, rules,
alarm, log) is 1.2 ms mean / 2.6 ms p95 / 22 ms max against a 40 ms period.
Alarm onset: brady 4.5 s, tachy 1.7 s, VF 3.0 s, asystole 4.0 s (after the
configured timeout), electrode-off 2.0 s.
