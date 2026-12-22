#!/usr/bin/env bash
# library/gitpython — GitPython (wraps the git CLI, writes the index itself).
. "$(dirname "$0")/lib.sh"
NAME="GitPython"; KIND=library; CATEGORY="Git bindings"; HOMEPAGE="https://github.com/gitpython-developers/GitPython"
QNIGHY="categories/bindings/gitpython.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with GitPython, checks HEAD, iter_commits, a blob and the tag, then clone_from over HTTPS, index.commit and fsck."
cli_clone "$WORK/cli"
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip GitPython >/dev/null 2>&1 || probe_error "pip install GitPython failed"
SUBJECT_VERSION=$("$WORK/v/bin/python" -c 'import git; print(git.__version__)')
run_prog "$WORK/v/bin/python" "$PROBES_DIR/py/gitpython_probe.py" "$WORK/cli" "$PKG_URL" "$WORK/gclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
