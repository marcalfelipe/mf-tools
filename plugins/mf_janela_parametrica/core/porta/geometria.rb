# Constrói a porta no SketchUp a partir do plano (Porta::Formulas) e
# implementa a interface de "produto" usada pelo redesenho atômico e pelo
# Ajuste (Escala / Opções do componente): ler, gravar, resolver, parametros,
# nome_definicao, preencher, redesenhar, painel_*.
# Peças, chanfros, veio, materiais e reaproveitamento de definições vêm da
# Geometria da janela.

module MF
  module JanelaParametrica
    module Porta
      module Geometria
        JG = JanelaParametrica::Geometria
        JO = JanelaParametrica::OpcoesComponente
        DICIONARIO = 'mf_porta'

        # Painel "Opções do componente" — esquerda/direita vistas de FORA
        # (do lado externo da parede, olhando para a porta).
        CAMPOS = {
          largura: ['Largura', 'Largura total (marco)', :comprimento],
          altura: ['Altura', 'Altura total (marco)', :comprimento],
          profundidade: ['Profundidade', 'Espessura da parede', :comprimento],
          modelo: ['Modelo', 'Modelo da folha', :lista, "&#{Formulas::MODELOS.map { |id, nome| "#{nome}=#{id}" }.join('&')}&"],
          puxador: ['Puxador', 'Puxador', :lista, "&#{Formulas::PUXADORES.map { |id, nome| "#{nome}=#{id}" }.join('&')}&"],
          dobradica: ['Dobradica', 'Dobradiças (vista de fora)', :lista, '&À esquerda=1&À direita=2&'],
          sentido: ['Sentido', 'Abre para', :lista, '&Dentro=1&Fora=2&'],
          guarnicao_larg: ['GuarnicaoLargura', 'Largura da guarnição (mín. 5)', :comprimento],
          moldura: ['Moldura', 'Moldura (lado oposto à abertura)', :lista, "&#{JanelaParametrica::Formulas::ACABAMENTOS_MOLDURA.map { |id, nome| "#{nome}=#{id}" }.join('&')}&"],
          moldura_larg: ['MolduraLargura', 'Largura da moldura', :comprimento],
          madeira: ['Acabamento', 'Acabamento', :lista, "&#{JanelaParametrica::Formulas::TONS_MADEIRA.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"],
          abertura: ['Abertura', 'Abertura da folha (%)', :numero],
          interna: ['Tipo', 'Tipo de porta', :lista, '&Externa=0&Interna=1&']
        }.freeze

        def self.criar(entities, transformacao, parametros = {})
          plano = resolver(**parametros)
          params = self.parametros(plano[:valores])
          model = entities.model
          model.start_operation('Criar Porta de Madeira', true)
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

        def self.redesenhar(instancia, novos)
          JG.trocar_conteudo(instancia, novos, self)
        end

        def self.resolver(**params)
          Formulas.resolver(**params)
        end

        def self.parametros(valores)
          Formulas.parametros(valores)
        end

        def self.ler(instancia)
          dic = instancia.attribute_dictionary(DICIONARIO)
          raise ArgumentError, 'Essa instância não é uma Porta MF.' if dic.nil?

          Formulas::PADRAO.to_h do |k, padrao|
            bruto = dic[k.to_s]
            [k, bruto.nil? ? padrao : (Formulas::INTEIRAS.include?(k) ? bruto.to_i : bruto.to_f)]
          end
        end

        def self.gravar(instancia, params)
          params.each { |k, v| instancia.set_attribute(DICIONARIO, k.to_s, Formulas::INTEIRAS.include?(k) ? v.to_i : v.to_f) }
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

        # Termina em " cm" (dígito final viraria contador numa colisão).
        def self.nome_definicao(params)
          "Porta #{params[:interna] == 1 ? 'interna ' : ''}MF #{JG.tipo_acabamento(params[:madeira])} #{Formulas.num(params[:largura])}x#{Formulas.num(params[:altura])} cm"
        end

        # --- montagem -----------------------------------------------------

        def self.preencher(ents, plano, model)
          v = plano[:valores]
          madeira = JG.material_madeira(model, v[:madeira])
          metal = JG.material_ferragem(model)

          { 'Marco' => plano[:marco], 'Batentes' => plano[:batentes] }.each do |nome, pecas|
            next if pecas.empty?

            grupo = ents.add_group
            grupo.name = nome
            pecas.each { |n, c| JG.peca(grupo.entities, n, c, madeira, 'porta') }
          end
          JG.colocar_guarnicoes(ents, plano[:guarnicoes], v[:guarnicao], model, madeira)
          JG.colocar_molduras(ents, plano[:molduras], v[:moldura], model, madeira)

          dobradicas = ents.add_group
          dobradicas.name = 'Dobradiças'
          plano[:dobradicas].each_with_index { |c, k| JG.peca(dobradicas.entities, "Dobradiça #{k + 1}", c, metal) }

          f = plano[:folha]
          folha = ents.add_group
          folha.name = 'Folha'
          inst = folha.entities.add_instance(definicao_folha(f[:definicao], model, madeira), JG.transladar(f[:origem]))
          inst.name = 'Folha da porta'
          inox = JG.material(model, 'MF Inox escovado', [192, 195, 198])
          f[:ferragens].each { |n, c| JG.peca(folha.entities, n, c, c[:material] == :inox ? inox : metal) }
          folha.transformation = JG.girar(f[:eixo], f[:angulo])
        end

        # Reaproveitada por chave (modelo, medidas, tom): portas iguais
        # compartilham a folha.
        def self.definicao_folha(spec, model, madeira)
          JG.reaproveitar(spec, model) do |d|
            spec[:pecas].each { |n, c| JG.peca(d.entities, n, c, madeira, 'folha') }
            vidro = JG.material(model, 'MF Vidro incolor', [196, 222, 220], 0.24)
            spec[:vidros].each { |n, c| JG.peca(d.entities, n, c, vidro) }
          end
        end
      end
    end
  end
end
