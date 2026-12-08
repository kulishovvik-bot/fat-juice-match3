shader_type canvas_item;
render_mode unshaded;
uniform float blink = 0.0;
void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    vec3 rgb = tex.rgb;
    // Eye locations calibrated to the actual 50x72 Juice sprite.
    vec2 centers[2] = vec2[2](vec2(0.405, 0.427), vec2(0.745, 0.427));
    for (int i = 0; i < 2; i++) {
        vec2 d = (UV - centers[i]) / vec2(0.112, 0.066);
        float oval = 1.0 - smoothstep(0.84, 1.02, length(d));
        // Upper eyelid sweeps downward, rather than fading the entire eye.
        float edge = -0.95 + clamp(blink, 0.0, 1.0) * 1.9;
        float coverage = 1.0 - smoothstep(edge - 0.10, edge + 0.10, d.y);
        float skin_y = centers[i].y - 0.080;
        vec3 skin = texture(TEXTURE, vec2(UV.x, skin_y)).rgb;
        float crease = (1.0 - smoothstep(0.03, 0.13, abs(d.y - edge))) * 0.30;
        vec3 eyelid = skin * (1.0 - crease);
        rgb = mix(rgb, eyelid, oval * coverage * smoothstep(0.005, 0.07, blink));
    }
    COLOR = vec4(rgb, tex.a);
}
