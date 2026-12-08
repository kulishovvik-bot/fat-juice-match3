shader_type canvas_item;
render_mode unshaded;

void fragment() {
    vec4 glyph = texture(TEXTURE, UV) * COLOR;
    vec2 uv = UV;
    float t = TIME * 0.5;
    float band = abs(fract(uv.x * 0.85 + uv.y * 0.22 - t) - 0.5);
    float flash = 1.0 - smoothstep(0.018, 0.13, band);
    float stripe = 0.5 + 0.5 * sin(uv.y * 15.0 - 0.9);
    vec3 dark_gold = vec3(0.62, 0.28, 0.015);
    vec3 bright_gold = vec3(1.0, 0.82, 0.17);
    vec3 gold = mix(dark_gold, bright_gold, stripe);
    gold += vec3(0.9, 0.82, 0.6) * flash * 0.75;
    COLOR = vec4(clamp(gold, 0.0, 1.0), glyph.a);
}
