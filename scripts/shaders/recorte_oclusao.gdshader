shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Recorte circular estilo HD-2D (dithering Bayer 4x4) apenas ao redor dos irmãos
// quando uma construção fica entre a câmera e o jogador. Mantém a construção
// sólida no resto da tela e preserva texturas pixel-art (triplanar ou UV normal).

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform bool has_albedo_tex = false;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.92;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;

uniform bool use_triplanar = false;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);

uniform bool use_emission = false;
uniform vec4 emission_color : source_color = vec4(0.0);
uniform float emission_energy = 1.0;
uniform sampler2D emission_tex : source_color, filter_nearest, repeat_enable;
uniform bool has_emission_tex = false;

uniform vec3 cam_world_pos = vec3(0.0);
uniform vec3 player_world_pos = vec3(0.0);
uniform vec3 companion_world_pos = vec3(0.0);
uniform float cutout_inner_radius = 1.15;
uniform float cutout_outer_radius = 2.05;
uniform float cutout_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 sample_triplanar(sampler2D tex, vec3 pos, vec3 norm) {
	vec3 w = abs(norm);
	w = max(w - 0.15, vec3(0.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 p = pos * uv1_scale + uv1_offset;
	vec4 tx = texture(tex, vec2(p.z, -p.y));
	vec4 ty = texture(tex, vec2(p.x, p.z));
	vec4 tz = texture(tex, vec2(p.x, -p.y));
	return tx * w.x + ty * w.y + tz * w.z;
}

float bayer4x4(ivec2 px) {
	int x = px.x & 3;
	int y = px.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | (((x ^ y) & 2) << 0) | ((y & 2) >> 1);
	return (float(b) + 0.5) / 16.0;
}

float hole_factor_for_target(vec3 frag_pos, vec3 target_pos) {
	vec3 ray = target_pos - cam_world_pos;
	float ray_len_sq = dot(ray, ray);
	if (ray_len_sq < 0.01) {
		return 0.0;
	}
	vec3 to_frag = frag_pos - cam_world_pos;
	float t = dot(to_frag, ray) / ray_len_sq;
	// Só recorta geometria estritamente À FRENTE do personagem (entre câmera e alvo)
	if (t <= 0.05 || t >= 0.97) {
		return 0.0;
	}
	vec3 closest = cam_world_pos + ray * t;
	float perp_dist = length(frag_pos - closest);
	float solid_fade = smoothstep(cutout_inner_radius, cutout_outer_radius, perp_dist);
	// Suaviza perto do plano do personagem para evitar corte abrupto na parede atrás dele
	float depth_fade = smoothstep(0.97, 0.86, t);
	return (1.0 - solid_fade) * depth_fade;
}

void fragment() {
	if (cutout_strength > 0.005) {
		float h_lider = hole_factor_for_target(v_world_pos, player_world_pos);
		float h_comp = hole_factor_for_target(v_world_pos, companion_world_pos);
		float hole = max(h_lider, h_comp) * cutout_strength;
		if (hole > 0.005) {
			// Pixelização 2x2 no dithering para combinar com o estilo HD-2D
			ivec2 dpx = ivec2(floor(FRAGCOORD.xy * 0.5));
			if (hole > bayer4x4(dpx)) {
				discard;
			}
		}
	}

	vec4 col = albedo_color;
	if (has_albedo_tex) {
		vec4 tex_col = use_triplanar
			? sample_triplanar(albedo_tex, v_world_pos, v_world_normal)
			: texture(albedo_tex, UV * uv1_scale.xy + uv1_offset.xy);
		col *= tex_col;
	}
	ALBEDO = col.rgb;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;

	if (use_emission) {
		vec3 em = emission_color.rgb;
		if (has_emission_tex) {
			vec4 et = use_triplanar
				? sample_triplanar(emission_tex, v_world_pos, v_world_normal)
				: texture(emission_tex, UV * uv1_scale.xy + uv1_offset.xy);
			em *= et.rgb;
		}
		EMISSION = em * emission_energy;
	}
}
