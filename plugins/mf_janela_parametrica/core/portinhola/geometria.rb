# Constrói a portinhola de alumínio a partir do plano (Portinhola::Formulas)
# e implementa a interface de "produto" do redesenho atômico e do Ajuste
# (Escala / Opções do componente), como a porta.
#
# Materiais com nomes fixos (o pipeline 3D da Doplan reconhece por eles):
# aluminio_branco, aluminio_preto, metal_ferragem. Marco, quadro e palhetas
# levam a cor nas faces (frente e verso) e no grupo.

module MF
  module JanelaParametrica
    module Portinhola
      module Geometria
        JG = JanelaParametrica::Geometria
        JO = JanelaParametrica::OpcoesComponente
        DICIONARIO = 'mf_portinhola'

        # Esquerda/direita vistas de FORA.
        CAMPOS = {
          largura: ['Largura', 'Largura do vão (osso = vão + 8)', :comprimento],
          altura: ['Altura', 'Altura do vão (osso = vão + 8)', :comprimento],
          profundidade: ['Profundidade', 'Espessura da parede', :comprimento],
          palhetas: ['Palhetas', 'Palhetas da veneziana', :lista, '&7=7&8=8&'],
          dobradica: ['Dobradica', 'Dobradiças (vista de fora)', :lista, '&À esquerda=1&À direita=2&'],
          cor: ['Cor', 'Cor', :lista, "&#{Formulas::CORES.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"]
        }.freeze

        def self.criar(entities, transformacao, parametros = {})
          plano = resolver(**parametros)
          params = self.parametros(plano[:valores])
          model = entities.model
          model.start_operation('Criar Portinhola de Alumínio', true)
          definicao = model.definitions.add(nome_definicao(params))
          preencher(definicao.entities, plano, model)
          instancia = entities.add_instance(definicao, transformacao)
          gravar(instancia, params)
          model.commit_operation
          instancia
        rescue StandardError
          model&.abort_operation
          raise
        end

        # --- interface de produto ---------------------------------------

        # Só a cor mudou: repinta, sem refazer a geometria.
        def self.redesenhar(instancia, novos)
          antigos = ler(instancia)
          plano = resolver(**antigos.merge(novos))
          params = parametros(plano[:valores])
          return JG.trocar_conteudo(instancia, novos, self) unless params.reject { |k, _| k == :cor } == antigos.reject { |k, _| k == :cor }
          return instancia if params[:cor] == antigos[:cor]

          instancia.make_unique if instancia.definition.count_instances > 1
          definicao = instancia.definition
          velho = material_cor(instancia.model, antigos[:cor])
          novo = material_cor(instancia.model, params[:cor])
          definicao.entities.grep(Sketchup::Group).each do |g|
            next unless g.material == velho

            pintar(g, novo)
          end
          nome = nome_definicao(params)
          definicao.name = nome unless definicao.name == nome
          gravar(instancia, params)
          instancia
        end

        def self.resolver(**params)
          Formulas.resolver(**params)
        end

        def self.parametros(valores)
          Formulas.parametros(valores)
        end

        def self.medidas_escaladas(params, escalas)
          Formulas.medidas_escaladas(params, escalas)
        end

        def self.ler(instancia)
          dic = instancia.attribute_dictionary(DICIONARIO)
          raise ArgumentError, 'Essa instância não é uma Portinhola MF.' if dic.nil?

          Formulas::PADRAO.to_h do |k, padrao|
            bruto = dic[k.to_s]
            [k, bruto.nil? ? padrao : (Formulas::INTEIRAS.include?(k) ? bruto.to_i : bruto.to_f)]
          end
        end

        def self.gravar(instancia, params)
          params.each { |k, v| instancia.set_attribute(DICIONARIO, k.to_s, Formulas::INTEIRAS.include?(k) ? v.to_i : v.to_f) }
          gravar_doplan(instancia.definition, params)
          JO.gravar(instancia, params, CAMPOS)
        end

        def self.painel_ler(instancia)
          JO.ler(instancia, CAMPOS)
        end

        def self.painel_alterados(instancia, params)
          JO.alterados(instancia, params, CAMPOS)
        end

        def self.painel_gravar(instancia, params)
          JO.gravar(instancia, params, CAMPOS)
        end

        # Nome da biblioteca Doplan: "Portinhola Alumínio 60x60" (branca) ou
        # "Portinhola Alumínio 60x60 preto".
        def self.nome_definicao(params)
          base = "Portinhola Alumínio #{Formulas.num(params[:largura])}x#{Formulas.num(params[:altura])}"
          params[:cor] == 2 ? "#{base} preto" : base
        end

        # Atributos lidos pelo pipeline 3D da Doplan (na definição).
        def self.gravar_doplan(definicao, params)
          ox = params[:largura] + 2 * Formulas::MARCO
          oz = params[:altura] + 2 * Formulas::MARCO
          nome_cor = Formulas::CORES[params[:cor]][0]
          definicao.description =
            "Portinhola de #{nome_cor.downcase} para a caixa d'água: vão #{Formulas.num(params[:largura])} x #{Formulas.num(params[:altura])}, " \
            "marco de 4 cm (osso #{Formulas.num(ox)} x #{Formulas.num(oz)}, profundidade #{Formulas.num(params[:profundidade])}), folha única de abrir " \
            "com quadro de 4 cm e #{params[:palhetas]} palhetas inclinadas fixas (veneziana, sem vidro), duas dobradiças " \
            "#{params[:dobradica] == 2 ? 'à direita e fecho à esquerda' : 'à esquerda e fecho à direita'} (vista de fora). " \
            'Plano do vão na face externa (y = 0), y positivo para dentro, z para cima, x para a direita de quem olha de fora, ' \
            'origem no canto inferior esquerdo do osso. Gerada pelo Esquadrias MF.'
          {
            'tipo' => 'portinhola_aluminio',
            'vao_cm' => params[:largura], 'vao_altura_cm' => params[:altura],
            'osso_cm' => ox, 'osso_altura_cm' => oz,
            'profundidade_cm' => params[:profundidade],
            'cor' => params[:cor] == 2 ? 'preto' : 'branco'
          }.each { |k, v| definicao.set_attribute('Doplan', k, v) }
        end

        # --- montagem -----------------------------------------------------

        def self.material_cor(model, cor)
          _, nome, rgb = Formulas::CORES.fetch(cor)
          JG.material(model, nome, rgb)
        end

        def self.preencher(ents, plano, model)
          cor = material_cor(model, plano[:valores][:cor])
          ferragem = JG.material(model, *Formulas::FERRAGEM)
          plano[:pecas].each do |nome, c, papel|
            pintar(JG.peca(ents, nome, c, nil), papel == :ferragem ? ferragem : cor)
          end
        end

        def self.pintar(grupo, material)
          grupo.entities.grep(Sketchup::Face).each do |f|
            f.material = material
            f.back_material = material
          end
          grupo.material = material
        end
      end
    end
  end
end
