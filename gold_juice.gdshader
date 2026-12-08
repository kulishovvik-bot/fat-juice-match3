shader_type canvas_item;
render_mode unshaded;

// Rich metallic gold preserving the original face's dark features and contours.
uniform float blink = 0.0;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    float lightness = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
    float shade = smoothstep(0.06, 0.88, lightness);
    vec3 deep_gold = vec3(0.34, 0.125, 0.005);
    vec3 bright_gold = vec3(1.0, 0.76, 0.075);
    vec3 gold = mix(deep_gold, bright_gold, shade);
    float metallic = pow(max(0.0, sin(UV.y * 19.0 - UV.x * 5.0)), 9.0) * 0.16;
    float band = abs(fract((UV.x + UV.y * 0.45) * 0.75 - TIME * 0.38) - 0.5);
    float sweep = pow(1.0 - smoothstep(0.035, 0.17, band), 2.0);
    float specular = (metallic + sweep * 0.9) * smoothstep(0.16, 0.65, lightness);
    gold += vec3(1.0, 0.94, 0.68) * specular;
    float rim = pow(1.0 - abs(UV.x - 0.5) * 2.0, 5.0) * 0.10;
    gold += vec3(0.9, 0.7, 0.1) * rim;
    vec3 rgb = gold;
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
    COLOR = vec4(clamp(rgb, 0.0, 1.0), tex.a);
}
