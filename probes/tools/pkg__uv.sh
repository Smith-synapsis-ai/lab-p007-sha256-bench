#!/usr/bin/env bash
# pkg/uv — uv pip install git+… and uv add --rev / --tag in a scratch project.
. "$(dirname "$0")/lib.sh"
NAME="uv"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://github.com/astral-sh/uv"
QNIGHY="categories/packaging/uv.md"
TESTED="Installs the Python fixture from the SHA-256 pkg repo with the latest uv (uv pip install @<sha>, uv add --rev <sha>, uv add --tag v0.1.0) and checks uv.lock records the 64-char commit."
[ "${GITHUB_ACTIONS:-}" = true ] && { curl -LsSf https://astral.sh/uv/install.sh | sh >/dev/null 2>&1; }
export PATH="$HOME/.local/bin:$PATH"; command -v uv >/dev/null || probe_error "could not install uv"
SUBJECT_VERSION=$(uv --version | awk '{print $2}')
export UV_CACHE_DIR="$WORK/cache"
cd "$WORK" && uv venv -q v >/dev/null 2>&1
run uv pip install --python v/bin/python "smith-lab-sha256-fixture @ git+$PKG_URL@$PIN_SHA"; rc=$?
check "uv pip install pinned by 64-char commit" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
mkdir -p "$WORK/p1" && cd "$WORK/p1" && uv init -q --name probe --no-workspace >/dev/null 2>&1
run uv add "git+$PKG_URL" --rev "$PIN_SHA"; rc=$?
check "uv add --rev <64-char sha>" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then l=$(grep -o "lab-p007-sha256-pkg[^\"]*" uv.lock | head -1); check "uv.lock records the 64-char commit" $(grep -q "#$PIN_SHA\"" uv.lock && echo 1 || echo 0) "$l" 0; fi
mkdir -p "$WORK/p2" && cd "$WORK/p2" && uv init -q --name probe2 --no-workspace >/dev/null 2>&1
run uv add "git+$PKG_URL" --tag "$TAG"; rc=$?
check "uv add --tag $TAG" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then l=$(grep -o "lab-p007-sha256-pkg[^\"]*" uv.lock | head -1); check "uv.lock pins the tag to the 64-char tagged commit" $(grep -q "#$TAG_SHA\"" uv.lock && echo 1 || echo 0) "$l" 0; fi
finish
