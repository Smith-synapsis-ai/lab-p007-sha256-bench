#!/usr/bin/env bash
# Workaround probes for pre-commit's "fatal: mismatched algorithms: client sha1; server sha256" with a
# SHA-256 hooks repo (see tool/pre-commit-hook-repo). Called by tool__pre-commit-git-default-hash.sh
# (WORKAROUND=git-default-hash) and tool__pre-commit-default-object-format.sh (WORKAROUND=default-object-format).
# pre-commit removes most GIT_* variables from the environment of the git commands it runs
# (pre_commit/git.py, no_git_env), so the two settings are tested separately.
. "$(dirname "$0")/lib.sh"
MODE="${WORKAROUND:?}"
KIND=tool; CATEGORY="Git hooks"; HOMEPAGE="https://pre-commit.com/"
QNIGHY="categories/local-tools/pre-commit.md"
SHA1_REPO="https://github.com/pre-commit/pre-commit-hooks"; SHA1_REV="v6.0.0"
if [ "$MODE" = git-default-hash ]; then
  NAME="pre-commit (SHA-256 hooks repo, workaround: GIT_DEFAULT_HASH=sha256)"
  TESTED="Sets GIT_DEFAULT_HASH=sha256 in pre-commit's environment, then runs pre-commit (latest) in an ordinary repo whose config uses the SHA-256 pkg repo as a hooks repo, pinned by rev: <64-char sha> and by rev: v0.1.0; also a SHA-1 hooks repo (pre-commit/pre-commit-hooks $SHA1_REV) with the same setting."
else
  NAME="pre-commit (SHA-256 hooks repo, workaround: init.defaultObjectFormat=sha256)"
  TESTED="Sets git's init.defaultObjectFormat=sha256 through GIT_CONFIG_COUNT/KEY/VALUE, then runs pre-commit (latest) in an ordinary repo whose config uses the SHA-256 pkg repo as a hooks repo, pinned by rev: <64-char sha> and by rev: v0.1.0; also a SHA-1 hooks repo (pre-commit/pre-commit-hooks $SHA1_REV) with the same setting, and, with the setting removed again, a config that mixes the cached SHA-256 hooks repo with the SHA-1 one."
fi
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip pre-commit >/dev/null 2>&1 || probe_error "pip install pre-commit failed"
P="$WORK/v/bin/pre-commit"; SUBJECT_VERSION=$("$P" --version | awk '{print $2}')
sha256_block() { printf '  - repo: %s\n    rev: %s\n    hooks:\n      - id: smith-lab-sha256-fixture\n' "$PKG_URL" "$1"; }
sha1_block() { printf '  - repo: %s\n    rev: %s\n    hooks:\n      - id: end-of-file-fixer\n' "$SHA1_REPO" "$SHA1_REV"; }
mkrepo() {  # mkrepo <dir>: config on stdin; an ordinary SHA-1 repo, made before the workaround is set
  git init -q --object-format=sha1 "$1" && cd "$1" && { echo 'repos:'; cat; } > .pre-commit-config.yaml && git add . && git commit -qm init
}
sha256_block "$PIN_SHA" | mkrepo "$WORK/r-sha"
sha256_block "$TAG" | mkrepo "$WORK/r-tag"
sha1_block | mkrepo "$WORK/r-sha1"
{ sha256_block "$TAG"; sha1_block; } | mkrepo "$WORK/r-mixed"

# Control: the SHA-1 hooks repo works without any workaround (own cache).
cd "$WORK/r-sha1" && PRE_COMMIT_HOME="$WORK/pch-control" run "$P" run --all-files
[ $? -eq 0 ] || probe_error "control failed: the SHA-1 hooks repo does not work even without the workaround: $(errline)"

export PRE_COMMIT_HOME="$WORK/pch"
if [ "$MODE" = git-default-hash ]; then
  export GIT_DEFAULT_HASH=sha256
else
  export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=init.defaultObjectFormat GIT_CONFIG_VALUE_0=sha256
fi
git init -q "$WORK/fmt" && f=$(git -C "$WORK/fmt" rev-parse --show-object-format)
[ "$f" = sha256 ] || probe_error "the setting has no effect on this git: git init made a '$f' repo"
okrun() { [ "$1" -eq 0 ] && grep -q 'Passed' "$WORK/last.out" && echo 1 || echo 0; }
for pin in sha tag; do
  cd "$WORK/r-$pin" && run "$P" run --all-files; rc=$?
  check "pre-commit run with hooks repo pinned by $pin" $(okrun $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
done
if [ "$MODE" = default-object-format ]; then
  unset GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0
  cd "$WORK/r-mixed" && run "$P" run --all-files; rc=$?
  check "setting removed again: the cached SHA-256 hooks repo works next to a SHA-1 hooks repo" $([ $rc -eq 0 ] && [ "$(grep -c Passed "$WORK/last.out")" = 2 ] && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline)" 0
  export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=init.defaultObjectFormat GIT_CONFIG_VALUE_0=sha256
fi
export PRE_COMMIT_HOME="$WORK/pch-sha1"
cd "$WORK/r-sha1" && run "$P" run --all-files; rc=$?
check "same setting: a SHA-1 hooks repo still works (pre-commit/pre-commit-hooks)" $(okrun $rc) "exit $rc $( [ $rc -ne 0 ] && errline); it works without the setting" 0
finish
