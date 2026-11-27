---
name: safety-traceability
description: Keep hazard, requirement and test traceability intact when behaviour changes in the SCS-ECG project.
---

# safety-traceability

Use whenever a change alters behaviour that a hazard could depend on: alarm logic,
detection, display, limits, roles, or the advisory ML output.

## Steps

1. Find the hazard(s) in `doc/HIS_SCS_Safety_Analysis_and_Estimation.pdf` §4 and the
   safety requirement in the design specification §6.
2. State the chain explicitly: **hazard → requirement → module → test**.
3. If the chain has no test, write one first (it should fail), then implement.
4. If a new failure mode appears, add it to the FMEA (Severity/Occurrence/Detection)
   and, if it can reach the top event, to the fault tree.
5. If the risk picture changes, update §5 (SIL determination) or say why it does not.
6. Never weaken a safety requirement to make a test pass.

## Do not

- change the alarm path without a failing test first
- let the ML output suppress, delay or create an alarm (SR-13)
- remove a hazard row because "it cannot happen in the simulator"
