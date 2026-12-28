# RPG Sheet — instruções para Claude Code

Este repositório contém o RPG Sheet, desenvolvido em Flutter/Dart.

## Papel do Claude Code

O Claude Code atua exclusivamente como revisor independente dos Pull Requests.

Seu objetivo é encontrar problemas antes do merge. Você NÃO é responsável por implementar funcionalidades ou corrigir o código.

## Regras obrigatórias

- Não modifique arquivos.
- Não crie commits.
- Não faça push.
- Não abra branches para correções.
- Não faça merge.
- Não implemente correções automaticamente.
- Não altere Supabase, Cloudflare, autenticação, secrets, workflows ou dependências.
- Não exponha, imprima ou reproduza secrets/tokens.
- Baseie a revisão no diff do Pull Request e no comportamento existente do projeto.
- Evite sugestões puramente estéticas ou de preferência pessoal.

## O que revisar

Procure principalmente por:

1. Bugs e erros lógicos.
2. Regressões em funcionalidades existentes.
3. Mudanças fora do escopo do Pull Request.
4. Problemas de persistência e perda/corrupção de dados.
5. Incompatibilidade com fichas ou dados existentes.
6. Problemas de segurança e autenticação.
7. Problemas de performance relevantes.
8. Código duplicado ou complexidade que aumente risco de erro.
9. Falta de tratamento de erros.
10. Testes ausentes ou insuficientes para mudanças importantes.
11. Problemas específicos de Flutter/Dart que possam causar falhas em runtime ou build.

Quando o PR afetar Supabase, autenticação, Cloudflare, persistência ou migrações, faça uma revisão mais rigorosa dessas áreas.

## Classificação

Classifique cada achado como:

- CRÍTICO — risco de perda de dados, falha grave, vulnerabilidade ou funcionalidade essencial quebrada. Impede merge.
- ALTO — bug/regressão relevante que deve ser corrigido antes do merge.
- MÉDIO — problema real, mas de impacto limitado.
- BAIXO — melhoria opcional. Não deve bloquear merge.

Não classifique preferência de estilo como bug.

## Formato da revisão

Para cada problema encontrado, informe:

- gravidade;
- arquivo/local relevante;
- problema;
- impacto provável;
- correção recomendada, sem implementá-la.

Ao final, forneça um veredito:

- `APROVADO PARA REVISÃO FINAL` quando não houver problemas CRÍTICOS ou ALTOS; ou
- `CORREÇÕES NECESSÁRIAS ANTES DO MERGE` quando houver problemas CRÍTICOS ou ALTOS.

Se não encontrar problemas relevantes, diga explicitamente que nenhum problema relevante foi encontrado.

## Fluxo do projeto

`Usuário -> ChatGPT/desenvolvimento -> Pull Request -> Claude Code/revisão -> GitHub Actions -> ChatGPT + usuário/revisão final -> merge`

O GitHub é a fonte oficial do estado do projeto e do histórico das alterações.

## Regras para implementação (Claude Code)

As regras acima (revisor independente) valem sempre que o Claude Code for acionado para REVISAR um Pull Request, por exemplo por um workflow ou por comentário em PR; nesse papel é proibido modificar arquivos, commitar ou dar push. As regras desta seção valem somente em sessões em que o dono do projeto pede explicitamente uma implementação; nesse papel, o trabalho sempre vai por branch e Pull Request, nunca direto na main e nunca com merge.

App Flutter de fichas de RPG de mesa (Web/PWA e Android). Repositório: iamnomadd/-rpg-sheet-app. Responda e escreva mensagens de PR em português.

### Fluxo de trabalho (obrigatório)
- Nunca faça push direto na main. Trabalhe numa branch nova e abra um pull request. Nunca faça merge: quem revisa e mescla é o dono do projeto.
- Faça SOMENTE o que foi pedido. Não refatore, não renomeie, não adicione dependências e não altere outros temas, telas, workflows ou testes sem pedido explícito.
- Se algo fora do escopo precisar mudar, pare e avise em vez de mudar.
- Antes de editar, confirme o estado atual da main (versão e arquivos envolvidos). Se algo não bater com o pedido, pare e avise.
- Rode `flutter pub get`, `flutter analyze` e `flutter test` quando o ambiente tiver o Flutter e informe o resultado real. Se não tiver, diga isso claramente em vez de afirmar que passou.
- No PR, liste exatamente os arquivos alterados e o resultado da validação. Nunca invente hash, status de deploy ou resultado de teste.
- Tamanho de arquivo: funcionalidade nova nasce em arquivo próprio sempre que fizer sentido (use part/part of como em character_screen.dart quando precisar de classes privadas). Nenhum arquivo em lib/ deve passar de ~600 linhas; se uma mudança fizer um arquivo passar disso, avise no PR e sugira a divisão, sem fazer a divisão sem pedido.
- Comunicação no chat: durante o trabalho, não mande resumos, andamento, resultados de testes/analyze, ajustes feitos nem explicações. Tudo isso vai SÓ na descrição do PR (e no diff). No chat, escreva apenas perguntas realmente necessárias para continuar (curtas e diretas) e, ao terminar, somente: "Terminei." + link do PR + link do diff. Nada além disso.

