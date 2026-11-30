# Conta-gotas do diálogo Esquadrias MF: ferramenta que pega a "referência"
# de uma esquadria MF já desenhada. O usuário clica nela no modelo (mesmo
# dentro de grupos/componentes); os parâmetros vão para o diálogo, que copia
# o estilo (acabamento, cor, guarnição, moldura…) para a esquadria em edição.
# Não mexe no modelo nem na seleção.

module MF
  module JanelaParametrica
    class ContaGotas
      CURSOR = File.join(__dir__, '..', 'icons', 'conta_gotas.png')

      def self.cursor_id
        @cursor_id ||= File.exist?(CURSOR) ? UI.create_cursor(CURSOR, 2, 21) : 0
      end

      # aoPegar: bloco chamado com a instância escolhida (ou nil se cancelou).
      def initialize(&ao_pegar)
        @ao_pegar = ao_pegar
        @sob_mouse = nil
      end

      def activate
        Sketchup.status_text = 'Conta-gotas: clique numa esquadria MF para copiar o acabamento e as opções dela. Esc cancela.'
      end

      def deactivate(view)
        view.invalidate
      end

      def onSetCursor
        id = self.class.cursor_id
        UI.set_cursor(id) if id.positive?
      end

      def onMouseMove(_flags, x, y, view)
        inst = esquadria_em(view, x, y)
        return if inst == @sob_mouse

        @sob_mouse = inst
        view.tooltip = inst ? inst.definition.name : ''
        view.invalidate
      end

      def onLButtonDown(_flags, x, y, view)
        inst = esquadria_em(view, x, y)
        unless inst
          Sketchup.status_text = 'Conta-gotas: aí não tem esquadria MF — clique numa janela, porta ou veneziana do plugin.'
          return
        end

        @ao_pegar&.call(inst)
        @ao_pegar = nil
        view.model.select_tool(nil)
      end

      def onCancel(_reason, view)
        @ao_pegar&.call(nil)
        @ao_pegar = nil
        view.model.select_tool(nil)
      end

      # Contorno da esquadria sob o mouse (caixa envolvente no mundo).
      def draw(view)
        return unless @sob_mouse&.valid? && @caminho

        tr = @caminho.reduce(Geom::Transformation.new) { |t, e| t * e.transformation }
        b = @sob_mouse.definition.bounds
        pts = (0..7).map { |i| b.corner(i).transform(tr) }
        arestas = [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]]
        view.drawing_color = Sketchup::Color.new(37, 99, 235)
        view.line_width = 2
        arestas.each { |a, c| view.draw(GL_LINES, pts[a], pts[c]) }
      end

      def getExtents
        bb = Geom::BoundingBox.new
        bb.add(Sketchup.active_model.bounds)
        bb
      end

      private

      # A esquadria MF mais próxima do clique no caminho escolhido (de dentro
      # para fora: a janela dentro do grupo da casa, não o grupo).
      def esquadria_em(view, x, y)
        ph = view.pick_helper
        ph.do_pick(x, y)
        ph.count.times do |i|
          caminho = ph.path_at(i) || []
          caminho.each_with_index.reverse_each do |e, k|
            next unless Ajuste.janela?(e)

            @caminho = caminho[0..k]
            return e
          end
        end
        @caminho = nil
        nil
      end
    end
  end
end
