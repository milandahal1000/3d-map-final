shader_type spatial;
uniform float electricity;
varying float glass;
varying float reflected;

void vertex() {
    // The kit reserves pure cyan for the luminaire, separate from its housing.
    glass = float(COLOR.r < .01 && COLOR.g > .98 && COLOR.b > .98);
    if (OUTPUT_IS_SRGB) COLOR.rgb = max(vec3(0.), 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055);
    // Warm bounce light stays on the display when the nearby spotlight fades.
    float height = smoothstep(.25, 1.95, VERTEX.y) * (1. - smoothstep(2.12, 2.28, VERTEX.y));
    reflected = height * (1. - smoothstep(.7, 1.8, abs(VERTEX.x - .52)));
}

void fragment() {
    ALBEDO = mix(COLOR.rgb, vec3(.81, .77, .68), glass);
    ROUGHNESS = mix(.8, .32, glass);
    EMISSION = electricity * (vec3(2.8, 1.69, .75) * glass + COLOR.rgb * vec3(.54, .33, .15) * reflected);
}
