# Como contribuir

Obrigado por querer ajudar! Este projeto nasceu do dia a dia de projeto e obra, então
**relatos de uso real valem tanto quanto código**.

## Formas de ajudar

- **Relatar um problema**: abra uma [issue de problema](https://github.com/marcalfelipe/mf-tools/issues/new?template=bug.yml)
  com a versão do SketchUp, o que você fez, o que esperava e um print. Se puder, anexe um `.skp` pequeno que reproduza o caso.
- **Sugerir uma ideia**: novo modelo de porta ou janela, medida padrão da sua região, ferragem, acabamento…
  Use a [issue de ideia](https://github.com/marcalfelipe/mf-tools/issues/new?template=ideia.yml). Uma foto ou um croqui ajuda muito.
- **Testar em outra versão** do SketchUp ou no Mac e contar como foi.
- **Código**: correções, novos modelos, melhorias no diálogo, testes.

## Rodando a partir do repositório (sem instalar)

1. Clone: `git clone https://github.com/marcalfelipe/mf-tools.git`
2. Crie na pasta Plugins do SketchUp um arquivo `mf_tools_dev.rb` apontando para o clone:

   ```ruby
   # %APPDATA%\SketchUp\SketchUp 2026\SketchUp\Plugins\mf_tools_dev.rb
   RAIZ_MF = 'C:/caminho/para/mf-tools/plugins'
   load File.join(RAIZ_MF, 'mf_janela_parametrica.rb')
   load File.join(RAIZ_MF, 'mf_oitao_telhados.rb')
   ```

3. Reinicie o SketchUp. Para recarregar depois de editar, no **Console Ruby**:

   ```ruby
   Dir.glob(File.join(RAIZ_MF, 'mf_janela_parametrica', 'core', '**', '*.rb')).each { |f| load f }
   load File.join(RAIZ_MF, 'mf_janela_parametrica', 'ui', 'esquadrias_dialog.rb')
   ```

   Mudanças em `core.rb` (menus e botões) só valem depois de reiniciar o SketchUp.
   Feche e abra de novo o diálogo **Esquadrias MF** para carregar o HTML novo.

## Conferindo uma mudança nas esquadrias

No Console Ruby, a verificação roda sem desenhar nada:

```ruby
J = MF::JanelaParametrica
[100, 150, 200].product([100, 120, 160], [0, 1]).each do |l, a, venez|
  plano = J::Formulas.resolver(largura: l, altura: a, venezianas: venez)
  problemas = J::Verificacao.colisoes(plano) + J::Verificacao.fechamento(plano)
  curso = J::Verificacao.certificado_continuo(plano)   # venezianas e folhas em todo o curso
  puts "#{l}×#{a} venez=#{venez}: #{problemas.inspect} #{curso[:problemas].inspect}" unless problemas.empty? && curso[:ok]
end

porta = J::Porta::Formulas.resolver(largura: 90, altura: 210)
J::Porta::Verificacao.certificado(porta)   # => {ok: true, ...} — folha de 0 a 90°
J::Porta::Verificacao.fechamento(porta)    # => [] quando as somas fecham
```

Antes de abrir o PR, confira também visualmente no SketchUp: insira, abra as venezianas, use a Escala, Desfazer e Refazer.

## Convenções

- **Português** nos nomes, comentários, mensagens e commits (o público é o projetista brasileiro).
  Issues e PRs em inglês também são bem-vindos.
- Medidas em **centímetros** nas fórmulas; a conversão para polegadas fica na geometria.
- Toda medida nasce em `formulas.rb`; a geometria só desenha o plano.
- Altura e espessura sempre na vertical (`Z_AXIS`), nunca pela normal da face.
- Toda alteração no modelo dentro de `start_operation` / `commit_operation`, com um nome claro para o Desfazer.
- Comentários explicam o **porquê** (a regra de obra, o caso que quebrava), não o que a linha faz.

## Pull requests

1. Faça um fork e crie uma branch a partir de `main` (`git checkout -b porta-de-giro-pivotante`).
2. Mantenha o PR focado num assunto; descreva o que mudou e como testou.
3. Prints ou GIFs de antes e depois ajudam muito na revisão.
4. Ao contribuir, você concorda que seu código seja distribuído sob a [GPL-3.0](LICENSE)
   (ou [MIT](purge/LICENSE), dentro de `purge/`).

## MF Purge

O app fica em [`purge/`](purge) e tem o próprio guia de compilação em [`purge/docs/BUILDING.md`](purge/docs/BUILDING.md).
