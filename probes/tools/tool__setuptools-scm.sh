#!/usr/bin/env bash
# tool/setuptools-scm — version from a SHA-256 checkout.
. "$(dirname "$0")/lib.sh"
NAME="setuptools-scm"; KIND=tool; CATEGORY="Build and release tools"; HOMEPAGE="https://github.com/pypa/setuptools-scm"
QNIGHY=""
TESTED="Computes the version of a fresh clone of the SHA-256 pkg repo with setuptools-scm (latest) at main and at tag v0.1.0, and checks the local part carries the right commit prefix."
cli_clone "$WORK/cli"
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip setuptools-scm >/dev/null 2>&1 || probe_error "pip install setuptools-scm failed"
SUBJECT_VERSION=$("$WORK/v/bin/python" -c 'import importlib.metadata as m; print(m.version("setuptools-scm"))')
cd "$WORK/cli"
run "$WORK/v/bin/python" -m setuptools_scm; v=$(tail -1 "$WORK/last.out")
check "version at main is 0.1.1.dev1+g<prefix of the 64-char HEAD>" $([[ "$v" == 0.1.1.dev1+g${EXPECT_HEAD:0:7}* ]] && echo 1 || echo 0) "version $v (HEAD $(short "$EXPECT_HEAD"))"
git checkout -q "$TAG"; run "$WORK/v/bin/python" -m setuptools_scm; v=$(tail -1 "$WORK/last.out")
check "version at tag is 0.1.0" $([ "$v" = 0.1.0 ] && echo 1 || echo 0) "version $v"
git checkout -q main; echo dirty >> README.md; run "$WORK/v/bin/python" -m setuptools_scm; v=$(tail -1 "$WORK/last.out")
check "dirty tree version carries the commit prefix and a date" $([[ "$v" == 0.1.1.dev1+g${EXPECT_HEAD:0:7}*.d* ]] && echo 1 || echo 0) "version $v" 0
finish
