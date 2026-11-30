class_name RoomDicasHud
extends RefCounted
# Faixa de dica da primeira vez (modelo A): plaquinha escura no centro de baixo, uma dica por vez, no
# estilo do HUD fosco (linha clara fina). Em combate sobe para ficar acima da barra de ações. Pixels da tela.

const WIDTH := 400.0
const HEIGHT := 34.0
const BOTTOM := 524.0  # borda de baixo na exploração
const BOTTOM_COMBAT := 462.0  # acima da barra de ações
const FONT := 10
const PISTA_PERTO := 260.0  # mesma distância em que a bolinha da pista ganha o anel
const INIMIGO_FATOR := 1.6  # a dica de agachar aparece um pouco antes de o inimigo perceber (provisório)
const OCIOSO_S := 8.0  # segundos parado na vez do jogador até sugerir passar a vez (provisório)
const INK := Color(0.96, 0.94, 0.9)
const DIM := Color(0.58, 0.57, 0.55)

var room: TestRoom
var _ociosa_key := ""
var _ociosa_desde := 0


func _init(owner_room: TestRoom) -> void:
	room = owner_room


# A faixa fica escondida com a caixa de texto aberta, o inventário aberto ou o jogador sem a vez.
func visivel() -> bool:
	if room.inv_panel and room.inv_panel.open:
		return false
	var dialogo = room.get("dialog_layer")
	if dialogo != null and dialogo.visible:
		return false
	if room.mode == TestRoom.Mode.COMBAT:
		return room._player_ready()
	return true


# O que a cena vive agora, para a dica aparecer só quando a habilidade serve (Léo, 16/11).
func contexto() -> Dictionary:
	var ctx := {"combate": room.mode == TestRoom.Mode.COMBAT, "pista": false, "inimigo": false}
	if ctx["combate"]:
		ctx["ocioso"] = _ocioso()
		return ctx
	ctx["grupo"] = room.party.size() >= 2
	var luz = room.get("luz_dinamica")
	ctx["noite"] = luz != null and luz.noturno
	var arma: Dictionary = room.player.weapon
	var tam := int(arma.get("mag_size", 0))
	if tam > 0 and room.inventory.count(room.ammo_item(str(arma["id"]))) > 0:
		ctx["pente_baixo"] = int(room.player.mag.get(str(arma["id"]), 0)) * 3 <= tam
	var cena = room.get("scenario")
	if cena != null:
		for cid in cena.clues:
			if not room.seen_clues.has(cid) and room.player.pos.distance_to(cena.clues[cid].pos) <= PISTA_PERTO:
				ctx["pista"] = true
				break
	if not room.player.crouched:
		for e in room.enemies:
			if e.is_alive() and room.player.pos.distance_to(e.pos) <= e.perception * INIMIGO_FATOR:
				ctx["inimigo"] = true
				break
	return ctx


# Verdadeiro quando o jogador está na vez, com PA, e não mexe em nada (PA e unidade iguais) há OCIOSO_S segundos.
func _ocioso() -> bool:
	if not room._player_ready():
		_ociosa_key = ""
		return false
	var key := "%d:%d" % [room.player.get_instance_id(), room.player.pa]
	if key != _ociosa_key:
		_ociosa_key = key
		_ociosa_desde = Time.get_ticks_msec()
	return room.player.pa > 0 and (Time.get_ticks_msec() - _ociosa_desde) / 1000.0 >= OCIOSO_S


func _draw_dica(font: Font, to_world: Transform2D) -> void:
	var p := Dicas.atual(contexto())
	if p.is_empty() or not visivel():
		return
	var bottom := BOTTOM_COMBAT if room.mode == TestRoom.Mode.COMBAT else BOTTOM
	var rect := Rect2(480.0 - WIDTH * 0.5, bottom - HEIGHT, WIDTH, HEIGHT)
	var pos := to_world * rect.position
	var box := Rect2(pos, rect.size)
	room.draw_rect(box, Color(0.05, 0.045, 0.045, 0.8))
	room.draw_rect(box, Color(1, 1, 1, 0.22), false, 0.5)
	var y := rect.position.y + HEIGHT * 0.5 + 3.5
	var antes: String = p["antes"]
	var tecla: String = p["tecla"]
	var depois: String = p["depois"]
	var wa := font.get_string_size(antes, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
	var wk := 0.0 if tecla == "" else font.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x + 8.0
	var wd := 0.0 if depois == "" else font.get_string_size(depois, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
	var gap := 4.0
	var total := wa + (gap + wk if tecla != "" else 0.0) + (gap + wd if depois != "" else 0.0)
	var x := 480.0 - total * 0.5
	room.party_hud._draw_soft_text(font, to_world * Vector2(x, y), antes, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, INK)
	x += wa + gap
	if tecla != "":
		var chip := Rect2(to_world * Vector2(x, y - 11.0), Vector2(wk, 14.0))
		room.draw_rect(chip, Color(0.14, 0.12, 0.11, 0.95))
		room.draw_rect(chip, Color(1, 1, 1, 0.55), false, 0.5)
		room.party_hud._draw_soft_text(font, to_world * Vector2(x + 4.0, y - 0.5), tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, INK)
		x += wk + gap
	if depois != "":
		room.party_hud._draw_soft_text(font, to_world * Vector2(x, y), depois, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, INK)
