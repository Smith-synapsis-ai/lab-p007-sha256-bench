#!/usr/bin/env bash
# pkg/pnpm — pnpm add git+https://…#<sha> and github:…#v0.1.0 (pnpm@latest).
. "$(dirname "$0")/lib.sh"
NAME="pnpm"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://pnpm.io/"
QNIGHY="categories/packaging/pnpm.md"
TESTED="Adds the npm fixture from the SHA-256 pkg repo with pnpm@latest pinned by 64-char commit and by tag v0.1.0, and checks pnpm-lock.yaml records the 64-char commit."
PN="npx -y pnpm@latest"
export npm_config_cache="$WORK/npmcache" PNPM_HOME="$WORK/pnpm-home" npm_config_store_dir="$WORK/pnpm-store"
SUBJECT_VERSION=$($PN --version 2>/dev/null) || probe_error "could not run pnpm@latest"
for pin in sha tag; do
  d="$WORK/p-$pin"; mkdir -p "$d" && cd "$d" && echo '{"name":"probe","version":"1.0.0","private":true}' > package.json
  if [ $pin = sha ]; then spec="git+$PKG_URL#$PIN_SHA"; want=$PIN_SHA; else spec="github:$PKG_SLUG#$TAG"; want=$TAG_SHA; fi
  run $PN add "$spec"; rc=$?
  check "pnpm add pinned by $pin" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    l=$(grep -m1 -oE "(codeload|lab-p007-sha256-pkg)[^ ']*" pnpm-lock.yaml)
    check "pnpm-lock.yaml records the 64-char commit ($pin)" $(grep -q "$want" pnpm-lock.yaml && echo 1 || echo 0) "$l" 0
    check "installed files are present ($pin)" $(node -e "process.exit(require('smith-lab-sha256-fixture').hello().includes('SHA-256')?0:1)" && echo 1 || echo 0) "" 0
  fi
done
finish
