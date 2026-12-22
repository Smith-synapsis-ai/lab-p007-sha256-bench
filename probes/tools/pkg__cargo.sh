#!/usr/bin/env bash
# pkg/cargo (default fetcher) and pkg/cargo-git-cli (net.git-fetch-with-cli = true).
. "$(dirname "$0")/lib.sh"
MODE="${CARGO_MODE:-default}"
NAME="Cargo ($MODE)"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://doc.rust-lang.org/cargo/"
QNIGHY="categories/packaging/cargo.md"
TESTED="Builds a scratch crate depending on the Rust fixture in the SHA-256 pkg repo by git rev = <64-char sha> and by tag = v0.1.0 (Cargo $MODE git fetcher) and checks Cargo.lock."
command -v cargo >/dev/null || probe_error "cargo is not installed on the runner"
SUBJECT_VERSION=$(cargo --version | awk '{print $2}')
export CARGO_HOME="$WORK/cargo-home"; mkdir -p "$CARGO_HOME"
[ "$MODE" = git-cli ] && printf '[net]\ngit-fetch-with-cli = true\n' > "$CARGO_HOME/config.toml"
for pin in sha tag; do
  d="$WORK/c-$pin"; mkdir -p "$d/src" && cd "$d"
  if [ $pin = sha ]; then dep="rev = \"$PIN_SHA\""; want=$PIN_SHA; else dep="tag = \"$TAG\""; want=$TAG_SHA; fi
  printf '[package]\nname = "probe"\nversion = "0.0.0"\nedition = "2021"\n\n[dependencies]\nsmith-lab-sha256-fixture = { git = "%s", %s }\n' "$PKG_URL" "$dep" > Cargo.toml
  printf 'fn main() { println!("{}", smith_lab_sha256_fixture::hello()); }\n' > src/main.rs
  run cargo run -q; rc=$?
  check "cargo build with git dependency pinned by $pin" $([ $rc -eq 0 ] && grep -q SHA-256 "$WORK/last.out" && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then l=$(grep -m1 'source = "git+' Cargo.lock); check "Cargo.lock records the 64-char commit ($pin)" $([[ "$l" == *"#$want\""* ]] && echo 1 || echo 0) "$l" 0; fi
done
finish
