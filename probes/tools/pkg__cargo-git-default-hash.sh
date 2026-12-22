#!/usr/bin/env bash
# pkg/cargo-git-default-hash (see pkg__cargo-workaround.sh)
WORKAROUND=git-default-hash exec bash "$(dirname "$0")/pkg__cargo-workaround.sh"
