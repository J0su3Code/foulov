#version 460 core

// Le logo « se dessine » : chaque pixel du cœur porte sa position le long du ruban (carte `heart_map.png`, sur
// 16 bits répartis entre rouge et vert) ; il apparaît quand le trait l'atteint, avec un bord doux.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uT;
uniform sampler2D uLogo;
uniform sampler2D uMap;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 c = texture(uLogo, uv);
  vec4 m = texture(uMap, uv);
  float p = (m.r * 65280.0 + m.g * 255.0) / 65535.0;
  float soft = 0.025;
  float a = clamp((uT + soft - p) / (2.0 * soft), 0.0, 1.0);
  fragColor = c * a;
}
