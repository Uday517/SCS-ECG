# SCS-ECG — Medical Digital Twin of the heart's electrical activity

Matlab application for the HIS *Safety Critical Systems* lab project (WS 2026/2027):
acquires ECG signals (synthetic generator and recorded PTB-XL data), analyses them,
and presents them as a bedside monitor with simulated displays and buttons.
The classifier is **advisory only** and never touches the alarm path.

**Deadline:** 22 January 2027, 12:00.

## Quick start

One-time data setup (needs network, ~1.5 MB), then everything is local:

```matlab
git clone https://github.com/Uday517/SCS-ECG.git
cd SCS-ECG
setup              % paths + toolbox licences
demo_fetch         % download the demonstration records and build the local cache
```

Then, without any network:

```matlab
run_all_tests      % must print "OK: 215 checks passed."
ecg_monitor        % the monitor: patient list, real recordings, alarms
demo_sequence      % engine rehearsal: every rhythm, including asystole and VF
alarm_sound_check  % plays the three alarm patterns once
run_demo           % one-line pipeline smoke run
```

`demo_fetch` stores PTB-XL records in `data/ptbxl/` and a single cache file in
`data/cache/` (both git-ignored). After that the monitor reads only local files:
no download, no CSV parsing, no re-sampling at start-up or when switching
patients.

## The demo: a monitor on real patients

`ecg_monitor` is a bedside monitor driven by recorded patients, not a scenario
generator. The physician picks a patient on the left; the alarm fires from that
recording on its own. The dataset's cardiologist label is shown beside what the
deterministic chain concludes, and it never reaches the alarm path (SR-11).

| Patient (PTB-XL) | Dataset says | Monitor does |
|---|---|---|
| #9744 normal sinus rhythm | NORM, SR | 68 bpm, no alarm |
| #9010 sinus rhythm at the limit | NORM, SR | 51 bpm, no alarm; raise the low limit and it alarms |
| #2 sinus bradycardia | NORM, SBRAD | 45 bpm, **MEDIUM** bradycardia, audible |
| #10016 sinus tachycardia | NORM, STACH | 106 bpm, no alarm: the high limit is 120 |
| #17516 PAC with sinus tachycardia | PAC, STACH | irregular label, no alarm (below the rate limit) |
| #17 rapid atrial fibrillation | AFLT, AFIB | 156 bpm, **MEDIUM** tachycardia, audible |
| asystole (simulated) | no PTB-XL record | **HIGH** asystole after 4 s, with electrode-off in parallel (H10) |
| VF (simulated) | no PTB-XL record | **HIGH** fibrillation after 3 s |

