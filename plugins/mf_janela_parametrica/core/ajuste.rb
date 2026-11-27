# Mantém a janela coerente com as fórmulas depois de qualquer operação,
# sem depender do motor dos Componentes Dinâmicos. Dois gatilhos:
#
# 1. Ferramenta Escala: se a instância ficou com escala ≠ 1, a escala de
#    cada eixo vira parâmetro novo (largura × sx, profundidade × sy,
#    altura × sz) e é retirada da instância (posição e rotação mantidas).
# 2. Opções do componente: se os valores do painel (dynamic_attributes)
#    diferem dos parâmetros da janela, eles viram os parâmetros novos.
#
# Nos dois casos a janela é redesenhada pelas fórmulas (o marco mantém a
# espessura) numa operação "transparente" (4º parâmetro de
# start_operation), grudada na anterior: um Ctrl+Z desfaz as duas juntas.

module MF
  module JanelaParametrica
    module Ajuste
      TOLERANCIA_ESCALA = 1e-4

      # Transformation#to_a é coluna a coluna: [0..2] eixo X, [4..6] eixo Y,
      # [8..10] eixo Z, [12..14] origem; [15] é o w homogêneo (o SketchUp
      # guarda escala uniforme ali, por isso tudo é dividido por ele).
      def self.decompor(transformacao)
        m = transformacao.to_a
        w = m[15].to_f
        eixos = [m[0..2], m[4..6], m[8..10]].map { |c| Geom::Vector3d.new(*c) }
        escalas = eixos.map { |v| v.length.to_f / w }
        origem = Geom::Point3d.new(m[12] / w, m[13] / w, m[14] / w)
        [origem, eixos.map(&:normalize), escalas]
      end

      def self.escalada?(escalas)
        escalas.any? { |s| (s - 1.0).abs > TOLERANCIA_ESCALA }
      end

      # A ferramenta Escala não cisalha, mas uma transformação vinda de
      # importação ou de outra extensão pode; reconstruir com eixos
      # normalizados "corrigiria" isso sem avisar.
      def self.ortogonal?(eixos)
        eixos.combination(2).all? { |a, b| a.dot(b).abs < 1e-6 }
      end

      def self.espelhada?(eixos)
        eixos[0].cross(eixos[1]).dot(eixos[2]) < 0
      end

      # Produtos paramétricos atendidos (janela, porta…): módulos com
      # DICIONARIO e a interface ler/resolver/redesenhar/painel_*.
      def self.produtos
        @produtos ||= [Geometria]
      end

      def self.registrar(produto)
        produtos << produto unless produtos.include?(produto)
      end

      def self.produto_de(entidade)
        return nil unless entidade.is_a?(Sketchup::ComponentInstance) && entidade.valid?

        produtos.find { |p| entidade.attribute_dictionary(p::DICIONARIO) }
      end

      # "Janela" aqui = qualquer produto paramétrico MF (nome histórico).
      def self.janela?(entidade)
        !produto_de(entidade).nil?
      end

      def self.precisa_ajuste?(instancia)
        produto = produto_de(instancia)
        escalada?(decompor(instancia.transformation)[2]) ||
          !produto.painel_alterados(instancia, produto.ler(instancia)).empty?
      end

      def self.ocupado?
        @ocupado == true
      end

      # Estado por modelo (no Mac podem estar vários abertos): janelas
      # pendentes, timer agendado e a "geração" — conta toda mudança na pilha
      # de desfazer (commit, undo, redo) daquele modelo.
      def self.estado(model)
        @estados ||= {}.compare_by_identity
        @estados.delete_if { |m, _| !m.valid? }
        st = (@estados[model] ||= {})
        # Completa chaves que faltem (estado criado por uma versão anterior
        # do arquivo, numa recarga sem reiniciar o SketchUp).
        { geracao: 0, pendentes: [], agendado: false, referencia: nil, token: 0, marcadas: [] }.each do |k, padrao|
          st[k] = padrao.dup unless st.key?(k)
        end
        st
      end

      def self.nova_geracao(model)
        estado(model)[:geracao] += 1
      end

      # Undo/redo cancelam o timer pendente: ele foi agendado para um estado
      # da pilha que não existe mais. Ajustar depois disso criaria uma
      # operação própria (apagando o Refazer) ou grudaria no lugar errado.
      # O que continuar esticado é marcado e vai junto na próxima operação.
      def self.cancelar_agendamento(model)
        st = estado(model)
        st[:token] += 1
        st[:agendado] = false
        st[:pendentes] = []
      end

      # Tudo o que pode falhar (fórmulas, validação) roda aqui, ANTES de abrir
      # a operação. Devolve { aviso: } ou { inst:, novos:, ... } — nada é
      # alterado no modelo.
      def self.planejar(inst)
        return { aviso: 'Esquadria bloqueada não é ajustada.' } if inst.locked?

        produto = produto_de(inst)
        origem, eixos, escalas = decompor(inst.transformation)
        params = produto.ler(inst)
        escalada = escalada?(escalas)

        if escalada
          return { aviso: 'Esquadria com escala nula não é ajustada.' } if escalas.any? { |s| s < 1e-9 }
          return { aviso: 'Esquadria inclinada/cisalhada não é ajustada automaticamente.' } unless ortogonal?(eixos)
          return { aviso: 'Esquadria espelhada não é ajustada automaticamente.' } if espelhada?(eixos)

          # A medida que vale é a da CAIXA (o vão): guarnição e moldura são o
          # "a mais" por fora. Escala 0,5 numa caixa de 150 → caixa de 75.
          # Arredondado: senão 236,50000000000003 no painel.
          novos =
            if produto.respond_to?(:medidas_escaladas)
              # Produto cuja caixa não é largura × altura (portinhola: osso = vão + marcos).
              produto.medidas_escaladas(params, escalas)
            else
              {
                largura: (params[:largura] * escalas[0]).round(4),
                profundidade: (params[:profundidade] * escalas[1]).round(4),
                altura: (params[:altura] * escalas[2]).round(4)
              }
            end
          ancora = ancora_da_escala(inst, origem, eixos, escalas)
        else
          novos = produto.painel_alterados(inst, params)
          return nil if novos.empty?
        end

        produto.resolver(**params.merge(novos))
        { inst: inst, produto: produto, novos: novos, escalada: escalada, origem: origem, eixos: eixos, ancora: ancora }
      rescue StandardError => e
        # Valor inválido no painel: ele volta a mostrar o que a janela tem.
        # Escala inválida: a janela fica esticada e a falha é lembrada (não
        # tenta de novo a cada commit até algo nela mudar).
        mensagem = e.is_a?(ArgumentError) ? e.message : "erro inesperado (#{e.class})"
        if escalada || params.nil?
          { aviso: mensagem, falhou: inst }
        else
          { aviso: mensagem, produto: produto, reverter_painel: [inst, params] }
        end
      end

      # Assinatura do estado da janela: se o ajuste falhou nesse estado, não
      # adianta tentar de novo até a janela (transformação, parâmetros ou
      # painel) mudar — evita um laço de timer → falha → commit → timer.
      def self.assinatura(inst)
        produto = produto_de(inst)
        [inst.transformation.to_a, produto.ler(inst), produto.painel_ler(inst)].hash
      rescue StandardError
        nil
      end

      def self.registrar_falha(inst)
        (estado(inst.model)[:falhas] ||= {}.compare_by_identity)[inst] = assinatura(inst)
      end

      def self.falhou_neste_estado?(inst)
        falhas = estado(inst.model)[:falhas]
        return false unless falhas&.key?(inst)
        return true if falhas[inst] == assinatura(inst)

        falhas.delete(inst)
        false
      end

      def self.ajustar_todas(model, instancias, transparente: true)
        validas = instancias.select { |i| janela?(i) && i.model == model && !falhou_neste_estado?(i) }
        planos = validas.map { |i| planejar(i) }.compact
        planos.each { |p| registrar_falha(p[:falhou]) if p[:falhou] }
        avisos = planos.map { |p| p[:aviso] }.compact
        acoes = planos.select { |p| p[:inst] || p[:reverter_painel] }
        unless acoes.empty?
          iniciada = false
          begin
            @ocupado = true
            # start_operation devolve Boolean (pode recusar sem exceção).
            iniciada = model.start_operation('Ajustar Janela de Madeira', true, false, transparente)
            raise 'o SketchUp recusou abrir a operação de ajuste' unless iniciada

            acoes.each do |p|
              # redesenhar é atômico: se falhar, esta janela volta ao que era
              # e as outras seguem.
              aplicar(p)
            rescue StandardError => e
              raise unless p[:inst]

              registrar_falha(p[:inst])
              avisos << 'Uma esquadria não pôde ser ajustada (ficou como estava).'
              puts "MF Janela Paramétrica: falha ao redesenhar — #{e.class}: #{e.message}"
            end
            model.commit_operation
          rescue StandardError => e
            # Nunca abortar uma operação transparente: a API avisa que isso
            # aborta também a operação a que ela está grudada (a Escala do
            # usuário). Fecha com commit — o redesenho é atômico (grupo
            # provisório), então nada fica pela metade; um Ctrl+Z desfaz tudo.
            (transparente ? model.commit_operation : model.abort_operation) if iniciada
            avisos << 'Falha ao ajustar (Ctrl+Z desfaz).'
            puts "MF Janela Paramétrica: falha ao ajustar — #{e.class}: #{e.message}"
          ensure
            # Limpeza ainda com @ocupado: o commit dela não pode reagendar
            # ajuste (senão uma falha repetida viraria um laço de timers).
            begin
              Geometria.limpar_orfas_apos_commit(model) if iniciada
            rescue StandardError => e
              puts "MF Janela Paramétrica: falha ao limpar definições — #{e.class}: #{e.message}"
            end
            @ocupado = false
          end
        end
        Sketchup.status_text = "Esquadria MF: #{avisos.uniq.join(' ')}" unless avisos.empty?
      end

      def self.aplicar(plano)
        if plano[:reverter_painel]
          plano[:produto].painel_gravar(*plano[:reverter_painel])
          return
        end

        # Redesenha antes de tirar a escala: se o redesenho falhar, a janela
        # fica como o usuário a deixou (esticada), não encolhida e sem refazer.
        inst = plano[:inst]
        plano[:produto].redesenhar(inst, plano[:novos])
        return unless plano[:escalada]

        origem = plano[:ancora] ? origem_ancorada(inst, plano[:ancora], plano[:eixos]) : plano[:origem]
        inst.transformation = Geom::Transformation.axes(origem, *plano[:eixos])
        lembrar(inst)
      end

      # --- Ponto fixo da Escala ------------------------------------------
      #
      # A Escala do SketchUp mantém parado um ponto da caixa envolvente
      # (a alça oposta, ou o centro com Ctrl) — e essa caixa inclui guarnição
      # e moldura. Como o redesenho muda a peça (a caixa encolhe, a moldura
      # não), manter só a origem escalada desloca tudo (caixa de 150 com 14 cm
      # de guarnição+moldura, escala 0,5: 7 cm). Aqui se descobre qual ponto
      # ficou parado e a peça redesenhada é reposicionada para que o MESMO
      # ponto relativo (lado esquerdo, centro, lado direito…) fique no lugar.
      #
      # Para isso é preciso a posição de ANTES da escala: lembrada (só
      # leitura) quando a esquadria é selecionada, movida, ajustada ou passa
      # por desfazer/refazer.

      def self.transformacoes_lembradas
        @transformacoes_lembradas ||= {}.compare_by_identity
      end

      def self.lembrar(inst)
        return unless janela?(inst)
        return if escalada?(decompor(inst.transformation)[2])

        transformacoes_lembradas.delete_if { |i, _| !i.valid? } if transformacoes_lembradas.size > 200
        transformacoes_lembradas[inst] = inst.transformation
      end

      def self.lembrar_selecao(model)
        model.selection.each { |e| lembrar(e) }
      end

      # Antes → depois da escala: T_novo = S ∘ T_antigo, S fixando q (local).
      # Em cada eixo escalado: O_novo − O_antigo = (1 − s)·q  ⇒  q.
      # Guarda a fração de q na caixa envolvente antiga (0 = lado mínimo,
      # 0,5 = centro, 1 = lado máximo) e o ponto fixo no mundo.
      def self.ancora_da_escala(inst, origem, eixos, escalas)
        antiga = transformacoes_lembradas[inst]
        return nil unless antiga

        o_antiga, eixos_antigos, esc_antigas = decompor(antiga)
        return nil if escalada?(esc_antigas)
        return nil unless eixos_antigos.zip(eixos).all? { |a, b| a.samedirection?(b) }

        bb = inst.definition.bounds
        minimos = [bb.min.x, bb.min.y, bb.min.z]
        maximos = [bb.max.x, bb.max.y, bb.max.z]
        deslocamento = origem - o_antiga
        fixo = o_antiga
        fracoes = (0..2).map do |i|
          s = escalas[i]
          next nil if (s - 1.0).abs <= TOLERANCIA_ESCALA

          q = deslocamento.dot(eixos[i]) / (1.0 - s)
          fixo = fixo.offset(eixos[i], q)
          tamanho = maximos[i] - minimos[i]
          tamanho.positive? ? (q - minimos[i]) / tamanho : 0.0
        end
        { fixo: fixo, fracoes: fracoes }
      end

      # Depois do redesenho: a nova caixa envolvente põe o ponto da mesma
      # fração exatamente no ponto fixo; eixos não escalados não mudam.
      def self.origem_ancorada(inst, ancora, eixos)
        bb = inst.definition.bounds
        minimos = [bb.min.x, bb.min.y, bb.min.z]
        maximos = [bb.max.x, bb.max.y, bb.max.z]
        origem = ancora[:fixo]
        ancora[:fracoes].each_with_index do |t, i|
          next unless t

          q = minimos[i] + t * (maximos[i] - minimos[i])
          origem = origem.offset(eixos[i], -q)
        end
        origem
      end

      # Um único timer pendente por modelo (commits seguidos se juntam), e a
      # necessidade de ajuste é reavaliada na hora de agir — senão o 2º timer
      # abriria uma operação vazia grudada no desfazer de outra coisa.
      def self.agendar(model, instancias)
        st = estado(model)
        st[:pendentes].concat(instancias)
        return if st[:agendado]

        # Referência = a geração do PRIMEIRO commit que disparou o ajuste.
        # Qualquer commit/undo/redo posterior muda a geração, e aí grudar o
        # ajuste seria grudar no desfazer errado — vira operação própria.
        st[:referencia] = st[:geracao]
        st[:agendado] = true
        token = st[:token]
        UI.start_timer(0, false) do
          next unless st[:token] == token # cancelado por undo/redo

          st[:agendado] = false
          pendentes = st[:pendentes].uniq
          st[:pendentes] = []
          # Modelo fechado ou em segundo plano: não mexe (a janela continua
          # marcada e é ajustada no próximo commit com ela selecionada).
          next unless model.valid? && Sketchup.active_model == model

          alvo = pendentes.select { |i| janela?(i) && i.model == model && precisa_ajuste?(i) }
          ajustar_todas(model, alvo, transparente: st[:geracao] == st[:referencia]) unless alvo.empty?
        end
      end

      class ObservadorModelo < Sketchup::ModelObserver
        def onTransactionCommit(model)
          return if Ajuste.ocupado?

          Ajuste.nova_geracao(model)
          # Posição de referência para a próxima Escala (só leitura; as
          # esticadas não entram — ficam com a de antes da escala).
          Ajuste.lembrar_selecao(model)

          alvo = model.selection.select { |e| Ajuste.janela?(e) && Ajuste.precisa_ajuste?(e) }
          alvo.concat(Ajuste.retirar_marcadas(model))
          return if alvo.empty?

          # Fora do callback: alterar o modelo dentro do próprio
          # onTransactionCommit é arriscado.
          Ajuste.agendar(model, alvo)
        end

        # Undo/redo invalidam a transparência pendente e não ajustam na hora
        # (uma operação nova apagaria a pilha de refazer). Se deixaram alguma
        # janela esticada, ela é marcada e ajustada na próxima operação.
        def onTransactionUndo(model)
          Ajuste.nova_geracao(model)
          Ajuste.cancelar_agendamento(model)
          Ajuste.marcar_esticadas(model)
          Ajuste.lembrar_selecao(model)
        end

        def onTransactionRedo(model)
          Ajuste.nova_geracao(model)
          Ajuste.cancelar_agendamento(model)
          Ajuste.marcar_esticadas(model)
          Ajuste.lembrar_selecao(model)
        end
      end

      # Ao selecionar uma esquadria, guarda onde ela está (só leitura) — é a
      # referência para achar o ponto fixo de uma Escala logo em seguida.
      class ObservadorSelecao < Sketchup::SelectionObserver
        def onSelectionBulkChange(selection)
          Ajuste.lembrar_selecao(selection.model)
        end

        def onSelectionAdded(_selection, entidade)
          Ajuste.lembrar(entidade)
        end
      end

      def self.janelas_esticadas(model)
        model.definitions.reject(&:group?).flat_map do |d|
          d.instances.select { |i| janela?(i) && escalada?(decompor(i.transformation)[2]) }
        end
      end

      # Só leitura (roda dentro do callback de undo/redo): guarda a lista e
      # avisa na barra de status.
      def self.marcar_esticadas(model)
        esticadas = janelas_esticadas(model)
        estado(model)[:marcadas] = esticadas
        return if esticadas.empty?

        Sketchup.status_text = "Esquadria MF: #{esticadas.size} esquadria(s) esticada(s) pelo Desfazer/Refazer — " \
                               'serão ajustadas na próxima operação.'
      end

      def self.retirar_marcadas(model)
        marcadas = estado(model)[:marcadas] || []
        estado(model)[:marcadas] = []
        marcadas
      end

      class ObservadorApp < Sketchup::AppObserver
        def onNewModel(model)
          Ajuste.observar(model)
        end

        def onOpenModel(model)
          Ajuste.observar(model)
        end
      end

      # Idempotente: pode rodar a cada recarga sem duplicar observadores.
      def self.instalar
        @observador_modelo ||= ObservadorModelo.new
        @observador_selecao ||= ObservadorSelecao.new
        @observador_app ||= ObservadorApp.new
        Sketchup.remove_observer(@observador_app)
        Sketchup.add_observer(@observador_app)
        observar(Sketchup.active_model)
      end

      def self.observar(model)
        return unless model

        model.remove_observer(@observador_modelo)
        model.add_observer(@observador_modelo)
        model.selection.remove_observer(@observador_selecao)
        model.selection.add_observer(@observador_selecao)
        lembrar_selecao(model)
      end
    end
  end
end
