shader_type canvas_item;
uniform float shine_speed = 1.4;
void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
    float facet = sin(UV.x * 26.0 + UV.y * 17.0) * sin(UV.y * 24.0 - UV.x * 9.0);
    float glint = pow(max(0.0, sin(UV.x * 15.0 - UV.y * 7.0 - TIME * shine_speed)), 14.0);
    vec3 emerald = mix(vec3(0.012, 0.17, 0.10), vec3(0.09, 0.87, 0.43), clamp(lum * 1.3 + facet * 0.16, 0.0, 1.0));
    emerald += vec3(0.32, 0.75, 0.47) * glint * 0.55;
    COLOR = vec4(emerald, tex.a);
}
