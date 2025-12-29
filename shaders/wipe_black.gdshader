shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0; // 0=belum nutup, 1=full nutup
uniform float softness : hint_range(0.0, 0.2) = 0.04; // tepi halus

void fragment() {
	// UV.y: 0 di atas, 1 di bawah
	// kita mau nutup dari bawah ke atas:
	// kalau UV.y > (1 - progress) berarti area bawah sudah ketutup.
	float edge = 1.0 - progress;

	// alpha 1 di bawah edge, 0 di atasnya, dengan tepi halus
	float a = smoothstep(edge - softness, edge + softness, UV.y);

	COLOR = vec4(0.0, 0.0, 0.0, a);
}
