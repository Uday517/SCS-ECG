#!/usr/bin/env bash
# Rebuild every PDF in doc/ from its LaTeX source.
# Requires a TeX distribution (TeX Live / MacTeX) with latexmk.
set -euo pipefail
cd "$(dirname "$0")"
for f in *.tex; do
  echo "== $f"
  latexmk -pdf -interaction=nonstopmode -halt-on-error -silent "$f"
done
latexmk -c >/dev/null 2>&1 || true
echo "Done. PDFs rebuilt in $(pwd)"
