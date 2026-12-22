#!/usr/bin/env bash
# library/git2-rs — the git2 crate (latest, default features, vendored libgit2 via libgit2-sys).
. "$(dirname "$0")/lib.sh"
NAME="git2-rs (libgit2)"; KIND=library; CATEGORY="Git bindings"; HOMEPAGE="https://github.com/rust-lang/git2-rs"
QNIGHY="categories/bindings/git2-rs.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with the latest git2 crate (default features), checks HEAD, walks the log, reads a blob, then Repository::clone over HTTPS and from a local file:// path."
cli_clone "$WORK/cli"
command -v cargo >/dev/null || probe_error "cargo is not installed on the runner"
cp -R "$PROBES_DIR/rust" "$WORK/rs"; cd "$WORK/rs"
run cargo build --release -q || probe_error "building the git2 probe failed: $(errline)"
g=$(cargo tree -i git2 --depth 0 2>/dev/null | head -1 | awk '{print $2}'); s=$(cargo tree -i libgit2-sys --depth 0 2>/dev/null | head -1 | awk '{print $2}')
SUBJECT_VERSION="git2 $g (libgit2-sys $s)"
run_prog ./target/release/git2-probe "$WORK/cli" "$PKG_URL" "$WORK/rclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
