#include <metal_stdlib>
using namespace metal;

// Matches Scene in Flow.m. All lengths are in AppKit points, with y increasing downwards.
struct Scene {
    float2 size, pixel;
    float4 viewport;    // origin and size of the Metal view in the editor
    float4 image;
    float4 pool;       // surface y, wave amplitude, clock, opacity
    float4 contact;    // pointer x, pressure, two long waves
    float4 drops[8];   // center, radius, vertical stretch
    float4 ripples[4]; // impact x, age, strength
};

vertex float4 triangle(uint id [[vertex_id]]) {
    return float4(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0, 0, 1);
}

float bell(float x) { return exp2(-x * x); }

// The displaced volume rises on either side of the pointer. Ripples travel
// away from each impact while the slower waves reflect off the walls.
float surface(float x, constant Scene &s) {
    float t = s.pool.z;
    float phase = M_PI_F * x / s.size.x;
    float dx = (x - s.contact.x) / 55.0;
    float y = s.contact.y * (1.0 - dx * dx) * exp(-0.5 * dx * dx);
    y += s.contact.z * cos(phase) + s.contact.w * cos(2.0 * phase);
    y += 0.26 * sin(0.021 * x + 3.7 * t) + 0.12 * sin(0.046 * x - 5.3 * t);
    for (float4 ripple : s.ripples) {
        float age = ripple.y;
        float offset = x - ripple.x;
        float r = sqrt(offset * offset + 81.0) - 9.0 - age * 225.0;
        y += ripple.z * cos(0.102 * r) * bell(r / 35.0) * exp(-age * 3.8)
             * smoothstep(0.0, 0.045, age);
    }
    return s.pool.x + s.pool.y * y;
}

// Smooth union lets two beads form a neck before they separate.
float merge(float a, float b, float softness) {
    float neck = max(softness - abs(a - b), 0.0);
    return min(a, b) - neck * neck * 0.25 / softness;
}

fragment half4 illuminate(float4 position [[position]], constant Scene &s [[buffer(0)]]) {
    float2 p = position.xy * s.pixel + s.viewport.xy;
    bool editor = s.image.z > 0;
    float alpha = s.pool.w;
    if (editor) {
        float2 outside = max(s.image.xy - p, p - s.image.zw);
        float edge = max(outside.x, outside.y);
        if (edge < 3.0) return 0;
        alpha *= smoothstep(3.0, 18.0, edge);
        float bottom = s.size.y - p.y;
        float hint = smoothstep(55.0, 64.0, bottom) * (1.0 - smoothstep(91.0, 106.0, bottom));
        float canvas = smoothstep(120.0, 164.0, p.x) * smoothstep(15.0, 64.0, p.y);
        alpha *= (0.36 + 0.64 * canvas) * (1.0 - hint * 0.86 * canvas);
        alpha *= 0.56 + 0.44 * smoothstep(36.0, 56.0, bottom);
    } else if (s.size.y > 300.0) {
        float2 center = abs(p - s.size * 0.5) - float2(218, 154);
        alpha *= 0.38 + 0.62 * smoothstep(0.0, 60.0, max(center.x, center.y));
    }

    float d = 100.0;
    if (!editor && p.y > s.pool.x - 75.0)
        d = surface(p.x, s) - p.y;
    float radius = 7.0;
    for (int i = 0; i < (editor ? 3 : 8); ++i) {
        float4 drop = s.drops[i];
        float2 q = p - drop.xy;
        if (drop.z <= 0.0 || abs(q.x) > 30.0 || abs(q.y) > 40.0) continue;
        q.y /= drop.w;
        float bead = length(q) - drop.z;
        if (bead < d) radius = drop.z;
        d = merge(d, bead, 4.8);
    }
    if (d > 14.0) return 0;

    // Round the lip into a lens. The same normal lights a detached bead and
    // the surface it hits, including the instant when the two merge.
    float2 slope = float2(dfdx(d), dfdy(d)) / s.pixel;
    float depth = max(-d, 0.0);
    float edge = saturate(1.0 - depth / max(radius, 1.0));
    float3 n = normalize(float3(slope * edge, sqrt(max(1.0 - edge * edge, 0.001))));
    float3 light = normalize(float3(-0.48, -0.62, 0.64));
    float gleam = pow(saturate(dot(n, light)), 32.0);
    float strip = pow(saturate(dot(n, float3(0.0, -0.824, 0.566))), 38.0);
    float rim = pow(saturate(dot(n, float3(0.54, 0.71, 0.45))), 18.0);
    float t = s.pool.z;
    float drift = sin(0.054 * p.x + 0.076 * depth - t * 1.6);
    float caustic = sin(p.x * 0.029 + 0.15 * depth + t * 2.5 + drift)
                   + sin(p.x * 0.043 - 0.11 * depth - t * 1.7);
    float3 red = mix(float3(0.80, 0.006, 0.074), float3(0.23, 0.001, 0.039),
                     1.0 - exp(-depth * 0.045));
    red *= 0.61 + 0.31 * n.z + drift * 0.08;
    red += float3(0.44, 0.036, 0.022) * bell(2.1 * caustic) * exp(-depth / 17.0);
    red += float3(0.62, 0.103, 0.092) * (bell((d + 0.65) * 1.3) + rim);
    red += float3(1.0, 0.90, 0.84) * (gleam + strip * (0.38 + 0.18 * caustic));
    red += float3(0.22, 0.020, 0.013) * bell((depth - 3.0 - 0.9 * drift) * 1.8);
    float cover = 1.0 - smoothstep(-s.pixel.y, s.pixel.y, d);
    float halo = bell(max(d, 0.0) / 6.0);
    alpha *= mix(0.32 * halo, 0.97, cover);
    return half4(half3(mix(float3(0.12, 0.0, 0.02), saturate(red), cover) * alpha), half(alpha));
}
