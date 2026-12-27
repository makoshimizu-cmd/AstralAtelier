shader_type canvas_item;
// The hall sprite covers about six viewport texels per screen pixel.
// Average the transparent render in premultiplied space to retain thin trim.
render_mode blend_premul_alpha;
void fragment() {
    vec2 step_uv = fwidth(UV) / 3.0;
    vec4 total = vec4(0.0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            total += texture(TEXTURE, UV + vec2(float(x), float(y)) * step_uv);
        }
    }
    COLOR = total / 9.0;
}
