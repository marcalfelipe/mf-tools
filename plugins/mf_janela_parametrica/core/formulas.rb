# Sistema paramétrico da janela de madeira (caixaria + 2 folhas de correr +
# venezianas opcionais em sanfona), pensado em 2D na vista frontal (X
# largura, Z altura, origem no canto inferior esquerdo) e depois em
# profundidade (Y: −P = face externa, 0 = face interna). Tudo em cm.
# Nenhuma chamada a Sketchup::* aqui — só matemática, resolvida pelo Dentaku.
#
# Proporções calibradas medindo a referência esquadria_madeira01.skp
# (150×120×17): caixaria 3 (aqui fixa em 2,5), folha de correr com moldura 5 e 2 de espessura em
# dois trilhos, venezianas de 2,5 de espessura recuadas 4,75 da face externa,
# moldura 5, travessa intermediária. As palhetas da referência (2,7 × 0,4 a
# ~51°, passo ~3,2) deixavam frestas; aqui são 3,3 × 0,45 a 58°, passo ~2,8,
# sobrepostas como nas fotos de janelas reais.
#
# Por que o sistema fecha:
# - vão: e + Li + e = L, e + Hi + e = H;
# - venezianas: 4·wv + 5·folga = Li (cada lado = metade do vão);
# - painéis: (n+1)·moldura + n·hp = hv; palhetas: np·passo = hp exatamente;
# - folhas de correr: 2·ws − sobreposição = Li (sobreposição = 1 moldura).

