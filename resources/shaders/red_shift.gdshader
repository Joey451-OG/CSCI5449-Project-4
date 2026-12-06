shader_type canvas_item;
// Recolors a sprite to shades of `tint`, keeping its brightness and transparency.
// Used for the Boss Monk's red heal animation and damaging zone.

uniform vec4 tint : source_color = vec4(1.0, 0.12, 0.08, 1.0);
// Brightens the result, since pure red reads darker than the original colors.
uniform float brightness = 1.6;

void fragment() {
	// COLOR is already the texture color times modulate.
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = clamp(tint.rgb * lum * brightness, 0.0, 1.0);
}
