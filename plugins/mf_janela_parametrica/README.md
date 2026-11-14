# Esquadrias MF — guia do código

Janelas e portas de entrada de madeira paramétricas. O uso está no [README principal](../../README.md#esquadrias-mf);
aqui fica o mapa do código para quem quer contribuir.

## Fluxo

```
parâmetros (cm / códigos)
   │
   ▼
Formulas.resolver / Porta::Formulas.resolver   ← fórmulas Dentaku: tudo que é medida
   │   devolve um PLANO: peças com tipo, medidas, origem, eixo de giro…
   ├──► Verificacao (colisões em todo o curso de abertura, somas das medidas)
   ├──► Previa (polígonos 2D para o diálogo)
   └──► Geometria (desenha no SketchUp, troca o conteúdo de forma atômica)
```

Nenhuma medida é calculada na geometria: se uma peça está no lugar errado, o erro está nas fórmulas.

## Arquivos

| Arquivo | Responsabilidade |
|---|---|
| `../mf_janela_parametrica.rb` | Carregador (`SketchupExtension`) |
| `core.rb` | Carrega tudo, registra o botão **Esquadrias MF** e os itens do menu |
| `core/formulas.rb` | Janela: `PADRAO`, `CONSTANTES`, fórmulas, acabamentos, plano |
| `core/verificacao.rb` | Janela: colisões (SAT 2D + faixas em Z), certificado contínuo de abertura, fechamento das somas |
| `core/geometria.rb` | Janela: desenho, materiais (veio no sentido do lado maior), guarnições e molduras, `trocar_conteudo` atômico |
| `core/porta/formulas.rb` | Porta: modelos de folha, puxadores, marco, batentes, dobradiças |
| `core/porta/verificacao.rb` | Porta: colisões de 0 a 90° e fechamento |
| `core/porta/geometria.rb` | Porta: campos do painel e desenho |
| `core/opcoes_componente.rb` | Campos no painel nativo **Opções do componente** (só como formulário) |
| `core/ajuste.rb` | Escala e edição pelo painel → redesenho paramétrico; Desfazer/Refazer seguros |
| `core/previa.rb` | Prévia 2D (vista de fora) a partir do mesmo plano |
| `core/vao.rb` | Lê a face do vão: largura, altura, espessura da parede e lado de fora |
| `ui/esquadrias_dialog.rb` + `ui/esquadrias.html` | Diálogo: formulário, prévia clicável, encaixe e edição |
| `vendor/dentaku` | [Dentaku 4.1.0](https://github.com/rubysolo/dentaku) (MIT) |
| `icons/gerar_icones.py` | Gera os ícones PNG |

## Adicionar um parâmetro

1. `PADRAO` (e `INTEIRAS`, se for código) em `formulas.rb`; use-o nas fórmulas.
2. Campo em `OpcoesComponente::CAMPOS` (janela) ou `Porta::Geometria::CAMPOS` (porta).
   O diálogo e o painel nativo são montados a partir dessa lista.
3. Se mudar o desenho, ajuste a chave de cache da definição (`nome_definicao` / chave `porta|v2|…`).
4. Rode a verificação para várias combinações (ver CONTRIBUTING) antes de abrir o PR.

## Adicionar um modelo de porta

`Porta::Formulas::MODELOS` + o ramo do modelo em `porta/formulas.rb` (peças da folha) +
a soma correspondente em `porta/verificacao.rb#fechamento`.
