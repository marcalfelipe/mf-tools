# Verificação geométrica do plano (Formulas.resolver), sem SketchUp: põe
# todas as peças na posição do mundo da janela (aplicando a abertura das
# venezianas) e procura interpenetrações. Como toda rotação é em torno do
# eixo vertical, cada peça vira um polígono em planta (XY) + faixa de Z;
# duas peças colidem se as faixas Z se sobrepõem E os polígonos se cruzam
# (eixo separador em 2D). Palhetas inclinadas entram pela caixa envolvente
# (conservador). Peças da mesma dobradiça podem se tocar entre si.

module MF
  module JanelaParametrica
    module Verificacao
      EPS = 1e-6

      def self.colisoes(plano)
        colisoes_lista(pecas_mundo(plano))
      end

      # Varredura contínua das venezianas: o passo de ângulo é escolhido
      # para que nenhum ponto de peça móvel ande mais que `desloc_max` cm
      # entre duas amostras. Um ponto da folha interna anda no máximo
      # ≈ 4·wv por radiano de θ (externa gira θ com raio até 2·wv; interna
      # gira 2θ relativo com raio até wv) — +10 cm de margem pelas folgas e
      # eixos fora das faces. Casos: só esquerda, só direita, os dois juntos.
      # As folhas entram pela envoltória (montantes/travessas formam o
      # retângulo externo; palhetas ficam dentro) e só pares com peça móvel
      # são testados (estático × estático já foi checado com tudo fechado).
      def self.varredura_continua(plano, desloc_max: 0.2)
        venez = plano[:venezianas]
        return { passos: 0, problemas: [] } unless venez

        wv = plano[:valores][:venez_largura]
        passo = desloc_max / (4 * wv + 10) * 180 / Math::PI
        n = (90.0 / passo).ceil
        esq, dir = venez[:lados].map { |l| l[:nome] }
        problemas = []
        { 'só esquerda' => [1, 0], 'só direita' => [0, 1], 'os dois' => [1, 1] }.each do |caso, (fe, fd)|
          (0..n).each do |k|
            th = 90.0 * k / n
            angulos = { esq => [-th * fe, 2 * th * fe], dir => [th * fd, -2 * th * fd] }
            achadas = colisoes_lista(pecas_mundo(plano, angulos: angulos, envelope: true), so_moveis: true)
            next if achadas.empty?

            problemas << "#{caso} θ=#{th.round(3)}°: #{achadas.first}"
            break
          end
        end
        { passos: 3 * (n + 1), passo_graus: passo, problemas: problemas }
      end

      # Certificado de abertura contínua das venezianas (não só amostragem):
      #
      # Cada lado = 3 corpos rígidos: fixo (caixaria, dobradiças da
      # caixaria…), A (folha externa + ferragens dela) e B (folha interna +
      # ferragens). A gira em torno do eixo da caixaria; B em torno do eixo
      # do meio, que anda com A.
      #
      # 1. Velocidade máxima derivada da geometria real (cm por radiano de
      #    θ): um ponto de A anda ≤ R_A (distância máx. ao eixo da caixaria);
      #    um ponto de B anda ≤ D + 3·R_B (D = distância entre os eixos,
      #    R_B = distância máx. ao eixo do meio; B gira 2θ relativo a A).
      # 2. Passo tal que nenhum ponto ande mais de `d` entre amostras; cada
      #    peça móvel é inflada em d/2 na planta — a peça inflada numa
      #    amostra contém todas as posições até a próxima. Sem colisão nas
      #    amostras infladas ⇒ sem colisão em nenhum ângulo intermediário.
      # 3. Pino de dobradiça centrado no eixo de giro relativo do par é
      #    invariante à rotação: esse par só precisa ser checado fechado.
      # 4. Aberturas independentes dos dois lados (o quadrado θesq × θdir):
      #    certificadas por separação em X — o máximo X do lado esquerdo em
      #    qualquer ângulo (inflado) fica antes do mínimo X do direito.
      # 5. O estado fechado é checado aqui dentro também.
      # 6. Folhas de correr em TODO o curso (0–100 %): cada peça delas entra
      #    como o retângulo que cobre as posições 0 % e 100 % (só transladam
      #    em X — esse retângulo contém todas as posições intermediárias).
      #
      # Tolerância: contato/sobreposição < EPS (1e-6 cm) não conta como
      # colisão — é um certificado conservador da trajetória paramétrica
      # ideal (sanfona θ / −2θ), não uma prova topológica exata.
      def self.certificado_continuo(plano, d: 0.2)
        raise ArgumentError, 'd precisa ser um número finito > 0' unless d.is_a?(Numeric) && d.finite? && d > 0

        problemas = colisoes(plano.merge(venezianas: plano[:venezianas] && fechar_angulos(plano[:venezianas])))
        problemas = problemas.map { |p| "fechada: #{p}" }
        # Curso inteiro das folhas de correr — vale com ou sem venezianas.
        estaticos = estaticos_com_curso_correr(plano)
        fechada_curso = colisoes_lista(estaticos + pecas_mundo(plano, fechado: true).select { |p| p[:movel_potencial] })
        problemas.concat(fechada_curso.map { |p| "fechada, correr em qualquer posição: #{p}" })
        venez = plano[:venezianas]
        return { ok: problemas.empty?, passos: 0, problemas: problemas } unless venez
        extremos = {}
        passos = 0
        venez[:lados].each_with_index do |lado, idx|
          sinal = idx.zero? ? -1 : 1
          ee = lado[:externa][:eixo]; ei = lado[:interna][:eixo]
          a_specs = corpo_a(plano, lado); b_specs = corpo_b(plano, lado)
          dist = ->(p, c) { Math.hypot(p[0] - c[0], p[1] - c[1]) }
          vertices = ->(specs) { specs.flat_map { |s| contorno_planta(s[:c]) } }
          r_a = vertices.(a_specs).map { |p| dist.(p, ee) }.max
          r_b = vertices.(b_specs).map { |p| dist.(p, ei) }.max
          v_max = [r_a, dist.(ee, ei) + 3 * r_b].max
          n = ((Math::PI / 2) / (d / v_max)).ceil
          passos += n + 1
          xs = []
          (0..n).each do |k|
            th = 90.0 * k / n
            rot_a = girar(ee, sinal * th)
            rot_b_rel = girar(ei, -sinal * 2 * th)
            rot_b = ->(p) { rot_a.(rot_b_rel.(p)) }
            a = a_specs.map { |s| peca(s[:nome], s[:corpo], inflar(s[:c], d / 2), rot_a) }
            b = b_specs.map { |s| peca(s[:nome], s[:corpo], inflar(s[:c], d / 2), rot_b) }
            xs.concat((a + b).flat_map { |p| p[:poli].map(&:first) })
            achadas = pares_com_colisao(a, estaticos, ee) + pares_com_colisao(b, estaticos, nil) + pares_com_colisao(b, a, rot_a.(ei))
            next if achadas.empty?

            problemas << "#{lado[:nome]} θ=#{th.round(3)}°: #{achadas.first}"
            break
          end
          extremos[idx] = xs.minmax
        end
        margem = extremos[1][0] - extremos[0][1]
        problemas << "lados podem se tocar (separação em X = #{margem.round(4)} cm)" unless margem > EPS
        { ok: problemas.empty?, passos: passos, problemas: problemas, separacao_centro: margem }
      end

      # Peças fixas (tudo menos as venezianas), com as folhas de correr
      # substituídas pela região varrida no curso inteiro.
      def self.estaticos_com_curso_correr(plano)
        prefixos = plano[:correr][:instancias].keys.map { |n| "#{n}/" }
        da_correr = ->(p) { prefixos.any? { |pre| p[:nome].start_with?(pre) } }
        params = Formulas.parametros(plano[:valores])
        extremos = [0.0, 100.0].map do |a|
          pecas_mundo(Formulas.resolver(**params.merge(abertura_correr: a)), fechado: true).select(&da_correr).to_h { |p| [p[:nome], p] }
        end
        atuais = pecas_mundo(plano, fechado: true).reject { |p| p[:movel_potencial] }
        atuais.map do |p|
          next p unless da_correr.(p)

          pontos = extremos.flat_map { |e| e.fetch(p[:nome])[:poli] }
          xs = pontos.map(&:first); ys = pontos.map(&:last)
          peca("#{p[:nome]} (curso)", p[:corpo], { x: xs.minmax, y: ys.minmax, z: p[:z] }, ->(q) { q })
        end
      end

      def self.fechar_angulos(venez)
        venez.merge(lados: venez[:lados].map { |l| l.merge(externa: l[:externa].merge(angulo: 0), interna: l[:interna].merge(angulo: 0)) })
      end

      def self.envoltoria_folha(plano, origem)
        v = plano[:valores]
        { x: [origem[0], origem[0] + v[:venez_largura]], y: [origem[1], origem[1] + v[:esp_venez]], z: [origem[2], origem[2] + v[:venez_altura]] }
      end

      def self.corpo_a(plano, lado)
        nome = lado[:nome]
        specs = [{ nome: "#{nome}/folha externa", corpo: "#{nome}/folha externa", c: envoltoria_folha(plano, lado[:externa][:origem]) }]
        lado[:externa][:dobradicas].each_with_index do |c, k|
          corpo = k % 3 == 0 ? "#{nome}/dob-caixaria-#{k / 3}" : "#{nome}/dob-meio-#{k / 3}"
          specs << { nome: "#{nome}/folha externa/dobradiça #{k}", corpo: corpo, c: c }
        end
        lado[:externa][:extras].each { |n, c| specs << { nome: "#{nome}/folha externa/#{n}", corpo: nil, c: c } }
        specs
      end

      def self.corpo_b(plano, lado)
        nome = lado[:nome]
        specs = [{ nome: "#{nome}/folha interna", corpo: "#{nome}/folha interna", c: envoltoria_folha(plano, lado[:interna][:origem]) }]
        lado[:interna][:dobradicas].each_with_index { |c, k| specs << { nome: "#{nome}/folha interna/dobradiça #{k}", corpo: "#{nome}/dob-meio-#{k}", c: c } }
        lado[:interna][:extras].each { |n, c| specs << { nome: "#{nome}/folha interna/#{n}", corpo: nil, c: c } }
        specs
      end

      # Infla a peça d/2 na planta (Z não muda: a rotação é em torno de Z).
      def self.inflar(c, delta)
        if c[:tipo] == :cilindro
          # O pino é um polígono inscrito de 16 lados: somar delta ao raio
          # do círculo só aumenta o apótema em delta·cos(π/16). Dividindo
          # por esse cosseno, o polígono inflado contém o original ⊕ disco(delta).
          c.merge(raio: c[:raio] + delta / Math.cos(Math::PI / LADOS_CILINDRO))
        else
          caixa = c[:tipo] == :prisma_xz ? caixa_do_prisma(c) : c
          caixa.merge(x: [caixa[:x][0] - delta, caixa[:x][1] + delta], y: [caixa[:y][0] - delta, caixa[:y][1] + delta])
        end
      end

      def self.contorno_planta(c)
        if c[:tipo] == :cilindro
          cx, cy = c[:centro]
          [[cx - c[:raio], cy - c[:raio]], [cx + c[:raio], cy + c[:raio]]]
        else
          caixa = c[:tipo] == :prisma_xz ? caixa_do_prisma(c) : c
          [[caixa[:x][0], caixa[:y][0]], [caixa[:x][1], caixa[:y][0]], [caixa[:x][1], caixa[:y][1]], [caixa[:x][0], caixa[:y][1]]]
        end
      end

      # Pares (móvel × outro) que colidem. `eixo_relativo`: pinos centrados
      # nele são invariantes ao giro relativo do par — checados só fechados.
      def self.pares_com_colisao(moveis, outros, eixo_relativo)
        achadas = []
        moveis.each do |a|
          outros.each do |b|
            next if a[:corpo] && a[:corpo] == b[:corpo]
            next if eixo_relativo && (pino_no_eixo?(a, eixo_relativo) || pino_no_eixo?(b, eixo_relativo))
            next unless a[:z][0] < b[:z][1] - EPS && b[:z][0] < a[:z][1] - EPS
            next unless caixas_se_cruzam?(a[:limites], b[:limites])
            next unless poligonos_se_cruzam?(a[:poli], b[:poli])

            achadas << "#{a[:nome]} × #{b[:nome]}"
          end
        end
        achadas
      end

      def self.pino_no_eixo?(peca, eixo)
        peca[:centro_pino] && Math.hypot(peca[:centro_pino][0] - eixo[0], peca[:centro_pino][1] - eixo[1]) < 1e-6
      end

      def self.colisoes_lista(pecas, so_moveis: false)
        achadas = []
        pecas.each_with_index do |a, ia|
          pecas.each_with_index do |b, ib|
            next if ib <= ia
            next if so_moveis && !a[:movel] && !b[:movel]
            next if a[:corpo] && a[:corpo] == b[:corpo]
            next unless a[:z][0] < b[:z][1] - EPS && b[:z][0] < a[:z][1] - EPS
            next unless caixas_se_cruzam?(a[:limites], b[:limites])
            next unless poligonos_se_cruzam?(a[:poli], b[:poli])

            achadas << "#{a[:nome]} × #{b[:nome]}"
          end
        end
        achadas
      end

      # Checagens de "o sistema fecha" com o plano fechado.
      def self.fechamento(plano)
        v = plano[:valores]
        erros = []
        perto = ->(a, b) { (a - b).abs < 1e-6 }
        erros << 'vão largura' unless perto.(v[:caixaria] * 2 + v[:vao_largura], v[:largura])
        erros << 'vão altura' unless perto.(v[:caixaria] * 2 + v[:vao_altura], v[:altura])
        ws = v[:correr_largura]; mc = v[:moldura_correr]
        if v[:modelo] == 2
          # Guilhotina: folhas da largura do vão; as duas alturas, com o
          # transpasse, fecham a altura útil.
          util = v[:vao_altura] - v[:folga_inf_correr] - v[:caixa_persiana].to_f
          erros << 'guilhotina: largura' unless perto.(ws, v[:vao_largura])
          erros << 'guilhotina: alturas' unless perto.(2 * v[:correr_altura] - mc, util)
          erros << "contagem de folhas #{plano[:correr][:instancias].size}" unless plano[:correr][:instancias].size == 2
        else
          arr = Formulas.arranjo_correr(v[:folhas_correr])
          k = arr[:por_pilha]
          soma_correr = arr[:pilhas] * (k * ws - (k - 1) * mc) + (arr[:pilhas] == 2 ? v[:folga_encontro] : 0)
          erros << 'folhas de correr' unless perto.(soma_correr, v[:vao_largura])
          erros << "contagem de folhas de correr #{plano[:correr][:instancias].size}" unless plano[:correr][:instancias].size == v[:folhas_correr]
        end
        if plano[:venezianas]
          erros << 'venezianas = vão' unless perto.(4 * v[:venez_largura] + 4 * v[:folga] + v[:folga_central], v[:vao_largura])
          esq, dir = plano[:venezianas][:lados]
          fim_esq = esq[:interna][:origem][0] + v[:venez_largura]
          ini_dir = dir[:interna][:origem][0]
          erros << 'cada lado = metade do vão' unless perto.((fim_esq + ini_dir) / 2, v[:largura] / 2) && perto.(ini_dir - fim_esq, v[:folga_central])
          erros << 'painéis' unless perto.((v[:n_paineis] + 1) * v[:moldura_venez] + v[:n_paineis] * v[:painel_altura], v[:venez_altura])
          erros << 'palhetas = painel' unless perto.(v[:n_palhetas] * v[:passo], v[:painel_altura])
          esperadas = v[:n_paineis] * v[:n_palhetas]
          erros << "contagem de palhetas #{plano[:venezianas][:folha][:palhetas].length} ≠ #{esperadas}" unless plano[:venezianas][:folha][:palhetas].length == esperadas
        end
        fechadas = pecas_mundo(plano, fechado: true)
        caixa_total = fechadas.flat_map { |p| p[:poli] }
        xs = caixa_total.map(&:first); ys = caixa_total.map(&:last)
        zs = fechadas.flat_map { |p| p[:z] }
        # A guarnição passa da caixa por definição (largura em X/Z, espessura em Y).
        gw = (v[:guarnicao].to_i.zero? ? 0.0 : v[:guarnicao_larg]) + (v[:moldura].to_i.zero? ? 0.0 : v[:moldura_larg])
        proj = v[:pingadeira_saida] || 0.0
        gy = [v[:guarnicao].to_i.zero? ? 0.0 : v[:guarnicao_esp], v[:moldura].to_i.zero? ? 0.0 : v[:moldura_esp], proj].max
        erros << "peça fora da caixaria em X (#{xs.min.round(3)}..#{xs.max.round(3)})" if xs.min < -gw - EPS || xs.max > v[:largura] + gw + EPS
        erros << "peça fora da caixaria em Y (#{ys.min.round(3)}..#{ys.max.round(3)})" if ys.min < -v[:profundidade] - gy - EPS || ys.max > gy + EPS
        erros << "peça fora da caixaria em Z (#{zs.min.round(3)}..#{zs.max.round(3)})" if zs.min < -gw - EPS || zs.max > v[:altura] + gw + EPS
        # E nada além da guarnição sai da caixa.
        sem_g = fechadas.reject { |p| p[:nome].start_with?('Guarnições/', 'Molduras/') }
        xs2 = sem_g.flat_map { |p| p[:poli].map(&:first) }; ys2 = sem_g.flat_map { |p| p[:poli].map(&:last) }; zs2 = sem_g.flat_map { |p| p[:z] }
        # (a pingadeira é a única que pode passar da face externa: `proj`)
        erros << 'peça (fora a guarnição) fora da caixa' if xs2.min < -EPS || xs2.max > v[:largura] + EPS || ys2.min < -v[:profundidade] - proj - EPS || ys2.max > EPS || zs2.min < -EPS || zs2.max > v[:altura] + EPS
        erros
      end

      # angulos: { nome do lado => [ângulo externa, ângulo interna relativo] }
      # substitui os ângulos do plano (usado pela varredura contínua).
      # envelope: cada folha de veneziana vira uma caixa só (sua envoltória).
      def self.pecas_mundo(plano, fechado: false, angulos: nil, envelope: false)
        lista = []
        identidade = ->(p) { p }
        plano[:caixaria].each { |n, c| lista << peca("Caixaria/#{n}", nil, c, identidade) }
        plano[:trilhos].each { |n, c| lista << peca("Trilhos/#{n}", nil, c, identidade) }
        (plano[:batentes] || {}).each { |n, c| lista << peca("Batentes/#{n}", nil, c, identidade) }
        # Guarnições: um corpo só (as caixas envolventes se sobrepõem nos
        # cantos em meia-esquadria), testado contra todo o resto.
        (plano[:guarnicoes] || {}).each { |n, c| lista << peca("Guarnições/#{n}", 'Guarnições', caixa_do_prisma(c), identidade) }
        (plano[:molduras] || {}).each { |n, c| lista << peca("Molduras/#{n}", 'Molduras', caixa_do_prisma(c), identidade) }

        cd = plano[:correr][:definicao]
        plano[:correr][:instancias].each do |nome, spec|
          origem = spec[:origem]
          mover = transladar(origem)
          subir = ->(c) { c.merge(z: c[:z].map { |z| z + origem[2] }) }
          # Peças da mesma folha de correr = um corpo rígido.
          cd[:pecas].each { |n, c| lista << peca("#{nome}/#{n}", nome, subir.(c), mover) }
          lista << peca("#{nome}/Vidro", nome, subir.(cd[:vidro]), mover)
          spec[:extras].each { |n, c| lista << peca("#{nome}/#{n}", nil, subir.(c), mover) }
        end

        venez = plano[:venezianas]
        return lista unless venez

        folha = venez[:folha]
        pal = folha[:palheta]
        rad = pal[:ang] * Math::PI / 180
        prof = pal[:larg] * Math.cos(rad) + pal[:esp] * Math.sin(rad)
        alt = pal[:larg] * Math.sin(rad) + pal[:esp] * Math.cos(rad)
        pecas_folha = folha[:pecas].to_a + folha[:palhetas].each_with_index.map do |(x0, yc, zc), k|
          ["Palheta #{k + 1}", { x: [x0, x0 + pal[:comp]], y: [yc - prof / 2, yc + prof / 2], z: [zc - alt / 2, zc + alt / 2] }]
        end

        envoltoria = [['Envoltória', { x: [0.0, plano[:valores][:venez_largura]], y: [0.0, plano[:valores][:esp_venez]], z: [0.0, plano[:valores][:venez_altura]] }]]
        venez[:lados].each do |lado|
          ang_ext, ang_int =
            if fechado then [0, 0]
            elsif angulos then angulos.fetch(lado[:nome])
            else [lado[:externa][:angulo], lado[:interna][:angulo]]
            end
          rot_ext = girar(lado[:externa][:eixo], ang_ext)
          rot_int_rel = girar(lado[:interna][:eixo], ang_int)
          rot_int = ->(p) { rot_ext.(rot_int_rel.(p)) }
          movel_ext = !ang_ext.zero?
          movel_int = movel_ext || !ang_int.zero?
          # :movel = está girando agora; :movel_potencial = pertence a uma
          # folha (pode girar), mesmo com a janela fechada.
          marcar = ->(p, movel) { p[:movel] = movel; p[:movel_potencial] = true; p }

          lado[:dobradicas_fixas].each_with_index { |c, k| lista << peca("#{lado[:nome]}/dobradiça fixa #{k / 2 + 1}", "#{lado[:nome]}/dob-caixaria-#{k / 2}", c, identidade) }
          lado[:externa][:dobradicas].each_with_index do |c, k|
            corpo = k % 3 == 0 ? "#{lado[:nome]}/dob-caixaria-#{k / 3}" : "#{lado[:nome]}/dob-meio-#{k / 3}"
            lista << marcar.(peca("#{lado[:nome]}/folha externa/dobradiça #{k}", corpo, c, rot_ext), movel_ext)
          end
          lado[:interna][:dobradicas].each_with_index { |c, k| lista << marcar.(peca("#{lado[:nome]}/folha interna/dobradiça #{k}", "#{lado[:nome]}/dob-meio-#{k}", c, rot_int), movel_int) }
          lado[:externa][:extras].each { |n, c| lista << marcar.(peca("#{lado[:nome]}/folha externa/#{n}", nil, c, rot_ext), movel_ext) }
          lado[:interna][:extras].each { |n, c| lista << marcar.(peca("#{lado[:nome]}/folha interna/#{n}", nil, c, rot_int), movel_int) }

          { 'folha externa' => [lado[:externa][:origem], rot_ext, movel_ext], 'folha interna' => [lado[:interna][:origem], rot_int, movel_int] }.each do |nome_folha, (origem, rot, movel)|
            mover = ->(p) { rot.([p[0] + origem[0], p[1] + origem[1]]) }
            # Peças da mesma folha são um corpo rígido (a meia-esquadria
            # faz as caixas envolventes dos cantos se sobreporem).
            corpo = "#{lado[:nome]}/#{nome_folha}"
            (envelope ? envoltoria : pecas_folha).each do |n, c|
              caixa = c[:tipo] == :prisma_xz ? caixa_do_prisma(c) : c
              lista << marcar.(peca("#{corpo}/#{n}", corpo, caixa.merge(z: caixa[:z].map { |z| z + origem[2] }), mover), movel)
            end
          end
        end
        lista
      end

      # Pino de dobradiça = polígono de 16 lados inscrito (perde até
      # 1,92% do raio — ~0,01 cm num pino de 0,5; aceitável aqui).
      # Um quadrado circunscrito daria falso positivo: o canto da folha que
      # gira em torno do pino fica exatamente a 1 raio do eixo.
      LADOS_CILINDRO = 16

      def self.peca(nome, corpo, c, transformar)
        if c[:tipo] == :cilindro
          cx, cy = c[:centro]; r = c[:raio]
          contorno = (0...LADOS_CILINDRO).map { |k| a = 2 * Math::PI * k / LADOS_CILINDRO; [cx + r * Math.cos(a), cy + r * Math.sin(a)] }
          z = c[:z]
        elsif c[:tipo] == :prisma_yz
          # Planta exata (retângulo X × Y); Z conservador (envolvente).
          ys = c[:pontos].map(&:first); zs = c[:pontos].map(&:last)
          contorno = [[c[:x][0], ys.min], [c[:x][1], ys.min], [c[:x][1], ys.max], [c[:x][0], ys.max]]
          z = zs.minmax
        else
          contorno = [[c[:x][0], c[:y][0]], [c[:x][1], c[:y][0]], [c[:x][1], c[:y][1]], [c[:x][0], c[:y][1]]]
          z = c[:z]
        end
        poli = contorno.map { |p| transformar.(p) }
        xs = poli.map(&:first); ys = poli.map(&:last)
        peca = { nome: nome, corpo: corpo, poli: poli, z: z, limites: [xs.min, xs.max, ys.min, ys.max] }
        peca[:centro_pino] = transformar.(c[:centro]) if c[:tipo] == :cilindro
        peca
      end

      # Planta de um prisma extrudado em Y é exatamente o retângulo
      # [xmin,xmax]×[y0,y1]; só o Z é conservador (envolvente do trapézio).
      def self.caixa_do_prisma(c)
        xs = c[:pontos].map(&:first); zs = c[:pontos].map(&:last)
        { x: xs.minmax, y: c[:y], z: zs.minmax }
      end

      def self.transladar(origem)
        ->(p) { [p[0] + origem[0], p[1] + origem[1]] }
      end

      def self.girar(eixo, graus)
        return ->(p) { p } if graus.zero?

        a = graus * Math::PI / 180
        c = Math.cos(a); s = Math.sin(a)
        ex, ey = eixo
        ->(p) { dx = p[0] - ex; dy = p[1] - ey; [ex + dx * c - dy * s, ey + dx * s + dy * c] }
      end

      def self.caixas_se_cruzam?(a, b)
        a[0] < b[1] - EPS && b[0] < a[1] - EPS && a[2] < b[3] - EPS && b[2] < a[3] - EPS
      end

      def self.poligonos_se_cruzam?(pa, pb)
        [pa, pb].each do |poli|
          poli.each_with_index do |p, i|
            q = poli[(i + 1) % poli.length]
            nx = -(q[1] - p[1]); ny = q[0] - p[0]
            proj_a = pa.map { |v| v[0] * nx + v[1] * ny }
            proj_b = pb.map { |v| v[0] * nx + v[1] * ny }
            escala = Math.sqrt(nx * nx + ny * ny)
            return false if proj_a.max <= proj_b.min + EPS * escala || proj_b.max <= proj_a.min + EPS * escala
          end
        end
        true
      end
    end
  end
end
