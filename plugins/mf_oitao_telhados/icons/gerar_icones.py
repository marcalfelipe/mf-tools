"""Gera o ícone PNG (small=24x24, large=32x32) do comando "Oitão —
Calcular Altura" em core.rb (small_icon=/large_icon=).

Não faz parte da extensão em si (o SketchUp nunca executa isto) — é uma
ferramenta de desenvolvimento, no mesmo estilo de
../../mf_live_debug/icons/gerar_icones.py. Rode de novo se quiser ajustar
cores/formas:

    python gerar_icones.py

Desenha em resolução 4x maior e reduz no final (supersampling) para bordas
mais suaves nos tamanhos pequenos exigidos pela API.
"""

from PIL import Image, ImageDraw

ESCALA = 4
TAMANHOS = {"24": 24, "32": 32}

TELHA = (194, 65, 12, 255)   # telhado (terracota)
PAREDE = (255, 255, 255, 255)  # parede (branco)
CUMEEIRA = (124, 45, 18, 255)  # linha da cumeeira (terracota escuro)


def nova_tela(tamanho):
    grande = tamanho * ESCALA
    img = Image.new("RGBA", (grande, grande), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def salvar(img, tamanho, caminho):
    img = img.resize((tamanho, tamanho), Image.LANCZOS)
    img.save(caminho)


def desenhar_oitao(tamanho, caminho):
    img, d = nova_tela(tamanho)
    g = tamanho * ESCALA
    margem = g * 0.12

    # Parede (retângulo) na parte de baixo.
    parede_topo = g * 0.56
    d.rectangle([margem, parede_topo, g - margem, g - margem], fill=PAREDE, outline=CUMEEIRA,
                width=max(2, int(g * 0.045)))

    # Telhado (triângulo do oitão) por cima da parede.
    pico = (g / 2, margem * 0.7)
    esquerda = (margem * 0.6, parede_topo)
    direita = (g - margem * 0.6, parede_topo)
    d.polygon([pico, esquerda, direita], fill=TELHA)

    # Linha da cumeeira (altura), do pico até a base da parede — remete ao
    # cálculo de "altura do oitão" que o comando faz.
    d.line([pico, (g / 2, g - margem)], fill=CUMEEIRA, width=max(2, int(g * 0.045)))

    salvar(img, tamanho, caminho)


ICONES = {
    "oitao": desenhar_oitao,
}

if __name__ == "__main__":
    import os

    pasta = os.path.dirname(os.path.abspath(__file__))
    for nome, funcao in ICONES.items():
        for sufixo, tamanho in TAMANHOS.items():
            caminho = os.path.join(pasta, f"{nome}_{sufixo}.png")
            funcao(tamanho, caminho)
            print("gerado:", caminho)
