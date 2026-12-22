#!/usr/bin/env bash
# tool/husky-lint-staged — Husky (latest) pre-commit hook running lint-staged (latest) in a SHA-256 repo.
. "$(dirname "$0")/lib.sh"
NAME="Husky + lint-staged"; KIND=tool; CATEGORY="Git hooks"; HOMEPAGE="https://typicode.github.io/husky/"
QNIGHY="categories/local-tools/husky.md"
TESTED="In a fresh clone of the SHA-256 pkg repo, installs Husky and lint-staged, adds a pre-commit hook running lint-staged with a file-rewriting task, commits, and checks the hook ran and the commit landed."
cli_clone "$WORK/cli"; cd "$WORK/cli"
export npm_config_cache="$WORK/npmcache" npm_config_audit=false npm_config_fund=false
run npm install --save-dev husky lint-staged || probe_error "npm install husky lint-staged failed: $(errline)"
SUBJECT_VERSION="husky $(node -p "require('./node_modules/husky/package.json').version") / lint-staged $(node -p "require('lint-staged/package.json').version")"
run npx husky init || probe_error "husky init failed: $(errline)"
echo 'npx lint-staged' > .husky/pre-commit
node -e 'const p=require("./package.json");p["lint-staged"]={"*.txt":"node -e \"for (const f of process.argv.slice(1)) require(\x27fs\x27).appendFileSync(f, \x27linted\\n\x27)\""};require("fs").writeFileSync("package.json",JSON.stringify(p,null,2))'
echo probe > probe.txt; git add -A
run git commit -m "probe commit through husky + lint-staged"; rc=$?
h=$(git rev-parse HEAD)
check "git commit through the Husky hook" $([ $rc -eq 0 ] && is_hex64 "$h" && [ "$h" != "$EXPECT_HEAD" ] && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline), HEAD $(short "$h")"
check "lint-staged rewrote the staged file inside the commit" $(git show HEAD:probe.txt 2>/dev/null | grep -q linted && echo 1 || echo 0) "$(git show HEAD:probe.txt 2>/dev/null | tr '\n' ' ')"
check "working tree clean after lint-staged" $([ -z "$(git status --porcelain)" ] && echo 1 || echo 0) "$(git status --porcelain | head -3 | tr '\n' ' ')" 0
finish
