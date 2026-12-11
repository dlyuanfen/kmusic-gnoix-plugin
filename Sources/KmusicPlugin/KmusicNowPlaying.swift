import Combine
import SwiftUI
import GnoixPluginKit

// 宿主迷你播放器桥：第二阶段再接。
//
// 宿主通过 GnoixNowPlayingProviding 渲染迷你播放器：
//   hasTrack / trackChangedPublisher / makeMiniPlayerView() / makeFullPlayerPresenter()
// 它不认识 PlayerService，所以 hasTrack 与曲目变化必须由 KumoneCore 内部的
// 桥接出来（PlayerService 是 internal，只能读 PlayerService.shared.$currentTrack
// / .$isPlaying；0.4.0 里 currentTrack 在 PlayerService.swift:142，
// hasCurrentTrack 在 :204——都在 KumoneCore 内部）。
//
// 第一版故意不接：ModuleRegistry.nowPlaying 留空，宿主就不显示迷你播放器，
// 音乐只在插件 tab 内播。这个文件先把适配器的形状定下来，
// 等内部桥里补上 currentTrackPublisher 再把 TODO 换成真实现，
// 不要为了“看起来完整”先编一个假的 hasTrack。
@MainActor
public final class KmusicNowPlayingBridge: GnoixNowPlayingProviding {

    public var hasTrack: Bool {
        // TODO(phase 2): KmusicPluginBridge（内部桥）.hasCurrentTrack
        false
    }

    public var trackChangedPublisher: AnyPublisher<Bool, Never> {
        // TODO(phase 2): KmusicPluginBridge（内部桥）.currentTrackChangedPublisher
        //   （PlayerService.shared.$currentTrack.map { $0 != nil }）
        Just(false).eraseToAnyPublisher()
    }

    public func makeMiniPlayerView() -> AnyView {
        // TODO(phase 2): 复用 Features/IOSMiniPlayerView+iOS.swift 的迷你条
        //   （0.4.0 是 UIKit，没有 Antunes 3.1 的 SwiftUI PlayerBar），
        //   由内部桥在 KumoneCore 里包出来。
        AnyView(EmptyView())
    }

    public func makeFullPlayerPresenter() -> AnyView {
        // TODO(phase 2): 复用 Features/Player/NowPlayingCardController+iOS.swift
        //   （0.4.0 的全屏播放器是 UIKit 卡片控制器，不是 SwiftUI NowPlayingView），
        //   由内部桥在 KumoneCore 里包出来。
        AnyView(EmptyView())
    }
}
