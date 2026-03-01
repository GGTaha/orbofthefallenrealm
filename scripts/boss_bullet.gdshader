shader_type canvas_item;

void fragment() {
	// 1. Read the original pixel color from the sprite
	vec4 original_color = texture(TEXTURE, UV);
	
	// 2. Put the old Blue into the new Red channel.
	// 3. Put the old Red (which is 0) into the new Green and Blue channels.
	// This strips out the green that was making it yellow, turning Cyan (0, 1, 1) into pure Red (1, 0, 0).
	// Because White is (1, 1, 1) and Black is (0, 0, 0), your outlines and highlights stay perfectly intact!
	COLOR = vec4(original_color.b, original_color.r, original_color.r, original_color.a);
}