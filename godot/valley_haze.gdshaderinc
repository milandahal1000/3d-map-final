// Extra haze stays down in the inhabited basin. Thin it above the valley
// floor so the real terrain silhouettes remain distinct behind the city.
// The environment already supplies the distance fog in heavy rain.
uniform vec3 basin_light : source_color;

void valley_haze(float height, float distance_m, float rain, inout vec3 diffuse, inout vec3 glow) {
    if (distance_m>65. && rain<1.) {
        // Thin the layer smoothly, without a hard horizontal band across
        // slopes that rise out of it. Limit the contribution on long views.
        float rise = max(0.,height-25.)*.009;
        float layer = (1.-rain)/(1.+rise*rise);
        float visibility = .12+.88*exp(-.00094*(distance_m-65.)*layer);
        diffuse *= visibility;
        glow = mix(basin_light,glow,visibility);
    }
}
