# Porta-balcão de alumínio de correr, 2 a 8 folhas de VIDRO (alumínio não
# leva veneziana), larguras iguais com transpasse. Ímpar (e 2): uma pilha —
# fixa numa ponta, móveis correndo por cima dela, cada uma no seu trilho
# (3 folhas = 1 fixa + 2 móveis). Par a partir de 4: duas pilhas espelhadas,
# fixas nas pontas, as do meio abrindo para os lados (4 = 2 trilhos).
# Travessa no meio das folhas. Persiana integrada opcional
# (PersianaIntegrada): com ela o marco vai para a face INTERNA da parede e a
# caixa do rolo fica dentro da altura.
#
# Ruby puro, em cm. Mesma convenção da janela: x para a direita de quem olha
# de fora (0..L), y da face externa (−P) à interna (0), z do piso (0..H);
# origem no canto inferior esquerdo, na face interna. Sem persiana, o marco
# de alumínio (profundidade fixa) fica no meio da parede.

module MF
  module JanelaParametrica
    module Aluminio3
      module Formulas
        PADRAO = {
          largura: 160.0, altura: 215.0, profundidade: 15.0,
          cor: 2, fixa: 1, travessa: 100.0, abertura: 0.0,
          persiana: 0, abertura_persiana: 50.0, folhas: 3
        }.freeze
        INTEIRAS = %i[cor fixa persiana folhas].freeze
        FOLHAS = [2, 8].freeze # mínimo / máximo de folhas

        # cor => [nome, material, rgb] (mesmos materiais da portinhola).
        CORES = {
          1 => ['Alumínio branco', 'aluminio_branco', [242, 242, 242]],
          2 => ['Alumínio preto', 'aluminio_preto', [38, 38, 42]]
        }.freeze

        MARCO = 4.0          # face do marco
        MARCO_PROF = 10.0    # profundidade do marco com 3 trilhos (cresce com mais trilhos)
        ESP_FOLHA = 2.6
        PASSO_TRILHO = 3.2   # centro a centro entre trilhos
        PERFIL = 5.0         # montantes e travessas das folhas
        PERFIL_BAIXO = 7.0   # travessa inferior (porta)
        SOBREPOSICAO = PERFIL # folha móvel fechada cobre o montante da fixa
        FOLGA_ENCONTRO = 0.2  # entre as duas pilhas, no meio (par >= 4)
        FOLGA = 0.5
        ESP_VIDRO = 0.6
        TRILHO_ALT = 1.0
        SOLEIRA = 1.0        # soleira rente ao piso

        LIMITES = {
          largura: [60.0, 800.0], altura: [180.0, 260.0],
          profundidade: [9.0, 40.0], abertura: [0.0, 100.0], abertura_persiana: [0.0, 100.0]
        }.freeze

        def self.normalizar(p)
          p = p.to_h { |k, v| [k, INTEIRAS.include?(k) ? v.to_f.round : v.to_f] }
          p[:cor] = CORES.key?(p[:cor]) ? p[:cor] : PADRAO[:cor]
          p[:fixa] = p[:fixa] == 2 ? 2 : 1
          p[:persiana] = p[:persiana] == 1 ? 1 : 0
          p[:folhas] = p[:folhas].clamp(*FOLHAS)
          p
        end

        # Arranjo das folhas: número ímpar (e 2) = uma pilha, fixa numa ponta
        # e as móveis correndo por cima dela; par a partir de 4 = duas pilhas
        # espelhadas (fixas nas pontas, as do meio abrem para os lados).
        # Cada folha de uma pilha num trilho próprio.
        def self.arranjo(n)
          pilhas = n.even? && n >= 4 ? 2 : 1
          { pilhas: pilhas, por_pilha: n / pilhas, trilhos: n / pilhas }
        end

        # Fundo do marco para os trilhos: 3 trilhos = 10 cm (como antes).
        def self.profundidade_marco(trilhos)
          [(trilhos - 1) * PASSO_TRILHO + ESP_FOLHA + 1.0, 8.0].max
        end

        def self.validar(v, z0, z1)
          nomes = { largura: 'A largura', altura: 'A altura', profundidade: 'A profundidade (parede)', abertura: 'A abertura',
                    abertura_persiana: 'A abertura da persiana' }
          LIMITES.each do |k, (min, max)|
            unidade = k.to_s.start_with?('abertura') ? '%' : ' cm'
            raise ArgumentError, "#{nomes[k]} vai de #{num(min)} a #{num(max)}#{unidade}." unless v[k].between?(min, max)
          end
          tmin = z0 + PERFIL_BAIXO + 20
          tmax = z1 - PERFIL - 20
          return if v[:travessa].between?(tmin, tmax)

          raise ArgumentError, "A travessa (altura do centro, do piso) vai de #{num(tmin.ceil)} a #{num(tmax.floor)} cm."
        end

        # Quina quebrada dos perfis (o vidro passa chanfro: 0).
        def self.caixa(x, y, z, extra = {})
          { x: x.map(&:to_f), y: y.map(&:to_f), z: z.map(&:to_f), chanfro: 0.2 }.merge(extra)
        end

        # { valores:, marco: {nome => caixa}, folhas: [{nome, tipo, origem, pecas: {nome => [caixa, papel]}}] }
        # papel: :cor, :vidro, :ferragem. Peças das folhas em coordenadas da
        # folha (x 0..w, y 0..ESP_FOLHA, z 0..h).
        def self.resolver(**entrada)
          v = normalizar(PADRAO.merge(entrada.select { |k, _| PADRAO.key?(k) }))
          l = v[:largura]; h = v[:altura]; p = v[:profundidade]; m = MARCO
          n = v[:folhas]
          arr = arranjo(n)
          d = profundidade_marco(arr[:trilhos])
          raise ArgumentError, "Parede fina demais para #{n} folhas (#{arr[:trilhos]} trilhos: mínimo #{num(d.ceil)} cm)." if p < d

          com_persiana = v[:persiana] == 1
          # Com persiana o marco encosta na face interna (a persiana fica por fora dele).
          ym0 = com_persiana ? -d : -p / 2 - d / 2; ym1 = ym0 + d
          ht = com_persiana ? h - PersianaIntegrada::CAIXA_ALT : h # topo do marco
          z0 = SOLEIRA + TRILHO_ALT + 0.2 # base das folhas (sobre o trilho)
          z1 = ht - m - FOLGA             # topo das folhas
          validar(v, z0, z1)
          marco = {
            'Marco soleira' => caixa([0, l], [ym0, ym1], [0, SOLEIRA]),
            'Marco cabeceira' => caixa([0, l], [ym0, ym1], [ht - m, ht]),
            'Marco esquerdo' => caixa([0, m], [ym0, ym1], [SOLEIRA, ht - m]),
            'Marco direito' => caixa([l - m, l], [ym0, ym1], [SOLEIRA, ht - m])
          }
          # Trilhos: um por posição na pilha; o 0 (da fixa) é o mais de dentro.
          yc = (ym0 + ym1) / 2
          t = arr[:trilhos]
          trilho_y = ->(i) { yc + ((t - 1) / 2.0 - i) * PASSO_TRILHO }
          t.times do |i|
            y = trilho_y.(i)
            marco["Trilho #{i + 1}"] = caixa([m, l - m], [y - 0.15, y + 0.15], [SOLEIRA, SOLEIRA + TRILHO_ALT])
          end

          li = l - 2 * m
          k = arr[:por_pilha]
          # Larguras iguais, transpasse entre vizinhas da pilha; duas pilhas
          # se encontram no meio com folga FOLGA_ENCONTRO.
          w = if arr[:pilhas] == 1
                (li + (k - 1) * SOBREPOSICAO) / k
              else
                (li - FOLGA_ENCONTRO + 2 * (k - 1) * SOBREPOSICAO) / (2 * k)
              end
          raise ArgumentError, "Folhas estreitas demais para #{n} folhas — aumente a largura ou use menos folhas." if w < 2 * PERFIL + 10

          hf = z1 - z0
          zt = v[:travessa] - z0 # centro da travessa na folha
          passo = w - SOBREPOSICAO
          a = v[:abertura] / 100.0
          # Posição (a partir da fixa) de cada folha; abrindo, as móveis
          # correm até ficar sobre a fixa da sua pilha.
          pos = ->(j) { j * passo * (1 - a) }
          lados = arr[:pilhas] == 1 ? [v[:fixa] == 1 ? :esquerda : :direita] : %i[esquerda direita]
          folhas = []
          lados.each do |lado|
            esquerda = lado == :esquerda
            k.times do |j|
              x = esquerda ? m + pos.(j) : l - m - w - pos.(j)
              tipo = j.zero? ? :fixa : :vidro
              nome = j.zero? ? 'Folha de vidro fixa' : "Folha de vidro móvel #{j}"
              nome += " (#{lado})" if arr[:pilhas] == 2
              folhas << { nome: nome, tipo: tipo, origem: [x, trilho_y.(j) - ESP_FOLHA / 2, z0],
                          pecas: pecas_folha(tipo, w, hf, zt, esquerda) }
            end
          end
          fixas = {}
          persiana = nil
          if com_persiana
            persiana = PersianaIntegrada.planejar(l: l, h: h, z0: 0.0, y_marco_ext: ym0, abertura: v[:abertura_persiana])
            fixas = persiana[:pecas]
          end
          { valores: v.merge(folha_largura: w, folha_altura: hf, marco_y: [ym0, ym1], trilhos: t, laminas: persiana ? persiana[:laminas] : 0),
            marco: marco, persiana: fixas, folhas: folhas }
        end

        def self.pecas_folha(tipo, w, hf, zt, fixa_esquerda)
          e = ESP_FOLHA; pf = PERFIL; pb = PERFIL_BAIXO
          c = ->(x, y, z) { caixa(x, y, z) }
          pecas = {
            'Montante esquerdo' => [c.([0, pf], [0, e], [0, hf]), :cor],
            'Montante direito' => [c.([w - pf, w], [0, e], [0, hf]), :cor],
            'Travessa inferior' => [c.([pf, w - pf], [0, e], [0, pb]), :cor],
            'Travessa superior' => [c.([pf, w - pf], [0, e], [hf - pf, hf]), :cor],
            'Travessa do meio' => [c.([pf, w - pf], [0, e], [zt - pf / 2, zt + pf / 2]), :cor]
          }
          paineis = { 'baixo' => [pb, zt - pf / 2], 'cima' => [zt + pf / 2, hf - pf] }
          ym = e / 2
          paineis.each do |lado, (za, zb)|
            pecas["Vidro #{lado}"] = [caixa([pf, w - pf], [ym - ESP_VIDRO / 2, ym + ESP_VIDRO / 2], [za, zb], chanfro: 0.0), :vidro]
          end
          # Puxador no montante do lado da fixa: concha rasa por dentro (cabe
          # na folga entre trilhos: a folha passa sobre a vizinha).
          unless tipo == :fixa
            xm = fixa_esquerda ? pf / 2 : w - pf / 2
            pecas['Puxador interno'] = [c.([xm - 0.6, xm + 0.6], [e, e + 0.25], [zt + 8, zt + 20]), :ferragem] if tipo == :vidro
          end
          pecas
        end

        def self.parametros(valores)
          PADRAO.keys.to_h { |k| [k, INTEIRAS.include?(k) ? valores[k].to_i : valores[k].to_f] }
        end

        def self.num(valor)
          v = valor.to_f.round(1)
          v == v.round ? v.round.to_s : v.to_s
        end
      end
    end
  end
end
