<h1 align="center">MF Tools</h1>

<p align="center">
  Ferramentas abertas para o <b>SketchUp</b>, feitas para quem projeta e constrói casas no Brasil:<br>
  esquadrias de madeira paramétricas, telhado de oitão e limpeza de modelos pesados.
</p>

<p align="center">
  <a href="https://github.com/marcalfelipe/mf-tools/releases/latest"><img src="https://img.shields.io/github/v/release/marcalfelipe/mf-tools?label=download&color=2563eb" alt="Download"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-GPL--3.0-34a853" alt="Licença GPL-3.0"></a>
  <img src="https://img.shields.io/badge/SketchUp-2026-d9292f" alt="SketchUp 2026">
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/contribui%C3%A7%C3%B5es-bem--vindas-f59e0b" alt="Contribuições bem-vindas"></a>
</p>

<p align="center">
  <a href="https://marcalfelipe.github.io/mf-tools/"><b>Página de apresentação</b></a> ·
  <a href="#esquadrias-mf">Esquadrias MF</a> ·
  <a href="#oitão--telhados">Oitão — Telhados</a> ·
  <a href="#mf-purge-sketchup">MF Purge</a> ·
  <a href="#instalação">Instalação</a> ·
  <a href="CONTRIBUTING.md">Como contribuir</a>
</p>

<p align="center">
  <img src="docs/img/esquadrias-sketchup.gif" width="860" alt="No SketchUp: seleciona a face do vão, abre o Esquadrias MF, encaixa porta e janela, edita uma esquadria já inserida, usa a Escala e abre a porta e as venezianas">
</p>
<p align="center"><sub>Tudo acontece dentro do SketchUp: selecionar o vão → escolher → encaixar → editar → Escala.</sub></p>

| Ferramenta | O que faz | Onde está |
|---|---|---|
| **Esquadrias MF** | Janelas (veneziana + correr) e portas de entrada de madeira **paramétricas**, encaixadas no vão com um clique | [`plugins/mf_janela_parametrica`](plugins/mf_janela_parametrica) |
| **Oitão — Telhados** | Calcula a altura do oitão e gera a parede do oitão e o telhado de duas águas | [`plugins/mf_oitao_telhados`](plugins/mf_oitao_telhados) |
| **MF Purge SketchUp** | App para Windows que limpa componentes, materiais e texturas sem uso **antes** de abrir o modelo | [`purge/`](purge) |

---

## Esquadrias MF

Um botão abre o diálogo **Esquadrias MF**. Você escolhe **Janela** ou **Porta**, o modelo e o acabamento,
vê a prévia e insere no modelo. Tudo continua editável depois.

### Encaixe no vão

1. Feche o vão da parede com uma face (ou use a que já existe).
2. Selecione a face e clique em **Esquadrias MF**.
3. Largura, altura e espessura da parede vêm da própria face e das laterais do vão.
4. **Encaixar no vão**: a esquadria entra na parede a partir da face selecionada e a face é apagada.

As medidas do vão são as da **caixa** da esquadria. Guarnição e moldura ficam **além** do vão, como na obra.

<p align="center"><img src="docs/img/fachada.jpg" width="860" alt="Fachada com três janelas e uma porta encaixadas nos vãos"></p>

### Prévia clicável

Você mexe direto no desenho, sem procurar o campo certo no formulário:

| Clique em… | Janela | Porta |
|---|---|---|
| Veneziana | abre 0 · 15 · 30 · 60 · 80 · 100 % (cada lado separado) | — |
| Folha de correr | abre 0 · 50 · 100 % | — |
| Botões **2 / 4 folhas** | troca a quantidade de folhas de correr | — |
| Folha / fundo | troca o modelo | troca o modelo |
| Puxador | — | maçaneta ↔ barra vertical |
| Setas embaixo da porta | — | puxador à esquerda ou à direita |
| Moldura | branca → madeira → sem moldura | branca → madeira → sem moldura |

A vista **Desmontada** mostra cada grupo de peças separado: moldura, guarnição, caixa, folhas e venezianas.

<p align="center"><img src="docs/img/esquadrias-demo.gif" width="720" alt="O diálogo: abrindo as venezianas clique a clique, 4 folhas, vista desmontada, porta e edição"></p>

<p align="center">
  <img src="docs/img/dialogo-vao.png" width="49%" alt="Diálogo com vão selecionado">
  <img src="docs/img/dialogo-desmontada.png" width="49%" alt="Vista desmontada">
</p>

### Editar uma esquadria já inserida

