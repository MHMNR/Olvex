#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float iTime;
    float iFillProgress;
    vec4 iPrimary;
    vec4 iPrimaryContainer;
    vec4 iOnPrimaryContainer;
    float iWidth;
    float iHeight;
};

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float sdCircle(vec2 p, vec2 c, float r) {
    return length(p - c) - r;
}

void main() {
    vec2 uv = qt_TexCoord0;
    float fill = clamp(iFillProgress, 0.0, 1.0);
    float baseY = 1.0 - fill;

    // Early-out well above the metaball domes, rising orb, and aurora halo
    if (uv.y < baseY - 0.22) {
        fragColor = vec4(0.0);
        return;
    }

    float heightPx = max(iHeight, 1.0);
    float widthPx = max(iWidth, 1.0);
    float aspect = widthPx / heightPx;
    float px = 1.0 / heightPx;

    float t = iTime * 0.65;
    float env = sin(fill * 3.14159265);
    float rScale = 0.25 + 0.75 * env;

    vec2 p = vec2(uv.x * aspect, uv.y);

    // Base fluid plane: negative inside bottom fill (uv.y >= baseY)
    float d = baseY - uv.y;

    // 4 slow-morphing organic metaball domes along the surface
    vec2 c1 = vec2((0.16 + 0.07 * sin(t * 1.10 + 0.4)) * aspect, baseY + 0.012 + 0.014 * cos(t * 0.90));
    vec2 c2 = vec2((0.40 + 0.08 * cos(t * 0.85 + 1.7)) * aspect, baseY + 0.008 - 0.016 * sin(t * 1.15));
    vec2 c3 = vec2((0.66 + 0.07 * sin(t * 0.95 + 3.1)) * aspect, baseY + 0.014 + 0.015 * cos(t * 0.80 + 1.0));
    vec2 c4 = vec2((0.87 + 0.06 * cos(t * 1.05 + 4.5)) * aspect, baseY + 0.010 - 0.013 * sin(t * 1.00));

    float kDome = 0.085 * rScale + 0.001;
    d = smin(d, sdCircle(p, c1, 0.068 * rScale), kDome);
    d = smin(d, sdCircle(p, c2, 0.082 * rScale), kDome);
    d = smin(d, sdCircle(p, c3, 0.074 * rScale), kDome);
    d = smin(d, sdCircle(p, c4, 0.064 * rScale), kDome);

    // 1 rising / detaching surface-tension droplet orb
    float dropCycle = fract(t * 0.28);
    float dropArc = sin(dropCycle * 3.14159265);
    vec2 cDrop = vec2((0.50 + 0.26 * sin(t * 0.43 + 0.9)) * aspect, baseY + 0.018 - 0.095 * dropArc * env);
    float rDrop = 0.036 * env * smoothstep(0.0, 0.15, dropCycle) * (1.0 - smoothstep(0.85, 1.0, dropCycle));
    d = smin(d, sdCircle(p, cDrop, rDrop), 0.055 * rScale + 0.001);

    // Strict monotonic SDF edge anti-aliasing (edge0 < edge1)
    float aa = max(fwidth(d), px);
    float inside = 1.0 - smoothstep(-aa, aa, d);

    // Subtle frosted-aurora plasma shimmer inside the M3 tonal body
    float plasma = 0.5 + 0.5 * sin(uv.x * 5.2 + uv.y * 8.5 - t * 1.4) * cos(uv.x * 3.8 - uv.y * 6.4 + t * 1.1);
    float edgeEnergy = exp(min(d, 0.0) * 7.5);
    float depthT = clamp((uv.y - baseY) / max(fill, 0.12), 0.0, 1.0);

    vec3 deepTint = mix(iPrimaryContainer.rgb * 0.72, iPrimary.rgb * 0.45, 0.28 + 0.16 * plasma);
    vec3 rimTint  = mix(iPrimaryContainer.rgb, iPrimary.rgb, 0.78);
    vec3 bodyColor = mix(deepTint, rimTint, edgeEnergy * 0.75 + (1.0 - depthT) * 0.18);

    // Crisp luminous contour rim along the metaball silhouette
    float rimLine = exp(-abs(d) / (2.2 * px)) * env;
    bodyColor = mix(bodyColor, iOnPrimaryContainer.rgb, rimLine * 0.65);

    // Keep body translucent frosted-aurora so white quote text stays high-contrast
    float bodyAlpha = mix(0.62, 0.82, edgeEnergy * 0.5 + depthT * 0.35) * inside;

    // Soft outer aurora mist halo outside the metaball boundary (fades to 0 before early-out)
    float haloFade = smoothstep(baseY - 0.22, baseY - 0.12, uv.y);
    float halo = exp(-max(d, 0.0) * 18.0) * (1.0 - inside) * 0.32 * env * haloFade;

    vec3 outRgb = bodyColor * bodyAlpha + iPrimary.rgb * halo;
    float outAlpha = clamp(bodyAlpha + halo, 0.0, 1.0);

    fragColor = vec4(outRgb, outAlpha) * qt_Opacity;
}
