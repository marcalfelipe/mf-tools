# Ponto de entrada: monta o menu/toolbar do comando "Calcular Altura".
# A lógica em si fica em core/comando.rb (recarregável em desenvolvimento
# via o botão do mf_live_debug — ver README.md). Este arquivo só registra
# a interface, e só deve rodar uma vez por sessão do SketchUp — rodar de
# novo duplicaria o menu/toolbar (por isso o guard `unless file_loaded?`).
#
# O botão vai na paleta COMPARTILHADA "MF — Ferramentas" (mf_paleta), não
# numa toolbar própria — pedido do usuário em 2026-10-24, pra reunir os
# plugins deste projeto num só lugar.

require 'sketchup.rb'
Sketchup.require(File.join(__dir__, '..', 'mf_paleta', 'core'))

module MF
  module OitaoTelhados
    unless file_loaded?(__FILE__)
      Sketchup.require(File.join(__dir__, 'core', 'calculos'))
      Sketchup.require(File.join(__dir__, 'core', 'selecao'))
      Sketchup.require(File.join(__dir__, 'core', 'geometria'))
      Sketchup.require(File.join(__dir__, 'core', 'comando'))
      Sketchup.require(File.join(__dir__, 'ui', 'resultado_dialog'))

      # Nunca nomeie um módulo próprio "UI" — ofuscaria o UI real da API
      # dentro deste namespace.
      def self.icone(nome, tamanho)
        File.join(__dir__, 'icons', "#{nome}_#{tamanho}.png")
      end

      def self.criar_interface
        cmd = ::UI::Command.new('Oitão — Calcular Altura') { Comando.calcular_altura_oitao }
        cmd.tooltip = 'Calcula a altura do oitão a partir da face e das duas arestas do vão selecionadas'
        cmd.status_bar_text =
          'Selecione a face de referência e as duas arestas paralelas do vão (e, opcionalmente, o eixo da cumeeira) antes de usar este comando.'
        cmd.small_icon = icone('oitao', 24)
        cmd.large_icon = icone('oitao', 32)
        cmd.set_validation_proc {
          Sketchup.active_model ? MF_ENABLED : MF_DISABLED
        }

        menu = ::UI.menu('Extensions').add_submenu('Oitão — Telhados')
        menu.add_item(cmd)

        MF::Paleta.toolbar.add_item(cmd)
        MF::Paleta.toolbar.restore
      end

      criar_interface

      file_loaded(__FILE__)
    end
  end
end
