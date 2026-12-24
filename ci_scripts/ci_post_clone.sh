#!/bin/sh
# Xcode Cloud runs this once after the clone, on a temporary checkout. Setup page: docs/ci/xcode-cloud-setup.md.
#
# CI_WORKFLOW picks what it does (an unknown or missing name behaves like 'Batch compile'):
#   'Batch compile'       generate the project; sign the simulator app ad hoc (CODE_SIGN_IDENTITY=-), as the
#                         GitHub 'app' job's second pass does, so QA can install it over an older build and keep
#                         the keychain. CHEIN_SIM_SIGNING=none (workflow variable) falls back to no signature.
#   'Release tests'       generate the project; switch signing off, as before.
#   'TestFlight internal' generate the project; leave signing on (Xcode Cloud's cloud-managed certificate);
#                         check the build number; set what RELEASE_CHANNEL=testflight sets in archive.sh.
#   'Release trial'       the same as 'TestFlight internal'. Only the workflow differs: its archive has Deployment
#                         Preparation 'None' and no post-action, so nothing is uploaded.
#
# Exported variables do not reach the later xcodebuild, so everything is written into files of this checkout.
# Nothing here runs git, reads a secret or starts a build. Safe to run twice.
set -eu

fail() { echo "error: ci_post_clone.sh: $*" >&2; exit 1; }

[ -n "${CI_PRIMARY_REPOSITORY_PATH:-}" ] || fail "CI_PRIMARY_REPOSITORY_PATH is not set; this script runs only in Xcode Cloud."
cd "${CI_PRIMARY_REPOSITORY_PATH}" || fail "cannot enter ${CI_PRIMARY_REPOSITORY_PATH}."
[ -f tools/generate_project.py ] || fail "tools/generate_project.py is missing; is this the chein-app checkout?"

case "${CI_WORKFLOW:-}" in
  "Release tests") lane=release-tests ;;
  "TestFlight internal"|"Release trial") lane=testflight ;;
  "Batch compile") lane=batch ;;
  *) lane=batch; echo "warning: workflow '${CI_WORKFLOW:-}' is not one of 'Batch compile', 'Release tests', 'TestFlight internal', 'Release trial'; behaving like 'Batch compile'." ;;
esac
echo "ci_post_clone.sh: workflow '${CI_WORKFLOW:-}' -> ${lane}"
if [ "${lane}" = testflight ] && [ -n "${XCODE_XCCONFIG_FILE:-}" ]; then
  fail "remove the XCODE_XCCONFIG_FILE variable from the 'TestFlight internal' workflow; it is for the simulator workflows only."
fi
if [ "${lane}" = batch ] && [ "${CODE_SIGNING_ALLOWED:-}" = NO ]; then
  echo "warning: the workflow sets CODE_SIGNING_ALLOWED=NO. Remove it from 'Batch compile'; the project files set ad-hoc signing."
fi

# 1. Generate the project. The committed one should already match; say so loudly when it did not.
project_hash() {
  python3 - <<'PY'
import hashlib, pathlib
digest = hashlib.sha256()
root = pathlib.Path('Questify.xcodeproj')
for path in sorted(p for p in root.rglob('*') if p.is_file() and 'xcuserdata' not in p.parts and 'project.xcworkspace' not in p.parts):
    digest.update(path.as_posix().encode() + b'\0' + path.read_bytes() + b'\0')
print(digest.hexdigest())
PY
}
before=$(project_hash)
python3 -B tools/generate_project.py || fail "tools/generate_project.py failed (see above)."
after=$(project_hash)
if [ "${before}" != "${after}" ]; then
  echo "warning: the committed Questify.xcodeproj did not match tools/generate_project.py. This build uses the generated project."
  echo "warning: run 'python3 tools/generate_project.py' and commit Questify.xcodeproj so the repository matches what CI builds."
else
  echo "Questify.xcodeproj matches tools/generate_project.py."
fi