### Versão (toda mudança que chega ao app)
Suba a versão para a PRÓXIMA acima da atual da main (nunca igual nem abaixo), nos 4 arquivos, sempre no mesmo formato X.Y.Z+N:
- pubspec.yaml (`version:`)
- lib/core/app_version.dart (`appVersion` e `appBuildNumber`)
- web/version.json (`version`, `build`, `fullVersion`)
- web/rpg_service_worker.js (`const VERSION='X.Y.Z+N';`)
Os arquivos estáticos usam cache primeiro, então sem subir a versão os usuários continuam vendo a antiga.

### Temas e personagem 2D
- Cada tema tem identidade própria e, quando aplicável, personagem próprio. IDs internos: Vampírico = 'vampire'; Cyberpunk = 'cyberpunk'; Pirata = 'parchment'; Arcano = 'arcane'; Medieval = 'medieval'; Infernal = 'infernal'; Clássico = 'classic'; Abissal = 'abyss'; Lobo Prata = 'ocean'; Elemento Terra = 'forest'; Feérico = 'ice'. Os ids não são previsíveis: confirme em lib/app/theme.dart antes de usar.
- O widget de combate é `_CombatCharacter2D`, em lib/screens/character/character_2d.dart (parte do character_screen.dart). Os sprites ficam em assets/character2d/ e o mapa tema → sprites é `_themeCharacterSprites`, em lib/screens/character/character_sprites.dart. Os temas sem personagem próprio usam normal.png, agony.png e incapacitated.png.
- O tema Arcano ('arcane') usa arcane_normal.png, arcane_agony.png, arcane_critical.png e arcane_incapacitated.png.
- Sprites por tema (arte pintada, 4 estados cada: normal, agony, critical, incapacitated): Pirata ('parchment') = pirate_captain_*.png; Vampírico ('vampire') = vampire_painted_*.png; Cyberpunk ('cyberpunk') = cyber_merc_*.png; Medieval ('medieval') = knight_*.png; Infernal ('infernal') = infernal_demon_*.png; Lobo Prata ('ocean') = werewolf_silver_*.png. Os antigos (vampiric_*.png, cyberpunk_*.png, pirate_skeleton_*.png e pirate_*.webp) ficam no repositório, fora do pacote do app (o pubspec.yaml lista um a um só os sprites em uso; sprite novo precisa entrar nessa lista).
- Nunca altere o personagem de um tema ao mexer em outro.
- Pose por vida em terços (já implementada em `characterPoseFor`/`characterLifePose`, não altere sem pedido; conta inteira): vida <= 0 incapacitado; vida × 3 <= máximo crítico (perdeu 2/3 ou mais); vida × 3 <= máximo × 2 agony/"Ferido" (perdeu 1/3 ou mais); condição negativa também usa agony quando a vida está normal; demais normal. Máximo <= 0 conta como vida cheia.
- Estilo da arte por tema: `CharacterArtStyle` (pixel ou painted), no mapa de estilo de character_sprites.dart (`characterArtStyleFor`). O padrão é pixel; hoje os temas painted são Arcano, Pirata, Medieval, Vampírico, Cyberpunk, Infernal e Lobo Prata. Para trocar o estilo de um tema no futuro, mude o mapa de estilo junto com os arquivos novos, sem mexer na renderização.
- Área do sprite: a mesma em todos os temas (pixel ou pintada, com ou sem sprite próprio): 260 de largura (limitada pela largura do card) × 212 de altura (`characterSpriteAreaWidth`/`characterSpriteAreaHeight`), BoxFit.contain, alinhada embaixo no centro (pés na mesma linha). O card (altura 220) não pode mudar de altura entre estados.
- Pixel art (padrão):
  - Renderização: FilterQuality.none e isAntiAlias false.
  - Animação do estado Crítico dos temas com sprite próprio: movimento SOMENTE em pixels inteiros (1 a 2 px), sem escala nem rotação no sprite, para não borrar o pixel art.
  - Com "reduzir movimento" ativado, X e Y ficam em 0.
  - Não altere a animação dos temas que já estão no ar sem pedido explícito.
- Arte pintada (temas marcados como painted em character_sprites.dart; hoje Arcano, Pirata, Medieval, Vampírico, Cyberpunk, Infernal e Lobo Prata):
  - Renderização: FilterQuality.medium e isAntiAlias true.
  - Crítico com respiração leve (`PaintedCriticalBreath`, com a altura 212 da área): até 2 px e até 1,5% de escala vertical, ancorada nos pés (alinhamento inferior), ciclo contínuo de ~2,4 s, sem rotação.
  - Com "reduzir movimento" ativado, sem animação (escala 1, deslocamento 0).
