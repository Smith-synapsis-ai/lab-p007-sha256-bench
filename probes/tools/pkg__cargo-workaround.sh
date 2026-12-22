#!/usr/bin/env bash
# Workaround probes for Cargo's "fatal: mismatched algorithms: client sha1; server sha256" with
# net.git-fetch-with-cli = true (see pkg/cargo-git-cli). Called by pkg__cargo-git-default-hash.sh
# (WORKAROUND=git-default-hash) and pkg__cargo-sha256-cache-db.sh (WORKAROUND=sha256-cache-db).
. "$(dirname "$0")/lib.sh"
MODE="${WORKAROUND:?}"
KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://doc.rust-lang.org/cargo/"
QNIGHY="categories/packaging/cargo.md"
# A SHA-1 git dependency, to see whether the workaround breaks ordinary git dependencies.
SHA1_URL="https://github.com/dtolnay/itoa"; SHA1_TAG="1.0.15"
if [ "$MODE" = git-default-hash ]; then
  NAME="Cargo (git-cli, workaround: GIT_DEFAULT_HASH=sha256)"
  TESTED="Sets GIT_DEFAULT_HASH=sha256 in Cargo's environment with net.git-fetch-with-cli = true, then builds a scratch crate depending on the Rust fixture in the SHA-256 pkg repo by git rev = <64-char sha> and by tag = v0.1.0, and, with the same setting, a crate depending on a SHA-1 git repo (dtolnay/itoa, tag $SHA1_TAG)."
else
  NAME="Cargo (git-cli, workaround: pre-created SHA-256 cache repo)"
  TESTED="With net.git-fetch-with-cli = true, lets Cargo create its git cache repo (CARGO_HOME/git/db/<name>-<hash>) for the SHA-256 pkg repo, replaces it with an empty bare repo made by git init --object-format=sha256, then builds a scratch crate depending on the Rust fixture by git rev = <64-char sha> and by tag = v0.1.0 with the same CARGO_HOME; also a crate depending on a SHA-1 git repo (dtolnay/itoa, tag $SHA1_TAG)."
fi
command -v cargo >/dev/null || probe_error "cargo is not installed on the runner"
SUBJECT_VERSION=$(cargo --version | awk '{print $2}')
newhome() { mkdir -p "$1"; printf '[net]\ngit-fetch-with-cli = true\n' > "$1/config.toml"; }

crate() {  # crate <dir> <dependency line> <main.rs body>
  mkdir -p "$1/src"
  printf '[package]\nname = "probe"\nversion = "0.0.0"\nedition = "2021"\n\n[dependencies]\n%s\n' "$2" > "$1/Cargo.toml"
  printf 'fn main() { %s }\n' "$3" > "$1/src/main.rs"
}
dbfmt() {  # object formats of Cargo's git cache repos
  local out="" r
  for r in "$CARGO_HOME"/git/db/*; do [ -d "$r" ] && out="$out$(basename "$r")=$(git -C "$r" rev-parse --show-object-format 2>/dev/null || echo '?') "; done
  printf '%s' "${out:-none}"
}
SHA256_MAIN='println!("{}", smith_lab_sha256_fixture::hello());'
crate "$WORK/c-sha" "smith-lab-sha256-fixture = { git = \"$PKG_URL\", rev = \"$PIN_SHA\" }" "$SHA256_MAIN"
crate "$WORK/c-tag" "smith-lab-sha256-fixture = { git = \"$PKG_URL\", tag = \"$TAG\" }" "$SHA256_MAIN"
SHA1_MAIN='println!("itoa {}", itoa::Buffer::new().format(42u8));'
crate "$WORK/c-ctl" "itoa = { git = \"$SHA1_URL\", tag = \"$SHA1_TAG\" }" "$SHA1_MAIN"
crate "$WORK/c-sha1" "itoa = { git = \"$SHA1_URL\", tag = \"$SHA1_TAG\" }" "$SHA1_MAIN"

# Control: the SHA-1 dependency builds without any workaround (own CARGO_HOME).
export CARGO_HOME="$WORK/cargo-home-control"; newhome "$CARGO_HOME"
cd "$WORK/c-ctl" && run cargo run -q; [ $? -eq 0 ] || probe_error "control failed: the SHA-1 git dependency does not build even without the workaround: $(errline)"

export CARGO_HOME="$WORK/cargo-home"; newhome "$CARGO_HOME"
if [ "$MODE" = git-default-hash ]; then
  export GIT_DEFAULT_HASH=sha256
else
  # Run once without any workaround so Cargo creates (and names) its cache repo, then swap in a SHA-256 one.
  cd "$WORK/c-sha" && run cargo run -q; rc0=$?
  dbs=$(ls -d "$CARGO_HOME"/git/db/* 2>/dev/null)
  [ -n "$dbs" ] || probe_error "Cargo left no git/db cache repo after the first run (exit $rc0), so there is nothing to pre-create: $(errline)"
  for r in $dbs; do
    rm -rf "$r" && git init -q --bare --object-format=sha256 "$r" || probe_error "git init --object-format=sha256 failed"
    echo "re-created $r as SHA-256 (first run exit $rc0)" | tee -a "$LOG"
  done
  echo "cache repos before the test: $(dbfmt)" | tee -a "$LOG"
fi
for pin in sha tag; do
  want=$PIN_SHA; [ $pin = tag ] && want=$TAG_SHA
  cd "$WORK/c-$pin" && run cargo run -q; rc=$?
  check "cargo build with git dependency pinned by $pin" $([ $rc -eq 0 ] && grep -q SHA-256 "$WORK/last.out" && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline); cache repos afterwards: $(dbfmt)"
  if [ $rc -eq 0 ]; then l=$(grep -m1 'source = "git+' Cargo.lock); check "Cargo.lock records the 64-char commit ($pin)" $([[ "$l" == *"#$want\""* ]] && echo 1 || echo 0) "$l" 0; fi
done
cd "$WORK/c-sha1" && run cargo run -q; rc=$?
check "same setup: a SHA-1 git dependency still builds (dtolnay/itoa)" $([ $rc -eq 0 ] && grep -q '^itoa 42' "$WORK/last.out" && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline); it builds without the workaround" 0
finish
