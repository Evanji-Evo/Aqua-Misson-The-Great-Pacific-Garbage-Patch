shader_type canvas_item;

uniform int cols = 15;
uniform int rows = 6;
uniform int total_frames = 90;
uniform float fps = 30.0;
uniform vec2 frame_size = vec2(1800.0, 1200.0);

void fragment() {
	int frame_idx = int(floor(TIME * fps)) % max(total_frames, 1);
	int col = frame_idx % max(cols, 1);
	int row = frame_idx / max(cols, 1);

	// Preserve exact 1800x1200 (3:2) frame aspect ratio (cover-fit, zero stretching)
	float screen_aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.000001);
	float frame_aspect = frame_size.x / max(frame_size.y, 1.0);
	vec2 local_uv = UV;
	if (screen_aspect > frame_aspect) {
		float scale_y = frame_aspect / screen_aspect;
		local_uv.y = (local_uv.y - 0.5) * scale_y + 0.5;
	} else {
		float scale_x = screen_aspect / frame_aspect;
		local_uv.x = (local_uv.x - 0.5) * scale_x + 0.5;
	}

	vec2 cell_size = vec2(1.0 / float(max(cols, 1)), 1.0 / float(max(rows, 1)));
	vec2 frame_uv = (vec2(float(col), float(row)) + clamp(local_uv, vec2(0.0), vec2(1.0))) * cell_size;
	COLOR = texture(TEXTURE, frame_uv);
}
