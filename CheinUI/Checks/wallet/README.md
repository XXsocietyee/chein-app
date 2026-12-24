# 票夹改前改后对照：按下「开始游戏」之前，票夹要一个像素不差。Mac 上跑（要 Xcode、Python 3 和 Pillow）；`WalletShot.swift`、`draw.sh` 没编译、没跑过。

    git worktree add ../before origin/dice/app-test && git worktree add ../after origin/dice/app-wire
    CheinUI/Checks/wallet/draw.sh ../before /tmp/w/before && CheinUI/Checks/wallet/draw.sh ../after /tmp/w/after
    python3 CheinUI/Checks/wallet/diff.py /tmp/w/before /tmp/w/after   # 要六张都「一样」；不同的看 /tmp/w/after-diff
    python3 CheinUI/Checks/wallet/lines.py                             # 逐行查源码，要「0 条不过」
先看一眼图本身：不是空白，第 2 张停在中间那张。报「票没转到中间」就给两次 `draw.sh` 都加 `WALLET_HOST=window` 重画。
图里没有：导航条、真的滚动、iOS 垫在票下的空视图、字真的变大（Mac 的字号不跟着变，只换大字号排版）、按下以后；这些要在 iOS 上看。
