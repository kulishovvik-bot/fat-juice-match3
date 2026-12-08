shader_type canvas_item;
render_mode unshaded;
uniform float blink = 0.0;
void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    vec3 rgb = tex.rgb;
    vec2 centers[2] = vec2[2](vec2(0.365, 0.345), vec2(0.635, 0.345));
    for (int i = 0; i < 2; i++) {
        vec2 d = (UV - centers[i]) / vec2(0.105, 0.052);
        float mask = 1.0 - smoothstep(0.73, 1.0, length(d));
        float crease = 1.0 - smoothstep(0.12, 0.28, abs(d.y));
        vec3 skin = texture(TEXTURE, vec2(centers[i].x, centers[i].y - 0.085)).rgb;
        vec3 lid = mix(skin * 0.87, skin * 0.28, crease * 0.8);
        rgb = mix(rgb, lid, mask * smoothstep(0.12, 0.9, blink));
    }
    COLOR = vec4(rgb, tex.a);
}
