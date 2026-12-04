shader_type spatial;
// Contorno branco do alvo sob a mira no combate (Léo, 04/12: "contorno preciso, em volta de todo corpo, um tanto
// grosso"). Casco invertido: a malha (já com o esqueleto aplicado) é inflada pela normal e só as faces de trás são
// desenhadas, então sobra uma borda branca colada na silhueta. Vai como material_overlay do modelo 3D.
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;

uniform float largura = 0.035;  // metros do mundo (provisório)
uniform float recuo = 0.08;  // m: o casco vai um pouco para trás (longe da câmera) e não fura roupas e camadas do corpo
uniform vec4 cor : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void vertex() {
	float escala = max(length(MODEL_MATRIX[0].xyz), 0.0001);  // modelos importados em cm: largura sempre em metros
	VERTEX += normalize(NORMAL) * largura / escala;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.z -= recuo;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = cor.rgb;
}
