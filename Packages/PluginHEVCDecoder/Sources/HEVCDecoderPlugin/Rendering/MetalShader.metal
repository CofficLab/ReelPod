#include <metal_stdlib>
using namespace metal;

// Vertex shader: passes through two-triangle quad with UV coordinates.
struct VertexIn {
    float2 position [[attribute(0)]];
    float2 uv [[attribute(1)]];
};

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

vertex VertexOut yuv_vertex(uint vid [[vertex_id]],
                              constant float *vertices [[buffer(0)]]) {
    // Each vertex: 4 floats (x, y, u, v). 6 vertices total (two triangles).
    float4 v = float4(vertices[vid * 4 + 0], vertices[vid * 4 + 1], 0.0, 1.0);
    VertexOut out;
    out.position = float4(v.x, v.y, 0.0, 1.0);
    out.uv = float2(vertices[vid * 4 + 2], vertices[vid * 4 + 3]);
    return out;
}

// Fragment shader: YUV (NV12 bi-planar, BT.709 FULL RANGE) → BGRA.
//
// Bluey 4K HEVC and most modern encoders produce full-range YUV (Y∈[0,255],
// UV∈[0,255] with 128 as neutral chroma), so we use full-range coefficients
// directly: Y is passed as-is (no scaling), Cb/Cr are centered at 0.5.
//
// BT.709 full-range YUV→RGB:
//   R = Y + 1.5748 * Cr
//   G = Y - 0.1873 * Cb - 0.4681 * Cr
//   B = Y + 1.8556 * Cb
fragment float4 yuv_fragment(VertexOut in [[stage_in]],
                              texture2d<float, access::sample> yTexture [[texture(0)]],
                              texture2d<float, access::sample> cbcrTexture [[texture(1)]]) {
    constexpr sampler s(address::clamp_to_edge, filter::linear);

    float y = yTexture.sample(s, in.uv).r;
    float2 cbcr = cbcrTexture.sample(s, in.uv).rg;

    // Full-range: Y is already in [0, 1], chroma centered at 0.5
    float yNorm = y;
    float c = (cbcr.r - 0.5);
    float d = (cbcr.g - 0.5);

    float r = yNorm + 1.5748 * d;
    float g = yNorm - 0.1873 * c - 0.4681 * d;
    float b = yNorm + 1.8556 * c;

    return float4(saturate(r), saturate(g), saturate(b), 1.0);
}