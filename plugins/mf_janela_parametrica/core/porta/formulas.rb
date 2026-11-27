# Sistema paramétrico da porta de entrada de madeira (marco + batentes +
# guarnição opcional + folha de giro com dobradiças e fechadura). Mesmo
# princípio da janela: pensado em 2D na vista frontal (X largura, Z altura,
# origem no canto inferior esquerdo, Z = 0 no piso) e depois em
# profundidade (Y: −P = face externa da parede, 0 = face interna). Tudo em cm.
# Nenhuma chamada a Sketchup::* aqui — só matemática, resolvida pelo Dentaku.
#
# Layout canônico: dobradiça à ESQUERDA, abrindo para DENTRO (+Y). Os outros
# três casos saem por espelho em X (dobradiça à direita) e/ou em Y (abrindo
# para fora); o giro da folha leva o sinal sx·sy.
#
# Por que o sistema fecha:
# - vão: e + Lv + e = L, Hv + e = H (sem travessa no piso);
# - folha: g + wf + g = Lv, fp + hf + g = Hv;
# - almofadas: 2·montante + nc·aw + (nc−1)·montante = wf,
#   ti + nl·ah + (nl−1)·tm + ts = hf;
# - frisos: nf·passo = hf exatamente.
# - giro: o canto mais distante do eixo (√(wf² + (ef+r)²)) passa a menos de
#   `folga` do batente do lado da fechadura — senão a porta não abre.

