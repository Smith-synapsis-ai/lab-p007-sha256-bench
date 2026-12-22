#!/usr/bin/env bash
# pkg/pip — pip install git+https://…@<64-char sha> and @v0.1.0.
. "$(dirname "$0")/lib.sh"
NAME="pip"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://pip.pypa.io/"
QNIGHY="categories/packaging/pip.md"
TESTED="pip-installs the Python fixture from the SHA-256 pkg repo pinned by 64-char commit and by tag v0.1.0, and checks direct_url.json commit_id and the setuptools-scm version."
python3 -m venv "$WORK/v" && "$WORK/v/bin/pip" -q install -U pip >/dev/null 2>&1 || probe_error "venv/pip setup failed"
SUBJECT_VERSION=$("$WORK/v/bin/pip" --version | awk '{print $2}')
du() { "$WORK/v/bin/python" -c 'import json,importlib.metadata as m;d=m.distribution("smith-lab-sha256-fixture");j=json.loads(d.read_text("direct_url.json"));print(j["vcs_info"].get("commit_id",""), d.version)'; }
run "$WORK/v/bin/pip" install "git+$PKG_URL@$PIN_SHA"; rc=$?
check "install pinned by 64-char commit" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then read c v < <(du); check "direct_url.json records the 64-char commit" $([ "$c" = "$PIN_SHA" ] && echo 1 || echo 0) "commit_id $c" 0
  check "version from setuptools-scm carries the commit prefix" $([[ "$v" == 0.1.1.dev1+g${PIN_SHA:0:7}* ]] && echo 1 || echo 0) "version $v" 0; fi
"$WORK/v/bin/pip" -q uninstall -y smith-lab-sha256-fixture >/dev/null 2>&1
run "$WORK/v/bin/pip" install "git+$PKG_URL@$TAG"; rc=$?
check "install pinned by tag $TAG" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then read c v < <(du); check "tag install resolves to the tagged commit, version 0.1.0" $([ "$c" = "$TAG_SHA" ] && [ "$v" = 0.1.0 ] && echo 1 || echo 0) "commit_id $(short "$c"), version $v" 0; fi
finish
