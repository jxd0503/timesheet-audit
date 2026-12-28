#!/usr/bin/env bash
# Golden-file check: runs the CLI on every scenario in testdata/ and compares
# the produced ledgers with the committed expected outputs.
set -euo pipefail

cd "$(dirname "$0")/.."

fail=0
for dir in testdata/*/; do
  name="$(basename "$dir")"
  [ -f "$dir/punches.csv" ] || continue
  out="_out/golden/$name"
  adjust_args=()
  if [ -f "$dir/adjustments.csv" ]; then
    adjust_args=(--adjust "$dir/adjustments.csv")
  fi
  moon run cmd/main -- compute \
    --punches "$dir/punches.csv" \
    --rules testdata/rules.json \
    ${adjust_args[@]+"${adjust_args[@]}"} \
    --out "$out" --quiet
  for file in daily.csv exceptions.csv summary.csv audit.md; do
    if ! diff -u "$dir/expected/$file" "$out/$file"; then
      echo "GOLDEN MISMATCH: $name/$file" >&2
      fail=1
    fi
  done
done

if [ "$fail" -ne 0 ]; then
  echo "Golden check failed." >&2
  exit 1
fi
echo "Golden check passed: $(ls -d testdata/*/ | wc -l | tr -d ' ') scenarios."