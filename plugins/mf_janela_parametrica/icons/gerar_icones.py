"""Gera os ícones PNG (24x24 e 32x32) do comando "Janela de Madeira" em
core.rb. Ferramenta de desenvolvimento (não faz parte da extensão), mesmo
estilo de ../../mf_atalho_esquadria/icons/gerar_icones.py:

    python gerar_icones.py

Desenho: caixaria de madeira com 4 folhas de veneziana (palhetas
horizontais). Supersampling 4x para bordas suaves.
"""

import os

from PIL import Image, ImageDraw

ESCALA = 4
CAIXARIA = (110, 68, 34, 255)
FOLHA = (176, 116, 58, 255)
PALHETA = (120, 76, 38, 255)


def desenhar_janela(tamanho, caminho):
    g = tamanho * ESCALA
    img = Image.new("RGBA", (g, g), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    margem = g * 0.08
    caixaria = max(2, int(g * 0.08))
    d.rectangle([margem, margem, g - margem, g - margem], fill=CAIXARIA)

    interno = margem + caixaria
    largura = (g - 2 * interno) / 4
    folga = max(1, int(g * 0.015))
    for i in range(4):
        x0 = interno + i * largura + folga
        x1 = interno + (i + 1) * largura - folga
        d.rectangle([x0, interno, x1, g - interno], fill=FOLHA)
        passo = (g - 2 * interno) / 7
        for k in range(1, 7):
            y = interno + k * passo
            d.line([x0 + folga * 2, y, x1 - folga * 2, y], fill=PALHETA, width=max(1, int(g * 0.025)))

    img.resize((tamanho, tamanho), Image.LANCZOS).save(caminho)


def desenhar_porta(tamanho, caminho):
    """Marco de madeira com folha almofadada (4 almofadas) e maçaneta."""
    g = tamanho * ESCALA
    img = Image.new("RGBA", (g, g), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    x0, x1 = g * 0.22, g * 0.78
    topo = g * 0.06
    marco = max(2, int(g * 0.07))
    d.rectangle([x0, topo, x1, g], fill=CAIXARIA)
    fx0, fx1, fy0 = x0 + marco, x1 - marco, topo + marco
    d.rectangle([fx0, fy0, fx1, g], fill=FOLHA)

    largura = fx1 - fx0
    altura = g - fy0
    borda = largura * 0.16
    meio = largura * 0.10
    aw = (largura - 2 * borda - meio) / 2
    for j, (a, b) in enumerate([(0.10, 0.42), (0.52, 0.90)]):
        for i in range(2):
            ax0 = fx0 + borda + i * (aw + meio)
            d.rectangle([ax0, fy0 + altura * a, ax0 + aw, fy0 + altura * b], outline=PALHETA, width=max(1, int(g * 0.025)))
    r = g * 0.035
    cx, cy = fx1 - largura * 0.12, fy0 + altura * 0.50
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(40, 36, 32, 255))

    img.resize((tamanho, tamanho), Image.LANCZOS).save(caminho)


def desenhar_esquadrias(tamanho, caminho):
    """Botão único "Esquadrias MF": janela (esquerda) + porta (direita)."""
    g = tamanho * ESCALA
    img = Image.new("RGBA", (g, g), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    vidro = (170, 205, 225, 255)
    m = max(2, int(g * 0.06))

    # Janela: caixa + 2 folhas de vidro, em cima à esquerda.
    jx0, jy0, jx1, jy1 = g * 0.04, g * 0.14, g * 0.54, g * 0.58
    d.rectangle([jx0, jy0, jx1, jy1], fill=CAIXARIA)
    meio = (jx0 + jx1) / 2
    d.rectangle([jx0 + m, jy0 + m, meio - m / 2, jy1 - m], fill=vidro)
    d.rectangle([meio + m / 2, jy0 + m, jx1 - m, jy1 - m], fill=vidro)

    # Porta: marco + folha com frisos e puxador, à direita.
    px0, py0, px1 = g * 0.60, g * 0.06, g * 0.96
    d.rectangle([px0, py0, px1, g], fill=CAIXARIA)
    d.rectangle([px0 + m, py0 + m, px1 - m, g], fill=FOLHA)
    for k in range(1, 6):
        y = py0 + m + k * (g - py0 - m) / 6
        d.line([px0 + m * 2, y, px1 - m * 2, y], fill=PALHETA, width=max(1, int(g * 0.02)))
    d.rectangle([px1 - m * 2.2, g * 0.35, px1 - m * 1.6, g * 0.70], fill=(200, 203, 206, 255))

    img.resize((tamanho, tamanho), Image.LANCZOS).save(caminho)


if __name__ == "__main__":
    pasta = os.path.dirname(os.path.abspath(__file__))
    for tamanho in (24, 32):
        desenhar_janela(tamanho, os.path.join(pasta, f"janela_madeira_{tamanho}.png"))
        desenhar_porta(tamanho, os.path.join(pasta, f"porta_madeira_{tamanho}.png"))
        desenhar_esquadrias(tamanho, os.path.join(pasta, f"esquadrias_{tamanho}.png"))
    print("ícones gerados em", pasta)
