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
      OCULTOS_JANELA = %i[balcao].freeze
      # Porta-balcão = janela com balcao = 1 (sem pingadeira: não tem peitoril).
      OCULTOS_BALCAO = %i[balcao pingadeira modelo].freeze

      # Janela / porta-balcão de correr: com acabamento de alumínio, a linha
      # escolhe a geometria — 1 = espessa (caixaria da parede inteira, como a
      # de madeira), 2 = simples (perfil fino do alumínio comum).
      CAMPO_LINHA = { linha: ['Linha', 'Linha do alumínio', :lista, '&Espessa (parede inteira)=1&Simples (perfil fino)=2&'] }.freeze
      LINHA_SIMPLES = 2
      # Porta interna: um modelo só de folha (lisa, maçaneta, sem moldura).
      OCULTOS_INTERNA = %i[interna modelo puxador moldura moldura_larg].freeze

      # Aba do diálogo → [módulo de geometria, título].
      PRODUTOS = {
        'janela' => [Geometria, 'Janela de Madeira'],
        'balcao' => [Geometria, 'Porta-balcão'],
        'porta' => [Porta::Geometria, 'Porta de Madeira'],
        'porta_interna' => [Porta::Geometria, 'Porta interna'],
        'portinhola' => [Portinhola::Geometria, 'Veneziana de alumínio (portinhola)'],
        'pantografica' => [Pantografica::Geometria, 'Porta-balcão pantográfica'],
        'aluminio3' => [Aluminio3::Geometria, 'Porta-balcão de alumínio'],
        'banheiro' => [Banheiro::Geometria, 'Janela de banheiro'],
        'janela_aluminio' => [JanelaAluminio::Geometria, 'Janela de alumínio']
      }.freeze

      # Produto → módulo de fórmulas (padrões e chaves válidas).
      def self.formulas_de(produto)
        { 'porta' => Porta::Formulas, 'porta_interna' => Porta::Formulas, 'portinhola' => Portinhola::Formulas,
          'pantografica' => Pantografica::Formulas, 'aluminio3' => Aluminio3::Formulas,
          'banheiro' => Banheiro::Formulas, 'janela_aluminio' => JanelaAluminio::Formulas }.fetch(produto, Formulas)
      end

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

        produto_js(@edicao)
      end

      # Aba do diálogo + parâmetros (formulário) de uma esquadria MF.
      def self.produto_js(inst)
        produto = Ajuste.produto_de(inst)
        params = produto.ler(inst)
        nome =
          if produto == Porta::Geometria then params[:interna] == 1 ? 'porta_interna' : 'porta'
          elsif produto == Portinhola::Geometria then 'portinhola'
          elsif produto == Pantografica::Geometria then 'pantografica'
          elsif produto == Aluminio3::Geometria then 'aluminio3'
          elsif produto == Banheiro::Geometria then 'banheiro'
          elsif produto == JanelaAluminio::Geometria then 'janela_aluminio'
          elsif params[:balcao] == 1 then 'balcao'
          else 'janela'
          end
        case nome
        when 'janela', 'balcao' then params = params.merge(linha: 1)
        when 'janela_aluminio', 'aluminio3'
          # Linha simples: mostrada na aba da janela / porta-balcão de correr.
          params = {
            largura: params[:largura], altura: params[:altura], profundidade: params[:profundidade],
            madeira: params[:cor] == 2 ? 7 : 5, linha: LINHA_SIMPLES, folhas_correr: params[:folhas],
            persiana: params[:persiana], abertura_persiana: params[:abertura_persiana], abertura_correr: params[:abertura],
            modelo: params[:modelo] || 1
          }
          nome = nome == 'aluminio3' ? 'balcao' : 'janela'
        end
        { produto: nome, params: params, nome: inst.definition.name }
      end

      # Conta-gotas: ferramenta de clique no modelo; a esquadria escolhida
      # vai para a página, que copia o estilo dela.
      def self.ao_conta_gotas(dialog)
        model = Sketchup.active_model
        model.select_tool(ContaGotas.new do |inst|
          if inst&.valid?
            dialog.execute_script("aplicarReferencia(#{produto_js(inst).to_json});")
          else
            dialog.execute_script("contaGotasCancelado();")
          end
        rescue StandardError => e
          dialog.execute_script("mostrarErro(#{"Conta-gotas: #{e.message}".to_json});")
        end)
      end

      def self.trocar_produto(geometria, params)
        antiga = @edicao
        model = antiga.model
        # criar já é uma operação; apagar a antiga vai grudado nela
        # (transparente): um Ctrl+Z desfaz a troca inteira.
        nova = geometria.criar(antiga.parent.entities, antiga.transformation, params)
        model.start_operation('Trocar esquadria MF', true, false, true)
        nova.layer = antiga.layer
        antiga.erase!
        model.commit_operation
        @edicao = nova
        model.selection.clear
        model.selection.add(nova)
        nova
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
        dialog.add_action_callback('conta_gotas') { |_ctx| EsquadriasDialog.ao_conta_gotas(dialog) }
        dialog.add_action_callback('fechar') { |_ctx| dialog.close }
      end

      # A página avisa quando carregou; só então recebe a configuração.
      def self.ao_pronto(dialog)
        dialog.execute_script("iniciar(#{configuracao.to_json});")
      end

      def self.ao_previa(dialog, json)
        produto, params = ler_pedido(json)
        dados =
          case produto
          when 'porta', 'porta_interna' then Previa.porta(params)
          when 'portinhola' then Previa.portinhola(params)
          when 'pantografica' then Previa.pantografica(params)
          when 'aluminio3' then Previa.aluminio3(params)
          when 'banheiro' then Previa.banheiro(params)
          when 'janela_aluminio' then Previa.janela_aluminio(params)
          else Previa.janela(params)
          end
        dialog.execute_script("desenhar(#{dados.to_json});")
      rescue ArgumentError => e
        dialog.execute_script("mostrarErro(#{e.message.to_json});")
      rescue StandardError => e
        dialog.execute_script("mostrarErro(#{"Erro inesperado: #{e.message}".to_json});")
      end

      # --- Última configuração de cada aba (persiste entre sessões) -------
      # Guardada nas preferências do SketchUp a cada inserção/atualização bem
      # sucedida: os valores do formulário daquela aba (como a página os
      # tem, com modelo_janela etc.) + a aba. Aberturas das folhas não são
      # guardadas (a esquadria nova começa fechada); a da persiana é estilo.
      PREFERENCIAS = 'MF_Esquadrias'

      def self.lembrar(produto, json)
        bruto = JSON.parse(json)['params'].to_h
        guardar = bruto.reject { |k, _| k.to_s.start_with?('abertura') && k.to_s != 'abertura_persiana' }
        # Base64: write_default não guarda texto com aspas (o JSON vinha vazio).
        Sketchup.write_default(PREFERENCIAS, "ultimo_#{produto}", [guardar.to_json].pack('m0'))
        Sketchup.write_default(PREFERENCIAS, 'ultima_aba', produto)
      rescue StandardError => e
        puts "Esquadrias MF: não guardei a última configuração — #{e.message}"
      end

      def self.ultimos
        PRODUTOS.keys.to_h do |p|
          bruto = Sketchup.read_default(PREFERENCIAS, "ultimo_#{p}").to_s
          [p, (JSON.parse(bruto.unpack1('m0').force_encoding('UTF-8')) rescue nil)]
        end.compact.reject { |_, v| v.nil? }
      end

      def self.ao_inserir(dialog, json)
        produto, params = ler_pedido(json)
        geometria, titulo = PRODUTOS.fetch(produto)
        editar_pedido = JSON.parse(json)['editar'] && @edicao&.valid?
        if editar_pedido && Ajuste.produto_de(@edicao) == geometria
          inst = editar(geometria, params)
          dialog.execute_script("mostrarStatus(#{"#{titulo.split.first} atualizada (#{inst.definition.name}).".to_json});")
        elsif editar_pedido
          # Trocou a linha do alumínio (simples ↔ espessa): outra geometria —
          # troca a peça no mesmo lugar, num desfazer só.
          inst = trocar_produto(geometria, params)
          dialog.execute_script("mostrarStatus(#{"#{titulo.split.first} trocada (#{inst.definition.name}).".to_json});")
        elsif @vao && @vao[:face]
          inserir_no_vao(geometria, params)
          @vao = nil
          dialog.execute_script("definirVao(null);")
          dialog.execute_script("mostrarStatus(#{"#{titulo.split.first} encaixada no vão.".to_json});")
        else
          JanelaParametrica.inserir(geometria, titulo, params)
          dialog.execute_script("mostrarStatus(#{"#{titulo.split.first} inserida — posicione com a ferramenta Mover.".to_json});")
        end
        lembrar(JSON.parse(json)['produto'], json)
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

        padrao = formulas_de(PRODUTOS.find { |_, (g, _)| g == geometria }&.first)::PADRAO[:profundidade]
        geo = Vao.geometria(face, (params[:profundidade] || padrao).cm)
        model = face.model
        transformacao = geo[:transformacao]
        # A portinhola (convenção da biblioteca Doplan) tem y = 0 na face
        # EXTERNA; o vão entrega y = 0 na interna.
        if geometria == Portinhola::Geometria
          transformacao *= Geom::Transformation.translation([0, -(params[:profundidade] || padrao).cm, 0])
        end
        inst = geometria.criar(face.parent.entities, transformacao, params)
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
        produto = PRODUTOS.key?(dados['produto']) ? dados['produto'] : 'janela'
        params = dados['params'].to_h { |k, v| [k.to_sym, Float(v.to_s.tr(',', '.'), exception: false)] }.compact
        params[:interna] = produto == 'porta_interna' ? 1 : 0 if %w[porta porta_interna].include?(produto)
        # Porta interna: modelo único (folha lisa, maçaneta, sem moldura) —
        # esses campos nem aparecem no formulário.
        params.merge!(Porta::Formulas::PADRAO_INTERNA.slice(*OCULTOS_INTERNA)) if produto == 'porta_interna'
        produto, params = rotear_correr(produto, params) if %w[janela balcao].include?(produto)
        validos = formulas_de(produto)::PADRAO.keys
        [produto, params.slice(*validos)]
      end

      # Aba da janela / porta-balcão de correr → produto de verdade: madeira
      # ou alumínio linha espessa = janela MF (caixaria da parede inteira);
      # alumínio linha simples = janela de alumínio / porta-balcão de alumínio.
      def self.rotear_correr(aba, params)
        linha = (params.delete(:linha) || 1).round
        # Configuração antiga (modelo 1..4 = veneziana × 2/4 folhas).
        if (antigo = params.delete(:modelo_janela)) && !params.key?(:venezianas)
          params.merge!(Previa::MODELOS_JANELA.fetch(antigo.to_i) { Previa::MODELOS_JANELA[1] }[1])
        end
        acab = (params[:madeira] || Formulas::PADRAO[:madeira]).round
        if Formulas.aluminio?(acab) && linha == LINHA_SIMPLES
          comum = {
            largura: params[:largura], altura: params[:altura], profundidade: params[:profundidade],
            cor: acab == 7 ? 2 : 1, folhas: params[:folhas_correr], abertura: params[:abertura_correr],
            persiana: params[:persiana], abertura_persiana: params[:abertura_persiana]
          }.compact
          return ['aluminio3', comum] if aba == 'balcao'

          return ['janela_aluminio', comum.merge(modelo: params[:modelo] || 1, arremate: 1, peitoril: 0)]
        end
        [aba, params.merge(balcao: aba == 'balcao' ? 1 : 0)]
      end

      def self.campos_para_js(campos, padrao, ocultos = [])
        campos.reject { |k, _| ocultos.include?(k) }.map do |chave, (_, rotulo, tipo, opcoes)|
          {
            chave: chave, rotulo: rotulo, tipo: tipo, padrao: padrao[chave],
            opcoes: opcoes ? opcoes.split('&').reject(&:empty?).map { |par| nome, valor = par.split('='); [valor.to_i, nome] } : nil
          }
        end
      end

      # Amostras clicáveis na prévia: { chave => [[id, nome, rgb, textura]] },
      # só para os campos de lista que o produto tem (acabamento, cor, vidro).
      def self.amostras(campos, tons = Formulas::TONS_LISTA)
        r = {}
        if campos.key?(:madeira)
          r[:madeira] = tons.map do |id, (nome, rgb, tipo)|
            imagem = tipo.is_a?(Array) ? arquivo_url(File.join(Geometria::PASTA_TEXTURAS, tipo[0])) : nil
            [id, nome, rgb || Previa::LAMINA, imagem]
          end
        end
        if campos.key?(:cor)
          cores = campos.equal?(Portinhola::Geometria::CAMPOS) ? Portinhola::Formulas::CORES : JanelaAluminio::Formulas::CORES
          r[:cor] = cores.map { |id, (nome, _, rgb)| [id, nome, rgb, nil] }
        end
        r[:vidro] = Banheiro::Formulas::VIDROS.map { |id, (nome, _, rgb, _)| [id, nome, rgb, nil] } if campos.key?(:vidro)
        r
      end

      def self.arquivo_url(caminho)
        return nil unless File.exist?(caminho)

        "file:///#{File.expand_path(caminho).gsub(' ', '%20')}"
      end

      def self.configuracao
        cfg = {
          ultimos: ultimos,
          ultima_aba: Sketchup.read_default(PREFERENCIAS, 'ultima_aba'),
          vao: vao_para_js,
          edicao: edicao_para_js,
          janela: {
            titulo: 'Janela',
            campos: campos_para_js(OpcoesComponente::CAMPOS.merge(CAMPO_LINHA), Formulas::PADRAO.merge(linha: 1), OCULTOS_JANELA)
          },
          porta: {
            titulo: 'Porta',
            campos: campos_para_js(Porta::Geometria::CAMPOS, Porta::Formulas::PADRAO, %i[interna])
          },
          porta_interna: {
            titulo: 'Porta interna',
            campos: campos_para_js(Porta::Geometria::CAMPOS, Porta::Formulas::PADRAO.merge(Porta::Formulas::PADRAO_INTERNA), OCULTOS_INTERNA)
          },
          balcao: {
            titulo: 'Porta-balcão',
            campos: campos_para_js(OpcoesComponente::CAMPOS.merge(CAMPO_LINHA), Formulas::PADRAO.merge(Formulas::PADRAO_BALCAO).merge(linha: 1), OCULTOS_BALCAO)
          },
          pantografica: {
            titulo: 'Pantográfica',
            campos: campos_para_js(Pantografica::Geometria::CAMPOS, Pantografica::Formulas::PADRAO)
          },
          aluminio3: {
            titulo: 'Porta-balcão de alumínio',
            campos: campos_para_js(Aluminio3::Geometria::CAMPOS, Aluminio3::Formulas::PADRAO)
          },
          janela_aluminio: {
            titulo: 'Janela de alumínio',
            campos: campos_para_js(JanelaAluminio::Geometria::CAMPOS, JanelaAluminio::Formulas::PADRAO)
          },
          banheiro: {
            titulo: 'Janela de banheiro',
            campos: campos_para_js(Banheiro::Geometria::CAMPOS, Banheiro::Formulas::PADRAO)
          },
          portinhola: {
            titulo: 'Veneziana',
            # Medidas do formulário = VÃO; o osso (face selecionada) é vão + 2 × marco.
            marco: Portinhola::Formulas::MARCO,
            campos: campos_para_js(Portinhola::Geometria::CAMPOS, Portinhola::Formulas::PADRAO)
          }
        }
        campos = { janela: OpcoesComponente::CAMPOS, balcao: OpcoesComponente::CAMPOS, porta: Porta::Geometria::CAMPOS,
                   porta_interna: Porta::Geometria::CAMPOS, pantografica: Pantografica::Geometria::CAMPOS,
                   aluminio3: Aluminio3::Geometria::CAMPOS, janela_aluminio: JanelaAluminio::Geometria::CAMPOS,
                   banheiro: Banheiro::Geometria::CAMPOS, portinhola: Portinhola::Geometria::CAMPOS }
        campos.each { |k, c| cfg[k][:amostras] = amostras(c, %i[janela balcao].include?(k) ? Formulas::TONS_MADEIRA : Formulas::TONS_LISTA) if cfg[k] }
        cfg
      end
    end
  end
end
