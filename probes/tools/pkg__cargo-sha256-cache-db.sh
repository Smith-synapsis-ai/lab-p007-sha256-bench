#!/usr/bin/env bash
# pkg/cargo-sha256-cache-db (see pkg__cargo-workaround.sh)
WORKAROUND=sha256-cache-db exec bash "$(dirname "$0")/pkg__cargo-workaround.sh"
