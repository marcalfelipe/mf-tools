# Janela de banheiro de madeira, MAXIM-AR de 1 folha de vidro (sem
# veneziana). Caixaria com peitoril de caimento/pingadeira, guarnição e
# moldura vêm do plano da janela comum; as folhas de correr e os trilhos dão
# lugar a uma folha de vidro (canelado ou incolor) com batentes por dentro.
#
# Abertura: a parte de baixo da folha vai para FORA, girando em torno da
# aresta de cima da face interna, enquanto essa aresta desce pelo marco
# (esp · sen θ) — o canto de cima de fora nunca sobe, então a folha não
# raspa na cabeceira. Abertura 100% = 45°.
#
# Mesma convenção da janela: x 0..L vista de fora, y −P (face externa) .. 0
# (interna), z 0..H; origem no canto inferior esquerdo, na face interna.

module MF
  module JanelaParametrica
    module Banheiro
      module Formulas
        JF = JanelaParametrica::Formulas

        PADRAO = {
          largura: 60.0, altura: 60.0, profundidade: 15.0,
          madeira: 1, vidro: 1, guarnicao_larg: 7.0, pingadeira: 1, moldura: 1, moldura_larg: 7.0,
          abertura: 0.0
        }.freeze
        INTEIRAS = %i[madeira vidro pingadeira moldura].freeze

        # vidro => [nome, material, rgb, alpha]
        VIDROS = {
          1 => ['Canelado (translúcido)', 'MF Vidro canelado', [226, 233, 233], 0.62],
          2 => ['Incolor', 'MF Vidro incolor', [196, 222, 220], 0.24]
        }.freeze

        C = {
          esp: 3.0,          # espessura da folha
          quadro: 5.0,       # montantes e travessas da folha
          folga: 0.5,        # folha × caixaria (todos os lados)
          recuo: 1.0,        # batente recuado da face interna
          batente_larg: 1.2, batente_prof: 0.85, batente_folga: 0.15,
          vidro: 0.5, baguete: 0.8,
          angulo_max: 45.0,
          alavanca_larg: 8.0, alavanca_alt: 2.0, alavanca_prof: 1.5, alavanca_z: 1.5
        }.freeze

        # Qualquer medida: o limite de verdade é a folha caber o vidro (validado em resolver).
        LIMITES = { largura: [15.0, 400.0], altura: [15.0, 400.0], abertura: [0.0, 100.0] }.freeze

        def self.normalizar(entrada)
          p = PADRAO.merge(entrada.select { |k, v| PADRAO.key?(k) && !v.nil? })
          p = p.to_h do |k, v|
            n = Float(v.to_s.tr(',', '.'), exception: false)
            raise ArgumentError, "Valor inválido para #{k}: #{v.inspect}." unless n&.finite?

            [k, INTEIRAS.include?(k) ? n.round : n]
          end
          p[:vidro] = VIDROS.key?(p[:vidro]) ? p[:vidro] : PADRAO[:vidro]
          p
        end

        def self.validar(v)
          nomes = { largura: 'A largura', altura: 'A altura', abertura: 'A abertura' }
          LIMITES.each do |k, (min, max)|
            unidade = k == :abertura ? '%' : ' cm'
            raise ArgumentError, "#{nomes[k]} vai de #{num(min)} a #{num(max)}#{unidade}." unless v[k].between?(min, max)
          end
        end

        # { valores:, caixaria:, trilhos: {}, guarnicoes:, molduras:, batentes:,
        #   folha: {origem:, eixo: [y, z], angulo:, descida:, definicao:, extras:} }
        def self.resolver(**entrada)
          v = normalizar(entrada)
          validar(v)
          janela = JF.resolver(
            largura: v[:largura], altura: v[:altura], profundidade: v[:profundidade],
            venezianas: 0, folhas_correr: 2, madeira: v[:madeira], guarnicao_larg: v[:guarnicao_larg],
            pingadeira: v[:pingadeira], moldura: v[:moldura], moldura_larg: v[:moldura_larg], balcao: 0
          )
        rescue ArgumentError => e
          # As mensagens do plano da janela falam das folhas de correr, que
          # aqui não existem.
          raise ArgumentError, 'Medida pequena demais para a folha de vidro (mínimo 25 × 25 cm).' if e.message.include?('folha de correr')
          raise unless e.message.start_with?('Profundidade')

          raise ArgumentError, "Profundidade pequena demais para a janela de banheiro (mínimo #{num(minimo_profundidade)} cm)."
        else
          jv = janela[:valores]
          l = v[:largura]; h = v[:altura]; p = v[:profundidade]; e = jv[:caixaria]
          raise ArgumentError, "Profundidade pequena demais para a janela de banheiro (mínimo #{num(minimo_profundidade)} cm)." if p < minimo_profundidade

          f = C[:folga]; ec = C[:esp]; q = C[:quadro]
          # Face interna da folha; batente logo atrás (por dentro).
          y_int = -(C[:recuo] + C[:batente_prof] + C[:batente_folga])
          y_ext = y_int - ec
          wl = l - 2 * (e + f)
          hl = h - 2 * (e + f)
          raise ArgumentError, 'A folha ficou sem vão para o vidro — aumente a largura ou a altura.' unless wl > 2 * q + 5 && hl > 2 * q + 5

          cx = ->(x, y, z) { { x: x.map(&:to_f), y: y.map(&:to_f), z: z.map(&:to_f) } }
          bl = C[:batente_larg]
          yb = [y_int + C[:batente_folga], y_int + C[:batente_folga] + C[:batente_prof]]
          batentes = {
            'Batente esquerdo' => cx.([e, e + bl], yb, [e, h - e]),
            'Batente direito' => cx.([l - e - bl, l - e], yb, [e, h - e]),
            'Batente superior' => cx.([e + bl, l - e - bl], yb, [h - e - bl, h - e]),
            'Batente inferior' => cx.([e + bl, l - e - bl], yb, [e, e + bl])
          }

          # Folha no próprio referencial: x 0..wl, y 0 (face de fora) .. ec, z 0..hl.
          bq = C[:baguete]
          gy0 = ec / 2 - C[:vidro] / 2; gy1 = ec / 2 + C[:vidro] / 2
          recuo_bq = [gy0 - bq, 0.15].max
          pecas = {
            'Montante esquerdo' => cx.([0, q], [0, ec], [0, hl]),
            'Montante direito' => cx.([wl - q, wl], [0, ec], [0, hl]),
            'Travessa inferior' => cx.([q, wl - q], [0, ec], [0, q]),
            'Travessa superior' => cx.([q, wl - q], [0, ec], [hl - q, hl])
          }
          { 'fora' => [recuo_bq, gy0], 'dentro' => [gy1, ec - recuo_bq] }.each do |lado, y|
            pecas["Baguete inferior #{lado}"] = cx.([q, wl - q], y, [q, q + bq])
            pecas["Baguete superior #{lado}"] = cx.([q, wl - q], y, [hl - q - bq, hl - q])
            pecas["Baguete esquerdo #{lado}"] = cx.([q, q + bq], y, [q + bq, hl - q - bq])
            pecas["Baguete direito #{lado}"] = cx.([wl - q - bq, wl - q], y, [q + bq, hl - q - bq])
          end
          vidro = cx.([q, wl - q], [gy0, gy1], [q, hl - q]).merge(chanfro: 0.0)
          xa = wl / 2
          alavanca = cx.([xa - C[:alavanca_larg] / 2, xa + C[:alavanca_larg] / 2], [ec, ec + C[:alavanca_prof]],
                         [C[:alavanca_z], C[:alavanca_z] + C[:alavanca_alt]])

          ang = v[:abertura] / 100.0 * C[:angulo_max]
          folha = {
            origem: [e + f, y_ext, e + f],
            # Eixo (em coordenadas da janela) e giro: ângulo negativo em X
            # leva a parte de baixo para fora (−y).
            eixo: [y_int, h - e - f], angulo: -ang,
            descida: ec * Math.sin(ang * Math::PI / 180),
            definicao: {
              chave: format('maxim_ar|v1|t%d|g%d|%.3f|%.3f|%.3f|%.3f', v[:madeira], v[:vidro], wl, hl, ec, q),
              nome: "Folha maxim-ar #{num(wl)}x#{num(hl)} cm", pecas: pecas, vidro: vidro
            },
            extras: { 'Alavanca' => alavanca }
          }
          valores = jv.merge(v).merge(folha_largura: wl, folha_altura: hl, folha_y: [y_ext, y_int], angulo: ang)
          { valores: valores, caixaria: janela[:caixaria], trilhos: {}, guarnicoes: janela[:guarnicoes],
            molduras: janela[:molduras], batentes: batentes, folha: folha }
        end

        # Folha + batente (6 cm) ou o mínimo do plano da janela (7 cm).
        def self.minimo_profundidade
          [C[:recuo] + C[:batente_prof] + C[:batente_folga] + C[:esp] + 1.0, 7.0].max
        end

        # Ponto (x, y, z) da folha (referencial da folha) → janela, com a
        # folha aberta: translada para a origem, gira em X no eixo e desce.
        def self.transformar(folha, ponto)
          ox, oy, oz = folha[:origem]
          y = ponto[1] + oy; z = ponto[2] + oz
          ey, ez = folha[:eixo]
          a = folha[:angulo] * Math::PI / 180
          dy = y - ey; dz = z - ez
          [ponto[0] + ox, ey + dy * Math.cos(a) - dz * Math.sin(a), ez + dy * Math.sin(a) + dz * Math.cos(a) - folha[:descida]]
        end

        def self.parametros(valores)
          PADRAO.keys.to_h { |k| [k, INTEIRAS.include?(k) ? valores[k].to_i : valores[k].to_f] }
        end

        def self.num(valor)
          JF.num(valor)
        end
      end
    end
  end
end
