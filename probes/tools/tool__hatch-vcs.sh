#!/usr/bin/env bash
# tool/hatch-vcs — hatchling + hatch-vcs wheel build in a SHA-256 repo.
. "$(dirname "$0")/lib.sh"
NAME="hatch-vcs"; KIND=tool; CATEGORY="Build and release tools"; HOMEPAGE="https://github.com/ofek/hatch-vcs"
QNIGHY=""
TESTED="Builds a wheel of a tiny hatchling + hatch-vcs project in a new SHA-256 repo (tag v1.0.0, then one more commit) and checks the wheel version carries the commit prefix."
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip build hatchling hatch-vcs >/dev/null 2>&1 || probe_error "pip install hatch-vcs failed"
SUBJECT_VERSION=$("$WORK/v/bin/python" -c 'import importlib.metadata as m; print("hatch-vcs", m.version("hatch-vcs"), "/ hatchling", m.version("hatchling"))')
d="$WORK/h"; git init -q --object-format=sha256 "$d" && cd "$d"
mkdir -p src/hprobe && echo 'X = 1' > src/hprobe/__init__.py
printf '[build-system]\nrequires = ["hatchling", "hatch-vcs"]\nbuild-backend = "hatchling.build"\n[project]\nname = "hprobe"\ndynamic = ["version"]\n[tool.hatch.version]\nsource = "vcs"\n' > pyproject.toml
git add . && git commit -qm one && git tag -a v1.0.0 -m v1.0.0 && echo 'Y = 2' >> src/hprobe/__init__.py && git commit -qam two
h=$(git rev-parse HEAD)
run "$WORK/v/bin/python" -m build --wheel --no-isolation -o dist .; rc=$?
w=$(ls dist/*.whl 2>/dev/null | head -1)
check "wheel builds" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
check "wheel version is 1.0.1.dev1+g<prefix of the 64-char HEAD>" $([[ "$(basename "$w")" == hprobe-1.0.1.dev1+g${h:0:7}*-py* ]] && echo 1 || echo 0) "$(basename "$w") (HEAD $(short "$h"))"
finish
