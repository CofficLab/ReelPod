#if os(iOS)
import UIKit
import Metal
import CoreVideo
import QuartzCore
import os

    /// iOS UIView that hosts a CAMetalLayer for zero-copy display of CVPixelBuffer frames.
    ///
    /// Used by the iOS HEVC self-render pipeline as a replacement for
    /// `AVSampleBufferDisplayLayer`, which has known issues rendering
    /// VideoToolbox-decoded Metal-compatible IOSurface-backed NV12 pixel buffers
    /// (see OpenRadar #15428). A `CADisplayLink` drives vsync-locked draws.
    ///
    /// Usage: set `player.onVideoFrame` to forward decoded CVPixelBuffer from
    /// `IOSHEVCPlayer` into `setPixelBuffer()`. Call `setVideoSize(_:)` once
    /// after the session is ready so the drawable keeps the video's aspect
    /// ratio (no horizontal squashing into the host view's bounds).
    public final class IOSMetalVideoView: UIView {

    public let metalLayer = CAMetalLayer()
    private let log = Logger(subsystem: "com.coffic.reelpod", category: "ios.metal.view")
    private var displayLink: CADisplayLink?
    private var pendingPixelBuffer: CVPixelBuffer?
    private let pixelBufferLock = NSLock()
    private let renderer = MetalVideoRenderer()

    /// Video's original dimensions. Set by the SwiftUI wrapper via
    /// `setVideoSize(_:)`. Used in `layoutSubviews` to compute a letterboxed
    /// drawableSize so the shader's fullscreen quad maps 1:1 to the video.
    private var videoSize: CGSize = .zero

    // MARK: - Init

    public override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func commonInit() {
        backgroundColor = .black
        isOpaque = true
        clipsToBounds = true

        // Use CAMetalLayer as the CoreAnimation backing layer so UIView sizing
        // automatically drives drawableSize.
        layer.addSublayer(metalLayer)
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = false
        metalLayer.contentsScale = UIScreen.main.scale
        metalLayer.isOpaque = true
        metalLayer.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)

        if let device = MTLCreateSystemDefaultDevice() {
            renderer.device = device
            metalLayer.device = device
        }
        renderer.setup()

        startDisplayLink()
        log.info("IOSMetalVideoView initialized")
    }

    deinit {
        stopDisplayLink()
    }

    // MARK: - Video size

    /// Set the video's original dimensions. The drawableSize is adjusted on the
    /// next layout pass to match this aspect ratio (letterboxed within bounds).
    public func setVideoSize(_ size: CGSize) {
        videoSize = size
        setNeedsLayout()
        log.info("setVideoSize: \(Int(size.width))x\(Int(size.height))")
    }

    // MARK: - Layout

    public override func layoutSubviews() {
        super.layoutSubviews()
        let scale = UIScreen.main.scale
        let boundsSize = bounds.size

        // Compute a drawable size that preserves the video's aspect ratio,
        // centered within bounds (letterbox/pillarbox). Without this the
        // shader's fullscreen quad stretches the video into the host view's
        // aspect, squashing 16:9 content into e.g. 19.5:9 iPhone screens.
        let targetSize: CGSize
        if videoSize.width > 0, videoSize.height > 0 {
            let videoAspect = videoSize.width / videoSize.height
            let viewAspect = boundsSize.width / boundsSize.height
            if videoAspect > viewAspect {
                // Video is wider: fit to width, pillarbox height
                targetSize = CGSize(width: boundsSize.width, height: boundsSize.width / videoAspect)
            } else {
                // Video is taller (or same): fit to height, letterbox width
                targetSize = CGSize(width: boundsSize.height * videoAspect, height: boundsSize.height)
            }
            // Center within bounds
            let originX = (boundsSize.width - targetSize.width) / 2
            let originY = (boundsSize.height - targetSize.height) / 2
            metalLayer.frame = CGRect(origin: CGPoint(x: originX, y: originY), size: targetSize)
        } else {
            metalLayer.frame = bounds
            targetSize = boundsSize
        }
        metalLayer.drawableSize = CGSize(width: targetSize.width * scale, height: targetSize.height * scale)
    }

    // MARK: - Submit frames

    /// Submit a decoded video frame for display on the next vsync.
    /// The CVPixelBuffer must remain valid until the next call (typically 16ms).
    public func setPixelBuffer(_ pixelBuffer: CVPixelBuffer) {
        pixelBufferLock.lock()
        pendingPixelBuffer = pixelBuffer
        pixelBufferLock.unlock()
        if setPixelBufferCallCount == 0 {
            let w = CVPixelBufferGetWidth(pixelBuffer)
            let h = CVPixelBufferGetHeight(pixelBuffer)
            log.info("setPixelBuffer: first call \(w)x\(h)")
        }
        setPixelBufferCallCount += 1
    }
    private var setPixelBufferCallCount = 0

    // MARK: - Display link

    private func displayLinkTick() {
        pixelBufferLock.lock()
        let pb = pendingPixelBuffer
        pixelBufferLock.unlock()
        guard let pb else { return }
        let layer = metalLayer
        guard let drawable = layer.nextDrawable() else {
            if drawableFailureCount == 0 {
                let boundsW = Int(layer.bounds.width)
                let boundsH = Int(layer.bounds.height)
                let drawW = Int(layer.drawableSize.width)
                let drawH = Int(layer.drawableSize.height)
                let devName = layer.device?.name ?? "nil"
                log.error("nextDrawable nil bounds=\(boundsW)x\(boundsH) drawableSize=\(drawW)x\(drawH) device=\(devName)")
            }
            drawableFailureCount += 1
            return
        }
        renderer.render(pixelBuffer: pb, to: drawable)
        renderSuccessCount += 1
        if renderSuccessCount == 1 {
            log.info("first render: drawable=\(Int(drawable.texture.width))x\(Int(drawable.texture.height))")
        }
    }
    private var drawableFailureCount = 0
    private var renderSuccessCount = 0

    private func startDisplayLink() {
        let link = CADisplayLink(target: self, selector: #selector(displayLinkFired(_:)))
        link.preferredFramesPerSecond = 0  // match display's native rate
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func displayLinkFired(_ link: CADisplayLink) {
        displayLinkTick()
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }
}
#endif
