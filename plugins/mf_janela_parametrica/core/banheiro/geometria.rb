# Monta a janela de banheiro maxim-ar (Banheiro::Formulas): caixaria,
# guarnição e moldura pelas mesmas rotinas da janela; batentes; folha de
# vidro (definição reaproveitada por medida, tom e vidro) com a alavanca,
# num grupo girado/descido conforme a abertura.

module MF
  module JanelaParametrica
    module Banheiro
      module Geometria
        extend ProdutoSimples
        JG = JanelaParametrica::Geometria
        JF = JanelaParametrica::Formulas
        DICIONARIO = 'mf_banheiro'
        TITULO = 'Janela de banheiro'
        FORMULAS = Formulas

        CAMPOS = {
          largura: ['Largura', 'Largura total (caixaria)', :comprimento],
          altura: ['Altura', 'Altura total (caixaria)', :comprimento],
          profundidade: ['Profundidade', 'Espessura da parede', :comprimento],
          madeira: ['Acabamento', 'Acabamento', :lista, "&#{JF::TONS_MADEIRA.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"],
          vidro: ['Vidro', 'Vidro', :lista, "&#{Formulas::VIDROS.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"],
          guarnicao_larg: ['GuarnicaoLargura', 'Largura da guarnição (mín. 5)', :comprimento],
          pingadeira: ['Pingadeira', 'Pingadeira (peitoril preto saindo 3 cm)', :lista, '&Sim=1&Não=0&'],
          moldura: ['Moldura', 'Moldura externa', :lista, "&#{JF::ACABAMENTOS_MOLDURA.map { |id, nome| "#{nome}=#{id}" }.join('&')}&"],
          moldura_larg: ['MolduraLargura', 'Largura da moldura', :comprimento],
          abertura: ['Abertura', 'Abertura do maxim-ar (%)', :numero]
        }.freeze

        def self.nome_definicao(params)
          "Janela de banheiro maxim-ar MF #{JG.tipo_acabamento(params[:madeira])} #{JF.num(params[:largura])}x#{JF.num(params[:altura])} cm"
        end

        def self.preencher(ents, plano, model)
          v = plano[:valores]
          madeira = JG.material_madeira(model, v[:madeira])
          ferragem = JG.material_ferragem(model)

          caixaria = ents.add_group
          caixaria.name = 'Caixaria'
          preto = plano[:caixaria].values.any? { |c| c[:material] == :preto } ? JG.material(model, 'MF Pingadeira preta', [34, 34, 36]) : nil
          plano[:caixaria].each { |nome, c| JG.peca(caixaria.entities, nome, c, c[:material] == :preto ? preto : madeira) }
          JG.colocar_guarnicoes(ents, plano[:guarnicoes], v[:guarnicao], model, madeira)
          JG.colocar_molduras(ents, plano[:molduras], v[:moldura], model, madeira)
          batentes = ents.add_group
          batentes.name = 'Batentes'
          plano[:batentes].each { |nome, c| JG.peca_caixa(batentes.entities, nome, c, madeira) }

          f = plano[:folha]
          _, nome_vidro, rgb, alpha = Formulas::VIDROS.fetch(v[:vidro])
          vidro = JG.material(model, nome_vidro, rgb, alpha)
          definicao = JG.reaproveitar(f[:definicao], model) do |d|
            f[:definicao][:pecas].each { |n, c| JG.peca_caixa(d.entities, n, c, madeira, 'maxim_ar') }
            JG.peca_caixa(d.entities, 'Vidro', f[:definicao][:vidro], vidro)
          end
          grupo = ents.add_group
          grupo.name = 'Folha maxim-ar'
          inst = grupo.entities.add_instance(definicao, Geom::Transformation.new)
          inst.name = 'Folha maxim-ar'
          f[:extras].each { |n, c| JG.peca(grupo.entities, n, c, ferragem) }
          grupo.transformation = transformacao_folha(f)
        end

        # Origem da folha → gira em X no eixo (aresta de cima da face
        # interna) → desce pelo marco.
        def self.transformacao_folha(f)
          ey, ez = f[:eixo]
          giro = Geom::Transformation.rotation(Geom::Point3d.new(0, ey.cm, ez.cm), X_AXIS, f[:angulo] * Math::PI / 180)
          descida = Geom::Transformation.translation(Geom::Vector3d.new(0, 0, -f[:descida].cm))
          descida * giro * JG.transladar(f[:origem])
        end
      end
    end
  end
end
