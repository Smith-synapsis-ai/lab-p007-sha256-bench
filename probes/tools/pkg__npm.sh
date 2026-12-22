#!/usr/bin/env bash
# pkg/npm — npm install git+https://…#<sha> and github:…#v0.1.0 (npm@latest).
. "$(dirname "$0")/lib.sh"
NAME="npm CLI"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://github.com/npm/cli"
QNIGHY="categories/packaging/npm.md"
TESTED="Installs the npm fixture from the SHA-256 pkg repo with npm@latest pinned by git+https://…#<64-char sha> and by github:…#v0.1.0, and checks package-lock.json resolved URLs and the installed files."
NPM="npx -y npm@latest"
# npm 12 refuses git dependencies unless allowed (EALLOWGIT); allow them, as a user would.
export npm_config_allow_git=all npm_config_cache="$WORK/npmcache" npm_config_audit=false npm_config_fund=false npm_config_update_notifier=false
SUBJECT_VERSION=$($NPM --version 2>/dev/null) || probe_error "could not run npm@latest"
for pin in sha tag; do
  d="$WORK/p-$pin"; mkdir -p "$d" && cd "$d" && echo '{"name":"probe","version":"1.0.0","private":true}' > package.json
  if [ $pin = sha ]; then spec="git+$PKG_URL#$PIN_SHA"; want=$PIN_SHA; else spec="github:$PKG_SLUG#$TAG"; want=$TAG_SHA; fi
  run $NPM install "$spec"; rc=$?
  check "npm install pinned by $pin ($spec)" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    r=$(node -p "require('./package-lock.json').packages['node_modules/smith-lab-sha256-fixture'].resolved")
    check "package-lock resolved URL carries the 64-char commit ($pin)" $([[ "$r" == *"#$want" ]] && echo 1 || echo 0) "resolved $r" 0
    check "installed files are present ($pin)" $(node -e "process.exit(require('smith-lab-sha256-fixture').hello().includes('SHA-256')?0:1)" && echo 1 || echo 0) "" 0
  fi
done
finish
