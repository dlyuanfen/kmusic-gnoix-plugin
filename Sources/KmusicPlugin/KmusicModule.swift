import SwiftUI
import UIKit
import GnoixPluginKit
import KumoneCore

// Kmusic 在 Gnoix 里的模块本体。
//
// 只依赖 GnoixModuleContext 注入的服务，不直接摸全局单例——这是 GnoixModule
// 协议的要求，也是本模块唯一被允许的宿主交互面：
//   context.storage.dataDirectory / cacheDirectory  -> 见 KmusicRootView
//   context.logger                                  -> 记启动/卸载
//   context.preferences / theme / network           -> 第一版先不接，
//                                                      细粒度接入以后再说
//
// PlayerService / SettingsSheetController 在 KumoneCore 里是 internal，
// 插件 target 访问不到；经 patches/KumoneCore/InternalBridge.patch 里的
// KmusicInternalBridge（public，KumoneCore 模块内部文件）包出来再调
// （Antunes 1.1.0 的 AntunesPluginBridge.swift 同款做法）。
@MainActor
public final class KmusicModule: GnoixModule {

    public static var descriptor: GnoixModuleDescriptor {
        GnoixModuleDescriptor(
            id: "kmusic",
            title: "Kmusic",
            iconSystemName: "music.note",
            order: 30,
            version: "1.0.0"
        )
    }

    // 后台音频是音乐模块的核心能力；largeCache 对应下载与 FLAC 缓存。
    // 注意：不要声明 localNetwork——Kmusic 的音源走普通 HTTPS，
    // 不需要局域网投屏那类能力。
    public static var capabilities: Set<GnoixCapability> {
        [.backgroundAudio, .largeCache]
    }

    private var context: GnoixModuleContext?
    private var activated = false

    public init() {}

    public func makeRootView(context: GnoixModuleContext) -> AnyView {
        self.context = context
        context.logger.log("Kmusic module root view created", level: .info, tag: "kmusic")
        return AnyView(KmusicRootView(context: context))
    }

    public func makeSettingsView(context: GnoixModuleContext) -> AnyView? {
        // 经内部桥包出 UIKit 设置页（SettingsSheetController 是 internal，
        // 插件 target 构造不出来）；再用 UIViewControllerRepresentable 包一层，
        // 与 KmusicRootView 同款做法。
        AnyView(KmusicSettingsView())
    }

    public func moduleDidActivate() {
        activated = true
        // 只恢复前台轮询（歌词、下载进度在 KumoneRootViewController 内部处理）。
        // 不要在这里重建播放器，也不要自动开始播放。
        context?.logger.log("Kmusic module activated", level: .info, tag: "kmusic")
    }

    public func moduleDidDeactivate() {
        activated = false
        // 切走 tab 不等于停音乐：不断播，只记一次播放进度检查点
        // （Antunes 1.1.0 同款做法，经 KmusicInternalBridge 调）。
        KmusicInternalBridge.checkpointPlayback()
        context?.logger.log("Kmusic module deactivated", level: .info, tag: "kmusic")
    }

    public func moduleWillUnload() {
        // 卸载前记一次播放进度检查点，不断播。
        KmusicInternalBridge.checkpointPlayback()
        context?.logger.log("Kmusic module unloading", level: .info, tag: "kmusic")
        context = nil
    }
}

// MARK: - 设置页包装（与 KmusicRootView 同款 UIViewControllerRepresentable 做法）

private struct KmusicSettingsView: View {
    var body: some View {
        KmusicSettingsViewControllerWrapper()
    }
}

private struct KmusicSettingsViewControllerWrapper: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        KmusicInternalBridge.makeSettingsViewController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
