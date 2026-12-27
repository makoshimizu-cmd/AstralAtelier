shader_type canvas_item;
// Suppress near-transparent background haze in reduced sprites.
void fragment() {
    COLOR.a *= smoothstep(0.055, 0.23, COLOR.a);
}
