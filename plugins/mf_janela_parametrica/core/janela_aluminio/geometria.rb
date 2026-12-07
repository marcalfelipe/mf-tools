# Monta a janela de alumínio (JanelaAluminio::Formulas) no SketchUp: marco,
# arremate, peitoril e persiana num grupo cada; folhas em grupos próprios.
# Lâminas da persiana com a mesma medida viram UMA definição (rápido).

module MF
  module JanelaParametrica
    module JanelaAluminio
      module Geometria
        extend ProdutoSimples
        JG = JanelaParametrica::Geometria
        DICIONARIO = 'mf_janela_aluminio'
        TITULO = 'Janela de alumínio'
        FORMULAS = Formulas

        CAMPOS = {
          largura: ['Largura', 'Largura total (marco)', :comprimento],
          altura: ['Altura', 'Altura total (com a caixa da persiana)', :comprimento],
          profundidade: ['Profundidade', 'Espessura da parede', :comprimento],
          modelo: ['Modelo', 'Modelo', :lista, "&#{Formulas::MODELOS.map { |id, nome| "#{nome}=#{id}" }.join('&')}&"],
          cor: ['Cor', 'Cor', :lista, "&#{Formulas::CORES.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"],
          persiana: ['Persiana', 'Persiana integrada', :lista, '&Não=0&Sim=1&'],
          abertura_persiana: ['AberturaPersiana', 'Persiana recolhida (%)', :numero],
          abertura: ['Abertura', 'Abertura da folha (%)', :numero],
          arremate: ['Arremate', 'Arremate por dentro', :lista, '&Sim=1&Não=0&'],
          peitoril: ['Peitoril', 'Peitoril de pedra', :lista, '&Não=0&Sim=1&'],
          folhas: ['Folhas', 'Número de folhas de correr (2 a 8)', :numero]
        }.freeze

        def self.nome_definicao(params)
          cor = params[:cor] == 2 ? 'preto' : 'branco'
          modelo = params[:modelo] == 2 ? 'guilhotina' : (params[:folhas].to_i > 2 ? "correr #{params[:folhas]} folhas" : 'correr')
          persiana = params[:persiana] == 1 ? ' com persiana' : ''
          "Janela alumínio #{cor} #{modelo}#{persiana} #{Formulas.num(params[:largura])}x#{Formulas.num(params[:altura])} cm"
        end

        def self.materiais(model, cor)
          _, nome, rgb = Formulas::CORES.fetch(cor)
          {
            cor: JG.material(model, nome, rgb),
            vidro: JG.material(model, 'MF Vidro incolor', [196, 222, 220], 0.24),
            ferragem: JG.material(model, 'metal_ferragem', [140, 140, 148]),
            escova: JG.material(model, 'MF Escovinha', [45, 45, 48]),
            pedra: JG.material(model, 'MF Peitoril granito', [126, 124, 120])
          }.tap { |m| m[:fita] = m[:cor] }
        end

        def self.preencher(ents, plano, model)
          mats = materiais(model, plano[:valores][:cor])
          colocar_fixas(ents, plano[:fixas], mats, model)
          plano[:folhas].each do |f|
            g = ents.add_group
            g.name = f[:nome]
            f[:pecas].each { |n, (c, papel)| peca_lisa(g.entities, n, c, mats[papel]) }
            g.transformation = JG.transladar(f[:origem])
          end
        end

        # Peças fixas agrupadas pelo começo do nome (Marco, Arremate,
        # Peitoril, persiana). Lâminas iguais compartilham uma definição.
        def self.colocar_fixas(ents, fixas, mats, model)
          grupos = {}
          laminas = {}
          fixas.each do |nome, (c, papel)|
            chave =
              case nome
              when /\AMarco/ then 'Marco'
              when /\AArremate/ then 'Arremate'
              when /\APeitoril/ then 'Peitoril'
              else 'Persiana'
              end
            g = (grupos[chave] ||= ents.add_group.tap { |gr| gr.name = chave })
            if nome.start_with?('Lâmina') && c[:tipo] == :prisma_yz
              laminas[nome] = c
              next
            end
            peca_lisa(g.entities, nome, c, mats[papel])
          end
          colocar_laminas(grupos['Persiana'], laminas, mats[:cor], model) unless laminas.empty?
        end

        def self.colocar_laminas(grupo, laminas, material, model)
          laminas.each do |nome, c|
            z0 = c[:pontos].map(&:last).min
            local = c.merge(pontos: c[:pontos].map { |y, z| [y, z - z0] })
            alt = local[:pontos].map(&:last).max
            spec = { chave: format('lamina_persiana|v1|%s|%.3f|%.3f|%.3f|%.3f', material.name, c[:x][0], c[:x][1], alt, local[:pontos][0][0]),
                     nome: "Lâmina de persiana #{Formulas.num(c[:x][1] - c[:x][0])} cm" }
            d = JG.reaproveitar(spec, model) { |df| peca_lisa(df.entities, 'Lâmina', local, material) }
            inst = grupo.entities.add_instance(d, JG.transladar([0, 0, z0]))
            inst.name = nome
          end
        end
      end
    end
  end
end
