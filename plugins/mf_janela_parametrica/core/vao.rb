# Vão pré-selecionado: o usuário desenha uma face fechando o vão da parede,
# seleciona e abre o diálogo (como no 1001bit Pro). Daqui sai a medida do
# vão e o sistema de eixos para encaixar a esquadria nele.
#
# - Largura × altura: extensão da face na horizontal (ao longo dela) e em Z.
# - Espessura da parede: faces vizinhas perpendiculares à face (os
#   requadros do vão), medidas ao longo da normal. Sem requadro, usa o valor
#   do formulário e supõe a face na face EXTERNA da parede.
# - Lado externo: SEMPRE o da face selecionada — a esquadria entra na
#   parede a partir dela (o lado da parede vem dos requadros).
#
# Coordenadas da esquadria (Formulas): X ao longo da largura, Y = −P na face
# externa e 0 na interna, Z para cima; origem no canto inferior esquerdo
# visto de fora.

module MF
  module JanelaParametrica
    module Vao
      TOLERANCIA_VERTICAL = 0.02

      # Lê a seleção. Devolve nil (nada selecionado de útil) ou um Hash com
      # :face, :largura, :altura, :profundidade (cm, nil se não detectada) e
      # :aviso; ou { erro: } se a seleção é uma face que não serve.
      def self.ler(selecao)
        faces = selecao.grep(Sketchup::Face)
        return nil unless selecao.length == 1 && faces.length == 1

        face = faces.first
        n = face.normal
        return { erro: 'Selecione uma face VERTICAL fechando o vão.' } if n.z.abs > TOLERANCIA_VERTICAL

        geo = geometria(face, nil)
        largura = geo[:largura].to_cm
        altura = geo[:altura].to_cm
        aviso = nil
        if (face.area - geo[:largura] * geo[:altura]).abs > 0.02 * geo[:largura] * geo[:altura]
          aviso = 'A face não é retangular — usei o retângulo que a envolve.'
        end
        {
          face: face, largura: largura.round(2), altura: altura.round(2),
          profundidade: geo[:profundidade_detectada]&.to_cm&.round(2), aviso: aviso
        }
      end

      # Eixos e medidas a partir da face. A face selecionada é SEMPRE o lado
      # de fora: a esquadria entra na parede a partir dela. O lado da parede
      # vem dos requadros (faces vizinhas perpendiculares): eles ficam atrás
      # da face. Sem requadro, vale a normal da face (aponta para fora).
      # profundidade_padrao (polegadas): usada se não houver requadro.
      def self.geometria(face, profundidade_padrao)
        n = face.normal
        pontos = face.outer_loop.vertices.map(&:position)
        p0 = pontos.first
        requadros = face.edges.flat_map(&:faces).uniq.reject { |f| f == face || !f.normal.perpendicular?(n) }
        dist = ->(normal) { requadros.flat_map { |f| f.vertices.map { |v| (v.position - p0).dot(normal) } } }
        bruto = dist.(n)
        # Parede do lado +n (requadros "na frente" da normal) → para fora é −n.
        n = n.reverse if !bruto.empty? && bruto.max > -bruto.min
        y = n.reverse                                            # Y local: para dentro
        x = y.cross(Z_AXIS).normalize                            # X × Y = Z (mão direita)
        xs = pontos.map { |p| (p - p0).dot(x) }
        zs = pontos.map(&:z)

        # Faixa ocupada pelos requadros ao longo de n (n = para fora).
        faixa = dist.(n).minmax
        detectada = nil
        if faixa.compact.length == 2
          a = [faixa[0], 0].min; b = [faixa[1], 0].max
          detectada = b - a if b - a > 0.4 # > 1 cm
        end
        if detectada
          externo = b; interno = a                               # ao longo de n (para fora)
        else
          prof = profundidade_padrao || 0
          externo = 0.0; interno = -prof                         # face = face externa
        end

        canto = Geom::Point3d.new(p0.x, p0.y, zs.min).offset(x, xs.min)
        origem = canto.offset(n, interno)                        # Y = 0 na face interna
        {
          largura: xs.max - xs.min, altura: zs.max - zs.min,
          profundidade_detectada: detectada, profundidade_usada: detectada || profundidade_padrao,
          transformacao: Geom::Transformation.axes(origem, x, y, Z_AXIS),
          externo_ao_longo_n: externo
        }
      end
    end
  end
end