- Com o diálogo aberto, **selecione uma esquadria** no modelo: ela abre no diálogo para edição
  e o botão vira **Atualizar esquadria**.
- Selecione **outra face** de vão: as medidas do vão são atualizadas na hora.
- A ferramenta **Escala** do SketchUp também funciona: a esquadria é **redesenhada** com as novas medidas
  (sem esticar venezianas, ferragens e guarnições), mantendo fixo o ponto de referência da escala.
- O painel nativo **Opções do componente** mostra os mesmos campos.

### Modelos e opções

**Janela**
- Veneziana + correr (2 ou 4 folhas) ou só correr (2 ou 4 folhas).
- Venezianas articuladas, sempre simétricas, com abertura independente em cada lado.
- Caixa de 2,5 cm, trilhos, peitoril com caimento e **pingadeira** preta opcional (3 cm além da guarnição).

**Porta de entrada**
- Lisa, almofadada, frisos horizontais, com visor, frisos com montantes.
- Maçaneta ou barra vertical de inox; dobradiças à esquerda ou à direita; abre para dentro ou para fora.
- Marco de 3 cm, batentes e dobradiças.

**As duas**
- **Guarnição** de madeira nas duas faces (mín. 5 cm, padrão 7 cm), com veio no sentido do lado maior.
- **Moldura** externa (padrão 7 cm, branca ou madeira) num lado só: na janela, o lado das venezianas; na porta, o lado oposto ao que ela abre.
- Acabamentos: Teca, Madeira clara (Freijó), Madeira escura (Imbuia), Lâmina natural e **Alumínio branco**.

<p align="center">
  <img src="docs/img/janela-venezianas.jpg" width="49%" alt="Janela em Imbuia com as venezianas abertas em ângulos diferentes, e janela de alumínio branco ao lado">
  <img src="docs/img/porta.jpg" width="49%" alt="Porta com frisos e montantes, barra vertical e moldura de madeira">
</p>
<p align="center">
  <img src="docs/img/aluminio.jpg" width="49%" alt="Janela de correr em alumínio branco, entre janelas de madeira">
  <img src="docs/img/interno.jpg" width="49%" alt="Vista de dentro: porta aberta para dentro, guarnições e janelas">
</p>

### Como funciona por dentro

