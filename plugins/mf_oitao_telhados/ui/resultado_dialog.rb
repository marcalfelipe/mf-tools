# Painel de resultado — UI::HtmlDialog, padrão "pronto" (ver
# .claude/skills/sketchup-ruby-plugin-developer/references/user-interface.md):
# só chama execute_script depois que a página avisa que carregou.

require 'json'

module MF
  module OitaoTelhados
    module ResultadoDialog
      # resultado: Hash com chaves :vao, :folga, :vao_com_folga, :metade,
      # :inclinacao, :altura — todas já formatadas como String.
      #
      # O botão único "Gerar Telhado" do painel dispara o callback
      # 'gerar_telhado', que revalida a SELEÇÃO ATUAL (não guarda a face/
      # arestas de quando o painel abriu — o usuário pode ter mudado a
      # seleção enquanto o painel não-modal estava aberto) e delega para
      # Comando.gerar_oitao_completo, que gera parede E telhado juntos
      # (antes eram dois botões separados — unificado a pedido do
      # usuário).
      def self.mostrar(resultado)
        dialog = UI::HtmlDialog.new(
          dialog_title: 'Oitão — Altura',
          preferences_key: 'MF_OitaoTelhados_Altura',
          scrollable: false,
          resizable: true,
          width: 320,
          height: 380,
          style: UI::HtmlDialog::STYLE_DIALOG
        )
        dialog.set_file(File.join(__dir__, 'resultado.html'))
        dialog.add_action_callback('fechar') { |_action_context| dialog.close }
        dialog.add_action_callback('pronto') { |_action_context|
          dialog.execute_script("mostrarResultado(#{resultado.to_json});")
        }
        # 'recalcular' e 'gerar_telhado' recebem os valores ATUAIS dos
        # campos editáveis (inclinação em %, beiral POR LADO em cm) direto
        # do JavaScript — ver ui/resultado.html#lerParametros. Nenhum dos
        # dois reabre a seleção guardada de quando o painel foi aberto:
        # Comando.* revalida a seleção atual do modelo a cada chamada.
        dialog.add_action_callback('recalcular') { |_action_context, inclinacao_percentual, beiral_por_lado_cm|
          novo_resultado = Comando.calcular_altura_oitao(
            inclinacao_percentual: inclinacao_percentual,
            beiral_por_lado_cm: beiral_por_lado_cm,
            mostrar_painel: false
          )
          dialog.execute_script("mostrarResultado(#{novo_resultado.to_json});") if novo_resultado
        }
        dialog.add_action_callback('gerar_telhado') { |_action_context, inclinacao_percentual, beiral_por_lado_cm|
          mensagem = Comando.gerar_oitao_completo(
            inclinacao_percentual: inclinacao_percentual,
            beiral_por_lado_cm: beiral_por_lado_cm
          )
          dialog.execute_script("mostrarStatusGeracao(#{mensagem.to_json});")
        }
        dialog.show
        dialog
      end
    end
  end
end
