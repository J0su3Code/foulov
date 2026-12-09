#version 460 core
#include <flutter/runtime_effect.glsl>

// Papier en deux passes.
//  mode 0 (fond)    : matière du papier (teinte, épair, fibres, inclusions, patine) éclairée en lumière du jour.
//  mode 1 (lumière) : multiplicateur d'éclairage seul, appliqué en BlendMode.multiply PAR-DESSUS l'encre,
//                     la réglure et la photo → l'encre suit le relief, et la lampe éclaire tout l'objet.
// Carte uMap (raccordable 1024², opaque) : R relief, G fibres, B épair. Inclusions générées ici.
uniform vec2 uSize;      // taille de la feuille en pixels physiques
uniform vec2 uOrigin;    // coin haut-gauche de la feuille dans la cible de rendu (FlutterFragCoord)
uniform vec4 uTone;      // rgb teinte, a force du relief
uniform vec4 uParams;    // x fibres, y épair, z inclusions, w texels par px
uniform vec4 uLight;     // xy lumière (0..1 de la feuille), z intensité, w 0 jour / 1 lampe
uniform vec4 uExtra;     // x graine, y patine, z vignettage, w mode
uniform sampler2D uMap;

out vec4 fragColor;

const float MAP = 1024.0;

vec4 tap(vec2 px) {
  vec2 uv = fract((px * uParams.w + uExtra.x * 173.0) / MAP);
  return texture(uMap, uv);
}

float hash(vec2 p) {
  p = fract(p * vec2(127.1, 311.7));
  p += dot(p, p + 34.23);
  return fract(p.x * p.y);
}

// Inclusions (fibres brunes, poussières) : rares points flous, stables par feuille.
float inclusionAt(vec2 px) {
  vec2 cell = floor(px / 9.0);
  float h = hash(cell + uExtra.x * 31.0);
  if (h < 0.985) return 0.0;
  vec2 c = (cell + vec2(hash(cell + 1.7), hash(cell + 4.1))) * 9.0;
  return smoothstep(2.2, 0.4, length(px - c)) * (0.5 + 0.5 * hash(cell + 9.3));
}

float heightAt(vec2 px) {
  vec4 m = tap(px);
  return m.r + m.g * 0.22;
}

void main() {
  vec2 px = FlutterFragCoord().xy - uOrigin;
  // Feuille éventuellement inclinée : on borne pour garder vignettage et patine stables.
  vec2 uv = clamp(px / uSize, 0.0, 1.0);

  float e = 1.0 / max(uParams.w, 0.25);
  float hx = heightAt(px + vec2(e, 0.0)) - heightAt(px - vec2(e, 0.0));
  float hy = heightAt(px + vec2(0.0, e)) - heightAt(px - vec2(0.0, e));
  vec3 n = normalize(vec3(-hx * uTone.a * 0.55, -hy * uTone.a * 0.55, 1.0));

  vec2 c = abs(uv - 0.5) * 2.0;
  float vign = 1.0 - dot(uv - 0.5, uv - 0.5) * uExtra.z;

  if (uExtra.w < 0.5) {
    vec4 m = tap(px);
    vec3 dayL = normalize(vec3(-0.55, -0.75, 0.9));
    float diffuse = clamp(dot(n, dayL), 0.0, 1.0);
    float relief = 0.90 + 0.14 * diffuse;

    vec3 tone = uTone.rgb;
    float cloud = (m.b - 0.5) * uParams.y * 0.09;
    float fiber = m.g * uParams.x * 0.05;
    float inclusion = inclusionAt(px) * uParams.z * 0.6;
    vec3 col = tone * (1.0 - cloud) + fiber * (vec3(1.0) - tone * 0.6);
    col = mix(col, col * vec3(0.52, 0.40, 0.30), inclusion);

    float edge = pow(max(c.x, c.y), 5.0);
    col = mix(col, col * vec3(0.84, 0.75, 0.62), edge * uExtra.y);

    fragColor = vec4(clamp(col * relief * vign, 0.0, 1.0), 1.0);
    return;
  }

  // Passe lumière : multiplicateur (≤ 1).
  if (uLight.w < 0.5) {
    vec3 dayL = normalize(vec3(-0.55, -0.75, 0.9));
    float diffuse = clamp(dot(n, dayL), 0.0, 1.0);
    float m = mix(1.0, 0.90 + 0.12 * diffuse, 0.5);
    fragColor = vec4(vec3(min(m, 1.0)), 1.0);
    return;
  }

  vec2 lp = uLight.xy * uSize;
  vec2 d = (lp - px) / max(uSize.x, uSize.y);
  vec3 L = normalize(vec3(d, 0.42));
  float r = length(d);
  float falloff = 1.0 / (1.0 + 3.2 * r * r);
  float diffuse = clamp(dot(n, L), 0.0, 1.0);
  float relief = 0.84 + 0.22 * diffuse;
  vec3 warm = vec3(1.0, 0.93, 0.82);
  float lit = mix(0.36, 1.08, falloff) * uLight.z;
  vec3 col = warm * lit * relief * vign;
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
