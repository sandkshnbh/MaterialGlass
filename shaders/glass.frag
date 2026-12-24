#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// Ported from the original Android AGSL "GlassShaderSource".
// All geometry is expressed in the scope's logical pixels; the backdrop is a
// snapshot of the scope background captured by GlassScope.

uniform vec2 uScopeSize;
uniform float uCount;
uniform vec2 uCenters[8];
uniform vec2 uHalfSizes[8];
uniform vec4 uRadii[8]; // x = top-left, y = top-right, z = bottom-right, w = bottom-left
uniform vec4 uTints[8]; // rgb = tint, a = tint strength
uniform float uMerge[8];

uniform float uExtrusion;
uniform float uBevelWidth;
uniform float uStrength;
uniform float uAberration;
uniform float uBlurRadius;
uniform float uLightAngle;
uniform float uFresnelPower;
uniform float uRimSharpness;
uniform float uRimStrength;
uniform float uRimFloor;

uniform sampler2D uBackdrop;

out vec4 fragColor;

const int MAX_GLASS = 8;
const float EPS = 1.0;
const float PI = 3.141592653589793;

// Positive inside, 0 at the edge, negative outside.
float sdRoundedRect(vec2 p, vec2 halfSize, vec4 radii) {
  vec2 side = p.x > 0.0 ? radii.yz : radii.xw;
  float cornerRadius = p.y > 0.0 ? side.y : side.x;
  cornerRadius = clamp(cornerRadius, 0.0, min(halfSize.x, halfSize.y));
  vec2 q = abs(p) - halfSize + cornerRadius;
  return -(length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - cornerRadius);
}

float smoothUnion(float a, float b, float k) {
  if (k <= 0.0) {
    return max(a, b);
  }
  float h = clamp(0.5 + 0.5 * (a - b) / k, 0.0, 1.0);
  return mix(b, a, h) + k * h * (1.0 - h);
}

float sceneSDF(vec2 point) {
  float d = -1.0e5;
  float nearest = -1.0e5;
  float nearestMerge = 0.0;
  for (int i = 0; i < MAX_GLASS; i++) {
    if (float(i) >= uCount) break;
    float di = sdRoundedRect(point - uCenters[i], uHalfSizes[i], uRadii[i]);
    float merge = uMerge[i];
    d = smoothUnion(d, di, max(merge, nearestMerge));
    if (di > nearest) {
      nearest = di;
      nearestMerge = merge;
    }
  }
  return d;
}

// Merged distance field plus per-shape tint blended with the same per-pair
// weight smoothUnion uses, so the tint seam follows the geometric seam.
float sceneSDFTint(vec2 point, out vec4 tint) {
  float d = -1.0e5;
  float nearest = -1.0e5;
  float nearestMerge = 0.0;
  tint = vec4(0.0);
  for (int i = 0; i < MAX_GLASS; i++) {
    if (float(i) >= uCount) break;
    float di = sdRoundedRect(point - uCenters[i], uHalfSizes[i], uRadii[i]);
    float merge = uMerge[i];
    float k = max(merge, nearestMerge);
    float h = k <= 0.0
        ? (d > di ? 1.0 : 0.0)
        : clamp(0.5 + 0.5 * (d - di) / k, 0.0, 1.0);
    tint = mix(uTints[i], tint, h);
    d = smoothUnion(d, di, k);
    if (di > nearest) {
      nearest = di;
      nearestMerge = merge;
    }
  }
  return d;
}

float sceneHeight(vec2 point) {
  float d = sceneSDF(point);
  float t = clamp(d / max(uBevelWidth, 0.001), 0.0, 1.0);
  return uExtrusion * sqrt(max(1.0 - (1.0 - t) * (1.0 - t), 0.0));
}

vec3 sceneNormal(vec2 point) {
  float hL = sceneHeight(point - vec2(EPS, 0.0));
  float hR = sceneHeight(point + vec2(EPS, 0.0));
  float hD = sceneHeight(point - vec2(0.0, EPS));
  float hU = sceneHeight(point + vec2(0.0, EPS));
  return normalize(vec3(hL - hR, hD - hU, 2.0 * EPS));
}

// Blurred backdrop sample at a scope-local point. The blur is a small
// separable-style 5-tap kernel matching the original's pre-refraction blur.
vec3 sampleBackdrop(vec2 point) {
  vec2 uv = clamp(point / uScopeSize, vec2(0.0), vec2(1.0));
  if (uBlurRadius <= 0.01) {
    return texture(uBackdrop, uv).rgb;
  }
  vec2 o = vec2(uBlurRadius) / uScopeSize;
  vec3 c = texture(uBackdrop, uv).rgb * 0.36;
  c += texture(uBackdrop, clamp(uv + vec2(o.x, 0.0), 0.0, 1.0)).rgb * 0.16;
  c += texture(uBackdrop, clamp(uv - vec2(o.x, 0.0), 0.0, 1.0)).rgb * 0.16;
  c += texture(uBackdrop, clamp(uv + vec2(0.0, o.y), 0.0, 1.0)).rgb * 0.16;
  c += texture(uBackdrop, clamp(uv - vec2(0.0, o.y), 0.0, 1.0)).rgb * 0.16;
  return c;
}

void main() {
  vec2 point = FlutterFragCoord().xy;

  vec4 tint;
  float d = sceneSDFTint(point, tint);
  float aa = 1.0;
  float mask = smoothstep(-aa, aa, d);
  if (mask <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }

  // Past the bevel the surface is flat: the backdrop shows through, tinted,
  // with no refraction, aberration or rim.
  if (uBevelWidth <= 0.001 || d > uBevelWidth + EPS) {
    vec3 seen = sampleBackdrop(point);
    fragColor = vec4(mix(seen, tint.rgb, tint.a), 1.0);
    return;
  }

  vec3 n = sceneNormal(point);
  vec3 viewDir = vec3(0.0, 0.0, 1.0);
  float eta = 1.0 / 1.5;
  vec3 refracted = refract(viewDir, n, eta);

  vec2 offset = refracted.xy * uStrength;
  vec2 abOffset = refracted.xy * uAberration;

  // Chromatic aberration: red and blue are sampled at opposite offsets.
  vec3 refractedColor = vec3(
    sampleBackdrop(point + offset + abOffset).r,
    sampleBackdrop(point + offset).g,
    sampleBackdrop(point + offset - abOffset).b
  );

  vec3 tinted = mix(refractedColor, tint.rgb, tint.a);

  // Angled, mirrored rim lighting.
  float fresnel = pow(clamp(1.0 - dot(n, viewDir), 0.0, 1.0), uFresnelPower);
  vec2 lightDir = vec2(cos(uLightAngle), sin(uLightAngle));
  vec2 rimDir = normalize(n.xy + vec2(1.0e-5, 0.0));
  float axis = dot(rimDir, lightDir);
  float directional = pow(abs(axis), uRimSharpness);
  float rim = fresnel * (uRimFloor + (1.0 - uRimFloor) * directional) * uRimStrength;
  vec3 lit = clamp(tinted + vec3(rim), 0.0, 1.0);

  fragColor = mix(vec4(0.0), vec4(lit, 1.0), mask);
}