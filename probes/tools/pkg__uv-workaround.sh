#!/usr/bin/env bash
# Workaround probes for uv's "fatal: mismatched algorithms: client sha1; server sha256" (see pkg/uv).
# Called by pkg__uv-git-default-hash.sh (WORKAROUND=git-default-hash) and
# pkg__uv-sha256-cache-db.sh (WORKAROUND=sha256-cache-db). Smith Lab, LAB-P007.
. "$(dirname "$0")/lib.sh"
MODE="${WORKAROUND:?}"
KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://github.com/astral-sh/uv"
QNIGHY="categories/packaging/uv.md"
# A SHA-1 git dependency, to see whether the workaround breaks ordinary git dependencies.
SHA1_URL="https://github.com/pypa/sampleproject"; SHA1_REV="621e4974ca25ce531773def586ba3ed8e736b3fc"
if [ "$MODE" = git-default-hash ]; then
  NAME="uv (workaround: GIT_DEFAULT_HASH=sha256)"
  TESTED="Sets GIT_DEFAULT_HASH=sha256 in uv's environment, then installs the Python fixture from the SHA-256 pkg repo with the latest uv (uv pip install @<64-char sha>, uv add --tag v0.1.0) and, with the same setting, a SHA-1 git dependency (pypa/sampleproject @ a 40-char commit)."
else
  NAME="uv (workaround: pre-created SHA-256 cache repo)"
  TESTED="Lets the latest uv create its git cache repo (git-v<N>/db/<hash>) for the SHA-256 pkg repo, replaces it with an empty repo made by git init --object-format=sha256, then reruns uv pip install @<64-char sha> and uv add --tag v0.1.0 with the same cache; also installs a SHA-1 git dependency (pypa/sampleproject) with that cache."
fi
[ "${GITHUB_ACTIONS:-}" = true ] && { curl -LsSf https://astral.sh/uv/install.sh | sh >/dev/null 2>&1; }
export PATH="${UV_DIR:-$HOME/.local/bin}:$PATH"; command -v uv >/dev/null || probe_error "could not install uv"
SUBJECT_VERSION=$(uv --version | awk '{print $2}')
export UV_CACHE_DIR="$WORK/cache"
cd "$WORK" && uv venv -q v >/dev/null 2>&1 || probe_error "uv venv failed"
INSTALL_SHA=(uv pip install --python "$WORK/v/bin/python" --reinstall "smith-lab-sha256-fixture @ git+$PKG_URL@$PIN_SHA")

dbfmt() {  # object formats of uv's git cache repos
  local out="" r
  for r in "$UV_CACHE_DIR"/git-v*/db/*; do [ -d "$r" ] && out="$out$(basename "$r")=$(git -C "$r" rev-parse --show-object-format 2>/dev/null || echo '?') "; done
  printf '%s' "${out:-none}"
}

# Control: the SHA-1 dependency installs without any workaround (own cache and target).
INSTALL_SHA1=(uv pip install --python "$WORK/v/bin/python" "sampleproject @ git+$SHA1_URL@$SHA1_REV")
UV_CACHE_DIR="$WORK/cache-control" run "${INSTALL_SHA1[@]}" --target "$WORK/control"
[ $? -eq 0 ] || probe_error "control failed: the SHA-1 git dependency does not install even without the workaround: $(errline)"

if [ "$MODE" = git-default-hash ]; then
  export GIT_DEFAULT_HASH=sha256
else
  # Run once without any workaround so uv creates its cache repo, then swap in a SHA-256 one.
  run "${INSTALL_SHA[@]}"; rc0=$?
  dbs=$(ls -d "$UV_CACHE_DIR"/git-v*/db/* 2>/dev/null)
  [ -n "$dbs" ] || probe_error "uv created no git-v*/db cache repo on the first run (exit $rc0), so there is nothing to pre-create: $(errline)"
  for r in $dbs; do
    bare=$([ -d "$r/.git" ] && echo "" || echo "--bare")
    rm -rf "$r" && git init -q $bare --object-format=sha256 "$r" || probe_error "git init --object-format=sha256 failed"
    echo "re-created $r as SHA-256 ($([ -n "$bare" ] && echo bare || echo non-bare)), first run exit $rc0" | tee -a "$LOG"
  done
fi

run "${INSTALL_SHA[@]}"; rc=$?
check "uv pip install pinned by 64-char commit" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline); cache repos afterwards: $(dbfmt)"
if [ $rc -eq 0 ]; then
  v=$("$WORK/v/bin/python" -c 'import importlib.metadata as m, json; d=json.loads(m.distribution("smith-lab-sha256-fixture").read_text("direct_url.json")); print(d["vcs_info"]["commit_id"])' 2>&1)
  check "direct_url.json records the 64-char commit" $([ "$v" = "$PIN_SHA" ] && echo 1 || echo 0) "commit_id $v" 0
fi
mkdir -p "$WORK/p2" && cd "$WORK/p2" && uv init -q --name probe2 --no-workspace >/dev/null 2>&1
run uv add "git+$PKG_URL" --tag "$TAG"; rc=$?
check "uv add --tag $TAG" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then l=$(grep -o "lab-p007-sha256-pkg[^\"]*" uv.lock | head -1); check "uv.lock pins the tag to the 64-char tagged commit" $(grep -q "#$TAG_SHA\"" uv.lock && echo 1 || echo 0) "$l" 0; fi
cd "$WORK"
run "${INSTALL_SHA1[@]}"; rc=$?
check "same setup: a SHA-1 git dependency still installs (pypa/sampleproject)" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline); it installs without the workaround; cache repos afterwards: $(dbfmt)" 0
finish
