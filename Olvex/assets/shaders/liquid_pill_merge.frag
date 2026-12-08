#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 rectA;     // centerX, centerY, halfW, halfH (px)
    vec4 rectB;     // centerX, centerY, halfW, halfH (px)
    vec4 params;    // radiusA, radiusB, smoothK, bridgeAlpha
    vec4 fillColor; // premultiplied or straight RGBA
    vec2 itemSize;  // width, height (px)
};

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

float smin(float a, float b, float k) {
    if (k <= 0.001) return min(a, b);
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

void main()
{
    vec2 p = qt_TexCoord0 * itemSize;

    float dA = sdRoundedBox(p - rectA.xy, rectA.zw, params.x);
    float dB = sdRoundedBox(p - rectB.xy, rectB.zw, params.y);

    float dUnion = smin(dA, dB, params.z);
    float unionAlpha = 1.0 - smoothstep(-0.75, 0.75, dUnion);

    // Draw only the concave liquid bridge outside both pills so translucent surfaces never double-blend
    float outsideBoth = smoothstep(-0.25, 0.25, min(dA, dB));
    float alpha = unionAlpha * outsideBoth * params.w * qt_Opacity;

    fragColor = fillColor * alpha;
}
