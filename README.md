<p align="center">
  <strong>English</strong> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="./README.zh-TW.md">繁體中文</a> &nbsp;·&nbsp; <a href="./README.ja.md">日本語</a> &nbsp;·&nbsp; <a href="./README.ko.md">한국어</a><br>
  <a href="./README.es.md">Español</a> &nbsp;·&nbsp; <a href="./README.fr.md">Français</a> &nbsp;·&nbsp; <a href="./README.de.md">Deutsch</a> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <a href="./README.pt-BR.md">Português</a>
</p>

# macOS App & Data Migrator Skill

A bilingual Codex Skill for installing a macOS app from a DMG directly onto external APFS, or migrating one precisely scoped existing app/app-data directory there when internal free space is nearly exhausted, while retaining a verifiable lossless rollback point.

## English documentation

[Install directly from a DMG](#install-directly-from-a-dmg) · [Install and invoke](#install-and-invoke) · [Development validation](#development-validation)

## What this project solves

Conventional “move” tools often delete source files while copying or stage an archive/temporary duplicate internally. This Skill uses five explicit gates:

```text
read-only audit → external-only copy → full source/destination verification → Finder handoff → live acceptance
```

- The internal source app/data remains read-only during copy and verification. The migrator has no source-delete, source-move, or automatic-restore command; the later handoff occurs only through Finder.
- Journals, partial copies, Swift build directories, and caches stay on the target external volume.
- Every regular file is SHA-256 checked; full verification also compares the tree, permissions, ACLs, extended attributes, resource forks, symlinks, and hardlinks. Script-listed macOS instance attributes on the `.app` root (including `com.apple.provenance`) are instance metadata and may differ between source and destination. For app descendants, only a destination-only protected `com.apple.provenance` is allowed; when the source already has it, source and destination must match exactly. Data migrations and every other xattr remain strict.
- An `.app` additionally receives strict deep code-signature verification.
- A direct DMG install validates the image, mounts it read-only with `diskutil image attach`, sends the mounted source app through the same copier, completes full verification before eject, and assesses the external target with strict signing plus current system policy.
- For an internal `.app`, the helper only reveals the exact item and the user moves it to Trash. For a data directory, after explicit authorization Codex normally moves the exact source to Trash through Finder without emptying Trash; a sibling `.internal-backup` is used only when the user explicitly prefers it. Before `link`, provide the exact recovery path and the explicit Finder-handoff attestation; the helper compares the saved source snapshot, inode, and device so a missing source cannot be mistaken for permanent deletion.
- It never requests an administrator password, uses `sudo`, or deletes internal app/data paths from Terminal.
- It does not assume a symlink crosses an app sandbox. Without a native location setting or tested adapter, it stops with the source intact.

## What “near-zero free space” means

No user payload or tool temporary data is intentionally written internally. The external volume needs the final dataset capacity plus roughly 64 MiB of tool headroom. Original-path compatibility may require one tiny symlink on the internal filesystem.

macOS may still write small logs, TCC records, security bookmarks, or preferences. Literal zero-byte OS writes cannot honestly be guaranteed; the enforceable guarantee is that this project creates no migration payload, full duplicate, or build cache internally.

The app itself may also regenerate derived shaders, indexes, or other caches during a real launch. These are not migration copies, but they consume real internal space and must be measured and disclosed separately; external-only migration payload does not mean zero runtime growth.

Migration is not backup. After the internal source in Trash is permanently deleted, the external copy becomes the sole working copy. This project protects the transition from data loss, not a later physical failure of the external disk; important data still needs an independent backup.

## Why the migrator never deletes source content automatically

Byte identity is not application compatibility. After full verification, the app still needs real launch, read, write, quit, relaunch, and updater testing. Keeping the internal source through that gate is what makes data-loss protection and post-migration operation compatible.

For a data directory, after explicit authorization Codex normally moves the exact source to Trash through Finder without emptying Trash, and the helper then creates a symlink. If testing fails, remove the link in Finder and choose Put Back for the original source. Use a sibling `.internal-backup` only when the user explicitly prefers it; that fallback restores the original name. Neither recovery path recopies the full dataset.

## Supported components

- Directly runnable macOS `.app` bundles inside a read-only DMG that require no privileged installer
- macOS `.app` bundles that permit external-volume execution
- Large libraries, downloads, models, or game resources with an app-native location setting
- Non-sandboxed app data with a proven symlink integration
- Sandboxed data with a purpose-built folder-authorization adapter
- The included source-level Wuthering Waves / 鸣潮 security-scoped launcher
- Docker Desktop sparse VM disks through Docker's supported app-native relocation and explicit degraded-assurance boundaries

The default policy rejects all of `~/Library`, whole containers, live databases, sync roots, non-APFS destinations, and volumes that are not explicitly identified as external.

## Install directly from a DMG

An app inside a DMG is a transient read-only source, not an old internal program awaiting removal. The workflow records the DMG fingerprint and mounted-volume identity, dry-runs and copies to external APFS, and finishes full source/destination verification, strict code-signature validation, and system-policy assessment while the image remains mounted; macOS 14 or later prefers `syspolicy_check distribution`. With no pre-existing internal app, there is no Finder removal handoff and the downloaded DMG is never deleted automatically.

The app bundle, user configuration, and post-install integrations are accepted separately: the large app may live externally while preferences, plugins, login state, MCP configuration, or command-line bridges remain under the user profile. See [Install directly from a DMG to external APFS](skills/migrate-macos-app-data/references/dmg-install.en.md) and the [anonymized Blender acceptance case](docs/cases/2026-08-08-blender-dmg-external-install.md).

## Install and invoke

Clone the repository anywhere, then link its Skill directory into Codex as follows.

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

Invoke the skill with this prompt.

```text
$migrate-macos-app-data Move this app and its large data to external APFS. Internal free space is nearly zero; use Finder for every handoff, require my explicit authorization, and never empty Trash automatically.
```

The Skill begins read-only and pauses at every real review gate. Never copy example paths blindly; derive all paths from live read-only discovery.

## Wuthering Waves adapter

The macOS game is App Sandbox constrained, so a plain symlink does not independently grant external-resource access. The included Swift launcher asks the user to authorize the exact external `Resources` directory, passes its security scope to the game, and dismisses the harmless folder warning after resource handles are established.

The builder requires an explicit external output. Its compiler cache and temporary directory stay on that same external volume. A generated `.app` embeds local absolute paths and an ad-hoc signature, is ignored by Git, and must never be published.

See the [real APFS cross-volume migration case](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md) for the observed failure chain, verification evidence, and rollback state.

## Docker Desktop adapter

`Docker.raw` is a sparse VM disk whose logical size can greatly exceed physical allocation. Read-only audit reports logical payload, source allocation, sparse-file count, and files whose holes cannot be classified reliably. Because the generic `ditto` path allocates holes, the migrator stops before execution and routes the task to Docker Desktop's supported Disk image location workflow. It also fails closed when the source filesystem cannot provide reliable hole detection, rather than treating an unknown result as non-sparse. Follow [Docker Desktop sparse VM-disk migration](skills/migrate-macos-app-data/references/docker-desktop.en.md) for quiescence, rollback checks, allocation review, and container read/write/restart acceptance. Declining SHA-256 never produces `verified` state.

## Development validation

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

 The test suite puts destination copies, journals, partials, build directories, and compiler caches on a disposable external APFS RAM volume. Only small source fixtures live in the internal temporary directory, and no live migration is touched. The suite covers source immutability, dry-run behavior, copy resume, full hashing, real xattr/ACL preservation and tamper rejection, hardlinks, symlinks, canonical launcher paths, destination tampering, Finder handoff, launcher build/signing, app-copy signature verification, and the absence of source-deletion or internal-volume-override CLI commands.

## Repository layout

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

## Review before publication

Please work through [REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md). The repository should not be pushed or published until the owner explicitly confirms the review.

## 中文说明

[完整中文指南](./README.zh-CN.md) · [从 DMG 直接安装](./README.zh-CN.md#从-dmg-直接安装)

迁移数据目录时，默认在用户明确授权后由 Codex 通过访达将核对过的源目录移到废纸篓，不清空废纸篓。若验证失败，先移除软链接，再从废纸篓放回原目录。

## License

[MIT](LICENSE)
