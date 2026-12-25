"""Limites das formas e combinações que a cópia confere. Usado no Python normal e dentro do Blender.

Os limites que a tela usa ficam nos perfis das bases (addons/fabrica_personagens/bases/*.tres, campo "formas").
Um teste avisa se passarem dos que foram conferidos aqui.
"""
# Suba quando a conta da cópia mudar: todas as peças são refeitas.
VERSAO = 1

LIMITES = {
    "corpo_busto": (-1.0, 1.0), "corpo_cintura": (-1.0, 1.0), "corpo_quadril": (-1.0, 1.0),
    "corpo_coxas": (-1.0, 1.0), "corpo_ombros": (-1.0, 1.0), "corpo_bracos": (-1.0, 1.0),
    "corpo_peito": (-1.0, 1.0), "corpo_barriga": (-0.3, 1.0), "corpo_peso": (-0.6, 1.0),
    "corpo_musculo": (-0.6, 1.0),
    "rosto_queixo": (-1.0, 1.0), "rosto_mandibula": (-1.0, 1.0), "rosto_fino": (-1.0, 1.0),
    "rosto_macas": (-1.0, 1.0), "rosto_nariz": (-1.0, 1.0), "rosto_olhos": (-1.0, 1.0),
}

COMBINACOES = {
    "gordo": {"corpo_peso": 1.0, "corpo_barriga": 1.0},
    "cheio de curvas": {"corpo_peso": 0.5, "corpo_busto": 1.0, "corpo_quadril": 1.0, "corpo_coxas": 1.0,
                        "corpo_cintura": 0.5},
    "forte": {"corpo_musculo": 1.0, "corpo_ombros": 1.0, "corpo_peito": 1.0, "corpo_cintura": 0.5},
    "forte e gordo": {"corpo_musculo": 1.0, "corpo_peso": 1.0, "corpo_barriga": 0.6},
    "magro": {"corpo_peso": -0.6, "corpo_quadril": -0.6, "corpo_busto": -1.0, "corpo_barriga": -0.3},
}
