<p align="center">
  <a href="./README.md">English</a> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="./README.zh-TW.md">繁體中文</a> &nbsp;·&nbsp; <a href="./README.ja.md">日本語</a> &nbsp;·&nbsp; <a href="./README.ko.md">한국어</a><br>
  <a href="./README.es.md">Español</a> &nbsp;·&nbsp; <strong>Français</strong> &nbsp;·&nbsp; <a href="./README.de.md">Deutsch</a> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <a href="./README.pt-BR.md">Português</a>
</p>

# macOS App & Data Migrator Skill

Skill Codex bilingue permettant d’installer une application macOS depuis un DMG directement sur APFS externe, ou de migrer vers celui-ci un répertoire d’application/données existant, avec une portée précise, lorsque l’espace libre interne est presque épuisé, tout en conservant un point de rollback sans perte vérifiable.

## Accès rapide

[Installer directement depuis un DMG](#installer-directement-depuis-un-dmg) · [Installer et invoquer](#installer-et-invoquer) · [Validation de développement](#validation-du-développement)

## Ce projet résout quoi

Les outils de « mouvement » conventionnels suppriment souvent les fichiers source tout en copiant ou en mettant en état d'attente un archive/duplicata temporaire au niveau interne. Cette compétence utilise cinq verrous explicites :

```text
read-only audit → external-only copy → full source/destination verification → Finder handoff → live acceptance
```

- L’application/données source interne reste en lecture seule pendant la copie et la vérification. Le migrateur ne dispose d’aucun commande Supprimer source, Déplacer source ou Restaurer automatique ; le transfert ultérieur ne se produit qu’à travers Finder.
- Les journaux, les copies partielles, les répertoires de compilation Swift et les caches restent sur le volume externe cible.
- Chaque fichier normal est vérifié par SHA-256 ; la vérification complète compare également l’arbre, les permissions, les ACL, les attributs étendus, les forks de ressources, les symlinks et les hardlinks. Les attributs d’instance macOS listés dans le script sur le racine `.app` (y compris `com.apple.provenance`) sont des métadonnées d’instance et peuvent différer entre source et destination. Pour les descendants d’application, seul un `com.apple.provenance` protégé uniquement à destination est autorisé ; lorsque la source en possède déjà, la source et la destination doivent correspondre exactement. Les migrations de données et tout autre xattr restent strictes.
- Un `.app` reçoit en outre une vérification stricte de la signature profonde du code.
- L’installation directe de DMG valide l’image, la monte en lecture seule avec `diskutil image attach`, envoie l’application source montée via le même copieur, termine la vérification complète avant extraction, et évalue l’emplacement cible externe en appliquant une signature stricte ainsi que la politique système en vigueur.
- Pour un `.app` interne, l’aideur ne révèle que l’élément exact et l’utilisateur le déplace dans la corbeille. Pour un répertoire de données, après autorisation explicite, Codex déplace normalement l’origine exacte dans la corbeille via Finder, sans vider la corbeille ; un `.internal-backup` frère n’est utilisé que lorsque l’utilisateur le préfère explicitement. Avant `link`, fournissez le chemin de récupération exact et l’attestation explicite de transfert via Finder ; l’aideur compare l’image sauvegardée de l’origine, l’inode et le périphérique, de sorte qu’une origine manquante ne puisse pas être confondue avec une suppression permanente.
- Il ne demande jamais le mot de passe administrateur, n’utilise pas `sudo`, ni ne supprime des chemins d’application/données internes depuis Terminal.
- Il ne suppose pas que le symlink traverse un sandbox d’application. Sans un paramètre de localisation natif ou un adaptateur testé, il s’arrête avec la source intacte.

## Ce que signifie « espace libre proche de zéro »

Aucun payload utilisateur ni données temporaires d’outil n’est écrit intentionnellement en interne. Le volume externe nécessite la capacité du jeu de données final plus environ 64 MiB de marge d’espace pour l’outil. La compatibilité avec le chemin d’origine peut nécessiter un minuscule symlink dans le système de fichiers interne.

macOS peut encore écrire de petits journaux, des enregistrements TCC, des marqueurs de sécurité ou des préférences. On ne peut pas honnêtement garantir que les écritures de l’OS à zéro octet soient possibles ; la garantie contraignante est que ce projet ne crée pas de payload de migration, de duplication complète ou de cache de compilation au sein de l’application.

L’application elle-même peut également ré générer des shaders dérivés, des index ou d’autres caches lors d’un lancement réel. Ce ne sont pas des copies de migration, mais elles consomment de l’espace interne réel et doivent être mesurées et divulguées séparément ; un payload de migration uniquement externe ne signifie pas une croissance de temps de fonctionnement nulle.

La migration n’est pas une sauvegarde. Une fois la source interne dans les Déchets supprimée définitivement, la copie externe devient la seule copie fonctionnelle. Ce projet protège la transition contre la perte de données, et non contre une éventuelle panne physique ultérieure du disque externe ; les données importantes nécessitent toujours une sauvegarde indépendante.

## Pourquoi le migratoire ne supprime jamais automatiquement le contenu source

L’identité Byte n’est pas une compatibilité d’application. Après vérification complète, l’application doit encore faire l’objet de tests de lancement réel, de lecture, d’écriture, de quitter, de relancer et d’updater. Le fait de maintenir la source interne au-delà de ce seuil est ce qui rend la protection contre la perte de données et l’exploitation après migration compatibles.

Pour un répertoire de données, après autorisation explicite, Codex déplace normalement la source exacte dans la corbeille via Finder sans vider la corbeille, puis l’outil de soutien crée un lien symbolique. Si l’essai échoue, supprimez le lien dans Finder et choisissez « Remettre en place » pour la source originale. Utilisez le fichier `.internal-backup` frère uniquement lorsque l’utilisateur l’a explicitement préféré ; cette solution de secours restaure le nom original. Aucune des deux voies de récupération ne recopie l’ensemble du jeu de données.

## Composants pris en charge

- Fichiers `.app` macOS directement exécutables à l’intérieur d’un DMG en lecture seule qui n’exigent aucun installateur privilégié
- Fichiers `.app` macOS permettant l’exécution avec external-volume
- Grandes bibliothèques, téléchargements, modèles ou ressources de jeu avec une configuration de localisation native à l’app
- Données d’app non sandboxées avec une intégration de symlink éprouvée
- Données sandboxées avec un adaptateur d’autorisation de dossiers spécialement conçu
- Le lanceur de sécurité Wuthering Waves / 鸣潮 à portée sécurisée au niveau source inclus
- Disques VM spars de Docker Desktop via la relocalisation native à l’app prise en charge par Docker et des limites explicites de garantie de dégradation

La politique par défaut rejette tout `~/Library`, tous les conteneurs, les bases de données en cours d’exécution, les racines de synchronisation, les destinations non APFS, ainsi que les volumes qui ne sont pas explicitement identifiés comme externes.

## Installer directement depuis un DMG

Une application située dans un DMG est une source en lecture seule temporaire, et non un ancien programme interne qui attend d’être supprimé. Le workflow enregistre l’empreinte du DMG et l’identité du volume monté, exécute des tests en mode sec et crée des copies vers APFS externe, puis termine la vérification complète de la source/destination, la validation stricte de la signature du code et l’évaluation des politiques système, tant que l’image reste montée ; macOS 14 ou ultérieur préfère `syspolicy_check distribution`. Comme il n’y a pas d’application interne préexistante, il n’y a pas de transfert de suppression via Finder, et le DMG téléchargé n’est jamais supprimé automatiquement.

Le bundle d’application, la configuration utilisateur et les intégrations après installation sont acceptés séparément : l’application importante peut être hébergée externe, tandis que les préférences, les plugins, l’état de connexion, la configuration MCP ou les ponts ligne de commande restent sous le profil utilisateur. Voir [Installer directement depuis un DMG vers une APFS externe](skills/migrate-macos-app-data/references/dmg-install.en.md) et [l’exemple anonymisé d’acceptation de Blender](docs/cases/2026-08-08-blender-dmg-external-install.md).

## Installer et invoquer

Clonez le répertoire n'importe où, puis reliez son répertoire Skill à Codex comme suit.

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

Utilisez la compétence avec cette invite.

```text
$migrate-macos-app-data Move this app and its large data to external APFS. Internal free space is nearly zero; use Finder for every handoff, require my explicit authorization, and never empty Trash automatically.
```

La compétence commence en lecture seule et s’arrête à chaque porte de revue réelle. Ne copiez jamais les chemins d’exemple à la légère ; dérivez tous les chemins à partir de la découverte en lecture seule en temps réel.

## Adaptateur Wuthering Waves

Le jeu macOS est limité par App Sandbox ; un simple symlink ne donne donc pas de manière indépendante accès aux ressources externes. Le lanceur Swift inclus demande à l’utilisateur d’autoriser le répertoire `Resources` externe exact, transmet son périmètre de sécurité au jeu, et supprime l’avertissement concernant le dossier inoffensif après que les gestionnaires de ressources ont été établis.

Le constructeur requiert une sortie externe explicite. Son cache de compilateur et son répertoire temporaire restent sur ce même volume externe. Un fichier `.app` généré intègre des chemins absolus locaux et une signature ad hoc ; il est ignoré par Git et ne doit jamais être publié.

Voir le [cas réel de migration croisée APFS](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md) pour la chaîne de défaillance observée, les preuves de vérification et l'état de rollback.

## Adaptateur Docker Desktop

`Docker.raw` est un disque VM éparsé dont la taille logique peut largement dépasser l’allocation physique. Les rapports d’audit en lecture seule contiennent la charge logique, l’allocation source, le nombre de fichiers épars et les fichiers dont les trous ne peuvent pas être classés de manière fiable. Comme le chemin générique `ditto` alloue des trous, le migrateur s’arrête avant l’exécution et dirige la tâche vers le flux de travail de l’emplacement d’image de disque pris en charge par Docker Desktop. Il échoue également en cas de blocage lorsque le système de fichiers source ne peut pas fournir une détection fiable des trous, plutôt que de traiter un résultat inconnu comme non épars. Suivez [la migration éparsée de disque VM par Docker Desktop](skills/migrate-macos-app-data/references/docker-desktop.en.md) pour les vérifications de stabilité, les vérifications de rollback, l’examen de l’allocation et l’acceptation des lectures/écritures/redémarrages de conteneurs. Un rejet de SHA-256 ne produit jamais l’état `verified`.

## Validation du développement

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

L’ensemble de tests place les copies de destination, les journaux, les partials, les répertoires de build et les caches du compilateur sur un volume RAM APFS externe jetable. Seuls de petits fixtures de source se trouvent dans le répertoire temporaire interne, et aucune migration en cours n’est touchée. L’ensemble couvre l’immutabilité du source, le comportement en mode dry-run, la reprise de copie, le hachage complet, la préservation réelle de xattr/ACL et le rejet des modifications, les hardlinks, les symlinks, les chemins de lancement canoniques, les manipulations de la destination, le transfert par Finder, le build/signature du lancement, la vérification de la signature de copie d’application, ainsi que l’absence de commandes CLI de suppression de source ou de surrèglement du volume interne.

## Agencement du référentiel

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

## Revue avant publication

Veuillez travailler sur [REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md). Le répertoire ne doit pas être pushé ni publié tant que le propriétaire n’a pas confirmé explicitement l’examen.

## Licence

[MIT](LICENSE)
