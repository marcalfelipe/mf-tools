# Desenha a janela a partir do plano de Formulas.resolver — não calcula nada
# por conta própria. Estrutura:
#
#   Janela MF madeira L×H (componente)
#   ├── Caixaria (grupo: peitoril, cabeceira, 2 montantes)
#   ├── Trilhos (grupo: 3 inferiores + 3 superiores)
#   ├── Folhas de correr (2: externa/interna; ou 4: pontas fixas no trilho
#   │   externo + 2 centrais no interno) — todas instâncias da mesma definição
#   └── Veneziana esquerda / direita (grupo, só se venezianas = 1)
#       ├── dobradiças fixas na caixaria (pino + chapa)
#       └── Folha externa (grupo girado no eixo da dobradiça da caixaria)
#           ├── instância de "Folha veneziana" + chapas/pinos das dobradiças
#           └── Folha interna (grupo girado no eixo da dobradiça do meio)
#
# As 4 folhas de veneziana usam a mesma definição, e dentro dela as palhetas
# usam a mesma definição de palheta. Subdefinições são reaproveitadas pela
# chave (medidas) e as órfãs são removidas a cada redesenho.

require 'zlib'

module MF
  module JanelaParametrica
    module Geometria
      DICIONARIO = 'mf_janela'
      MARCA_PARTE = 'mf_janela_parte'
      SEGMENTOS_PINO = 16

      def self.criar(entities, transformacao, parametros = {})
        plano = Formulas.resolver(**parametros)
        params = Formulas.parametros(plano[:valores])
        model = entities.model
        model.start_operation('Criar Janela de Madeira', true)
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

      def self.atualizar(instancia, novos)
        model = instancia.model
        model.start_operation('Atualizar Janela de Madeira', true)
        redesenhar(instancia, novos)
        model.commit_operation
        limpar_orfas_apos_commit(model)
        instancia
      rescue StandardError
        model&.abort_operation
        raise
      end

      # Sem operação própria — quem chama abre/fecha a operação de undo.
      # Uma cópia da janela compartilha a definição com a original; separa
      # antes de redesenhar, senão as duas mudariam juntas.
      #
      # Troca atômica: o ajuste roda numa operação transparente, que não pode
      # ser abortada (abortaria a Escala do usuário). Então qualquer falha
      # aqui desfaz o que este método fez e relança, deixando instância,
      # definição, nome e atributos exatamente como estavam:
      # 1. separa a definição (se compartilhada);
      # 2. monta o novo conteúdo num grupo provisório e o explode — o antigo
      #    continua lá;
      # 3. renomeia e grava os parâmetros;
      # 4. só então apaga o conteúdo antigo (último passo).
      def self.redesenhar(instancia, novos)
        trocar_conteudo(instancia, novos, self)
      end

      # Interface de "produto" (janela, porta…) usada pelo redesenho atômico
      # e pelo Ajuste: ler, resolver, parametros, nome_definicao, preencher,
      # gravar, redesenhar, painel_ler/painel_alterados/painel_gravar.
      def self.resolver(**params)
        Formulas.resolver(**params)
      end

      def self.parametros(valores)
        Formulas.parametros(valores)
      end

      def self.painel_ler(instancia)
        OpcoesComponente.ler(instancia)
      end

      def self.painel_alterados(instancia, params)
        OpcoesComponente.alterados(instancia, params)
      end

      def self.painel_gravar(instancia, params)
        OpcoesComponente.gravar(instancia, params)
      end

      def self.trocar_conteudo(instancia, novos, produto)
        params_antigos = produto.ler(instancia)
        plano = produto.resolver(**params_antigos.merge(novos))
        params = produto.parametros(plano[:valores])
        model = instancia.model
        original = instancia.definition
        nome_antigo = original.name
        provisorio = nil
        novas = nil
        begin
          instancia.make_unique if original.count_instances > 1
          definicao = instancia.definition
          antigas = definicao.entities.to_a
          provisorio = definicao.entities.add_group
          produto.preencher(provisorio.entities, plano, model)
          novas = provisorio.explode
          raise 'não foi possível explodir o grupo provisório' unless novas

          # Reatribuir o mesmo nome faz o SketchUp achar que colidiu ("…#1").
          novo_nome = produto.nome_definicao(params)
          definicao.name = novo_nome unless definicao.name == novo_nome
          produto.gravar(instancia, params)
          definicao.entities.erase_entities(antigas.select(&:valid?))
        rescue StandardError
          desfazer_redesenho(instancia, original, nome_antigo, params_antigos, provisorio, novas, produto)
          raise
        end
        instancia
      end

      def self.desfazer_redesenho(instancia, original, nome_antigo, params_antigos, provisorio, novas, produto = self)
        definicao = instancia.definition
        lixo = Array(novas).select { |e| e.respond_to?(:valid?) && e.valid? && e.parent == definicao }
        definicao.entities.erase_entities(lixo) unless lixo.empty?
        provisorio.erase! if provisorio&.valid?
        unless definicao == original
          # make_unique tinha separado uma cópia: volta pra definição de antes.
          instancia.definition = original
          instancia.model.definitions.remove(definicao) if definicao.valid? && definicao.instances.empty?
        end
        original.name = nome_antigo unless original.name == nome_antigo
        produto.gravar(instancia, params_antigos)
      rescue StandardError => e
        puts "MF Janela Paramétrica: falha ao restaurar após erro no redesenho — #{e.class}: #{e.message}"
      end

      def self.ler(instancia)
        dic = instancia.attribute_dictionary(DICIONARIO)
        raise ArgumentError, 'Essa instância não é uma Janela MF.' if dic.nil?

        Formulas::PADRAO.to_h do |k, padrao|
          bruto = dic[k.to_s]
          [k, bruto.nil? ? padrao : (Formulas::INTEIRAS.include?(k) ? bruto.to_i : bruto.to_f)]
        end
      end

      def self.gravar(instancia, params)
        params.each { |k, v| instancia.set_attribute(DICIONARIO, k.to_s, Formulas::INTEIRAS.include?(k) ? v.to_i : v.to_f) }
        OpcoesComponente.gravar(instancia, params)
      end

      # Termina em " cm": se o nome terminasse em dígito, numa colisão o
      # SketchUp trataria os dígitos finais como contador ("…x#1").
      def self.nome_definicao(params)
        extra = params[:modelo] == 2 ? ' guilhotina' : (params[:folhas_correr].to_i > 2 ? " #{params[:folhas_correr]} folhas" : '')
        extra += ' com persiana' if params[:persiana] == 1
        "#{params[:balcao] == 1 ? 'Porta-balcão' : 'Janela'} MF #{tipo_acabamento(params[:madeira])}#{extra} #{Formulas.num(params[:largura])}x#{Formulas.num(params[:altura])} cm"
      end

      # "madeira" ou "alumínio" — para o nome da definição.
      def self.tipo_acabamento(tom)
        nome, _, tipo = Formulas::TONS_MADEIRA.fetch(tom.to_i) { [] }
        tipo == :solido ? nome.downcase : 'madeira' # "alumínio branco" / "alumínio preto"
      end

      def self.preencher(ents, plano, model)
        madeira = material_madeira(model, plano[:valores][:madeira])

        caixaria = ents.add_group
        caixaria.name = 'Caixaria'
        # Pingadeira (peitoril de caimento) é preta, sem veio.
        preto = plano[:caixaria].values.any? { |c| c[:material] == :preto } ? material(model, 'MF Pingadeira preta', [34, 34, 36]) : nil
        plano[:caixaria].each { |nome, c| peca(caixaria.entities, nome, c, c[:material] == :preto ? preto : madeira) }

        trilhos = ents.add_group
        trilhos.name = 'Trilhos'
        plano[:trilhos].each { |nome, c| peca_caixa(trilhos.entities, nome, c, madeira) }

        colocar_guarnicoes(ents, plano[:guarnicoes], plano[:valores][:guarnicao], model, madeira)
        colocar_molduras(ents, plano[:molduras], plano[:valores][:moldura], model, madeira)

        unless plano[:batentes].empty?
          batentes = ents.add_group
          batentes.name = 'Batentes'
          plano[:batentes].each { |nome, c| peca_caixa(batentes.entities, nome, c, madeira) }
        end

        ferragem = material_ferragem(model)
        correr = definicao_folha_correr(plano[:correr][:definicao], model, madeira)
        plano[:correr][:instancias].each do |nome, spec|
          grupo = ents.add_group
          grupo.name = nome
          inst = grupo.entities.add_instance(correr, Geom::Transformation.new)
          inst.name = 'Folha de correr'
          spec[:extras].each { |n, c| peca(grupo.entities, n, c, ferragem) }
          grupo.transformation = transladar(spec[:origem])
        end

        montar_venezianas(ents, plano[:venezianas], model, madeira, ferragem) if plano[:venezianas]
        return unless plano[:persiana]

        # Persiana integrada (acabamento de alumínio): mesmas peças e
        # materiais da janela de alumínio, na cor do acabamento.
        mats = JanelaAluminio::Geometria.materiais(model, plano[:valores][:madeira] == 7 ? 2 : 1)
        JanelaAluminio::Geometria.colocar_fixas(ents, plano[:persiana], mats, model)
      end

      # Guarnição (janela e porta): sempre a madeira/tom da esquadria; o veio
      # segue o lado maior de cada régua (aplicar_veio), como nas outras peças.
      def self.colocar_guarnicoes(ents, pecas, _acabamento, _model, madeira)
        return if pecas.nil? || pecas.empty?

        grupo = ents.add_group
        grupo.name = 'Guarnições'
        pecas.each { |nome, c| peca(grupo.entities, nome, c, madeira, 'guarnicao') }
      end

      # Moldura externa (janela e porta): 1 = branca (pintada, cor lisa),
      # 2 = madeira da esquadria (veio pelo lado maior).
      def self.colocar_molduras(ents, pecas, acabamento, model, madeira)
        return if pecas.nil? || pecas.empty?

        material = acabamento.to_i == 2 ? madeira : material(model, 'MF Moldura branca', [243, 242, 238])
        grupo = ents.add_group
        grupo.name = 'Moldura'
        pecas.each { |nome, c| peca(grupo.entities, nome, c, material, 'moldura') }
      end

      def self.material_ferragem(model)
        # Bronze bem escuro em vez de preto puro: o preto chapado apaga o
        # sombreamento e as dobradiças viravam "blocos".
        material(model, 'MF Ferragem preta', [58, 52, 46])
      end

      def self.definicao_folha_correr(spec, model, madeira)
        reaproveitar(spec, model) do |d|
          spec[:pecas].each { |nome, c| peca_caixa(d.entities, nome, c, madeira) }
          peca_caixa(d.entities, 'Vidro', spec[:vidro].merge(chanfro: 0.0), material(model, 'MF Vidro incolor', [196, 222, 220], 0.24))
        end
      end

      def self.montar_venezianas(ents, venez, model, madeira, metal)
        # Duas variantes da folha (externa / interna), com trechos de veio
        # diferentes — as 4 folhas não ficam idênticas.
        folha_externa = definicao_folha_veneziana(venez[:folha], model, madeira, 0)
        folha_interna = definicao_folha_veneziana(venez[:folha], model, madeira, 1)

        venez[:lados].each do |lado|
          grupo_lado = ents.add_group
          grupo_lado.name = lado[:nome]
          lado[:dobradicas_fixas].each { |c| peca(grupo_lado.entities, 'Dobradiça', c, metal) }

          externa = grupo_lado.entities.add_group
          externa.name = 'Folha externa'
          colocar_folha(externa.entities, folha_externa, lado[:externa], madeira, metal)

          interna = externa.entities.add_group
          interna.name = 'Folha interna'
          colocar_folha(interna.entities, folha_interna, lado[:interna], madeira, metal)

          interna.transformation = girar(lado[:interna][:eixo], lado[:interna][:angulo])
          externa.transformation = girar(lado[:externa][:eixo], lado[:externa][:angulo])
        end
      end

      def self.colocar_folha(ents, definicao, spec, madeira, metal)
        inst = ents.add_instance(definicao, transladar(spec[:origem]))
        inst.name = 'Folha veneziana'
        inst.material = madeira
        spec[:dobradicas].each { |c| peca(ents, 'Dobradiça', c, metal) }
        spec[:extras].each { |n, c| peca(ents, n, c, metal) }
      end

      def self.definicao_folha_veneziana(spec, model, madeira, variante)
        rotulo = %w[A B][variante]
        spec_var = spec.merge(chave: "#{spec[:chave]}|f#{variante}", nome: "#{spec[:nome]} #{rotulo}")
        reaproveitar(spec_var, model) do |d|
          spec[:pecas].each { |nome, c| peca(d.entities, nome, c, madeira, "folha#{variante}") }
          pal = spec[:palheta]
          palhetas = (0...pal[:variantes]).map do |k|
            definicao_palheta(pal.merge(chave: "#{pal[:chave]}|p#{k}", nome: "#{pal[:nome]} #{k + 1}"), model, madeira)
          end
          # Sorteio determinístico (mesma janela → mesmo veio) e sem repetir
          # a vizinha de baixo: alternância fixa formava faixas periódicas.
          anterior = nil
          spec[:palhetas].each_with_index do |origem, k|
            escolha = Zlib.crc32("#{variante}|#{k}") % palhetas.length
            escolha = (escolha + 1) % palhetas.length if escolha == anterior
            anterior = escolha
            p = d.entities.add_instance(palhetas[escolha], transladar(origem.first(3)))
            p.name = 'Palheta'
          end
        end
      end

      # Seção da palheta no plano YZ (centrada na origem, inclinada `ang`
      # graus, borda de fora mais baixa pra escoar a água), extrudada em X.
      def self.definicao_palheta(spec, model, madeira)
        reaproveitar(spec, model) do |d|
          a = spec[:ang] * Math::PI / 180
          u = [Math.cos(a), Math.sin(a)]
          n = [-Math.sin(a), Math.cos(a)]
          meia_l = spec[:larg] / 2.0
          meia_e = spec[:esp] / 2.0
          c = [spec[:chanfro].to_f, meia_e * 0.9].min
          # Seção de 8 lados: retângulo com os 4 cantos chanfrados (borda
          # quebrada, como palheta de verdade), em coordenadas (ao longo, normal).
          secao = [[-meia_l + c, -meia_e], [meia_l - c, -meia_e], [meia_l, -meia_e + c], [meia_l, meia_e - c],
                   [meia_l - c, meia_e], [-meia_l + c, meia_e], [-meia_l, meia_e - c], [-meia_l, -meia_e + c]]
          cantos = secao.map do |sl, sn|
            y = sl * u[0] + sn * n[0]
            z = sl * u[1] + sn * n[1]
            Geom::Point3d.new(0, y.cm, z.cm)
          end
          face = d.entities.add_face(cantos)
          face.reverse! if face.normal.x < 0
          face.pushpull(spec[:comp].cm)
          aplicar_veio(d.entities, madeira, spec[:chave]) if madeira.texture
        end
      end

      def self.reaproveitar(spec, model)
        existente = model.definitions.find { |d| d.valid? && d.get_attribute(MARCA_PARTE, 'chave') == spec[:chave] }
        if existente
          existente.name = spec[:nome] unless existente.name == spec[:nome]
          return existente
        end

        d = model.definitions.add(spec[:nome])
        d.set_attribute(MARCA_PARTE, 'chave', spec[:chave])
        yield d
        d
      end

      # Depois do clear!, as subdefinições antigas continuam com instâncias
      # "válidas" dentro dos grupos apagados até a operação ser confirmada
      # — por isso a limpeza roda após o commit, numa operação transparente
      # (grudada na anterior: um Ctrl+Z desfaz as duas juntas).
      def self.limpar_orfas_apos_commit(model)
        model.start_operation('Limpar definições da Janela MF', true, false, true)
        limpar_orfas(model)
        model.commit_operation
      end

      def self.limpar_orfas(model)
        loop do
          orfas = model.definitions.select { |d| d.valid? && !d.group? && d.get_attribute(MARCA_PARTE, 'chave') && d.instances.empty? }
          break if orfas.empty?

          orfas.each { |d| model.definitions.remove(d) }
        end
      end

      # `sal` diferencia o veio de peças iguais em variantes diferentes
      # (ex.: folha externa × interna da veneziana).
      def self.peca(ents, nome, c, material, sal = '')
        case c[:tipo]
        when :cilindro then peca_cilindro(ents, nome, c, material)
        when :prisma_xz then peca_prisma(ents, nome, c, material, sal)
        when :prisma_yz then peca_prisma_yz(ents, nome, c, material, sal)
        when :puxador_alca then peca_puxador_alca(ents, nome, c, material)
        else peca_caixa(ents, nome, c, material, sal)
        end
      end

      # Polígono no plano frontal (XZ) em y0, extrudado em +Y até y1.
      def self.peca_prisma(ents, nome, c, material, sal = '')
        g = ents.add_group
        g.name = nome
        y0, y1 = c[:y].map(&:cm)
        face = g.entities.add_face(c[:pontos].map { |x, z| Geom::Point3d.new(x.cm, y0, z.cm) })
        face.reverse! if face.normal.y < 0
        face.pushpull(y1 - y0)
        pintar(g, material, "#{sal}|#{nome}|#{c[:pontos].inspect}")
        g
      end

      # Polígono no corte lateral (YZ) em x0, extrudado em +X até x1.
      def self.peca_prisma_yz(ents, nome, c, material, sal = '')
        g = ents.add_group
        g.name = nome
        x0, x1 = c[:x].map(&:cm)
        face = g.entities.add_face(c[:pontos].map { |y, z| Geom::Point3d.new(x0, y.cm, z.cm) })
        face.reverse! if face.normal.x < 0
        face.pushpull(x1 - x0)
        pintar(g, material, "#{sal}|#{nome}|#{c[:pontos].inspect}")
        g
      end

      # Madeira texturizada: veio mapeado face a face. Outros materiais
      # (vidro, metal): cor sólida no grupo.
      def self.pintar(grupo, material, semente)
        return unless material

        material.texture ? aplicar_veio(grupo.entities, material, semente) : grupo.material = material
      end

      # Microchanfro (cm) nas 4 arestas ao longo do comprimento da peça:
      # separa visualmente as peças nas juntas e pega luz nas quinas, como
      # madeira aparelhada. `chanfro: 0` na peça desliga (vidro, peitoril).
      CHANFRO = 0.15

      # Caixa alinhada aos eixos: seção transversal (com cantos chanfrados)
      # extrudada ao longo do eixo mais comprido.
      def self.peca_caixa(ents, nome, c, material, sal = '')
        g = ents.add_group
        g.name = nome
        lim = { x: c[:x], y: c[:y], z: c[:z] }
        tam = lim.transform_values { |(a, b)| b - a }
        longo = tam.max_by { |_, t| t }.first
        a1, a2 = %i[x y z] - [longo]
        ch = [(c[:chanfro] || CHANFRO).to_f, 0.3 * [tam[a1], tam[a2]].min].min
        u0, u1 = lim[a1]; w0, w1 = lim[a2]
        secao =
          if ch > 0.01
            [[u0 + ch, w0], [u1 - ch, w0], [u1, w0 + ch], [u1, w1 - ch], [u1 - ch, w1], [u0 + ch, w1], [u0, w1 - ch], [u0, w0 + ch]]
          else
            [[u0, w0], [u1, w0], [u1, w1], [u0, w1]]
          end
        l0, l1 = lim[longo]
        ponto = lambda do |u, w|
          q = { a1 => u, a2 => w, longo => l0 }
          Geom::Point3d.new(q[:x].cm, q[:y].cm, q[:z].cm)
        end
        face = g.entities.add_face(secao.map { |u, w| ponto.(u, w) })
        direcao = { x: X_AXIS, y: Y_AXIS, z: Z_AXIS }[longo]
        face.reverse! if face.normal.dot(direcao) < 0
        face.pushpull((l1 - l0).cm)
        pintar(g, material, "#{sal}|#{nome}|#{c[:x].inspect}|#{c[:z].inspect}")
        g
      end

      # Puxador de alça dentro da caixa c (sai da face y1 para −Y): duas
      # rosetas, duas hastes e a barra vertical, cilindros de 12 lados, cada
      # parte num grupo (sólidos separados).
      def self.peca_puxador_alca(ents, nome, c, material)
        g = ents.add_group
        g.name = nome
        x0, x1 = c[:x]; y0, y1 = c[:y]; z0, z1 = c[:z]
        cx = (x0 + x1) / 2
        rr = [0.65, (x1 - x0) / 2].min # roseta
        rh = 0.28                       # haste
        rb = [0.45, (y1 - y0) / 4].min  # barra
        yb = y0 + rb                    # centro da barra
        zs = [z0 + rr + 0.05, z1 - rr - 0.05]
        cilindro_y = lambda do |nome_parte, zc, r, ya, yb_|
          p = g.entities.add_group
          p.name = nome_parte
          f = p.entities.add_face(p.entities.add_circle(Geom::Point3d.new(cx.cm, yb_.cm, zc.cm), Y_AXIS, r.cm, 12))
          f.reverse! if f.normal.y > 0
          f.pushpull((yb_ - ya).cm)
          p.material = material
        end
        zs.each_with_index do |zc, i|
          cilindro_y.("Roseta #{i + 1}", zc, rr, y1 - 0.2, y1)
          cilindro_y.("Haste #{i + 1}", zc, rh, yb, y1 - 0.2)
        end
        barra = g.entities.add_group
        barra.name = 'Barra'
        f = barra.entities.add_face(barra.entities.add_circle(Geom::Point3d.new(cx.cm, yb.cm, (zs[0] - rh).cm), Z_AXIS, rb.cm, 12))
        f.reverse! if f.normal.z < 0
        f.pushpull((zs[1] - zs[0] + 2 * rh).cm)
        barra.material = material
        g
      end

      def self.peca_cilindro(ents, nome, c, material)
        g = ents.add_group
        g.name = nome
        cx, cy = c[:centro].map(&:cm)
        z0, z1 = c[:z].map(&:cm)
        arestas = g.entities.add_circle(Geom::Point3d.new(cx, cy, z0), Z_AXIS, c[:raio].cm, SEGMENTOS_PINO)
        face = g.entities.add_face(arestas)
        face.reverse! if face.normal.z < 0
        face.pushpull(z1 - z0)
        g.material = material if material
        g
      end

      def self.transladar(origem)
        Geom::Transformation.new(origem.map(&:cm))
      end

      def self.girar(eixo, graus)
        Geom::Transformation.rotation(Geom::Point3d.new(eixo[0].cm, eixo[1].cm, 0), Z_AXIS, graus * Math::PI / 180)
      end

      # Só define cor/transparência ao criar — se o usuário personalizou o
      # material depois, o redesenho não desfaz isso.
      def self.material(model, nome, rgb, alpha = 1.0)
        existente = model.materials[nome]
        return existente if existente

        mat = model.materials.add(nome)
        mat.color = Sketchup::Color.new(*rgb)
        mat.alpha = alpha
        mat
      end

      # Lâmina de madeira da biblioteca que vem com o SketchUp (veio
      # horizontal na imagem = eixo U). Sem a biblioteca, cai pra cor lisa.
      MADEIRA_SKM = File.join('Wood', 'Wood_Veneer_15_1K.skm')
      PASTA_TEXTURAS = File.expand_path('../texturas', __dir__)

      # Um material por tom ("MF Madeira Teca"…), todos com a mesma lâmina
      # base; o tom é um tingimento (COLORIZE_TINT), que mantém o veio.
      def self.material_madeira(model, tom)
        nome_tom, rgb, tipo = Formulas::TONS_MADEIRA.fetch(tom.to_i) { Formulas::TONS_MADEIRA[Formulas::PADRAO[:madeira]] }
        nome = nome_tom.start_with?('Madeira') || tipo == :solido ? "MF #{nome_tom}" : "MF Madeira #{nome_tom}"
        existente = model.materials[nome]
        return existente if existente
        # Alumínio pintado: cor lisa, sem textura (sem veio).
        return material(model, nome, rgb) if tipo == :solido

        if tipo.is_a?(Array)
          arquivo, lado = tipo
          imagem = File.join(PASTA_TEXTURAS, arquivo)
          return material(model, nome, rgb) unless File.exist?(imagem)

          mat = model.materials.add(nome)
          mat.texture = imagem
          mat.texture.size = lado.cm
          return mat
        end

        base = lamina_base(model)
        return material(model, nome, rgb || [168, 106, 50]) unless base

        imagem, largura, altura = base
        mat = model.materials.add(nome)
        mat.texture = imagem
        mat.texture.size = [largura, altura]
        if rgb
          mat.colorize_type = Sketchup::Material::COLORIZE_TINT
          mat.color = Sketchup::Color.new(*rgb)
        end
        mat
      end

      # Imagem da lâmina (exportada uma vez por sessão para a pasta temporária).
      def self.lamina_base(model)
        return @lamina_base if @lamina_base && File.exist?(@lamina_base[0])

        skm = pastas_materiais.map { |p| File.join(p, MADEIRA_SKM) }.find { |p| File.exist?(p) }
        return nil unless skm

        # Materials#load devolve o material já existente quando o modelo tem
        # um igual — só remove o que este carregamento de fato criou, senão
        # apagaria um material do usuário.
        antes = model.materials.to_a
        carregado = model.materials.load(skm)
        begin
          imagem = File.join(Sketchup.temp_dir, 'mf_madeira_base.png')
          carregado.texture.write(imagem)
          @lamina_base = [imagem, carregado.texture.width, carregado.texture.height]
        ensure
          model.materials.remove(carregado) if carregado&.valid? && !antes.include?(carregado)
        end
        @lamina_base
      end

      def self.pastas_materiais
        versao = Sketchup.version.to_i
        [Sketchup.find_support_file('Materials'),
         File.join(ENV.fetch('ProgramData', 'C:/ProgramData'), 'SketchUp', "SketchUp 20#{versao}", 'SketchUp', 'Materials')].compact
      end

      # Veio acompanhando o comprimento da peça: o U da textura (direção do
      # veio na imagem) é alinhado ao eixo maior da peça, projetado em cada
      # face; faces de topo usam o segundo maior eixo. O deslocamento de UV
      # vem do nome + medidas da peça (determinístico: o veio não "pula" a
      # cada redesenho, mas peças diferentes não ficam com o mesmo desenho).
      def self.aplicar_veio(ents, material, semente)
        faces = ents.grep(Sketchup::Face)
        return if faces.empty?

        bb = Geom::BoundingBox.new
        faces.each { |f| f.vertices.each { |v| bb.add(v.position) } }
        eixos = [[X_AXIS, bb.width], [Y_AXIS, bb.height], [Z_AXIS, bb.depth]].sort_by { |_, tam| -tam }.map(&:first)
        tex = material.texture
        tu = tex ? tex.width : 1.0
        tv = tex ? tex.height : 1.0
        hash = Zlib.crc32(semente)
        du = (hash % 1000) / 1000.0
        dv = ((hash / 1000) % 1000) / 1000.0

        faces.each do |f|
          n = f.normal
          eixo = eixos.find { |e| !e.parallel?(n) }
          k = eixo.dot(n)
          u = Geom::Vector3d.new(eixo.x - n.x * k, eixo.y - n.y * k, eixo.z - n.z * k)
          next f.material = material if u.length.zero?

          u.normalize!
          v = n * u # produto vetorial: perpendicular a U dentro da face
          p0 = bb.min.project_to_plane(f.plane)
          pontos = [
            p0, Geom::Point3d.new(du, dv, 0),
            p0.offset(u, tu), Geom::Point3d.new(du + 1, dv, 0),
            p0.offset(v, tv), Geom::Point3d.new(du, dv + 1, 0)
          ]
          f.position_material(material, pontos, true)
        end
      end
    end
  end
end
