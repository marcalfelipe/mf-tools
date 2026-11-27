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
        requadros = requadros_do_vao(face, n, p0)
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
        # Sem requadro ligado à face (ex.: face desenhada fora do grupo da
        # parede): mede a parede com raios logo ao lado do vão. A face
        # continua sendo o lado de fora; o raio diz para que lado fica a
        # parede e quanto ela tem.
        if detectada.nil? && (raio = espessura_por_raio(face, n))
          d, esp = raio
          n = d.reverse
          y = d
          x = y.cross(Z_AXIS).normalize
          xs = pontos.map { |p| (p - p0).dot(x) }
          detectada = esp
          a = -esp; b = 0.0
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

      ESPESSURA_MIN = 4.0  # cm — abaixo disso não é parede
      ESPESSURA_MAX = 80.0

      # Requadros: faces ligadas às arestas da face, perpendiculares a ela,
      # TODAS de um lado só do plano da face e com no máximo ESPESSURA_MAX.
      # Sem esse filtro, numa porta o piso (que encosta na aresta de baixo e
      # passa dos dois lados da face) virava "requadro" e a parede media o
      # piso inteiro (ex.: 807 cm). Fica o lado com mais requadros.
      def self.requadros_do_vao(face, n, p0)
        tol = 0.1.cm
        candidatos = face.edges.flat_map(&:faces).uniq.reject { |f| f == face || !f.normal.perpendicular?(n) }
        por_lado = Hash.new { |h, k| h[k] = [] }
        candidatos.each do |f|
          d = f.vertices.map { |v| (v.position - p0).dot(n) }
          lo, hi = d.minmax
          next if lo < -tol && hi > tol                       # atravessa a face: piso/parede, não requadro
          next if [hi - lo, 0].max > ESPESSURA_MAX.cm
          next if (hi - lo) < tol
          por_lado[hi > tol ? :frente : :tras] << f
        end
        por_lado.max_by { |_, fs| fs.size }&.last || []
      end

      # Mede a parede por raios (Model#raytest): para cada aresta do vão,
      # um ponto 3 cm fora dela, no plano da face; um raio começa 1 cm antes
      # do plano e atravessa a parede. Vale se o primeiro toque for no próprio
      # plano (a parede começa ali) e o segundo, a face do outro lado, estiver
      # entre 4 e 80 cm. Devolve [direção para dentro da parede, espessura em
      # polegadas] pela direção mais votada, ou nil.
      def self.espessura_por_raio(face, n)
        model = face.model
        # raytest trabalha no mundo; a face pode estar num grupo aberto.
        tr = model.active_entities == face.parent.entities ? model.edit_transform : Geom::Transformation.new
        inv = tr.inverse
        mundo = ->(p) { p.transform(tr) }
        local = ->(p) { p.transform(inv) }
        raytest = lambda do |ini, d|
          t = model.raytest([mundo.(ini), d.transform(tr)], true)
          t && [local.(t[0]), t[1]]
        end
        pontos = face.outer_loop.vertices.map(&:position)
        cx = pontos.sum(&:x) / pontos.size
        cy = pontos.sum(&:y) / pontos.size
        cz = pontos.sum(&:z) / pontos.size
        centro = Geom::Point3d.new(cx, cy, cz)
        escala = ->(v, k) { Geom::Vector3d.new(v.x * k, v.y * k, v.z * k) }
        votos = Hash.new { |h, k| h[k] = [] }
        face.outer_loop.edges.each do |ed|
          meio = Geom.linear_combination(0.5, ed.start.position, 0.5, ed.end.position)
          fora = centro.vector_to(meio)
          fora -= escala.(n, fora.dot(n))
          next if fora.length < 0.01

          p = meio.offset(fora, 3.cm)
          [n, n.reverse].each do |d|
            ini = p.offset(d.reverse, 1.cm)
            t1 = raytest.(ini, d)
            next unless t1 && ini.distance(t1[0]) < 1.5.cm

            t2 = raytest.(t1[0].offset(d, 0.05.cm), d)
            next unless t2

            esp = t1[0].distance(t2[0])
            votos[d == n ? :n : :contra] << esp if esp.between?(ESPESSURA_MIN.cm, ESPESSURA_MAX.cm)
          end
        end
        lado, medidas = votos.max_by { |_, v| v.size }
        return nil unless lado

        medidas.sort!
        [lado == :n ? n.clone : n.reverse, medidas[medidas.size / 2]]
      end
    end
  end
end
