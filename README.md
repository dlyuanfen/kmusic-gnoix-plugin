# Kmusic → Gnoix 插件

把 [missuo/kumone](https://github.com/missuo/kumone)（tag **v0.4.0**）做成可导入 Gnoix 的
`.gnoixplugin`，同时产出独立 IPA（IPA 在 `ipa-staging/`，另案）。

## 成品怎么来（先看这段）

**实话先说：成品的二进制不在这个仓库里，也没法在这里编出来。**
这台机器是 Linux，没有 Xcode、没有 Swift、没有 iOS SDK，iOS 的 arm64 framework
只能在 macOS 上编。我认为最好的成品形态，是让成品在 GitHub 的 macOS runner
上自动编出来——你点一下，就能下载到 `.gnoixplugin`，不用自己装 Xcode、不用
手动建工程、不用猜哪一步漏了。

### 推荐：一键构建（不用 Mac）

1. 把本仓库推到你自己的 GitHub 仓库（公开或私有都行）。
2. 打开仓库的 **Actions** 页，点 **Build Kmusic plugin → Run workflow**。
3. 跑完后在 **Artifacts** 里下载 `Kmusic.gnoixplugin`，导入 Gnoix
   （设置 → 插件管理，或放进 `Documents/Plugins`）。

工作流（`.github/workflows/build-plugin.yml`）每次都会：拉 Kumone v0.4.0 和
Gnoix main → 打 KumoneCore 补丁 → 用 XcodeGen 生成工程 →
`xcodebuild` 编 arm64 framework（未签名，侧载时由侧载工具重签）→ 打包并
校验 → 上传产物。跑一次大约十几分钟，具体看 runner。

### 备选：在 Mac 本机编

```sh
# 1. 准备源码（与本仓库平级放两个仓库）
git clone --branch v0.4.0 https://github.com/missuo/kumone.git Kumone
git clone https://github.com/oilycn/Gnoix.git

# 2. 打补丁（见“补丁链”一节；骨架阶段只有 KumonePaths.patch）
cd Kumone && git apply ../kmusic-gnoix-plugin/patches/KumoneCore/KumonePaths.patch && cd ..

# 3. 一键编 + 打包（脚本里会装 XcodeGen、生成工程、编、打包、校验）
cd kmusic-gnoix-plugin && ./scripts/build-plugin.sh
```

产物 `build/Kmusic.gnoixplugin` 就是一个 zip：`manifest.json` +
`KmusicPlugin.framework/KmusicPlugin`。

## 当前状态：骨架（A0）

- 插件身份、工程定义、桥/入口/模块、4 个脚本、工作流、README 已就位。
- 补丁链里只有 `KumonePaths.patch` 落地，其余 13 个是占位（各工作包落地后
  逐个补进 `patches/KumoneCore/`）。在那之前 CI 会在 `git apply` 那一步
  失败——这是故意的，别绕过。
- **没有在 Linux 上编译验证过，也不要声称编过**：本地没有 Xcode；iOS 构建
  只能在 macOS runner 或 Mac 本机上验证。

## 为什么这样设计

- Kumone 0.4.0 的 iOS 核心已经是库：`Sources/Kumone` = `KumoneCore`（SwiftPM
  `.library(name: "KumoneCore")`，iOS 16.0）。插件只链它，不复制上游源码。
- Kumone 0.4.0 是 UIKit 壳（`KumoneRootViewController`，先过算题门再
  `installShell`），没有 SwiftUI 的 `IOSMainWindow`——那是 0.3.x 的东西，
  0.4.0 重构删掉了。插件根视图用 `UIViewControllerRepresentable` 把
  `KumoneRootViewController` 包进宿主的 SwiftUI tab。
- 官方 `MusicPlugin.gnoixplugin`（v1.3.35，`apiVersion: 1`，入口
  `GnoixMusicPlugin`）的符号表证实了插件形态：入口类是 `@objc` 的 NSObject 子类，
  带一个无参 `static func register()`；另有一个实现 `GnoixModuleRegistrar`
  （`registrationOrder` + `register(routing: GnoixHostRouting)`）的类型负责向
  `ModuleRegistry` 登记模块。本仓库照这个形态写。

## 目录

```
kmusic-gnoix-plugin/
├── README.md                  # 本文件
├── manifest.json              # 插件清单（id: kmusic，含 updateURL，走宿主更新）
├── project.yml                # XcodeGen 工程定义（成品工程就从这里生成）
├── .github/workflows/build-plugin.yml   # 一键构建：macOS runner 上出成品
├── Sources/KmusicPlugin/
│   ├── KmusicPluginBridge.swift      # 存储重定向 + 根控制器渲染（插件 target 内）
│   ├── KmusicPluginEntry.swift       # @objc 入口类
│   ├── KmusicModuleRegistrar.swift   # GnoixModuleRegistrar
│   ├── KmusicModule.swift            # GnoixModule：根视图 / 设置 / 生命周期
│   └── KmusicNowPlaying.swift        # 迷你/全屏播放器桥（第二阶段再接）
├── patches/KumoneCore/
│   └── KumonePaths.patch             # 存储目录重定向（KumonePaths 公开化）
├── Resources/
│   ├── Info.plist                    # framework 的 Info.plist（含 Gnoix* 键）
│   ├── QishuiVerificationAssets/     # 汽水验证 React JS（2 个，功能必需）
│   └── QishuiModeIcons/              # 听歌模式图标（48 张 PNG，保险 + 校验）
├── scripts/
│   ├── generate-xcodeproj.sh  # 跑 XcodeGen 生成 KmusicPlugin.xcodeproj
│   ├── build-plugin.sh        # Mac 本机：生成工程 → 编 → 打包 → 校验
│   ├── package-plugin.sh      # 把编好的 framework 打成 .gnoixplugin
│   └── validate-plugin.sh     # 校验 manifest / Info.plist / 二进制
└── work/A0-skeleton/
    └── VERIFICATION.md        # A0 骨架的核对记录（锚点、符号清单、未决问题）
```

## 补丁链（按 KMUSIC_PREP §3 工作链，强制顺序）

```
KumonePaths → QuizGate → PlatformLayer → QishuiLogin → KugouLogin →
QishuiRadio → HomeModules → ClipboardAccount → PathPriority →
LatencyTest → ShellNav → UpdaterDrop → BackgroundDownload → AboutTheme
```

- `KumonePaths`：A0 已落地。存储重定向；与 Antunes 的同名补丁相比多做一步——
  把 `KumonePaths` 改为 public，因为 Kmusic 的桥留在插件 target（见下）。
- `QishuiFix` 不再单列：汽水登录移植时随 `QishuiLogin` 内置 `Bundle(for:)` 修复
  （`QishuiPassportSession` 文件本身已被上游删除，修复随文件移植一起带入）。
- 依赖关系举例：`ClipboardAccount` 的 store 扩展须在 `PlatformLayer` 之后；
  `PathPriority`（改解析、改流）与 `ShellNav`（改渲染）绝不能合批。

## 与 Antunes 1.1.0 的对应关系（也是最大的不同）

| Antunes 1.1.0 | Kmusic（本仓库） |
|---|---|
| 基线 Anyu1014/Antunes 3.1，SwiftUI | 基线 missuo/kumone **v0.4.0，UIKit** |
| 根视图 `IOSMainWindow()`（SwiftUI） | 根控制器 `KumoneRootViewController`（UIKit），`UIViewControllerRepresentable` 包一层 |
| 桥 `AntunesPluginBridge.swift` 拷进 Antunes `Sources/Kumone/`（KumoneCore 模块内部，可调 internal 类型） | 桥 `KmusicPluginBridge.swift` **留在插件 target**，只用 KumoneCore 公开 API；代价是调不到 internal 的 `PlayerService` / `SettingsSheetController`（见未决问题 O-1/O-2） |
| `KumonePaths.patch`：internal 即可 | `KumonePaths.patch`：把类型与 `overrideApplicationSupport` 改为 **public** |
| 顶栏胶囊 + 小房子胶囊定义在桥里（SwiftUI） | 胶囊的 UIKit 定义不在桥里，A10 组以 `KmusicShellUI.swift` 提供 |
| 11 个补丁（KumonePaths → HousePlayer） | 14 个补丁链（KumonePaths + 13 个工作包；QishuiFix 并入 QishuiLogin） |
| manifest 无 `updateURL`（故检测不到更新） | manifest 有 `updateURL`，走宿主 `PluginUpdateService` 更新，插件不写检查器 |
| 平台：网易云 / QQ / 酷狗 / 汽水 / 波点 | 平台：酷狗 / 汽水（+ 网易云保留为可切换平台，见 KMUSIC_PREP §6 问题 2 的后续决定） |
| 主题色：宿主 accentColor（显蓝） | 主题色：`NativeTheme.accent` 改绿 #1B8647；根视图**不**套宿主 tint |

## 构建后核对

CI 跑完、下载产物后核对（`validate-plugin.sh` 只验 manifest / Info.plist /
二进制，不数资源——与 Antunes 1.1.0 staging 一致，见 VERIFICATION.md §5）：

- manifest：id `kmusic` / version `1.0.0` / name `Kmusic` /
  entryClass `KmusicPluginEntry` / apiVersion 1 / 有 `updateURL`。
- Qishui 资源进包：framework 内 `QishuiVerificationAssets` 2 个 JS、
  `QishuiModeIcons` 48 张 PNG。
- framework 为 arm64 Mach-O；记录 Gnoix PluginKit 实际提交。

## 这个仓库故意没做的事

- **没包含 Kumone / Gnoix 的源码**：只引用本地 checkout 的路径，避免把
  LGPL-3.0 的 Kumone 代码和 AGPL-3.0 的 Gnoix 宿主代码混进本仓库。
  工作流每次从上游现拉，产物永远对应拉取时的上游代码。
- **没放一个假的二进制**：这里没有任何“看起来像成品、实际不能用”的
  `.gnoixplugin`。能导入 Gnoix 的那个文件，只能由 macOS runner 或你的 Mac
  编出来，见上面两条路径。
- **没绕过登录 / 账号体系**：酷狗、汽水（+ 网易云）的登录与凭证仍走
  Kumone 自己的 `AccountStore` / 平台 auth store（Keychain），
  只是数据目录被重定向到宿主给的 `context.storage.dataDirectory`。
- **没接宿主迷你播放器**：第一版 `ModuleRegistry.nowPlaying` 留空，音乐只在
  插件 tab 内播；接上是第二阶段，见 `KmusicNowPlaying.swift`。
- **没动 StemKit / CarPlay**：StemKit 是 macOS 专用的 MLX 人声分离；
  CarPlay 默认就是关的（不上 entitlement、不跑 configure 脚本）。

## 许可证

- 本仓库新增的代码建议用 MIT（与 Gnoix `PluginKit` 一致）。
- Kumone 本体 LGPL-3.0；分发插件时要保留声明并按要求提供对应源码
  （与 Antunes 插件仓库的做法一致）。
- 各音乐平台接口均为非官方实现，与平台官方无关，仅供个人学习与自用。
