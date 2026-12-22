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
    check "Gemfile.lock revision is the 64-char commit ($pin)" $([ "$r" = "$want" ] && echo 1 || echo 0) "revision $r" 0
    BUNDLE_PATH="$d/vendor" run bundle exec ruby -e 'require "smith_lab_sha256_fixture"; puts SmithLabSha256Fixture.hello'
    check "require the gem ($pin)" $(grep -q SHA-256 "$WORK/last.out" && echo 1 || echo 0) "$(errline)" 0
  fi
done
finish
