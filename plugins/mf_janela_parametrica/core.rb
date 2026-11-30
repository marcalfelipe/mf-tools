require 'sketchup.rb'
Sketchup.require(File.join(__dir__, '..', 'mf_paleta', 'core'))

module MF
  module JanelaParametrica
    Sketchup.require(File.join(__dir__, 'core', 'dentaku'))
    Sketchup.require(File.join(__dir__, 'core', 'formulas'))
    Sketchup.require(File.join(__dir__, 'core', 'verificacao'))
    Sketchup.require(File.join(__dir__, 'core', 'opcoes_componente'))
    Sketchup.require(File.join(__dir__, 'core', 'geometria'))
    Sketchup.require(File.join(__dir__, 'core', 'ajuste'))
    Sketchup.require(File.join(__dir__, 'core', 'porta', 'formulas'))
    Sketchup.require(File.join(__dir__, 'core', 'porta', 'verificacao'))
    Sketchup.require(File.join(__dir__, 'core', 'porta', 'geometria'))
    Sketchup.require(File.join(__dir__, 'core', 'portinhola', 'formulas'))
    Sketchup.require(File.join(__dir__, 'core', 'portinhola', 'geometria'))
    Sketchup.require(File.join(__dir__, 'core', 'produto_simples'))
    Sketchup.require(File.join(__dir__, 'core', 'persiana_integrada'))
    Sketchup.require(File.join(__dir__, 'core', 'aluminio3', 'formulas'))
    Sketchup.require(File.join(__dir__, 'core', 'aluminio3', 'geometria'))
    Sketchup.require(File.join(__dir__, 'core', 'janela_aluminio', 'formulas'))
    Sketchup.require(File.join(__dir__, 'core', 'janela_aluminio', 'geometria'))
    Sketchup.require(File.join(__dir__, 'core', 'pantografica', 'formulas'))
    Sketchup.require(File.join(__dir__, 'core', 'pantografica', 'geometria'))
    Sketchup.require(File.join(__dir__, 'core', 'banheiro', 'formulas'))
    Sketchup.require(File.join(__dir__, 'core', 'banheiro', 'geometria'))
    Sketchup.require(File.join(__dir__, 'core', 'previa'))
    Sketchup.require(File.join(__dir__, 'core', 'vao'))
    Sketchup.require(File.join(__dir__, 'ui', 'conta_gotas'))
    Sketchup.require(File.join(__dir__, 'ui', 'esquadrias_dialog'))

    # O Ajuste (Escala / Opções do componente / desfazer seguro) atende a
    # janela e a porta.
    Ajuste.registrar(Porta::Geometria)
    Ajuste.registrar(Portinhola::Geometria)
    Ajuste.registrar(Aluminio3::Geometria)
    Ajuste.registrar(Pantografica::Geometria)
    Ajuste.registrar(Banheiro::Geometria)
    Ajuste.registrar(JanelaAluminio::Geometria)
    Ajuste.instalar

    # Insere a esquadria no contexto em edição, no ponto para onde a câmera
    # aponta (no chão), já selecionada e com a ferramenta Mover — depois o
    # usuário ajusta pelas Opções do componente ou pela Escala.
    # ArgumentError (medida inválida) sobe para quem chamou mostrar.
    def self.inserir(produto, _titulo, params = {})
      model = Sketchup.active_model
      alvo = model.active_view.camera.target
      ponto = Geom::Point3d.new(alvo.x, alvo.y, 0)
      inst = produto.criar(model.active_entities, Geom::Transformation.new(ponto), params)
      model.selection.clear
      model.selection.add(inst)
      Sketchup.send_action('selectMoveTool:')
      inst
    end

    def self.inserir_com_aviso(produto, titulo)
      inserir(produto, titulo)
    rescue ArgumentError => e
      UI.messagebox("#{titulo}: #{e.message}")
    end

    unless file_loaded?(__FILE__)
      # Botão único na barra: abre o diálogo (porta ou janela, modelos,
      # acabamento, prévia montada/desmontada, inserir).
      esquadrias = ::UI::Command.new('Esquadrias MF') { EsquadriasDialog.mostrar }
      esquadrias.tooltip = 'Esquadrias MF — porta ou janela paramétrica, com prévia'
      esquadrias.status_bar_text = 'Escolha porta ou janela, modelo e acabamento; veja a prévia e insira no modelo.'
      esquadrias.small_icon = File.join(__dir__, 'icons', 'esquadrias_24.png')
      esquadrias.large_icon = File.join(__dir__, 'icons', 'esquadrias_32.png')

      # Inserção direta (padrão), só no menu.
      janela = ::UI::Command.new('Janela de Madeira (padrão)') { inserir_com_aviso(Geometria, 'Janela de Madeira') }
      janela.small_icon = File.join(__dir__, 'icons', 'janela_madeira_24.png')
      janela.large_icon = File.join(__dir__, 'icons', 'janela_madeira_32.png')
      porta = ::UI::Command.new('Porta de Madeira (padrão)') { inserir_com_aviso(Porta::Geometria, 'Porta de Madeira') }
      porta.small_icon = File.join(__dir__, 'icons', 'porta_madeira_24.png')
      porta.large_icon = File.join(__dir__, 'icons', 'porta_madeira_32.png')

      MF::Paleta.menu.add_item(esquadrias)
      MF::Paleta.menu.add_item(janela)
      MF::Paleta.menu.add_item(porta)
      MF::Paleta.toolbar.add_item(esquadrias)
      MF::Paleta.toolbar.restore

      file_loaded(__FILE__)
    end

    # Trava própria: a portinhola entrou depois — assim o "Recarregar Código
    # (dev)" cria o item numa sessão em que o menu do Esquadrias já existia.
    unless file_loaded?('mf_janela_parametrica/portinhola_menu')
      portinhola = ::UI::Command.new("Portinhola de Alumínio (caixa d'água)") { JanelaParametrica.inserir_com_aviso(Portinhola::Geometria, 'Portinhola de Alumínio') }
      portinhola.status_bar_text = 'Portinhola 60x60 de alumínio (veneziana fixa, 2 dobradiças, fecho). Medidas, cor e lado pelas Opções do componente.'
      MF::Paleta.menu.add_item(portinhola)
      file_loaded('mf_janela_parametrica/portinhola_menu')
    end
  end
end
