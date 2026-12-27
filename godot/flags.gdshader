shader_type spatial;
render_mode cull_disabled;
global uniform float nature_time;
void vertex() {
    float phase=VERTEX.x*3.2+nature_time*3.7+MODEL_MATRIX[3].x;
    float cloth=clamp(.036*VERTEX.x*VERTEX.x-VERTEX.y,0.,.46);
    VERTEX.z+=cloth*(.32*sin(phase)+.23*sin(phase*.76+2.)+.34);
    if(OUTPUT_IS_SRGB) COLOR.rgb=1.055*pow(COLOR.rgb,vec3(1./2.4))-.055;
}
void fragment() {
    ALBEDO=COLOR.rgb;
    ROUGHNESS=.94;
    BACKLIGHT=COLOR.rgb*.36;
}
