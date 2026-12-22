#!/usr/bin/env bash
# tool/pre-commit-hook-repo — the SHA-256 pkg repo used as a pre-commit hooks repo (rev: <sha> and rev: v0.1.0).
. "$(dirname "$0")/lib.sh"
NAME="pre-commit (SHA-256 hooks repo)"; KIND=tool; CATEGORY="Git hooks"; HOMEPAGE="https://pre-commit.com/"
QNIGHY="categories/local-tools/pre-commit.md"
TESTED="Runs pre-commit (latest) in an ordinary repo whose .pre-commit-config.yaml uses the SHA-256 pkg repo as a hooks repo, pinned by rev: <64-char sha> and by rev: v0.1.0."
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip pre-commit >/dev/null 2>&1 || probe_error "pip install pre-commit failed"
P="$WORK/v/bin/pre-commit"; SUBJECT_VERSION=$("$P" --version | awk '{print $2}')
export PRE_COMMIT_HOME="$WORK/pch"
for pin in sha tag; do
  d="$WORK/r-$pin"; git init -q "$d" && cd "$d"; ref=$PIN_SHA; [ $pin = tag ] && ref=$TAG
  printf 'repos:\n  - repo: %s\n    rev: %s\n    hooks:\n      - id: smith-lab-sha256-fixture\n' "$PKG_URL" "$ref" > .pre-commit-config.yaml
  git add . && git commit -qm init
  run "$P" run --all-files; rc=$?
  check "pre-commit run with hooks repo pinned by $pin" $([ $rc -eq 0 ] && grep -q 'Passed' "$WORK/last.out" && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline)"
done
finish
