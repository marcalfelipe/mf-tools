# Portinhola de alumínio (alçapão da caixa d'água): plano das peças em cm,
# Ruby puro (sem Sketchup::*), testável fora do SketchUp.
#
# Convenção da biblioteca Doplan (não mudar — o pipeline 3D depende dela):
# plano do vão na face EXTERNA da parede (y = 0), y POSITIVO para DENTRO,
# z para cima, x para a DIREITA de quem olha de fora; origem no canto
# inferior esquerdo do OSSO. Osso = vão + 2 × marco. A ferragem sai da face
# externa (y negativo, até 1,8).
#
# Referência: F:\Doplan Planejamentos\Autocad\Biblioteca\assets\esquadrias\
# sketchup\fonte\gerar_portinhola_aluminio.rb (peça 60x60 pronta).

module MF
  module JanelaParametrica
    module Portinhola
      module Formulas
        # largura/altura = VÃO livre (o osso é vão + 8).
        PADRAO = {
          largura: 60.0, altura: 60.0, profundidade: 15.0,
          palhetas: 8, dobradica: 1, cor: 1
        }.freeze
        INTEIRAS = %i[palhetas dobradica cor].freeze

        # cor => [nome, material, rgb]
        CORES = {
          1 => ['Alumínio branco', 'aluminio_branco', [242, 242, 242]],
          2 => ['Alumínio preto', 'aluminio_preto', [38, 38, 42]]
        }.freeze
        FERRAGEM = ['metal_ferragem', [140, 140, 148]].freeze

        MARCO = 4.0            # face do marco em volta do vão
        FOLHA_Y = [0.6, 4.2].freeze # folha rente à face externa do marco
        FOLGA = 0.5            # entre a folha e o marco
        QUADRO = 4.0           # face do quadro da folha
        ESP_PALHETA = 0.5
        SOBREPOSICAO = 0.35    # palhetas se sobrepõem na vista de frente
        DOBRADICA_DO_OSSO = 12.0 # centro da dobradiça a 12 da base/topo do osso

        LIMITES = {
          largura: [30.0, 150.0], altura: [30.0, 150.0],
          profundidade: [5.0, 80.0], palhetas: [3, 20]
        }.freeze

        def self.normalizar(p)
          p = p.to_h { |k, v| [k, INTEIRAS.include?(k) ? v.to_f.round : v.to_f] }
          p[:dobradica] = p[:dobradica] == 2 ? 2 : 1
          p[:cor] = CORES.key?(p[:cor]) ? p[:cor] : PADRAO[:cor]
          p
        end

        def self.validar(v)
          LIMITES.each do |k, (min, max)|
            next if v[k].between?(min, max)

            rotulo = { largura: 'A largura do vão', altura: 'A altura do vão', profundidade: 'A profundidade (parede)', palhetas: 'O número de palhetas' }[k]
            unidade = k == :palhetas ? '' : ' cm'
            raise ArgumentError, "#{rotulo} vai de #{num(min)} a #{num(max)}#{unidade}."
          end
        end

        # Devolve { valores:, pecas: [[nome, caixa, papel]] } — papel :cor
        # (marco, quadro, palhetas) ou :ferragem. Caixas no formato da
        # Geometria da janela (x/y/z ou prisma_yz / cilindro).
        def self.resolver(**entrada)
          v = normalizar(PADRAO.merge(entrada.select { |k, _| PADRAO.key?(k) }))
          validar(v)
          ox = v[:largura] + 2 * MARCO
          oz = v[:altura] + 2 * MARCO
          prof = v[:profundidade]
          pecas = []
          caixa = ->(x, y, z) { { x: x, y: y, z: z, chanfro: 0 } }

          # Marco: 4 barras de MARCO de face pela profundidade da parede.
          pecas << ['Marco baixo', caixa.([0, ox], [0, prof], [0, MARCO]), :cor]
          pecas << ['Marco alto', caixa.([0, ox], [0, prof], [oz - MARCO, oz]), :cor]
          pecas << ['Marco esquerdo', caixa.([0, MARCO], [0, prof], [MARCO, oz - MARCO]), :cor]
          pecas << ['Marco direito', caixa.([ox - MARCO, ox], [0, prof], [MARCO, oz - MARCO]), :cor]

          # Folha: quadro com folga do marco; veneziana fixa dentro.
          fx0, fx1 = MARCO + FOLGA, ox - MARCO - FOLGA
          fz0, fz1 = MARCO + FOLGA, oz - MARCO - FOLGA
          fy = FOLHA_Y
          pecas << ['Quadro baixo', caixa.([fx0, fx1], fy, [fz0, fz0 + QUADRO]), :cor]
          pecas << ['Quadro alto', caixa.([fx0, fx1], fy, [fz1 - QUADRO, fz1]), :cor]
          pecas << ['Quadro esquerdo', caixa.([fx0, fx0 + QUADRO], fy, [fz0 + QUADRO, fz1 - QUADRO]), :cor]
          pecas << ['Quadro direito', caixa.([fx1 - QUADRO, fx1], fy, [fz0 + QUADRO, fz1 - QUADRO]), :cor]

          ix0, ix1 = fx0 + QUADRO, fx1 - QUADRO
          iz0, iz1 = fz0 + QUADRO, fz1 - QUADRO
          passo = (iz1 - iz0) / v[:palhetas]
          ya, yb = fy[0] + 0.3, fy[1] - 0.3
          v[:palhetas].times do |i|
            # Borda de baixo para FORA, de cima para DENTRO: a água escorre para fora.
            za = iz0 + i * passo
            zb = za + passo + SOBREPOSICAO - ESP_PALHETA
            pontos = [[ya, za], [yb, zb], [yb, zb + ESP_PALHETA], [ya, za + ESP_PALHETA]]
            pecas << ["Palheta #{i + 1}", { tipo: :prisma_yz, x: [ix0, ix1], pontos: pontos }, :cor]
          end

          # Ferragem: 2 dobradiças aparentes num lado, fecho no outro a meia altura.
          esquerda = v[:dobradica] == 1
          espelho = ->(a, b) { esquerda ? [a, b] : [(ox - b).round(4), (ox - a).round(4)] }
          [DOBRADICA_DO_OSSO, oz - DOBRADICA_DO_OSSO].each_with_index do |zc, i|
            pecas << ["Dobradiça #{i + 1} (placa)", caixa.(espelho.(1.5, 7.0), [-0.7, 0.0], [zc - 3.5, zc + 3.5]), :ferragem]
            px = esquerda ? 4.25 : ox - 4.25
            pecas << ["Dobradiça #{i + 1} (pino)", { tipo: :cilindro, centro: [px, -1.1], raio: 0.7, z: [zc - 3.5, zc + 3.5] }, :ferragem]
          end
          zm = oz / 2.0
          pecas << ['Fecho (base)', caixa.(espelho.(ox - 7.0, ox - 1.5), [-0.6, 0.0], [zm - 6.0, zm + 6.0]), :ferragem]
          pecas << ['Fecho (alavanca)', caixa.(espelho.(ox - 5.2, ox - 3.3), [-1.8, -0.6], [zm - 3.0, zm + 3.0]), :ferragem]

          { valores: v.merge(osso_largura: ox, osso_altura: oz), pecas: pecas }
        end

        def self.parametros(valores)
          PADRAO.keys.to_h { |k| [k, INTEIRAS.include?(k) ? valores[k].to_i : valores[k].to_f] }
        end

        # Escala do SketchUp: a caixa que o usuário estica é o OSSO.
        def self.medidas_escaladas(params, escalas)
          {
            largura: ((params[:largura] + 2 * MARCO) * escalas[0] - 2 * MARCO).round(4),
            profundidade: (params[:profundidade] * escalas[1]).round(4),
            altura: ((params[:altura] + 2 * MARCO) * escalas[2] - 2 * MARCO).round(4)
          }
        end

        def self.num(valor)
          v = valor.to_f.round(1)
          v == v.round ? v.round.to_s : v.to_s
        end
      end
    end
  end
end
