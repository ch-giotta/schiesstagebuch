#!/bin/bash
# Xcode Cloud runs this after cloning (README, Xcode Cloud): the Xcode project is generated
# from project.yml, never committed.
set -euo pipefail
cd "$CI_PRIMARY_REPOSITORY_PATH"

# The app icons are in Git LFS; no-op when the clone fetched them already.
git lfs pull

# Xcode Cloud counts the builds. Written into the project too, so the number never depends
# on how Xcode Cloud passes it to xcodebuild.
sed -i '' "s/CURRENT_PROJECT_VERSION: \"1\"/CURRENT_PROJECT_VERSION: \"$CI_BUILD_NUMBER\"/" project.yml
grep -q "CURRENT_PROJECT_VERSION: \"$CI_BUILD_NUMBER\"" project.yml

HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
xcodegen generate

# Release notes into the bundle, as in .github/workflows/testflight.yml: the commits since the
# last build (tag testflight/<build>), summarised by the Claude API. Without the key, or when
# anything here fails, the build goes out without notes.
notes() {
  local venv
  venv=$(mktemp -d) &&
    if [ "$(git rev-parse --is-shallow-repository)" = true ]; then git fetch -q --tags --unshallow; else git fetch -q --tags; fi &&
    python3 -m venv "$venv" && "$venv/bin/pip" install -q anthropic &&
    "$venv/bin/python" tools/changelog.py notes Schiesstagebuch/Resources/Changelog.json
}
if [ "${CI_XCODEBUILD_ACTION:-}" = archive ] && [ -n "${ANTHROPIC_API_KEY:-}" ]; then
  notes || echo "warning: release notes skipped: the history, anthropic or tools/changelog.py failed."
fi
