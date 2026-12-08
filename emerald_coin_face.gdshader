shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D face_texture : source_color, filter_linear_mipmap;
void fragment() {
    vec4 face = texture(face_texture, UV);
    float luminance = dot(face.rgb, vec3(0.299, 0.587, 0.114));
    float detail = smoothstep(0.05, 0.85, luminance);
    vec3 emerald = mix(vec3(0.004, 0.105, 0.045), vec3(0.10, 0.96, 0.43), detail);
    emerald *= 0.85 + 0.15 * face.rgb.g;
    ALBEDO = emerald;
    METALLIC = 0.30;
    ROUGHNESS = 0.16;
    SPECULAR = 0.85;
    EMISSION = emerald * 0.25;
    ALPHA = face.a;
}
