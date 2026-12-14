extends SceneTree
## A PASTA DE DADOS DA BATERIA (Fase Ambiente, E.4). Imprime onde fica o
## user:// deste processo, numa linha "USER_DIR=<caminho>".
##
## O tests/ambiente_da_bateria.sh roda este script uma vez por bateria, com a
## variável que troca a pasta de dados (APPDATA no Windows, XDG_DATA_HOME no
## Linux), para saber onde semear o config.cfg e para conferir que a troca
## pegou: se o user:// não estiver dentro da pasta da bateria, ela para antes
## de rodar qualquer teste (assim nunca toca no config.cfg do dono).


func _initialize() -> void:
	print("USER_DIR=", OS.get_user_data_dir())
	quit(0)
