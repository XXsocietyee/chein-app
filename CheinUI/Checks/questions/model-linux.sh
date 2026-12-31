#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
story="$here/../../Sources/L22StoryRun"
scratch="${1:-$story/StoryRunLogic/.build}"
swift build --target SRQuestions --package-path "$story/StoryRunLogic" --scratch-path "$scratch" -j 4 -Xswiftc -disable-batch-mode
bin="$(swift build --show-bin-path --package-path "$story/StoryRunLogic" --scratch-path "$scratch")"
swiftc -swift-version 5 -use-ld=lld -Xlinker -l_FoundationICU -I "$bin/Modules" "$here/QuestionModelCheck.swift" \
  "$story/Questions/Shell/QZQuestionModel.swift" "$bin"/{SRCore,SRSkins,SRQuestions}.build/*.swift.o \
  -o "$bin/QuestionModelCheck"
"$bin/QuestionModelCheck"
