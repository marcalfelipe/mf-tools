# Validação de seleção: exige 1 ou 2 faces de referência + 2 ou 3 arestas
# paralelas entre si. Com 2 arestas, são as extremidades do vão do oitão
# (cumeeira fica automaticamente no meio — comportamento original). Com 3,
# a extra é o EIXO da cumeeira, escolhido manualmente pelo usuário, que
# pode ficar fora do centro (oitão assimétrico — ver core/geometria.rb e
# core/calculos.rb#altura_oitao_com_eixo; pedido pelo usuário em
# 2026-10-20).
#
# Duas faces (em vez de uma) acontecem no uso normal desse recurso: pra
# marcar o eixo, o usuário desenha uma linha CRUZANDO a face original com
# a ferramenta Linha — e o SketchUp sempre divide a face original em duas
# nesse caso (não tem como desenhar uma aresta atravessando uma face sem
# dividi-la). Em vez de pedir pro usuário desfazer isso, #contorno_unificado
# reconstrói o contorno externo original a partir das duas metades.
#
# Depende de Sketchup::Selection/Face/Edge/Vertex — só roda dentro do
# SketchUp.

module MF
  module OitaoTelhados
    module Selecao
      # Retorna [true, {face:, contorno:, aresta1:, aresta2:, eixo:}] se a
      # seleção for válida, ou [false, mensagem] caso contrário. `face` é
      # sempre uma única Sketchup::Face (a primeira, se havia duas — serve
      # só pra achar o grupo/componente pai); `contorno` é o Array de
      # Point3d do contorno externo JÁ RECONSTRUÍDO, pronto pra usar em
      # core/geometria.rb — some a necessidade de geometria.rb saber se
      # veio de uma face só ou de duas metades. `eixo` é nil quando só 2
      # arestas foram selecionadas. Não altera a seleção.
      def self.validar_face_e_arestas(model)
        sel = model.selection
        if sel.empty?
          return [false, 'Selecione a face de referência (ou as duas metades, se a linha do eixo dividiu a face) e as arestas do vão.']
        end

        faces = sel.grep(Sketchup::Face)
        arestas = sel.grep(Sketchup::Edge)

        unless [1, 2].include?(faces.length)
          return [false, 'Selecione uma face de referência (ou duas, se a linha do eixo da cumeeira dividiu a face ao meio).']
        end
        unless [2, 3].include?(arestas.length)
          return [false, 'Selecione as duas arestas do vão (e, opcionalmente, mais uma linha como eixo da cumeeira).']
        end
        if faces.length == 2 && arestas.length != 3
          return [false, 'Com a face dividida em duas, selecione também a linha divisória, como eixo da cumeeira.']
        end

        outras = sel.length - faces.length - arestas.length
        if outras.positive?
          return [false, "A seleção contém #{outras} entidade(s) além da face e das arestas. Selecione só essas."]
        end

        direcao_referencia = arestas.first.line[1]
        unless arestas.all? { |aresta| aresta.line[1].parallel?(direcao_referencia) }
          return [false, 'Todas as arestas selecionadas (vão e eixo da cumeeira, se houver) precisam ser paralelas entre si.']
        end

        resultado = { eixo: nil }

        if arestas.length == 2
          resultado[:aresta1], resultado[:aresta2] = arestas
        else
          # Não dá pra saber pela ORDEM de seleção qual das 3 é o eixo do
          # meio — ordena pela posição ao longo da perpendicular (mesmo
          # vetor usado em core/geometria.rb) e fica com a do meio.
          perpendicular = Z_AXIS.cross(direcao_referencia)
          if perpendicular.length.zero?
            return [false, 'Não foi possível determinar a direção perpendicular das arestas selecionadas.']
          end

          perpendicular.normalize!
          origem = arestas.first.start.position
          ordenadas = arestas.sort_by { |aresta| origem.vector_to(aresta.start.position).dot(perpendicular) }
          resultado[:aresta1], resultado[:eixo], resultado[:aresta2] = ordenadas
        end

        if faces.length == 1
          resultado[:face] = faces.first
          resultado[:contorno] = faces.first.outer_loop.vertices.map(&:position)
        else
          face1, face2 = faces
          unless face1.parent == face2.parent
            return [false, 'As duas faces selecionadas precisam estar no mesmo grupo/componente.']
          end
          unless face1.normal.parallel?(face2.normal)
            return [false, 'As duas metades da face selecionada precisam ser coplanares (mesma direção).']
          end

          contorno = contorno_unificado(face1, face2, resultado[:eixo])
          if contorno.nil?
            return [false, 'Não foi possível reconstruir o contorno a partir das duas metades da face — confira se a linha do eixo selecionada é realmente a que divide essa face em duas.']
          end

          resultado[:face] = face1
          resultado[:contorno] = contorno
        end

        [true, resultado]
      end

      # Reconstrói o contorno externo de UM polígono a partir de duas
      # faces coplanares e adjacentes que compartilham `aresta_divisoria`
      # (o próprio eixo escolhido pelo usuário). Remove essa aresta do
      # conjunto de arestas de borda das duas faces e encadeia o que sobra
      # num único laço fechado — mesma ideia de "apagar a aresta interna
      # funde as duas faces de volta em uma", só que sem alterar o modelo
      # de verdade. Retorna um Array de Point3d, ou nil se as faces não
      # formarem um laço fechado válido depois de remover essa aresta
      # (ex.: a aresta escolhida não é realmente a que divide essa face).
      def self.contorno_unificado(face1, face2, aresta_divisoria)
        arestas = (face1.outer_loop.edges + face2.outer_loop.edges).uniq - [aresta_divisoria]
        return nil if arestas.empty?

        restantes = arestas.dup
        primeira = restantes.shift
        inicio = primeira.start
        atual = primeira.end
        pontos = [inicio.position]

        until atual == inicio
          pontos << atual.position
          indice = restantes.find_index { |aresta| aresta.start == atual || aresta.end == atual }
          return nil if indice.nil?

          proxima = restantes.delete_at(indice)
          atual = proxima.start == atual ? proxima.end : proxima.start
        end

        return nil unless restantes.empty?

        pontos
      end
    end
  end
end
