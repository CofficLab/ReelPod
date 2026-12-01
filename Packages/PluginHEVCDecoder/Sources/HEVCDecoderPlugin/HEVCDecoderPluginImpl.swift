#if os(macOS)
import Foundation
import ReelPodMPVKit
import KernelCore
import ProviderReelPod
import ReelPodSuperLogKit
import os
import SwiftUI

/// HEVCDecoderPlugin — SuperPlugin that exposes the HEVC player engine.
///
/// Registers a `HEVCDecoderProviding` service on the kernel. `PlaybackPluginImpl`
/// queries this service to decide whether to route playback through AVPlayer or
/// the VideoToolbox-based HEVC engine.
@MainActor
public final class HEVCDecoderPluginImpl: SuperPlugin, SuperLog {

    public nonisolated static let emoji = "🎞️"
    public nonisolated static let author = "HEVCDecoderPluginImpl"
    public nonisolated static let verbose = false
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.hevc")

    public nonisolated let id = "hevc-decoder"
    public nonisolated let order = 250
    public nonisolated static let displayName = "HEVC Decoder"
    public nonisolated var displayName: String { Self.displayName }

    /// HEVC 解码引擎被 PlaybackPlugin 依赖：必需，不可被禁用。
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(
            id: id,
            name: Self.displayName,
            description: "基于 VideoToolbox 的 HEVC 硬件解码引擎。",
            category: .core,
            policy: .required
        )
    }

    /// The HEVCVideoPlayer instance.
    public let hevcPlayer = HEVCVideoPlayer()

    public init() {}

    public func onBoot(kernel: KernelCoreContainer) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)Registering HEVC decoder plugin")
        }
        try kernel.registerProvider(HEVCDecoderPluginProviding.self, self)
        HardwareDecodeCapabilities.shared.checkCapabilities()

        // Eagerly warm up the HEVC decoder pool before VLCKit (transitively
        // linked) can claim it. We start a play on a dummy URL (which will
        // fail to load, but the decoder pool will be warm) — actually, since
        // we don't have a guaranteed HEVC file, we skip the warmup.
        //
        // KNOWN ISSUE: VLCKit's HEVC decoder collides with our VideoToolbox
        // session. The persistent -12906 kVTVideoDecoderNotAvailableNow error
        // is caused by VLCKit holding the only hardware HEVC decoder on M2 Pro.
        // Production fix: decouple VLCKit from the main binary (separate process
        // or dynamic dylib loaded on demand).
        if Self.verbose {
            Self.logger.info("\(Self.t)HEVC decoder plugin registered")
        }
    }
}

extension HEVCDecoderPluginImpl: HEVCDecoderPluginProviding {

    /// Exposes the player as AnyObject per protocol requirement.
    public var player: AnyObject {
        hevcPlayer
    }

    /// Returns true if the local Mac supports HEVC hardware decoding.
    /// If false, the plugin falls back to AVPlayer for HEVC files.
    public var isHEVCSupported: Bool {
        HardwareDecodeCapabilities.shared.isHEVCHardwareDecodeSupported
    }
}
#endif
