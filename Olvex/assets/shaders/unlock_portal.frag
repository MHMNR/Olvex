#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uMasterProg;
    float uRadius;
    float uWinCount;
    vec2 uSize;
    vec2 uTexSize;
    vec4 uWinProg;
    vec4 uWinRect0;
    vec4 uWinRect1;
    vec4 uWinRect2;
    vec4 uWinRect3;
};

layout(binding = 1) uniform sampler2D source;

float smootherstep(float edge0, float edge1, float x) {
    float t = clamp((x - edge0) / max(edge1 - edge0, 0.0001), 0.0, 1.0);
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec2 cropUv(vec2 uv, vec2 viewSize, vec2 texSize) {
    float viewAspect = viewSize.x / max(viewSize.y, 1.0);
    float texAspect = texSize.x / max(texSize.y, 1.0);
    vec2 mapped = uv;
    if (texAspect > viewAspect)
        mapped.x = (uv.x - 0.5) * (viewAspect / texAspect) + 0.5;
    else if (texAspect < viewAspect)
        mapped.y = (uv.y - 0.5) * (texAspect / viewAspect) + 0.5;
    return clamp(mapped, vec2(0.001), vec2(0.999));
}

float windowVeil(vec2 pixelPos, vec4 rect, float prog, float baseR) {
    if (prog <= 0.0005)
        return 1.0;

    float s = mix(0.78, 1.03, prog);
    float yLift = mix(26.0, 0.0, prog);
    vec2 halfSize = rect.zw * s;
    vec2 center = rect.xy + vec2(0.0, yLift);
    float r = min(baseR * s, min(halfSize.x, halfSize.y));

    float d = sdRoundedBox(pixelPos - center, halfSize, r);
    float feather = mix(96.0, 2.5, prog);
    float aperture = smootherstep(-feather * 0.45, feather, d);
    float revealStrength = smootherstep(0.0, 0.52, prog);

    return mix(1.0, aperture, revealStrength);
}

void main() {
    if (uMasterProg >= 0.999 || qt_Opacity <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 safeView = max(uSize, vec2(1.0));
    vec2 safeTex = max(uTexSize, vec2(1.0));
    vec2 baseUv = cropUv(qt_TexCoord0, safeView, safeTex);

    if (uMasterProg <= 0.0005) {
        fragColor = texture(source, baseUv) * qt_Opacity;
        return;
    }

    vec2 pixelPos = qt_TexCoord0 * safeView;
    float veil = 1.0;

    if (uWinCount >= 0.5)
        veil = min(veil, windowVeil(pixelPos, uWinRect0, clamp(uWinProg.x, 0.0, 1.0), uRadius));
    if (uWinCount >= 1.5)
        veil = min(veil, windowVeil(pixelPos, uWinRect1, clamp(uWinProg.y, 0.0, 1.0), uRadius));
    if (uWinCount >= 2.5)
        veil = min(veil, windowVeil(pixelPos, uWinRect2, clamp(uWinProg.z, 0.0, 1.0), uRadius));
    if (uWinCount >= 3.5)
        veil = min(veil, windowVeil(pixelPos, uWinRect3, clamp(uWinProg.w, 0.0, 1.0), uRadius));

    if (uWinCount < 0.5)
        veil = 1.0 - smootherstep(0.0, 1.0, uMasterProg);
    else
        veil *= (1.0 - smootherstep(0.70, 1.0, uMasterProg));

    // Ultra-cheap 5-tap cross micro-soften on the dissolving rim for optical rack-focus depth
    float blurPx = (1.0 - veil) * 4.5;
    vec4 tex;
    if (blurPx > 0.25) {
        vec2 off = vec2(blurPx) / safeTex;
        tex = texture(source, baseUv) * 0.40
            + texture(source, clamp(baseUv + vec2(off.x, 0.0), vec2(0.001), vec2(0.999))) * 0.15
            + texture(source, clamp(baseUv - vec2(off.x, 0.0), vec2(0.001), vec2(0.999))) * 0.15
            + texture(source, clamp(baseUv + vec2(0.0, off.y), vec2(0.001), vec2(0.999))) * 0.15
            + texture(source, clamp(baseUv - vec2(0.0, off.y), vec2(0.001), vec2(0.999))) * 0.15;
    } else {
        tex = texture(source, baseUv);
    }

    fragColor = tex * clamp(veil * qt_Opacity, 0.0, 1.0);
}
