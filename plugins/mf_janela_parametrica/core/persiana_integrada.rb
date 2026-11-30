# Persiana integrada de enrolar (esquadria de alumínio), com medidas tiradas
# do bloco de referência "Janela com Persiana Integrada 2 Folhas": caixa do
# rolo de 12 cm DENTRO da altura da esquadria (avança 3,2 cm para dentro do
# ambiente), guias de 5,5 × 6,4 por fora do marco, lâminas de 1,3 de
# espessura com passo 5,67, régua final, fita por dentro.
#
# Ruby puro, em cm, na convenção da janela: x 0..L vista de fora, y −P
# (face externa) .. 0 (interna), z para cima. Peças: { nome => [caixa, papel] },
# papel :cor (alumínio), :fita (guia da fita, por dentro, na cor do alumínio).

module MF
  module JanelaParametrica
    module PersianaIntegrada
      CAIXA_ALT = 12.0     # caixa do rolo (dentro da altura total)
      FAIXA = 6.4          # profundidade das guias, por fora do marco
      FUNDO_CAIXA = 0.6    # a caixa passa da guia para fora
      TAMPA = 3.2          # a caixa avança para dentro do ambiente
      GUIA_LARG = 5.5
      GUIA_ALMA = 3.0      # fundo da guia; as abas vão até GUIA_LARG
      ABA = 1.2
      LAMINA_ESP = 1.3
      PASSO = 5.67
      FOLGA_BASE = 0.6
      REGUA = 2.0          # régua final (base da cortina)
      FITA = { larg: 3.0, prof: 2.27, recuo: 1.86, base: 9.0 }.freeze

      # Quanto a persiana ocupa para fora da face externa do marco.
      def self.profundidade_externa
        FAIXA + FUNDO_CAIXA
      end

      def self.caixa(x, y, z)
        { x: x.map(&:to_f), y: y.map(&:to_f), z: z.map(&:to_f), chanfro: 0.0 }
      end

      # l: largura total; h: altura total; z0: base (sobre o peitoril, se
      # houver); y_marco_ext: face externa do marco; abertura: 0 = fechada
      # (desce até a base), 100 = recolhida na caixa.
      def self.planejar(l:, h:, z0:, y_marco_ext:, abertura:)
        yb1 = y_marco_ext
        yb0 = yb1 - FAIXA
        zt = h - CAIXA_ALT
        ym = (yb0 + yb1) / 2
        pecas = {}
        pecas['Caixa da persiana'] = [caixa([0, l], [yb0 - FUNDO_CAIXA, TAMPA], [zt, h]), :cor]

        # Guias em U (alma + duas abas), a cortina corre entre as abas.
        { 'esquerda' => [0, 1], 'direita' => [l, -1] }.each do |lado, (x0, s)|
          alma = [x0, x0 + s * GUIA_ALMA].sort
          abas = [x0 + s * GUIA_ALMA, x0 + s * GUIA_LARG].sort
          pecas["Guia #{lado}"] = [caixa(alma, [yb0, yb1], [z0, zt]), :cor]
          pecas["Guia #{lado} aba de fora"] = [caixa(abas, [yb0, yb0 + ABA], [z0, zt]), :cor]
          pecas["Guia #{lado} aba de dentro"] = [caixa(abas, [yb1 - ABA, yb1], [z0, zt]), :cor]
        end

        # Cortina: régua final + lâminas até a caixa (a de cima é cortada).
        xr = [GUIA_ALMA + 0.25, l - GUIA_ALMA - 0.25]
        base_min = z0 + FOLGA_BASE
        base_max = zt - REGUA - 0.5
        zb = base_min + abertura.to_f.clamp(0, 100) / 100.0 * (base_max - base_min)
        pecas['Régua final'] = [caixa(xr, [ym - LAMINA_ESP / 2, ym + LAMINA_ESP / 2], [zb, zb + REGUA]), :cor]
        k = 0
        za = zb + REGUA
        while za < zt - 0.3
          zc = [za + PASSO - 0.02, zt].min
          pecas["Lâmina #{k + 1}"] = [lamina(xr, ym, za, zc), :cor]
          k += 1
          za += PASSO
        end

        # Fita (por dentro), no canto direito visto de fora.
        xf = [l - FITA[:recuo] - FITA[:larg], l - FITA[:recuo]]
        pecas['Fita da persiana'] = [caixa(xf, [0, FITA[:prof]], [z0 + FITA[:base], zt]), :fita]

        { pecas: pecas, y_externo: yb0 - FUNDO_CAIXA, z_caixa: zt, laminas: k, base_cortina: zb }
      end

      # Seção da lâmina (corte YZ): hexágono abaulado, extrudado em X.
      def self.lamina(xr, ym, za, zc)
        e = LAMINA_ESP / 2
        zm = (za + zc) / 2
        { tipo: :prisma_yz, x: xr.map(&:to_f), chanfro: 0.0,
          pontos: [[ym - e * 0.7, za], [ym + e * 0.7, za], [ym + e, zm], [ym + e * 0.7, zc], [ym - e * 0.7, zc], [ym - e, zm]].map { |y, z| [y.to_f, z.to_f] } }
      end
    end
  end
end
