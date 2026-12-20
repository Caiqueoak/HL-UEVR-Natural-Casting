# Handoff — HL_UEVR Natural Casting

## Estado para retomar

- **Alpha.12 candidata (não instalada/publicada):** modo Individual Casting por padrão, modo de slots alpha.11 opcional. RT captura a trajetória e soltar lança o feitiço identificado; Lumos mantém ativação na zona alta. Alohomora: girar como chave e puxar; Cancelar: giro estacionário; Transformation: giro com empurrada. Consulte [mapa atualizado](gesture-mapping.md).
- O tutorial PT-BR agora possui nove páginas de figuras articuladas com vistas lateral, traseira e superior, seguidas pela referência antiga. Testes locais Lua a 30/72/120 Hz e migração passaram. CI de empacotamento e aceitação física continuam pendentes. Não confundir os testes sintéticos com precisão real. As regras contextuais de fechadura e criaturas devem ser verificadas no headset.
- Abaixo está o histórico da alpha.11 e das propostas anteriores; o mapa atualizado substitui as alternativas históricas.

- O repositório é `Caiqueoak/HL-UEVR-Natural-Casting`, branch `main`.
- A última versão de runtime publicada é [v0.1.0-alpha.11](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/releases/tag/v0.1.0-alpha.11), commit `bbcb20213ca6703061b2b00711c838c1a43cd93e`. O ZIP publicado e o arquivo local possuem SHA-256 `5720483fe132e7d42c8f2bc7eec23447bf28c133f80f5d224b812f576eef1740`.
- A [CI da alpha.11](https://github.com/Caiqueoak/HL-UEVR-Natural-Casting/actions/runs/50572739317) passou, incluindo build determinístico, sintaxe Lua 5.4, testes de movimento e integração do ZIP e migração de configurações.
- O perfil instalado é **alpha.11**, commit `bbcb20213ca6703061b2b00711c838c1a43cd93e`. O upgrade direto da alpha.9 foi concluído após o fechamento do UEVR Deluxe. Os hashes dos arquivos de runtime foram verificados e as configurações locais, DLL/modelo Vosk e calibração foram preservados. O backup da alpha.9 está em `%APPDATA%/HL-UEVR-Natural-Casting-Backups/HogwartsLegacy-20261220T141907589853Z`.
- A instalação da alpha.11 preserva as configurações da alpha.9 com Natural Casting ativo, Gesture Effort 0,9, diagnóstico ativo, Vosk, Native Target Lock e Spell Feedback habilitados, Cinema 2D. Preservar essas escolhas na migração.
- A versão mais recente ainda precisa de aceitação física no Quest. O usuário confirmou melhora na alpha.9, observou sobreposição dos slots 1/3, dificuldade com Lumos e pediu ataque básico apenas por chicotada com a varinha visível.

## Ambiente e referências

Windows 11, Hogwarts Legacy pela Epic Games Store, RTX 3070, Quest 3S e Virtual Desktop. O usuário relata VDXR. Em uma inspeção anterior, SteamVR estava registrado como runtime OpenXR padrão do Windows. Confirmar o runtime efetivo durante uma sessão de streaming se necessário. Perfis anteriores apresentavam câmera de espectador, controles ausentes, UI Lua vazia, travamentos e erros `game_engine`/`kismet_math_library` nulos. A instalação Epic oficial v2.1.0 funcionou.

- [HL_UEVR oficial v2.1.1](https://github.com/jbusfield/HL_UEVR/releases/tag/v2.1.1) é a base fixada da distribuição. O projeto mantém o histórico, a atribuição e o aviso MIT.
- [All-in-One 2.1](https://www.nexusmods.com/hogwartslegacy/mods/2423?tab=files) é a referência dos movimentos direcionais. O arquivo RAR fornecido pelo usuário foi inspecionado localmente. Os detalhes, hashes e origens estão em [upstream.md](upstream.md). A implementação Lua deste projeto reproduz o comportamento observado.
- O HL_UEVR oficial também usa glifos individuais. Alguns são inspirados nos símbolos das missões de aprendizado e outros possuem variantes simplificadas. O guia original v2.1.1 descreve desenhar com a varinha segurando o gatilho esquerdo, depois soltar. A alpha.11 deste projeto usa o reconhecedor direcional próprio. [Guia oficial](https://github.com/jbusfield/HL_UEVR/blob/v2.1.1/README.md)

## Trabalho realizado

| Versão | Entrega e evidência |
| --- | --- |
| alpha.1–2 | Reconhecedor natural, integração com os controles nativos, slots/conjuntos, preservação do caminho de voz, ajuste de pulsos do losango de feitiços. Lumos funcionou no primeiro teste físico informado. |
| alpha.3–4 | Tutorial ilustrado em PT-BR, dark mode, diagramas próprios, páginas e ícones de navegação. Arquivos de origem numerados em `data/tutorial`. |
| alpha.5 | Alinhamento dos gestos ao All-in-One 2.1 fornecido pelo usuário, maldições de duas mãos, atalhos físicos de poções e holster. |
| alpha.6 | Versão rejeitada pelo usuário. Voz parou, gestos ficaram menos precisos, lock e feedback falharam. Log confirmou caminho de modelo Vosk inválido. Perfil voltou para alpha.5. |
| alpha.7 | Recuperação do modelo/DLL Vosk originais, aliases fonéticos PT-BR, lock nativo R3, feedback de cooldown, vibração/holster e partículas de varinha com as interfaces existentes. RT físico deixou de disparar feitiços e ataque básico nos contextos apropriados. Diagnóstico local e ajuste gráfico reversível. |
| alpha.8 | Modos de cutscene Cinema 2D, Cinema 3D experimental, VR com profundidade reduzida e VR nativo. Restauração de profundidade e UI ao sair da cena. |
| alpha.9 | Cancelamento de feitiços contínuos pelo flick para cima, ataque básico por pulso nativo RT, regras de prioridade, círculos por trajetória, um feitiço por pressão do gatilho, guia atualizado com altura da mão. Foi instalada e utilizada no headset. |
| alpha.10 | Separação por trajetória de slots 1/3, Lumos por permanência acima da cabeça, ataque básico pelo flick original abaixo dos olhos e dentro de cone de visão estimado. Publicada. |
| alpha.11 | Slot 3 passa a ser varredura vertical de baixo para cima, terminando abaixo dos olhos. Lumos recupera a zona original All-in-One (+20 cm entrada/+10 cm saída acima dos olhos), com prioridade ao levantar até a cabeça. Publicada. |

Outros recursos herdados do HL_UEVR incluem mãos/IK, interfaces e menus VR, roda 3D, montarias físicas, escalada, barcos, coleta, holster e atalhos. A jogabilidade integral do início ao fim e o conforto das cutscenes continuam sem validação completa. O ajuste gráfico independente usa `tools/tune_vr.py`, voltado ao Quest 3S/RTX 3070, com DLSS Balanced, ray tracing desativado e redução de efeitos dispendiosos. O script preserva backups reversíveis.

## Controles da alpha.11

Descrever a mão dominante como mão da varinha. Os slots correspondem às posições do losango e podem conter feitiços diferentes conforme o equipamento escolhido no jogo.

| Ação | Gesto implementado |
| --- | --- |
| Slot 1 | RT, varredura horizontal para a direita, varinha aproximadamente horizontal, mão na altura do peito. |
| Slot 2 | RT, empurrar para frente e diagonalmente para baixo, ponta inclinada para cima, palma voltada para frente. |
| Slot 3 | RT, varredura vertical da cintura ao peito, varinha horizontal. Finalizar abaixo dos olhos. O reconhecimento ocorre ao desacelerar ou soltar RT. |
| Slot 4 | RT, puxar para trás, ponta inclinada para cima e palma voltada para si. |
| Lumos | RT, mão na zona acima da cabeça. A regra original não exige orientação específica nem permanência. |
| Revelio / bússola | RT, curva horizontal na altura do peito, palma de lado, ponta para cima/baixo respectivamente. |
| Ataque básico | Sem RT ou grip, chicotada rápida do pulso para baixo ou diagonal, com a mão dentro do cone de visão estimado a partir da cabeça. |
| Cancelamento | RT, mão abaixo dos olhos, flick rápido de pulso para cima, aguardar confirmação. Aplica-se a Lumos, Accio e Wingardium Leviosa ativos. |
| Protego / Stupefy | Mão livre diante da testa, sem botões. Sustentar para o contra-ataque quando disponível. |
| Magia Antiga | Erguer a mão da varinha, depois grip e golpe para baixo dentro de dois segundos. Arremesso usa grip e puxada. |
| Maldições | Ambos os grips. Crucio, sacudir ambas as mãos com reversão; Imperio, puxar ambas; Avada Kedavra, puxar a mão livre e estocar a varinha para frente. |
| Trocar conjuntos | LT e varredura da mão livre em uma das quatro direções. Um toque curto de LT abre a roda; dois toques acessam montaria. |
| Mirar / lock | R3 para lock nativo, analógico direito para trocar alvo. |
| Tutorial | F4 ou LT perto dos olhos; A inicia, grip direito avança, grip esquerdo volta, B fecha. |

Ver [mapa completo](gesture-mapping.md) e [páginas ilustradas](../data/tutorial).

## Alternativas de gestos para avaliação futura

As opções abaixo são propostas discutidas com o usuário. A alpha.11 já implementa as preferências confirmadas de slot 3 vertical e Lumos original. Os movimentos alternativos ainda precisam de decisão e implementação.

### Opção 1 — Direcionais (recomendação apresentada)

Todos os slots usam RT, mão na região do peito e um gesto por pressão. O objetivo é tornar a geometria mais simples e associá-la ao efeito do feitiço.

| Slot | Movimento proposto | Exemplos de feitiços equipados |
| --- | --- | --- |
| 1 | Varredura horizontal para a direita | Diffindo, Expelliarmus |
| 2 | Estocada reta para frente | Depulso, Confringo |
| 3 | Varredura vertical para cima, da cintura ao peito | Levioso, Flipendo |
| 4 | Puxada para trás em direção ao peito | Accio |

A diferença principal em relação à alpha.11 é o slot 2 reto para frente, simplificando a postura da palma. A escolha de feitiços permanece configurável no losango. Avaliar se a estocada é suficientemente distinta de apontar, e testar deslocamentos mistos e recuperações dos braços. Essa alternativa reaproveita o reconhecedor atual e a entrega nativa de slots.

### Opção 2 — Movimentos específicos por feitiço

| Feitiço | Trajetória proposta |
| --- | --- |
| Accio | Puxar em direção ao peito |
| Depulso | Empurrar para frente |
| Levioso | Erguer a varinha |
| Descendo | Golpear para baixo |
| Diffindo | Corte horizontal |
| Incendio | Círculo vertical |
| Glacius | Desenhar um V |
| Expelliarmus | Corte diagonal |
| Revelio | Círculo horizontal |
| Reparo | Desenhar um quadrado |
| Lumos | Erguer até a zona original acima da cabeça |

Esse caminho exige reconhecimento de trajetórias completas e classificação por feitiço, inspirado nos glifos do HL_UEVR oficial. Avaliar primeiro os glifos e o reconhecedor da versão fixada. O aumento de classes demanda amostras reais, matriz de confusão, validação de feitiços desbloqueados e cooldowns nativos. Preservar a voz como alternativa e confirmar se o desenho deve ser fiel ao símbolo do jogo ou à variante curta oficial.

### Gestos especiais e sobreposições

A proposta discutida mantém ataque básico sem botões e dentro da visão, Protego com a mão livre, Lumos na zona original, Magia Antiga com grip e maldições de duas mãos. Para cancelamento, foi sugerido **RT com rotação do pulso sobre o próprio eixo**. Esse roll é uma proposta de substituição do flick ascendente atual, para separar o cancelamento do slot 3. O detector atual remove roll ao reconhecer flicks; implementar e testar uma detecção deliberada de twist exigiria trabalho adicional.

| Conflito a verificar | Mecanismo de separação |
| --- | --- |
| Slot 1 / Slot 3 | Eixos lateral e vertical, trajetória e final abaixo dos olhos. |
| Slot 3 / Lumos | Varredura termina abaixo dos olhos; levantar continuamente ativa Lumos ao entrar na zona de 20 cm acima dos olhos. |
| Slot 3 / cancelamento | Deslocamento do braço versus rotação rápida do pulso. Avaliar roll alternativo. |
| Lumos / mira alta | A regra original pode ativar Lumos ao erguer a mão com RT. Manter a mão na altura do peito e apontar a ponta para o alvo ou usar lock. A decisão de preservar o gesto original foi explícita. |
| Slot 2 / Slot 4 | Deslocamentos opostos e, na alpha.11, orientações distintas da palma. |
| Ataque básico / movimento cotidiano | Cone de visão aproximado e flick rápido de pulso. Verificar falsos positivos ao locomover, guardar a varinha e ajustar o headset. |

## Instalação, manutenção e próxima sessão

O perfil local fica em `%APPDATA%\UnrealVRMod\HogwartsLegacy`. O UEVR Deluxe usa a opção Local Profile. Instalar uma entrada do catálogo pode substituir os arquivos locais. O instalador valida o manifesto, migra configurações e retém backup em `%APPDATA%\HL-UEVR-Natural-Casting-Backups`. Se for necessário repetir o upgrade a partir do backup da alpha.9, feche o jogo e o Deluxe e execute os comandos na raiz do repositório. A alpha.11 já está instalada.

```powershell
gh release download v0.1.0-alpha.9 -R Caiqueoak/HL-UEVR-Natural-Casting -p HogwartsLegacy.zip -O alpha9.zip
gh release download v0.1.0-alpha.11 -R Caiqueoak/HL-UEVR-Natural-Casting -p HogwartsLegacy.zip -O alpha11.zip
python -B tools/install_profile.py install alpha11.zip --baseline alpha9.zip --diagnostics
```

Confirmar a versão instalada em `NaturalCastingBuild.json` e os hashes dos arquivos de runtime; usar o ZIP realmente instalado como baseline se a versão local tiver mudado. As configurações locais são preservadas. Ver [instalação e rollback](installation.md).

Para continuar desenvolvendo, ler [AGENTS.md](../AGENTS.md), [progress.md](../progress.md), [arquitetura](architecture.md) e [testes](testing.md). As preferências registradas do usuário incluem versionar todas as mudanças, evitar oak-flow neste projeto, basear alterações nas implementações confiáveis dos mods, manter tutorial em PT-BR e dark mode, e trabalhar por arquivos sem operar a interface ou executar o jogo no computador dele. Os feitiços devem ser acionados pelo movimento ou voz, com voz do personagem silenciada para comandos falados, cooldown nativo, feedback e lock verificados. Usar commits atômicos.

### Prioridade de aceitação física

1. Confirmar instalação da alpha.11 e testar voz PT-BR, incluindo Revelio, com o Vosk original. A amostra sintética na alpha.7 chegou a 35/38; o sotaque e o microfone reais exigem teste.
2. Testar slots 1–4 e ataque básico com movimentos válidos e incorretos. Incluir braço estendido, recuperação após cada gesto, chicotada fora da visão e movimento sem chicotada. Confirmar Lumos e cancelamento individualmente.
3. Verificar mira em alvos elevados, R3, feedback de cooldown, vibração, holster e partículas da varinha. Registrar se o jogo de fato lançou o feitiço.
4. Comparar modos de cutscene em ambos os olhos e verificar restauração ao fim. Validar exploração, menus, poções, montarias, coleta e escalada.
5. Só após os resultados, avaliar qual proposta de movimento deve seguir para a próxima versão. Testar regressões a 30/72/120 Hz e repetir com o ZIP distribuído. Registrar build, gesto esperado/obtido e contexto. O diagnóstico `data/natural_casting_diagnostics.json` distingue reconhecimento e envio do comando nativo. Testes de software não comprovam sensibilidade física nem sucesso do feitiço no jogo.

Os arquivos centrais são `scripts/helpers/natural_motion.lua` (classificação), `scripts/helpers/natural_casting.lua` (adapter e entradas), `scripts/helpers/spells.lua` (efeitos/cooldown), `scripts/libs/gestures.lua` (flick original), `scripts/main.lua` (contexto e configuração). O guia é gerado por `tools/render_tutorial.py`. Empacotamento em `tools/build_profile.py`, verificação em `tools/test_profile.py --archive <ZIP>` e migração em `tools/install_profile.py`. O builder usa a árvore Git limpa e a release oficial fixada; atualizar versão, changelog, progress e evidência ao publicar outra versão.

