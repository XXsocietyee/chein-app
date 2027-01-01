#!/usr/bin/env bash
# Run alongside the full StoryRunLogic suite. Linux Foundation has no CFStringTokenizer.
# Usage: bash checks/a6-linux.sh /path/to/chengyin/chengyinhub-xcx
set -euo pipefail
MP="$(cd "${1:?Pass the read-only chengyinhub-xcx directory}" && pwd)"
cd "$(dirname "$0")/.."
node checks/a6-bag.cjs "$MP"
swiftc -parse Story/Bar/StoryHudRow.swift Story/Tools/{StoryBag*,StoryItemNotice,StoryWalkingVoiceView,StoryToolsSheet}.swift Story/Photo/StoryAlbumView.swift
L=StoryRunLogic/Sources/SRStory
D="$(mktemp -d)"
echo "Temporary Linux package at $D"
# Copy the unmodified targets used by the A6 tests. The two shared declarations below
# end before unrelated account and transport types which import Apple frameworks.
mkdir -p "$D"/{Sources/{SRStory,QuestifyCore},Tests/{SRStoryTests,QuestifyCoreTests}}
cp -Rp StoryRunLogic/Sources/{SRCore,SRSamples,SRSkins} "$D"/Sources/
cp -p "$L"/Page/StoryPageLayout.swift "$L"/Stop/StoryArrival.swift "$L"/Tools/*.swift "$L"/Bar/{StoryBarLayout,StoryHudLogic,StoryRadarLogic}.swift "$D"/Sources/SRStory/
cp StoryRunLogic/Tests/SRStoryTests/{Tools*,HudTests}.swift "$D"/Tests/SRStoryTests/
sed '/^public enum APIError/,/^}/!d' ../../../Core/APIConfiguration.swift > "$D"/Sources/QuestifyCore/APIError.swift
sed '/^public struct PlayExperienceSession/,$d' ../../../Core/PlayExperienceContracts.swift > "$D"/Sources/QuestifyCore/PlayWireValue.swift
cp ../../../Core/CastContracts.swift "$D"/Sources/QuestifyCore/
cp ../../../Core/{CastMomentRules,CorridorVoiceEngine}.swift "$D"/Sources/QuestifyCore/
cp ../../../Tests/CoreTests/CorridorVoiceEngineTests.swift "$D"/Tests/QuestifyCoreTests/
cd "$D"
cat > Package.swift <<'EOF'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name:"Bag",targets:[
 .target(name:"SRCore"), .target(name:"SRSkins",dependencies:["SRCore"]),
 .target(name:"SRSamples",dependencies:["SRCore"],resources:[.copy("Resources/samples.json")]),
 .target(name:"SRStory",dependencies:["SRCore","SRSkins"]),
 .target(name:"QuestifyCore"),
 .testTarget(name:"SRStoryTests",dependencies:["SRStory","SRSamples"]),
 .testTarget(name:"QuestifyCoreTests",dependencies:["QuestifyCore"])],swiftLanguageModes:[.v5])
EOF
swift test --jobs 3 -Xswiftc -use-ld=lld
