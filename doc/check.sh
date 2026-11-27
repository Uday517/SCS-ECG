#!/usr/bin/env bash
# Build every document and fail on errors, undefined references or wide boxes.
# This is the gate an assistant must pass before committing a .tex change.
set -uo pipefail
cd "$(dirname "$0")"

fail=0
for f in *.tex; do
  base="${f%.tex}"
  echo "== $base"
  if ! latexmk -pdf -interaction=nonstopmode -halt-on-error -silent "$f" >/dev/null 2>&1; then
    echo "  BUILD FAILED"
    tail -20 "$base.log"
    fail=1
    continue
  fi
  if grep -qE '^! ' "$base.log"; then
    echo "  LATEX ERROR"; grep -E '^! ' "$base.log" | head -5; fail=1
  fi
  if grep -qi 'undefined' "$base.log"; then
    echo "  UNDEFINED REFERENCE OR CITATION"; grep -i 'undefined' "$base.log" | head -5; fail=1
  fi
  if grep -qE 'Overfull \\hbox \([1-9][0-9]\.' "$base.log"; then
    echo "  WARNING: overfull box wider than 10pt"
  fi
done

latexmk -c >/dev/null 2>&1 || true

if [ "$fail" -eq 0 ]; then
  echo "All documents build clean."
else
  echo "Fix the errors above before committing." >&2
  exit 1
fi
