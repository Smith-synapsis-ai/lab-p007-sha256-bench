#!/usr/bin/env bash
# pkg/pnpm-frozen-reinstall — a lockfile made from the SHA-256 repo (tag pin) reinstalls from an empty store.
. "$(dirname "$0")/lib.sh"
NAME="pnpm (frozen reinstall, empty store)"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://pnpm.io/"
QNIGHY="categories/packaging/pnpm.md"
TESTED="Adds the npm fixture from the SHA-256 pkg repo with pnpm@latest pinned by tag v0.1.0, deletes node_modules, runs pnpm install --frozen-lockfile with an empty --store-dir and --cache-dir, and checks the lockfile is unchanged and the installed files equal the files at v0.1.0 (README.md differs between v0.1.0 and main)."
PN="npx -y pnpm@latest"
export npm_config_cache="$WORK/npmcache" PNPM_HOME="$WORK/pnpm-home"
SUBJECT_VERSION=$($PN --version 2>/dev/null) || probe_error "could not run pnpm@latest"
python3 -m venv "$WORK/pyv" && "$WORK/pyv/bin/pip" -q install pyyaml >/dev/null 2>&1 || probe_error "could not install PyYAML to read pnpm-lock.yaml"
cli_clone "$WORK/ref"
d="$WORK/p"; mkdir -p "$d" && cd "$d" && echo '{"name":"probe","version":"1.0.0","private":true}' > package.json
run $PN add "github:$PKG_SLUG#$TAG" --store-dir "$WORK/store-1" --cache-dir "$WORK/cache-1"; rc=$?
[ $rc -eq 0 ] || probe_error "the first pnpm add (tag pin) failed, so there is no lockfile to reinstall from (pkg/pnpm tests that step): $(errline)"
run_prog "$WORK/pyv/bin/python" "$PROBES_DIR/py/pnpm_lock.py" pnpm-lock.yaml smith-lab-sha256-fixture "$TAG_SHA" "tag" 1
lock_before=$(shasum -a 256 pnpm-lock.yaml | cut -d' ' -f1)
rm -rf node_modules
mkdir -p "$WORK/store-2" "$WORK/cache-2"
n0=$(find "$WORK/store-2" "$WORK/cache-2" -type f | wc -l | tr -d ' ')
run $PN install --frozen-lockfile --store-dir "$WORK/store-2" --cache-dir "$WORK/cache-2"; rc=$?
check "pnpm install --frozen-lockfile from an empty store" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
n1=$(find "$WORK/store-2" -type f | wc -l | tr -d ' ')
check "the package was fetched again into the empty store" $([ "$n0" = 0 ] && [ "$n1" -gt 0 ] && echo 1 || echo 0) "store files before $n0, after $n1" 0
lock_after=$(shasum -a 256 pnpm-lock.yaml | cut -d' ' -f1)
check "pnpm-lock.yaml unchanged by the reinstall" $([ "$lock_before" = "$lock_after" ] && echo 1 || echo 0) "sha256 $(short "$lock_before") → $(short "$lock_after")" 0
if [ $rc -eq 0 ]; then
  m="node_modules/smith-lab-sha256-fixture"; same=1; det=""
  for f in package.json index.js README.md; do
    a=$(shasum -a 256 < "$m/$f" 2>/dev/null | cut -d' ' -f1); b=$(git -C "$WORK/ref" show "$TAG:$f" | shasum -a 256 | cut -d' ' -f1)
    [ -n "$a" ] && [ "$a" = "$b" ] || same=0; det="$det$f $( [ "$a" = "$b" ] && echo '= v0.1.0' || echo "differs (installed $(short "$a"), v0.1.0 $(short "$b"))"); "
  done
  rm_main=$(git -C "$WORK/ref" show "main:README.md" | shasum -a 256 | cut -d' ' -f1); rm_inst=$(shasum -a 256 < "$m/README.md" 2>/dev/null | cut -d' ' -f1)
  det="${det}README.md $( [ "$rm_inst" = "$rm_main" ] && echo 'equals main' || echo 'is not the main version')"
  check "installed files equal the files at $TAG" $same "$det"
fi
finish
