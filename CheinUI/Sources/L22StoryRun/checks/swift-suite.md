# Swift 逻辑包整套测试

**整套没跑。** 这台机器没有 Swift，官方安装包的下载主机 `download.swift.org` 被网络规则挡住，装不上。没有任何测试结果，不能当作通过，也不能当作失败。

- 测的提交：`11002c4709d8e451b2db1ddf07632322ad86f197`（`dice/app-test`）
- 日期：2026-12-23（UTC）
- 系统：Ubuntu 24.04.5 LTS，x86_64
- Swift 版本：无（`swift: command not found`）
- 想装的版本：官方正式版 6.4.4（`swift-6.4.4-RELEASE`，ubuntu24.04）

## 报错原文

`swift --version`：

```
/bin/bash: line 1: swift: command not found
```

访问 `https://download.swift.org/`：

```
curl: (56) CONNECT tunnel failed, response 403
HTTP/1.1 403 Forbidden (agent proxy: no rule or network setting allows this host)
```

下载 `https://download.swift.org/swift-6.4.4-release/ubuntu2404/swift-6.4.4-RELEASE/swift-6.4.4-RELEASE-ubuntu24.04.tar.gz`：

```
curl: (22) The requested URL returned error: 403
```

按任务规定，没有换别的安装途径，也没有改环境的网络设置。

## 各测试目标

`swift build --build-tests` 和 `swift test` 都没有执行，所以没有用例数量。

| 测试目标 | 状态 |
| --- | --- |
| SRCoreTests | 没跑 |
| SRSkinsTests | 没跑 |
| SRStoryTests | 没跑 |
| SRDiceTests | 没跑 |
| SRPetTests | 没跑 |
| SRQuestionsTests | 没跑 |
| SRHealTests | 没跑 |
| SRFeelTests | 没跑 |
| SRPetPickTests | 没跑 |

- 失败的断言：无记录（没跑）。`AcceptStateGapTests` 里三条「已知」失败这次也没有验证。
- 编不过的目标：无记录（没编译）。

## 重跑前要做的

- 在环境的网络设置里放行 `download.swift.org`。
- 工具链要用 6.0 或更新：`Package.swift` 写的是 `swift-tools-version: 6.0`，5.10 读不了这个包。
