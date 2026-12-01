#if os(macOS)
import AppKit
import Metal
import CoreVideo
import os

/// NSView that hosts a CAMetalLayer for zero-copy display of CVPixelBuffer frames.
///
/// Usage: set `player.onVideoFrame` to forward decoded CVPixelBuffer from FFmpeg into
/// `setPixelBuffer()`. The view uses `CVDisplayLink` to vsync the next drawable swap.
public final class MetalVideoView: NSView {

    public let metalLayer = CAMetalLayer()
    private let log = Logger(subsystem: "com.coffic.reelpod", category: "metal.view")
    private var displayLink: CVDisplayLink?
    private var pendingPixelBuffer: CVPixelBuffer?
    private let pixelBufferLock = NSLock()
    private weak var renderer: MetalVideoRenderer?

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer = metalLayer
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = false
        metalLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0
        metalLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        metalLayer.isOpaque = true
        metalLayer.backgroundColor = CGColor.black

        let r = MetalVideoRenderer()
        if let device = MTLCreateSystemDefaultDevice() {
            r.device = device
            metalLayer.device = device
        }
        renderer = r
        startDisplayLink()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        stopDisplayLink()
    }

    public override func setBoundsSize(_ newSize: NSSize) {
        super.setBoundsSize(newSize)
        metalLayer.drawableSize = CGSize(width: newSize.width, height: newSize.height)
    }

    /// Submit a decoded video frame for display on the next vsync.
    /// The CVPixelBuffer must remain valid until the next call (typically 16ms).
    public func setPixelBuffer(_ pixelBuffer: CVPixelBuffer) {
        pixelBufferLock.lock()
        pendingPixelBuffer = pixelBuffer
        pixelBufferLock.unlock()
    }

    /// Called from CVDisplayLink callback at the display's vsync rate.
    private func displayLinkTick() {
        pixelBufferLock.lock()
        let pb = pendingPixelBuffer
        pixelBufferLock.unlock()
        guard let pb, let renderer = renderer else { return }

        guard let drawable = metalLayer.nextDrawable() else { return }
        renderer.render(pixelBuffer: pb, to: drawable)
    }

    private func startDisplayLink() {
        CVDisplayLinkCreateWithActiveCGDisplays(&displayLink)
        guard let displayLink = displayLink else { return }

        let callback: CVDisplayLinkOutputCallback = { (_, _, _, _, _, contextPtr) -> CVReturn in
            guard let contextPtr = contextPtr else { return kCVReturnSuccess }
            let view = Unmanaged<MetalVideoView>.fromOpaque(contextPtr).takeUnretainedValue()
            view.displayLinkTick()
            return kCVReturnSuccess
        }
        let opaqueSelf = Unmanaged.passUnretained(self).toOpaque()
        CVDisplayLinkSetOutputCallback(displayLink, callback, opaqueSelf)
        CVDisplayLinkStart(displayLink)
    }

    private func stopDisplayLink() {
        guard let displayLink = displayLink else { return }
        CVDisplayLinkStop(displayLink)
        self.displayLink = nil
    }
}
#endif