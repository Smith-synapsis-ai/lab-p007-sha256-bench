#!/usr/bin/env bash
# library/dulwich — pure-Python Git implementation.
. "$(dirname "$0")/lib.sh"
NAME="Dulwich"; KIND=library; CATEGORY="Git implementations"; HOMEPAGE="https://github.com/jelmer/dulwich"
QNIGHY="categories/core/dulwich.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with Dulwich, reads HEAD, walks the log, reads a blob, then clones the repo over HTTPS with dulwich.porcelain.clone and commits."
cli_clone "$WORK/cli"
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip dulwich >/dev/null 2>&1 || probe_error "pip install dulwich failed"
SUBJECT_VERSION=$("$WORK/v/bin/python" -c 'import dulwich; print(".".join(map(str, dulwich.__version__)))')
run_prog "$WORK/v/bin/python" "$PROBES_DIR/py/dulwich_probe.py" "$WORK/cli" "$PKG_URL" "$WORK/dclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
