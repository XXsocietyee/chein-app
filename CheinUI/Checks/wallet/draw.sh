#!/usr/bin/env bash
# 画票夹那几张图。没编译、没跑（云端没有 Swift）。
# 用法：draw.sh <源码目录> <输出目录>。源码目录是一份检出的根，或它里面的 CheinUI。画法永远用本脚本旁边的 WalletShot.swift。
# 中间产物按内容放在 ${WALLET_BUILD:-$TMPDIR/wallet-build}，源码没变就不重编；没改过的模块，改前改后共用一份。
set -euo pipefail
[ $# -eq 2 ] || { echo "用法：draw.sh <源码目录> <输出目录>" >&2; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
if [ -d "$1/CheinUI/Sources" ]; then src="$(cd "$1/CheinUI/Sources" && pwd)"
elif [ -d "$1/Sources/L13Orders" ]; then src="$(cd "$1/Sources" && pwd)"
else echo "这里没有 CheinUI/Sources：$1" >&2; exit 2; fi
command -v xcrun >/dev/null || { echo "要在装了 Xcode 的 Mac 上跑" >&2; exit 2; }
tmp="${TMPDIR:-/tmp}"; work="${WALLET_BUILD:-${tmp%/}/wallet-build}"; mkdir -p "$work" "$2"; work="$(cd "$work" && pwd)"; out="$(cd "$2" && pwd)"
flags=(-disable-sandbox -package-name cheinui -target arm64-apple-macosx14.0 -swift-version 5 -j 4 -Onone -D DEBUG)
compile() { xcrun --sdk macosx swiftc "${flags[@]}" "$@"; }
base="$(xcrun --sdk macosx swiftc --version 2>&1; xcrun --sdk macosx --show-sdk-version; cat "$here/draw.sh")"
# 内容的指纹：第一个参数是目录，后面是要一起算进去的字
key() { local dir="$1"; shift; { printf '%s\n' "$base" "$@"; cd "$dir"; find . -name '*.swift' -type f | LC_ALL=C sort | tr '\n' '\0' | xargs -0 shasum -a 256; } | shasum -a 256 | cut -c1-16; }

# lib <模块> <要一起带的资源目录，没有就空着> [依赖的产物目录…]：编成静态库，产物目录放进 $made
lib() {
  local name="$1" res="$2"; shift 2
  local dir="$src/$name" use=() d f files=()
  made="$work/$name-$(key "$dir" "$res" "$@")"
  [ -f "$made/done" ] && { echo "已有 $name"; return; }
  echo "在编 $name"; mkdir -p "$made"
  for d in "$@"; do use+=(-I "$d"); done
  while IFS= read -r f; do files+=("$f"); done < <(find "$dir" -name '*.swift' -type f | LC_ALL=C sort)
  if [ -n "$res" ]; then
    # SwiftPM 平时自动补的那一句 Bundle.module
    mkdir -p "$made/$name.bundle"; cp -R "$dir/$res" "$made/$name.bundle/"
    printf 'import Foundation\nextension Foundation.Bundle {\n    static let module = Bundle(path: "%s")!\n}\n' "$made/$name.bundle" > "$made/ResourceBundle.swift"
    files+=("$made/ResourceBundle.swift")
  fi
  compile -parse-as-library -emit-library -static -emit-module -module-name "$name" -module-link-name "$name" \
    -emit-module-path "$made/$name.swiftmodule" -o "$made/lib$name.a" ${use[@]+"${use[@]}"} "${files[@]}"
  touch "$made/done"
}

lib CheinDesign Fonts; design="$made"
lib CheinAssets assets; assets="$made"
lib CheinRoute "" "$design"; route="$made"

app="$work/WalletShot-$(key "$src/L13Orders" "$design" "$assets" "$route" "$(shasum -a 256 < "$here/WalletShot.swift")")"
if [ -f "$app/done" ]; then echo "已有 WalletShot"; else
  echo "在编 WalletShot"; mkdir -p "$app"; files=("$here/WalletShot.swift")
  # CouponViews.swift 直接 import UIKit，Mac 上编不了；WalletShot.swift 里有两个空页顶名字
  while IFS= read -r f; do files+=("$f"); done < <(find "$src/L13Orders" -name '*.swift' -type f ! -name CouponViews.swift | LC_ALL=C sort)
  compile -parse-as-library -module-name L13Orders -o "$app/WalletShot" -I "$design" -L "$design" -I "$assets" -L "$assets" -I "$route" -L "$route" "${files[@]}"
  touch "$app/done"
fi
# 上一次画的先拿走，免得这次没画成还留着旧图
rm -f "${out:?}"/[1-6]-*.png
"$app/WalletShot" "$out"
