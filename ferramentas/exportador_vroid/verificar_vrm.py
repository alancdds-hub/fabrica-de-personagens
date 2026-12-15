"""Confere um .vrm exportado contra as regras de docs/F1_REGRAS_EXPORTACAO.md.

Uso sozinho:  python verificar_vrm.py caminho\\arquivo.vrm [titulo_esperado]
"""

from __future__ import annotations

import json
import struct
import sys
from pathlib import Path


def ler_json_glb(caminho: Path) -> dict:
    with open(caminho, "rb") as f:
        cab = f.read(20)
        if len(cab) < 20 or cab[:4] != b"glTF":
            raise ValueError("não é um arquivo glTF binário (.vrm)")
        tam = struct.unpack("<I", cab[12:16])[0]
        return json.loads(f.read(tam))


def verificar(caminho: Path, titulo: str | None = None) -> list[str]:
    """Devolve a lista de problemas (vazia = tudo certo)."""
    problemas: list[str] = []
    if not caminho.exists():
        return [f"arquivo não existe: {caminho}"]
    if caminho.stat().st_size < 1_000_000:
        problemas.append(f"arquivo pequeno demais ({caminho.stat().st_size} bytes)")
    try:
        j = ler_json_glb(caminho)
    except Exception as e:  # noqa: BLE001
        return problemas + [f"não consegui ler o VRM: {e}"]

    vrm = j.get("extensions", {}).get("VRMC_vrm")
    if not vrm:
        return problemas + ["não é VRM 1.0 (falta VRMC_vrm)"]
    meta = vrm.get("meta", {})
    if titulo is not None and meta.get("name") != titulo:
        problemas.append(f"título é '{meta.get('name')}', esperado '{titulo}'")
    if not meta.get("authors"):
        problemas.append("autor vazio")
    if meta.get("allowRedistribution") is not False:
        problemas.append("redistribuição deveria ser 'Prohibited'")
    if meta.get("modification") != "allowModification":
        problemas.append(f"modificação é '{meta.get('modification')}', esperado 'allowModification' (Alterations allowed)")
    nomes = [m.get("name", "") for m in j.get("meshes", [])]
    if not any(n.startswith("Body") for n in nomes):
        problemas.append(f"não achei a malha do corpo (malhas: {nomes})")
    return problemas


def resumo(caminho: Path) -> str:
    j = ler_json_glb(caminho)
    meta = j["extensions"]["VRMC_vrm"]["meta"]
    malhas = [m.get("name", "") for m in j.get("meshes", [])]
    return (f"{caminho.name}: {caminho.stat().st_size / 1e6:.1f} MB, título '{meta.get('name')}', "
            f"{len(j.get('materials', []))} materiais, malhas {malhas}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    arq = Path(sys.argv[1])
    p = verificar(arq, sys.argv[2] if len(sys.argv) > 2 else None)
    if p:
        print("PROBLEMAS:\n- " + "\n- ".join(p))
        sys.exit(1)
    print("OK -", resumo(arq))