module MF
  module JanelaParametrica
    module Formulas
      PADRAO = {
        largura: 150.0, altura: 120.0, profundidade: 17.0,
        venezianas: 1, madeira: 1, abertura_esquerda: 0.0, abertura_direita: 0.0, abertura_correr: 0.0,
        folhas_correr: 2,
        # Guarnição: sempre existe (mesma madeira/tom, veio pelo lado maior);
        # só a largura é parâmetro (≥ 5, padrão 7).
        guarnicao_larg: 7.0,
        # Pingadeira: peitoril de caimento preto saindo 3 cm da face (1 = sim).
        pingadeira: 1,
        # Moldura externa (só na face de fora, onde abrem as venezianas),
        # encostada por fora da guarnição: 1 = branca, 2 = madeira, 0 = não.
        moldura: 1, moldura_larg: 7.0,
        # Porta-balcão (1): a mesma janela indo até o piso — sem peitoril de
        # caimento nem pingadeira (embaixo só a soleira lisa) e guarnição /
        # moldura descendo retas até o chão, como na porta.
        balcao: 0,
        # Guilhotina (2): folha de cima fixa, a de baixo sobe (só janela).
        modelo: 1,
        # Persiana integrada (só com acabamento de alumínio, na de correr):
        # caixa do rolo dentro da caixaria, guias no lugar das venezianas.
        persiana: 0, abertura_persiana: 50.0
      }.freeze

      FOLHAS_CORRER = [2, 8].freeze # mínimo / máximo de folhas de correr

      # Medidas padrão da porta-balcão (o resto é o padrão da janela).
      PADRAO_BALCAO = { largura: 150.0, altura: 215.0, balcao: 1 }.freeze

      ACABAMENTOS_MOLDURA = { 1 => 'Branca', 2 => 'Madeira', 0 => 'Não' }.freeze

      # Tons de madeira (painel "Madeira"): nome e cor de tingimento da
      # lâmina; nil = lâmina sem tingir. O veio é sempre o da textura base.
      # Acabamentos (painel "Acabamento"). Madeiras: nome e cor de tingimento
      # da lâmina (nil = lâmina sem tingir; o veio é sempre o da textura
      # base). :solido = cor lisa, sem veio (alumínio pintado).
      TONS_MADEIRA = {
        1 => ['Teca', [156, 104, 64]],
        2 => ['Madeira clara (Freijó)', [214, 168, 112]],
        3 => ['Madeira escura (Imbuia)', [95, 58, 36]],
        4 => ['Lâmina natural', nil],
        5 => ['Alumínio branco', [236, 237, 235], :solido],
        # Textura própria (texturas/<arquivo>, lado em cm); rgb = cor média.
        6 => ['Madeira marrom', [145, 122, 102], ['madeira_marrom.jpg', 30.0]],
        7 => ['Alumínio preto', [38, 38, 42], :solido]
      }.freeze

      # Opções oferecidas nas listas: alumínio pintado (:solido) saiu — janela
      # de alumínio é o produto próprio (com/sem persiana, sem veneziana). O
      # tom 5 continua em TONS_MADEIRA para as esquadrias já desenhadas com ele.
      TONS_LISTA = TONS_MADEIRA.reject { |_, (_, _, tipo)| tipo == :solido }.freeze

      INTEIRAS = %i[venezianas madeira folhas_correr moldura pingadeira balcao modelo persiana].freeze

      # Acabamento de alumínio (cor lisa): não leva veneziana; pode ter persiana.
      def self.aluminio?(tom)
        TONS_MADEIRA.fetch(tom.to_i, [])[2] == :solido
      end

      CONSTANTES = {
        folga: 0.5, folga_inf_venez: 0.5, folga_sup_venez: 0.5,
        # Espessura da caixaria: fixa (não é parâmetro do painel/encaixe).
        caixaria: 2.5,
        # Recuos compactados (veneziana 3,5 da face externa, correr 1,0 da
        # interna) para caber em parede de 15: mínimo com venezianas = 14,5.
        recuo_venez: 3.5, esp_venez: 2.5, moldura_venez: 5.0,
        # Palhetas sobrepostas (altura projetada > passo), como nas fotos: de
        # frente não se vê através; a ventilação passa pela folga perpendicular.
        painel_alvo: 56.0, passo_alvo: 2.8,
        palheta_larg: 3.3, palheta_esp: 0.45, palheta_ang: 58.0, palheta_vao_min: 0.5,
        palheta_sobrep_min: 0.15, palheta_sobrep_max: 0.6, palheta_encaixe: 0.4,
        pingadeira_recuo: 1.0, pingadeira_larg: 0.5, pingadeira_alt: 0.4, nariz_chanfro: 0.3,
        esp_correr: 2.0, moldura_correr: 5.0, recuo_interno: 1.0, entre_trilhos: 1.0,
        folga_inf_correr: 0.5, esp_vidro: 0.5, trilho: 1.0, trilho_alt: 0.7,
        dob_altura: 7.0, dob_raio: 0.5, dob_chapa: 2.5, dob_esp: 0.2, dob_margem: 12.0,
        palheta_chanfro: 0.12, baguete: 0.8, concha_larg: 2.0, concha_alt: 12.0, concha_esp: 0.1,
        puxador_larg: 1.4, puxador_alt: 8.0, puxador_prof: 2.2, batente_larg: 1.2, batente_prof: 0.85, batente_folga: 0.15,
        folga_encontro: 0.2, guarnicao: 1, guarnicao_esp: 2.0, guarnicao_min: 5.0, guarnicao_max: 30.0,
        pingadeira_proj: 3.0,
        moldura_esp: 2.0, moldura_min: 3.0, moldura_max: 30.0,
        pi: Math::PI
      }.freeze

      SISTEMA = {
        vao_largura: 'largura - 2 * caixaria',
        vao_altura: 'altura - 2 * caixaria',

        venez_largura: '(vao_largura - 4 * folga - folga_central) / 4',
        venez_altura: 'vao_altura - folga_inf_venez - folga_sup_venez',
        venez_z0: 'caixaria + folga_inf_venez',
        venez_y0: 'recuo_venez - profundidade',
        venez_y1: 'venez_y0 + esp_venez',
        n_paineis: 'MAX(1, ROUND(venez_altura / painel_alvo))',
        painel_altura: '(venez_altura - (n_paineis + 1) * moldura_venez) / n_paineis',
        # Arredonda pra cima: passo ≤ alvo, então a sobreposição nunca diminui.
        n_palhetas: 'MAX(1, ROUNDUP(painel_altura / passo_alvo, 0))',
        passo: 'painel_altura / n_palhetas',
        # As pontas entram `palheta_encaixe` em cada montante (encaixe real).
        palheta_comp: 'venez_largura - 2 * moldura_venez + 2 * palheta_encaixe',
        palheta_rad: 'palheta_ang * pi / 180',
        palheta_prof: 'palheta_larg * COS(palheta_rad) + palheta_esp * SIN(palheta_rad)',
        palheta_alt: 'palheta_larg * SIN(palheta_rad) + palheta_esp * COS(palheta_rad)',
        n_dobradicas: 'IF(venez_altura > 150, 3, 2)',
        ang_esquerda: 'abertura_esquerda / 100 * 90',
        ang_direita: 'abertura_direita / 100 * 90',

        # 2 folhas: 2·w − moldura = vão (uma sobreposição).
        # 4 folhas: as das pontas no trilho externo (fixas), as centrais no
        # interno, encontrando-se no meio com `folga_encontro`:
        # 4·w − 2·moldura + folga_encontro = vão.
        correr_largura: 'IF(folhas_correr = 4, (vao_largura + 2 * moldura_correr - folga_encontro) / 4, (vao_largura + moldura_correr) / 2)',
        correr_altura: 'vao_altura - folga_inf_correr',
        correr_z0: 'caixaria + folga_inf_correr',
        correr_int_y1: '0 - recuo_interno',
        correr_int_y0: 'correr_int_y1 - esp_correr',
        correr_ext_y1: 'correr_int_y0 - entre_trilhos',
        correr_ext_y0: 'correr_ext_y1 - esp_correr',
        # Curso de cada folha móvel: até ficar sobre a vizinha (w − moldura).
        correr_desloc: 'abertura_correr / 100 * (correr_largura - moldura_correr)'
      }.freeze

      # Fórmulas que dependem de um índice (folha i, travessa/painel j,
      # palheta k, dobradiça m) — avaliadas uma vez por índice.
      INDEXADAS = {
        venez_x0: 'caixaria + folga + i * (venez_largura + folga) + IF(i >= 2, folga_central - folga, 0)',
        travessa_z0: 'j * (moldura_venez + painel_altura)',
        painel_z0: 'moldura_venez + j * (moldura_venez + painel_altura)',
        palheta_zc: 'painel_z0 + (k + 0.5) * passo',
        dobradica_zc: 'dob_margem + dob_altura / 2 + m * (venez_altura - 2 * dob_margem - dob_altura) / (n_dobradicas - 1)'
      }.freeze

      INTEIROS = %i[n_paineis n_palhetas n_dobradicas].freeze

      def self.resolver(**entrada)
        params = normalizar(entrada)
        # Cache de AST compartilhado (Hash comum): as fórmulas são sempre os
        # mesmos textos, então cada uma é interpretada uma vez só por sessão.
        @cache_ast ||= {}
        calc = Dentaku::Calculator.new(cache_ast: true, cache_dependency_order: true, ast_cache: @cache_ast)
        base = CONSTANTES.merge(params.transform_values(&:to_f))
        # A folga central depende da largura da folha (sobrecurso), que por
        # sua vez depende da folga central — itera até o resíduo da equação
        # folga_central = folga + 2·sobrecurso(wv) ficar abaixo da tolerância,
        # sempre resolvendo o sistema com a folga central final.
        folga_central = base[:folga]
        resolver_com = lambda do |fc|
          calc.store(base.merge(folga_central: fc))
          calc.solve!(SISTEMA).transform_values(&:to_f)
        end
        valores = resolver_com.(folga_central)
        if params[:venezianas] == 1
          convergiu = false
          10.times do
            break unless valores[:venez_largura] > 0

            nova = base[:folga] + 2 * sobrecurso(valores[:venez_largura], base[:esp_venez], base[:dob_raio], base[:folga])
            residuo = (nova - folga_central).abs
            folga_central = nova
            valores = resolver_com.(folga_central)
            (convergiu = true; break) if residuo < 1e-6
          end
          raise ArgumentError, 'Não foi possível calcular a folga central das venezianas (sem convergência).' unless convergiu || valores[:venez_largura] <= 0
        end
        INTEIROS.each { |k| valores[k] = valores[k].round }
        v = base.merge(folga_central: folga_central).merge(valores)
        # Os inteiros voltam a ser inteiros (a base do Dentaku é toda em float).
        %i[venezianas madeira folhas_correr modelo persiana].each { |k| v[k] = params[k] }
        ajustar_correr!(v)
        validar(v)
        { valores: v, **montar(calc, v) }
      end

      # Parâmetros de entrada completos e saneados (nil → padrão, números
      # finitos, venezianas 0/1). É isso que deve ser gravado na janela.
      def self.normalizar(entrada)
        params = PADRAO.merge(entrada.slice(*PADRAO.keys)) { |_, padrao, novo| novo.nil? ? padrao : novo }
        params.to_h do |k, valor|
          numero = Float(valor.to_s.tr(',', '.'), exception: false)
          raise ArgumentError, "Valor inválido para #{k}: #{valor.inspect}." unless numero&.finite?

          case k
          when :venezianas then [k, numero.round == 1 ? 1 : 0]
          when :folhas_correr then [k, numero.round.clamp(*FOLHAS_CORRER)]
          when :pingadeira, :balcao, :persiana then [k, numero.round.zero? ? 0 : 1]
          when :modelo then [k, numero.round == 2 ? 2 : 1]
          when :moldura then [k, ACABAMENTOS_MOLDURA.key?(numero.round) ? numero.round : PADRAO[:moldura]]
          when :madeira then [k, TONS_MADEIRA.key?(numero.round) ? numero.round : PADRAO[:madeira]]
          else [k, numero]
          end
        end.then { |p| regras(p) }
      end

      # Combinações que não existem: alumínio não leva veneziana; madeira não
      # leva persiana; guilhotina = 2 folhas, sem persiana; porta-balcão não
      # é guilhotina.
      def self.regras(p)
        p[:modelo] = 1 if p[:balcao] == 1
        p[:venezianas] = 0 if aluminio?(p[:madeira])
        p[:persiana] = 0 unless aluminio?(p[:madeira])
        if p[:modelo] == 2
          p[:folhas_correr] = 2
          p[:persiana] = 0
        end
        p
      end

      # Folhas de correr: número ímpar (e 2) = uma pilha (a fixa no trilho de
      # dentro, as móveis correndo por cima dela); par a partir de 4 = duas
      # pilhas espelhadas (fixas nas pontas, no trilho de fora; as do meio
      # abrem para os lados). Um trilho por folha da pilha.
      def self.arranjo_correr(n)
        n = n.to_i
        pilhas = n.even? && n >= 4 ? 2 : 1
        { pilhas: pilhas, por_pilha: n / pilhas, trilhos: n / pilhas }
      end

      # Recalcula as folhas de correr para N folhas, guilhotina e persiana
      # (com 2 ou 4 folhas de correr e sem persiana, dá exatamente o que o
      # sistema do Dentaku já dava).
      def self.ajustar_correr!(v)
        mc = v[:moldura_correr]
        caixa = v[:persiana] == 1 ? PersianaIntegrada::CAIXA_ALT : 0.0
        util = v[:vao_altura] - v[:folga_inf_correr] - caixa
        v[:caixa_persiana] = caixa
        if v[:modelo] == 2
          v[:trilhos_correr] = 2
          v[:correr_largura] = v[:vao_largura]
          v[:correr_altura] = (util + mc) / 2
          v[:correr_desloc] = v[:abertura_correr] / 100.0 * (util - v[:correr_altura])
        else
          arr = arranjo_correr(v[:folhas_correr])
          k = arr[:por_pilha]
          v[:trilhos_correr] = arr[:trilhos]
          v[:correr_largura] =
            if arr[:pilhas] == 1
              (v[:vao_largura] + (k - 1) * mc) / k
            else
              (v[:vao_largura] - v[:folga_encontro] + 2 * (k - 1) * mc) / (2 * k)
            end
          v[:correr_altura] = util
          v[:correr_desloc] = v[:abertura_correr] / 100.0 * (v[:correr_largura] - mc)
        end
        # Trilhos: o 0 é o de dentro; o último, o de fora.
        t = v[:trilhos_correr]
        y1 = ->(i) { -v[:recuo_interno] - i * (v[:esp_correr] + v[:entre_trilhos]) }
        v[:correr_int_y1] = y1.(0)
        v[:correr_int_y0] = y1.(0) - v[:esp_correr]
        v[:correr_ext_y1] = y1.(t - 1)
        v[:correr_ext_y0] = y1.(t - 1) - v[:esp_correr]
        v
      end

      # Face externa do que fica por fora das folhas de correr (trilho de fora).
      def self.frente_trilho(v)
        v[:correr_ext_y0] - v[:trilho]
      end

      # Persiana: faixa das guias logo à frente do trilho de fora.
      def self.y_persiana(v)
        frente_trilho(v) - v[:folga]
      end

      # Quanto a ponta livre da folha interna avança em direção ao centro
      # antes de recuar, na sanfona (cm). Acontece porque os eixos das
      # dobradiças ficam fora das faces da folha (o da caixaria na frente,
      # o do meio atrás): cresce com (espessura + 2·raio)² e cai com a
      # largura da folha. Simulado no lado esquerdo — o direito é espelho.
      # Sanfona simétrica: a folha interna gira −2θ em relação à externa, então
      # as duas ficam sempre com o mesmo ângulo θ com a fachada (uma espelha a
      # outra) e a ponta livre corre rente à fachada.
      def self.sobrecurso(wv, esp, raio, folga)
        @sobrecurso_cache ||= {}
        chave = [:v3, *[wv, esp, raio, folga].map { |x| x.round(6) }]
        @sobrecurso_cache.shift if @sobrecurso_cache.size > 500
        @sobrecurso_cache[chave] ||= calcular_sobrecurso(wv, esp, raio, folga)
      end

      def self.calcular_sobrecurso(wv, esp, raio, folga)
        eixo_caixaria = [0.0, -raio]
        eixo_meio = [wv + folga / 2, esp + raio]
        cantos = [[wv + folga, 0.0], [wv + folga, esp], [2 * wv + folga, 0.0], [2 * wv + folga, esp]]
        x_fechado = cantos.map(&:first).max
        girar = lambda do |centro, p, graus|
          a = graus * Math::PI / 180
          dx = p[0] - centro[0]; dy = p[1] - centro[1]
          [centro[0] + dx * Math.cos(a) - dy * Math.sin(a), centro[1] + dx * Math.sin(a) + dy * Math.cos(a)]
        end
        avanco = lambda do |th|
          cantos.map { |c| girar.(eixo_caixaria, girar.(eixo_meio, c, 2 * th), -th)[0] }.max - x_fechado
        end
        # Curva suave com um único pico (nos primeiros graus): varredura
        # grossa de 0,25° e refinamento de 0,0005° em volta do pico.
        melhor = (0..360).map { |k| k * 0.25 }.max_by { |th| avanco.(th) }
        fino = ([melhor - 0.25, 0].max..[melhor + 0.25, 90].min).step(0.0005).map { |th| avanco.(th) }.max
        [fino, 0.0].max
      end

      # Só os parâmetros de entrada, já resolvidos — pra gravar na janela.
      def self.parametros(valores)
        PADRAO.keys.to_h { |k| [k, INTEIRAS.include?(k) ? valores[k].to_i : valores[k].to_f] }
      end

      def self.validar(v)
        erro = ->(msg) { raise ArgumentError, msg }
        erro.('A espessura da caixaria precisa ser positiva.') unless v[:caixaria] > 0
        erro.('A folha de correr ficou sem vão pro vidro — aumente a largura ou a altura.') unless v[:correr_largura] > 2 * v[:moldura_correr] + 1 && v[:correr_altura] > 2 * v[:moldura_correr] + 1
        %i[abertura_esquerda abertura_direita abertura_correr].each do |k|
          erro.('As aberturas vão de 0 a 100%.') unless v[k].between?(0, 100)
        end
        validar_acabamentos(v, erro)
        if v[:venezianas] == 1
          erro.('Largura pequena demais para as venezianas (palheta < 2 cm).') unless v[:palheta_comp] >= 2
          erro.('Altura pequena demais para as venezianas.') unless v[:painel_altura] >= v[:passo_alvo] && v[:venez_altura] >= 2 * v[:dob_margem] + 2 * v[:dob_altura]
          # Palhetas paralelas podem se sobrepor na vertical; o que não pode é
          # a folga perpendicular entre duas vizinhas sumir.
          erro.('As palhetas ficariam encostadas umas nas outras.') unless v[:passo] * Math.cos(v[:palheta_rad]) - v[:palheta_esp] >= v[:palheta_vao_min]
          # Sobreposição frontal (de frente não se vê através) dentro da faixa
          # pretendida; metade dela é o quanto cada palheta extrema entra na
          # travessa (≤ 0,3 cm).
          sobreposicao = v[:palheta_alt] - v[:passo]
          erro.('As palhetas não se sobrepõem o suficiente (dá pra ver através).') unless sobreposicao >= v[:palheta_sobrep_min]
          erro.('Altura do painel pequena demais para as palhetas.') unless sobreposicao <= v[:palheta_sobrep_max]
          erro.('As palhetas não cabem na espessura da veneziana.') unless v[:palheta_prof] <= v[:esp_venez]
          frente_trilho = v[:correr_ext_y0] - v[:trilho]
          erro.("Profundidade pequena demais para venezianas + folhas de correr (mínimo #{minimo_profundidade(v).round(2)} cm).") unless v[:venez_y1] + 2 * v[:dob_raio] + v[:folga] <= frente_trilho
        elsif v[:persiana] == 1
          minimo = -(y_persiana(v) - PersianaIntegrada.profundidade_externa)
          erro.("Profundidade pequena demais para a persiana + #{v[:trilhos_correr]} trilhos (mínimo #{num(minimo.ceil)} cm).") unless minimo <= v[:profundidade] + 1e-9
        else
          erro.("Profundidade menor que os #{v[:trilhos_correr]} trilhos das folhas de correr (mínimo #{num((-frente_trilho(v)).ceil)} cm).") unless frente_trilho(v) >= -v[:profundidade]
        end
      end

      def self.minimo_profundidade(v)
        t = v[:trilhos_correr] || 2
        v[:recuo_venez] + v[:esp_venez] + 2 * v[:dob_raio] + v[:folga] + v[:trilho] +
          t * v[:esp_correr] + (t - 1) * v[:entre_trilhos] + v[:recuo_interno]
      end

      def self.ind(calc, v, nome, indices)
        calc.evaluate!(INDEXADAS.fetch(nome), v.merge(indices)).to_f
      end

      def self.caixa(x, y, z)
        { x: x.map(&:to_f), y: y.map(&:to_f), z: z.map(&:to_f) }
      end

      # Monta as peças (caixas em cm) a partir dos valores resolvidos.
      def self.montar(calc, v)
        l = v[:largura]; h = v[:altura]; p = v[:profundidade]; e = v[:caixaria]

        # Peitoril com caimento de água na parte externa (na frente do que
        # assenta sobre ele: venezianas ou, sem elas, o trilho externo). O
        # caimento só existe entre os montantes; sob eles o peitoril fica
        # plano, pra que continuem apoiados sem fresta.
        # Nunca passa da face externa; com menos de 1 cm sobrando, sem caimento.
        frente =
          if v[:venezianas] == 1 then v[:venez_y0] - 2 * v[:dob_raio]
          elsif v[:persiana] == 1 then y_persiana(v) - PersianaIntegrada.profundidade_externa
          else frente_trilho(v)
          end
        y_caimento = [frente - v[:folga], -p].max
        queda = [1.0, 0.4 * e].min
        caixaria = {}
        # O peitoril é uma peça só (dividida aqui por causa do caimento): sem
        # chanfro nas juntas internas (chanfro: 0).
        plano_liso = ->(c) { c.merge(chanfro: 0.0) }
        # Pingadeira (opcional): o caimento vira peça preta e avança
        # `pingadeira_proj` além da face externa, para a água pingar longe
        # da parede. Sem ela, o caimento é de madeira e termina na face.
        # Os 3 cm contam a partir do que já salta da parede (guarnição /
        # moldura, 2 cm): senão sobraria só 1 cm aparente.
        acabamento_externo = [v[:guarnicao].zero? ? 0.0 : v[:guarnicao_esp], v[:moldura].zero? ? 0.0 : v[:moldura_esp]].max
        balcao = v[:balcao] == 1
        proj = v[:pingadeira] == 1 && !balcao ? acabamento_externo + v[:pingadeira_proj] : 0.0
        v[:pingadeira_saida] = proj
        frente = -p - proj
        a = y_caimento - frente
        if balcao
          caixaria['Soleira'] = plano_liso.(caixa([0, l], [-p, 0], [0, e]))
        elsif a >= 1.0
          z_rampa = ->(y) { e - queda * (y_caimento - y) / a }
          perfil = [[frente, 0]]
          # Sulco embaixo, perto da frente — a gota pinga ali em vez de
          # escorrer pra parede. Nariz: quina da frente chanfrada.
          if a >= 2.5 && e >= 1.5
            g0 = frente + v[:pingadeira_recuo]; g1 = g0 + v[:pingadeira_larg]; gh = v[:pingadeira_alt]
            perfil += [[g0, 0], [g0, gh], [g1, gh], [g1, 0]]
            nariz = v[:nariz_chanfro]
          else
            nariz = 0.0
          end
          perfil += [[y_caimento, 0], [y_caimento, e]]
          perfil += nariz.positive? ? [[frente + nariz, z_rampa.(frente + nariz)], [frente, z_rampa.(frente + nariz) - nariz]] : [[frente, e - queda]]
          caixaria['Peitoril'] = plano_liso.(caixa([0, l], [y_caimento, 0], [0, e]))
          caixaria['Peitoril caimento'] = { tipo: :prisma_yz, pontos: perfil.map { |py, pz| [py.to_f, pz.to_f] }, x: [e.to_f, (l - e).to_f],
                                            material: (v[:pingadeira] == 1 ? :preto : nil) }
          caixaria['Peitoril sob montante esquerdo'] = plano_liso.(caixa([0, e], [-p, y_caimento], [0, e]))
          caixaria['Peitoril sob montante direito'] = plano_liso.(caixa([l - e, l], [-p, y_caimento], [0, e]))
        else
          caixaria['Peitoril'] = plano_liso.(caixa([0, l], [-p, 0], [0, e]))
        end
        caixaria['Cabeceira'] = caixa([0, l], [-p, 0], [h - e, h])
        caixaria['Montante esquerdo'] = caixa([0, e], [-p, 0], [e, h - e])
        caixaria['Montante direito'] = caixa([l - e, l], [-p, 0], [e, h - e])

        t = v[:trilho]; ta = v[:trilho_alt]
        nt = v[:trilhos_correr]
        # y das folhas no trilho i (0 = o de dentro).
        y1_trilho = ->(i) { -v[:recuo_interno] - i * (v[:esp_correr] + v[:entre_trilhos]) }
        y0_trilho = ->(i) { y1_trilho.(i) - v[:esp_correr] }
        # Guias: uma por fora do último trilho, uma entre cada dois, uma por dentro.
        trilhos_y = { 'externo' => [y0_trilho.(nt - 1) - t, y0_trilho.(nt - 1)] }
        (nt - 2).downto(0) do |i|
          trilhos_y[nt == 2 ? 'central' : "central #{i + 1}"] = [y1_trilho.(i + 1), y0_trilho.(i)]
        end
        trilhos_y['interno'] = [v[:correr_int_y1], v[:correr_int_y1] + t]
        topo = h - e - v[:caixa_persiana] # sob a caixa da persiana, se houver
        trilhos = {}
        trilhos_y.each do |nome, y|
          trilhos["Trilho inferior #{nome}"] = caixa([e, l - e], y, [e, e + ta])
          trilhos["Trilho superior #{nome}"] = caixa([e, l - e], y, [topo - ta, topo])
        end

        ws = v[:correr_largura]; hc = v[:correr_altura]; mc = v[:moldura_correr]; ec = v[:esp_correr]
        gy0 = ec / 2 - v[:esp_vidro] / 2; gy1 = ec / 2 + v[:esp_vidro] / 2
        bq = v[:baguete]
        recuo_baguete = [ec / 2 - v[:esp_vidro] / 2 - bq, 0.15].max
        pecas_correr = {
          'Montante esquerdo' => caixa([0, mc], [0, ec], [0, hc]),
          'Montante direito' => caixa([ws - mc, ws], [0, ec], [0, hc]),
          'Travessa inferior' => caixa([mc, ws - mc], [0, ec], [0, mc]),
          'Travessa superior' => caixa([mc, ws - mc], [0, ec], [hc - mc, hc])
        }
        # Baguetes: filetes que prendem o vidro, dos dois lados, um pouco
        # recuados da face da moldura.
        { 'frente' => [recuo_baguete, gy0], 'trás' => [gy1, ec - recuo_baguete] }.each do |lado, y|
          pecas_correr["Baguete inferior #{lado}"] = caixa([mc, ws - mc], y, [mc, mc + bq])
          pecas_correr["Baguete superior #{lado}"] = caixa([mc, ws - mc], y, [hc - mc - bq, hc - mc])
          pecas_correr["Baguete esquerdo #{lado}"] = caixa([mc, mc + bq], y, [mc + bq, hc - mc - bq])
          pecas_correr["Baguete direito #{lado}"] = caixa([ws - mc - bq, ws - mc], y, [mc + bq, hc - mc - bq])
        end
        # Concha (puxador embutido) na face de dentro do montante de encontro
        # de cada folha; 0,1 cm cabe na folga entre os trilhos.
        concha = lambda do |xc|
          caixa([xc - v[:concha_larg] / 2, xc + v[:concha_larg] / 2], [ec, ec + v[:concha_esp]], [hc / 2 - v[:concha_alt] / 2, hc / 2 + v[:concha_alt] / 2])
        end
        correr = {
          definicao: {
            chave: format('correr|v7|t%d|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f', v[:madeira], ws, hc, ec, mc, v[:esp_vidro], bq),
            nome: "Folha de correr #{num(ws)}x#{num(hc)} cm",
            pecas: pecas_correr,
            vidro: caixa([mc, ws - mc], [gy0, gy1], [mc, hc - mc])
          },
          instancias: {}
        }
        zc = v[:correr_z0]; d = v[:correr_desloc]
        folha = ->(x, y, extras = {}, z = zc) { { origem: [x, y, z], extras: extras } }
        n = v[:folhas_correr]
        arr = arranjo_correr(n)
        k = arr[:por_pilha]
        passo = ws - mc
        a = v[:abertura_correr] / 100.0
        if v[:modelo] == 2
          # Guilhotina: a de cima fixa no trilho de fora; a de baixo, no de
          # dentro, sobe por trás dela. Concha na travessa de cima da de baixo.
          util = hc * 2 - mc
          concha_cima = caixa([ws / 2 - 6, ws / 2 + 6], [ec, ec + v[:concha_esp]], [hc - mc / 2 - 1, hc - mc / 2 + 1])
          correr[:instancias] = {
            'Folha de cima (fixa)' => folha.(e, y0_trilho.(1), {}, zc + util - hc),
            'Folha de baixo' => folha.(e, y0_trilho.(0), { 'Concha' => concha_cima }, zc + d)
          }
        elsif arr[:pilhas] == 2
          # Par (4, 6, 8): pontas fixas no trilho de fora; as do meio nos de
          # dentro, abrindo cada uma para o seu lado, por cima da vizinha. As
          # duas do centro se encontram no meio (conchas lado a lado).
          pos = ->(j) { j * passo * (1 - a) }
          lista = []
          k.times do |j|
            trilho = nt - 1 - j
            concha_j = j.zero? ? {} : { 'Concha' => concha.(j == k - 1 ? ws - mc / 2 : mc / 2) }
            lista << [j, folha.(e + pos.(j), y0_trilho.(trilho), concha_j)]
          end
          (k - 1).downto(0) do |j|
            trilho = nt - 1 - j
            concha_j = j.zero? ? {} : { 'Concha' => concha.(j == k - 1 ? mc / 2 : ws - mc / 2) }
            lista << [j, folha.(l - e - ws - pos.(j), y0_trilho.(trilho), concha_j)]
          end
          lista.each_with_index do |(j, spec), i|
            correr[:instancias]["Folha de correr #{i + 1}#{j.zero? ? ' (fixa)' : ''}"] = spec
          end
        elsif n == 2
          # 2 folhas: as duas com concha; a de fora corre por cima da de dentro.
          correr[:instancias] = {
            'Folha de correr externa' => folha.(e + d, y0_trilho.(1), 'Concha' => concha.(ws - mc / 2)),
            'Folha de correr interna' => folha.(l - e - ws, y0_trilho.(0), 'Concha' => concha.(mc / 2))
          }
        else
          # Ímpar (3, 5, 7): fixa à direita (vista de fora) no trilho de
          # dentro; as móveis em trilhos cada vez mais para fora, correndo até
          # ficar sobre a fixa. Concha no montante do lado da fixa.
          k.times do |j|
            x = l - e - ws - j * passo * (1 - a)
            extras = j.zero? ? {} : { 'Concha' => concha.(ws - mc / 2) }
            correr[:instancias]["Folha de correr #{n - j}#{j.zero? ? ' (fixa)' : ''}"] = folha.(x, y0_trilho.(j), extras)
          end
        end

        resultado = {
          caixaria: caixaria, trilhos: trilhos, correr: correr, batentes: {}, venezianas: nil,
          guarnicoes: v[:guarnicao].zero? ? {} : guarnicoes(l, h, p, v[:guarnicao_larg], v[:guarnicao_esp], base: !balcao),
          # Moldura só na face externa (onde abrem as venezianas).
          molduras: v[:moldura].zero? ? {} : molduras(l, h, v[:guarnicao].zero? ? 0.0 : v[:guarnicao_larg], v[:moldura_larg],
                                                      [-p - v[:moldura_esp], -p], 'externa', base: !balcao)
        }
        if v[:persiana] == 1
          # Persiana integrada (alumínio) dentro da caixaria: guias à frente
          # do trilho de fora, caixa do rolo sob a cabeceira (rente à face de
          # dentro), fita por dentro.
          resultado[:persiana] = PersianaIntegrada.planejar(l: l - e, x0: e, h: h - e, z0: e, y_marco_ext: y_persiana(v),
                                                            abertura: v[:abertura_persiana], tampa: 0.0)[:pecas]
        end
        if v[:venezianas] == 1
          # Batentes nas laterais, atrás das venezianas, onde elas encostam
          # ao fechar — com 1,5 mm de folga: sem ela, o certificado de
          # abertura contínua não consegue provar que a folha se afasta
          # (tangência exata) e, na prática, madeira encostada trava.
          yb = [v[:venez_y1] + v[:batente_folga], v[:venez_y1] + v[:batente_folga] + v[:batente_prof]]
          zb = [v[:venez_z0], v[:venez_z0] + v[:venez_altura]]
          resultado[:batentes] = {
            'Batente esquerdo' => caixa([e, e + v[:batente_larg]], yb, zb),
            'Batente direito' => caixa([l - e - v[:batente_larg], l - e], yb, zb)
          }
          resultado[:venezianas] = montar_venezianas(calc, v)
        end
        resultado
      end

      def self.montar_venezianas(calc, v)
        wv = v[:venez_largura]; hv = v[:venez_altura]; ev = v[:esp_venez]; fv = v[:moldura_venez]
        n = v[:n_paineis]

        # Moldura em meia-esquadria (45°) nos 4 cantos externos, como na
        # referência; travessas intermediárias com junta reta.
        prisma = ->(pontos) { { tipo: :prisma_xz, pontos: pontos.map { |px, pz| [px.to_f, pz.to_f] }, y: [0.0, ev] } }
        pecas = {
          'Montante esquerdo' => prisma.([[0, 0], [fv, fv], [fv, hv - fv], [0, hv]]),
          'Montante direito' => prisma.([[wv, 0], [wv, hv], [wv - fv, hv - fv], [wv - fv, fv]]),
          'Travessa inferior' => prisma.([[0, 0], [wv, 0], [wv - fv, fv], [fv, fv]]),
          'Travessa superior' => prisma.([[fv, hv - fv], [wv - fv, hv - fv], [wv, hv], [0, hv]])
        }
        (1...n).each do |j|
          z0 = ind(calc, v, :travessa_z0, j: j)
          pecas["Travessa intermediária #{j}"] = caixa([fv, wv - fv], [0, ev], [z0, z0 + fv])
        end
        palhetas = []
        n.times do |j|
          pz = ind(calc, v, :painel_z0, j: j)
          v[:n_palhetas].times do |k|
            palhetas << ind(calc, v.merge(painel_z0: pz), :palheta_zc, k: k)
          end
        end

        folha = {
          # "v3" = meia-esquadria + veio mapeado; mudar o desenho exige trocar a
          # versão, senão uma folha antiga de mesma medida seria reaproveitada.
          chave: format('venez|v6|t%d|%.3f|%.3f|%.3f|%.3f|%d|%d|%.3f', v[:madeira], wv, hv, ev, fv, n, v[:n_palhetas], v[:palheta_ang]),
          nome: "Folha veneziana #{num(wv)}x#{num(hv)} cm",
          pecas: pecas,
          palheta: {
            chave: format('palheta|v6|t%d|%.3f|%.3f|%.3f|%.3f|%.3f', v[:madeira], v[:palheta_comp], v[:palheta_larg], v[:palheta_esp], v[:palheta_ang], v[:palheta_chanfro]),
            nome: "Palheta #{num(v[:palheta_comp])} cm",
            comp: v[:palheta_comp], larg: v[:palheta_larg], esp: v[:palheta_esp], ang: v[:palheta_ang], chanfro: v[:palheta_chanfro],
            # Variantes de palheta com trechos diferentes da textura,
            # sorteadas (determinístico) pra o veio não formar padrão.
            variantes: 5
          },
          palhetas: palhetas.map { |zc| [fv - v[:palheta_encaixe], ev / 2, zc] }
        }

        x = ->(i) { ind(calc, v, :venez_x0, i: i) }
        y0 = v[:venez_y0]; y1 = v[:venez_y1]; z0 = v[:venez_z0]
        r = v[:dob_raio]; g = v[:folga]; ch = v[:dob_chapa]; es = v[:dob_esp]; e = v[:caixaria]; l = v[:largura]
        zs = (0...v[:n_dobradicas]).map { |m| z0 + ind(calc, v, :dobradica_zc, m: m) }
        faixa = ->(zc) { [zc - v[:dob_altura] / 2, zc + v[:dob_altura] / 2] }

        lado = lambda do |nome, externa, interna, sinal, angulo|
          # sinal −1: lado esquerdo (dobradiça da caixaria em x = e + folga);
          # sinal +1: lado direito (em x = L − e − folga).
          eixo_caixaria_x = sinal.negative? ? e + g : l - e - g
          eixo_meio_x = sinal.negative? ? x.(interna) - g / 2 : x.(externa) - g / 2
          fixas = []; da_externa = []; da_interna = []
          zs.each do |zc|
            zz = faixa.(zc)
            fixas << { tipo: :cilindro, centro: [eixo_caixaria_x, y0 - r], raio: r, z: zz }
            fixas << (sinal.negative? ? caixa([e, e + es], [y0 - r - ch, y0 - r], zz) : caixa([l - e - es, l - e], [y0 - r - ch, y0 - r], zz))
            da_externa << (sinal.negative? ? caixa([eixo_caixaria_x + r, eixo_caixaria_x + r + ch], [y0 - es, y0], zz) : caixa([eixo_caixaria_x - r - ch, eixo_caixaria_x - r], [y0 - es, y0], zz))
            da_externa << { tipo: :cilindro, centro: [eixo_meio_x, y1 + r], raio: r, z: zz }
            lado_ext, lado_int = sinal.negative? ? [[eixo_meio_x - g / 2 - ch, eixo_meio_x - g / 2], [eixo_meio_x + g / 2, eixo_meio_x + g / 2 + ch]] : [[eixo_meio_x + g / 2, eixo_meio_x + g / 2 + ch], [eixo_meio_x - g / 2 - ch, eixo_meio_x - g / 2]]
            da_externa << caixa(lado_ext, [y1, y1 + es], zz)
            da_interna << caixa(lado_int, [y1, y1 + es], zz)
          end
          # Puxador de alça (rosetas + hastes + barra redonda) na face da
          # frente da folha interna, no montante da borda livre (a que fica no
          # centro da janela), à meia altura. Para a verificação de giro ele
          # é a caixa que o envolve (tipo desconhecido = caixa).
          xc = sinal.negative? ? x.(interna) + wv - fv / 2 : x.(interna) + fv / 2
          puxador = caixa([xc - v[:puxador_larg] / 2, xc + v[:puxador_larg] / 2], [y0 - v[:puxador_prof], y0],
                          [z0 + hv / 2 - v[:puxador_alt] / 2, z0 + hv / 2 + v[:puxador_alt] / 2]).merge(tipo: :puxador_alca)
          {
            nome: nome,
            externa: { origem: [x.(externa), y0, z0], eixo: [eixo_caixaria_x, y0 - r], angulo: sinal * angulo, dobradicas: da_externa, extras: {} },
            interna: { origem: [x.(interna), y0, z0], eixo: [eixo_meio_x, y1 + r], angulo: -sinal * 2 * angulo, dobradicas: da_interna, extras: { 'Puxador' => puxador } },
            dobradicas_fixas: fixas
          }
        end

        {
          folha: folha,
          lados: [
            lado.('Veneziana esquerda', 0, 1, -1, v[:ang_esquerda]),
            lado.('Veneziana direita', 3, 2, 1, v[:ang_direita])
          ]
        }
      end

      # Guarnição e moldura — mesmas regras na janela e na porta.
      def self.validar_acabamentos(v, erro)
        if v[:guarnicao] != 0
          erro.("A guarnição tem no mínimo #{v[:guarnicao_min].round} cm de largura.") unless v[:guarnicao_larg] >= v[:guarnicao_min]
          erro.("A guarnição tem no máximo #{v[:guarnicao_max].round} cm de largura.") unless v[:guarnicao_larg] <= v[:guarnicao_max]
        end
        return if v[:moldura].zero?

        erro.("A moldura tem no mínimo #{v[:moldura_min].round} cm de largura.") unless v[:moldura_larg] >= v[:moldura_min]
        erro.("A moldura tem no máximo #{v[:moldura_max].round} cm de largura.") unless v[:moldura_larg] <= v[:moldura_max]
      end

      # Guarnição (acabamento entre o vão da parede e a caixa): réguas de
      # largura `w` encostadas por fora da caixa [0, L] × [0, H], nas duas
      # faces da parede, saltando `esp` além das faces da caixa (y > 0 por
      # dentro, y < −P por fora), com meia-esquadria nos cantos.
      # base: true = também embaixo (janela); false = laterais + topo (porta).
      def self.guarnicoes(l, h, p, w, esp, base:)
        pecas = {}
        { 'interna' => [0.0, esp], 'externa' => [-p - esp, -p] }.each do |face, y|
          pecas.merge!(quadro("Guarnição", face, l, h, 0.0, w, y, base: base))
        end
        pecas
      end

      # Moldura (borda de acabamento, geralmente branca) encostada por fora
      # da guarnição — ou da caixa, se não houver guarnição — numa face só.
      # `afast` = largura da guarnição (0 se não houver).
      def self.molduras(l, h, afast, w, y, face, base:)
        quadro('Moldura', face, l, h, afast, w, y, base: base)
      end

      # Réguas de largura `w` em volta do retângulo [−a, L+a] × [−a, H+a]
      # (sem base: as laterais descem retas até o piso, z = 0), na faixa `y`,
      # com meia-esquadria nos cantos.
      def self.quadro(nome, face, l, h, a, w, y, base:)
        prisma = ->(pontos) { { tipo: :prisma_xz, pontos: pontos.map { |px, pz| [px.to_f, pz.to_f] }, y: y.map(&:to_f) } }
        i0 = base ? -a : 0.0       # base interna do quadro
        o0 = base ? -a - w : 0.0   # base externa
        xi0 = -a; xi1 = l + a; xo0 = -a - w; xo1 = l + a + w
        zi1 = h + a; zo1 = h + a + w
        pecas = {
          "#{nome} esquerda #{face}" => prisma.([[xo0, o0], [xi0, i0], [xi0, zi1], [xo0, zo1]]),
          "#{nome} direita #{face}" => prisma.([[xi1, i0], [xo1, o0], [xo1, zo1], [xi1, zi1]]),
          "#{nome} superior #{face}" => prisma.([[xi0, zi1], [xi1, zi1], [xo1, zo1], [xo0, zo1]])
        }
        pecas["#{nome} inferior #{face}"] = prisma.([[xo0, o0], [xo1, o0], [xi1, i0], [xi0, i0]]) if base
        pecas
      end

      def self.num(valor)
        v = valor.to_f.round(1)
        v == v.round ? v.round.to_s : v.to_s
      end
    end
  end
end
