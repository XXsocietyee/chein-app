#!/bin/sh
# Xcode Cloud runs this after clone. It regenerates Questify.xcodeproj from tools/generate_project.py
# (a no-op when the committed project is current), then prepares the temporary checkout for its workflow:
#
#   TestFlight workflow (CI_WORKFLOW contains "TestFlight", docs/release/XCODE-CLOUD.md): signing stays on,
#     so the Release archive is signed by Xcode Cloud's cloud-managed certificate and uploaded to TestFlight.
#   Every other workflow (the "chein - 城瘾" build + test workflow, docs/release/xcode-cloud-setup.md):
#     signing is disabled on the checkout and a CI-only simulator architecture xcconfig is written.
#
# It does not rewrite the GLTFKit2 deployment target: that project is already iOS 17.0, and
# tools/check_gltf_source.py allows only that change from the upstream pin.
#
# The xcconfig is not applied. xcodebuild loads XCODE_XCCONFIG_FILE for every target only when that
# variable is already in the xcodebuild process. Xcode Cloud starts that process after this script exits,
# and exporting the variable here does not carry over. Setting it is a workflow Environment edit.
set -eu
cd "${CI_PRIMARY_REPOSITORY_PATH}"
python3 tools/generate_project.py

case "${CI_WORKFLOW:-}" in
  *TestFlight*)
    echo "Workflow '${CI_WORKFLOW}': signed Release archive; signing left on."
    exit 0
    ;;
esac

python3 tools/xcode_cloud_prepare.py --checkout "${CI_PRIMARY_REPOSITORY_PATH}"
mkdir -p "${CI_PRIMARY_REPOSITORY_PATH}/ci_scripts"
cat > "${CI_PRIMARY_REPOSITORY_PATH}/ci_scripts/ci-simulator-arch.xcconfig" <<'EOF'
// CI-only. ci_scripts/ci_post_clone.sh writes this file on the temporary checkout.
// The Questify scheme Test action does not reference it.
ARCHS = arm64
EXCLUDED_ARCHS[sdk=iphonesimulator*] = x86_64
ONLY_ACTIVE_ARCH = YES
EOF
echo "Wrote ${CI_PRIMARY_REPOSITORY_PATH}/ci_scripts/ci-simulator-arch.xcconfig (ARCHS=arm64, EXCLUDED_ARCHS[sdk=iphonesimulator*]=x86_64, ONLY_ACTIVE_ARCH=YES). The Test action does not load it."
