# Gera a parede do oitão de verdade: DUAS "cascas" (externa = contorno da
# face de referência; interna = a externa deslocada pra dentro pela
# espessura da parede), cada uma com o topo seguindo a altura calculada
# pela distância até a linha da cumeeira — mais uma face de topo e uma de
# base ligando as duas cascas (fechando o "sanduíche" da parede — sem
# isso, o Solid Inspector do SketchUp veria a geometria como aberta por
# baixo). Isso substitui uma tentativa anterior (uma casca só + pushpull),
# que dava espessura só "de lado", sem a face interna acompanhar a
# inclinação do telhado — confirmado comparando com um exemplo de
# referência construído manualmente (ver core/calculos.rb).
#
# Também insere um vértice extra em qualquer aresta do contorno que cruze
# a linha da cumeeira, porque o pico real do telhado (altura máxima) quase
# nunca cai exatamente num vértice do contorno original.
#
# Único arquivo que cria/edita entidades do modelo (ver
# references/operations-and-undo.md e geometry-and-entities.md da Skill).
# Tudo dentro de um Group + uma única operação de undo.

module MF
  module OitaoTelhados
    module Geometria
      TOLERANCIA_ALTURA_POL = 0.001
      TOLERANCIA_CRUZAMENTO = 0.0001
      NOME_GRUPO = 'Parede do Oitão'
      NOME_GRUPO_TELHADO = 'Telhado do Oitão'

      # Resolve a reta/altura da cumeeira a partir de aresta1/aresta2 e,
      # opcionalmente, de um eixo escolhido manualmente (ver
      # core/selecao.rb — recurso pedido pelo usuário em 2026-10-20).
      #
      # eixo nil (comportamento original): cumeeira fica exatamente no
      # meio do vão, altura do pico vem de Calculos.altura_oitao (vão
      # total ÷ 2).
      #
      # eixo presente: a reta da cumeeira É a reta do próprio eixo
      # (pode ficar fora do centro), e a altura do pico vem de
      # Calculos.altura_oitao_com_eixo — que usa a MESMA inclinação dos
      # dois lados (decisão do usuário), calculada a partir do lado mais
      # longo.
      def self.resolver_cumeeira(aresta1, aresta2, eixo, folga_pol, inclinacao)
        if eixo.nil?
          vao_pol = aresta1.start.position.distance_to_line(aresta2.line)
          altura_pico_pol = Calculos.altura_oitao(vao_pol, folga_pol: folga_pol, inclinacao: inclinacao)[:altura_pol]
          ridge_ponto = Geom.linear_combination(0.5, aresta1.start.position, 0.5, aresta2.start.position)
          ridge_direcao = aresta1.line[1]
        else
          ridge_ponto = eixo.start.position
          ridge_direcao = eixo.line[1]
          distancia1_pol = aresta1.start.position.distance_to_line(eixo.line)
          distancia2_pol = aresta2.start.position.distance_to_line(eixo.line)
          altura_pico_pol = Calculos.altura_oitao_com_eixo(
            distancia1_pol, distancia2_pol, folga_pol: folga_pol, inclinacao: inclinacao
          )[:altura_pol]
        end

        { ridge_ponto: ridge_ponto, ridge_direcao: ridge_direcao, altura_pico_pol: altura_pico_pol }
      end

      # face: Sketchup::Face de referência, só pra achar o grupo/componente
      # pai onde o grupo da parede deve ser criado (entidades-irmãs — ver
      # comentário mais abaixo). contorno: Array de Point3d do contorno
      # externo da parede — normalmente vindo de `face.outer_loop`, mas
      # pode ser o contorno RECONSTRUÍDO a partir de duas metades de face
      # (ver core/selecao.rb#contorno_unificado), por isso é passado à
      # parte em vez de recalculado aqui a partir de `face`.
      # aresta1/aresta2: as duas arestas paralelas que definem o vão
      # (mesmas usadas em Calculos.altura_oitao). eixo: aresta opcional do
      # eixo da cumeeira (ver #resolver_cumeeira). folga_pol/inclinacao:
      # mesmos parâmetros opcionais de Calculos.altura_oitao — permitem que
      # o painel (ui/resultado_dialog.rb) sobreponha os padrões com os
      # valores editados pelo usuário. Retorna o Sketchup::Group criado, ou
      # nil se não foi possível gerar nada (já abortou a operação nesse
      # caso).
      def self.criar_parede_oitao(model, face, contorno, aresta1, aresta2, eixo: nil,
                                   folga_pol: Calculos::FOLGA_TOTAL_POL,
                                   inclinacao: Calculos::INCLINACAO_PADRAO)
        cumeeira = resolver_cumeeira(aresta1, aresta2, eixo, folga_pol, inclinacao)
        altura_pico_pol = cumeeira[:altura_pico_pol]
        ridge_ponto = cumeeira[:ridge_ponto]
        ridge_direcao = cumeeira[:ridge_direcao]
        linha_cumeeira = [ridge_ponto, ridge_direcao]

        # Vetor perpendicular à cumeeira, no plano horizontal — usado só
        # para medir distância COM SINAL (positiva de um lado, negativa do
        # outro) e assim detectar onde o contorno cruza a cumeeira. A
        # altura em si continua usando distância SEM sinal (ver
        # #altura_no_ponto), que já é simétrica dos dois lados.
        perpendicular = Z_AXIS.cross(ridge_direcao)
        return nil if perpendicular.length.zero?

        perpendicular.normalize!

        contorno_externo = inserir_pontos_na_cumeeira(contorno, ridge_ponto, perpendicular)
        contorno_interno = deslocar_poligono_para_dentro(contorno_externo, Calculos::ESPESSURA_PAREDE_POL)

        model.start_operation('Criar Parede do Oitão', true)

        # Mesmas entidades-irmãs da face selecionada (não
        # model.active_entities): se a face estiver dentro do grupo/
        # componente de UMA casa, isso restringe a limpeza/criação a esse
        # mesmo grupo. Usar model.active_entities aqui apagava o telhado
        # de OUTRAS casas — qualquer grupo solto no mesmo nível chamado
        # "Parede do Oitão", mesmo que fosse de outro lote (reportado pelo
        # usuário em 2026-10-20: gerar o telhado de uma casa nova mexia na
        # geometria da casa antiga).
        entidades = face.parent.entities

        # Apaga tentativas anteriores com o mesmo nome antes de criar uma
        # nova — sem isso, cada clique em "Gerar Parede" acumulava mais um
        # grupo "Parede do Oitão", dificultando saber qual é o mais
        # recente.
        antigos = entidades.grep(Sketchup::Group).select { |g| g.name == NOME_GRUPO }
        entidades.erase_entities(antigos) unless antigos.empty?

        grupo = entidades.add_group
        grupo.name = NOME_GRUPO

        segmentos_criados = 0
        total_vertices = contorno_externo.length
        total_vertices.times do |indice|
          proximo = (indice + 1) % total_vertices

          ext1 = contorno_externo[indice]
          ext2 = contorno_externo[proximo]
          int1 = contorno_interno[indice]
          int2 = contorno_interno[proximo]

          h_ext1 = altura_no_ponto(ext1, linha_cumeeira, altura_pico_pol, inclinacao)
          h_ext2 = altura_no_ponto(ext2, linha_cumeeira, altura_pico_pol, inclinacao)
          h_int1 = altura_no_ponto(int1, linha_cumeeira, altura_pico_pol, inclinacao)
          h_int2 = altura_no_ponto(int2, linha_cumeeira, altura_pico_pol, inclinacao)
          next if [h_ext1, h_ext2, h_int1, h_int2].all? { |h| h < TOLERANCIA_ALTURA_POL }

          topo_ext1 = ext1.offset(Z_AXIS, h_ext1)
          topo_ext2 = ext2.offset(Z_AXIS, h_ext2)
          topo_int1 = int1.offset(Z_AXIS, h_int1)
          topo_int2 = int2.offset(Z_AXIS, h_int2)

          # Centro local deste segmento (média dos 8 cantos do "bloco" que
          # ele forma) — cada face criada aqui deve apontar pra LONGE
          # desse centro. Diferente de usar o centro da planta inteira ou
          # fórmulas de vencimento/direção esperada (tentativas anteriores
          # que erraram — ver histórico), um centro LOCAL por segmento
          # funciona pra externa/interna/topo/base ao mesmo tempo, porque
          # cada segmento é localmente convexo mesmo quando o contorno
          # inteiro não é.
          centro_segmento = centro_medio(
            [ext1, ext2, int1, int2, topo_ext1, topo_ext2, topo_int1, topo_int2]
          )

          [
            [ext1, ext2, topo_ext2, topo_ext1],   # face externa (segue o telhado)
            [int1, int2, topo_int2, topo_int1],   # face interna (segue o telhado)
            [topo_ext1, topo_ext2, topo_int2, topo_int1], # topo, ligando externa e interna
            [int1, int2, ext2, ext1]               # base (fecha o fundo)
          ].each do |contorno_face|
            segmentos_criados += criar_face_ou_triangular(grupo.entities, contorno_face, centro_segmento)
          end
        end

        if segmentos_criados.zero?
          model.abort_operation
          UI.messagebox('Não foi possível gerar nenhum segmento de parede — confira a seleção e a face de referência.')
          return nil
        end

        limpar_arestas_coplanares(grupo.entities)
        model.commit_operation
        grupo
      rescue StandardError => e
        model.abort_operation
        UI.messagebox("Erro ao criar a parede do oitão: #{e.message}")
        nil
      end

      # Gera as DUAS ÁGUAS do telhado (um plano inclinado de cada lado da
      # cumeeira), cada uma com espessura de verdade (casca de topo +
      # base + laterais — ver #criar_agua_com_espessura). O contorno
      # usado é o da PAREDE (mesma face) deslocado pra FORA por
      # beiral_pol (metade de folga_pol) em TODAS as direções — como é um
      # deslocamento uniforme do polígono (não só perpendicular às
      # arestas selecionadas), o beiral também avança nas pontas do
      # oitão, não só nas laterais.
      #
      # Cada água é matematicamente um único PLANO (altura = função linear
      # da distância com sinal até a cumeeira, dentro de um mesmo lado) —
      # por isso a face de topo de cada pedaço vira uma única face via
      # #add_face direto, sem precisar da triangulação de fallback usada
      # na parede (lá o problema era interseção de retas em cantos
      # mitrados, que não existe aqui: os pontos de cada água já nascem
      # exatamente coplanares, por construção). Um contorno em "Z" ou
      # qualquer polígono não convexo pode cruzar a cumeeira mais de duas
      # vezes; nesse caso, cada lado vira mais de um pedaço (ver
      # #grupos_do_lado) — todos dentro do mesmo grupo.
      def self.criar_telhado_oitao(model, face, contorno, aresta1, aresta2, eixo: nil,
                                    folga_pol: Calculos::FOLGA_TOTAL_POL,
                                    inclinacao: Calculos::INCLINACAO_PADRAO,
                                    espessura_pol: Calculos::ESPESSURA_TELHADO_POL)
        cumeeira = resolver_cumeeira(aresta1, aresta2, eixo, folga_pol, inclinacao)
        altura_pico_pol = cumeeira[:altura_pico_pol]
        ridge_ponto = cumeeira[:ridge_ponto]
        ridge_direcao = cumeeira[:ridge_direcao]
        beiral_pol = folga_pol / 2.0
        linha_cumeeira = [ridge_ponto, ridge_direcao]

        perpendicular = Z_AXIS.cross(ridge_direcao)
        return nil if perpendicular.length.zero?

        perpendicular.normalize!

        contorno_beiral = deslocar_poligono_para_fora(contorno, beiral_pol)
        contorno_beiral = inserir_pontos_na_cumeeira(contorno_beiral, ridge_ponto, perpendicular)

        model.start_operation('Criar Telhado do Oitão', true)

        # Ver comentário equivalente em #criar_parede_oitao: entidades-irmãs
        # da face selecionada, não model.active_entities — evita apagar o
        # telhado de OUTRA casa só porque o grupo tem o mesmo nome.
        entidades = face.parent.entities

        antigos = entidades.grep(Sketchup::Group).select { |g| g.name == NOME_GRUPO_TELHADO }
        entidades.erase_entities(antigos) unless antigos.empty?

        grupo = entidades.add_group
        grupo.name = NOME_GRUPO_TELHADO

        faces_criadas = 0
        [1, -1].each do |lado|
          grupos_do_lado(contorno_beiral, ridge_ponto, perpendicular, lado).each do |pontos_planos|
            agua_base_calculada = pontos_planos.map do |ponto|
              ponto.offset(Z_AXIS, altura_no_ponto(ponto, linha_cumeeira, altura_pico_pol, inclinacao))
            end
            faces_criadas += criar_agua_com_espessura(grupo.entities, agua_base_calculada, espessura_pol)
          end
        end

        if faces_criadas.zero?
          model.abort_operation
          UI.messagebox('Não foi possível gerar nenhuma água do telhado — confira a seleção e a face de referência.')
          return nil
        end

        limpar_arestas_coplanares(grupo.entities)
        model.commit_operation
        grupo
      rescue StandardError => e
        model.abort_operation
        UI.messagebox("Erro ao criar o telhado do oitão: #{e.message}")
        nil
      end

      # Dá espessura de verdade a uma água: a altura CALCULADA (ver
      # #criar_telhado_oitao) vira a face de BASE do telhado — é ela que
      # encosta no pico da parede — e a espessura soma PARA CIMA a partir
      # dela, deslocando cada ponto ao longo de Z_AXIS (verticalmente),
      # NÃO ao longo da normal do plano inclinado — mesmo critério usado
      # pra levantar a altura em si (#altura_no_ponto/
      # #criar_parede_oitao já usam `ponto.offset(Z_AXIS, altura)`), e o
      # que o usuário validou manualmente (2026-07-18). Mais uma face
      # lateral por aresta ligando base e topo.
      def self.criar_agua_com_espessura(entities, agua_base_calculada, espessura_pol)
        agua_base_calculada = sem_pontos_repetidos(agua_base_calculada)
        return 0 if agua_base_calculada.length < 3

        face_base = begin
          entities.add_face(agua_base_calculada)
        rescue StandardError
          # Defensivo: um pedaço degenerado (ex.: pontos quase colineares
          # perto de um cruzamento com a cumeeira) não deve abortar o
          # telhado inteiro — só essa água fica de fora.
          nil
        end
        return 0 if face_base.nil?

        # A base aponta pra BAIXO (normal.z negativo); o topo, criado a
        # partir dos mesmos pontos deslocados pra CIMA em Z, deve apontar
        # pra CIMA (normal.z positivo) — mesma checagem simples usada
        # antes em #criar_face_agua.
        face_base.reverse! if face_base.normal.z.positive?

        agua_topo = agua_base_calculada.map { |ponto| ponto.offset(Z_AXIS, espessura_pol) }

        faces_criadas = 1
        face_topo = begin
          entities.add_face(agua_topo)
        rescue StandardError
          nil
        end
        if face_topo
          face_topo.reverse! if face_topo.normal.z.negative?
          faces_criadas += 1
        end

        total = agua_base_calculada.length
        total.times do |indice|
          proximo = (indice + 1) % total
          p1 = agua_base_calculada[indice]
          p2 = agua_base_calculada[proximo]
          t1 = agua_topo[indice]
          t2 = agua_topo[proximo]

          centro_segmento = centro_medio([p1, p2, t1, t2])
          faces_criadas += criar_face_ou_triangular(entities, [p1, p2, t2, t1], centro_segmento)
        end

        faces_criadas
      end

      # Remove pontos consecutivos iguais (inclusive o último igual ao
      # primeiro): Entities#add_face recusa polígonos com ponto repetido.
      def self.sem_pontos_repetidos(pontos)
        limpos = pontos.each_with_object([]) { |p, acc| acc << p unless acc.last && acc.last == p }
        limpos.pop while limpos.length > 1 && limpos.last == limpos.first
        limpos
      end

      # Separa um contorno fechado (já com pontos exatamente SOBRE a
      # cumeeira inseridos via #inserir_pontos_na_cumeeira) nos pedaços
      # consecutivos que ficam do lado pedido (`lado`: 1 ou -1) da linha
      # da cumeeira. Cada pedaço já fecha certo como polígono sozinho: os
      # dois pontos extremos ficam sobre a cumeeira, então o segmento que
      # os liga ao fechar a face (o próprio #add_face fecha do último
      # ponto de volta ao primeiro) cai exatamente sobre a reta da
      # cumeeira — dispensa inserir um ponto de pico à parte.
      #
      # Gira o contorno pra começar logo após uma transição "não pertence
      # -> pertence" antes de agrupar, para não quebrar um pedaço ao meio
      # só por causa de onde o Array começa (problema clássico de
      # agrupar dados circulares).
      def self.grupos_do_lado(contorno, ridge_ponto, perpendicular, lado)
        total = contorno.length
        pertence = contorno.map do |ponto|
          distancia = ridge_ponto.vector_to(ponto).dot(perpendicular)
          distancia.abs < TOLERANCIA_CRUZAMENTO || (distancia <=> 0) == lado
        end

        return [] unless pertence.any?
        return [contorno.dup] if pertence.all?

        inicio = (0...total).find { |indice| !pertence[indice] && pertence[(indice + 1) % total] }
        return [] if inicio.nil?

        ordenado = Array.new(total) { |i| contorno[(inicio + 1 + i) % total] }
        pertence_ordenado = Array.new(total) { |i| pertence[(inicio + 1 + i) % total] }

        grupos = []
        atual = []
        ordenado.each_with_index do |ponto, indice|
          if pertence_ordenado[indice]
            atual << ponto
          elsif atual.any?
            grupos << atual
            atual = []
          end
        end
        grupos << atual if atual.any?
        grupos
      end

      # A parede é montada trecho a trecho do contorno (4 faces por trecho):
      # trechos vizinhos no MESMO plano (parede reta desenhada em mais de um
      # segmento, topo do mesmo lado do caimento) deixavam uma aresta entre
      # duas faces coplanares — linhas que não precisavam existir. Apagar a
      # aresta faz o SketchUp juntar as duas faces numa só. Só quando as
      # duas faces apontam para o MESMO lado (normal igual): faces costas
      # com costas (ex.: as duas águas encostadas na cumeeira) ficam.
      def self.limpar_arestas_coplanares(entities)
        sobra = entities.grep(Sketchup::Edge).select do |aresta|
          faces = aresta.faces
          next false unless faces.length == 2

          f1, f2 = faces
          next false unless f1.normal.dot(f2.normal) > 0.99999
          next false unless f1.material == f2.material && f1.back_material == f2.back_material

          plano = f1.plane
          f2.vertices.all? { |v| v.position.on_plane?(plano) }
        end
        entities.erase_entities(sobra) unless sobra.empty?
        sobra.length
      end

      # altura(ponto) = altura_do_pico - inclinação × distância até a
      # cumeeira, nunca negativa (ver core/calculos.rb).
      def self.altura_no_ponto(ponto, linha_cumeeira, altura_pico_pol, inclinacao = Calculos::INCLINACAO_PADRAO)
        distancia = ponto.distance_to_line(linha_cumeeira)
        altura = altura_pico_pol - (inclinacao * distancia)
        altura.negative? ? 0.0 : altura
      end

      # Insere um vértice extra em qualquer aresta do contorno cujas
      # extremidades caiam em lados opostos da linha da cumeeira — sem
      # isso, o telhado nunca alcançaria a altura máxima de verdade, já
      # que ela normalmente cai no MEIO de uma aresta, não numa quina do
      # contorno original.
      def self.inserir_pontos_na_cumeeira(contorno, ridge_ponto, perpendicular)
        novo_contorno = []
        total = contorno.length

        total.times do |indice|
          p1 = contorno[indice]
          p2 = contorno[(indice + 1) % total]
          novo_contorno << p1

          d1 = ridge_ponto.vector_to(p1).dot(perpendicular)
          d2 = ridge_ponto.vector_to(p2).dot(perpendicular)
          # Ponta já SOBRE a cumeeira (ex.: a linha do eixo desenhada na
          # face cria vértices nela): não insere de novo. Sem isto, o erro
          # de arredondamento (d = ±1e-12) passava no teste de sinal e
          # duplicava o ponto — e a água com ponto repetido não vira face.
          next if d1.abs < TOLERANCIA_CRUZAMENTO || d2.abs < TOLERANCIA_CRUZAMENTO
          next unless (d1 * d2).negative? && (d1 - d2).abs > TOLERANCIA_CRUZAMENTO

          t = d1 / (d1 - d2)
          novo_contorno << Geom.linear_combination(1.0 - t, p1, t, p2)
        end

        novo_contorno
      end

      # Desloca um contorno fechado (Array de Point3d, horizontal) pra
      # dentro pela distância informada, tentando os dois sentidos
      # possíveis e ficando com o que reduz a área (== "pra dentro"). Se
      # não conseguir (contorno degenerado), devolve o contorno original
      # sem deslocar, para não travar a geração inteira por causa de um
      # segmento problemático.
      def self.deslocar_poligono_para_dentro(contorno, distancia)
        area_original = area_poligono(contorno)

        [1, -1].each do |sinal|
          candidato = deslocar_poligono(contorno, distancia * sinal)
          next if candidato.nil?
          return candidato if area_poligono(candidato) < area_original
        end

        contorno
      end

      # Mesma ideia de #deslocar_poligono_para_dentro, mas fica com o
      # candidato que AUMENTA a área (== "pra fora") — usado pelo beiral
      # do telhado (ver #criar_telhado_oitao).
      def self.deslocar_poligono_para_fora(contorno, distancia)
        area_original = area_poligono(contorno)

        [1, -1].each do |sinal|
          candidato = deslocar_poligono(contorno, distancia * sinal)
          next if candidato.nil?
          return candidato if area_poligono(candidato) > area_original
        end

        contorno
      end

      # Desloca cada aresta do contorno por `distancia` ao longo da sua
      # normal (perpendicular a ela, no plano horizontal) e reconstrói os
      # vértices como interseção das arestas deslocadas consecutivas —
      # técnica padrão de offset de polígono (mitra simples; não trata
      # casos extremos de auto-interseção em cantos muito reflexos).
      def self.deslocar_poligono(contorno, distancia)
        total = contorno.length
        arestas_deslocadas = Array.new(total)

        total.times do |indice|
          p1 = contorno[indice]
          p2 = contorno[(indice + 1) % total]
          direcao = p1.vector_to(p2)
          return nil if direcao.length.zero?

          direcao.normalize!
          normal = Z_AXIS.cross(direcao)
          return nil if normal.length.zero?

          normal.normalize!
          ponto_deslocado = p1.offset(normal, distancia)
          arestas_deslocadas[indice] = [ponto_deslocado, direcao]
        end

        novo_contorno = Array.new(total)
        total.times do |indice|
          anterior = arestas_deslocadas[(indice - 1) % total]
          atual = arestas_deslocadas[indice]

          if anterior[1].parallel?(atual[1])
            # Vértice "reto" (ex.: o ponto inserido em
            # #inserir_pontos_na_cumeeira, no meio de uma aresta original)
            # — as duas arestas deslocadas ficam paralelas, sem uma
            # interseção única. Desloca o vértice original direto em vez
            # de calcular interseção.
            normal = Z_AXIS.cross(atual[1])
            return nil if normal.length.zero?

            normal.normalize!
            novo_contorno[indice] = contorno[indice].offset(normal, distancia)
          else
            intersecao = Geom.intersect_line_line(anterior, atual)
            return nil if intersecao.nil?

            novo_contorno[indice] = intersecao
          end
        end

        novo_contorno
      end

      # Tenta criar uma face com os 4 pontos direto; se eles não formarem
      # um quadrilátero plano (comum perto de cantos "mitrados" quando o
      # contorno não está alinhado aos eixos globais — Entities#add_face
      # levanta "Points are not planar" nesse caso), divide em dois
      # triângulos, que são sempre planos por definição. Corrige a
      # orientação de cada face criada. Retorna quantas faces foram
      # criadas de fato (0, 1 ou 2).
      def self.criar_face_ou_triangular(entities, pontos, centro_segmento)
        face = begin
          entities.add_face(pontos)
        rescue StandardError
          # Não sei ao certo qual classe de exceção add_face levanta para
          # "Points are not planar" (não documentado explicitamente) — capturo
          # StandardError de propósito, largo, e caio pro fallback de
          # triângulos em qualquer caso, que é seguro de tentar de qualquer
          # forma.
          nil
        end

        if face
          corrigir_orientacao(face, centro_segmento)
          return 1
        end

        criadas = 0
        [[pontos[0], pontos[1], pontos[2]], [pontos[0], pontos[2], pontos[3]]].each do |triangulo|
          face_triangulo = entities.add_face(triangulo)
          next if face_triangulo.nil?

          corrigir_orientacao(face_triangulo, centro_segmento)
          criadas += 1
        end
        criadas
      end

      # Ponto médio 3D (X, Y e Z) de um conjunto de pontos.
      def self.centro_medio(pontos)
        soma_x = pontos.sum(&:x)
        soma_y = pontos.sum(&:y)
        soma_z = pontos.sum(&:z)
        total = pontos.length
        Geom::Point3d.new(soma_x / total, soma_y / total, soma_z / total)
      end

      # Garante que a face aponta pra LONGE de `centro_segmento` (o centro
      # do "bloquinho" de 8 cantos que essa face faz parte). Um sólido
      # fechado precisa que toda face aponte pra fora do volume que ela
      # ajuda a fechar — e como cada segmento da parede é localmente
      # convexo (mesmo quando o contorno inteiro da planta não é, por
      # causa dos cantos em "Z"), esse critério funciona igual para
      # externa/interna/topo/base, sem precisar de regra diferente por
      # tipo de face. Tentativas anteriores usando "longe do centro da
      # PLANTA inteira" ou fórmulas de vencimento/direção esperada por
      # tipo erraram justamente nos cantos côncavos e na casca interna —
      # ver histórico de testes em 2026-07-18.
      def self.corrigir_orientacao(face, centro_segmento)
        centroide_face = face.bounds.center
        direcao = centro_segmento.vector_to(centroide_face)
        produto = face.normal.dot(direcao)
        face.reverse! if produto.negative?
      end

      # Área COM SINAL de um polígono horizontal (fórmula do shoelace,
      # ignora Z, sem valor absoluto) — só o valor absoluto é usado
      # atualmente (ver #area_poligono), mas manter com sinal documenta a
      # fórmula original caso volte a ser útil (ex.: detectar vencimento).
      def self.area_com_sinal(contorno)
        soma = 0.0
        total = contorno.length
        total.times do |indice|
          p1 = contorno[indice]
          p2 = contorno[(indice + 1) % total]
          soma += (p1.x * p2.y) - (p2.x * p1.y)
        end
        soma / 2.0
      end

      # Área (valor absoluto) de um polígono horizontal — só usada para
      # decidir qual sentido de deslocamento é "pra dentro" em
      # #deslocar_poligono_para_dentro.
      def self.area_poligono(contorno)
        area_com_sinal(contorno).abs
      end
    end
  end
end
