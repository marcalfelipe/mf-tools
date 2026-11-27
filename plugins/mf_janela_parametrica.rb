# Carregador raiz — "Esquadrias MF" (janelas e portas paramétricas de madeira).
#
# Copie este arquivo + as pastas mf_janela_parametrica/ e mf_paleta/ para a
# pasta Plugins do SketchUp, ou instale o .rbz pelo Gerenciador de Extensões.

require 'sketchup.rb'
require 'extensions.rb'

module MF
  module JanelaParametrica
    unless file_loaded?(__FILE__)
      extensao = SketchupExtension.new(
        'Esquadrias MF',
        File.join(__dir__, 'mf_janela_parametrica', 'core')
      )
      extensao.creator     = 'MF Tools'
      extensao.version     = '1.1.0'
      extensao.copyright   = '2026 MF Tools — GPL-3.0'
      extensao.description =
        'Janelas (comum de correr e de banheiro maxim-ar), portas externas e ' \
        'internas, portas-balcão (madeira de correr, pantográfica, alumínio 3 ' \
        'folhas) e portinhola de alumínio, paramétricas. Diálogo com prévia ' \
        'clicável, encaixe automático no vão e edição pelas Opções do ' \
        'componente ou pela Escala.'

      Sketchup.register_extension(extensao, true)
      file_loaded(__FILE__)
    end
  end
end
