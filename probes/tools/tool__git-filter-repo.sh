#!/usr/bin/env bash
# tool/git-filter-repo — rewrite history of a fresh SHA-256 clone.
. "$(dirname "$0")/lib.sh"
NAME="git-filter-repo"; KIND=tool; CATEGORY="Build and release tools"; HOMEPAGE="https://github.com/newren/git-filter-repo"
QNIGHY=""
TESTED="Runs git-filter-repo (latest) on a fresh clone of the SHA-256 pkg repo to drop one file from all history, then checks the result is still SHA-256, rewritten, fsck-clean and has the tag."
cli_clone "$WORK/cli"
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip git-filter-repo >/dev/null 2>&1 || probe_error "pip install git-filter-repo failed"
SUBJECT_VERSION=$("$WORK/v/bin/python" -c 'import importlib.metadata as m; print(m.version("git-filter-repo"))')
cd "$WORK/cli"
run "$WORK/v/bin/git-filter-repo" --invert-paths --path LICENSE; rc=$?
check "git filter-repo --invert-paths --path LICENSE" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then
  h=$(git rev-parse HEAD); f=$(git rev-parse --show-object-format)
  check "history rewritten, still sha256" $(is_hex64 "$h" && [ "$f" = sha256 ] && [ "$h" != "$EXPECT_HEAD" ] && ! git cat-file -e HEAD:LICENSE 2>/dev/null && echo 1 || echo 0) "HEAD $(short "$h"), format $f"
  git fsck --strict >/dev/null 2>&1; check "git fsck --strict" $(okc $?) "" 0
  git rev-parse -q --verify "$TAG^{commit}" >/dev/null; check "tag $TAG rewritten and kept" $(okc $?) "" 0
  check "commit-map uses 64-char IDs" $(awk 'NR>1{print length($1), length($2)}' .git/filter-repo/commit-map | grep -qv '^64 64$' && echo 0 || echo 1) "$(sed -n 2p .git/filter-repo/commit-map | cut -c1-40)…" 0
fi
finish
