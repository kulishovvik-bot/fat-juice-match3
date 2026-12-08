shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D face_texture : source_color, filter_linear_mipmap;
varying vec3 local_position;
void vertex() { local_position = VERTEX; }
void fragment() {
    vec4 face = texture(face_texture, UV);
    float lum = dot(face.rgb, vec3(0.299,0.587,0.114));
    vec2 grid = floor(UV * vec2(15.0,17.0));
    float crystal = fract(sin(dot(grid,vec2(127.1,311.7))) * 43758.5453);
    float shard = fract(sin(dot(floor(UV*vec2(23.0,19.0)),vec2(269.5,183.3))) * 43758.5453);
    float grain = sin(UV.x*103.0+UV.y*77.0)*sin(UV.y*91.0-UV.x*49.0);
    float tone = clamp(lum * 1.15 + (crystal-.5)*.24 + (shard-.5)*.12 + grain*.045,0.0,1.0);
    vec3 emerald = mix(vec3(0.003,0.075,0.034),vec3(0.10,0.95,0.43),tone);
    float glint = pow(max(0.0,sin(UV.x*31.0-UV.y*17.0+TIME*.65)),24.0);
    ALBEDO = emerald;
    METALLIC = 0.34;
    ROUGHNESS = mix(.13,.28,crystal);
    SPECULAR = .88;
    EMISSION = emerald * (.20 + glint*.30);
    ALPHA = face.a;
}
