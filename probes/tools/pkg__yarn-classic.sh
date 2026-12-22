#!/usr/bin/env bash
# pkg/yarn-classic — Yarn 1.x add git+https://…#<sha> and #v0.1.0.
. "$(dirname "$0")/lib.sh"
NAME="Yarn Classic (1.x)"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://classic.yarnpkg.com/"
QNIGHY="categories/packaging/yarn.md"
TESTED="Adds the npm fixture from the SHA-256 pkg repo with yarn@1 pinned by 64-char commit and by tag v0.1.0, and checks yarn.lock records the 64-char commit."
Y="npx -y yarn@1"
export npm_config_cache="$WORK/npmcache" YARN_CACHE_FOLDER="$WORK/ycache"
SUBJECT_VERSION=$($Y --version 2>/dev/null) || probe_error "could not run yarn@1"
for pin in sha tag; do
  d="$WORK/p-$pin"; mkdir -p "$d" && cd "$d" && echo '{"name":"probe","version":"1.0.0","private":true}' > package.json
  ref=$PIN_SHA; want=$PIN_SHA; [ $pin = tag ] && ref=$TAG && want=$TAG_SHA
  run $Y add --non-interactive "git+$PKG_URL#$ref"; rc=$?
  check "yarn add pinned by $pin" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    l=$(grep -m1 -E 'resolved' yarn.lock | sed 's/^ *//')
    check "yarn.lock records the 64-char commit ($pin)" $(grep -q "#$want\"" yarn.lock && echo 1 || echo 0) "$l" 0
  fi
done
finish
