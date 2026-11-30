# Janela de alumínio (alumínio NÃO leva veneziana): 2 folhas de vidro de
# correr OU guilhotina (uma folha em cima, outra embaixo; a de baixo sobe).
# Persiana integrada opcional (PersianaIntegrada) só na de correr: a
# guilhotina não leva persiana. Medidas do perfil
# tiradas do bloco de referência "Janela com Persiana Integrada 2 Folhas":
# marco de 8,8 de fundo encostado na face INTERNA da parede, transpasse das
# folhas 4,1 (moldura 3,5 + baguete 0,6), folhas de 3 cm em dois trilhos.
#
# Ruby puro, em cm. Convenção da janela: x 0..L vista de fora, y −P (face
# externa) .. 0 (interna), z 0..H; origem no canto inferior esquerdo, na
# face interna. Peças: { nome => [caixa, papel] }, papel :cor, :vidro,
# :ferragem, :escova, :pedra.

module MF
  module JanelaParametrica
    module JanelaAluminio
      module Formulas
        PI_ = PersianaIntegrada

        PADRAO = {
          largura: 120.0, altura: 100.0, profundidade: 15.0,
          modelo: 1, cor: 1, persiana: 0, abertura_persiana: 50.0,
          abertura: 0.0, arremate: 1, peitoril: 0
        }.freeze
        INTEIRAS = %i[modelo cor persiana arremate peitoril].freeze

        MODELOS = { 1 => 'Correr 2 folhas', 2 => 'Guilhotina' }.freeze
        # cor => [nome, material, rgb] (os mesmos da portinhola / alumínio 3 folhas).
        CORES = {
          1 => ['Alumínio branco', 'aluminio_branco', [242, 242, 242]],
          2 => ['Alumínio preto', 'aluminio_preto', [38, 38, 42]]
        }.freeze

        MARCO_PROF = 8.8
        MARCO = 3.0          # face lateral do marco
        SOLEIRA = 2.5        # marco de baixo (com os trilhos)
        TOPO = 2.5           # marco de cima
        ESP_FOLHA = 3.0
        TRILHOS = { interno: -2.2, externo: -6.6 }.freeze # centro de cada folha (y)
        PERFIL = 3.5         # moldura da folha
        TRANSPASSE = 4.1     # moldura + baguete
        FOLGA = 0.25
        ESP_VIDRO = 0.6
        CONCHA = { larg: 1.2, alt: 10.0, esp: 0.25 }.freeze
        ARREMATE = { larg: 4.0, esp: 1.0 }.freeze
        PEITORIL = { esp: 2.0, pingadeira: 2.0 }.freeze

        LIMITES = { largura: [30.0, 400.0], altura: [30.0, 300.0], abertura: [0.0, 100.0], abertura_persiana: [0.0, 100.0] }.freeze

        def self.normalizar(entrada)
          p = PADRAO.merge(entrada.select { |k, v| PADRAO.key?(k) && !v.nil? })
          p = p.to_h do |k, v|
            n = Float(v.to_s.tr(',', '.'), exception: false)
            raise ArgumentError, "Valor inválido para #{k}: #{v.inspect}." unless n&.finite?

            [k, INTEIRAS.include?(k) ? n.round : n]
          end
          p[:modelo] = MODELOS.key?(p[:modelo]) ? p[:modelo] : 1
          p[:cor] = CORES.key?(p[:cor]) ? p[:cor] : 1
          %i[persiana arremate peitoril].each { |k| p[k] = p[k] == 1 ? 1 : 0 }
          p[:persiana] = 0 if p[:modelo] == 2 # guilhotina não leva persiana
          p
        end

        # Só o marco precisa caber; a persiana (15,8 cm a partir da face
        # interna) pode ficar saliente para fora numa parede mais fina.
        def self.minimo_profundidade(_v)
          MARCO_PROF.ceil
        end

        def self.validar(v)
          nomes = { largura: 'A largura', altura: 'A altura', abertura: 'A abertura', abertura_persiana: 'A abertura da persiana' }
          LIMITES.each do |k, (min, max)|
            unidade = k.to_s.start_with?('abertura') ? '%' : ' cm'
            raise ArgumentError, "#{nomes[k]} vai de #{num(min)} a #{num(max)}#{unidade}." unless v[k].between?(min, max)
          end
          min = minimo_profundidade(v)
          raise ArgumentError, "Profundidade pequena demais (mínimo #{num(min)} cm)." if v[:profundidade] < min
          raise ArgumentError, 'Profundidade grande demais (máximo 80 cm).' if v[:profundidade] > 80
        end

        CHANFRO = 0.2 # quina quebrada dos perfis (vidro e pedra: retos)

        def self.caixa(x, y, z, chanfro = CHANFRO)
          { x: x.map(&:to_f), y: y.map(&:to_f), z: z.map(&:to_f), chanfro: chanfro }
        end

        # { valores:, fixas: {nome => [caixa, papel]}, folhas: [{nome, origem, pecas}] }
        def self.resolver(**entrada)
          v = normalizar(entrada)
          validar(v)
          l = v[:largura]; h = v[:altura]; p = v[:profundidade]; m = MARCO
          z0 = v[:peitoril] == 1 ? PEITORIL[:esp] : 0.0
          com_persiana = v[:persiana] == 1
          zt = com_persiana ? h - PI_::CAIXA_ALT : h # topo do marco (sob a caixa)
          ym = [-MARCO_PROF, 0.0]
          fixas = {}
          fixas['Marco soleira'] = [caixa([0, l], ym, [z0, z0 + SOLEIRA]), :cor]
          fixas['Marco cabeceira'] = [caixa([0, l], ym, [zt - TOPO, zt]), :cor]
          fixas['Marco esquerdo'] = [caixa([0, m], ym, [z0 + SOLEIRA, zt - TOPO]), :cor]
          fixas['Marco direito'] = [caixa([l - m, l], ym, [z0 + SOLEIRA, zt - TOPO]), :cor]

          if v[:peitoril] == 1
            # O peitoril vai até a face de fora (ou até a persiana, se ela sair da parede) + pingadeira.
            fora = com_persiana ? [p, MARCO_PROF + PI_.profundidade_externa].max : p
            fixas['Peitoril'] = [caixa([0, l], [-fora - PEITORIL[:pingadeira], 0], [0, z0], 0.0), :pedra]
          end
          if v[:arremate] == 1
            a = ARREMATE[:larg]; ya = [0, ARREMATE[:esp]]
            zb = v[:peitoril] == 1 ? 0.0 : -a
            fixas['Arremate esquerdo'] = [caixa([-a, 0], ya, [zb, h]), :cor]
            fixas['Arremate direito'] = [caixa([l, l + a], ya, [zb, h]), :cor]
            fixas['Arremate superior'] = [caixa([-a, l + a], ya, [h, h + a]), :cor]
            fixas['Arremate inferior'] = [caixa([0, l], ya, [-a, 0]), :cor] if v[:peitoril].zero?
          end
          persiana = nil
          if com_persiana
            persiana = PI_.planejar(l: l, h: h, z0: z0, y_marco_ext: -MARCO_PROF, abertura: v[:abertura_persiana])
            fixas.merge!(persiana[:pecas])
          end

          li = l - 2 * m
          zf0 = z0 + SOLEIRA + FOLGA
          zf1 = zt - TOPO - FOLGA
          hi = zf1 - zf0
          folhas = v[:modelo] == 2 ? guilhotina(v, l, m, li, zf0, hi) : correr(v, l, m, li, zf0, hi)
          folhas.each do |f|
            raise ArgumentError, 'A folha ficou pequena demais para o vidro — aumente a largura ou a altura.' unless f[:largura] > 2 * PERFIL + 3 && f[:altura] > 2 * PERFIL + 3
          end
          valores = v.merge(z_base: z0, z_topo_marco: zt, vao_largura: li, vao_altura: hi,
                            laminas: persiana ? persiana[:laminas] : 0)
          { valores: valores, fixas: fixas, folhas: folhas }
        end

        # Correr: folha da esquerda (vista de fora) no trilho externo, a da
        # direita no interno; abrir leva a da direita para cima da outra.
        def self.correr(v, l, m, li, zf0, hi)
          w = (li + TRANSPASSE) / 2
          curso = (li - w) * v[:abertura] / 100.0
          [
            folha('Folha esquerda', w, hi, [m, y_trilho(:externo), zf0], :direita),
            folha('Folha direita', w, hi, [l - m - w - curso, y_trilho(:interno), zf0], :esquerda)
          ]
        end

        # Guilhotina: folha de cima no trilho externo (fixa), a de baixo no
        # interno; abrir sobe a de baixo por dentro da de cima.
        def self.guilhotina(v, _l, m, li, zf0, hi)
          hf = (hi + TRANSPASSE) / 2
          curso = (hi - hf) * v[:abertura] / 100.0
          [
            folha('Folha de cima (fixa)', li, hf, [m, y_trilho(:externo), zf0 + hi - hf], nil),
            folha('Folha de baixo', li, hf, [m, y_trilho(:interno), zf0 + curso], :cima)
          ]
        end

        def self.y_trilho(trilho)
          TRILHOS.fetch(trilho) - ESP_FOLHA / 2
        end

        # Folha no próprio referencial: x 0..w, y 0 (face de fora) .. ESP, z 0..hf.
        # encontro: lado onde fica a concha (onde ela encontra a outra folha).
        def self.folha(nome, w, hf, origem, encontro)
          e = ESP_FOLHA; pf = PERFIL
          pecas = {
            'Montante esquerdo' => [caixa([0, pf], [0, e], [0, hf]), :cor],
            'Montante direito' => [caixa([w - pf, w], [0, e], [0, hf]), :cor],
            'Travessa inferior' => [caixa([pf, w - pf], [0, e], [0, pf]), :cor],
            'Travessa superior' => [caixa([pf, w - pf], [0, e], [hf - pf, hf]), :cor],
            'Vidro' => [caixa([pf, w - pf], [e / 2 - ESP_VIDRO / 2, e / 2 + ESP_VIDRO / 2], [pf, hf - pf], 0.0), :vidro]
          }
          return { nome: nome, origem: origem, largura: w, altura: hf, pecas: pecas } unless encontro

          ca = CONCHA
          yc = [e, e + ca[:esp]]
          pecas['Puxador'] =
            case encontro
            when :esquerda then [caixa([pf / 2 - ca[:larg] / 2, pf / 2 + ca[:larg] / 2], yc, [hf / 2 - ca[:alt] / 2, hf / 2 + ca[:alt] / 2]), :ferragem]
            when :direita then [caixa([w - pf / 2 - ca[:larg] / 2, w - pf / 2 + ca[:larg] / 2], yc, [hf / 2 - ca[:alt] / 2, hf / 2 + ca[:alt] / 2]), :ferragem]
            else [caixa([w / 2 - ca[:alt] / 2, w / 2 + ca[:alt] / 2], yc, [hf - pf / 2 - ca[:larg] / 2, hf - pf / 2 + ca[:larg] / 2]), :ferragem]
            end
          { nome: nome, origem: origem, largura: w, altura: hf, pecas: pecas }
        end

        def self.parametros(valores)
          PADRAO.keys.to_h { |k| [k, INTEIRAS.include?(k) ? valores[k].to_i : valores[k].to_f] }
        end

        def self.num(valor)
          v = valor.to_f.round(1)
          v == v.round ? v.round.to_s : v.to_s
        end
      end
    end
  end
end
