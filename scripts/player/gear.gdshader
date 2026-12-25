shader_type canvas_item;
// Colours gear pictures in the game. Greys take the item's tint, gold its trim and pink its gem, so one picture serves
// many items and the details never drown in the tint. Also adds the slow glint, the halo and the cover of arms and head.

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 trim : source_color = vec4(0.949, 0.757, 0.294, 1.0);
uniform vec4 gem : source_color = vec4(0.37, 0.82, 1.0, 1.0);
// Costumes keep the colours of their picture.
uniform bool painted = false;
uniform float shine = 0.0;
uniform float glow = 0.0;
uniform vec2 cells = vec2(1.0);
// Where the body hides this piece. `pick` chooses the mask channel; the picture's place in the frame is axis_x, axis_y, spot.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec3 pick = vec3(0.0);
uniform vec2 axis_x = vec2(1.0, 0.0);
uniform vec2 axis_y = vec2(0.0, 1.0);
uniform vec2 spot = vec2(0.0);
uniform vec2 cell = vec2(0.0);

varying vec2 at;

void vertex() {
	at = (axis_x * VERTEX.x + axis_y * VERTEX.y + spot) / 160.0 + 0.5;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	vec3 c = texel.rgb;
	float high = max(max(c.r, c.g), c.b) + 0.0001;
	float low = min(min(c.r, c.g), c.b);
	float jewel = clamp((min(c.r, c.b) - c.g) / high / 0.36, 0.0, 1.0);
	float gold = smoothstep(0.22, 0.40, (min(c.r, c.g) - c.b) / high);
	float plain = 1.0 - smoothstep(0.10, 0.26, (high - low) / high);
	float pulse = 0.5 + 0.5 * sin(TIME * 2.2);
	vec3 color = mix(c * mix(vec3(1.0), tint.rgb, plain), min(high / 0.949, 1.05) * trim.rgb, gold);
	if (jewel > 0.2) {
		color = min(high * 1.05, 1.0) * mix(tint.rgb, gem.rgb * (1.0 + 0.35 * shine * pulse), jewel);
	}
	if (painted) {
		color = c;
	}
	if (shine > 0.0) {
		vec2 local = fract(UV * cells);
		float sweep = fract(TIME * 0.22) * 4.0 - 0.6;
		float band = 1.0 - smoothstep(0.0, 0.09, abs(local.x + local.y * 0.35 - sweep));
		color += band * shine * smoothstep(0.45, 0.8, high) * 0.8;
	}
	float alpha = texel.a;
	if (glow > 0.0 && alpha < 0.996) {
		float near = 0.0;
		for (int i = 0; i < 8; i++) {
			vec2 way = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854));
			near += texture(TEXTURE, UV + way * TEXTURE_PIXEL_SIZE * 3.0).a + texture(TEXTURE, UV + way * TEXTURE_PIXEL_SIZE * 7.0).a * 0.6;
		}
		float halo = clamp(near / 9.0, 0.0, 1.0) * glow * (0.55 + 0.45 * pulse);
		float total = alpha + halo * (1.0 - alpha);
		color = mix(mix(gem.rgb, vec3(1.0), 0.25), color, alpha / max(total, 0.001));
		alpha = total;
	}
	if (pick != vec3(0.0) && at == clamp(at, 0.0, 1.0)) {
		vec2 inside = clamp(at, vec2(0.01), vec2(0.99));
		alpha *= 1.0 - smoothstep(0.35, 0.65, dot(texture(mask, (cell + inside) / vec2(8.0, 12.0)).rgb, pick));
	}
	COLOR = vec4(color, alpha);
}
