# Paleta (toolbar) compartilhada entre os plugins MF deste projeto — pedido
# do usuário em 2026-10-24: em vez de cada plugin criar sua própria toolbar
# separada (como "Oitão — Telhados" fazia antes), todos publicam seus
# comandos NESTA única toolbar "MF — Ferramentas".
#
# Só este arquivo cria o objeto Toolbar (memoizado em @toolbar — sempre o
# mesmo objeto depois da primeira chamada, mesmo que este arquivo seja
# recarregado via dev-loop). Cada plugin consumidor (ex.:
# mf_oitao_telhados/core.rb, mf_to_cad/core.rb) só precisa:
#
#   MF::Paleta.toolbar.add_item(cmd)
#   MF::Paleta.toolbar.restore
#
# Chamar `restore` de novo em cada plugin é proposital e inofensivo (a API
# do SketchUp aceita chamadas repetidas) — assim nenhum plugin depende da
# ORDEM de carregamento dos outros pra garantir que a toolbar apareça.

require 'sketchup.rb'

module MF
  module Paleta
    NOME = 'MF — Ferramentas'

    def self.toolbar
      @toolbar ||= ::UI::Toolbar.new(NOME)
    end

    # Submenu compartilhado em Extensões: chamar add_submenu com o mesmo
    # nome em cada plugin criaria um submenu "Atalhos MF" por plugin.
    def self.menu
      @menu ||= ::UI.menu('Extensions').add_submenu('Atalhos MF')
    end
  end
end
