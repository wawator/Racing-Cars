shader_type spatial;
render_mode diffuse_lambert;
// Carrosserie texturée dont on peut changer la peinture. La transparence de la
// texture indique les zones peintes : vitres, phares et pare-chocs ne bougent pas.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 paint : source_color = vec3(1.0);
uniform vec3 origin : source_color = vec3(0.875, 0.475, 0.149);
uniform bool repaint = false;
uniform int special = 0;   // 1 or, 2 arc-en-ciel, 3 galaxie
varying vec3 v;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }

void vertex() { v = VERTEX; }

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 c = t.rgb;
	float painted = clamp(t.a * 2.0 - 1.0, 0.0, 1.0);
	float dark = 1.0 - smoothstep(0.02, 0.1, max(c.r, max(c.g, c.b)));
	if (repaint) {
		vec3 coat = paint;
		float extra = 0.0;
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		if (special == 1) {
			coat = mix(vec3(0.42, 0.17, 0.01), vec3(0.92, 0.50, 0.04), 0.5 + 0.5 * NORMAL.y) + rim * vec3(0.35, 0.22, 0.04);
			extra = 0.35 * smoothstep(0.96, 1.0, sin(v.z * 1.6 + v.y * 1.2 - TIME * 2.0));
		} else if (special == 2) {
			coat = 0.42 + 0.42 * cos(6.2832 * (v.z * 0.34 + v.y * 0.15 - TIME * 0.12 + vec3(0.0, 0.33, 0.67)));
			coat *= coat * 1.5;
		} else if (special == 3) {
			float n = sin(v.x * 3.0 + v.z * 2.0) * sin(v.z * 3.4 - v.y * 4.0) * 0.5 + 0.5;
			coat = mix(vec3(0.02, 0.02, 0.10), vec3(0.22, 0.03, 0.34), n) + rim * vec3(0.05, 0.12, 0.45);
			vec2 g = vec2(v.z + v.x * 0.5, v.y + v.x * 0.8) * 9.0;
			float s = h(floor(g));
			vec2 q = fract(g) - 0.5;
			extra = step(0.80, s) * smoothstep(0.16, 0.02, length(q)) * (0.6 + 0.4 * sin(TIME * 3.0 + s * 60.0));
		}
		// on garde les ombres et les reflets de l'image d'origine
		float shade = max(c.r, max(c.g, c.b)) / max(origin.r, max(origin.g, origin.b));
		float gloss = max(min(c.r, min(c.g, c.b)) - min(origin.r, min(origin.g, origin.b)) * shade, 0.0);
		c = mix(c, coat * clamp(shade, 0.0, 1.3) + gloss * 0.6 + extra, painted);
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.34, 0.2, dark);
}
