# Porta-balcão pantográfica de madeira: as folhas de VIDRO dobram em sanfona
# (2 por lado, abrindo para DENTRO), com travessa no meio da altura e dois
# vidros por folha; venezianas em sanfona por fora (opcionais) — como as
# portas "pantográficas" de mercado (ex.: 215 x 180).
#
# Caixaria, guarnição, moldura, batentes e venezianas vêm do plano da janela
# (como porta-balcão: sem peitoril, guarnição até o piso). Só as folhas de
# correr (e os trilhos) são trocadas pelas folhas de vidro em sanfona.
#
# As folhas de vidro são calculadas "do lado de dentro" com a mesma lógica
# das venezianas (eixo da caixaria na frente da folha, eixo do meio atrás) e
# espelhadas para a face interna: y = −y', ângulos com o sinal trocado.

module MF
  module JanelaParametrica
    module Pantografica
      module Formulas
        JF = JanelaParametrica::Formulas

        PADRAO = {
          largura: 180.0, altura: 215.0, profundidade: 17.0,
          venezianas: 1, madeira: 1, guarnicao_larg: 7.0, moldura: 1, moldura_larg: 7.0,
          travessa: 100.0,
          abertura_vidro_esquerda: 0.0, abertura_vidro_direita: 0.0,
          abertura_esquerda: 0.0, abertura_direita: 0.0
        }.freeze
        INTEIRAS = %i[venezianas madeira moldura].freeze

        C = {
          recuo: 1.0,       # folha de vidro recuada da face interna
          esp: 3.5,         # espessura da folha de vidro
          quadro: 6.0,      # montantes e travessa superior
          quadro_baixo: 9.0, # travessa inferior (porta)
          travessa: 6.0,    # travessa do meio
          folga: 0.5, folga_baixo: 1.0, folga_cima: 0.5,
          raio: 0.5, chapa: 2.5, esp_chapa: 0.2, dob_altura: 9.0, dob_margem: 15.0,
          vidro: 0.5, batente_larg: 1.2, batente_prof: 0.85, batente_folga: 0.15,
          puxador_larg: 1.2, puxador_alt: 12.0, puxador_prof: 1.5
        }.freeze

        def self.normalizar(entrada)
          p = PADRAO.merge(entrada.select { |k, v| PADRAO.key?(k) && !v.nil? })
          p = p.to_h do |k, v|
            n = Float(v.to_s.tr(',', '.'), exception: false)
            raise ArgumentError, "Valor inválido para #{k}: #{v.inspect}." unless n&.finite?

            [k, INTEIRAS.include?(k) ? n.round : n]
          end
          p[:venezianas] = p[:venezianas] == 1 ? 1 : 0
          p
        end

        def self.resolver(**entrada)
          v = normalizar(entrada)
          %i[abertura_vidro_esquerda abertura_vidro_direita].each do |k|
            raise ArgumentError, 'As aberturas vão de 0 a 100%.' unless v[k].between?(0, 100)
          end
          janela = JF.resolver(
            largura: v[:largura], altura: v[:altura], profundidade: v[:profundidade],
            venezianas: v[:venezianas], madeira: v[:madeira], guarnicao_larg: v[:guarnicao_larg],
            moldura: v[:moldura], moldura_larg: v[:moldura_larg], abertura_esquerda: v[:abertura_esquerda],
            abertura_direita: v[:abertura_direita], pingadeira: 0, balcao: 1, folhas_correr: 2
          )
        rescue ArgumentError => e
          # O plano da janela mede a profundidade com as folhas de correr,
          # que aqui não existem — a mensagem certa é a da pantográfica.
          raise unless e.message.start_with?('Profundidade')

          raise ArgumentError, "Profundidade pequena demais para a pantográfica#{v[:venezianas] == 1 ? ' com venezianas' : ''} (mínimo #{v[:venezianas] == 1 ? '14,5' : '7'} cm)."
        else
          jv = janela[:valores]
          sanfona = folhas_vidro(v, jv)
          valores = jv.merge(v).merge(sanfona[:valores])
          { valores: valores, caixaria: janela[:caixaria], trilhos: {}, guarnicoes: janela[:guarnicoes],
            molduras: janela[:molduras], batentes: janela[:batentes].merge(sanfona[:batentes]),
            venezianas: janela[:venezianas], vidros: sanfona[:lados], folha_vidro: sanfona[:folha] }
        end

        # Folhas de vidro no referencial "de dentro" (y' = −y: 0 na face
        # interna, crescendo para fora), depois espelhadas.
        def self.folhas_vidro(v, jv)
          l = v[:largura]; h = v[:altura]; p = v[:profundidade]; e = jv[:caixaria]
          g = C[:folga]; r = C[:raio]; ch = C[:chapa]; es = C[:esp_chapa]; ev = C[:esp]
          li = l - 2 * e
          # A ponta livre da folha de dentro avança no começo do giro
          # (sobrecurso): a folga central compensa, como nas venezianas.
          fc = g
          wv = nil
          8.times do
            wv = (li - 4 * g - fc) / 4
            fc_novo = g + 2 * JF.sobrecurso(wv, ev, r, g)
            break if (fc_novo - fc).abs < 1e-4

            fc = fc_novo
          end
          z0 = e + C[:folga_baixo]
          hv = h - e - C[:folga_cima] - z0
          zt = v[:travessa] - z0
          validar(v, wv, hv, zt, jv, p)

          y0 = C[:recuo]; y1 = y0 + ev # y' da folha
          x = ->(i) { e + g + i * (wv + g) + (i >= 2 ? fc - g : 0) }
          n_dob = hv > 150 ? 3 : 2
          zs = (0...n_dob).map { |m| z0 + C[:dob_margem] + C[:dob_altura] / 2 + m * (hv - 2 * C[:dob_margem] - C[:dob_altura]) / (n_dob - 1) }
          faixa = ->(zc) { [zc - C[:dob_altura] / 2, zc + C[:dob_altura] / 2] }
          espelho_y = ->(a, b) { [-b, -a] }
          cx = ->(xx, yy, zz) { { x: xx.map(&:to_f), y: espelho_y.(*yy).map(&:to_f), z: zz.map(&:to_f), chanfro: 0.0 } }
          cil = ->(cx_, cy_, zz) { { tipo: :cilindro, centro: [cx_.to_f, -cy_.to_f], raio: r, z: zz.map(&:to_f) } }

          lado = lambda do |nome, externa, interna, sinal, abertura|
            ang = abertura / 100.0 * 90
            eixo_caixaria_x = sinal.negative? ? e + g : l - e - g
            eixo_meio_x = sinal.negative? ? x.(interna) - g / 2 : x.(externa) - g / 2
            fixas = []; da_externa = []; da_interna = []
            zs.each do |zc|
              zz = faixa.(zc)
              fixas << cil.(eixo_caixaria_x, y0 - r, zz)
              fixas << (sinal.negative? ? cx.([e, e + es], [y0 - r - ch, y0 - r], zz) : cx.([l - e - es, l - e], [y0 - r - ch, y0 - r], zz))
              da_externa << (sinal.negative? ? cx.([eixo_caixaria_x + r, eixo_caixaria_x + r + ch], [y0 - es, y0], zz) : cx.([eixo_caixaria_x - r - ch, eixo_caixaria_x - r], [y0 - es, y0], zz))
              da_externa << cil.(eixo_meio_x, y1 + r, zz)
              ext_, int_ = sinal.negative? ? [[eixo_meio_x - g / 2 - ch, eixo_meio_x - g / 2], [eixo_meio_x + g / 2, eixo_meio_x + g / 2 + ch]] : [[eixo_meio_x + g / 2, eixo_meio_x + g / 2 + ch], [eixo_meio_x - g / 2 - ch, eixo_meio_x - g / 2]]
              da_externa << cx.(ext_, [y1, y1 + es], zz)
              da_interna << cx.(int_, [y1, y1 + es], zz)
            end
            xc = sinal.negative? ? x.(interna) + wv - C[:quadro] / 2 : x.(interna) + C[:quadro] / 2
            puxador = cx.([xc - C[:puxador_larg] / 2, xc + C[:puxador_larg] / 2], [y0 - C[:puxador_prof], y0],
                          [v[:travessa] + 4, v[:travessa] + 4 + C[:puxador_alt]])
            # Espelhado em y: o giro troca de sentido.
            {
              nome: nome,
              externa: { origem: [x.(externa), -y1, z0], eixo: [eixo_caixaria_x, -(y0 - r)], angulo: -sinal * ang, dobradicas: da_externa, extras: {} },
              interna: { origem: [x.(interna), -y1, z0], eixo: [eixo_meio_x, -(y1 + r)], angulo: sinal * 2 * ang, dobradicas: da_interna, extras: { 'Puxador' => puxador } },
              dobradicas_fixas: fixas
            }
          end

          # Batentes onde as folhas de vidro encostam ao fechar (do lado de
          # fora delas), nas laterais.
          yb = [y1 + C[:batente_folga], y1 + C[:batente_folga] + C[:batente_prof]]
          zb = [z0, z0 + hv]
          batentes = {
            'Batente do vidro esquerdo' => cx.([e, e + C[:batente_larg]], yb, zb),
            'Batente do vidro direito' => cx.([l - e - C[:batente_larg], l - e], yb, zb)
          }

          q = C[:quadro]; qb = C[:quadro_baixo]; qt = C[:travessa]
          # Folha no próprio referencial (x 0..wv, y 0..ev); a instância vai em
          # y = −y1 (face de fora da folha).
          c = ->(xx, yy, zz) { { x: xx.map(&:to_f), y: yy.map(&:to_f), z: zz.map(&:to_f) } }
          ym = ev / 2
          pecas = {
            'Montante esquerdo' => c.([0, q], [0, ev], [0, hv]),
            'Montante direito' => c.([wv - q, wv], [0, ev], [0, hv]),
            'Travessa inferior' => c.([q, wv - q], [0, ev], [0, qb]),
            'Travessa superior' => c.([q, wv - q], [0, ev], [hv - q, hv]),
            'Travessa do meio' => c.([q, wv - q], [0, ev], [zt - qt / 2, zt + qt / 2])
          }
          vidros = {
            'Vidro baixo' => c.([q, wv - q], [ym - C[:vidro] / 2, ym + C[:vidro] / 2], [qb, zt - qt / 2]).merge(chanfro: 0.0),
            'Vidro cima' => c.([q, wv - q], [ym - C[:vidro] / 2, ym + C[:vidro] / 2], [zt + qt / 2, hv - q]).merge(chanfro: 0.0)
          }
          folha = {
            chave: format('vidro_sanfona|v1|t%d|%.3f|%.3f|%.3f', v[:madeira], wv, hv, zt),
            nome: "Folha de vidro #{JF.num(wv)}x#{JF.num(hv)} cm", pecas: pecas, vidros: vidros
          }
          {
            valores: { vidro_largura: wv, vidro_altura: hv, vidro_z0: z0, folga_central_vidro: fc, vidro_y: [-y1, -y0] },
            batentes: batentes, folha: folha,
            lados: [
              lado.('Vidro esquerdo', 0, 1, -1, v[:abertura_vidro_esquerda]),
              lado.('Vidro direito', 3, 2, 1, v[:abertura_vidro_direita])
            ]
          }
        end

        def self.validar(v, wv, hv, zt, jv, p)
          erro = ->(msg) { raise ArgumentError, msg }
          erro.('Largura pequena demais para 4 folhas de vidro.') unless wv >= 2 * C[:quadro] + 10
          zmin = C[:quadro_baixo] + C[:travessa] / 2 + 20
          zmax = hv - C[:quadro] - C[:travessa] / 2 - 20
          erro.("A travessa do vidro (do piso) vai de #{JF.num((zmin + jv[:caixaria] + C[:folga_baixo]).ceil)} a #{JF.num((zmax + jv[:caixaria] + C[:folga_baixo]).floor)} cm.") unless zt.between?(zmin, zmax)
          # Vidro + batente por dentro; venezianas (com batentes) por fora.
          fundo_vidro = C[:recuo] + C[:esp] + C[:batente_folga] + C[:batente_prof]
          fundo_venez = v[:venezianas] == 1 ? jv[:recuo_venez] + jv[:esp_venez] + jv[:batente_folga] + jv[:batente_prof] : 0.0
          minimo = fundo_vidro + fundo_venez + 0.5
          erro.("Profundidade pequena demais (mínimo #{JF.num(minimo.ceil)} cm).") unless p >= minimo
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
