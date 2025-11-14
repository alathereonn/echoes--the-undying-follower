shader_type canvas_item;

uniform float scanline_strength : hint_range(0.0,1.0) = 0.25;
uniform float vignette_strength : hint_range(0.0,1.0) = 0.35;
uniform float curvature         : hint_range(0.0,0.6) = 0.12;
uniform float noise_strength    : hint_range(0.0,0.2) = 0.03;

void fragment() {
    vec2 uv = UV;

    // Curvature (barrel)
    vec2 centered = uv * 2.0 - 1.0;
    float r = dot(centered, centered);
    uv = uv + centered * r * curvature * 0.25;

    vec4 col = texture(TEXTURE, uv);

    // Scanlines
    float scan = sin((UV.y + TIME * 0.6) * 3.14159 * 360.0) * 0.5 + 0.5;
    col.rgb *= mix(1.0, 0.7 + 0.3 * scan, scanline_strength);

    // Vignette
    float vig = smoothstep(1.4, 0.4, r);
    col.rgb *= mix(1.0, vig, vignette_strength);

    // Noise
    float n = fract(sin(dot(UV + TIME, vec2(12.9898,78.233))) * 43758.5453);
    col.rgb += (n - 0.5) * noise_strength;

    COLOR = col;
}