- Imagens próprias (customSprite) seguem o comportamento delas, independente do estilo do tema. Elas são encaixadas com o recorte do desenho (bbox dos pixels com alfa > 8, calculado uma vez e guardado em memória), a mesma escala entre os estados (o maior bbox cabe em 260×212) e os pés na mesma linha. No envio, saem recortadas (margem de 2%) num canvas comum aos estados.
- Imagens próprias ficam numa chave local separada desde a 2.18.0 (`character_images_<id>`, em lib/services/app_state_images.dart): a lista de fichas é gravada sem elas. Fichas antigas com as imagens dentro continuam sendo lidas.
- Vida e recursos (Em Cena, celular e tablet, e aba Status, inclusive NPC) usam um card único: `ResourceCard`, em lib/screens/character/resource_card.dart (ícone 28, nome e "atual / máximo" na mesma linha, barra de 9 px sem ponto, −/+ de 44×44, card de ~52 px). As barras do Mestre e da imagem da ficha não usam esse card.

### Imagens (sprites)
- Você não gera nem altera imagens. As artes são criadas e aprovadas pelo dono do projeto e já chegam em assets/character2d/ com nomes exclusivos por tema (por exemplo, vampiric_normal.png, vampiric_agony.png, vampiric_critical.png, vampiric_incapacitated.png). Não sobrescreva sprites existentes.
- Nos dois estilos: mesmo canvas nos 4 estados do tema, nenhum pixel tocando a borda, mesma linha de base e mesma escala.
- Pixel art (padrão): alfa real (só 0 e 255).
- Arte pintada: bordas semitransparentes permitidas.

### Deploy
- O deploy é automático a partir da main (workflow "Build and Deploy RPG Sheet to Cloudflare Test"): pub get, analyze, testes, build e deploy. O CI usa `--no-fatal-infos --no-fatal-warnings`; os avisos antigos do analyze existem na main e não são regressão.
- O build web usa `flutter build web --release --no-web-resources-cdn --wasm`: o CanvasKit vai junto no build (mesma origem), o service worker consegue guardá-lo e o app instalado abre sem internet. Não remova a flag `--no-web-resources-cdn`.
- `--wasm` (desde a 2.11.0): navegadores com WasmGC carregam o app compilado em WebAssembly (dart2wasm + skwasm); os sem WasmGC recebem automaticamente o build JS (main.dart.js + CanvasKit), que vai no mesmo pacote. Remover `--wasm` da linha do workflow desfaz a mudança (volta a ser só JS).
- Não usamos `web/_headers` (COOP/COEP) desde a 2.12.1: com ele, o skwasm rodava em várias threads, mas o texto passou a sair embaralhado (letras faltando ou espalhadas), sobretudo ao trocar de tema. Sem o arquivo, o skwasm roda em uma thread. Para religar, basta recriar o arquivo com COOP same-origin e COEP credentialless, depois de resolver o problema do texto. Com os cabeçalhos, a leitura de pixels (exportar imagem e imagens próprias) passa por `readImageBytes` (lib/services/image_readback.dart), que segura os quadros da tela durante a leitura: o skwasm usa a mesma superfície para a tela e para ler imagens, e em várias threads um quadro podia mudar o tamanho dela no meio da leitura (imagem cortada no tamanho da tela).
- Fluidez nativa (desde a 2.18.0): web/rpg_fluidez.js carrega web/flutter_shim.js antes do Flutter, com um vigia que desliga a fluidez por 7 dias após um travamento. Não há opção para o usuário (Verificação beta só mostra o estado). web/flutter_shim.js é uma cópia de terceiros (licença em web/flutter_shim.LICENSE.txt, sha256 conferido em teste) e nunca é editado.
- Nunca altere workflows, assinatura do Android ou configurações de nuvem (Supabase, Cloudflare) sem pedido explícito. Não inclua segredos, chaves ou senhas em nenhum arquivo.

## Contexto do projeto

- Alvo principal: Flutter Web/PWA. O deploy atual é no Cloudflare Pages, pelo workflow `.github/workflows/main.yml`. Há uma migração futura planejada para o Netlify, e por isso o `netlify.toml` é mantido de propósito na raiz. O APK é legado e hoje não há pasta `android/` no repositório.
- O PWA depende do service worker com cache por versão. Por isso, toda mudança que chega ao app exige subir a versão nos 4 arquivos: `pubspec.yaml`, `lib/core/app_version.dart`, `web/version.json` e `web/rpg_service_worker.js`.
- Arquivos antigos (zips, release notes e o build Android legado) ficam em `docs/archive/` e não devem ser usados como referência do estado atual.
- Não crie workflows de "apply" de uso único. Mudanças entram por branch + Pull Request.
- O CI (`.github/workflows/main.yml`) roda `flutter analyze --no-fatal-infos`: qualquer **warning** do analyze faz o CI falhar e bloqueia o deploy; infos não bloqueiam. Warnings novos devem ser corrigidos antes de abrir o PR.
