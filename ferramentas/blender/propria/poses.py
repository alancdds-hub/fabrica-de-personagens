"""Poses de conferência, só para as fotos: ângulos nos eixos da pessoa (x = esquerda, y = cima, z = frente), como os de
addons/fabrica_personagens/poses/basicas.poses.json. "*" vale para os dois lados; o direito é o espelho."""

NATURAL = {"*UpperArm": (-6, 0, -76), "*LowerArm": (0, -20, 0), "*Hand": (0, 0, 4), "*UpperLeg": (0, 0, 1.5), "dedos": .35}
POSES = {
    "t": {},
    "natural": NATURAL,
    "passo": {**NATURAL, "LeftUpperLeg": (-26, 0, 1), "LeftLowerLeg": (10, 0, 0), "LeftFoot": (4, 0, 0), "RightUpperLeg": (20, 0, -1), "RightLowerLeg": (26, 0, 0), "RightFoot": (-4, 0, 0), "RightToes": (-18, 0, 0),
              "LeftUpperArm": (20, 0, -74), "RightUpperArm": (-26, 0, 74), "LeftLowerArm": (0, -18, 0), "RightLowerArm": (0, 34, 0), "Spine": (2, 0, 0)},
    "sentado": {"*UpperLeg": (-86, 0, 5), "*LowerLeg": (86, 0, 0), "*UpperArm": (-26, 0, -70), "*LowerArm": (0, -62, 0), "*Hand": (0, 0, 6), "Spine": (3, 0, 0), "dedos": .3},
    "bracos_90": {"dedos": .1},
    "bracos_cima": {"*UpperArm": (0, 0, 62), "*Shoulder": (0, 0, 14), "*LowerArm": (0, 0, 14), "dedos": .15},
    "mao_na_cintura": {**NATURAL, "LeftUpperArm": (14, 0, -46), "LeftLowerArm": (0, -10, -104), "LeftHand": (0, -6, -22)},
    "cotovelo_90": {"*UpperArm": (-10, 0, -70), "*LowerArm": (0, -90, 0), "dedos": .4},
    "punho_fechado": {"*UpperArm": (-10, 0, -60), "*LowerArm": (0, -100, 0), "dedos": 1.0},
    "espada": {**NATURAL, "RightUpperArm": (-16, 0, 66), "RightLowerArm": (0, 78, 0), "RightHand": (0, 0, 0), "dedos_d": .95},
    "agachado": {"*UpperLeg": (-100, 0, 8), "*LowerLeg": (120, 0, 0), "*Foot": (-20, 0, 0), "*UpperArm": (-50, 0, -50), "*LowerArm": (0, -30, 0), "Spine": (14, 0, 0), "dedos": .3},
}


def ossos(nome):
    """{osso: ângulos}, com os dois lados e os dedos já abertos."""
    saida, d = {}, POSES[nome]
    for osso, a in d.items():
        if osso.startswith("dedos"):
            for l in ("Left", "Right"):
                if osso == "dedos" and f"dedos_{'e' if l == 'Left' else 'd'}" in d or osso == "dedos_e" and l == "Right" or osso == "dedos_d" and l == "Left":
                    continue
                e = 1 if l == "Left" else -1
                for k, dedo in enumerate(("Index", "Middle", "Ring", "Little")):
                    for junta, g in (("Proximal", 74), ("Intermediate", 92), ("Distal", 58)):
                        saida[l + dedo + junta] = (0, 0, -e * g * a * (.94 + .04 * k))
                saida[l + "ThumbMetacarpal"] = (22 * a, -e * 12 * a, -e * 14 * a)
                saida[l + "ThumbProximal"] = (0, e * 26 * a, -e * 24 * a)
                saida[l + "ThumbDistal"] = (0, e * 34 * a, -e * 22 * a)
        elif osso.startswith("*"):
            saida["Left" + osso[1:]] = a
            saida["Right" + osso[1:]] = (a[0], -a[1], -a[2])
        else:
            saida[osso] = a
    return saida
