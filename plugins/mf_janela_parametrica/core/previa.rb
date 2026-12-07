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
      LAMINA = [103, 56, 23].freeze # cor média da lâmina sem tingir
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

      # `plano`/`meio`: a pantográfica reaproveita isto com o próprio plano e
      # desenha as folhas de vidro no lugar das de correr.
      def self.janela(params, plano: nil, meio: nil)
        plano ||= Formulas.resolver(**params)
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

        if meio
          meio.call(formas, madeira)
        else
          # Folhas de correr: a de dentro primeiro (de fora ela fica atrás).
          d = plano[:correr][:definicao]
          plano[:correr][:instancias].sort_by { |_, s| -s[:origem][1] }.each do |_, s|
            ox, _, oz = s[:origem]
            formas << forma('Folhas de correr', contorno(d[:vidro], ox, oz), VIDRO, 0.75, 'correr')
            d[:pecas].each_value { |c| formas << forma('Folhas de correr', contorno(c, ox, oz), madeira, 1.0, 'correr') }
          end
        end

        formas.concat(formas_persiana(plano[:persiana], madeira)) if plano[:persiana]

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
          ordem: ['Moldura', 'Guarnição', 'Caixa', meio ? 'Folhas de vidro' : 'Folhas de correr', 'Persiana', 'Venezianas'] }
      end

      # Pantográfica: o desenho da janela (caixa, guarnição, moldura,
      # venezianas) com as folhas de vidro em sanfona atrás das venezianas.
      def self.pantografica(params)
        plano = Pantografica::Formulas.resolver(**params)
        v = plano[:valores]
        ev = Pantografica::Formulas::C[:esp]
        wv = v[:vidro_largura]
        meio = lambda do |formas, madeira|
          spec = plano[:folha_vidro]
          plano[:vidros].each do |lado|
            parte = lado[:nome].include?('esquerdo') ? 'vidro_esquerdo' : 'vidro_direito'
            gira_ext = Verificacao.girar(lado[:externa][:eixo], lado[:externa][:angulo])
            gira_int_rel = Verificacao.girar(lado[:interna][:eixo], lado[:interna][:angulo])
            { lado[:externa] => gira_ext, lado[:interna] => ->(q) { gira_ext.(gira_int_rel.(q)) } }.each do |f, gira|
              ox, oy, oz = f[:origem]
              silhueta = lambda do |pts|
                projetados = pts.flat_map { |x, z| [0.0, ev].map { |y| [gira.([x + ox, oy + y])[0], z + oz] } }
                envoltoria_convexa(projetados).map { |x, z| [x.round(3), z.round(3)] }
              end
              spec[:vidros].each_value { |c| formas << forma('Folhas de vidro', silhueta.(retangulo(c[:x], c[:z])), VIDRO, 0.75, parte) }
              spec[:pecas].each_value { |c| formas << forma('Folhas de vidro', silhueta.(retangulo(c[:x], c[:z])), madeira, 1.0, parte) }
            end
          end
        end
        janela(params, plano: plano, meio: meio).merge(produto: 'pantografica')
      end

      # Janela de banheiro (maxim-ar): o desenho da janela com a folha de
      # vidro no lugar das de correr; aberta, a silhueta de frente encolhe
      # na altura (a parte de baixo vem para fora).
      def self.banheiro(params)
        plano = Banheiro::Formulas.resolver(**params)
        f = plano[:folha]
        vidro_rgb = plano[:valores][:vidro] == 1 ? [214, 224, 226] : VIDRO
        meio = lambda do |formas, madeira|
          silhueta = lambda do |c|
            cantos = c[:x].product(c[:y], c[:z]).map { |p| Banheiro::Formulas.transformar(f, p) }
            envoltoria_convexa(cantos.map { |x, _, z| [x, z] }).map { |x, z| [x.round(3), z.round(3)] }
          end
          formas << forma('Folha', silhueta.(f[:definicao][:vidro]), vidro_rgb, 0.8, 'folha')
          f[:definicao][:pecas].each_value { |c| formas << forma('Folha', silhueta.(c), madeira, 1.0, 'folha') }
        end
        dados = janela(params, plano: plano, meio: meio)
        dados.merge(produto: 'banheiro', ordem: %w[Moldura Guarnição Caixa Folha])
      end

      # Retângulo de frente (x × z) de qualquer peça: caixa ou prisma em YZ.
      def self.frente(c, dx = 0.0, dz = 0.0)
        zs = c[:tipo] == :prisma_yz ? c[:pontos].map(&:last).minmax : c[:z]
        retangulo([c[:x][0] + dx, c[:x][1] + dx], [zs[0] + dz, zs[1] + dz])
      end

      # Cor de cada papel nas esquadrias de alumínio.
      def self.cor_aluminio(papel, cor)
        case papel
        when :vidro then [VIDRO, 0.6]
        when :ferragem then [[140, 140, 148], 1.0]
        when :escova then [[45, 45, 48], 1.0]
        when :pedra then [[126, 124, 120], 1.0]
        else [cor, 1.0]
        end
      end

      # Persiana vista de fora: guias e caixa por cima de tudo; lâminas um
      # pouco mais escuras (cada uma separada da vizinha pelo contorno).
      def self.formas_persiana(pecas, cor)
        formas = []
        ordem = pecas.sort_by { |n, _| n.start_with?('Caixa') ? 2 : n.start_with?('Guia') ? 1 : 0 }
        ordem.each do |nome, (c, papel)|
          next if papel == :fita # por dentro, não aparece de fora

          rgb = nome.start_with?('Lâmina') ? escurecer(cor, 0.9) : cor
          formas << forma('Persiana', frente(c), rgb, 1.0, 'persiana')
        end
        formas
      end

      # Janela de alumínio, vista de fora: arremate (por dentro, em volta),
      # marco, folhas (a de dentro primeiro), persiana e peitoril na frente.
      def self.janela_aluminio(params)
        plano = JanelaAluminio::Formulas.resolver(**params)
        v = plano[:valores]
        cor = JanelaAluminio::Formulas::CORES[v[:cor]][2]
        formas = []
        persiana = {}
        frente_ = []
        plano[:fixas].each do |nome, (c, papel)|
          if nome.start_with?('Arremate') then formas << forma('Arremate', frente(c), cor)
          elsif nome.start_with?('Marco') then frente_ << forma('Marco', frente(c), cor)
          elsif nome.start_with?('Peitoril') then nil
          else persiana[nome] = [c, papel]
          end
        end
        formas.concat(frente_)
        plano[:folhas].sort_by { |f| -f[:origem][1] }.each do |f|
          ox, _, oz = f[:origem]
          f[:pecas].each_value do |c, papel|
            rgb, op = cor_aluminio(papel, cor)
            formas << forma('Folhas', frente(c, ox, oz), rgb, op, 'folha')
          end
        end
        formas.concat(formas_persiana(persiana, cor))
        if (pe = plano[:fixas]['Peitoril'])
          formas << forma('Peitoril', frente(pe[0]), cor_aluminio(:pedra, cor)[0], 1.0, 'peitoril')
        end
        { produto: 'janela_aluminio', formas: formas, largura: v[:largura], altura: v[:altura],
          ordem: %w[Arremate Marco Folhas Persiana Peitoril] }
      end

      # Alumínio (2 a 8 folhas), vista de fora: de dentro para fora (a fixa atrás,
      # a móvel da ponta na frente), persiana por cima.
      def self.aluminio3(params)
        plano = Aluminio3::Formulas.resolver(**params)
        v = plano[:valores]
        cor = Aluminio3::Formulas::CORES[v[:cor]][2]
        formas = []
        plano[:marco].each_value { |c| formas << forma('Marco', contorno(c), cor) }
        plano[:folhas].each do |f|
          ox, _, oz = f[:origem]
          parte = f[:tipo] == :fixa ? 'fixa' : 'movel'
          cat = f[:tipo] == :fixa ? 'Vidro fixo' : 'Vidros móveis'
          f[:pecas].each_value do |c, papel|
            rgb, op = cor_aluminio(papel, cor)
            formas << forma(cat, frente(c, ox, oz), rgb, op, parte)
          end
        end
        formas.concat(formas_persiana(plano[:persiana], cor))
        { produto: 'aluminio3', formas: formas, largura: v[:largura], altura: v[:altura],
          ordem: ['Marco', 'Vidro fixo', 'Vidros móveis', 'Persiana'] }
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

      # Portinhola (veneziana de alumínio): vista de fora, tudo fechado.
      def self.portinhola(params)
        plano = Portinhola::Formulas.resolver(**params)
        v = plano[:valores]
        aluminio = Portinhola::Formulas::CORES[v[:cor]][2]
        ferragem = Portinhola::Formulas::FERRAGEM[1]
        formas = []
        plano[:pecas].each do |nome, c, papel|
          ret =
            case c[:tipo]
            when :prisma_yz then retangulo(c[:x], c[:pontos].map(&:last).minmax)
            when :cilindro then retangulo([c[:centro][0] - c[:raio], c[:centro][0] + c[:raio]], c[:z])
            else retangulo(c[:x], c[:z])
            end
          cat = papel == :ferragem ? 'Ferragem' : nome.split.first
          cat = 'Folha' if %w[Quadro Palheta].include?(cat)
          cor = papel == :ferragem ? ferragem : (nome.start_with?('Palheta') ? escurecer(aluminio, 0.9) : aluminio)
          formas << forma(cat, ret, cor, 1.0, papel == :ferragem ? 'ferragem' : 'fundo')
        end
        { produto: 'portinhola', formas: formas, largura: v[:osso_largura], altura: v[:osso_altura],
          ordem: %w[Marco Folha Ferragem] }
      end
    end
  end
end
