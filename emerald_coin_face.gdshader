shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D face_texture : source_color, filter_linear_mipmap;
void fragment() {
    vec4 face = texture(face_texture, UV);
    float lum = dot(face.rgb, vec3(0.299,0.587,0.114));
    float glow = pow(max(0.0, sin(UV.x*13.0 - UV.y*8.0 + TIME*.8)), 9.0);
    vec3 emerald = mix(vec3(0.008,0.15,0.073), vec3(0.13,0.92,0.47), clamp(lum*1.25,0.0,1.0));
    ALBEDO = emerald;
    METALLIC = 0.23;
    ROUGHNESS = 0.18;
    SPECULAR = 0.85;
    EMISSION = emerald*(0.15+glow*.23);
    ALPHA = face.a;
}
