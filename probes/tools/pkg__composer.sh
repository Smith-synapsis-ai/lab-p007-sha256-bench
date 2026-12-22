#!/usr/bin/env bash
# pkg/composer — VCS repository, dev-main#<sha> and the v0.1.0 tag.
. "$(dirname "$0")/lib.sh"
NAME="Composer"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://getcomposer.org/"
QNIGHY="categories/packaging/composer.md"
TESTED="composer require of the PHP fixture from the SHA-256 pkg repo as a VCS repository, pinned by dev-main#<64-char sha> and by the v0.1.0 tag (latest Composer), checking composer.lock source.reference."
command -v php >/dev/null || probe_error "PHP not installed on the runner"
curl -sSL -o "$WORK/composer.phar" https://getcomposer.org/download/latest-stable/composer.phar || probe_error "could not download Composer"
C="php $WORK/composer.phar"; export COMPOSER_HOME="$WORK/ch" COMPOSER_NO_INTERACTION=1
SUBJECT_VERSION=$($C --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
for pin in sha tag; do
  d="$WORK/p-$pin"; mkdir -p "$d" && cd "$d"
  if [ $pin = sha ]; then c="dev-main#$PIN_SHA"; want=$PIN_SHA; else c="0.1.0"; want=$TAG_SHA; fi
  printf '{"name":"lab/probe","repositories":[{"type":"vcs","url":"%s"}],"minimum-stability":"dev","prefer-stable":true}\n' "$PKG_URL" > composer.json
  run $C require --no-progress "smith-synapsis-ai/lab-p007-sha256-pkg:$c"; rc=$?
  check "composer require pinned by $pin ($c)" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    r=$(php -r '$l=json_decode(file_get_contents("composer.lock"),true); echo $l["packages"][0]["source"]["reference"] ?? "";')
    check "composer.lock source.reference is the 64-char commit ($pin)" $([ "$r" = "$want" ] && echo 1 || echo 0) "reference $r" 0
    run php -r 'require "vendor/autoload.php"; echo smith_lab_sha256_fixture_hello(), "\n";'
    check "autoload the package ($pin)" $(grep -q SHA-256 "$WORK/last.out" && echo 1 || echo 0) "$(errline)" 0
  fi
done
finish
