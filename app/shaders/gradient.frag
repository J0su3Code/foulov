#version 460 core

// Dégradé libre à 4 couleurs, calcul de Telegram (twallpaper) : chaque couleur est posée en un point, le poids
// d'un point est (0,9 − distance)⁴, et l'espace est légèrement tourbillonné vers le centre.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec3 uC0;
uniform vec3 uC1;
uniform vec3 uC2;
uniform vec3 uC3;
uniform vec4 uP01;
uniform vec4 uP23;

out vec4 fragColor;

float weight(vec2 p, vec2 q) {
  float d = max(0.0, 0.9 - distance(p, q));
  d = d * d;
  return d * d;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 c = frag / uSize - 0.5;
  float d = 0.35 * length(c);
  float a = d * d * 6.4;
  float s = sin(a);
  float k = cos(a);
  vec2 p = clamp(vec2(0.5 + c.x * k - c.y * s, 0.5 + c.x * s + c.y * k), 0.0, 1.0);
  float w0 = weight(p, uP01.xy);
  float w1 = weight(p, uP01.zw);
  float w2 = weight(p, uP23.xy);
  float w3 = weight(p, uP23.zw);
  float sum = max(w0 + w1 + w2 + w3, 1e-5);
  vec3 col = (uC0 * w0 + uC1 * w1 + uC2 * w2 + uC3 * w3) / sum;
  // Un grain d'un demi-niveau contre les bandes sur les grands aplats.
  float n = fract(sin(dot(frag, vec2(12.9898, 78.233))) * 43758.5453);
  col += (n - 0.5) / 255.0;
  fragColor = vec4(col, 1.0);
}
