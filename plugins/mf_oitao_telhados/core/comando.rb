# Lógica dos comandos "Oitão — Calcular Altura" e "Gerar Parede do Oitão",
# separada de core.rb DE PROPÓSITO: este arquivo não tem nenhuma chamada
# de nível de módulo (só
# `def self.algo`), então pode ser recarregado a qualquer momento via
# `load` (ver mf_live_debug/core/recarregador.rb) sem duplicar menu/
# toolbar — diferente de core.rb, que registra a interface e só deve
# rodar uma vez por sessão do SketchUp.

module MF
  module OitaoTelhados
    module Comando
      # inclinacao_percentual: "35" significa 35% (rise/run), não graus.
      # beiral_por_lado_cm: folga aplicada de CADA lado do vão — a folga
      # total somada ao vão é 2× isso (ver ui/resultado.html: o painel só
      # mostra/edita o valor por lado, pra bater com como o usuário mede na
      # obra). mostrar_painel: false é usado pelo botão "Recalcular" do
      # próprio painel (ui/resultado_dialog.rb#recalcular) — nesse caso o
      # painel já está aberto, só precisa dos novos valores, não de uma
      # segunda janela. Retorna o Hash de resultado (String, já formatado
      # pra exibição), ou nil se a seleção era inválida.
      def self.calcular_altura_oitao(inclinacao_percentual: 35.0, beiral_por_lado_cm: 50.0, mostrar_painel: true)
        model = Sketchup.active_model
        valido, resultado_ou_mensagem = Selecao.validar_face_e_arestas(model)

        unless valido
          UI.messagebox(resultado_ou_mensagem)
          return nil
        end

        aresta1 = resultado_ou_mensagem[:aresta1]
        aresta2 = resultado_ou_mensagem[:aresta2]
        eixo = resultado_ou_mensagem[:eixo]

        inclinacao = inclinacao_percentual / 100.0
        folga_pol = (beiral_por_lado_cm * 2.0) / Calculos::POLEGADA_EM_CM

        # Distância perpendicular entre as duas arestas paralelas: ponto de
        # uma aresta até a RETA da outra (Point3d#distance_to_line) — ver
        # references/coordinates-and-transformations.md da Skill sobre por
        # que isso é diferente de Point3d#distance (que seria ponto a
        # ponto, não perpendicular entre retas). Com eixo selecionado
        # (cumeeira fora do centro), usa Calculos.altura_oitao_com_eixo —
        # ver core/geometria.rb#resolver_cumeeira sobre a diferença.
        if eixo.nil?
          vao_arestas_pol = aresta1.start.position.distance_to_line(aresta2.line)
          c = Calculos.altura_oitao(vao_arestas_pol, folga_pol: folga_pol, inclinacao: inclinacao)
          resultado = {
            vao: c[:vao_arestas_pol].to_l.to_s,
            folga: c[:folga_pol].to_l.to_s,
            vao_com_folga: c[:vao_com_folga_pol].to_l.to_s,
            metade: c[:metade_pol].to_l.to_s,
            inclinacao: "#{(c[:inclinacao] * 100).round}%",
            altura: c[:altura_pol].to_l.to_s
          }
        else
          distancia1_pol = aresta1.start.position.distance_to_line(eixo.line)
          distancia2_pol = aresta2.start.position.distance_to_line(eixo.line)
          c = Calculos.altura_oitao_com_eixo(distancia1_pol, distancia2_pol, folga_pol: folga_pol, inclinacao: inclinacao)
          resultado = {
            vao: (distancia1_pol + distancia2_pol).to_l.to_s,
            folga: c[:folga_pol].to_l.to_s,
            vao_com_folga: (c[:distancia_referencia_pol] * 2).to_l.to_s,
            metade: c[:distancia_referencia_pol].to_l.to_s,
            inclinacao: "#{(c[:inclinacao] * 100).round}%",
            altura: c[:altura_pol].to_l.to_s
          }
        end

        puts '--- Oitão — Altura ---'
        resultado.each { |chave, valor| puts "#{chave}: #{valor}" }

        Sketchup.status_text = "Altura do oitão: #{resultado[:altura]}"

        ResultadoDialog.mostrar(resultado) if mostrar_painel
        resultado
      end

      # Chamado pelo botão "Gerar Parede do Oitão" do painel de resultado.
      # Revalida a seleção ATUAL (o painel não é modal — o usuário pode ter
      # mudado a seleção desde que abriu). Retorna uma String de status
      # para o painel mostrar; não levanta exceção.
      def self.gerar_parede_oitao(inclinacao_percentual: 35.0, beiral_por_lado_cm: 50.0)
        model = Sketchup.active_model
        valido, resultado_ou_mensagem = Selecao.validar_face_e_arestas(model)
        return "Seleção inválida: #{resultado_ou_mensagem}" unless valido

        face = resultado_ou_mensagem[:face]
        contorno = resultado_ou_mensagem[:contorno]
        aresta1 = resultado_ou_mensagem[:aresta1]
        aresta2 = resultado_ou_mensagem[:aresta2]
        eixo = resultado_ou_mensagem[:eixo]

        inclinacao = inclinacao_percentual / 100.0
        folga_pol = (beiral_por_lado_cm * 2.0) / Calculos::POLEGADA_EM_CM

        grupo = Geometria.criar_parede_oitao(model, face, contorno, aresta1, aresta2, eixo: eixo,
                                              folga_pol: folga_pol, inclinacao: inclinacao)
        return 'Não foi possível gerar a parede — veja a mensagem de erro.' if grupo.nil?

        "Parede criada: grupo \"#{grupo.name}\"."
      rescue StandardError => e
        "Erro: #{e.message}"
      end

      # Chamado pelo botão "Gerar Telhado do Oitão" do painel de
      # resultado. Mesma lógica do #gerar_parede_oitao: revalida a
      # seleção atual, converte os valores do painel (%, cm por lado) pra
      # unidades internas, e delega pra Geometria.
      def self.gerar_telhado_oitao(inclinacao_percentual: 35.0, beiral_por_lado_cm: 50.0)
        model = Sketchup.active_model
        valido, resultado_ou_mensagem = Selecao.validar_face_e_arestas(model)
        return "Seleção inválida: #{resultado_ou_mensagem}" unless valido

        face = resultado_ou_mensagem[:face]
        contorno = resultado_ou_mensagem[:contorno]
        aresta1 = resultado_ou_mensagem[:aresta1]
        aresta2 = resultado_ou_mensagem[:aresta2]
        eixo = resultado_ou_mensagem[:eixo]

        inclinacao = inclinacao_percentual / 100.0
        folga_pol = (beiral_por_lado_cm * 2.0) / Calculos::POLEGADA_EM_CM

        grupo = Geometria.criar_telhado_oitao(model, face, contorno, aresta1, aresta2, eixo: eixo,
                                               folga_pol: folga_pol, inclinacao: inclinacao)
        return 'Não foi possível gerar o telhado — veja a mensagem de erro.' if grupo.nil?

        "Telhado criado: grupo \"#{grupo.name}\"."
      rescue StandardError => e
        "Erro: #{e.message}"
      end

      # Chamado pelo único botão "Gerar Telhado" do painel — gera a
      # PAREDE e o TELHADO numa tacada só (antes eram dois botões
      # separados; unificado a pedido do usuário). Chama Geometria
      # diretamente (em vez de reaproveitar #gerar_parede_oitao/
      # #gerar_telhado_oitao) pra não precisar interpretar as Strings de
      # status delas nem revalidar a seleção duas vezes. Se a parede
      # falhar, nem tenta o telhado.
      def self.gerar_oitao_completo(inclinacao_percentual: 35.0, beiral_por_lado_cm: 50.0)
        model = Sketchup.active_model
        valido, resultado_ou_mensagem = Selecao.validar_face_e_arestas(model)
        return "Seleção inválida: #{resultado_ou_mensagem}" unless valido

        face = resultado_ou_mensagem[:face]
        contorno = resultado_ou_mensagem[:contorno]
        aresta1 = resultado_ou_mensagem[:aresta1]
        aresta2 = resultado_ou_mensagem[:aresta2]
        eixo = resultado_ou_mensagem[:eixo]

        inclinacao = inclinacao_percentual / 100.0
        folga_pol = (beiral_por_lado_cm * 2.0) / Calculos::POLEGADA_EM_CM

        grupo_parede = Geometria.criar_parede_oitao(model, face, contorno, aresta1, aresta2, eixo: eixo,
                                                      folga_pol: folga_pol, inclinacao: inclinacao)
        return 'Não foi possível gerar a parede — veja a mensagem de erro.' if grupo_parede.nil?

        grupo_telhado = Geometria.criar_telhado_oitao(model, face, contorno, aresta1, aresta2, eixo: eixo,
                                                        folga_pol: folga_pol, inclinacao: inclinacao)
        return 'Parede criada, mas não foi possível gerar o telhado — veja a mensagem de erro.' if grupo_telhado.nil?

        "Parede e telhado criados: grupos \"#{grupo_parede.name}\" e \"#{grupo_telhado.name}\"."
      rescue StandardError => e
        "Erro: #{e.message}"
      end
    end
  end
end
