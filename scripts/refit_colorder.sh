#!/usr/bin/env bash
# Scoped re-clean for the glued-column-marker fix (commit 10f2f9e).
# Bash rather than .cmd: this project's path contains "&", which cmd treats as
# a command separator, and Git Bash mangles backslash paths handed to cmd //c.
# Only the sessions in outputs/diagnostics/colorder_sessions.txt are redone.
set -u
cd "$(dirname "$0")/.." || exit 1
export PYTHONIOENCODING=utf-8 PYTHONUTF8=1
LOG="outputs/diagnostics/refit_colorder.log"
: > "$LOG"
# Abort on a failed step. Letting the pipeline run on is how a crashed
# invalidation once got followed by a full rebuild over a half-invalidated
# corpus - the rebuild succeeded and looked clean, which is the worst outcome.
step() {
  echo "=== $1 ===" >> "$LOG"
  local label="$1"
  shift
  "$@" >> "$LOG" 2>&1
  local rc=$?
  echo "EXIT=$rc" >> "$LOG"
  if [ "$rc" -ne 0 ]; then
    echo "ABORTED at: $label (exit $rc)" >> "$LOG"
    echo "ABORTED at: $label (exit $rc)" >&2
    exit "$rc"
  fi
}
step "invalidate the affected sessions" \
  python scripts/invalidate_sessions.py outputs/diagnostics/colorder_sessions.txt --apply
step "b_01 (re-cleans only the invalidated sessions)" \
  python src/b_01_text_cleaning.py
step "b_02 (re-attributes only those)" \
  python src/b_02_speaker_identifier.py
step "e_01" python src/e_01_gender.py
step "f_01 (full rebuild)" python src/f_01_build_dataset.py \
  --preprocessed-dir "data/preprocessed" \
  --gender-csv "data/outputs/gender_lookup.csv" \
  --parties-csv "docs/political-parties-past-75-years.csv" \
  --excluded-speakers-csv "docs/excluded_false_speakers.csv" \
  --manual-gender-csv "docs/manual_gender_overrides.csv" \
  --name-corrections-csv "docs/name_corrections.csv" \
  --role-corrections-csv "docs/role_corrections.csv" \
  --location-party-csv "docs/location_is_party.csv" \
  --stammdaten "docs/MdB-Stammdaten.xml" \
  --output-dir "bundestag_dataset_current" --version "v1.1-internal"
step "h_01" python src/h_01_quality_audit.py \
  --dataset-dir "bundestag_dataset_current" --output-dir "outputs"
echo "ALL_DONE" >> "$LOG"
