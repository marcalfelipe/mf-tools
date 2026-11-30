# Interface de "produto" (criar, ler, gravar, redesenhar, painel_*) comum
# aos produtos de fórmulas em Ruby puro (sem Dentaku). Cada produto faz
# `extend ProdutoSimples` no seu módulo Geometria e define as constantes
# DICIONARIO, CAMPOS, TITULO e FORMULAS (com PADRAO, INTEIRAS, resolver,
# parametros), além de nome_definicao e preencher.

module MF
  module JanelaParametrica
    module ProdutoSimples
      def criar(entities, transformacao, parametros = {})
        plano = resolver(**parametros)
        params = parametros(plano[:valores])
        model = entities.model
        model.start_operation("Criar #{self::TITULO}", true)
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

      def redesenhar(instancia, novos)
        Geometria.trocar_conteudo(instancia, novos, self)
      end

      def resolver(**params)
        self::FORMULAS.resolver(**params)
      end

      def parametros(valores)
        self::FORMULAS.parametros(valores)
      end

      def ler(instancia)
        dic = instancia.attribute_dictionary(self::DICIONARIO)
        raise ArgumentError, "Essa instância não é uma #{self::TITULO} MF." if dic.nil?

        f = self::FORMULAS
        f::PADRAO.to_h do |k, padrao|
          bruto = dic[k.to_s]
          [k, bruto.nil? ? padrao : (f::INTEIRAS.include?(k) ? bruto.to_i : bruto.to_f)]
        end
      end

      def gravar(instancia, params)
        f = self::FORMULAS
        params.each { |k, v| instancia.set_attribute(self::DICIONARIO, k.to_s, f::INTEIRAS.include?(k) ? v.to_i : v.to_f) }
        OpcoesComponente.gravar(instancia, params, self::CAMPOS)
      end

      def painel_ler(instancia)
        OpcoesComponente.ler(instancia, self::CAMPOS)
      end

      def painel_alterados(instancia, params)
        OpcoesComponente.alterados(instancia, params, self::CAMPOS)
      end

      def painel_gravar(instancia, params)
        OpcoesComponente.gravar(instancia, params, self::CAMPOS)
      end

      # Grupo com faces pintadas dos dois lados (cor lisa, sem veio).
      def peca_lisa(ents, nome, c, material)
        g = Geometria.peca(ents, nome, c.merge(chanfro: c[:chanfro] || 0.0), nil)
        g.entities.grep(Sketchup::Face).each do |f|
          f.material = material
          f.back_material = material
        end
        g.material = material
        suavizar(g.entities)
        g
      end

      # Perfis curvos (caixa da persiana, lâminas, régua): as arestas entre
      # faces quase alinhadas ficam suaves — a curva aparece lisa, sem os
      # segmentos desenhados.
      ANGULO_SUAVE = 25.0 * Math::PI / 180

      def suavizar(ents)
        ents.grep(Sketchup::Edge).each do |e|
          f1, f2 = e.faces
          next unless f1 && f2 && e.faces.length == 2
          next unless f1.normal.angle_between(f2.normal) < ANGULO_SUAVE

          e.soft = true
          e.smooth = true
        end
      end
    end
  end
end
