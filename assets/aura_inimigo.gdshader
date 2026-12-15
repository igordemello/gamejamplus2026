shader_type canvas_item;
render_mode unshaded;

// só a borda do desenho, na cor do inimigo, brilhando no escuro (o desenho mesmo fica no sprite de baixo):
// um pixel forte colado e um fraco por fora
uniform vec4 cor : source_color = vec4(1.0);
uniform float forca = 1.0;

void fragment() {
	float borda = 0.0;
	if (texture(TEXTURE, UV).a < 0.1) {
		for (float d = 2.0; d >= 1.0; d -= 1.0) {
			vec2 p = TEXTURE_PIXEL_SIZE * d;
			float perto = max(max(texture(TEXTURE, UV + vec2(p.x, 0.0)).a, texture(TEXTURE, UV - vec2(p.x, 0.0)).a),
				max(texture(TEXTURE, UV + vec2(0.0, p.y)).a, texture(TEXTURE, UV - vec2(0.0, p.y)).a));
			if (perto > 0.1) {
				borda = d == 1.0 ? 1.0 : 0.3;
			}
		}
	}
	COLOR = vec4(cor.rgb, cor.a * borda * clamp(forca, 0.0, 1.5));
}
