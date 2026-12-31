#version 460 core

// Four related colours drifting through each other with no edges, and the wash
// that carries one set of them into the next.

precision highp float;

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
// Where the new colours come from, with y pointing up.
uniform vec2 uFrom;
// Flow time. Every factor of it below is a multiple of 0.01, so it can wrap
// at 200 pi without a seam. Keep it that way.
uniform float uTime;
uniform float uEnergy;
// How far the wash has got, 0 to 1.
uniform float uWash;
// 1 on the light theme, 0 on the dark one.
uniform float uLight;
uniform vec3 uOldA;
uniform vec3 uOldB;
uniform vec3 uOldC;
uniform vec3 uOldD;
uniform vec3 uNewA;
uniform vec3 uNewB;
uniform vec3 uNewC;
uniform vec3 uNewD;

out vec4 fragColor;

vec3 field(vec2 q, vec3 a, vec3 b, vec3 c, vec3 d) {
  float m1 = smoothstep(-0.75, 0.85, sin(q.x * 1.7 + q.y * 1.2 + uTime * 0.17));
  float m2 = smoothstep(-0.60, 1.00, sin(q.y * 2.0 - q.x * 1.1 - uTime * 0.21 + 2.1));
  float m3 = smoothstep(-0.35, 1.10, sin(q.x * 1.3 - q.y * 1.9 + uTime * 0.13 + 4.2));
  vec3 base = mix(a, b, m1 * (0.55 + 0.45 * uEnergy));
  return mix(mix(base, c, m2 * 0.62), d, m3 * (0.70 - 0.35 * uEnergy));
}

void main() {
  vec2 pixel = FlutterFragCoord().xy;
  pixel.y = uSize.y - pixel.y;
  vec2 v = pixel / uSize;
  vec2 u = vec2((v.x - 0.5) * uSize.x / uSize.y, v.y);

  // The front travels a little past both ends, so that a wash starts with none
  // of the new colours in any corner and ends with none of the old.
  float m = 1.0;
  if (uWash < 1.0) {
    float s = dot(v - 0.5, uFrom) + 0.5;
    s += 0.075 * sin(v.x * 5.2 + uTime * 0.9);
    s += 0.045 * sin(v.x * 9.1 - v.y * 4.0 - uTime * 1.3);
    s += 0.04 * sin(v.y * 7.0 + uTime * 0.7);
    m = smoothstep(s, s + 0.85, mix(-0.35, 2.2, uWash));
  }
  float edge = 4.0 * m * (1.0 - m);

  vec2 q = u * 1.55 - uFrom * edge * 0.38;
  q += 0.34 * vec2(sin(q.y * 2.1 + uTime * 0.23), cos(q.x * 2.4 - uTime * 0.19));
  q += 0.20 * vec2(sin(q.y * 3.3 - uTime * 0.31 + 1.7), cos(q.x * 3.0 + uTime * 0.27 + 0.6));

  vec3 color = field(q, uNewA, uNewB, uNewC, uNewD);
  if (uWash < 1.0) {
    color = mix(field(q, uOldA, uOldB, uOldC, uOldD), color, m);
    vec3 glow = mix(uNewB * 1.5, vec3(1.0, 0.985, 0.95), uLight);
    color = mix(color, glow, edge * edge * edge * mix(0.34, 0.46, uLight));
  }

  // A trace of noise, or such soft gradients show bands.
  float noise = fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453);
  fragColor = vec4(color + (noise - 0.5) / 160.0, 1.0);
}
