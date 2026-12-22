#!/usr/bin/env bash
# pkg/yarn-berry — Yarn 4.x (latest @yarnpkg/cli-dist) add …#commit=<sha> and #tag=v0.1.0.
. "$(dirname "$0")/lib.sh"
NAME="Yarn Berry (4.x)"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://yarnpkg.com/"
QNIGHY="categories/packaging/yarn.md"
TESTED="Adds the npm fixture from the SHA-256 pkg repo with the latest Yarn 4 pinned by #commit=<64-char sha> and #tag=v0.1.0, and checks yarn.lock records the 64-char commit."
export npm_config_cache="$WORK/npmcache" YARN_ENABLE_TELEMETRY=0 YARN_ENABLE_IMMUTABLE_INSTALLS=false YARN_NODE_LINKER=node-modules YARN_GLOBAL_FOLDER="$WORK/yglobal" YARN_ENABLE_GLOBAL_CACHE=false
V=$(npm view @yarnpkg/cli-dist version 2>/dev/null) || probe_error "could not read the Yarn 4 version"
Y="npx -y -p @yarnpkg/cli-dist@$V yarn"
SUBJECT_VERSION="$V"
for pin in sha tag; do
  d="$WORK/p-$pin"; mkdir -p "$d" && cd "$d" && echo '{"name":"probe","version":"1.0.0","private":true}' > package.json && touch yarn.lock && printf "approvedGitRepositories:\n  - \"**\"\n" > .yarnrc.yml
  ref="commit=$PIN_SHA"; want=$PIN_SHA; [ $pin = tag ] && ref="tag=$TAG" && want=$TAG_SHA
  run $Y add "smith-lab-sha256-fixture@git+$PKG_URL#$ref"; rc=$?
  check "yarn add pinned by $pin" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    l=$(grep -m1 -E 'resolution' yarn.lock | sed 's/^ *//')
    check "yarn.lock records the 64-char commit ($pin)" $(grep -q "commit=$want" yarn.lock && echo 1 || echo 0) "$l" 0
  fi
done
finish
