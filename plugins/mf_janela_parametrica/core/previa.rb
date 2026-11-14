# Prévia 2D (vista de fora, tudo fechado) para o diálogo "Esquadrias MF".
# Não desenha nada no SketchUp: transforma o MESMO plano que gera o 3D
# (Formulas / Porta::Formulas) em polígonos no plano X × Z, cada um com
# categoria e cor. O diálogo desenha em SVG — montada (tudo sobreposto) ou
# desmontada (uma categoria ao lado da outra).

module MF
  module JanelaParametrica
    module Previa
      BRANCO = [243, 242, 238].freeze
      VIDRO = [190, 220, 228].freeze
      METAL = [58, 52, 46].freeze
      INOX = [192, 195, 198].freeze
      LAMINA = [150, 105, 70].freeze
      PRETO = [34, 34, 36].freeze

      # Modelos de janela (o diálogo escolhe um; vira venezianas + folhas).
      MODELOS_JANELA = {
        1 => ['Veneziana + correr (2 folhas)', { venezianas: 1, folhas_correr: 2 }],
        2 => ['Veneziana + correr (4 folhas)', { venezianas: 1, folhas_correr: 4 }],
        3 => ['Correr (2 folhas)', { venezianas: 0, folhas_correr: 2 }],
        4 => ['Correr (4 folhas)', { venezianas: 0, folhas_correr: 4 }]
      }.freeze

      def self.cor_acabamento(tom)
        _, rgb = Formulas::TONS_MADEIRA.fetch(tom.to_i) { Formulas::TONS_MADEIRA[1] }
        rgb || LAMINA
      end

      def self.escurecer(rgb, f = 0.78)
        rgb.map { |c| (c * f).round }
      end

      # Envoltória convexa 2D (cadeia monótona de Andrew), sentido anti-horário.
      def self.envoltoria_convexa(pontos)
        pts = pontos.uniq.sort
        return pts if pts.size < 3

        cruz = ->(o, a, b) { (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]) }
        inferior = []
        pts.each { |p| inferior.pop while inferior.size >= 2 && cruz.(inferior[-2], inferior[-1], p) <= 0; inferior << p }
        superior = []
        pts.reverse_each { |p| superior.pop while superior.size >= 2 && cruz.(superior[-2], superior[-1], p) <= 0; superior << p }
        inferior[0...-1] + superior[0...-1]
      end

      def self.retangulo(x, z)
        [[x[0], z[0]], [x[1], z[0]], [x[1], z[1]], [x[0], z[1]]]
      end

      # Contorno de uma peça do plano na vista frontal, deslocado (dx, dz).
      def self.contorno(c, dx = 0.0, dz = 0.0)
        pts =
          case c[:tipo]
          when :prisma_xz then c[:pontos]
          when :prisma_yz then retangulo(c[:x], c[:pontos].map(&:last).minmax)
          when :cilindro then retangulo([c[:centro][0] - c[:raio], c[:centro][0] + c[:raio]], c[:z])
          else retangulo(c[:x], c[:z])
          end
        pts.map { |x, z| [(x + dx).round(3), (z + dz).round(3)] }
      end

      # parte: o que um clique nessa forma muda no diálogo ('folha' → modelo,
      # 'puxador' → tipo, 'moldura' → acabamento, 'pingadeira' → sim/não).
      def self.forma(cat, pts, cor, opacidade = 1.0, parte = nil)
        { cat: cat, pts: pts, cor: cor, op: opacidade, parte: parte }
      end

      def self.janela(params)
        plano = Formulas.resolver(**params)
        v = plano[:valores]
        madeira = cor_acabamento(v[:madeira])
        formas = []

        cor_moldura = v[:moldura] == 2 ? madeira : BRANCO
        (plano[:molduras] || {}).each_value { |c| formas << forma('Moldura', contorno(c), cor_moldura, 1.0, 'moldura') }
        (plano[:guarnicoes] || {}).each { |n, c| formas << forma('Guarnição', contorno(c), madeira) if n.include?('externa') }
        plano[:caixaria].each do |n, c|
          preto = c[:material] == :preto
          formas << forma('Caixa', contorno(c), preto ? PRETO : madeira, 1.0, n.start_with?('Peitoril caimento') ? 'pingadeira' : nil)
        end
        plano[:trilhos].each_value { |c| formas << forma('Caixa', contorno(c), escurecer(madeira)) }

        # Folhas de correr: a de dentro primeiro (de fora ela fica atrás).
        d = plano[:correr][:definicao]
        plano[:correr][:instancias].sort_by { |_, s| -s[:origem][1] }.each do |_, s|
          ox, _, oz = s[:origem]
          formas << forma('Folhas de correr', contorno(d[:vidro], ox, oz), VIDRO, 0.75, 'correr')
          d[:pecas].each_value { |c| formas << forma('Folhas de correr', contorno(c, ox, oz), madeira, 1.0, 'correr') }
        end

        if (venez = plano[:venezianas])
          folha = venez[:folha]
          pal = folha[:palheta]
          rad = pal[:ang] * Math::PI / 180
          alt = pal[:larg] * Math.sin(rad) + pal[:esp] * Math.cos(rad)
          ev = v[:esp_venez]
          # Abertura de verdade, na mesma vista frontal do SketchUp: a folha
          # externa gira no eixo da caixaria e a interna no eixo do meio (que
          # anda junto). Cada peça vira o contorno (envoltória convexa) das
          # suas duas faces giradas — a silhueta que se vê de frente.
          folhas = []
          venez[:lados].each do |lado|
            parte = lado[:nome].include?('esquerda') ? 'veneziana_esquerda' : 'veneziana_direita'
            gira_ext = Verificacao.girar(lado[:externa][:eixo], lado[:externa][:angulo])
            gira_int_rel = Verificacao.girar(lado[:interna][:eixo], lado[:interna][:angulo])
            { lado[:externa] => gira_ext, lado[:interna] => ->(q) { gira_ext.(gira_int_rel.(q)) } }.each do |f, gira|
              ox, oy, = f[:origem]
              profundidade = gira.([ox + v[:venez_largura] / 2, oy + ev / 2])[1]
              folhas << [f, gira, parte, profundidade]
            end
          end
          # A de trás primeiro: quem está mais para fora (y menor) cobre.
          folhas.sort_by { |_, _, _, prof| -prof }.each do |f, gira, parte, _|
            ox, oy, oz = f[:origem]
            silhueta = lambda do |pts, y0, y1|
              projetados = pts.flat_map { |x, z| [y0, y1].map { |y| [gira.([x + ox, oy + y])[0], z + oz] } }
              envoltoria_convexa(projetados).map { |x, z| [x.round(3), z.round(3)] }
            end
            folha[:pecas].each_value do |c|
              pts = c[:tipo] == :prisma_xz ? c[:pontos] : retangulo(c[:x], c[:z])
              formas << forma('Venezianas', silhueta.(pts, 0.0, ev), madeira, 1.0, parte)
            end
            folha[:palhetas].each do |x0, _, zc|
              ret = retangulo([x0, x0 + pal[:comp]], [zc - alt / 2, zc + alt / 2])
              formas << forma('Venezianas', silhueta.(ret, 0.0, ev), escurecer(madeira, 0.86), 1.0, parte)
            end
          end
        end
        { produto: 'janela', formas: formas, largura: v[:largura], altura: v[:altura],
          ordem: ['Moldura', 'Guarnição', 'Caixa', 'Folhas de correr', 'Venezianas'] }
      end

      def self.porta(params)
        plano = Porta::Formulas.resolver(**params)
        v = plano[:valores]
        madeira = cor_acabamento(v[:madeira])
        formas = []

        # Vista do lado da moldura (o oposto ao que a porta abre).
        lado_moldura = v[:sentido] == 1 ? 'extern' : 'intern'
        cor_moldura = v[:moldura] == 2 ? madeira : BRANCO
        (plano[:molduras] || {}).each_value { |c| formas << forma('Moldura', contorno(c), cor_moldura, 1.0, 'moldura') }
        (plano[:guarnicoes] || {}).each { |n, c| formas << forma('Guarnição', contorno(c), madeira) if n.include?(lado_moldura) }
        plano[:marco].each_value { |c| formas << forma('Marco', contorno(c), madeira) }

        f = plano[:folha]
        ox, _, oz = f[:origem]
        f[:definicao][:pecas].each_value { |c| formas << forma('Folha', contorno(c, ox, oz), madeira, 1.0, 'folha') }
        f[:definicao][:vidros].each_value { |c| formas << forma('Folha', contorno(c, ox, oz), VIDRO, 0.75, 'folha') }
        f[:ferragens].each do |n, c|
          next unless n.include?(lado_moldura)

          formas << forma('Folha', contorno(c), c[:material] == :inox ? INOX : METAL, 1.0, 'puxador')
        end
        { produto: 'porta', formas: formas, largura: v[:largura], altura: v[:altura],
          ordem: ['Moldura', 'Guarnição', 'Marco', 'Folha'] }
      end
    end
  end
end
