# Diálogo "Esquadrias MF": escolhe Porta ou Janela, modelo e acabamento,
# mostra a prévia (montada ou desmontada) e insere no SketchUp.
# O formulário é montado a partir das MESMAS listas de campos do painel
# nativo (OpcoesComponente::CAMPOS e Porta::Geometria::CAMPOS), então os
# dois nunca divergem. A prévia vem de Previa (o mesmo plano que gera o 3D).

require 'json'

module MF
  module JanelaParametrica
    module EsquadriasDialog
      # Na janela, "venezianas" e "folhas de correr" viram o seletor de modelo.
      OCULTOS_JANELA = %i[venezianas folhas_correr].freeze

      def self.mostrar
        selecao = Sketchup.active_model.selection
        # Esquadria MF selecionada → abre para editar. Face fechando o vão →
        # medidas e posição vêm dela.
        @edicao = esquadria_selecionada(selecao)
        @vao = @edicao ? nil : Vao.ler(selecao)
        if @dialog&.visible?
          escutar_selecao(Sketchup.active_model)
          if @edicao
            @dialog.execute_script("editarEsquadria(#{edicao_para_js.to_json});")
          else
            @dialog.execute_script("definirVao(#{vao_para_js.to_json});")
          end
          @dialog.bring_to_front
          return @dialog
        end

        @dialog = UI::HtmlDialog.new(
          dialog_title: 'Esquadrias MF',
          preferences_key: 'MF_JanelaParametrica_Esquadrias',
          scrollable: false,
          resizable: true,
          width: 900,
          height: 640,
          min_width: 720,
          min_height: 520,
          style: UI::HtmlDialog::STYLE_DIALOG
        )
        @dialog.set_file(File.join(__dir__, 'esquadrias.html'))
        registrar_callbacks(@dialog)
        @dialog.set_on_closed { EsquadriasDialog.ao_fechar }
        escutar_selecao(Sketchup.active_model)
        @dialog.show
        @dialog
      end

      # --- Vão acompanhando a seleção -------------------------------------
      # Com o diálogo aberto, selecionar outra face no modelo já troca o vão
      # (medidas e prévia). Só reage a UMA face selecionada: selecionar a
      # esquadria encaixada (ou nada) mantém o vão atual.
      class ObservadorSelecao < Sketchup::SelectionObserver
        def onSelectionBulkChange(selecao)
          EsquadriasDialog.selecao_mudou(selecao)
        end

        def onSelectionAdded(selecao, _entidade)
          EsquadriasDialog.selecao_mudou(selecao)
        end
      end

      def self.escutar_selecao(model)
        @observador_selecao ||= ObservadorSelecao.new
        @selecao_observada&.remove_observer(@observador_selecao) rescue nil
        @selecao_observada = model.selection
        @selecao_observada.add_observer(@observador_selecao)
      end

      def self.ao_fechar
        @selecao_observada&.remove_observer(@observador_selecao) rescue nil
        @selecao_observada = nil
        @dialog = nil
      end

      def self.selecao_mudou(selecao)
        return unless @dialog&.visible?

        if (inst = esquadria_selecionada(selecao))
          return if inst == @edicao

          @edicao = inst
          @vao = nil
          @dialog.execute_script("editarEsquadria(#{edicao_para_js.to_json});")
          return
        end
        if selecao.empty?
          # Clicou no vazio: sai da edição (o próximo botão insere uma nova).
          return unless @edicao

          @edicao = nil
          @dialog.execute_script('sairDaEdicao();')
          return
        end
        return unless selecao.length == 1 && selecao.first.is_a?(Sketchup::Face)

        novo = Vao.ler(selecao)
        return if novo && @vao && novo[:face] == @vao[:face]

        @edicao = nil
        @vao = novo
        @dialog.execute_script("definirVao(#{vao_para_js.to_json});")
      rescue StandardError => e
        puts "Esquadrias MF: falha ao ler a seleção — #{e.class}: #{e.message}"
      end

      # --- Editar uma esquadria já inserida -------------------------------

      def self.esquadria_selecionada(selecao)
        return nil unless selecao.length == 1

        inst = selecao.first
        Ajuste.janela?(inst) ? inst : nil
      end

      # Parâmetros da esquadria nas unidades do formulário (cm / códigos).
      def self.edicao_para_js
        return nil unless @edicao&.valid?

        produto = Ajuste.produto_de(@edicao)
        params = produto.ler(@edicao)
        nome = produto == Porta::Geometria ? 'porta' : 'janela'
        if nome == 'janela'
          venez = params[:venezianas] == 1
          quatro = params[:folhas_correr] == 4
          params = params.merge(modelo_janela: venez ? (quatro ? 2 : 1) : (quatro ? 4 : 3))
        end
        { produto: nome, params: params, nome: @edicao.definition.name }
      end

      def self.editar(geometria, params)
        inst = @edicao
        raise ArgumentError, 'A esquadria selecionada não existe mais.' unless inst&.valid?

        model = inst.model
        model.start_operation('Editar esquadria MF', true)
        begin
          geometria.redesenhar(inst, params)
          model.commit_operation
        rescue StandardError
          model.abort_operation
          raise
        end
        Geometria.limpar_orfas_apos_commit(model)
        inst
      end

      # Os blocos só repassam para métodos do módulo: assim uma recarga do
      # código (Live Debug) vale também para um diálogo que já estava aberto
      # — um bloco guardado com a lógica dentro continuaria com a versão
      # antiga (foi o "wrong number of arguments" depois de uma recarga).
      def self.registrar_callbacks(dialog)
        dialog.add_action_callback('pronto') { |_ctx| EsquadriasDialog.ao_pronto(dialog) }
        dialog.add_action_callback('previa') { |_ctx, json| EsquadriasDialog.ao_previa(dialog, json) }
        dialog.add_action_callback('inserir') { |_ctx, json| EsquadriasDialog.ao_inserir(dialog, json) }
        dialog.add_action_callback('fechar') { |_ctx| dialog.close }
      end

      # A página avisa quando carregou; só então recebe a configuração.
      def self.ao_pronto(dialog)
        dialog.execute_script("iniciar(#{configuracao.to_json});")
      end

      def self.ao_previa(dialog, json)
        produto, params = ler_pedido(json)
        dados = produto == 'porta' ? Previa.porta(params) : Previa.janela(params)
        dialog.execute_script("desenhar(#{dados.to_json});")
      rescue ArgumentError => e
        dialog.execute_script("mostrarErro(#{e.message.to_json});")
      rescue StandardError => e
        dialog.execute_script("mostrarErro(#{"Erro inesperado: #{e.message}".to_json});")
      end

      def self.ao_inserir(dialog, json)
        produto, params = ler_pedido(json)
        geometria, titulo = produto == 'porta' ? [Porta::Geometria, 'Porta de Madeira'] : [Geometria, 'Janela de Madeira']
        if JSON.parse(json)['editar'] && @edicao&.valid? && Ajuste.produto_de(@edicao) == geometria
          inst = editar(geometria, params)
          dialog.execute_script("mostrarStatus(#{"#{titulo.split.first} atualizada (#{inst.definition.name}).".to_json});")
        elsif @vao && @vao[:face]
          inserir_no_vao(geometria, params)
          @vao = nil
          dialog.execute_script("definirVao(null);")
          dialog.execute_script("mostrarStatus(#{"#{titulo.split.first} encaixada no vão.".to_json});")
        else
          JanelaParametrica.inserir(geometria, titulo, params)
          dialog.execute_script("mostrarStatus(#{"#{titulo.split.first} inserida — posicione com a ferramenta Mover.".to_json});")
        end
      rescue ArgumentError => e
        dialog.execute_script("mostrarErro(#{e.message.to_json});")
      rescue StandardError => e
        dialog.execute_script("mostrarErro(#{"Erro inesperado: #{e.message}".to_json});")
      end

      # Encaixa no vão: eixos da face (X ao longo dela, Y para dentro, Z para
      # cima), origem no canto inferior esquerdo visto de fora, na face
      # interna da parede. A face auxiliar é sempre apagada, grudada no mesmo
      # desfazer da criação.
      def self.inserir_no_vao(geometria, params)
        face = @vao[:face]
        raise ArgumentError, 'A face do vão não existe mais — selecione de novo e reabra.' unless face.valid?

        padrao = (geometria == Geometria ? Formulas::PADRAO : Porta::Formulas::PADRAO)[:profundidade]
        geo = Vao.geometria(face, (params[:profundidade] || padrao).cm)
        model = face.model
        inst = geometria.criar(face.parent.entities, geo[:transformacao], params)
        if face.valid?
          model.start_operation('Apagar face do vão', true, false, true)
          face.erase!
          model.commit_operation
        end
        model.selection.clear
        model.selection.add(inst)
        inst
      end

      def self.vao_para_js
        return nil unless @vao
        return { erro: @vao[:erro] } if @vao[:erro]

        @vao.slice(:largura, :altura, :profundidade, :aviso)
      end

      # JSON do formulário → [produto, params com chaves símbolo e números].
      def self.ler_pedido(json)
        dados = JSON.parse(json)
        produto = dados['produto'] == 'porta' ? 'porta' : 'janela'
        params = dados['params'].to_h { |k, v| [k.to_sym, Float(v.to_s.tr(',', '.'), exception: false)] }.compact
        if produto == 'janela'
          modelo = Previa::MODELOS_JANELA.fetch(params.delete(:modelo_janela).to_i) { Previa::MODELOS_JANELA[1] }
          params.merge!(modelo[1])
        end
        validos = (produto == 'porta' ? Porta::Formulas::PADRAO : Formulas::PADRAO).keys
        [produto, params.slice(*validos)]
      end

      def self.campos_para_js(campos, padrao, ocultos = [])
        campos.reject { |k, _| ocultos.include?(k) }.map do |chave, (_, rotulo, tipo, opcoes)|
          {
            chave: chave, rotulo: rotulo, tipo: tipo, padrao: padrao[chave],
            opcoes: opcoes ? opcoes.split('&').reject(&:empty?).map { |par| nome, valor = par.split('='); [valor.to_i, nome] } : nil
          }
        end
      end

      def self.configuracao
        {
          vao: vao_para_js,
          edicao: edicao_para_js,
          janela: {
            titulo: 'Janela',
            modelos: Previa::MODELOS_JANELA.map { |id, (nome, _)| [id, nome] },
            campos: campos_para_js(OpcoesComponente::CAMPOS, Formulas::PADRAO, OCULTOS_JANELA)
          },
          porta: {
            titulo: 'Porta',
            campos: campos_para_js(Porta::Geometria::CAMPOS, Porta::Formulas::PADRAO)
          }
        }
      end
    end
  end
end
