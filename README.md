# 灵动岛工程（iPhone 14 · 免 Mac 出 IPA）

## 最快路径：GitHub Actions 出 IPA（不用 Mac）

1. 在 GitHub 建一个**私有仓库**
2. 把本目录（含 `.github`）整个推上去：

```bash
git init
git add -A
git commit -m "island"
git branch -M main
git remote add origin https://github.com/你的用户名/仓库名.git
git push -u origin main
```

3. 推上去后 Actions 自动跑（`Build Unsigned IPA`），约 3 分钟
4. 进 Actions → 最新一次 run → 底部 **Artifacts** → 下载 `DynamicIslandDemo-unsigned-ipa.zip`
5. 解压得 `DynamicIslandDemo.ipa`（**未签名**）→ 用 Sideloadly / ESign / TrollStore 签

> 仓库如果不想公开，注意免费账户的 Actions 额度：私有库每月 2000 分钟，macOS 机按 10 倍计费，单次约 30 分钟额度，够跑几十次。

## 手动触发

Actions 页面 → 左侧 `Build Unsigned IPA` → `Run workflow`。改了代码也可以只点这个，不用重新推。

## 工程结构

```
project.yml                  XcodeGen 工程描述（CI 用它生成 .xcodeproj）
.github/workflows/build.yml  构建流水线
App/
  DynamicIslandDemoApp.swift 入口
  ContentView.swift          实时活动控制台
  PiPIsland.swift            顶部悬浮胶囊（画中画，含静音保活）
Shared/
  ActivityAttributes.swift   App + Widget 共享数据结构
Widget/
  DemoWidgets.swift          锁屏配送卡 + 计时器卡
```

`Info.plist` 由 XcodeGen 按 `project.yml` 里的 `info.properties` 自动生成，不用手写。

关键键已配好：
- `UIBackgroundModes: [audio]` —— 画中画悬浮层保活必需
- `NSSupportsLiveActivities: true`
- `NSSupportsLiveActivitiesFrequentUpdates: true`

## 三种方案对照（iPhone 14）

| 方案 | 顶部胶囊 | 锁屏卡片 | 浮在其它 App 上 |
|---|---|---|---|
| ActivityKit 实时活动 | ❌ 系统不渲染 | ✅ | — |
| 画中画悬浮层 | ✅ 可拖到顶部 | ❌ | ✅ |
| 网页快捷方式 | ❌ | ❌ | ❌ |

iPhone 14 是刘海屏，屏幕没有开孔，`DynamicIsland` 视图在 14 上不会创建。这是硬件限制。

## 悬浮层操作

- 进 App → 右上角「悬浮胶囊」→ 选形态与尺寸 → 「启动悬浮胶囊」
- 出现画中画窗口后**手指按住直接拖**，iOS 不给坐标 API，位置只能手拖
- 贴边自动吸附，系统记住上次位置
- 开锁屏实时活动：控制台里点「开始配送活动」→ 锁屏即可看到

## 本机限制（已验证）

- Windows 无法编译：无 iOS SDK，`xcodebuild` 仅 macOS 提供，`未执行` 本地构建
- 上架 App Store 会被拒（PiP 滥用），自签 / AltStore / TrollStore 正常使用

签名细节见 `自签说明.md`。
