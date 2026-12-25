// Camadas e marcas do NPC dentro do shader do personagem (o par de marcas_vivas.gd).
//
// Num shader proprio, bastam tres linhas:
//   #include "camadas.gdshaderinc"                        no comeco
//   camada_repouso = CUSTOM0.xyz;                         em vertex()
//   cor = camadas_na_cor(cor, camada_repouso);            em fragment(), com a cor do material ja pronta (linear)
// Num shader de fora, o perfil da base diz onde elas entram (bases/*.camadas.json, "shader"), e o original nao muda.
//
// Nao usa UV: CUSTOM0 e a posicao do ponto em repouso, em metros, antes de forma, pose e expressao.

uniform sampler2D camada_textura : filter_linear_mipmap, repeat_disable, hint_default_transparent;
// 0 = nada, 1 = rosto, 2 = corpo ou roupa.
uniform float camada_parte = 0.0;
// Rosto: z do eixo, y do topo, altura, meio angulo. Corpo: z do eixo, y do topo, y do quadril, ate onde a manga desce.
uniform vec4 camada_onde = vec4(0.0);
// Braco: x do ombro, y, z, comprimento.
uniform vec4 camada_braco = vec4(0.0);
// Cor de luto ou de festa (a = quanto) e o brilho medio do tecido.
uniform vec4 camada_tecido : source_color = vec4(0.0);
uniform float camada_brilho = 0.4;
varying vec3 camada_repouso;

vec2 camada_na_area(vec2 uv, vec4 area) {
	return (area.xy + clamp(uv, vec2(0.0), vec2(1.0)) * area.zw) / 1024.0;
}

// A cor dos desenhos neste ponto, ja multiplicada pela transparencia. As areas sao as mesmas de marcas_vivas.gd.
vec4 camada_no_ponto(vec3 p, float passo) {
	const float VOLTA = 6.283185307;
	float pontos = 850.0;
	vec2 uv;
	if (camada_parte < 1.5) {
		uv = vec2(0.5 + atan(p.x, p.z - camada_onde.x) / (2.0 * camada_onde.w), (camada_onde.y - p.y) / camada_onde.z);
		pontos = 3200.0;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			return vec4(0.0);
		}
	} else if (p.y > camada_onde.w && abs(p.x) - camada_braco.x > max((camada_braco.y - p.y) * 0.35, 0.0)) {
		// Embaixo do ombro a divisa do braco com o tronco e inclinada: o lado do peito e do tronco.
		float lado = sign(p.x);
		float giro = atan(p.z - camada_braco.z, p.y - camada_braco.y) / VOLTA;
		uv = vec2(0.5 - lado * giro, (abs(p.x) - camada_braco.x) / camada_braco.w);
		if (uv.y > 1.0) {
			return vec4(0.0);
		}
		uv = camada_na_area(uv, vec4(768.0, lado > 0.0 ? 0.0 : 512.0, 256.0, 512.0));
	} else {
		if (p.y > camada_onde.y || p.y < 0.0) {
			return vec4(0.0);
		}
		float a = fract(atan(p.x, p.z - camada_onde.x) / VOLTA + 0.25);
		if (p.y > camada_onde.z) {
			uv = camada_na_area(vec2(a, (camada_onde.y - p.y) / (camada_onde.y - camada_onde.z)), vec4(0.0, 0.0, 768.0, 512.0));
		} else {
			uv = camada_na_area(vec2(a, 1.0 - p.y / camada_onde.z), vec4(0.0, 512.0, 768.0, 512.0));
		}
	}
	vec2 meio = 0.5 / vec2(textureSize(camada_textura, 0));
	return textureLod(camada_textura, clamp(uv, meio, 1.0 - meio), clamp(log2(max(passo * pontos, 1.0)), 0.0, 4.0));
}

vec3 camadas_na_cor(vec3 cor, vec3 repouso) {
	// As derivadas ficam fora de qualquer "se": dentro dele a placa pode errar.
	float passo = max(length(dFdx(repouso)), length(dFdy(repouso)));
	if (camada_tecido.a > 0.0) {
		float luz = dot(cor, vec3(0.2126, 0.7152, 0.0722)) / max(camada_brilho, 0.01);
		cor = mix(cor, camada_tecido.rgb * clamp(luz, 0.35, 1.35), camada_tecido.a);
	}
	if (camada_parte > 0.5) {
		vec4 c = camada_no_ponto(repouso, passo);
		if (c.a > 0.004) {
			vec3 s = clamp(c.rgb / c.a, vec3(0.0), vec3(1.0));
			// Do sRGB da imagem para a cor linear da luz.
			cor = mix(cor, s * (s * (s * 0.305306011 + 0.682171111) + 0.012522878), c.a);
		}
	}
	return cor;
}

// A cor de sombra muda na mesma medida que a cor de luz mudou.
vec3 camadas_na_sombra(vec3 sombra, vec3 cor_antes, vec3 cor_depois) {
	return min(sombra * (cor_depois / max(cor_antes, vec3(0.004))), max(sombra, cor_depois));
}
