---
name: docs-latex
description: Edit the LaTeX deliverables in doc/ safely - rebuild PDFs, keep Harvard references, avoid renumbering, never leave [TBC] markers.
---

# docs-latex

Use when the task touches a `.tex` file in `doc/`.

## Steps

1. Open the corresponding PDF first; the change must fit the existing structure.
2. Edit the `.tex`. Preserve: document class, margins, section order, requirement IDs
   (FR/NFR/SR), hazard IDs (H1–H10), and the Harvard `\citep{}` style.
3. New reference? Add an alphabetical `\bibitem[Author(Year)]{key}`; verify the source
   really exists before writing it.
4. Build: `doc/build.sh` (or `latexmk -pdf -interaction=nonstopmode <file>.tex`).
   Zero errors, zero undefined citations, no overfull box wider than ~10 pt.
5. Commit both the `.tex` and the rebuilt `.pdf` (CI also rebuilds, do not rely on it).

## Do not

- renumber sections or move content between documents
- introduce `[TBC]` or placeholder text
- change numbers (hours, SIL, PFD) without changing them in every document that quotes them
- add packages unless the build is verified locally
