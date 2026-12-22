#!/usr/bin/env bash
# library/pygit2 — libgit2 through the latest pygit2 wheel.
. "$(dirname "$0")/lib.sh"
NAME="pygit2 (libgit2)"; KIND=library; CATEGORY="Git bindings"; HOMEPAGE="https://github.com/libgit2/pygit2"
QNIGHY="categories/bindings/pygit2.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with the latest pygit2 wheel (bundled libgit2), checks HEAD, walks the log, reads a blob, then clone_repository over HTTPS and a commit."
cli_clone "$WORK/cli"
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip pygit2 >/dev/null 2>&1 || probe_error "pip install pygit2 failed"
SUBJECT_VERSION=$("$WORK/v/bin/python" -c 'import pygit2; print(f"{pygit2.__version__} (libgit2 {pygit2.LIBGIT2_VERSION})")')
run_prog "$WORK/v/bin/python" "$PROBES_DIR/py/pygit2_probe.py" "$WORK/cli" "$PKG_URL" "$WORK/pclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
