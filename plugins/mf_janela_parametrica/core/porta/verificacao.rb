# Verificação matemática da porta (sem Sketchup::*): o sistema fecha, nada
# se sobrepõe com a porta fechada e a folha gira de 0 a 90° sem bater.
# Reaproveita os testes 2D (SAT em planta + faixa em Z) da janela.

module MF
  module JanelaParametrica
    module Porta
      module Verificacao
        JV = JanelaParametrica::Verificacao

        # Peças fixas (corpo "Marco": marco + batentes; corpo "Guarnições":
        # as réguas em meia-esquadria, cujas caixas se sobrepõem nos cantos)
        # e nós das dobradiças. Guarnição × marco é testado (só encostam).
        def self.estaticas(plano)
          id = ->(q) { q }
          lista = []
          { 'Marco' => [plano[:marco], 'Marco'], 'Batentes' => [plano[:batentes], 'Marco'],
            'Guarnições' => [plano[:guarnicoes], 'Guarnições'], 'Molduras' => [plano[:molduras] || {}, 'Molduras'] }.each do |grupo, (pecas, corpo)|
            pecas.each do |n, c|
              caixa = c[:tipo] == :prisma_xz ? JV.caixa_do_prisma(c) : c
              lista << JV.peca("#{grupo}/#{n}", corpo, caixa, id)
            end
          end
          plano[:dobradicas].each_with_index { |c, k| lista << JV.peca("Dobradiça #{k + 1}", nil, c, id) }
          lista
        end

        # Folha (envoltória) + ferragens dela, giradas `angulo` graus em torno
        # do eixo das dobradiças. `inflar`: margem em planta (certificado).
        def self.moveis(plano, angulo, inflar: 0.0)
          v = plano[:valores]; f = plano[:folha]
          o = f[:origem]
          envoltoria = { x: [o[0], o[0] + v[:folha_largura]], y: [o[1], o[1] + v[:esp_folha]], z: [o[2], o[2] + v[:folha_altura]] }
          girar = JV.girar(f[:eixo], angulo)
          specs = [['Folha', envoltoria]] + f[:ferragens].to_a
          specs.map do |n, c|
            c = JV.inflar(c, inflar) if inflar.positive?
            JV.peca("Folha/#{n}", 'Folha', c, girar)
          end
        end

        def self.colisoes(plano, angulo = nil)
          JV.colisoes_lista(estaticas(plano) + moveis(plano, angulo || plano[:folha][:angulo]))
        end

        # Certificado do giro: um ponto da folha a distância R do eixo anda
        # R·Δθ; com passo tal que R_max·Δθ ≤ d e as peças móveis infladas d/2,
        # a peça inflada numa amostra contém todas as posições até a próxima.
        # Nós de dobradiça centrados no eixo são invariantes ao giro (isentos).
        # Tolerância EPS da janela (contato < 1e-6 cm não conta).
        def self.certificado(plano, d: 0.2)
          raise ArgumentError, 'd precisa ser um número finito > 0' unless d.is_a?(Numeric) && d.finite? && d > 0

          problemas = colisoes(plano, 0).map { |p| "fechada: #{p}" }
          f = plano[:folha]
          eixo = f[:eixo]
          vertices = moveis(plano, 0).flat_map { |p| p[:poli] }
          r_max = vertices.map { |x, y| Math.hypot(x - eixo[0], y - eixo[1]) }.max
          n = ((Math::PI / 2) / (d / r_max)).ceil
          fixas = estaticas(plano)
          (0..n).each do |k|
            ang = f[:sinal] * 90.0 * k / n
            achadas = JV.pares_com_colisao(moveis(plano, ang, inflar: d / 2), fixas, eixo)
            next if achadas.empty?

            problemas << "θ=#{ang.round(3)}°: #{achadas.first}"
            break
          end
          { ok: problemas.empty?, passos: n + 1, problemas: problemas }
        end

        # "O sistema fecha": somas exatas e tudo dentro da caixa da porta
        # (alizares podem passar das faces/laterais, por definição).
        def self.fechamento(plano)
          v = plano[:valores]
          perto = ->(a, b) { (a - b).abs < 1e-6 }
          erros = []
          erros << 'vão largura' unless perto.(2 * v[:marco] + v[:vao_largura], v[:largura])
          erros << 'vão altura' unless perto.(v[:marco] + v[:vao_altura], v[:altura])
          erros << 'folha largura' unless perto.(2 * v[:folga] + v[:folha_largura], v[:vao_largura])
          erros << 'folha altura' unless perto.(v[:folga_piso] + v[:folha_altura] + v[:folga], v[:vao_altura])
          if v[:modelo] == 2
            erros << 'almofadas largura' unless perto.((v[:n_colunas] + 1) * v[:montante] + v[:n_colunas] * v[:almofada_largura], v[:folha_largura])
            erros << 'almofadas altura' unless perto.(v[:travessa_inf] + v[:n_linhas] * v[:almofada_altura] + (v[:n_linhas] - 1) * v[:travessa_meio] + v[:travessa_sup], v[:folha_altura])
          end
          erros << 'frisos' if v[:modelo] == 3 && !perto.(v[:n_frisos] * v[:friso_passo], v[:folha_altura])
          if v[:modelo] == 5
            erros << 'tábuas largura' unless perto.(2 * v[:montante_friso] + v[:tabua_comp], v[:folha_largura])
            erros << 'tábuas altura' unless perto.(v[:n_tabuas] * v[:tabua_passo], v[:folha_altura])
          end
          if v[:modelo] == 4
            erros << 'visor largura' unless perto.((v[:n_colunas] + 1) * v[:montante] + v[:n_colunas] * v[:almofada_largura], v[:folha_largura])
            # ti + almofadas de baixo + travessas entre elas + travessa do
            # visor + visor + ts = altura da folha.
            baixo = v[:n_linhas_inf] * v[:almofada_inf_altura] + (v[:n_linhas_inf] - 1) * v[:travessa_meio]
            erros << 'visor altura' unless perto.(v[:travessa_inf] + baixo + v[:travessa_meio] + v[:visor_altura] + v[:travessa_sup], v[:folha_altura])
          end
          extra = (v[:guarnicao].to_i.zero? ? 0.0 : v[:guarnicao_larg]) + (v[:moldura].to_i.zero? ? 0.0 : v[:moldura_larg])
          # Puxadores e nós de dobradiça saltam das faces da parede.
          extra_y = [v[:guarnicao].to_i.zero? ? 0.0 : v[:guarnicao_esp], v[:moldura].to_i.zero? ? 0.0 : v[:moldura_esp],
                     v[:alavanca_afast], v[:barra_afast], 2 * v[:dob_raio]].max
          pecas = estaticas(plano) + moveis(plano, 0)
          xs = pecas.flat_map { |p| p[:poli].map(&:first) }
          ys = pecas.flat_map { |p| p[:poli].map(&:last) }
          zs = pecas.flat_map { |p| p[:z] }
          erros << "X fora (#{xs.minmax.map { |x| x.round(3) }})" if xs.min < -extra - 1e-6 || xs.max > v[:largura] + extra + 1e-6
          erros << "Y fora (#{ys.minmax.map { |y| y.round(3) }})" if ys.min < -v[:profundidade] - extra_y - 1e-6 || ys.max > extra_y + 1e-6
          erros << "Z fora (#{zs.minmax.map { |z| z.round(3) }})" if zs.min < -1e-6 || zs.max > v[:altura] + extra + 1e-6
          # Folha e ferragens nunca abaixo do piso nem dentro da folga do piso.
          zf = moveis(plano, 0).flat_map { |p| p[:z] }.min
          erros << 'folha encosta no piso' unless zf >= v[:folga_piso] - 1e-6
          erros
        end
      end
    end
  end
end
