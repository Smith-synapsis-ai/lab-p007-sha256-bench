#!/usr/bin/env bash
# pkg/pnpm — pnpm add git+https://…#<sha> and github:…#v0.1.0 (pnpm@latest).
. "$(dirname "$0")/lib.sh"
NAME="pnpm"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://pnpm.io/"
QNIGHY="categories/packaging/pnpm.md"
TESTED="Adds the npm fixture from the SHA-256 pkg repo with pnpm@latest pinned by 64-char commit and by tag v0.1.0, and parses pnpm-lock.yaml (YAML, not a text search) to check each pin resolves to its 64-char commit (the tag to v0.1.0's commit 343ed2e8…f6f1)."
PN="npx -y pnpm@latest"
export npm_config_cache="$WORK/npmcache" PNPM_HOME="$WORK/pnpm-home" npm_config_store_dir="$WORK/pnpm-store"
SUBJECT_VERSION=$($PN --version 2>/dev/null) || probe_error "could not run pnpm@latest"
python3 -m venv "$WORK/pyv" && "$WORK/pyv/bin/pip" -q install pyyaml >/dev/null 2>&1 || probe_error "could not install PyYAML to read pnpm-lock.yaml"
for pin in sha tag; do
  d="$WORK/p-$pin"; mkdir -p "$d" && cd "$d" && echo '{"name":"probe","version":"1.0.0","private":true}' > package.json
  if [ $pin = sha ]; then spec="git+$PKG_URL#$PIN_SHA"; want=$PIN_SHA; else spec="github:$PKG_SLUG#$TAG"; want=$TAG_SHA; fi
  run $PN add "$spec"; rc=$?
  check "pnpm add pinned by $pin" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    run_prog "$WORK/pyv/bin/python" "$PROBES_DIR/py/pnpm_lock.py" pnpm-lock.yaml smith-lab-sha256-fixture "$want" "$pin" 0
    check "installed files are present ($pin)" $(node -e "process.exit(require('smith-lab-sha256-fixture').hello().includes('SHA-256')?0:1)" && echo 1 || echo 0) "" 0
  fi
done
finish
