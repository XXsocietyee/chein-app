#!/usr/bin/env bash
# QA-matrix API fixtures (TEST only, as the client does). Run AFTER the owner ran
# ~/Library/Caches/chein-build/test-qa-fixtures.sh (which re-dates activity 992031 into the future).
#   F2-reg: ¥0 registration of player 13900000004 on activity 992031 / ticket 992041 (quote → create),
#           the prerequisite for team create (row 10).
# Token: ~/Desktop/Questify-2026-v2/QA/logs/.token (mode 600; never printed). If it is expired, the script sends one
# TEST SMS and reads the code from ~/Library/Caches/chein-build/sms-code.txt. Writes ids to qa-fixtures.env.
set -euo pipefail
H=https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech
TOK=~/Desktop/Questify-2026-v2/QA/logs/.token
ENV=~/Library/Caches/chein-build/qa-fixtures.env
ACT=992031; TICKET=992041; PHONE=13900000004
auth() { printf 'Authorization: Bearer %s' "$(cat "$TOK")"; }
ok_token() { [ -s "$TOK" ] && curl -sS -m 20 -X POST "$H/api/userInfo" -H "$(auth)" | grep -q '"code":200'; }
if ! ok_token; then
  curl -sS -m 20 -X POST "$H/api/sms/send" -H 'Accept: application/json' -F phone=$PHONE >/dev/null
  for _ in $(seq 1 40); do c=$(tr -dc 0-9 < ~/Library/Caches/chein-build/sms-code.txt); [ -n "$c" ] && break; sleep 3; done
  [ -n "${c:-}" ] || { echo "no SMS code" >&2; exit 1; }
  curl -sS -m 20 -X POST "$H/api/login/phone" -H 'Accept: application/json' -F phone=$PHONE -F code="$c" \
    | python3 -c "import json,sys,os;t=json.load(sys.stdin).get('token');assert t,'login failed';fd=os.open(os.path.expanduser('$TOK'),os.O_WRONLY|os.O_CREAT|os.O_TRUNC,0o600);os.write(fd,t.encode())"
fi
post() { curl -sS -m 30 -X POST "$H$1" -H "$(auth)" -H 'Content-Type: application/json' -d "$2"; }
Q=$(post /api/registration/quote "{\"ownerType\":2,\"ownerId\":$ACT,\"ticketId\":$TICKET,\"isUsePoint\":0}")
SIGN=$(echo "$Q" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('code'),d.get('msg'),file=sys.stderr);x=d.get('data') or {};assert float(x.get('payAmount',1))==0,'not free';print(x.get('quoteSign',''))")
RID="qa1219-matrix-team-$(date +%s)"
C=$(post /api/registration/create "{\"ownerType\":2,\"ownerId\":$ACT,\"ticketId\":$TICKET,\"realName\":\"玩家小城\",\"phone\":\"$PHONE\",\"email\":\"\",\"isUsePoint\":0,\"quoteSign\":\"$SIGN\",\"requestId\":\"$RID\",\"clientPlatform\":\"ios\"}")
REG=$(echo "$C" | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('code'),d.get('msg'),file=sys.stderr);x=d.get('data') or {};print(x.get('id') or x.get('registrationId') or x.get('orderId') or '')")
echo "registration on activity $ACT: ${REG:-<none>} (requestId $RID)"
[ -n "$REG" ] && { grep -v '^QA_TEAM_REG=' "$ENV" > "$ENV.tmp" 2>/dev/null || true; echo "QA_TEAM_REG=$REG" >> "$ENV.tmp"; mv "$ENV.tmp" "$ENV"; }
