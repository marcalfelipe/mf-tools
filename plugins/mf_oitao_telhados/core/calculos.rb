# Matemática pura da altura do oitão: só Float, nenhuma chamada a
# Sketchup::*/Geom::* — roda com Minitest comum, inclusive fora do
# SketchUp (ver tests/calculos_test.rb).
#
# Regra validada manualmente em 2026-07-18 contra um oitão real de 35%:
# vão de 508cm (já contando a folga) -> metade = 254... na prática o valor
# validado foi vão_com_folga = 508cm diretamente (não vão cru + folga
# separados nesse teste específico), com altura = 0.35 * 508 = 177.8cm,
# batendo exatamente com a aresta medida no modelo (200pol de vão -> 70pol
# de altura). A folga de 100cm somada ao vão cru (ver #altura_oitao) é a
# regra descrita para a automação; ainda precisa ser validada num teste
# manual futuro com o vão cru medido separadamente da folga.
#
# Também validado em 2026-07-18, analisando a geometria de uma parede
# construída manualmente (via mf_live_debug): a altura de QUALQUER ponto
# do contorno da parede segue
#   altura(ponto) = altura_do_pico - INCLINACAO_PADRAO * distância_até_a_cumeeira
# (cumeeira = reta paralela às duas arestas selecionadas, no meio do vão),
# clampada em 0 — conferido em 3 pares de pontos independentes, todos
# batendo em 0.35000000000000003. Ver core/geometria.rb.

module MF
  module OitaoTelhados
    module Calculos
      INCLINACAO_PADRAO = 0.35

      # 1 polegada = 2,54 cm exatos (conversão internacional, não uma
      # constante do SketchUp). Todo valor de comprimento devolvido pela
      # API do SketchUp já vem internamente em polegadas — ver
      # references/coordinates-and-transformations.md da Skill.
      POLEGADA_EM_CM = 2.54
      FOLGA_TOTAL_CM = 100.0
      FOLGA_TOTAL_POL = FOLGA_TOTAL_CM / POLEGADA_EM_CM

      # Espessura da parede do oitão (ver core/geometria.rb).
      ESPESSURA_PAREDE_CM = 15.0
      ESPESSURA_PAREDE_POL = ESPESSURA_PAREDE_CM / POLEGADA_EM_CM

      # Espessura do telhado (medida perpendicular ao plano de cada água,
      # não verticalmente — ver core/geometria.rb#criar_agua_com_espessura).
      ESPESSURA_TELHADO_CM = 10.0
      ESPESSURA_TELHADO_POL = ESPESSURA_TELHADO_CM / POLEGADA_EM_CM

      # vao_arestas_pol: distância crua entre as duas arestas paralelas
      # selecionadas, em polegadas (unidade interna do SketchUp).
      # folga_pol: folga total somada ao vão (padrão: 100cm convertidos).
      # inclinacao: proporção subida/vão (padrão: 0.35 = 35%).
      #
      # Retorna um Hash com todos os valores intermediários, para exibir
      # ao usuário e permitir conferência — não só o resultado final.
      def self.altura_oitao(vao_arestas_pol, folga_pol: FOLGA_TOTAL_POL, inclinacao: INCLINACAO_PADRAO)
        vao_com_folga_pol = vao_arestas_pol + folga_pol
        metade_pol = vao_com_folga_pol / 2.0
        altura_pol = metade_pol * inclinacao

        {
          vao_arestas_pol: vao_arestas_pol,
          folga_pol: folga_pol,
          vao_com_folga_pol: vao_com_folga_pol,
          metade_pol: metade_pol,
          inclinacao: inclinacao,
          altura_pol: altura_pol
        }
      end

      # Variante para quando o eixo da cumeeira é escolhido manualmente,
      # fora do centro do vão (ver core/selecao.rb e core/geometria.rb —
      # recurso pedido pelo usuário em 2026-10-20: "eu quero poder
      # deslocar o centro do oitão"). distancia_ladoN_pol: distância REAL
      # (perpendicular) de cada aresta extrema até a linha do eixo
      # escolhido — não precisam ser iguais.
      #
      # Decisão do usuário: MESMA inclinação nos dois lados (em vez de
      # inclinações diferentes convergindo numa altura única). Isso só é
      # possível fisicamente se a altura do pico for calculada a partir de
      # UM dos dois lados — aqui, sempre o lado MAIS LONGO (maior
      # distância), porque é a escolha que não deixa a parede/o telhado do
      # outro lado com buraco (altura negativa, zerada pelo clamp em
      # core/geometria.rb#altura_no_ponto): o lado mais curto acaba com
      # uma sobra de altura na borda (não desce até zero) em vez de faltar
      # geometria. Quando os dois lados têm a mesma distância (eixo no
      # meio), o resultado é idêntico ao de #altura_oitao.
      def self.altura_oitao_com_eixo(distancia_lado1_pol, distancia_lado2_pol,
                                      folga_pol: FOLGA_TOTAL_POL, inclinacao: INCLINACAO_PADRAO)
        beiral_pol = folga_pol / 2.0
        distancia_efetiva1_pol = distancia_lado1_pol + beiral_pol
        distancia_efetiva2_pol = distancia_lado2_pol + beiral_pol
        distancia_referencia_pol = [distancia_efetiva1_pol, distancia_efetiva2_pol].max
        altura_pol = distancia_referencia_pol * inclinacao

        {
          distancia_lado1_pol: distancia_lado1_pol,
          distancia_lado2_pol: distancia_lado2_pol,
          folga_pol: folga_pol,
          distancia_referencia_pol: distancia_referencia_pol,
          inclinacao: inclinacao,
          altura_pol: altura_pol
        }
      end
    end
  end
end
