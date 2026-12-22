#!/usr/bin/env bash
# tool/pre-commit-in-sha256-repo — pre-commit installed and run inside a SHA-256 repository.
. "$(dirname "$0")/lib.sh"
NAME="pre-commit (inside a SHA-256 repo)"; KIND=tool; CATEGORY="Git hooks"; HOMEPAGE="https://pre-commit.com/"
QNIGHY="categories/local-tools/pre-commit.md"
TESTED="Inside a fresh clone of the SHA-256 pkg repo, installs pre-commit hooks (a local hook and pre-commit-hooks from a SHA-1 repo), runs them on all files and through git commit."
cli_clone "$WORK/cli"
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip pre-commit >/dev/null 2>&1 || probe_error "pip install pre-commit failed"
P="$WORK/v/bin/pre-commit"; SUBJECT_VERSION=$("$P" --version | awk '{print $2}'); export PATH="$WORK/v/bin:$PATH" PRE_COMMIT_HOME="$WORK/pch"
cd "$WORK/cli"
HV=$(git ls-remote --tags https://github.com/pre-commit/pre-commit-hooks | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)
printf 'repos:\n  - repo: https://github.com/pre-commit/pre-commit-hooks\n    rev: %s\n    hooks:\n      - id: check-yaml\n      - id: end-of-file-fixer\n  - repo: local\n    hooks:\n      - id: smith-local\n        name: smith local hook\n        entry: "true"\n        language: system\n        pass_filenames: false\n' "$HV" > .pre-commit-config.yaml
run "$P" install; check "pre-commit install" $(okc $?) "$(errline)"
run "$P" run --all-files; rc=$?
check "pre-commit run --all-files" $([ $rc -eq 0 ] && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline)"
git add .pre-commit-config.yaml; echo probe > probe.txt; git add probe.txt
run git commit -m "probe commit through the pre-commit hook"; rc=$?
h=$(git rev-parse HEAD)
check "git commit runs the hook and succeeds" $([ $rc -eq 0 ] && is_hex64 "$h" && [ "$h" != "$EXPECT_HEAD" ] && echo 1 || echo 0) "exit $rc, HEAD $(short "$h")"
run "$P" run --from-ref "$EXPECT_HEAD" --to-ref HEAD; rc=$?
check "pre-commit run --from-ref <64-char> --to-ref HEAD" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)" 0
finish
