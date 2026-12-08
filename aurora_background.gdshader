shader_type canvas_item;
render_mode unshaded;

float blob(vec2 uv, vec2 center, float radius) {
    vec2 d = (uv - center) / vec2(radius * 0.78, radius);
    return exp(-dot(d, d) * 2.1);
}

void fragment() {
    vec2 uv = UV;
    float t = TIME * 0.15;
    vec2 p1 = vec2(0.25 + 0.29 * sin(t * 0.83), 0.27 + 0.27 * cos(t * 0.59));
    vec2 p2 = vec2(0.76 + 0.27 * cos(t * 0.67 + 2.0), 0.64 + 0.30 * sin(t * 0.79));
    vec2 p3 = vec2(0.42 + 0.32 * sin(t * 0.48 + 4.1), 0.82 + 0.23 * cos(t * 0.92));
    vec2 p4 = vec2(0.56 + 0.35 * cos(t * 0.95 + 1.7), 0.17 + 0.24 * sin(t * 0.51));
    vec2 warp = uv + vec2(0.035 * sin(uv.y * 8.0 + t * 1.8), 0.04 * cos(uv.x * 7.0 - t * 1.3));
    float a = blob(warp, p1, 0.62);
    float b = blob(warp, p2, 0.66);
    float c = blob(warp, p3, 0.58);
    float d = blob(warp, p4, 0.53);
    vec3 base = vec3(0.035, 0.025, 0.095);
    vec3 color = base;
    color += a * vec3(0.28, 0.045, 0.49);
    color += b * vec3(0.015, 0.32, 0.48);
    color += c * vec3(0.39, 0.035, 0.22);
    color += d * vec3(0.34, 0.22, 0.025);
    float waves = sin(warp.y * 12.0 + warp.x * 5.0 + t * 2.0) * sin(warp.x * 7.0 - t * 1.6);
    color += vec3(0.03, 0.025, 0.055) * waves;
    float vignette = 1.0 - 0.35 * smoothstep(0.3, 0.9, length((uv - 0.5) * vec2(1.0, 0.75)));
    COLOR = vec4(clamp(color * vignette, 0.0, 1.0), 1.0);
}
