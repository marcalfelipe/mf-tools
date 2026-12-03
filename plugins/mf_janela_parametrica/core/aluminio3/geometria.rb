# Monta a porta-balcão de alumínio de correr (2 a 8 folhas, Aluminio3::Formulas) no
# SketchUp. Materiais: aluminio_branco / aluminio_preto (os mesmos da
# portinhola), vidro e ferragem do Esquadrias MF.

module MF
  module JanelaParametrica
    module Aluminio3
      module Geometria
        extend ProdutoSimples
        JG = JanelaParametrica::Geometria
        DICIONARIO = 'mf_aluminio3'
        TITULO = 'Porta-balcão de alumínio'
        FORMULAS = Formulas

        # Esquerda/direita vistas de FORA.
        CAMPOS = {
          largura: ['Largura', 'Largura total (marco)', :comprimento],
          altura: ['Altura', 'Altura total (marco)', :comprimento],
          profundidade: ['Profundidade', 'Espessura da parede (marco de 10 no meio)', :comprimento],
          cor: ['Cor', 'Cor', :lista, "&#{Formulas::CORES.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"],
          fixa: ['Fixa', 'Folha fixa (vista de fora)', :lista, '&À esquerda=1&À direita=2&'],
          travessa: ['Travessa', 'Altura da travessa (centro, do piso)', :comprimento],
          abertura: ['Abertura', 'Abertura das folhas móveis (%)', :numero],
          persiana: ['Persiana', 'Persiana integrada', :lista, '&Não=0&Sim=1&'],
          abertura_persiana: ['AberturaPersiana', 'Persiana recolhida (%)', :numero],
          folhas: ['Folhas', 'Número de folhas (2 a 8)', :numero]
        }.freeze

        def self.nome_definicao(params)
          cor = params[:cor] == 2 ? 'preto' : 'branco'
          persiana = params[:persiana] == 1 ? ' com persiana' : ''
          "Porta-balcão alumínio #{cor} #{params[:folhas] || 3} folhas#{persiana} #{Formulas.num(params[:largura])}x#{Formulas.num(params[:altura])} cm"
        end

        def self.preencher(ents, plano, model)
          # Mesmas cores, materiais e persiana da janela de alumínio.
          mats = JanelaAluminio::Geometria.materiais(model, plano[:valores][:cor])
          JanelaAluminio::Geometria.colocar_fixas(ents, plano[:persiana], mats, model) unless plano[:persiana].empty?
          marco = ents.add_group
          marco.name = 'Marco'
          plano[:marco].each { |n, c| peca_lisa(marco.entities, n, c, mats[:cor]) }
          plano[:folhas].each do |f|
            g = ents.add_group
            g.name = f[:nome]
            f[:pecas].each { |n, (c, papel)| peca_lisa(g.entities, n, c, mats[papel]) }
            g.transformation = JG.transladar(f[:origem])
          end
        end
      end
    end
  end
end
