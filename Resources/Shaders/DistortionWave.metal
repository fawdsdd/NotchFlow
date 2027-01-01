#include <metal_stdlib>
using namespace metal;

// Helper: compute wave distance metric & unit propagation direction from the source origin
static inline void computeWaveField(
    float2 position,
    float2 size,
    float2 origin,
    float typeMode,
    thread float &metric,
    thread float &maxSpan,
    thread float2 &dir
) {
    float2 safeSize = max(size, float2(1.0f, 1.0f));
    float2 delta = position - origin;
    float dist = length(delta);

    // Distance to farthest corner of the view from origin
    float dTL = length(float2(0.0f, 0.0f) - origin);
    float dTR = length(float2(safeSize.x, 0.0f) - origin);
    float dBL = length(float2(0.0f, safeSize.y) - origin);
    float dBR = length(float2(safeSize.x, safeSize.y) - origin);
    float cornerMax = max(max(dTL, dTR), max(dBL, dBR));

    if (typeMode < 0.5f) {
        // Horizontal wave leaning organically from the clicked origin
        float radialMix = length(float2(delta.x, delta.y * 0.42f));
        metric = mix(abs(delta.x), radialMix, 0.55f);
        maxSpan = max(origin.x, safeSize.x - origin.x) + safeSize.y * 0.25f;
        float sx = (delta.x >= 0.0f) ? 1.0f : -1.0f;
        float2 rawDir = float2(sx, delta.y / max(safeSize.y, 1.0f) * 0.45f);
        dir = normalize(rawDir);
    } else if (typeMode < 1.5f) {
        // Vertical wave sweeping cleanly from top/bottom source with gentle bow
        float radialMix = length(float2(delta.x * 0.38f, delta.y));
        metric = mix(abs(delta.y), radialMix, 0.52f);
        maxSpan = max(origin.y, safeSize.y - origin.y) + safeSize.x * 0.22f;
        float sy = (delta.y >= 0.0f) ? 1.0f : -1.0f;
        float2 rawDir = float2(delta.x / max(safeSize.x, 1.0f) * 0.42f, sy);
        dir = normalize(rawDir);
    } else {
        // Center radial ring expanding outward from source
        metric = dist;
        maxSpan = max(cornerMax, 1.0f);
        dir = (dist > 0.001f) ? (delta / dist) : float2(1.0f, 0.0f);
    }
}

/// GPU Pixel-Bending Distortion Wave (SwiftUI `.distortionEffect`)
/// Bends actual SwiftUI view pixels along a traveling optical lens with anticipation pull-in.
[[ stitchable ]] float2 distortionWaveWarp(
    float2 position,
    float2 size,
    float2 origin,
    float progress,
    float typeMode,
    float amplitude,
    float lensWidth
) {
    float p = clamp(progress, 0.0f, 1.0f);
    if (p <= 0.001f || p >= 0.999f) {
        return position;
    }

    float metric = 0.0f;
    float maxSpan = 1.0f;
    float2 dir = float2(1.0f, 0.0f);
    computeWaveField(position, size, origin, typeMode, metric, maxSpan, dir);

    float sigma = max(lensWidth, 12.0f);
    // Smooth ease-out wave front travel past the far edge
    float travelT = 1.0f - pow(max(1.0f - p, 0.0001f), 2.35f);
    float waveFront = -sigma * 0.45f + travelT * (maxSpan + sigma * 1.9f);

    float signedDist = metric - waveFront;
    float normD = signedDist / sigma;

    // Gaussian envelope around the traveling wave lens
    float band = exp(-0.5f * normD * normD);

    // Smooth lifecycle envelope (0 at start and end so UI settles razor-sharp)
    float startFade = smoothstep(0.0f, 0.09f, p);
    float endFade = 1.0f - smoothstep(0.76f, 1.0f, p);
    float envelope = startFade * endFade;

    // Subtle anticipation pinch near origin in opening 15%
    float anticPhase = clamp(p / 0.15f, 0.0f, 1.0f);
    float antic = sin(anticPhase * 3.14159265f) * exp(-metric / max(sigma * 1.4f, 1.0f)) * (-0.32f);

    // Optical refractive S-curve bends pixels inward behind crest & stretches ahead
    float lensDisplacement = sin(clamp(normD, -3.14159265f, 3.14159265f)) * band;
    float totalOffset = (lensDisplacement + antic) * amplitude * envelope;

    // Keep source icon/badge crisp in center-ring mode
    if (typeMode >= 1.5f) {
        float sourceHold = smoothstep(10.0f, 26.0f, metric);
        totalOffset *= sourceHold;
    }

    // Clamp displacement safely within maxSampleOffset
    totalOffset = clamp(totalOffset, -28.0f, 28.0f);
    return position - dir * totalOffset;
}

