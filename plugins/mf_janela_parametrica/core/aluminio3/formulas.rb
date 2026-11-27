# Porta-balcão de alumínio de correr, 3 folhas (linha comum de mercado):
# 1 folha de VIDRO FIXA + 1 de VIDRO MÓVEL + 1 de VENEZIANA MÓVEL, cada uma
# no seu trilho. Fechada: metade do vão com o vidro fixo; a outra metade com
# a veneziana (trilho de fora) e o vidro móvel (trilho do meio). Aberta: as
# duas móveis correm por cima da fixa. Travessa no meio das folhas.
#
# Ruby puro, em cm. Mesma convenção da janela: x para a direita de quem olha
# de fora (0..L), y da face externa (−P) à interna (0), z do piso (0..H);
# origem no canto inferior esquerdo, na face interna. O marco de alumínio
# (profundidade fixa) fica no meio da parede.

module MF
  module JanelaParametrica
    module Aluminio3
      module Formulas
        PADRAO = {
          largura: 160.0, altura: 215.0, profundidade: 15.0,
          cor: 2, fixa: 1, travessa: 100.0, abertura: 0.0
        }.freeze
        INTEIRAS = %i[cor fixa].freeze

        # cor => [nome, material, rgb] (mesmos materiais da portinhola).
        CORES = {
          1 => ['Alumínio branco', 'aluminio_branco', [242, 242, 242]],
          2 => ['Alumínio preto', 'aluminio_preto', [38, 38, 42]]
        }.freeze

        MARCO = 4.0          # face do marco
        MARCO_PROF = 10.0    # profundidade do marco (3 trilhos)
        ESP_FOLHA = 2.6
        PASSO_TRILHO = 3.2   # centro a centro entre trilhos
        PERFIL = 5.0         # montantes e travessas das folhas
        PERFIL_BAIXO = 7.0   # travessa inferior (porta)
        SOBREPOSICAO = PERFIL # folha móvel fechada cobre o montante da fixa
        FOLGA = 0.5
        ESP_VIDRO = 0.6
        TRILHO_ALT = 1.0
        PALHETA = { larg: 2.2, esp: 0.25, ang: 50.0, passo: 1.5 }.freeze
        SOLEIRA = 1.0        # soleira rente ao piso

        LIMITES = {
          largura: [100.0, 300.0], altura: [180.0, 260.0],
          profundidade: [9.0, 40.0], abertura: [0.0, 100.0]
        }.freeze

        def self.normalizar(p)
          p = p.to_h { |k, v| [k, INTEIRAS.include?(k) ? v.to_f.round : v.to_f] }
          p[:cor] = CORES.key?(p[:cor]) ? p[:cor] : PADRAO[:cor]
          p[:fixa] = p[:fixa] == 2 ? 2 : 1
          p
        end

        def self.validar(v, z0, z1)
          nomes = { largura: 'A largura', altura: 'A altura', profundidade: 'A profundidade (parede)', abertura: 'A abertura' }
          LIMITES.each do |k, (min, max)|
            unidade = k == :abertura ? '%' : ' cm'
            raise ArgumentError, "#{nomes[k]} vai de #{num(min)} a #{num(max)}#{unidade}." unless v[k].between?(min, max)
          end
          tmin = z0 + PERFIL_BAIXO + 20
          tmax = z1 - PERFIL - 20
          return if v[:travessa].between?(tmin, tmax)

          raise ArgumentError, "A travessa (altura do centro, do piso) vai de #{num(tmin.ceil)} a #{num(tmax.floor)} cm."
        end

        def self.caixa(x, y, z, extra = {})
          { x: x.map(&:to_f), y: y.map(&:to_f), z: z.map(&:to_f), chanfro: 0.0 }.merge(extra)
        end

        # { valores:, marco: {nome => caixa}, folhas: [{nome, tipo, origem, pecas: {nome => [caixa, papel]}}] }
        # papel: :cor, :vidro, :ferragem. Peças das folhas em coordenadas da
        # folha (x 0..w, y 0..ESP_FOLHA, z 0..h).
        def self.resolver(**entrada)
          v = normalizar(PADRAO.merge(entrada.select { |k, _| PADRAO.key?(k) }))
          l = v[:largura]; h = v[:altura]; p = v[:profundidade]; m = MARCO
          d = [MARCO_PROF, p].min
          ym0 = -p / 2 - d / 2; ym1 = ym0 + d
          z0 = SOLEIRA + TRILHO_ALT + 0.2 # base das folhas (sobre o trilho)
          z1 = h - m - FOLGA             # topo das folhas
          validar(v, z0, z1)
          marco = {
            'Marco soleira' => caixa([0, l], [ym0, ym1], [0, SOLEIRA]),
            'Marco cabeceira' => caixa([0, l], [ym0, ym1], [h - m, h]),
            'Marco esquerdo' => caixa([0, m], [ym0, ym1], [SOLEIRA, h - m]),
            'Marco direito' => caixa([l - m, l], [ym0, ym1], [SOLEIRA, h - m])
          }
          # Trilhos: um por folha, centro em yc ± PASSO_TRILHO.
          yc = (ym0 + ym1) / 2
          trilhos_y = { 'externo' => yc - PASSO_TRILHO, 'meio' => yc, 'interno' => yc + PASSO_TRILHO }
          trilhos_y.each do |nome, y|
            marco["Trilho #{nome}"] = caixa([m, l - m], [y - 0.15, y + 0.15], [SOLEIRA, SOLEIRA + TRILHO_ALT])
          end

          li = l - 2 * m
          w = (li + SOBREPOSICAO) / 2
          hf = z1 - z0
          zt = v[:travessa] - z0 # centro da travessa na folha
          esquerda = v[:fixa] == 1
          x_fixa = esquerda ? m : l - m - w
          x_fechada = esquerda ? l - m - w : m
          curso = (li - w) * v[:abertura] / 100.0
          x_movel = esquerda ? x_fechada - curso : x_fechada + curso

          folha = lambda do |nome, tipo, x, ytrilho|
            { nome: nome, tipo: tipo, origem: [x, ytrilho - ESP_FOLHA / 2, z0], pecas: pecas_folha(tipo, w, hf, zt, esquerda) }
          end
          folhas = [
            folha.('Folha de vidro fixa', :fixa, x_fixa, trilhos_y['interno']),
            folha.('Folha de vidro móvel', :vidro, x_movel, trilhos_y['meio']),
            folha.('Folha veneziana móvel', :veneziana, x_movel, trilhos_y['externo'])
          ]
          { valores: v.merge(folha_largura: w, folha_altura: hf, marco_y: [ym0, ym1]), marco: marco, folhas: folhas }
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
          if tipo == :veneziana
            paineis.each do |lado, (za, zb)|
              palhetas(za, zb).each_with_index do |pts, i|
                pecas["Palheta #{lado} #{i + 1}"] = [{ tipo: :prisma_yz, x: [pf, w - pf], pontos: pts }, :cor]
              end
            end
          else
            ym = e / 2
            paineis.each do |lado, (za, zb)|
              pecas["Vidro #{lado}"] = [c.([pf, w - pf], [ym - ESP_VIDRO / 2, ym + ESP_VIDRO / 2], [za, zb]), :vidro]
            end
          end
          # Puxador no montante que encontra a fixa. O de dentro do vidro é
          # concha rasa (cabe na folga entre trilhos: a folha passa sobre a fixa).
          unless tipo == :fixa
            xm = fixa_esquerda ? pf / 2 : w - pf / 2
            pecas['Puxador externo'] = [c.([xm - 0.6, xm + 0.6], [-1.6, 0], [zt + 8, zt + 20]), :ferragem] if tipo == :veneziana
            pecas['Puxador interno'] = [c.([xm - 0.6, xm + 0.6], [e, e + 0.25], [zt + 8, zt + 20]), :ferragem] if tipo == :vidro
          end
          pecas
        end

        # Palhetas fixas inclinadas (borda de baixo para fora, y = 0), passo
        # constante, sobrepostas na vista de frente.
        def self.palhetas(za, zb)
          a = PALHETA[:ang] * Math::PI / 180
          dy = PALHETA[:larg] * Math.cos(a); dz = PALHETA[:larg] * Math.sin(a)
          y0 = (ESP_FOLHA - dy) / 2
          n = [((zb - za - dz) / PALHETA[:passo]).floor, 1].max
          passo = (zb - za - dz - PALHETA[:esp]) / n
          (0..n).map do |i|
            zbase = za + i * passo
            [[y0, zbase], [y0 + dy, zbase + dz], [y0 + dy, zbase + dz + PALHETA[:esp]], [y0, zbase + PALHETA[:esp]]]
          end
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
