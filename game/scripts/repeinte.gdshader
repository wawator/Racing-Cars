shader_type spatial;
render_mode diffuse_lambert;
// Carrosserie texturée dont on peut changer la peinture. La transparence de la
// texture indique les zones peintes : vitres, phares et pare-chocs ne bougent pas.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 paint : source_color = vec3(1.0);
uniform vec3 origin : source_color = vec3(0.875, 0.475, 0.149);
uniform bool repaint = false;

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 c = t.rgb;
	float painted = clamp(t.a * 2.0 - 1.0, 0.0, 1.0);
	float dark = 1.0 - smoothstep(0.02, 0.1, max(c.r, max(c.g, c.b)));
	if (repaint) {
		// on garde les ombres et les reflets de l'image d'origine
		float shade = max(c.r, max(c.g, c.b)) / max(origin.r, max(origin.g, origin.b));
		float gloss = max(min(c.r, min(c.g, c.b)) - min(origin.r, min(origin.g, origin.b)) * shade, 0.0);
		c = mix(c, paint * clamp(shade, 0.0, 1.3) + gloss * 0.6, painted);
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.34, 0.2, dark);
}
