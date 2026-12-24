#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
: "${CI_TEAM_ID:?Xcode Cloud team ID is required}"
command -v xcodegen >/dev/null || HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
xcodegen generate
