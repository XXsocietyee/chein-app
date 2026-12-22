#!/bin/zsh
# Capture native CheinHost screenshots for page ids: parity-shoot.sh <outdir> <id[:state]>...
# Runs on the review simulator only (Lane4). Each shot is taken after the page settles.
U=618846E7-A069-4842-8F71-52C2B3F080F9
BID=$(defaults read "$(ls -d ~/Library/Caches/chein-build/dd-qa/Build/Products/Debug-iphonesimulator/CheinHost.app)/Info" CFBundleIdentifier)
OUT=$1; shift
mkdir -p "$OUT"
for spec in "$@"; do
  id=${spec%%:*}; st=normal; [[ $spec == *:* ]] && st=${spec#*:}
  xcrun simctl terminate $U "$BID" >/dev/null 2>&1
  xcrun simctl launch $U "$BID" --page "$id" --state "$st" >/dev/null 2>&1
  /bin/sleep 3
  xcrun simctl io $U screenshot --type=png "$OUT/$id@$st.png" >/dev/null 2>&1 && echo "shot $id@$st"
done