- **Fórmulas como dados**: cada medida sai de uma fórmula ([Dentaku](https://github.com/rubysolo/dentaku), MIT, vendorizado)
  em [`core/formulas.rb`](plugins/mf_janela_parametrica/core/formulas.rb) e
  [`core/porta/formulas.rb`](plugins/mf_janela_parametrica/core/porta/formulas.rb). O resultado é um **plano**
  (lista de peças com medidas) que a geometria só desenha.
- **Verificação automática** ([`core/verificacao.rb`](plugins/mf_janela_parametrica/core/verificacao.rb)):
  antes de desenhar, o plano é testado contra colisões entre peças em **todo o curso de abertura** das
  venezianas, das folhas de correr e da porta, e contra a soma das medidas.
- A **prévia do diálogo** usa o mesmo plano que gera o 3D ([`core/previa.rb`](plugins/mf_janela_parametrica/core/previa.rb)),
  então o que se vê no diálogo é o que aparece no modelo.
- Redesenho **atômico** e seguro com Desfazer/Refazer ([`core/ajuste.rb`](plugins/mf_janela_parametrica/core/ajuste.rb)).

---

## Oitão — Telhados

<p align="center"><img src="docs/img/oitao-telhado.gif" width="860" alt="No SketchUp: seleciona a face de cima da casa e duas arestas, gera parede do oitão e telhado; depois com uma terceira linha como eixo da cumeeira"></p>

**Com 2 arestas: cumeeira no meio do vão**

1. Entre no grupo da laje e selecione a **face de cima** das paredes.
2. **Ctrl+clique nas duas arestas paralelas** que marcam o vão. A cumeeira fica paralela a elas, no meio.
3. **Oitão — Calcular Altura** (botão da casinha na barra **MF — Ferramentas**): o painel mostra vão, metade e altura do pico.
   **Inclinação (%)** e **beiral por lado (cm)** são editáveis.
4. **Gerar Telhado** cria a **parede do oitão** (15 cm, seguindo a inclinação) e o **telhado de duas águas**
   (10 cm de espessura, beiral nas laterais e nas pontas).

**Com 3 linhas: cumeeira onde você quiser**

1. Desenhe na face uma linha **paralela** às arestas do vão, onde vai a cumeeira (ela divide a face em duas).
2. Selecione as **duas metades** da face + as **3 linhas** (as duas do vão e a do eixo) e siga os passos 3 e 4.
3. A altura do pico usa o lado maior; as duas águas ficam com a mesma inclinação.

<p align="center"><img src="docs/img/telhado-regra.svg" width="700" alt="Esquema do oitão: vão, beiral, cumeeira e altura do pico"></p>

Regra: `altura do pico = inclinação × (vão + 2 × beiral) / 2`, com 35 % (≈ 19,3°) e 50 cm por lado como padrão.
Funciona com contornos não convexos (em "L", "Z") e rotacionados. Detalhes em
[`plugins/mf_oitao_telhados/README.md`](plugins/mf_oitao_telhados/README.md).

---

## MF Purge SketchUp

App portátil para Windows que remove componentes, grupos, materiais e texturas sem uso de um `.skp`
**sem abrir o SketchUp**: útil para modelos pesados demais para carregar. O original nunca é sobrescrito:
uma cópia `*_PURGADO.skp` é criada e validada.

- Código-fonte (C# + worker Python, licença **MIT**): [`purge/`](purge)
- Executável pronto: [releases do mf-purge-sketchup](https://github.com/marcalfelipe/mf-purge-sketchup/releases/latest)

<p align="center"><img src="purge/docs/images/app-preview.png" width="560" alt="Interface do MF Purge SketchUp"></p>

---

## Instalação

### Pelo .rbz (recomendado)

1. Baixe `esquadrias-mf.rbz` e/ou `oitao-telhados.rbz` na [última versão](https://github.com/marcalfelipe/mf-tools/releases/latest).
2. No SketchUp: **Extensões › Extension Manager › Install Extension** e escolha o `.rbz`.
3. Os botões aparecem na barra **MF — Ferramentas** (**Exibir › Barras de ferramentas**) e no menu **Extensões**.

### Copiando os arquivos

Copie o conteúdo de [`plugins/`](plugins) para a pasta Plugins do SketchUp
(`%APPDATA%\SketchUp\SketchUp 2026\SketchUp\Plugins` no Windows) e reinicie o SketchUp.
A pasta `mf_paleta/` é compartilhada: ela cria a barra **MF — Ferramentas** usada pelos dois plugins.

Testado no **SketchUp 2026 (Windows)**. Se você testar em outra versão, conte numa
[issue](https://github.com/marcalfelipe/mf-tools/issues) se funcionou.

---

## Como contribuir

Toda ajuda é bem-vinda: relatar um problema, sugerir um modelo de esquadria, testar em outra versão do
SketchUp, traduzir ou mandar código. Comece pelo [CONTRIBUTING.md](CONTRIBUTING.md).

- 🐞 [Relatar um problema](https://github.com/marcalfelipe/mf-tools/issues/new?template=bug.yml)
- 💡 [Sugerir uma ideia](https://github.com/marcalfelipe/mf-tools/issues/new?template=ideia.yml)
- 💬 Dúvidas e conversas: [Discussions](https://github.com/marcalfelipe/mf-tools/discussions)

## Licença

- Esquadrias MF, Oitão — Telhados e a paleta compartilhada: [GPL-3.0](LICENSE).
  Você pode usar, estudar, modificar e redistribuir; versões modificadas distribuídas precisam continuar abertas sob a mesma licença.
- MF Purge SketchUp: [MIT](purge/LICENSE). Componentes do SDK do SketchUp seguem os termos da Trimble.
- Dentaku (vendorizado): [MIT](plugins/mf_janela_parametrica/vendor/dentaku/LICENSE).

SketchUp é marca registrada da Trimble Inc. Este é um projeto independente da comunidade, sem vínculo com a Trimble.

---

<details>
<summary><b>English</b></summary>

**MF Tools** is a set of open-source SketchUp tools for residential design:

- **Esquadrias MF**: parametric wooden windows (louvered shutters + sliding sashes, 2 or 4 panes) and entrance doors.
  Select the wall opening face, open the dialog, click the preview to open shutters, swap models or handles,
  and insert. Select an existing window/door to edit it. Scale tool and Dynamic Component options redraw it parametrically.
- **Oitão — Telhados**: computes gable height and generates the gable wall and a two-slope roof with overhang.
- **MF Purge SketchUp**: standalone Windows app that purges unused components/materials before opening the model (MIT).

Install the `.rbz` files from the [latest release](https://github.com/marcalfelipe/mf-tools/releases/latest) via
Extension Manager. Code identifiers and comments are in Portuguese; issues and PRs in English are welcome too.
Licensed under GPL-3.0 (MF Purge under MIT).
</details>
