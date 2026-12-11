import SwiftUI
import UIKit
import GnoixPluginKit
import KumoneCore

// KmusicPluginBridge — 插件 target 内的桥（与 Antunes 的做法不同，见下）。
//
// Antunes 1.1.0 的桥（AntunesPluginBridge.swift）是拷进 Antunes
// Sources/Kumone/ 的 KumoneCore 模块内部文件，才能访问 PlayerService /
// AccountStore / SettingsView 这些 internal 类型。Kmusic 不照抄那条路：
// 本文件留在插件 target（Sources/KmusicPlugin/），只用 KumoneCore 的公开 API，
// 因此它只负责两件事——存储重定向与根控制器渲染。顶栏胶囊 / 小房子胶囊的
// UIKit 定义不在这里，A10 组以 KmusicShellUI.swift 提供。
//
// 代价与已解决项（见 work/A0-skeleton/VERIFICATION.md 未决问题 O-1/O-2，
//   组装时已由 patches/KumoneCore/InternalBridge.patch 解决）：
//   * PlayerService 在 Kumone 0.4.0 里是 internal（Core/Player/PlayerService.swift:122），
//     插件 target 调不到 pause() / checkpointPlayback()；KmusicInternalBridge
//     （KumoneCore 模块内部的 public enum）包出来再调，生命周期里记检查点。
//   * 设置页 SettingsSheetController 同样是 internal（Features/Pages/
//     SettingsViewController+iOS.swift:10）；同样经内部桥包出，
//     KmusicModule.makeSettingsView 不再返回 nil。
//   * 存储重定向依赖 patches/KumoneCore/KumonePaths.patch：它把 KumonePaths
//     改为 public 并公开 overrideApplicationSupport，否则本文件编不过。

@MainActor
public enum KmusicPluginBridge {

    private static var storageConfigured = false

    /// 宿主给的插件专属目录。由 KmusicRootView 在根控制器建出来之前调一次。
    /// 注意时序：KumonePaths 是在各 store 的 static let 初始化时读的，
    /// 所以必须在 KumoneRootViewController.viewDidLoad 触发
    /// DownloadManager.start() / account.bootstrap() 之前设好；设晚了，
    /// 本次启动的 store 还是旧目录。configureStorage 是幂等的，重复调用无害。
    public static func configureStorage(dataDirectory: URL, cacheDirectory: URL) {
        guard !storageConfigured else { return }
        storageConfigured = true
        KumonePaths.overrideApplicationSupport = dataDirectory
        // cacheDirectory 目前只记下来备查：Kumone 的图片/网络缓存
        // 走 KumonePaths.imageCache / networkCache，仍以 Bundle.main.bundleIdentifier
        // 拼路径；要彻底重定向缓存，第二阶段再改那两处（与 Antunes 同款遗留）。
        _ = cacheDirectory
    }

    /// 插件根控制器：Kumone 0.4.0 的 iOS 根。
    /// 0.4.0 是 UIKit，没有 IOSMainWindow（SwiftUI 根视图已随 0.4.0 重构删除）；
    /// 根是公开的 KumoneRootViewController（UIViewController），先过算题门
    /// 再 installShell（iPhone 用 IOSPhoneShellController，iPad 用
    /// IOSSplitShellController，以 child VC 嵌入）。算题门由 A1 组绕过。
    public static func makeRootViewController() -> KumoneRootViewController {
        KumoneRootViewController()
    }
}

// MARK: - 根视图：SwiftUI 宿主 ↔ UIKit 根控制器的适配层

/// GnoixModule 协议要求根视图是 AnyView，而 Kumone 0.4.0 的根是 UIKit 的
/// KumoneRootViewController，所以这里用 UIViewControllerRepresentable 包一层。
///
/// 只做三件宿主相关的事，不改 Kumone 的界面逻辑：
///
/// 1. 存储重定向：在 makeUIViewController 里、根控制器的 view 第一次被访问
///    （viewDidLoad → installShell → startServices）之前，把宿主给的
///    dataDirectory 交给桥。makeUIViewController 在 view 加载之前跑，
///    时序上是安全的；configureStorage 自带 once 位，多次创建也只设一次。
/// 2. 主题：刻意不加 .tint(context.theme.accentColor)。Kumone 0.4.0 的主题色
///    是 NativeTheme.accent（改绿后 #1B8647，见 KMUSIC_PREP §2b），根视图
///    自己在 viewDidLoad 里设 view.tintColor = NativeTheme.accent；照抄
///    AntunesRootView 的宿主 tint 会让宿主蓝色覆盖自定绿。
/// 3. 不接管 scenePhase：宿主切 tab 不会触发 .background，
///    KumoneRootViewController 内部的 PlaybackLifecycle 按前台语义跑即可。
public struct KmusicRootView: View {

    private let context: GnoixModuleContext

    public init(context: GnoixModuleContext) {
        self.context = context
    }

    public var body: some View {
        KmusicRootViewControllerWrapper(context: context)
    }
}

private struct KmusicRootViewControllerWrapper: UIViewControllerRepresentable {

    let context: GnoixModuleContext

    func makeUIViewController(context: Context) -> KumoneRootViewController {
        KmusicPluginBridge.configureStorage(
            dataDirectory: self.context.storage.dataDirectory,
            cacheDirectory: self.context.storage.cacheDirectory
        )
        return KmusicPluginBridge.makeRootViewController()
    }

    func updateUIViewController(_ uiViewController: KumoneRootViewController, context: Context) {}
}
