shader_type spatial;
#include "res://shop_interior.gdshaderinc"
uniform float electricity;
instance uniform float store_kind = 0.;
varying vec3 local;
varying vec3 sight;
varying flat float shop_seed;
varying float glass;
varying float reflected;

void vertex() {
    local = VERTEX;
    sight = vec3(0.);
    shop_seed = 0.;
    if (store_kind > 0.) {
        // Remove the variable storefront width when projecting into the door.
        vec3 diff = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
        vec3 scale_sq = vec3(dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz),1.,1.);
        sight = local - (diff * mat3(MODEL_MATRIX)) / scale_sq;
        shop_seed = fract(dot(MODEL_MATRIX[3].xz,vec2(.312,.154)));
    }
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
    if (store_kind > 0. && length(VERTEX)<22.) {
        float near = 1.-smoothstep(13.,22.,length(VERTEX));
        // The glazed panel is recessed inside the real timber door and handle.
        if (abs(local.z-.147)<.0015 && abs(local.x+1.04)<.366 && abs(local.y-1.47)<.516) {
            vec2 opening = (local.xy-vec2(-1.04,1.47))/vec2(.73,1.03);
            vec2 slope = sight.xy / max(.01,-sight.z) * vec2(1.41,1.);
            vec3 room = shop_interior(opening,slope,store_kind,shop_seed,near);
            float bar = 1.-smoothstep(.008,.017,abs(opening.y-.266));
            float grazing = 1.-clamp(dot(VIEW,NORMAL),0.,1.);
            vec3 tint = mix(room,vec3(.42,.53,.6),.13+.42*grazing*grazing);
            ALBEDO = mix(ALBEDO,mix(tint,vec3(.15,.09,.06),bar),near);
            EMISSION = mix(EMISSION,room*vec3(.97,.69,.38)*electricity*(1.-bar),near);
            ROUGHNESS = mix(ROUGHNESS,.22,near);
        }
        // Printed bands wrap the actual grocery boxes. Fine marks fade before
        // their pitch falls below a pixel. Leave the shelf faces unobstructed.
        if (store_kind==2. && abs(local.z-.298)<.002 && local.x>-.43 && local.y>.907 && local.y<2.06) {
            vec2 packet = fract((local.xy-vec2(-.4465,.856))/vec2(.239,.414));
            float band = 1.-smoothstep(.026,.036,abs(packet.y-.70));
            float seam = 1.-smoothstep(.014,.025,abs(packet.y-.217));
            ALBEDO = mix(ALBEDO,vec3(.94,.79,.47),near*(.84*band+.59*seam));
            ALBEDO *= 1.-.21*near*step(.74,packet.x);
        }
    }
}
