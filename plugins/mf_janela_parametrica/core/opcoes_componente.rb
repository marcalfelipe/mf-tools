# Expõe os parâmetros da janela na janela nativa "Opções do componente"
# (Componentes Dinâmicos). Só como formulário: quem calcula a geometria
# continua sendo o nosso motor (Formulas + Geometria), não o da extensão.
#
# Formato do dicionário aprendido observando a própria extensão gravar
# atributos (DynamicComponentsV1#set_attribute) e lendo o configurator.js
# dela — não é API documentada:
# - metadados na DEFINIÇÃO: _<nome>_label, _<nome>_formlabel,
#   _<nome>_access (TEXTBOX editável, LIST lista suspensa), _<nome>_units,
#   _<nome>_formulaunits, _<nome>_options (só LIST: "&Rótulo=valor&...&"),
#   e o valor padrão <nome>;
# - valor de cada janela na INSTÂNCIA: <nome>;
# - valores sempre como texto; comprimento em polegadas (unidade base — a
#   extensão converte pra cm na exibição), FLOAT e STRING como digitados.

module MF
  module JanelaParametrica
    module OpcoesComponente
      DICIONARIO = 'dynamic_attributes'
      CM_POR_POLEGADA = 2.54
      TOLERANCIA = 0.01

      # nome => [rótulo, rótulo no painel, tipo, opções da lista]
      CAMPOS = {
        largura: ['Largura', 'Largura total', :comprimento],
        altura: ['Altura', 'Altura total', :comprimento],
        profundidade: ['Profundidade', 'Profundidade total', :comprimento],
        guarnicao_larg: ['GuarnicaoLargura', 'Largura da guarnição (mín. 5)', :comprimento],
        pingadeira: ['Pingadeira', 'Pingadeira (peitoril preto, 3 cm além da guarnição)', :lista, '&Sim=1&Não=0&'],
        moldura: ['Moldura', 'Moldura externa', :lista, "&#{Formulas::ACABAMENTOS_MOLDURA.map { |id, nome| "#{nome}=#{id}" }.join('&')}&"],
        moldura_larg: ['MolduraLargura', 'Largura da moldura', :comprimento],
        venezianas: ['Venezianas', 'Venezianas', :lista, '&Sim=1&Não=0&'],
        folhas_correr: ['FolhasCorrer', 'Folhas de correr', :lista, "&#{(2..8).map { |n| "#{n} folhas=#{n}" }.join('&')}&"],
        # Madeiras e alumínio (cor lisa: sem veneziana, pode ter persiana).
        madeira: ['Acabamento', 'Acabamento', :lista, "&#{Formulas::TONS_MADEIRA.map { |id, (nome, _)| "#{nome}=#{id}" }.join('&')}&"],
        abertura_esquerda: ['AberturaEsquerda', 'Abertura veneziana esquerda (%)', :numero],
        abertura_direita: ['AberturaDireita', 'Abertura veneziana direita (%)', :numero],
        abertura_correr: ['AberturaCorrer', 'Abertura da folha de correr (%)', :numero],
        # No fim da lista: o prefixo numérico dos campos antigos não muda.
        balcao: ['Tipo', 'Tipo (porta-balcão vai até o piso)', :lista, '&Janela=0&Porta-balcão=1&'],
        modelo: ['Modelo', 'Modelo', :lista, '&Correr=1&Guilhotina=2&'],
        persiana: ['Persiana', 'Persiana integrada (só alumínio)', :lista, '&Não=0&Sim=1&'],
        abertura_persiana: ['AberturaPersiana', 'Persiana recolhida (%)', :numero]
      }.freeze

      UNIDADES = { comprimento: 'CENTIMETERS', lista: 'STRING', numero: 'FLOAT' }.freeze

      # O SketchUp devolve as chaves do dicionário em ordem alfabética e o
      # painel lista nessa ordem — o prefixo numérico fixa a ordem dos
      # campos (o painel só mostra o rótulo, não o nome interno).
      # `campos`: a lista de campos do produto (janela = CAMPOS; a porta passa
      # a dela). Mesmo formato: nome => [rótulo, rótulo no painel, tipo, opções].
      def self.nome_dc(chave, campos = CAMPOS)
        "mf#{format('%02d', campos.keys.index(chave) + 1)}_#{chave}"
      end

      def self.gravar(instancia, params, campos = CAMPOS)
        definicao = instancia.definition
        remover_esquema_antigo(definicao, campos)
        remover_esquema_antigo(instancia, campos)
        campos.each do |chave, (rotulo, rotulo_painel, tipo, opcoes)|
          nome = nome_dc(chave, campos)
          valor = para_painel(params[chave], tipo)
          definicao.set_attribute(DICIONARIO, nome, valor)
          definicao.set_attribute(DICIONARIO, "_#{nome}_label", rotulo)
          definicao.set_attribute(DICIONARIO, "_#{nome}_formlabel", rotulo_painel)
          definicao.set_attribute(DICIONARIO, "_#{nome}_access", tipo == :lista ? 'LIST' : 'TEXTBOX')
          definicao.set_attribute(DICIONARIO, "_#{nome}_units", UNIDADES[tipo])
          definicao.set_attribute(DICIONARIO, "_#{nome}_formulaunits", UNIDADES[tipo])
          definicao.set_attribute(DICIONARIO, "_#{nome}_options", opcoes) if opcoes
          instancia.set_attribute(DICIONARIO, nome, valor)
        end
      end

      # Valores atuais do painel, já na unidade do nosso motor (cm / número).
      # Instância primeiro, definição como padrão; campo ausente ou inválido
      # fica de fora.
      def self.ler(instancia, campos = CAMPOS)
        campos.each_with_object({}) do |(chave, (_, _, tipo)), valores|
          bruto = instancia.get_attribute(DICIONARIO, nome_dc(chave, campos)) ||
                  instancia.definition.get_attribute(DICIONARIO, nome_dc(chave, campos)) ||
                  valor_numeracao_antiga(instancia, chave)
          numero = Float(bruto.to_s.tr(',', '.'), exception: false)
          next unless numero

          valores[chave] =
            case tipo
            when :comprimento then (numero * CM_POR_POLEGADA).round(6)
            when :lista then numero.round
            else numero
            end
        end
      end

      # Janela gravada antes de um campo ser inserido no meio da lista: o
      # painel dela ainda mostra o mesmo campo com outro número
      # ("mf06_madeira" em vez de "mf07_madeira") até ser regravada. O nome
      # do campo vem no próprio nome da chave, então não há como ler o valor
      # de outro campo por engano — só se aceita o mesmo campo, renumerado.
      def self.valor_numeracao_antiga(instancia, chave)
        padrao = /\Amf\d\d_#{Regexp.escape(chave.to_s)}\z/
        [instancia, instancia.definition].each do |ent|
          dic = ent.attribute_dictionary(DICIONARIO)
          next unless dic

          k = dic.keys.find { |nome| nome.match?(padrao) }
          return dic[k] if k
        end
        nil
      end

      def self.alterados(instancia, params, campos = CAMPOS)
        ler(instancia, campos).reject { |chave, valor| (valor - params[chave].to_f).abs <= TOLERANCIA }
      end

      # Remove chaves de esquemas anteriores: sem prefixo ("largura",
      # "_largura_label"…, o "marco" da janela simples) e prefixadas que não
      # existem mais (a numeração muda quando um campo é inserido).
      def self.remover_esquema_antigo(entidade, campos = CAMPOS)
        dic = entidade.attribute_dictionary(DICIONARIO)
        return unless dic

        antigos = (campos.keys + [:marco]).map(&:to_s)
        atuais = campos.keys.map { |c| nome_dc(c, campos) }
        dic.keys.select do |k|
          base = k.sub(/\A_/, '')
          antigos.include?(k) || antigos.any? { |a| k.start_with?("_#{a}_") } ||
            (base =~ /\Amf\d\d_/ && atuais.none? { |a| base == a || base.start_with?("#{a}_") })
        end.each { |k| dic.delete_key(k) }
      end

      def self.para_painel(valor, tipo)
        case tipo
        when :comprimento then (valor.to_f / CM_POR_POLEGADA).to_s
        when :lista then valor.to_i.to_s
        else valor.to_f.to_s
        end
      end
    end
  end
end
