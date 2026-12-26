<p align="center">
  <a href="./README.md">English</a> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="./README.zh-TW.md">繁體中文</a> &nbsp;·&nbsp; <strong>日本語</strong> &nbsp;·&nbsp; <a href="./README.ko.md">한국어</a><br>
  <a href="./README.es.md">Español</a> &nbsp;·&nbsp; <a href="./README.fr.md">Français</a> &nbsp;·&nbsp; <a href="./README.de.md">Deutsch</a> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <a href="./README.pt-BR.md">Português</a>
</p>

# macOS App & Data Migrator Skill

DMGからmacOSアプリを外部のAPFS上に直接インストールするための二言語対応Codexスキル、または内部の空き容量がほぼ尽きかけている際に、正確に範囲指定された既存のアプリ／アプリデータディレクトリをそこへ移行するためのスキルであり、検証可能なロスレスロールバックポイントを保持する。

## このプロジェクトが解決する問題

従来の「移動」ツールは、内部でアーカイブ／一時的な複製をコピーまたはステージングする際に、しばしばソースファイルを削除します。このスキルは5つの明示的なゲートを使用します：

```text
read-only audit → external-only copy → full source/destination verification → Finder handoff → live acceptance
```

- コピーおよび検証中は、内部ソースアプリ/データは読み取り専用のままです。移行ツールにはソース削除、ソース移動、自動復元のコマンドはありません。後者のハンドオフはFinder経由でのみ行われます。
- ジャーナル、部分コピー、Swiftビルドディレクトリ、キャッシュはターゲットの外部ボリューム上に保持されます。
- すべての通常ファイルはSHA-256で検証され、完全検証ではツリー、権限、ACL、拡張属性、リソースフォーク、シンボリックリンク、ハードリンクも比較される。`.app`ルート上のスクリプトでリストされたmacOSインスタンス属性（`com.apple.provenance`を含む）はインスタンスメタデータであり、ソースと宛先で異なる場合がある。アプリの子孫については、宛先専用の保護された`com.apple.provenance`のみが許可され、ソースにすでにそれがある場合、ソースと宛先は完全に一致しなければならない。データ移行およびその他のxattrはすべて厳格に適用される。
- `.app`はさらに厳格な深いコード署名検証を受ける。
- 直接のDMGインストールはイメージを検証し、`diskutil image attach`で読み取り専用にマウントし、マウントされたソースアプリを同じコピー機を通じて送り、取り出し前に完全な検証を完了し、厳格な署名に加えて現在のシステムポリシーを用いて外部ターゲットを評価する。
- 内部の`.app`について、ヘルパーは正確な項目のみを表示し、ユーザーはその項目をゴミ箱に移動する。データディレクトリについては、明示的な承認後、Codexは通常、Finder経由で正確なソースをゴミ箱を空にせずにゴミ箱に移動する。兄弟の`.internal-backup`は、ユーザーが明示的にそれを好む場合にのみ使用される。`link`の前に、正確な復元パスと明示的なFinderハンドオフ証明を提供する。ヘルパーは保存されたソースのスナップショット、inode、デバイスを比較するため、欠落したソースが恒久的な削除と誤認されることはない。
- それは管理者パスワードを一切要求せず、`sudo`を使用せず、Terminalから内部アプリ/データパスを削除しない。
- シンポリックリンクがアプリサンドボックスを横切ることを前提としていない。ネイティブの場所設定やテスト済みのアダプターがない場合、ソースはそのまま維持されたまま停止する。

## 「空き容量がほぼゼロ」とはどういう意味か

ユーザーパレットやツールの一時データは、意図的に内部に書き込まれることはありません。外部ボリュームには、最終的なデータセット容量に加えて、約64 MiBのツール余裕容量が必要です。元パス互換性には、内部ファイルシステム上に小さなシンポリックリンクが必要となる場合があります。

macOSは依然として小さなログ、TCCレコード、セキュリティブックマーク、または設定を書き込む可能性がある。文字通りゼロバイトのOS書き込みは誠実に保証することはできない。実行可能な保証は、このプロジェクトが内部で移行ペイロード、完全な重複コピー、またはビルドキャッシュを一切生成しないということである。

アプリ自体は、実際の起動中に派生シェーダー、インデックス、その他のキャッシュを再生成する場合もある。これらは移行コピーではないが、実際の内部領域を消費するため、別途測定・開示する必要がある。外部のみの移行ペイロードであるからといって、実行時の増加がゼロになるわけではない。

移行はバックアップではない。ゴミ箱内の内部ソースが恒久的に削除されると、外部コピーが唯一の作業コピーとなる。このプロジェクトは、データ損失からの移行を保護するものであり、外部ディスクの後日の物理的故障を保護するものではない。重要データには依然として独立したバックアップが必要である。

## なぜ移行ツールはソースコンテンツを自動的に削除しないのか

Byte IDはアプリケーション互換性ではありません。完全な検証後でも、アプリは依然として実際の起動、読み込み、書き込み、終了、再起動、アップデーターのテストが必要です。その段階を通過した内部ソースを維持することが、データ損失保護と移行後の運用を互換性のあるものにする要因です。

データディレクトリについて、明示的な承認後、Codexは通常、Finder経由で正確なソースをゴミ箱に移動し、ゴミ箱を空にすることはない。その後、ヘルパーはシンボリックリンクを作成する。テストに失敗した場合は、Finder内のリンクを削除し、元のソースに対して「戻す」を選択する。親ディレクトリの`.internal-backup`を使用するのは、ユーザーが明示的にそれを好む場合のみである。その代替手段では元の名前が復元される。どちらの復旧経路も完全なデータセットをコピーするものではない。

