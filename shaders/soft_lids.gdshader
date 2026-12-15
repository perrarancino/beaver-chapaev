shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D coat : source_color, filter_linear_mipmap;
uniform float side = 1.;
void fragment(){
    vec3 fur = texture(coat,UV).rgb;
    vec3 undercoat = textureLod(coat,UV,3.8).rgb;
    vec3 direction = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(side*.36,.06,1.0));
    NORMAL = normalize(mix(NORMAL,direction,.55));
    float d=UV2.y;
    float rim=1.0-smoothstep(0.0,.17,d);
    float line=1.0-smoothstep(.012,.122,d);
    float edge=smoothstep(.12,.39,min(UV2.x,1.0-UV2.x));
    vec3 base=mix(undercoat,fur,.72);
    ALBEDO=base*(1.0-edge*(.26*rim+.40*line))*(.96+.055*sin(d*6.28));
    ROUGHNESS = 1.;
    SPECULAR = 0.;
}
