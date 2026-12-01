import Foundation
import Metal
import MetalKit
import CoreVideo
import simd
import os

/// Renders CVPixelBuffer (YUV bi-planar) frames to a CAMetalDrawable.
///
/// Uses `CVMetalTextureCache` for zero-copy Y/CbCr planes → MTLTexture, then a
/// simple YUV→RGB shader (BT.709 limited range) to draw a fullscreen quad.
///
/// This file does NOT include the shader source — the Metal shader is compiled
/// from `MetalShader.metal` at package build time via SwiftPM resources.
public final class MetalVideoRenderer {

    private let log = Logger(subsystem: "com.coffic.reelpod", category: "metal.renderer")
    public var device: MTLDevice?
    private var textureCache: CVMetalTextureCache?
    private var commandQueue: MTLCommandQueue?
    private var pipelineState: MTLRenderPipelineState?
    private var vertexBuffer: MTLBuffer?

    public init() {}

    /// Compile the Metal shader and create the render pipeline. Call once after `device` is set.
    public func setup() {
        guard let device = device else {
            log.error("setup() called before device was assigned")
            return
        }
        commandQueue = device.makeCommandQueue()

        // Build a tiny inline vertex buffer (two triangles forming a fullscreen quad).
        let vertices: [Float] = [
            -1.0, -1.0,   0.0, 1.0,  // bottom-left
             1.0, -1.0,   1.0, 1.0,  // bottom-right
            -1.0,  1.0,   0.0, 0.0,  // top-left

            -1.0,  1.0,   0.0, 0.0,  // top-left
             1.0, -1.0,   1.0, 1.0,  // bottom-right
             1.0,  1.0,   1.0, 0.0,  // top-right
        ]
        vertexBuffer = device.makeBuffer(bytes: vertices, length: MemoryLayout<Float>.size * vertices.count, options: [])
        vertexBuffer?.label = "YUVQuadVertices"

        // Create texture cache for Y/CbCr planes
        var cacheOpt: CVMetalTextureCache?
        let result = CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cacheOpt)
        if result != kCVReturnSuccess {
            log.error("CVMetalTextureCacheCreate failed: \(result)")
            return
        }
        textureCache = cacheOpt

        // Build pipeline using default library (which includes MetalShader.metal when bundled).
        // If the shader isn't found, fall back to a no-op pipeline so the view at least clears.
        do {
            let library = try device.makeDefaultLibrary(bundle: .module)
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "yuv_vertex")
            descriptor.fragmentFunction = library.makeFunction(name: "yuv_fragment")
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
            log.info("Metal pipeline ready (with shaders)")
        } catch {
            log.error("Failed to load Metal shader library: \(error). Falling back to clear-only.")
            pipelineState = nil
        }
    }

    /// Render one CVPixelBuffer onto a CAMetalDrawable.
    public func render(pixelBuffer: CVPixelBuffer, to drawable: CAMetalDrawable) {
        if pipelineState == nil { setup() }
        guard let device = device,
              let commandQueue = commandQueue,
              let pipelineState = pipelineState,
              let textureCache = textureCache,
              let vertexBuffer = vertexBuffer,
              let commandBuffer = commandQueue.makeCommandBuffer() else { return }

        // Get width/height
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)

        // Upload Y plane (plane index 0)
        var yTextureOpt: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, textureCache, pixelBuffer, nil,
            .r8Unorm, width, height, 0, &yTextureOpt)
        guard let yTexture = yTextureOpt else { return }

        // Upload CbCr plane (plane index 1 for bi-planar formats).
        // NV12's chroma plane is half the luma resolution (1920×1080 for 4K),
        // so we MUST use the plane's actual dimensions. Using full width/height
        // causes the shader to sample wrong pixels → color artifacts.
        let cbcrWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 1)
        let cbcrHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 1)
        var cbcrTextureOpt: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, textureCache, pixelBuffer, nil,
            .rg8Unorm, cbcrWidth, cbcrHeight, 1, &cbcrTextureOpt)
        guard let cbcrTexture = cbcrTextureOpt else { return }

        let yMTL = CVMetalTextureGetTexture(yTexture)
        let cbcrMTL = CVMetalTextureGetTexture(cbcrTexture)

        guard let pass = commandBuffer.makeRenderCommandEncoder(
            descriptor: makeRenderPassDescriptor(drawable: drawable)
        ) else { return }

        pass.setRenderPipelineState(pipelineState)
        pass.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        pass.setFragmentTexture(yMTL, index: 0)
        pass.setFragmentTexture(cbcrMTL, index: 1)
        pass.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        pass.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func makeRenderPassDescriptor(drawable: CAMetalDrawable) -> MTLRenderPassDescriptor {
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = drawable.texture
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        return descriptor
    }
}