#!/usr/bin/env bash
# pkg/poetry — poetry add git+…#<sha> and #v0.1.0 (default git client: Dulwich).
. "$(dirname "$0")/lib.sh"
NAME="Poetry"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://python-poetry.org/"
QNIGHY="categories/packaging/poetry.md"
TESTED="Adds the Python fixture from the SHA-256 pkg repo to a scratch Poetry project pinned by 64-char commit and by tag v0.1.0 and checks poetry.lock resolved_reference."
python3 -m venv "$WORK/pv" && "$WORK/pv/bin/pip" -q install -U pip poetry >/dev/null 2>&1 || probe_error "pip install poetry failed"
P="$WORK/pv/bin/poetry"; SUBJECT_VERSION=$("$P" --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
export POETRY_CACHE_DIR="$WORK/pc" POETRY_VIRTUALENVS_IN_PROJECT=true
for pin in sha tag; do
  ref=$PIN_SHA; want=$PIN_SHA; [ $pin = tag ] && ref=$TAG && want=$TAG_SHA
  d="$WORK/proj-$pin"; mkdir -p "$d" && cd "$d"
  "$P" init -n --name "probe-$pin" --python ">=3.9" >/dev/null 2>&1
  run "$P" add "git+$PKG_URL#$ref"; rc=$?
  check "poetry add pinned by $pin" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then r=$(sed -n 's/^resolved_reference = "\(.*\)"/\1/p' poetry.lock); check "poetry.lock resolved_reference is the 64-char commit ($pin)" $([ "$r" = "$want" ] && echo 1 || echo 0) "resolved_reference $r" 0; fi
done
finish