PTB-XL contains no asystole and no VF, so those two entries are generated and
labelled "sim" in the list. Records that the detector under-senses (low voltage,
issue #4) are excluded from the set on purpose; the review browser still shows
them with a warning.

### Roles (one screen, four rights)

| Role | Can | Cannot |
|---|---|---|
| Physician | navigate patients, acknowledge, silence, freeze/scroll, change limits, sweep, gain, export | — |
| Nurse | acknowledge, silence, freeze/scroll, sweep, gain, export the log | change alarm limits (SR-04), change patient |
| Rescue | acknowledge | silence, configure, export, change patient (field rule: the sound must come back) |
| Patient / relative | look | everything else; no cause, no dataset label, no controls (SR-08) |

The CSV export carries the patient, record id, heart rate and rhythm at every
event, so a nurse's acknowledgement is auditable outside the screen (FR-14, FR-17).

### Speed (measured on this Mac, R2026b)

| Operation | Time |
|---|---|
| open the monitor (cold, visible) | 3.9 s, almost all of it MATLAB's first figure |
| switch patient | 8-17 ms |
| one analysis tick (10 s window, FFT, detector, rules, alarms, log) | 1.2 ms mean, 2.6 ms p95 |
| one rendered frame at 25 Hz | ~13 ms, 33 % of the 40 ms period |

And the scientific number: **Se 0.983 / PPV 0.990** on 49,712 annotated beats
from 22 MIT-BIH records the tuning never saw (see "How we know the BPM is right").

## How we know the BPM is right

The rate is `60 / median(last 8 RR)` from `detect_qrs` — our own detector, no
library. Its evidence is **not** the synthetic generator (whose beats we placed
ourselves). It is measured against cardiologist beat annotations in the MIT-BIH
Arrhythmia Database:

- parameters chosen on the AAMI **DS1** split (22 records), reported on **DS2**
  (22 different records), AAMI EC57 matching window ±150 ms;
- DS2 result: **Se 0.983, PPV 0.990 over 49,712 beats**;
- the configuration that shipped won on DS1, so nothing was tuned to the
  report split — that is the train/test discipline, applied to tuning;
- the two weak records are the noisy ones (228: Se 0.854, 200: Se 0.898,
  PPV 0.895); every other record is above 0.97.

```matlab
mitbih_fetch        % ~90 MB, one time, git-ignored
validate_detector   % prints the tuning runs and the DS2 table
```

What this does **not** prove: that one particular PTB-XL patient's rate is
right (different patients, no annotations there). For that the monitor uses the
twelve views the recording already contains:

**Automatic lead selection.** When a patient record is loaded, the detector is
run on lead II, V1 and V5. A view is acceptable when it yields at least three
beats, a plausible rate, stable RR intervals and a usable signal; the view with
the most beats wins and a tie goes to lead II. That one lead is then used for
both the display and the alarms (SR-07), the choice is shown in the sidebar and
written to the event log, and it changes nothing when lead II is already good.

Measured on the low-amplitude PTB-XL records that used to show no rate at all:

| Record | Lead II | Chosen lead | Beats found |
|---|---|---|---|
| 1 | 3 of 11 | V1 | 11 |
| 103 | 3 | V1 | 17 |
| 2959 | 2 | V1 | 12 |
| 7310 | 0 | V1 | 11 |

That is a view of the same heartbeat, not a correction of the detector: issue
#4 (the absolute floor) is still open for anyone who wants lead II alone to
work on low-voltage records.

## Review browser: all 21,799 PTB-XL patients

`patient_browser` is the offline review tool, separate from the bedside monitor:
search and filter the whole dataset, 12 leads, the cardiologists' findings beside
our analysis, and Play to run the selected record through the same engine. It
flags records below `cfg.low_voltage_mv` because the detector can under-sense
them (issue #4) — that warning is the difference between a limitation and a
false diagnosis.

```matlab
patient_browser          % opens with record 1; missing records download on demand
```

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
| UI | #5 role views, history, events | Areesha | done in `ecg_monitor`; legacy `build_ui`/`role_monitor` removed |
| ML | #6 classifier, #7 forecasting | Zoa (module currently unowned) | open; the advisory badge shows "not trained" |
| Alarm | #8 event log + export | Uday | done (log, CSV export, ack/silence, supervisor, self-test) |
| QA | #9 traceability + test report | Ishika | 215 checks; matrix in Spec §13 (`test_traceability`); formal test report open |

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

## Demo runbook (8 minutes)

Pre-flight, once, before the room fills:

```matlab
setup
run_all_tests        % 215 checks; if red, fix it, do not demo
alarm_sound_check    % hear the three patterns, set the volume
demo_fetch           % only if this machine has no data yet
close all
ecg_monitor
```

The monitor opens as **Physician**. The self-test line must be green and the
patient list must be populated (if it says "PTB-XL not cached", run `demo_fetch`).

| # | Do | On screen / in the room | Say |
|---|---|---|---|
| 1 | Select **Normal sinus rhythm (#9744)** | 68 bpm, green banner, no sound | "The chain is deterministic: filter, detect, rate, rules. This is a real recording, and the label on the left is the cardiologist's." |
| 2 | Select **Sinus bradycardia (#2)** | after a few seconds `◆ MEDIUM BRADYCARDIA 45 BPM`, medium pattern | "Nobody pressed 'simulate bradycardia'. The patient's own rate crossed the limit." |
| 3 | **Acknowledge** | sound stops, `[ACKNOWLEDGED]`, row in the log with patient and bpm | "Ack silences the sound, never the visual; it is logged with role, patient and rate." |
| 4 | Select **Rapid AF (#17)** | `◆ MEDIUM TACHYCARDIA`, ~156 bpm | "Atrial fibrillation at a high rate. The monitor alarms on rate, not on the diagnosis." |
| 5 | Select **Sinus tachycardia (#10016)** | 106 bpm, **no** alarm | "The dataset calls it tachycardia; the monitor does not, because the limit is 120. The limits are a clinical decision, not a diagnosis." |
| 6 | **Settings → Low limit 110** | the 106 bpm patient now alarms | "Physician-only change, validated against absolute bounds and logged (SR-03, SR-04)." Set it back to 50. |
| 7 | Select **PAC with sinus tachycardia (#17516)** | label `IRREGULAR`, no alarm | "Informational: a label, not a treatment trigger while the rate is fine." |
| 8 | Select **Asystole (sim)** | 2 s electrode-off, 4 s `▲ HIGH ASYSTOLE (+ ELECTRODE OFF)` | "H10: a flat trace is ambiguous, quality may never suppress the asystole alarm. Both are listed, highest on top." |
| 9 | Select **VF (sim)** | 3 s `▲ HIGH VENTRICULAR FIBRILLATION` | "Highest priority, 3 s. PTB-XL has no VF, so this one is generated — and says so." |
| 10 | **Silence** (set Silence time to 30 first) | `[SILENCED - RE-SOUNDS IN 30 s]`, then the alarm sounds again | "Silence is time limited; a nurse cannot leave the unit quiet." |
| 11 | **Freeze**, drag the slider | trace freezes, alarms keep running | "Five minutes of history; freezing the picture never freezes the monitoring." |
| 12 | Role → **Nurse** | patient list and settings gone; ack, silence, export stay | "SR-04: a nurse handles alarms and can hand over the log; only a physician changes limits or patients." |
| 13 | Role → **Rescue** | waveform, HR, Acknowledge only | "Field team: one button. It cannot silence the alarm, so the sound returns on its own." |
| 14 | Role → **Patient** | big HR, "Monitoring - staff have been notified", nothing else | "SR-08: no cause, no diagnosis, no controls." |
| 15 | Role → Physician, **Export log (CSV)** | file with patient, record, bpm and rhythm per event | "The log is append-only and carries the context of every acknowledgement (SR-09)." |
| 16 | `run_all_tests` | `OK: 215 checks passed.` | "The merge gate, including a check of every patient in this list." |

If someone asks for diagnosis-level analysis (MI, STTC, conduction blocks), open
`patient_browser`: the dataset labels are shown beside our chain, and the
advisory slot stays empty until FR-19 is trained (SR-13).

### Timing you can quote

One analysis tick: 1.2 ms mean, 2.6 ms p95 against a 40 ms period; a rendered
frame at 25 Hz costs about 13 ms. Patient switch: 8-17 ms. Cold start: 3.9 s,
almost all of it MATLAB's first figure. Alarm onset on a patient: bradycardia
4-5 s (one median RR), tachycardia 2 s, VF 3 s, asystole 4 s (the configured
timeout).
