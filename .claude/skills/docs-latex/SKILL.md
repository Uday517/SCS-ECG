---
name: docs-latex
description: Edit AND BUILD the LaTeX deliverables in doc/ - run doc/check.sh yourself, fix every error, commit .tex and .pdf together. Never hand an unbuilt .tex back to the user.
---

# docs-latex

**Nobody on this team edits LaTeX by hand.** If a document has to change, *you* make the
change, *you* build it, *you* verify it, *you* commit both files. Never return a `.tex`
edit together with instructions such as "now run latexmk" or "open it in Overleaf" — that
is exactly the work you are here to do.

## Mandatory workflow

1. **`git pull --ff-only`** first. CI rebuilds and commits PDFs on `main`, so your working
   copy is often one commit behind, and a stale PDF will make your diff look wrong.
2. Read the current PDF (or the `.tex`) before editing. Keep the structure: section order,
   requirement IDs (FR/NFR/SR), hazard IDs (H1–H10), Harvard `\citep{}` style.
3. Edit the `.tex`.
4. **Run `./doc/check.sh` from the repo root.** It builds all six documents and fails on
   any LaTeX error, undefined reference or citation, or an overfull box wider than 10 pt.
5. If it fails, read the log it prints, fix the cause, rerun. **Never commit a broken
   document and never leave the fix "for later".**
6. Commit the `.tex` **and** the rebuilt `.pdf` in the same commit:
   `docs(plan): add M2 milestone note`.
7. Push to a branch and open a pull request. CI will rebuild and may commit a slightly
   different PDF (different TeX version) — that is expected; do not fight it.

## What you must report back

- the command you ran (`./doc/check.sh`) and its final line, e.g. `All documents build clean.`;
- which document changed and why, in one sentence;
- if the build failed: the first error, not a summary of the whole log.

## Do not

- renumber sections, move content between documents, or delete a PDF
- introduce `[TBC]`, placeholders, or a reference you have not verified
- change a number (hours, SIL, PFD, dates) in one document without changing it everywhere
  it is quoted
- add a LaTeX package unless `doc/check.sh` passes afterwards
- claim the build passed if you did not actually run it