module MF
  module JanelaParametrica
    module Porta
      module Formulas
        MODELOS = {
          1 => 'Lisa', 2 => 'Almofadada', 3 => 'Frisos horizontais', 4 => 'Com visor',
          5 => 'Frisos com montantes'
        }.freeze
        PUXADORES = { 1 => 'Maçaneta', 2 => 'Barra vertical' }.freeze

        PADRAO = {
          largura: 92.0, altura: 215.0, profundidade: 14.0,
          guarnicao_larg: 7.0, dobradica: 1, sentido: 1, modelo: 2, madeira: 1, abertura: 0.0,
          puxador: 1,
          # Moldura (borda branca) só na face oposta à que a porta abre.
          moldura: 1, moldura_larg: 7.0,
          # Porta interna (1): mesma porta, pré-ajustada simples — lisa, sem
          # moldura, guarnição 5, folha 70 × 210. Muda só o padrão e o nome.
          interna: 0
        }.freeze

        PADRAO_INTERNA = {
          largura: 76.6, altura: 214.3, modelo: 1, puxador: 1, moldura: 0, moldura_larg: 7.0, guarnicao_larg: 5.0, interna: 1
        }.freeze

        INTEIRAS = %i[dobradica sentido modelo madeira puxador moldura interna].freeze

        CONSTANTES = {
          folga: 0.3, folga_piso: 1.0, esp_folha: 3.5,
          batente_larg: 1.2, batente_prof: 1.5, batente_folga: 0.15,
          # Marco fixo (não é parâmetro do painel/encaixe).
          marco: 3.0,
          guarnicao: 1, guarnicao_esp: 2.0, guarnicao_min: 5.0, guarnicao_max: 30.0,
          moldura_esp: 2.0, moldura_min: 3.0, moldura_max: 30.0,
          dob_raio: 0.6, dob_altura: 9.0, dob_margem_sup: 18.0, dob_margem_inf: 25.0,
          montante: 12.0, travessa_sup: 12.0, travessa_inf: 20.0, travessa_meio: 12.0,
          rebaixo: 1.0, almofada_borda: 4.0, almofada_relevo: 0.5,
          friso_alvo: 11.0, friso_chanfro: 0.4, folha_chanfro: 0.3,
          visor_frac: 0.38, esp_vidro: 0.6, baguete: 1.0,
          macaneta_altura: 105.0, backset: 6.0,
          espelho_larg: 4.5, espelho_sobe: 6.0, espelho_desce: 14.0, espelho_esp: 0.3,
          alavanca_comp: 12.0, alavanca_secao: 1.6, alavanca_afast: 6.0,
          # Modelo 5: montantes laterais + tábuas horizontais largas com friso.
          montante_friso: 11.0, tabua_alvo: 26.0, tabua_chanfro: 0.5,
          # Puxador de barra vertical (inox), com 2 suportes e cilindro de chave.
          barra_comp: 100.0, barra_centro: 110.0, barra_secao: 2.5, barra_afast: 6.0,
          barra_backset: 6.5, suporte_secao: 1.6, suporte_recuo: 8.0,
          cilindro_larg: 2.8, cilindro_alt: 3.6, cilindro_esp: 0.8, cilindro_altura: 100.0, cilindro_backset: 3.0
        }.freeze

        SISTEMA = {
          vao_largura: 'largura - 2 * marco',
          vao_altura: 'altura - marco',
          folha_largura: 'vao_largura - 2 * folga',
          folha_altura: 'vao_altura - folga - folga_piso',
          n_dobradicas: 'IF(folha_altura > 220, 4, 3)',
          angulo: 'abertura / 100 * 90',

          n_colunas: 'IF(folha_largura >= 70, 2, 1)',
          n_linhas: 'IF(folha_altura >= 180, 3, 2)',
          almofada_largura: '(folha_largura - 2 * montante - (n_colunas - 1) * montante) / n_colunas',
          almofada_altura: '(folha_altura - travessa_sup - travessa_inf - (n_linhas - 1) * travessa_meio) / n_linhas',

          n_frisos: 'MAX(1, ROUND(folha_altura / friso_alvo))',
          friso_passo: 'folha_altura / n_frisos',

          n_tabuas: 'MAX(1, ROUND(folha_altura / tabua_alvo))',
          tabua_passo: 'folha_altura / n_tabuas',
          tabua_comp: 'folha_largura - 2 * montante_friso',

          visor_altura: 'folha_altura * visor_frac',
          zona_inferior: 'folha_altura - travessa_sup - visor_altura - travessa_meio - travessa_inf',
          n_linhas_inf: 'IF(zona_inferior >= 90, 2, 1)',
          almofada_inf_altura: '(zona_inferior - (n_linhas_inf - 1) * travessa_meio) / n_linhas_inf',

          raio_giro: 'SQRT(folha_largura * folha_largura + (esp_folha + dob_raio) * (esp_folha + dob_raio))',
          profundidade_minima: 'esp_folha + batente_folga + batente_prof'
        }.freeze

        INDEXADAS = {
          dobradica_zc: 'folga_piso + dob_margem_inf + dob_altura / 2 + m * (folha_altura - dob_margem_inf - dob_margem_sup - dob_altura) / (n_dobradicas - 1)',
          coluna_x0: 'montante + i * (almofada_largura + montante)'
        }.freeze

        INTEIROS = %i[n_dobradicas n_colunas n_linhas n_frisos n_linhas_inf n_tabuas].freeze

        def self.resolver(**entrada)
          params = normalizar(PADRAO.merge(entrada))
          # Cache de AST compartilhado: as fórmulas são sempre os mesmos textos.
          @cache_ast ||= {}
          calc = Dentaku::Calculator.new(cache_ast: true, cache_dependency_order: true, ast_cache: @cache_ast)
          base = CONSTANTES.merge(params.transform_values(&:to_f))
          calc.store(base)
          valores = calc.solve!(SISTEMA).transform_keys(&:to_sym).transform_values(&:to_f)
          INTEIROS.each { |k| valores[k] = valores[k].round }
          v = base.merge(valores).merge(params)
          validar(v)
          montar(calc, v)
        end

        def self.normalizar(p)
          p.each do |k, v|
            raise ArgumentError, "Valor inválido em #{k}." unless v.is_a?(Numeric) && v.to_f.finite?
          end
          p = p.to_h { |k, v| [k, INTEIRAS.include?(k) ? v.round : v.to_f] }
          p[:moldura] = JanelaParametrica::Formulas::ACABAMENTOS_MOLDURA.key?(p[:moldura]) ? p[:moldura] : PADRAO[:moldura]
          p[:dobradica] = p[:dobradica] == 2 ? 2 : 1
          p[:sentido] = p[:sentido] == 2 ? 2 : 1
          p[:modelo] = p[:modelo].clamp(1, MODELOS.size)
          p[:puxador] = p[:puxador] == 2 ? 2 : 1
          p[:interna] = p[:interna] == 1 ? 1 : 0
          p[:madeira] = p[:madeira].clamp(1, JanelaParametrica::Formulas::TONS_MADEIRA.size)
          p
        end

        # Só os parâmetros do usuário (o que vai para atributos/painel).
        def self.parametros(valores)
          PADRAO.keys.to_h { |k| [k, INTEIRAS.include?(k) ? valores[k].to_i : valores[k].to_f] }
        end

        def self.validar(v)
          erro = ->(msg) { raise ArgumentError, msg }
          erro.('A espessura do marco precisa ser positiva.') unless v[:marco] > 0
          erro.('A abertura vai de 0 a 100%.') unless v[:abertura].between?(0, 100)
          JanelaParametrica::Formulas.validar_acabamentos(v, erro)
          erro.('Folha estreita demais (mínimo 40 cm de folha).') unless v[:folha_largura] >= 40
          erro.('Folha larga demais (máximo 130 cm).') unless v[:folha_largura] <= 130
          erro.('Folha baixa demais (mínimo 150 cm).') unless v[:folha_altura] >= 150
          erro.('Folha alta demais (máximo 300 cm).') unless v[:folha_altura] <= 300
          erro.("Profundidade pequena demais (mínimo #{v[:profundidade_minima].round(2)} cm).") unless v[:profundidade] >= v[:profundidade_minima]
          # O canto da folha mais longe do eixo varre um raio maior que a
          # largura dela; precisa caber na folga do lado da fechadura.
          erro.('A folha não teria folga para girar — aumente a largura.') unless v[:raio_giro] < v[:folha_largura] + v[:folga] - 0.05
          case v[:modelo]
          when 2
            erro.('Folha pequena demais para almofadas.') unless v[:almofada_largura] >= 10 && v[:almofada_altura] >= 15
          when 4
            erro.('Folha pequena demais para visor + almofadas.') unless v[:zona_inferior] >= 30 && v[:almofada_largura] >= 10
          when 5
            erro.('Folha estreita demais para montantes + tábuas.') unless v[:tabua_comp] >= 20
          end
          if v[:puxador] == 2
            meia = v[:barra_comp] / 2
            erro.('A barra do puxador não cabe na altura da folha.') unless v[:barra_centro] - meia >= v[:folga_piso] + 5 &&
                                                                              v[:barra_centro] + meia <= v[:folga_piso] + v[:folha_altura] - 5
          end
        end

        def self.ind(calc, v, nome, indices)
          calc.evaluate!(INDEXADAS.fetch(nome), v.merge(indices)).to_f
        end

        def self.caixa(x, y, z, extra = {})
          { x: x.map(&:to_f).minmax, y: y.map(&:to_f).minmax, z: z.map(&:to_f).minmax }.merge(extra)
        end

        # Monta as peças a partir dos valores resolvidos. Peças fixas e
        # ferragens da folha em coordenadas do mundo (com espelho); peças da
        # folha em coordenadas locais dela ([0, wf] × [0, ef] × [0, hf]).
        def self.montar(calc, v)
          l = v[:largura]; h = v[:altura]; p = v[:profundidade]; e = v[:marco]
          g = v[:folga]; r = v[:dob_raio]; ef = v[:esp_folha]
          wf = v[:folha_largura]; hf = v[:folha_altura]; fp = v[:folga_piso]
          esquerda = v[:dobradica] == 1
          dentro = v[:sentido] == 1

          # Espelhos: o desenho é feito no caso canônico e refletido aqui.
          mx = ->(x0, x1) { esquerda ? [x0, x1] : [l - x1, l - x0] }
          my = ->(y0, y1) { dentro ? [y0, y1] : [-p - y1, -p - y0] }
          c = ->(xr, yr, zr, extra = {}) { caixa(mx.(*xr), my.(*yr), zr, extra) }

          marco = {
            'Marco esquerdo' => c.([0, e], [-p, 0], [0, h - e]),
            'Marco direito' => c.([l - e, l], [-p, 0], [0, h - e]),
            'Marco superior' => c.([0, l], [-p, 0], [h - e, h])
          }

          # Folha rente à face do lado para onde abre; o nó da dobradiça fica
          # saltado (centro a r da face), como numa porta real — a guarnição
          # fica do lado de fora do marco (x ≤ 0), longe do nó.
          y_int = 0.0
          y_ext = y_int - ef
          yb = [y_ext - v[:batente_folga] - v[:batente_prof], y_ext - v[:batente_folga]]
          bl = v[:batente_larg]
          batentes = {
            'Batente esquerdo' => c.([e, e + bl], yb, [0, h - e - bl]),
            'Batente direito' => c.([l - e - bl, l - e], yb, [0, h - e - bl]),
            'Batente superior' => c.([e, l - e], yb, [h - e - bl, h - e])
          }

          # Guarnição: mesma regra da janela (encostada por fora do marco,
          # saltando `guarnicao_esp` das faces), nas laterais e em cima.
          guarnicoes = v[:guarnicao].zero? ? {} : JanelaParametrica::Formulas.guarnicoes(l, h, p, v[:guarnicao_larg], v[:guarnicao_esp], base: false)
          # Moldura na face OPOSTA à que a porta abre (abre para dentro →
          # moldura do lado de fora; abre para fora → do lado de dentro).
          molduras =
            if v[:moldura].zero?
              {}
            else
              me = v[:moldura_esp]
              y, face = dentro ? [[-p - me, -p], 'externa'] : [[0.0, me], 'interna']
              JanelaParametrica::Formulas.molduras(l, h, v[:guarnicao].zero? ? 0.0 : v[:guarnicao_larg], v[:moldura_larg], y, face, base: false)
            end

          # Eixo das dobradiças (centro do nó) e sinal do giro.
          eixo = [esquerda ? e + g : l - e - g, dentro ? r : -p - r]
          sinal = (esquerda ? 1 : -1) * (dentro ? 1 : -1)
          dobradicas = (0...v[:n_dobradicas]).map do |m|
            zc = ind(calc, v, :dobradica_zc, m: m)
            { tipo: :cilindro, centro: eixo, raio: r, z: [zc - v[:dob_altura] / 2, zc + v[:dob_altura] / 2] }
          end

          # Fechadura (lado oposto à dobradiça): espelhos e alavancas dos
          # dois lados; a alavanca aponta para o lado da dobradiça.
          xf = l - e - g; xc = xf - v[:backset]; zc = v[:macaneta_altura]
          s = v[:alavanca_secao]; es = v[:espelho_esp]; af = v[:alavanca_afast]; el = v[:espelho_larg] / 2
          ze = [zc - v[:espelho_desce], zc + v[:espelho_sobe]]
          za = [zc - s / 2, zc + s / 2]
          ferragens =
            if v[:puxador] == 2
              # Barra vertical de inox dos dois lados (fixação passante), presa
              # por 2 suportes, e cilindro de chave entre a barra e a borda.
              inox = { material: :inox }
              xb = xf - v[:barra_backset]; bs = v[:barra_secao] / 2; ss = v[:suporte_secao] / 2
              ba = v[:barra_afast]; zb = [v[:barra_centro] - v[:barra_comp] / 2, v[:barra_centro] + v[:barra_comp] / 2]
              zs = [zb[0] + v[:suporte_recuo], zb[1] - v[:suporte_recuo]]
              xk = xf - v[:cilindro_backset]; zk = v[:cilindro_altura]
              kz = [zk - v[:cilindro_alt] / 2, zk + v[:cilindro_alt] / 2]; kx = [xk - v[:cilindro_larg] / 2, xk + v[:cilindro_larg] / 2]
              lista = {}
              { 'externa' => [y_ext, -1], 'interna' => [y_int, 1] }.each do |lado, (face, dir)|
                yr = ->(a, b) { [face + dir * a, face + dir * b] }
                lista["Barra do puxador #{lado}"] = c.([xb - bs, xb + bs], yr.(ba - 2 * bs, ba), zb, inox)
                zs.each_with_index do |z, k|
                  lista["Suporte #{k + 1} do puxador #{lado}"] = c.([xb - ss, xb + ss], yr.(0, ba - 2 * bs), [z - ss, z + ss], inox)
                end
                lista["Cilindro da fechadura #{lado}"] = c.(kx, yr.(0, v[:cilindro_esp]), kz, inox)
              end
              lista
            else
              {
                'Espelho interno' => c.([xc - el, xc + el], [y_int, y_int + es], ze),
                'Haste interna' => c.([xc - s / 2, xc + s / 2], [y_int + es, y_int + af], za),
                'Alavanca interna' => c.([xc - v[:alavanca_comp], xc + s / 2], [y_int + af - s, y_int + af], za),
                'Espelho externo' => c.([xc - el, xc + el], [y_ext - es, y_ext], ze),
                'Haste externa' => c.([xc - s / 2, xc + s / 2], [y_ext - af, y_ext - es], za),
                'Alavanca externa' => c.([xc - v[:alavanca_comp], xc + s / 2], [y_ext - af, y_ext - af + s], za)
              }
            end

          origem_folha = [mx.(e + g, e + g + wf).min, my.(y_ext, y_int).min, fp]

          # Os nomes foram dados no caso canônico; depois do espelho, o
          # "esquerdo" pode estar à direita e o "interno" do lado de fora —
          # renomeia pela posição real (listas e quantitativos usam o nome).
          trocas = {}
          trocas.merge!('esquerdo' => 'direito', 'direito' => 'esquerdo') unless esquerda
          trocas.merge!('interno' => 'externo', 'externo' => 'interno', 'interna' => 'externa', 'externa' => 'interna') unless dentro
          renomear = lambda do |pecas|
            return pecas if trocas.empty?

            pecas.transform_keys { |n| n.gsub(/\b(#{trocas.keys.join('|')})\b/) { trocas[Regexp.last_match(1)] } }
          end
          marco = renomear.(marco)
          batentes = renomear.(batentes)
          ferragens = renomear.(ferragens)

          {
            valores: v,
            marco: marco, batentes: batentes, guarnicoes: guarnicoes, molduras: molduras, dobradicas: dobradicas,
            folha: {
              definicao: folha(calc, v),
              origem: origem_folha, eixo: eixo, angulo: sinal * v[:angulo], sinal: sinal,
              ferragens: ferragens
            }
          }
        end

        # Peças da folha, em coordenadas locais; a "chave" identifica a
        # definição reaproveitável (mesmo modelo/medidas/tom → mesma folha).
        def self.folha(calc, v)
          wf = v[:folha_largura]; hf = v[:folha_altura]; ef = v[:esp_folha]
          pecas = {}
          vidros = {}
          case v[:modelo]
          when 1
            pecas['Folha lisa'] = caixa([0, wf], [0, ef], [0, hf], chanfro: v[:folha_chanfro])
          when 5
            # Montantes inteiros nas laterais; tábuas largas entre eles, com
            # chanfro maior nas arestas longas — o "V" entre duas vizinhas é o
            # friso horizontal (como nas portas pivotantes/lambri).
            mf = v[:montante_friso]
            pecas['Montante esquerdo'] = caixa([0, mf], [0, ef], [0, hf])
            pecas['Montante direito'] = caixa([wf - mf, wf], [0, ef], [0, hf])
            v[:n_tabuas].times do |k|
              pecas["Tábua #{k + 1}"] = caixa([mf, wf - mf], [0, ef], [k * v[:tabua_passo], (k + 1) * v[:tabua_passo]], chanfro: v[:tabua_chanfro])
            end
          when 3
            v[:n_frisos].times do |k|
              pecas["Tábua #{k + 1}"] = caixa([0, wf], [0, ef], [k * v[:friso_passo], (k + 1) * v[:friso_passo]], chanfro: v[:friso_chanfro])
            end
          else
            mo = v[:montante]; ts = v[:travessa_sup]; ti = v[:travessa_inf]
            pecas['Montante esquerdo'] = caixa([0, mo], [0, ef], [0, hf])
            pecas['Montante direito'] = caixa([wf - mo, wf], [0, ef], [0, hf])
            pecas['Travessa superior'] = caixa([mo, wf - mo], [0, ef], [hf - ts, hf])
            pecas['Travessa inferior'] = caixa([mo, wf - mo], [0, ef], [0, ti])
            if v[:modelo] == 2
              grade(calc, v, pecas, ti, v[:n_linhas], v[:almofada_altura])
            else
              vh = v[:visor_altura]; tm = v[:travessa_meio]
              z_visor = hf - ts - vh
              pecas['Travessa do visor'] = caixa([mo, wf - mo], [0, ef], [z_visor - tm, z_visor])
              grade(calc, v, pecas, ti, v[:n_linhas_inf], v[:almofada_inf_altura])
              gy = [ef / 2 - v[:esp_vidro] / 2, ef / 2 + v[:esp_vidro] / 2]
              vidros['Vidro do visor'] = caixa([mo, wf - mo], gy, [z_visor, hf - ts], chanfro: 0.0)
              bq = v[:baguete]
              { 'frente' => [gy[1], gy[1] + bq], 'trás' => [gy[0] - bq, gy[0]] }.each do |lado, y|
                pecas["Baguete inferior #{lado}"] = caixa([mo, wf - mo], y, [z_visor, z_visor + bq])
                pecas["Baguete superior #{lado}"] = caixa([mo, wf - mo], y, [hf - ts - bq, hf - ts])
                pecas["Baguete esquerdo #{lado}"] = caixa([mo, mo + bq], y, [z_visor + bq, hf - ts - bq])
                pecas["Baguete direito #{lado}"] = caixa([wf - mo - bq, wf - mo], y, [z_visor + bq, hf - ts - bq])
              end
            end
          end
          {
            chave: format('porta|v2|t%d|m%d|%.3f|%.3f|%.3f', v[:madeira], v[:modelo], wf, hf, ef),
            nome: "Folha #{MODELOS[v[:modelo]].downcase} #{num(wf)}x#{num(hf)} cm",
            pecas: pecas, vidros: vidros
          }
        end

        # Almofadas em grade entre os montantes, a partir de z0: colunas
        # separadas por montantes intermediários, linhas por travessas
        # (em trechos, por coluna, sem sobrepor os montantes).
        def self.grade(calc, v, pecas, z0, n_linhas, ah)
          ef = v[:esp_folha]; mo = v[:montante]; tm = v[:travessa_meio]
          aw = v[:almofada_largura]; re = v[:rebaixo]; ab = v[:almofada_borda]; rel = v[:almofada_relevo]
          z1 = z0 + n_linhas * ah + (n_linhas - 1) * tm
          (1...v[:n_colunas]).each do |i|
            x = mo + i * aw + (i - 1) * mo
            pecas["Montante central #{i}"] = caixa([x, x + mo], [0, ef], [z0, z1])
          end
          v[:n_colunas].times do |i|
            x0 = ind(calc, v, :coluna_x0, i: i)
            n_linhas.times do |j|
              az = z0 + j * (ah + tm)
              if j.positive?
                pecas["Travessa #{j} coluna #{i + 1}"] = caixa([x0, x0 + aw], [0, ef], [az - tm, az])
              end
              # Almofada: chapa rebaixada dos dois lados + campo central em
              # relevo (dois degraus, como almofada torneada).
              pecas["Almofada #{j + 1}.#{i + 1}"] = caixa([x0, x0 + aw], [re, ef - re], [az, az + ah])
              pecas["Almofada #{j + 1}.#{i + 1} relevo"] = caixa([x0 + ab, x0 + aw - ab], [re - rel, ef - re + rel], [az + ab, az + ah - ab])
            end
          end
        end

        def self.num(valor)
          v = valor.to_f.round(1)
          v == v.round ? v.round.to_s : v.to_s
        end
      end
    end
  end
end
