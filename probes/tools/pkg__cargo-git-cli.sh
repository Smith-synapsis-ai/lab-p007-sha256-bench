#!/usr/bin/env bash
# pkg/cargo-git-cli
CARGO_MODE=git-cli exec bash "$(dirname "$0")/pkg__cargo.sh"
