shader_type spatial;
render_mode diffuse_lambert;
// Carrosserie texturée dont on peut changer la peinture : tout ce qui est
// proche de la couleur d'origine et bien saturé prend la nouvelle couleur,
// en gardant ses ombres ; vitres, phares et pare-chocs ne bougent pas.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 paint : source_color = vec3(1.0);
uniform vec3 origin : source_color = vec3(0.95, 0.45, 0.08);
uniform bool repaint = false;
uniform float hue_width = 0.045;

vec3 hsv(vec3 c) {
	vec4 p = mix(vec4(c.bg, -1.0, 2.0 / 3.0), vec4(c.gb, 0.0, -1.0 / 3.0), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-6)), d / (q.x + 1e-6), q.x);
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float dark = 1.0 - smoothstep(0.02, 0.1, max(c.r, max(c.g, c.b)));
	if (repaint) {
		vec3 h = hsv(c), o = hsv(origin);
		float d = abs(fract(h.x - o.x + 0.5) - 0.5);
		float m = (1.0 - smoothstep(hue_width, hue_width * 1.6, d)) * smoothstep(0.55, 0.72, h.y);
		c = mix(c, paint * clamp(h.z / o.z, 0.0, 1.25), m);
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.32, 0.08, dark);
	SPECULAR = 0.5;
}
