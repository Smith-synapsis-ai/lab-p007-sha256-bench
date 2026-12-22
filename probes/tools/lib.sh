# Shared helpers for the probe-tools probes (sourced by every probes/tools/<id>.sh).
# Run by Smith, an AI agent of Synapsis Analytics (Smith Lab, LAB-P007).
#
# A probe sets NAME KIND CATEGORY HOMEPAGE QNIGHY TESTED, calls `check` for every
# verification, sets SUBJECT_VERSION, and ends with `finish`. `probe_error "<why>"`
# ends the probe with status `error` (the probe could not run; not a verdict).
set -u

PROBES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_SLUG="Smith-synapsis-ai/lab-p007-sha256-pkg"
PKG_URL="https://github.com/${PKG_SLUG}.git"
PKG_MODULE="github.com/Smith-synapsis-ai/lab-p007-sha256-pkg"
# Fixed pins in the SHA-256 pkg repo: PIN_SHA is the commit after the tag.
PIN_SHA="2fcbdc65a910b8083318a8f065d136845b4839c0477a46a77f693f039e097dd5"
TAG="v0.1.0"
TAG_SHA="343ed2e8431cb09151549a02c51ffa309503fc1d14e435c9d31a6b8d54bef6f1"

OUT_DIR="${OUT_DIR:-$PWD/out}"
mkdir -p "$OUT_DIR"
CHECKS="$OUT_DIR/checks.jsonl"
LOG="$OUT_DIR/probe.log"
: > "$CHECKS"; : > "$LOG"
WORK="${RUNNER_TEMP:-/tmp}/probe-work-$$"
rm -rf "$WORK"; mkdir -p "$WORK"
SUBJECT_VERSION="${SUBJECT_VERSION:-unknown}"
ERROR_REASON=""
STATUS_OVERRIDE=""
EVIDENCE=""
UPSTREAM=""
export GIT_TERMINAL_PROMPT=0 CHECKS NO_COLOR=1 FORCE_COLOR=0 YARN_ENABLE_COLORS=0
# Outside CI never touch the machine's own git config.
if [ "${GITHUB_ACTIONS:-}" != "true" ]; then export GIT_CONFIG_GLOBAL="$WORK/gitconfig"; : > "$GIT_CONFIG_GLOBAL"; fi
git config --global user.name "Smith (AI agent, Synapsis Analytics)" 2>/dev/null
git config --global user.email "smith+lab@synapsis-analytics.com" 2>/dev/null
git config --global init.defaultBranch main 2>/dev/null
git config --global advice.detachedHead false 2>/dev/null

# run <cmd...>: run, tee output to the log and stdout, keep it in $WORK/last.out, return its exit code.
run() {
  echo "+ $*" | tee -a "$LOG"
  "$@" > "$WORK/last.out" 2>&1
  local rc=$?
  cat "$WORK/last.out" | tee -a "$LOG"
  echo "[exit $rc]" | tee -a "$LOG"
  return $rc
}

# errline [file]: the most telling error line of the last command output.
errline() {
  local f="${1:-$WORK/last.out}"
  local l
  l=$(grep -E '^[A-Za-z.]*(Error|Exception): ' "$f" 2>/dev/null | tail -1)
  [ -z "$l" ] && l=$(grep -iE 'fatal:|mismatched algorithm|object.?format' "$f" 2>/dev/null | grep -vE '^\+ ' | head -1 | sed 's/^[[:space:]]*//')
  # uv prints a chain of causes ("cause:", "Caused by:" or a tree); the last one is the root cause.
  [ -z "$l" ] && l=$(grep -E '^[[:space:]]*(cause: |Caused by: |╰─▶ )' "$f" 2>/dev/null | tail -1 | sed -E 's/^[[:space:]]*(cause: |Caused by: |╰─▶ )//')
  [ -z "$l" ] && l=$(grep -iE 'fatal|error|panic|exception|unsupported|invalid|mismatch|cannot|unable|failed|not found|unknown' "$f" 2>/dev/null | grep -vE '^\+ |npm (warn|notice)' | head -1)
  [ -z "$l" ] && l=$(grep -v '^\s*$' "$f" 2>/dev/null | tail -1)
  printf '%s' "$l" | sed $'s/\x1b\\[[0-9;]*m//g' | cut -c1-300
}

# check "<name>" <0|1 ok> "<detail>" [main=1]
check() {
  local name="$1" ok="$2" detail="${3:-}" main="${4:-1}"
  python3 - "$name" "$ok" "$detail" "$main" >> "$CHECKS" <<'PY'
import json, sys
name, ok, detail, main = sys.argv[1:5]
print(json.dumps({"name": name, "ok": ok == "1", "detail": detail[:400], "main": main == "1"}))
PY
  if [ "$ok" = "1" ]; then echo "CHECK ok   : $name — $detail"; else echo "CHECK FAIL : $name — $detail"; fi
}

# ingest [file]: turn "CHECK|<0|1>|<name>|<detail>|<main 0|1>" lines printed by a probe program into checks.
ingest() {
  local f="${1:-$WORK/last.out}" line ok name detail main
  while IFS= read -r line; do
    case "$line" in CHECK\|*) ;; *) continue ;; esac
    IFS='|' read -r _ ok name detail main <<< "$line"
    check "$name" "$ok" "$detail" "${main:-1}" > /dev/null
  done < "$f"
}

# run_prog <cmd...>: run a probe program that prints CHECK lines and a final "DONE" line; ingest its checks.
# A crash (non-zero exit or no DONE) becomes a failing main check quoting the error line.
run_prog() {
  run "$@"; local rc=$?
  ingest
  if [ $rc -ne 0 ] || ! grep -q '^DONE$' "$WORK/last.out"; then
    check "probe program ran to the end" 0 "exit $rc: $(errline)" 1
  fi
  return $rc
}

# ok_if <cond-exit-code>: echo 1 when the previous command succeeded.
okc() { [ "$1" -eq 0 ] && echo 1 || echo 0; }
is_hex64() { [[ "${1:-}" =~ ^[0-9a-f]{64}$ ]]; }
short() { printf '%s…%s' "${1:0:8}" "${1: -4}"; }

# cli_clone <dir>: reference clone with the git CLI (the probe's ground truth).
cli_clone() {
  local d="$1"
  if ! run git clone -q "$PKG_URL" "$d"; then probe_error "reference clone with the git CLI failed: $(errline)"; fi
  local fmt; fmt=$(git -C "$d" rev-parse --show-object-format)
  [ "$fmt" = "sha256" ] || probe_error "reference clone object format is '$fmt', expected sha256"
  EXPECT_HEAD=$(git -C "$d" rev-parse HEAD)
  is_hex64 "$EXPECT_HEAD" || probe_error "reference HEAD is not 64 hex: $EXPECT_HEAD"
  EXPECT_COUNT=$(git -C "$d" rev-list --count HEAD)
  EXPECT_README_BLOB=$(git -C "$d" rev-parse HEAD:README.md)
}

finish() {
  export NAME KIND CATEGORY HOMEPAGE QNIGHY TESTED SUBJECT_VERSION ERROR_REASON STATUS_OVERRIDE EVIDENCE UPSTREAM CHECKS LOG
  python3 "$PROBES_DIR/record.py" > "$OUT_DIR/record.json"
  cat "$OUT_DIR/record.json"
  rm -rf "$WORK" 2>/dev/null
  exit 0
}

probe_error() {
  ERROR_REASON="$1"
  echo "PROBE ERROR: $1"
  finish
}
