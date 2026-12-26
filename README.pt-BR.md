<p align="center">
  <a href="./README.md">English</a> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="./README.zh-TW.md">繁體中文</a> &nbsp;·&nbsp; <a href="./README.ja.md">日本語</a> &nbsp;·&nbsp; <a href="./README.ko.md">한국어</a><br>
  <a href="./README.es.md">Español</a> &nbsp;·&nbsp; <a href="./README.fr.md">Français</a> &nbsp;·&nbsp; <a href="./README.de.md">Deutsch</a> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <strong>Português</strong>
</p>

# macOS App & Data Migrator Skill

Skill bilíngue do Codex para instalar um aplicativo macOS a partir de um DMG diretamente em APFS externo, ou migrar um diretório de aplicativo/dados existente com escopo preciso para lá quando o espaço livre interno está quase esgotado, mantendo ao mesmo tempo um ponto de rollback sem perda verificável.

## Acesso rápido

[Instalar diretamente a partir de um DMG](#instalar-diretamente-a-partir-de-um-dmg) · [Instalar e invocar](#instalar-e-invocar) · [Validação de desenvolvimento](#validação-de-desenvolvimento)

## O que este projeto resolve

Ferramentas convencionais de "movimentação" frequentemente excluem arquivos de origem ao copiar ou preparar internamente um arquivo de backup/duplicado temporário. Esta Habilidade utiliza cinco portas explícitas:

```text
read-only audit → external-only copy → full source/destination verification → Finder handoff → live acceptance
```

- O aplicativo/data de origem interna permanece somente leitura durante a cópia e a verificação. O migrador não tem comandos de excluir origem, mover origem ou restaurar automaticamente; a transferência posterior ocorre apenas por meio do Finder.
- Diários, cópias parciais, diretórios de compilação Swift e caches permanecem no volume externo de destino.
- Cada arquivo regular é verificado com SHA-256; a verificação completa também compara a árvore, permissões, ACLs, atributos estendidos, fork de recursos, symlinks e hardlinks. Os atributos da instância macOS listados no script na raiz `.app` (incluindo `com.apple.provenance`) são metadados da instância e podem variar entre fonte e destino. Para descendentes de aplicativos, só é permitido o `com.apple.provenance` protegido exclusivamente para o destino; quando a fonte já o possui, a fonte e o destino devem coincidir exatamente. Migrações de dados e qualquer outro xattr permanecem rigorosos.
- Um `.app` recebe, adicionalmente, verificação rigorosa de assinatura de código profunda.
- A instalação direta do DMG valida a imagem, monta-a em leitura somente com `diskutil image attach`, envia o aplicativo fonte montado pelo mesmo copiador, conclui a verificação completa antes da remoção e avalia o destino externo com assinatura rigorosa mais a política atual do sistema.
- Para um `.app` interno, o auxiliar revela apenas o item exato e o usuário o move para a Lixeira. Para um diretório de dados, após autorização explícita, Codex normalmente move a fonte exata para a Lixeira pelo Finder, sem esvaziar a Lixeira; um `.internal-backup` irmão é usado apenas quando o usuário prefere explicitamente. Antes de `link`, forneça o caminho exato de recuperação e a atestação explícita de transferência pelo Finder; o auxiliar compara o snapshot da fonte salva, o inode e o dispositivo, para que uma fonte ausente não possa ser confundida com exclusão permanente.
- Ele nunca solicita a senha de administrador, usa `sudo` ou exclui caminhos de aplicativos/dados internos no Terminal.
- Ele não presume que um symlink cruze uma sandbox de aplicativo. Sem uma configuração de local nativa ou um adaptador testado, ele para com a fonte intacta.

## O que significa "espaço livre próximo de zero"

Dados temporários do payload do usuário ou da ferramenta são escritos intencionalmente internamente. O volume externo precisa da capacidade do conjunto de dados final mais cerca de 64 MiB de espaço livre na cabeça da ferramenta. A compatibilidade com o caminho original pode exigir um pequeno symlink no sistema de arquivos interno.

O macOS ainda pode gravar pequenos logs, registros TCC, marcadores de segurança ou preferências. Não é possível, com honestidade, garantir que as gravações do sistema operacional com zero bytes sejam possíveis; a garantia vinculante é que este projeto não cria nenhum payload de migração, duplicata completa ou cache de compilação internamente.

O próprio aplicativo também pode regenerar shaders derivados, índices ou outros caches durante um lançamento real. Esses não são cópias de migração, mas consomem espaço interno real e devem ser medidos e divulgados separadamente; a carga útil de migração exclusivamente externa não significa crescimento zero no tempo de execução.

A migração não é um backup. Após a origem interna no Lixo ser excluída permanentemente, a cópia externa torna-se a única cópia funcional. Este projeto protege a transição contra perda de dados, e não contra uma falha física posterior do disco externo; dados importantes ainda precisam de um backup independente.

## Por que o migrator nunca apaga o conteúdo de origem automaticamente

A identidade Byte não é compatibilidade de aplicativo. Após verificação completa, o aplicativo ainda precisa de testes de lançamento real, leitura, escrita, saída, relançamento e atualizador. Manter a fonte interna passando por esse teste é o que torna a proteção contra perda de dados e a operação pós-migração compatíveis.

Para um diretório de dados, após autorização explícita, Codex normalmente move a fonte exata para a Lixeira pelo Finder sem esvaziar a Lixeira, e o auxiliar então cria um link simbólico. Se o teste falhar, remova o link no Finder e escolha Colocar de volta para a fonte original. Use um `.internal-backup` irmão somente quando o usuário preferir explicitamente; esse fallback restaura o nome original. Nenhuma das rotas de recuperação copia novamente o conjunto de dados completo.

## Componentes suportados

- Pacotes `.app` do macOS que podem ser executados diretamente dentro de um DMG de leitura somente para leitura que não requerem instalador com privilégios
- Pacotes `.app` do macOS que permitem execução com volume externo
- Grandes bibliotecas, downloads, modelos ou recursos de jogo com configuração de local nativa para aplicativos
- Dados de aplicativo não em sandbox com integração comprovada de symlink
- Dados em sandbox com adaptador de autorização de pastas projetado especificamente para esse fim
- O inicializador de segurança com escopo Wuthering Waves / 鸣潮 no nível da fonte incluído
- Discos de VM esparsos do Docker Desktop por meio da relocalização nativa para aplicativos suportada pelo Docker e limites explícitos de garantia de degradação

A política padrão rejeita todo o `~/Library`, containers inteiros, bancos de dados ativos, raízes de sincronização, destinos não APFS e volumes que não são explicitamente identificados como externos.

## Instalar diretamente a partir de um DMG

Uma aplicação dentro de um DMG é uma fonte de leitura somente de leitura transitória, e não um antigo programa interno à espera de remoção. O fluxo de trabalho registra o dedo digital do DMG e a identidade do volume montado, executa testes em modo seco e copias para APFS externo, e conclui a verificação completa da fonte/destino, a validação rigorosa da assinatura de código e a avaliação da política do sistema enquanto a imagem permanece montada; o macOS 14 ou posterior prefere `syspolicy_check distribution`. Sem uma aplicação interna pré-existente, não há transferência de responsabilidade de remoção pelo Finder, e o DMG baixado nunca é excluído automaticamente.

O pacote de aplicativos, a configuração do usuário e as integrações pós-instalação são aceitos separadamente: o grande aplicativo pode existir externamente, enquanto preferências, plugins, estado de login, configuração MCP ou pontes da linha de comando permanecem sob o perfil do usuário. Veja [Instalar diretamente a partir de um DMG para APFS externo](skills/migrate-macos-app-data/references/dmg-install.en.md) e o [caso de aceitação anonimizado do Blender](docs/cases/2026-08-08-blender-dmg-external-install.md).

## Instalar e invocar

Clone o repositório em qualquer lugar, depois vinculue o diretório Skill dele ao Codex da seguinte forma.

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

Invoque a habilidade com este prompt.

```text
$migrate-macos-app-data Move this app and its large data to external APFS. Internal free space is nearly zero; use Finder for every handoff, require my explicit authorization, and never empty Trash automatically.
```

A Habilidade começa em leitura somente e pausa em cada portão de revisão real. Nunca copie caminhos de exemplo cegamente; derive todos os caminhos a partir da descoberta em leitura somente ao vivo.

## Adaptador Wuthering Waves

O jogo macOS está restrito ao App Sandbox, portanto um simples symlink não concede, de forma independente, acesso a recursos externos. O iniciador Swift incluído pede ao usuário que autorize o diretório `Resources` externo exato, passa seu escopo de segurança para o jogo e descarta o aviso sobre a pasta inofensiva após que os manipuladores de recursos sejam estabelecidos.

O construtor requer uma saída externa explícita. Seu cache do compilador e diretório temporário permanecem no mesmo volume externo. Um `.app` gerado incorpora caminhos absolutos locais e uma assinatura ad hoc; é ignorado pelo Git e nunca deve ser publicado.

Veja o [caso real de migração entre volumes APFS](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md) para a cadeia de falhas observada, evidências de verificação e estado de rollback.

## Adaptador Docker Desktop

`Docker.raw` é um disco VM esparsa cujo tamanho lógico pode exceder muito a alocação física. Relatórios de auditoria somente de leitura sobre carga lógica, alocação de origem, contagem de arquivos esparsos e arquivos cujos buracos não podem ser classificados de forma confiável. Como o caminho genérico `ditto` aloca buracos, o migrador para de execução antes de continuar e direciona a tarefa para o fluxo de trabalho de localização de imagem de disco suportado pelo Docker Desktop. Ele também fecha com falha quando o sistema de arquivos de origem não consegue fornecer detecção confiável de buracos, em vez de tratar um resultado desconhecido como não esparsa. Siga [Migração de disco VM esparsa do Docker Desktop](skills/migrate-macos-app-data/references/docker-desktop.en.md) para verificações de quietude, verificações de rollback, revisão de alocação e aceitação de leitura/gravação/reinicio de contêineres. SHA-256 negativo nunca produz estado `verified`.

## Validação de desenvolvimento

```bash
python3 -m py_compile \
  skills/migrate-macos-app-data/scripts/migrate_app_data.py \
  skills/migrate-macos-app-data/scripts/inspect_app.py

zsh -n skills/migrate-macos-app-data/scripts/build_wuthering_waves_launcher.sh
python3 -m unittest discover -s tests -v

macos_sdk_path="$(xcrun --sdk macosx --show-sdk-path)"
xcrun swiftc -sdk "$macos_sdk_path" -parse-as-library -typecheck \
  -framework AppKit \
  -framework ApplicationServices \
  skills/migrate-macos-app-data/assets/wuthering-waves-launcher/main.swift
```

A suite de testes coloca cópias de destino, diários, partes, diretórios de build e caches de compilador em um volume RAM APFS externo descartável. Apenas pequenos fixtures de fonte residem no diretório temporário interno, e nenhuma migração em tempo real é tocada. A suite cobre imutabilidade da fonte, comportamento de dry-run, ressurreição da cópia, hash completo, preservação real de xattr/ACL e rejeição de adulteração, hardlinks, symlinks, caminhos de inicializador canônicos, adulteração do destino, transferência do Finder, build/sig do inicializador, verificação de assinatura da cópia de app e ausência de comandos CLI de exclusão de fonte ou superposição de volume interno.

## Layout do repositório

```text
skills/migrate-macos-app-data/
├── SKILL.md
├── agents/openai.yaml
├── assets/wuthering-waves-launcher/main.swift
├── references/                 # paired 中文 / English guides
└── scripts/
    ├── inspect_app.py
    ├── migrate_app_data.py
    └── build_wuthering_waves_launcher.sh
tests/
docs/cases/                    # anonymized real migration records / 匿名化真实迁移记录
REVIEW_CHECKLIST.md
```

## Revisão antes da publicação

Por favor, trabalhe no [REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md). O repositório não deve ser pushado ou publicado até que o proprietário confirme explicitamente a revisão.

## Licença

[MIT](LICENSE)
