# Testes de MF::OitaoTelhados::Calculos.altura_oitao.
#
# Esta é matemática pura de verdade (só Float, sem Geom::* nem
# Sketchup::*) — roda com `ruby` comum, sem precisar abrir o SketchUp. Ver
# ../../.claude/skills/sketchup-ruby-plugin-developer/references/testing-with-testup.md
# sobre a diferença entre isso e testes que dependem do runtime do
# SketchUp.
#
# Rodar: ruby calculos_test.rb

require 'minitest/autorun'
require_relative File.join('..', 'core', 'calculos')

module MF
  module OitaoTelhados
    class CalculosTest < Minitest::Test
      TOLERANCIA = 0.0001

      def assert_in_tolerance(esperado, obtido, mensagem = nil)
        assert_in_delta(esperado, obtido, TOLERANCIA, mensagem)
      end

      # Caso confirmado manualmente em 2026-07-18: aresta criada no
      # SketchUp com vão de 200 polegadas (508cm) e altura de 70 polegadas
      # (177,8cm) — sem folga adicional nesse teste específico (ver
      # comentário em core/calculos.rb sobre o que ainda falta validar).
      def test_caso_validado_manualmente_sem_folga
        resultado = Calculos.altura_oitao(200.0, folga_pol: 0.0, inclinacao: 0.35)
        assert_in_tolerance(70.0, resultado[:altura_pol])
      end

      def test_folga_padrao_e_100cm_convertidos_para_polegadas
        assert_in_tolerance(100.0 / 2.54, Calculos::FOLGA_TOTAL_POL)
      end

      def test_formula_com_folga_padrao_e_numeros_redondos
        # vao=300pol + folga=(100cm=39.3701pol) => vao_com_folga=339.3701
        # metade=169.68505 => altura = 0.35*169.68505=59.3897675
        resultado = Calculos.altura_oitao(300.0)
        assert_in_tolerance(339.37007874015747, resultado[:vao_com_folga_pol])
        assert_in_tolerance(169.68503937007873, resultado[:metade_pol])
        assert_in_tolerance(59.3897637795276, resultado[:altura_pol])
      end

      def test_vao_zero_com_folga_zero_da_altura_zero
        resultado = Calculos.altura_oitao(0.0, folga_pol: 0.0)
        assert_in_tolerance(0.0, resultado[:altura_pol])
      end

      def test_inclinacao_customizada
        resultado = Calculos.altura_oitao(200.0, folga_pol: 0.0, inclinacao: 0.5)
        assert_in_tolerance(50.0, resultado[:altura_pol])
      end

      def test_hash_retornado_inclui_todos_os_valores_intermediarios
        resultado = Calculos.altura_oitao(200.0, folga_pol: 0.0)
        assert_equal(%i[vao_arestas_pol folga_pol vao_com_folga_pol metade_pol inclinacao altura_pol].sort,
                     resultado.keys.sort)
      end
    end
  end
end
