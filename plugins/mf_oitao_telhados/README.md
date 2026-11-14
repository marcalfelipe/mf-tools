# Oitão — Telhados

Calcula a altura do oitão e **gera a parede do oitão e o telhado de duas águas** a partir de uma face
de referência e duas arestas paralelas selecionadas.

![Gerando o telhado](../../docs/img/oitao-telhado.gif)

## Como usar

1. Selecione a **face** do contorno da construção (a face de cima das paredes, por exemplo) e as **duas
   arestas paralelas** que marcam o vão do oitão (Ctrl+clique para somar à seleção).
   Para a cumeeira fora do centro, desenhe na face uma linha paralela às arestas onde ela vai ficar e
   selecione as duas metades da face + as **3 linhas**.
2. **Extensões › Oitão — Telhados › Oitão — Calcular Altura**, ou o botão da casinha na barra **MF — Ferramentas**.
3. O painel mostra o vão medido, o vão com beiral, a metade e a altura do pico.
   **Inclinação (%)** e **Beiral (por lado, cm)** são editáveis; **Recalcular** atualiza os números.
4. **Gerar Telhado** cria os grupos **Parede do Oitão** e **Telhado do Oitão**
   (uma nova geração substitui a anterior com esses nomes).

Se a seleção estiver errada (mais de uma face, arestas não paralelas, entidades sobrando), aparece uma
mensagem explicando o que falta.

## Regras

```
vão            = distância perpendicular entre as duas arestas selecionadas
vão_com_beiral = vão + 2 × beiral            (padrão: 50 cm por lado)
altura do pico = inclinação × vão_com_beiral / 2   (padrão: 35 %)
altura(ponto)  = altura do pico − inclinação × distância horizontal até a cumeeira
```

- **35 % é uma proporção** (subida/avanço), não um ângulo: corresponde a `arctan(0,35) ≈ 19,3°`.
- A **cumeeira** é a reta paralela às duas arestas, no meio do vão.
- **Parede do oitão**: 15 cm de espessura, duas cascas (externa e interna) que seguem a inclinação até o pico,
  fechadas embaixo.
- **Telhado**: cada água é o contorno da parede deslocado para fora pelo beiral (nas laterais **e** nas pontas)
  e "içado" ponto a ponto por `altura(ponto)`. Como a regra é linear em cada lado da cumeeira, cada água sai
  plana. A espessura (10 cm) é somada **para cima**, na vertical, a partir da face de baixo.
- Contornos não convexos (em "L", "Z") podem cruzar a cumeeira mais de duas vezes: cada lado vira mais de um pedaço.
- Contornos rotacionados funcionam; cantos mitrados que não ficam exatamente planos viram dois triângulos.

## Arquivos

| Arquivo | Responsabilidade |
|---|---|
| `../mf_oitao_telhados.rb` | Carregador (registra a `SketchupExtension`) |
| `core.rb` | Menu e botão na barra **MF — Ferramentas** (roda uma vez por sessão) |
| `core/comando.rb` | Comandos "Calcular Altura" e "Gerar Telhado" |
| `core/calculos.rb` | Matemática pura da altura (sem API do SketchUp) |
| `core/selecao.rb` | Valida a seleção: 1 face + 2 arestas paralelas |
| `core/geometria.rb` | Gera a parede e o telhado |
| `ui/resultado_dialog.rb` + `ui/resultado.html` | Painel com os números e os campos editáveis |
| `tests/calculos_test.rb` | Testes da matemática (`ruby tests/calculos_test.rb`, qualquer Ruby ≥ 2.7) |

## Próximos passos (ajuda bem-vinda)

- Tornar as espessuras (parede 15 cm, telhado 10 cm) editáveis no painel.
- Detectar sozinho as duas arestas mais distantes, sem precisar selecioná-las.
- Testes automatizados da geometria.
- Contornos com reentrâncias muito apertadas no deslocamento da casca interna.
