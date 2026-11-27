# Monta a porta-balcão pantográfica (Pantografica::Formulas): caixaria,
# guarnição, moldura, batentes e venezianas pelas mesmas rotinas da janela;
# folhas de vidro em sanfona (definição reaproveitada por medida e tom).

module MF
  module JanelaParametrica
    module Pantografica
      module Geometria
        extend ProdutoSimples
        JG = JanelaParametrica::Geometria
        JF = JanelaParametrica::Formulas
        DICIONARIO = 'mf_pantografica'
        TITULO = 'Porta-balcão pantográfica'
        FORMULAS = Formulas

        CAMPOS = {
          largura: ['Largura', 'Largura total (caixaria)', :comprimento],
          altura: ['Altura', 'Altura total (caixaria)', :comprimento],
          profundidade: ['Profundidade', 'Espessura da parede', :comprimento],
          venezianas: ['Venezianas', 'Venezianas por fora', :lista, '&Sim=1&Não=0&'],
          madeira: ['Acabamento', 'Acabamento', :lista, "&#{JF::TONS_MADEIRA.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"],
          guarnicao_larg: ['GuarnicaoLargura', 'Largura da guarnição (mín. 5)', :comprimento],
          moldura: ['Moldura', 'Moldura externa', :lista, "&#{JF::ACABAMENTOS_MOLDURA.map { |id, nome| "#{nome}=#{id}" }.join('&')}&"],
          moldura_larg: ['MolduraLargura', 'Largura da moldura', :comprimento],
          travessa: ['Travessa', 'Altura da travessa do vidro (centro, do piso)', :comprimento],
          abertura_vidro_esquerda: ['AberturaVidroEsquerda', 'Abertura do vidro esquerdo (%)', :numero],
          abertura_vidro_direita: ['AberturaVidroDireita', 'Abertura do vidro direito (%)', :numero],
          abertura_esquerda: ['AberturaEsquerda', 'Abertura veneziana esquerda (%)', :numero],
          abertura_direita: ['AberturaDireita', 'Abertura veneziana direita (%)', :numero]
        }.freeze

        def self.nome_definicao(params)
          "Porta-balcão pantográfica MF #{JG.tipo_acabamento(params[:madeira])} #{JF.num(params[:largura])}x#{JF.num(params[:altura])} cm"
        end

        def self.preencher(ents, plano, model)
          v = plano[:valores]
          madeira = JG.material_madeira(model, v[:madeira])
          ferragem = JG.material_ferragem(model)

          caixaria = ents.add_group
          caixaria.name = 'Caixaria'
          plano[:caixaria].each { |nome, c| JG.peca(caixaria.entities, nome, c, madeira) }
          JG.colocar_guarnicoes(ents, plano[:guarnicoes], v[:guarnicao], model, madeira)
          JG.colocar_molduras(ents, plano[:molduras], v[:moldura], model, madeira)
          batentes = ents.add_group
          batentes.name = 'Batentes'
          plano[:batentes].each { |nome, c| JG.peca_caixa(batentes.entities, nome, c, madeira) }
          JG.montar_venezianas(ents, plano[:venezianas], model, madeira, ferragem) if plano[:venezianas]

          folha = definicao_folha_vidro(plano[:folha_vidro], model, madeira)
          plano[:vidros].each do |lado|
            grupo = ents.add_group
            grupo.name = lado[:nome]
            lado[:dobradicas_fixas].each { |c| JG.peca(grupo.entities, 'Dobradiça', c, ferragem) }
            externa = grupo.entities.add_group
            externa.name = 'Folha externa'
            JG.colocar_folha(externa.entities, folha, lado[:externa], madeira, ferragem)
            interna = externa.entities.add_group
            interna.name = 'Folha interna'
            JG.colocar_folha(interna.entities, folha, lado[:interna], madeira, ferragem)
            interna.transformation = JG.girar(lado[:interna][:eixo], lado[:interna][:angulo])
            externa.transformation = JG.girar(lado[:externa][:eixo], lado[:externa][:angulo])
          end
        end

        def self.definicao_folha_vidro(spec, model, madeira)
          JG.reaproveitar(spec, model) do |d|
            spec[:pecas].each { |n, c| JG.peca(d.entities, n, c, madeira, 'vidro_sanfona') }
            vidro = JG.material(model, 'MF Vidro incolor', [196, 222, 220], 0.24)
            spec[:vidros].each { |n, c| JG.peca(d.entities, n, c, vidro) }
          end
        end
      end
    end
  end
end