write_arch_xcconfig() {
  cat > ci_scripts/ci-simulator-arch.xcconfig <<'EOF'
// CI-only. ci_scripts/ci_post_clone.sh writes this file on the temporary checkout.
// Applied only when the workflow sets XCODE_XCCONFIG_FILE to this path (docs/ci/xcode-cloud-setup.md).
ARCHS = arm64
EXCLUDED_ARCHS[sdk=iphonesimulator*] = x86_64
ONLY_ACTIVE_ARCH = YES
EOF
  echo "Wrote ci_scripts/ci-simulator-arch.xcconfig (ARCHS=arm64, EXCLUDED_ARCHS[sdk=iphonesimulator*]=x86_64, ONLY_ACTIVE_ARCH=YES)."
}

committed_build_number() {
  sed -n 's/^CURRENT_PROJECT_VERSION = \([0-9][0-9]*\)[[:space:]]*$/\1/p' Config/Base.xcconfig | head -n 1
}

case "${lane}" in
  batch)
    write_arch_xcconfig
    if [ "${CHEIN_SIM_SIGNING:-adhoc}" = "none" ]; then
      python3 -B tools/xcode_cloud_prepare.py --checkout "${CI_PRIMARY_REPOSITORY_PATH}"
      echo "CHEIN_SIM_SIGNING=none: the simulator app has no signature; an installed older build's keychain is not shared."
    else
      python3 -B tools/xcode_cloud_prepare.py --checkout "${CI_PRIMARY_REPOSITORY_PATH}" --mode adhoc
    fi
    ;;
  release-tests)
    write_arch_xcconfig
    python3 -B tools/xcode_cloud_prepare.py --checkout "${CI_PRIMARY_REPOSITORY_PATH}"
    ;;
  testflight)
    # Xcode Cloud writes its own build number (CI_BUILD_NUMBER) into the archive's CFBundleVersion. It must stay
    # above every build already in TestFlight; the committed CURRENT_PROJECT_VERSION is the newest one this
    # repository knows of. CHEIN_MIN_BUILD_NUMBER (workflow variable, optional) can raise that floor.
    committed=$(committed_build_number)
    [ -n "${committed}" ] || fail "no numeric CURRENT_PROJECT_VERSION in Config/Base.xcconfig."
    floor=${committed}
    if [ -n "${CHEIN_MIN_BUILD_NUMBER:-}" ]; then
      case "${CHEIN_MIN_BUILD_NUMBER}" in *[!0-9]*) fail "CHEIN_MIN_BUILD_NUMBER must be a number, got '${CHEIN_MIN_BUILD_NUMBER}'." ;; esac
      [ "${CHEIN_MIN_BUILD_NUMBER}" -gt "${floor}" ] && floor=${CHEIN_MIN_BUILD_NUMBER}
    fi
    case "${CI_BUILD_NUMBER:-}" in
      ""|*[!0-9]*) fail "CI_BUILD_NUMBER is '${CI_BUILD_NUMBER:-}', not a number; cannot check it against TestFlight." ;;
    esac
    if [ "${CI_BUILD_NUMBER}" -le "${floor}" ]; then
      fail "Xcode Cloud build number ${CI_BUILD_NUMBER} is not above ${floor} (committed CURRENT_PROJECT_VERSION ${committed}${CHEIN_MIN_BUILD_NUMBER:+, CHEIN_MIN_BUILD_NUMBER ${CHEIN_MIN_BUILD_NUMBER}}). TestFlight would refuse it or it would sort below a newer build. In App Store Connect: Xcode Cloud > Settings > Build Number, set the next build number above ${floor}, then start again."
    fi
    echo "Build number ${CI_BUILD_NUMBER} is above ${floor}."
    python3 -B tools/check_release_config.py || fail "tools/check_release_config.py failed: the committed Release identity is wrong; not archiving."
    python3 -B tools/xcode_cloud_prepare.py --checkout "${CI_PRIMARY_REPOSITORY_PATH}" --mode testflight
    rm -f ci_scripts/ci-simulator-arch.xcconfig
    ;;
esac
exit 0
