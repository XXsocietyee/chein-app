#!/bin/sh
# Contract ratchet: WARNING only (never fails the Xcode Cloud build). Runs on the
# Build action for the Questify scheme once, prints new failures / stale baseline
# entries from Tests/ContractChecks. See docs/release/receipts/contract-ratchet.md.
set +e
if [ "${CI_XCODE_SCHEME}" = "Questify" ] && [ "${CI_XCODEBUILD_ACTION:-build}" = "build" ]; then
  cd "${CI_PRIMARY_REPOSITORY_PATH:-.}" || exit 0
  if ! python3 tools/contract_ratchet.py --check; then
    echo "warning: contract ratchet drift (non-blocking); see diff above"
  fi
  # Shard coverage (tools/check_test_shards.py): a class in no shard never runs
  # in the "PR tests" workflow. Non-blocking here; the hosted workflow blocks.
  if ! python3 tools/check_test_shards.py; then
    echo "warning: a QuestifyAppUnitTests class is in no shard; run python3 tools/generate_project.py and commit the xctestplans"
  fi
fi
exit 0
