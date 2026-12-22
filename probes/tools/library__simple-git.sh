#!/usr/bin/env bash
# library/simple-git — npm package.
. "$(dirname "$0")/lib.sh"
KIND=library; CATEGORY="Git implementations"; HOMEPAGE="https://www.npmjs.com/package/simple-git"
cli_clone "$WORK/cli"
export NODE_DEPS="$WORK/deps"; mkdir -p "$NODE_DEPS"
(cd "$NODE_DEPS" && npm init -y >/dev/null && npm install --no-audit --no-fund simple-git >/dev/null 2>&1) || probe_error "npm install simple-git failed"
SUBJECT_VERSION=$(node -p "require('$NODE_DEPS/node_modules/simple-git/package.json').version")
NAME="simple-git"; CATEGORY="Git bindings"; QNIGHY=""
TESTED="Runs simple-git revparse, log, branch, clone and commit against the SHA-256 pkg repo and checks the parsed 64-hex hashes."
run_prog node "$PROBES_DIR/js/simple_git_probe.js" "$WORK/cli" "$PKG_URL" "$WORK/sclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