/// Colourful Iridescent Optical Crest & Chromatic Rim (SwiftUI `.colorEffect`)
/// Rides directly on top of the warped pixels to create the signature Libraries.dev colourful wave glow.
[[ stitchable ]] half4 distortionWavePrism(
    float2 position,
    half4 color,
    float2 size,
    float2 origin,
    float progress,
    float typeMode,
    float lensWidth,
    float paletteMode,
    float rimStrength
) {
    float p = clamp(progress, 0.0f, 1.0f);
    if (p <= 0.001f || p >= 0.999f || color.a <= 0.002h) {
        return color;
    }

    float metric = 0.0f;
    float maxSpan = 1.0f;
    float2 dir = float2(1.0f, 0.0f);
    computeWaveField(position, size, origin, typeMode, metric, maxSpan, dir);

    float sigma = max(lensWidth, 12.0f);
    float travelT = 1.0f - pow(max(1.0f - p, 0.0001f), 2.35f);
    float waveFront = -sigma * 0.45f + travelT * (maxSpan + sigma * 1.9f);

    float signedDist = metric - waveFront;
    float normD = signedDist / sigma;

    float startFade = smoothstep(0.0f, 0.08f, p);
    float endFade = 1.0f - smoothstep(0.74f, 1.0f, p);
    float envelope = startFade * endFade;

    // Broad colourful refraction band + razor-crisp leading caustic rim
    float glowBand = exp(-0.75f * normD * normD);
    float rimDist = (signedDist - sigma * 0.14f) / max(sigma * 0.24f, 3.0f);
    float rimBand = exp(-1.1f * rimDist * rimDist);

    // Chromatic RGB dispersion split across leading & trailing shoulders of the lens
    float leadFringe = exp(-1.8f * pow(normD - 0.52f, 2.0f));
    float trailFringe = exp(-1.8f * pow(normD + 0.52f, 2.0f));

    // Iridescent spectrum driven by spatial angle + wave travel
    float2 safeSize = max(size, float2(1.0f, 1.0f));
    float2 uv = position / safeSize;
    float phase = uv.x * 2.8f + uv.y * 1.6f - p * 3.4f;

    float3 waveTint;
    if (paletteMode < 0.5f) {
        // Colorful iridescent rainbow prism (Cyan -> Iris -> Magenta -> Gold -> Mint)
        float3 c1 = float3(0.28f, 0.86f, 1.00f); // electric cyan
        float3 c2 = float3(0.66f, 0.44f, 1.00f); // luminous iris
        float3 c3 = float3(1.00f, 0.36f, 0.72f); // vivid magenta
        float3 c4 = float3(1.00f, 0.74f, 0.32f); // warm prism gold
        float s1 = 0.5f + 0.5f * sin(phase);
        float s2 = 0.5f + 0.5f * sin(phase + 2.094f);
        float s3 = 0.5f + 0.5f * sin(phase + 4.188f);
        waveTint = normalize(c1 * s1 + c2 * s2 + c3 * s3 + c4 * (1.0f - s1) * 0.55f + 0.08f) * 1.15f;
    } else if (paletteMode < 1.5f) {
        // Ocean palette (Ice Cyan -> Cobalt -> Teal)
        float s = 0.5f + 0.5f * sin(phase);
        waveTint = mix(float3(0.32f, 0.88f, 1.00f), float3(0.38f, 0.58f, 1.00f), s);
    } else if (paletteMode < 2.5f) {
        // Sunset palette (Coral -> Rose -> Amber)
        float s = 0.5f + 0.5f * sin(phase);
        waveTint = mix(float3(1.00f, 0.44f, 0.58f), float3(1.00f, 0.76f, 0.34f), s);
    } else if (paletteMode < 3.5f) {
        // Emerald / Mint palette
        float s = 0.5f + 0.5f * sin(phase);
        waveTint = mix(float3(0.28f, 0.92f, 0.76f), float3(0.42f, 0.84f, 1.00f), s);
    } else {
        // Monochrome silver-glass caustic
        waveTint = float3(0.88f, 0.94f, 1.00f);
    }

    // Subtle spectral aberration shift on the two shoulders of the optical lens
    float3 aberrationShift = float3(
        leadFringe * 0.24f,
        glowBand * 0.08f,
        trailFringe * 0.28f
    );

    float strength = clamp(rimStrength, 0.0f, 1.6f) * envelope;
    float3 baseRGB = float3(color.rgb);
    float alpha = float(color.a);

    // Premultiplied additive optical refraction + specular white caustic crest
    float3 addedLight = (waveTint * (glowBand * 0.36f + rimBand * 0.24f) + aberrationShift * 0.42f + float3(0.95f, 0.98f, 1.0f) * rimBand * 0.32f) * strength * alpha;

    float3 outRGB = clamp(baseRGB + addedLight, 0.0f, alpha);
    return half4(half3(outRGB), color.a);
}
