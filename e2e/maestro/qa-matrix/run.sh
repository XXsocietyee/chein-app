#!/usr/bin/env bash
# QA-matrix sweep: one Maestro flow per TEST-STATUS.md matrix row (rNN-*.yaml), tagged row-NN / dim-X.
#
#   e2e/maestro/qa-matrix/run.sh [pass] [--only rNN,rMM] [--tags dim-L]
#     pass = zh (default: every simulator flow, Chinese, Large text)
#            en (flows tagged dim-L, English)        ax (flows tagged dim-A, AX-XXXL text)
#            all (zh, then en, then ax)              device (device-only flows; set E2E_SIM_UDID to the iPhone UDID)
#
# Safety: TEST host only (hard-coded in every flow). Flows tagged writes-test run only with QA_ALLOW_WRITES=1;
# the merchant login runs only with QA_MERCHANT=1; logout/re-login only with QA_LOGOUT=1; Apple sign-in only with QA_SIWA=1.
# Fixture ids are read from ~/Library/Caches/chein-build/qa-fixtures.env (written by the QA-unblock planner and by
# ~/Library/Caches/chein-build/test-qa-fixtures.sh). Output: e2e/maestro/results/qa-matrix-<timestamp>/.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAESTRO_DIR="$(cd "$HERE/.." && pwd)"
PASS="${1:-zh}"; shift || true
ONLY=""; EXTRA_TAG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --only) ONLY=",$2,"; shift 2;;
    --tags) EXTRA_TAG="$2"; shift 2;;
    *) echo "unknown arg $1" >&2; exit 2;;
  esac
done

# Defaults, then fixture overrides.
: "${QA_TOPIC_PLAY:=992001}" "${QA_TOPIC_NOCHAPTER:=993056}" "${QA_REG:=992240}"
: "${QA_PLAY_TICKET_TITLE:=.*外滩钟声.*}" "${QA_TEAM_TICKET_TITLE:=.*周末免费体验场.*}" "${QA_AR_TICKET_TITLE:=.*外滩钟声.*}"
: "${QA_ACTIVITY:=992031}" "${QA_CLUB_ADMIN:=7001}" "${QA_CLUB_SHARE:=7003}" "${QA_CLUB_JOINABLE:=7006}"
: "${QA_CLUB_NONMEMBER:=7004}" "${QA_DM_NAME:=沪上寻踪搭子}" "${QA_OTHER_MEMBER:=玩家一号}"
: "${QA_STATION_LAT:=31.2417}" "${QA_STATION_LNG:=121.4903}" "${QA_PLAY_ANSWER:=qa}" "${QA_PLAY_CODE:=0000}"
: "${QA_PLAY_SCAN_CODE:=CY-UNSET}" "${QA_USDZ_STEM:=qa-cube}"
: "${QA_ALLOW_WRITES:=0}" "${QA_LOGOUT:=0}" "${QA_MERCHANT:=0}" "${QA_SIWA:=0}"
: "${E2E_PHONE:=13900000004}" "${E2E_MERCHANT_PHONE:=13900000002}" "${E2E_SMS_BRIDGE_PORT:=18120}"
FIXTURES="${QA_FIXTURES_ENV:-$HOME/Library/Caches/chein-build/qa-fixtures.env}"
# shellcheck disable=SC1090
[[ -f "$FIXTURES" ]] && source "$FIXTURES"
QA_RUN_ID="${QA_RUN_ID:-$(date +%m%d%H%M)}"

SIM_NAME="${E2E_SIM_NAME:-Questify-iPhone17-Lane2}"
SIM_UDID="${E2E_SIM_UDID:-$(xcrun simctl list devices -j | python3 -c "
import json,sys; d=json.load(sys.stdin)['devices']
print(next((x['udid'] for v in d.values() for x in v if x['name']=='$SIM_NAME'),''))")}"
[[ -n "$SIM_UDID" ]] || { echo "No simulator $SIM_NAME; set E2E_SIM_UDID" >&2; exit 1; }
MAESTRO="${MAESTRO_BIN:-$(command -v maestro || echo "$HOME/.maestro/bin/maestro")}"
OUT="$MAESTRO_DIR/results/qa-matrix-$(date +%Y%m%d-%H%M%S)"; mkdir -p "$OUT"

# One-sweep order (see ~/Desktop/Questify-2026-v2/QA/UNBLOCK-PLAN.md §4).
ORDER=(r04 r03 r02 r05 r08 r18 r19 r28 r29 r31 r24 r22 r20 r17 r32 r33 r09 r07 r21 r23 r06 r26
       r11 r12 r13 r14 r15 r16 r10 r30)
DEVICE_ORDER=(r03 r14 r17 r25 r26 r27)

# SMS: reuse the repo bridge (ssh work → TEST Redis) unless QA_SMS_FROM_FILE=1 (coordinator's sms-code.txt).
if [[ "${QA_SMS_FROM_FILE:-1}" == "1" ]]; then
  python3 "$HERE/scripts/sms_file_bridge.py" >"$OUT/sms-bridge.log" 2>&1 & BRIDGE=$!
else
  python3 "$MAESTRO_DIR/scripts/sms_code_server.py" >"$OUT/sms-bridge.log" 2>&1 & BRIDGE=$!
fi
trap 'kill $BRIDGE 2>/dev/null; xcrun simctl location "$SIM_UDID" clear >/dev/null 2>&1 || true' EXIT

