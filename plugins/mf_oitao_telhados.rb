# Carregador raiz — "Oitão — Telhados".
#
# Calcula a altura do oitão e gera a parede do oitão e o telhado de duas
# águas (com espessura e beiral) a partir de uma face e duas arestas
# paralelas selecionadas.
#
# Copie este arquivo + as pastas mf_oitao_telhados/ e mf_paleta/ para a
# pasta Plugins do SketchUp, ou instale o .rbz pelo Gerenciador de Extensões.

require 'sketchup.rb'
require 'extensions.rb'

module MF
  module OitaoTelhados
    unless file_loaded?(__FILE__)
      extensao = SketchupExtension.new(
        'Oitão — Telhados',
        File.join(__dir__, 'mf_oitao_telhados', 'core')
      )
      extensao.creator     = 'MF Tools'
      extensao.version     = '0.2.1'
      extensao.copyright   = '2026 MF Tools — GPL-3.0'
      extensao.description =
        'Calcula a altura do oitão e gera a parede do oitão e o telhado de ' \
        'duas águas (com espessura e beiral) a partir de uma face e duas ' \
        'arestas paralelas selecionadas.'

      Sketchup.register_extension(extensao, true)
      file_loaded(__FILE__)
    end
  end
end
