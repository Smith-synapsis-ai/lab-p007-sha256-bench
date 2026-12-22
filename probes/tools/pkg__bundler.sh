#!/usr/bin/env bash
# pkg/bundler — Gemfile git: source with ref: <sha> and tag: v0.1.0.
. "$(dirname "$0")/lib.sh"
NAME="Bundler"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://bundler.io/"
QNIGHY="categories/packaging/bundler.md"
TESTED="bundle install of the Ruby fixture from the SHA-256 pkg repo with git:, ref: <64-char sha> and with tag: v0.1.0 (latest Bundler), checking Gemfile.lock revision and require."
command -v gem >/dev/null || probe_error "Ruby not installed on the runner"
export GEM_HOME="$WORK/gems" PATH="$WORK/gems/bin:$PATH"
gem install --no-document bundler >/dev/null 2>&1 || probe_error "gem install bundler failed"
SUBJECT_VERSION=$(bundle --version | awk '{print $NF}')
for pin in sha tag; do
  d="$WORK/b-$pin"; mkdir -p "$d" && cd "$d"
  if [ $pin = sha ]; then o="ref: \"$PIN_SHA\""; want=$PIN_SHA; else o="tag: \"$TAG\""; want=$TAG_SHA; fi
  printf 'source "https://rubygems.org"\ngem "smith-lab-sha256-fixture", git: "%s", %s\n' "$PKG_URL" "$o" > Gemfile
  BUNDLE_PATH="$d/vendor" run bundle install; rc=$?
  check "bundle install pinned by $pin" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    r=$(sed -n 's/^  revision: //p' Gemfile.lock)
    # For an annotated tag Bundler may record the tag object ID; accept it if it peels to the tagged commit.
    peeled=$(git ls-remote "$PKG_URL" "refs/tags/$TAG" "refs/tags/$TAG^{}" | awk -v r="$r" '$1==r{print "tagobj"}')
    check "Gemfile.lock revision is a 64-char ID of the pin ($pin)" $(is_hex64 "$r" && { [ "$r" = "$want" ] || [ -n "$peeled" ]; } && echo 1 || echo 0) "revision $(short "$r")$( [ -n "$peeled" ] && echo ' (annotated tag object)')" 0
    BUNDLE_PATH="$d/vendor" run bundle exec ruby -e 'require "smith_lab_sha256_fixture"; puts SmithLabSha256Fixture.hello'
    check "require the gem ($pin)" $(grep -q SHA-256 "$WORK/last.out" && echo 1 || echo 0) "$(errline)" 0
  fi
done
finish
