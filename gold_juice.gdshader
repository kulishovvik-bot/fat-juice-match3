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
    // Animate only the two eye regions; leave the head, mouth and silhouette unchanged.
    vec2 centers[2] = vec2[2](vec2(0.365, 0.345), vec2(0.635, 0.345));
    for (int i = 0; i < 2; i++) {
        vec2 d = (UV - centers[i]) / vec2(0.105, 0.052);
        float mask = 1.0 - smoothstep(0.73, 1.0, length(d));
        float lid = smoothstep(0.12, 0.90, blink);
        float crease = 1.0 - smoothstep(0.12, 0.28, abs(d.y));
        vec3 lid_color = mix(gold * 0.77, vec3(0.28, 0.12, 0.01), crease * 0.75);
        gold = mix(gold, lid_color, mask * lid);
    }
    COLOR = vec4(clamp(gold, 0.0, 1.0), tex.a);
}