## サポート対象コンポーネント

- 特権インストーラーを必要としない、読み取り専用DMG内で直接実行可能なmacOS `.app`バンドル
- 外部ボリューム実行を可能にするmacOS `.app`バンドル
- アプリネイティブの場所設定を備えた、大規模なライブラリ、ダウンロード、モデル、またはゲームリソース
- 実証済みのシンブリント統合を備えた、サンドボックス化されていないアプリデータ
- 専用設計のフォルダー認可アダプターを備えたサンドボックス化データ
- 付属のソースレベルのWuthering Waves / 鸣潮セキュリティスコープランチャー
- Dockerのサポート対象のアプリネイティブ再配置および明示的な劣化保証境界を通じたDocker DesktopスパースVMディスク

デフォルトポリシーは、`~/Library`全体、コンテナ全体、ライブデータベース、同期ルート、APFS以外のデスティネーション、および明示的に外部として識別されていないボリュームをすべて拒否する。

## DMGから直接インストール

DMG内のアプリは一時的な読み取り専用ソースであり、削除を待つ古い内部プログラムではない。ワークフローはDMGの指紋とマウントされたボリュームの識別情報を記録し、乾式実行および外部APFSへのコピーを行い、イメージがマウントされた状態のまま、完全なソース/宛先検証、厳格なコード署名検証、システムポリシー評価を完了する。macOS 14以降では`syspolicy_check distribution`が好まれる。既存の内部アプリが存在しないため、Finderによる削除移行処理はなく、ダウンロードしたDMGは自動的に削除されることは決してない。

アプリバンドル、ユーザー設定、インストール後の統合は別々に受け入れられる：大きなアプリは外部に存在してもよく、プリファレンス、プラグイン、ログイン状態、MCP設定、コマンドラインブリッジはユーザープロファイル内に残る。[DMGから直接外部APFSにインストールする方法](skills/migrate-macos-app-data/references/dmg-install.en.md)および[匿名化されたBlender受け入れ事例](docs/cases/2026-08-08-blender-dmg-external-install.md)を参照。

## インストールして呼び出す

リポジトリをどこでもクローンし、そのスキルディレクトリを Codex に次のようにリンクしてください。

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

それを呼び出すには：

```text
$migrate-macos-app-data Move this app and its large data to external APFS. Internal free space is nearly zero; use Finder for every handoff, require my explicit authorization, and never empty Trash automatically.
```

このスキルは読み取り専用状態から始まり、すべての実際のレビューゲートで一時停止する。例のパスを盲目的にコピーしてはならない。すべてのパスはライブの読み取り専用発見から導き出すべきである。

## 鳴潮（Wuthering Waves）用アダプター

macOSゲームはApp Sandboxに制約されているため、単なるシンボリックリンクでは外部リソースへのアクセス権を独立して付与することはできない。付属のSwiftランチャーはユーザーに正確な外部`Resources`ディレクトリの承認を求め、そのセキュリティ範囲をゲームに渡し、リソースハンドルが確立された後、無害なフォルダーの警告を閉じる。

ビルダーには明示的な外部出力が必要です。そのコンパイラキャッシュと一時ディレクトリは、同じ外部ボリューム上に保持されます。生成された`.app`ファイルはローカルの絶対パスと一時的な署名を埋め込んでおり、Gitによって無視され、決して公開してはなりません。

観測された失敗チェーン、検証証拠、ロールバック状態については、[実際の APFSクロスボリューム移行事例](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md)を参照してください。

## Docker Desktopアダプター

`Docker.raw`はスパースVMディスクであり、論理サイズは物理割り当てを大きく上回ることがある。読み取り専用の監査レポートの論理ペイロード、ソース割り当て、スパースファイル数、および穴を確実に分類できないファイルについて。汎用の`ditto`パスが穴を割り当てるため、マイグレーターは実行前に停止し、タスクをDocker DesktopがサポートするDiskイメージ場所ワークフローにルーティングする。また、ソースファイルシステムが確実な穴検出を提供できない場合は、未知の結果を非スパースと扱うのではなく、失敗閉鎖する。静穏化、ロールバックチェック、割り当てレビュー、コンテナの読み取り/書き込み/再起動承認については[Docker DesktopスパースVMディスク移行](skills/migrate-macos-app-data/references/docker-desktop.en.md)を参照。SHA-256の拒否は`verified`状態を生成することは決してない。

## 開発時の検証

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

テストスイートでは、宛先コピー、ジャーナル、パーフェクツ、ビルドディレクトリ、コンパイラキャッシュを使い捨ての外部APFS RAMボリュームに配置する。内部一時ディレクトリには小規模なソースフィッティングのみが存在し、ライブマイグレーションは一切触れられない。このスイートはソースの不変性、ドライラン動作、コピーの再開、完全ハッシュ化、実際のxattr/ACLの保持と改ざん拒否、ハードリンク、シンボリックリンク、正規化されたランチャパス、宛先の改ざん、Finderのハンドオフ、ランチャーのビルド/署名、アプリコピーの署名検証、およびソース削除や内部ボリュームオーバーライドのCLIコマンドの不存在をカバーする。

## リポジトリレイアウト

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

## 公開前レビュー

[REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md)を確認してください。所有者がレビューを明確に確認するまで、リポジトリはプッシュしたり公開したりしてはなりません。

## ライセンス

[MIT](LICENSE)
