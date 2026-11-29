#!/bin/bash
# Xcode Cloud runs this after xcodebuild (README, Xcode Cloud). Only for an archive signed for
# TestFlight, before Xcode Cloud uploads it: check the entitlements, hand the release notes to
# «What to Test», tag the commit as this build.
set -euo pipefail
[ -d "${CI_APP_STORE_SIGNED_APP_PATH:-}" ] || exit 0
cd "$CI_PRIMARY_REPOSITORY_PATH"

# A build that lost its iCloud or push entitlements must not reach the testers: fail the build.
work=$(mktemp -d)
ipa=$(find "$CI_APP_STORE_SIGNED_APP_PATH" -name '*.ipa' | head -1)
if [ -z "$ipa" ]; then
  echo "error: no .ipa in $CI_APP_STORE_SIGNED_APP_PATH:"
  ls -R "$CI_APP_STORE_SIGNED_APP_PATH"
  exit 1
fi
unzip -q "$ipa" -d "$work"
codesign -d --entitlements - --xml "$work"/Payload/*.app > "$work/entitlements.plist"
python3 tools/testflight.py check-entitlements "$work/entitlements.plist" Schiesstagebuch/Schiesstagebuch.entitlements

# Xcode Cloud reads «What to Test» from TestFlight/WhatToTest.<locale>.txt beside the project.
python3 tools/changelog.py what-to-test-files TestFlight < Schiesstagebuch/Resources/Changelog.json

# The next build's notes start after this tag. Xcode Cloud's clone cannot push: GitHub's API,
# with a token that may write this repository's contents.
if [ -n "${GITHUB_TAG_TOKEN:-}" ]; then
  curl -fsS -o /dev/null -X POST \
    -H "Authorization: Bearer $GITHUB_TAG_TOKEN" -H "Accept: application/vnd.github+json" \
    -d "{\"ref\":\"refs/tags/testflight/$CI_BUILD_NUMBER\",\"sha\":\"$CI_COMMIT\"}" \
    https://api.github.com/repos/ch-giotta/schiesstagebuch/git/refs ||
    echo "warning: tag testflight/$CI_BUILD_NUMBER not created; the next notes repeat this build's."
else
  echo "warning: no GITHUB_TAG_TOKEN; tag testflight/$CI_BUILD_NUMBER not created, the next notes repeat this build's."
fi
