# Trailer de Pacto Carmesim

Gravado no próprio jogo (Godot 4.3, Movie Maker, 1080p a 24 quadros), sem montagem manual de imagens.

1. `plano.gd` grava um plano por vez (`--write-movie`); `rodar.sh` roda uma lista `plano:duração` em sequência.
   Os planos da Dama (`dama_*`) precisam do modelo do Blender da PR #214 (fora da main até ser mergeada).
2. `montar.py` corta os planos, cria as cartelas (Special Elite) e junta num vídeo mudo.
3. `audio.sh` mixa as músicas e efeitos do próprio jogo; o mux final é `ffmpeg -i video_mudo.mp4 -i audio.wav ...`.

Os caminhos em `/tmp/tr` são os da sessão em que foi feito; ajuste ao reaproveitar.
