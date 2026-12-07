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

      CHANFRO_PERFIL = 0.25 # quina quebrada das guias (perfil extrudado)
      RAIO_CAIXA = 6.0      # frente da caixa arredondada (lado do ambiente)
      TAMPA_LATERAL = 0.6
      ESCOVA = 0.4          # escovinha nas abas das guias
      CURVA_LAMINA = 0.3    # quanto a lâmina abaula para fora

      def self.caixa(x, y, z, chanfro = 0.0)
        { x: x.map(&:to_f), y: y.map(&:to_f), z: z.map(&:to_f), chanfro: chanfro }
      end

      def self.prisma(x, pontos)
        { tipo: :prisma_yz, x: x.map(&:to_f), chanfro: 0.0, pontos: pontos.map { |y, z| [y.to_f, z.to_f] } }
      end

      def self.arco(cy, cz, r, de, ate, n)
        (0..n).map { |k| a = (de + (ate - de) * k.to_f / n) * Math::PI / 180; [cy + r * Math.cos(a), cz + r * Math.sin(a)] }
      end

      # l: largura total; h: altura total; z0: base (sobre o peitoril, se
      # houver); y_marco_ext: face externa do marco; abertura: 0 = fechada
      # (desce até a base), 100 = recolhida na caixa.
      # x0..l: largura ocupada (a janela de madeira passa x0 = caixaria);
      # tampa: quanto a caixa avança para dentro (0 = rente à face interna).
      def self.planejar(l:, h:, z0:, y_marco_ext:, abertura:, x0: 0.0, tampa: TAMPA)
        yb1 = y_marco_ext
        yb0 = yb1 - FAIXA
        zt = h - CAIXA_ALT
        ym = (yb0 + yb1) / 2
        pecas = {}

        # Caixa do rolo: corte com a frente (lado do ambiente) arredondada,
        # como no bloco de referência; corpo + duas tampas laterais.
        yc = yb0 - FUNDO_CAIXA
        r = RAIO_CAIXA
        r = [r, tampa - yc - 0.5, CAIXA_ALT - 0.5].min
        corte = [[yc, zt], [tampa, zt]] + arco(tampa - r, h - r, r, 0, 90, 8) + [[yc, h]]
        t = TAMPA_LATERAL
        pecas['Caixa da persiana'] = [prisma([x0 + t, l - t], corte), :cor]
        pecas['Caixa da persiana tampa esquerda'] = [prisma([x0, x0 + t], corte), :cor]
        pecas['Caixa da persiana tampa direita'] = [prisma([l - t, l], corte), :cor]

        # Guias em U (alma + duas abas, quinas quebradas) com escovinha por
        # dentro das abas; a cortina corre entre as escovinhas.
        ch = CHANFRO_PERFIL
        { 'esquerda' => [x0, 1], 'direita' => [l, -1] }.each do |lado, (xg, s)|
          alma = [xg, xg + s * GUIA_ALMA].sort
          abas = [xg + s * GUIA_ALMA, xg + s * GUIA_LARG].sort
          pecas["Guia #{lado}"] = [caixa(alma, [yb0, yb1], [z0, zt], ch), :cor]
          pecas["Guia #{lado} aba de fora"] = [caixa(abas, [yb0, yb0 + ABA], [z0, zt], ch), :cor]
          pecas["Guia #{lado} aba de dentro"] = [caixa(abas, [yb1 - ABA, yb1], [z0, zt], ch), :cor]
          pecas["Guia #{lado} escovinha de fora"] = [caixa(abas, [yb0 + ABA, yb0 + ABA + ESCOVA], [z0, zt]), :escova]
          pecas["Guia #{lado} escovinha de dentro"] = [caixa(abas, [yb1 - ABA - ESCOVA, yb1 - ABA], [z0, zt]), :escova]
        end

        # Cortina: régua final + lâminas até a caixa (a de cima é cortada).
        xr = [x0 + GUIA_ALMA + 0.25, l - GUIA_ALMA - 0.25]
        base_min = z0 + FOLGA_BASE
        base_max = zt - REGUA - 0.5
        zb = base_min + abertura.to_f.clamp(0, 100) / 100.0 * (base_max - base_min)
        e = LAMINA_ESP / 2
        # Régua: base arredondada (meia-cana) com escovinha embaixo.
        pecas['Régua final'] = [prisma(xr, [[ym - e, zb + 0.6 + e]] + arco(ym, zb + 0.6 + e, e, 180, 360, 6)[1..-2] +
                                             [[ym + e, zb + 0.6 + e], [ym + e, zb + REGUA], [ym - e, zb + REGUA]]), :cor]
        pecas['Régua final escovinha'] = [caixa(xr, [ym - 0.2, ym + 0.2], [zb, zb + 0.6]), :escova]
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
        pecas['Fita da persiana'] = [caixa(xf, [0, FITA[:prof]], [z0 + FITA[:base], zt], 0.3), :fita]

        { pecas: pecas, y_externo: yc, z_caixa: zt, laminas: k, base_cortina: zb }
      end

      # Seção da lâmina (corte YZ): perfil abaulado para fora (como a
      # lâmina de referência), espessura 1,0 dentro da faixa de 1,3.
      def self.lamina(xr, ym, za, zc)
        e = LAMINA_ESP / 2
        n = 8
        curva = ->(t) { CURVA_LAMINA * Math.sin(Math::PI * t) }
        fora = (0..n).map { |k| t = k.to_f / n; [ym - e + CURVA_LAMINA - curva.(t), za + (zc - za) * t] }
        dentro = (0..n).map { |k| t = k.to_f / n; [ym + e - curva.(t), za + (zc - za) * t] }.reverse
        prisma(xr, fora + dentro)
      end
    end
  end
end