# Row 26 fixture: a small USDZ in Files › On My iPhone (copied from an Xcode sample, never committed).
stage_usdz() {
  local src dst
  src="$(ls /Applications/Xcode.app/Contents/SharedFrameworks/MLDataSourceKit.framework/Versions/A/Resources/*.usdz 2>/dev/null | head -1)"
  dst="$(find "$HOME/Library/Developer/CoreSimulator/Devices/$SIM_UDID/data/Containers/Shared/AppGroup" -maxdepth 2 -type d -name 'File Provider Storage' 2>/dev/null | head -1)"
  if [[ -n "$src" && -n "$dst" ]]; then cp -f "$src" "$dst/$QA_USDZ_STEM.usdz" && echo "[qa-matrix] staged $dst/$QA_USDZ_STEM.usdz"
  else echo "[qa-matrix] could not stage USDZ (open the Files app once on the sim, then rerun)"; fi
}

has_tag() { grep -qE "^  - $2\$" "$1"; }

run_pass() {
  local pass="$1" lang locale size want=""; shift
  case "$pass" in
    zh) lang=zh-Hans; locale=zh_CN; size=UICTContentSizeCategoryL;;
    en) lang=en; locale=en_US; size=UICTContentSizeCategoryL; want=dim-L;;
    ax) lang=zh-Hans; locale=zh_CN; size=UICTContentSizeCategoryAccessibilityXXXL; want=dim-A;;
    device) lang=zh-Hans; locale=zh_CN; size=UICTContentSizeCategoryL;;
  esac
  [[ -n "$EXTRA_TAG" ]] && want="$EXTRA_TAG"
  local list=("${ORDER[@]}"); [[ "$pass" == device ]] && list=("${DEVICE_ORDER[@]}")
  for id in "${list[@]}"; do
    [[ -n "$ONLY" && "$ONLY" != *",$id,"* ]] && continue
    local f; f="$(ls "$HERE/$id"-*.yaml)"
    [[ -n "$want" ]] && ! has_tag "$f" "$want" && continue
    [[ "$pass" != device ]] && has_tag "$f" device-only && continue
    has_tag "$f" writes-test && [[ "$QA_ALLOW_WRITES" != 1 ]] && { echo "SKIP $id (writes-test; set QA_ALLOW_WRITES=1)" | tee -a "$OUT/summary.tsv"; continue; }
    [[ "$id" == r26 ]] && stage_usdz
    echo "[qa-matrix] $pass $id"
    "$MAESTRO" --udid "$SIM_UDID" test "$f" --format junit --output "$OUT/$pass-$id.xml" \
      --debug-output "$OUT/$pass-$id" \
      -e QA_PASS="$pass" -e QA_LANG="$lang" -e QA_LOCALE="$locale" -e QA_CTSIZE="$size" -e QA_RUN_ID="$QA_RUN_ID" \
      -e QA_TOPIC_PLAY="$QA_TOPIC_PLAY" -e QA_TOPIC_NOCHAPTER="$QA_TOPIC_NOCHAPTER" -e QA_REG="$QA_REG" \
      -e QA_PLAY_TICKET_TITLE="$QA_PLAY_TICKET_TITLE" -e QA_TEAM_TICKET_TITLE="$QA_TEAM_TICKET_TITLE" \
      -e QA_AR_TICKET_TITLE="$QA_AR_TICKET_TITLE" -e QA_ACTIVITY="$QA_ACTIVITY" \
      -e QA_CLUB_ADMIN="$QA_CLUB_ADMIN" -e QA_CLUB_SHARE="$QA_CLUB_SHARE" -e QA_CLUB_JOINABLE="$QA_CLUB_JOINABLE" \
      -e QA_CLUB_NONMEMBER="$QA_CLUB_NONMEMBER" -e QA_DM_NAME="$QA_DM_NAME" -e QA_OTHER_MEMBER="$QA_OTHER_MEMBER" \
      -e QA_STATION_LAT="$QA_STATION_LAT" -e QA_STATION_LNG="$QA_STATION_LNG" -e QA_PLAY_ANSWER="$QA_PLAY_ANSWER" \
      -e QA_PLAY_CODE="$QA_PLAY_CODE" -e QA_PLAY_SCAN_CODE="$QA_PLAY_SCAN_CODE" -e QA_USDZ_STEM="$QA_USDZ_STEM" \
      -e QA_ALLOW_WRITES="$QA_ALLOW_WRITES" -e QA_LOGOUT="$QA_LOGOUT" -e QA_MERCHANT="$QA_MERCHANT" -e QA_SIWA="$QA_SIWA" \
      -e E2E_PHONE="$E2E_PHONE" -e E2E_MERCHANT_PHONE="$E2E_MERCHANT_PHONE" -e E2E_SMS_BRIDGE_PORT="$E2E_SMS_BRIDGE_PORT" \
      >"$OUT/$pass-$id.log" 2>&1
    local rc=$?
    printf '%s\t%s\t%s\n' "$pass" "$id" "$([[ $rc == 0 ]] && echo PASS || echo "FAIL($rc)")" | tee -a "$OUT/summary.tsv"
    [[ $rc != 0 ]] && xcrun simctl io "$SIM_UDID" screenshot "$OUT/$pass-$id-failure.png" >/dev/null 2>&1
  done
}

case "$PASS" in
  all) run_pass zh; run_pass en; run_pass ax;;
  zh|en|ax|device) run_pass "$PASS";;
  *) echo "pass must be zh|en|ax|all|device" >&2; exit 2;;
esac
echo "[qa-matrix] results: $OUT/summary.tsv"
