#!/usr/bin/env bash
# library/isomorphic-git — npm package.
. "$(dirname "$0")/lib.sh"
KIND=library; CATEGORY="Git implementations"; HOMEPAGE="https://www.npmjs.com/package/isomorphic-git"
cli_clone "$WORK/cli"
export NODE_DEPS="$WORK/deps"; mkdir -p "$NODE_DEPS"
(cd "$NODE_DEPS" && npm init -y >/dev/null && npm install --no-audit --no-fund isomorphic-git >/dev/null 2>&1) || probe_error "npm install isomorphic-git failed"
SUBJECT_VERSION=$(node -p "require('$NODE_DEPS/node_modules/isomorphic-git/package.json').version")
NAME="isomorphic-git"; QNIGHY="categories/core/isomorphic-git.md"
TESTED="Resolves HEAD, walks the log and reads a blob in a git-CLI clone of the SHA-256 pkg repo with isomorphic-git, then clones it over HTTPS and commits."
run_prog node "$PROBES_DIR/js/isomorphic_git_probe.js" "$WORK/cli" "$PKG_URL" "$WORK/iclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
