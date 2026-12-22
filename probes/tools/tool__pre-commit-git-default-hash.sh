#!/usr/bin/env bash
# tool/pre-commit-git-default-hash (see tool__pre-commit-workaround.sh)
WORKAROUND=git-default-hash exec bash "$(dirname "$0")/tool__pre-commit-workaround.sh"
