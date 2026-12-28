shader_type spatial;
render_mode diffuse_lambert;
// Objet fabriqué avec Higgsfield. On peut changer sa couleur principale (« key »)
// sans toucher au reste : étiquette, bois, poils de brosse, visière…
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 key : source_color = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform int mode = 0;          // 0 tel quel, 1 remplace « key », 2 remplace le blanc
uniform float low = 0.15;      // couleur trop pâle pour être remplacée
uniform float above = -1.0;    // seulement au-dessus de cette hauteur
uniform float cut = -1.0;      // rien en dessous (pilote debout dans un toit ouvrant)
uniform float light = 1.12;
uniform float glow = 0.0;
uniform float neon = 0.0;       // les couleurs vives s'allument
uniform float rough = 0.42;
varying vec3 coat;
varying float y;

void vertex() {
	coat = tint * pow(COLOR.rgb, vec3(2.2));
	y = VERTEX.y;
}

void fragment() {
	if (y < cut) discard;
	vec3 c = texture(tex, UV).rgb;
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	if (mode == 1) {
		vec3 a = c - dot(c, vec3(0.3333)), b = key - dot(key, vec3(0.3333));
		float same = smoothstep(0.80, 0.93, dot(normalize(a + 1e-5), normalize(b + 1e-5)));
		float vivid = smoothstep(low, low + 0.1, length(a) / max(hi, 0.02));
		float shade = min(hi / max(key.r, max(key.g, key.b)), 1.5);
		vec3 to = coat * shade + lo * 0.35;
		c = mix(c, to, same * vivid * step(above, y));
	} else if (mode == 2) {
		float pale = smoothstep(0.16, 0.30, hi) * smoothstep(0.35, 0.2, (hi - lo) / max(hi, 0.02));
		c = mix(c, coat * min(hi / 0.62, 1.35), pale * step(above, y));
	}
	ALBEDO = c * light;
	EMISSION = c * (glow + neon * smoothstep(0.35, 0.6, (hi - lo) / max(hi, 0.02)) * smoothstep(0.05, 0.2, hi));
	ROUGHNESS = rough;
	SPECULAR = 0.45;
}
