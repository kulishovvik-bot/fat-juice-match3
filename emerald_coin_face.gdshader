shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque;
uniform sampler2D face_texture : source_color, filter_linear_mipmap;
void fragment() {
    vec4 face = texture(face_texture, UV);
    float radius = length((UV - vec2(0.5)) * 2.0);
    float mask = 1.0 - smoothstep(0.88, 0.99, radius);
    float shimmer = 0.96 + 0.04 * sin(TIME * 1.25 + UV.x * 8.0);
    ALBEDO = face.rgb * shimmer;
    EMISSION = face.rgb * 0.08;
    ALPHA = mask;
}
