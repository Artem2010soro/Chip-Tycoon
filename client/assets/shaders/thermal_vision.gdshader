shader_type canvas_item;
// Мобильный GPU-шейдер ИК-тепловизора подложки кристалла (US-601 / client-perf-audit).
// Принимает предрассчитанную матрицу температур 4x4..8x8 через ImageTexture с билинейной фильтрацией (0 циклов в fragment).

uniform sampler2D thermal_tex : filter_linear, repeat_disable;
uniform float hotspot_norm : hint_range(0.1, 1.0) = 0.608;
uniform float pulse_phase : hint_range(0.0, 6.2832) = 0.0;

vec3 sample_infrared_ramp(float t) {
	vec3 cold_cyan = vec3(0.055, 0.165, 0.235);
	vec3 safe_emerald = vec3(0.118, 0.545, 0.365);
	vec3 warm_amber = vec3(0.961, 0.620, 0.043);
	vec3 crit_red = vec3(0.937, 0.267, 0.267);

	vec3 c1 = mix(cold_cyan, safe_emerald, smoothstep(0.0, 0.36, t));
	vec3 c2 = mix(c1, warm_amber, smoothstep(0.36, 0.62, t));
	return mix(c2, crit_red, smoothstep(0.62, 0.92, t));
}

void fragment() {
	float t = clamp(texture(thermal_tex, UV).r, 0.0, 1.0);
	vec3 base_col = sample_infrared_ramp(t);

	// Плавные изолинии изотерм без циклов и ветвлений
	float iso_band = abs(fract(t * 7.0) - 0.5);
	float iso_line = 1.0 - smoothstep(0.03, 0.09, iso_band);

	// Лёгкая пульсация локальных горячих точек (> порога троттлинга)
	float hot_mask = smoothstep(hotspot_norm, 1.0, t);
	float hot_pulse = hot_mask * (0.10 + 0.08 * sin(pulse_phase));

	// Тонкие инженерные сканлайны ИК-сенсора
	float scan = 0.96 + 0.04 * sin(UV.y * 160.0);

	vec3 final_rgb = (base_col * scan) + vec3(iso_line * 0.14) + vec3(hot_pulse, hot_pulse * 0.25, 0.0);
	COLOR = vec4(clamp(final_rgb, vec3(0.0), vec3(1.0)), 0.92);
}
