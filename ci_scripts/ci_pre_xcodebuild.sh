#!/bin/sh
# Xcode Cloud runs this before every xcodebuild of every action. Setup page: docs/ci/xcode-cloud-setup.md.
#
#   'Batch compile' (and any unknown or missing workflow name), 'TestFlight internal': nothing.
#   'Release tests': once per run, before the build-for-testing of QuestifyAppUnitTests-Shard01 only, the contract
#     ratchet and the shard coverage check. Both are warnings and never fail the build; GitHub's Linux jobs block.
# Nothing here runs git, reads a secret or changes a file. Safe to run twice.
set +e
[ "${CI_WORKFLOW:-}" = "Release tests" ] || exit 0
[ "${CI_XCODE_SCHEME:-}" = "QuestifyAppUnitTests-Shard01" ] || exit 0
[ "${CI_XCODEBUILD_ACTION:-}" = "build-for-testing" ] || exit 0
cd "${CI_PRIMARY_REPOSITORY_PATH:-.}" || { echo "warning: cannot enter the checkout; contract checks skipped."; exit 0; }
if ! python3 -B tools/contract_ratchet.py --check; then
  echo "warning: contract ratchet drift (non-blocking); see diff above"
fi
# A class in no shard never runs in 'Release tests'.
if ! python3 -B tools/check_test_shards.py; then
  echo "warning: a QuestifyAppUnitTests class is in no shard; run python3 tools/generate_project.py and commit the xctestplans"
fi
exit 0
