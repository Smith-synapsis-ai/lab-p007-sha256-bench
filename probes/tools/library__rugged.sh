#!/usr/bin/env bash
# library/rugged — Rugged gem (latest, builds its vendored libgit2).
. "$(dirname "$0")/lib.sh"
NAME="Rugged (libgit2)"; KIND=library; CATEGORY="Git bindings"; HOMEPAGE="https://github.com/libgit2/rugged"
QNIGHY="categories/bindings/rugged.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with the latest Rugged gem, reads HEAD and walks the log, then clone_at over HTTPS."
cli_clone "$WORK/cli"
command -v gem >/dev/null || probe_error "Ruby not installed on the runner"
export GEM_HOME="$WORK/gems" PATH="$WORK/gems/bin:$PATH"
run gem install --no-document rugged || probe_error "gem install rugged failed: $(errline)"
SUBJECT_VERSION=$(ruby -e 'require "rugged"; print Rugged::Version, " (libgit2 ", Rugged.libgit2_version.join("."), ")"')
run_prog ruby "$PROBES_DIR/rb/rugged_probe.rb" "$WORK/cli" "$PKG_URL" "$WORK/rclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
