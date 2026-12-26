<p align="center">
  <a href="./README.md">English</a> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <strong>繁體中文</strong> &nbsp;·&nbsp; <a href="./README.ja.md">日本語</a> &nbsp;·&nbsp; <a href="./README.ko.md">한국어</a><br>
  <a href="./README.es.md">Español</a> &nbsp;·&nbsp; <a href="./README.fr.md">Français</a> &nbsp;·&nbsp; <a href="./README.de.md">Deutsch</a> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <a href="./README.pt-BR.md">Português</a>
</p>

# macOS App & Data Migrator Skill

一箇中英雙語的 Codex Skill，用於在內建盤幾乎沒有可用空間時，把 DMG 中的 macOS 程式直接安裝到外接 APFS，或把一個明確的已有程式/資料目錄遷移到外接 APFS，同時保留可驗證的無損回退點。

## 這個專案解決什麼

傳統“移動”指令碼往往會邊複製邊刪除原始檔，或者先在內建盤生成壓縮包/臨時副本。這個 Skill 使用更嚴格的五段式流程：

```text
只读审计 → 只向外接盘复制 → 源与目标完整校验 → 访达手动交接 → 真实运行验收
```

- 複製與校驗階段把內建源程式和源資料視為只讀；遷移器沒有源刪除、源移動或自動恢復命令，後續交接只透過訪達完成。
- 遷移日誌、臨時副本、Swift 構建目錄和快取全部位於目標外接盤。
- 每個普通檔案都做 SHA-256，完整校驗還比較目錄樹、許可權、ACL、擴充套件屬性、resource fork、軟連結和硬連結。`.app` 根目錄上指令碼明確列出的 macOS 例項屬性（包括 `com.apple.provenance`）屬於例項後設資料，允許源目標不同；應用包內部條目只允許目標端新增的受保護 `com.apple.provenance`，若源端已有則源目標必須完全一致。普通資料與其他所有 xattr 仍嚴格比較。
- `.app` 額外執行嚴格深層程式碼簽名校驗。
- DMG 直裝先校驗映象並用 `diskutil image attach` 只讀掛載，把掛載源 `.app` 交給同一個複製器；彈出前完成完整校驗，並對外接目標執行嚴格簽名與當前系統策略評估。
- 刪除內建 `.app` 時，工具只在訪達中定位並由使用者親自移到廢紙簍。資料目錄預設在使用者明確授權後，由 Codex 透過訪達移到廢紙簍但不清空；使用者明確偏好時才改用同級 `.internal-backup`。建立原路徑軟連結前，必須提供準確的 Finder 恢復路徑並由工具用源快照、inode 和裝置號證明回滾副本仍是原目錄。
- 不請求管理員密碼、不使用 `sudo`，不用終端命令刪除內建程式或資料。
- 對沙盒程式不假設軟連結可用；沒有原生位置設定或已驗證轉接工具時停止並保留原始檔。

## 接近 0 空間的含義

遷移不會把使用者負載或工具臨時檔案寫入內建盤。目標外接盤必須有完整最終容量和約 64 MiB 工具餘量。若程式資料需要保留原路徑，最終會建立一個只佔極少後設資料的軟連結。

macOS 自己仍可能寫少量日誌、TCC 許可權記錄、安全書籤或偏好設定，因此“作業系統絕對 0 位元組寫入”無法誠實保證；本專案保證的是不主動在內建盤建立遷移負載、完整副本或構建快取。

程式自身也可能在真實啟動時重新生成著色器、索引等派生快取。它們不是遷移副本，但會真實佔用內建空間；釋出前和每次遷移驗收都應單獨測量並披露，不能把“遷移負載外接”等同於“程式執行時零增長”。

遷移不是備份：在訪達中永久刪除廢紙簍裡的內建源後，外接副本會成為唯一工作副本。本專案能防止遷移流程丟失資料，不能防止之後的外接盤物理損壞；重要資料仍應有獨立備份。

## 為什麼遷移器不會自動刪除原始檔

資料一致不等於程式相容。完整校驗透過後，仍需真實測試啟動、讀取、寫入、退出、重啟和更新器。保留內建原始檔直到行為測試完成，才可能同時滿足“資料無丟失”和“遷移後正常執行”。

對於資料目錄，預設在使用者明確授權後由 Codex 透過訪達把準確源目錄移到廢紙簍但不清空，再由遷移器建立軟連結；測試失敗時，先在訪達中移除連結，再對廢紙簍中的源執行“放回原處”。只有使用者明確偏好同級備份時，才把源改名為 `.internal-backup` 並在失敗時恢復原名。兩種回滾都無需重新複製整份資料。

## 支援的元件

- 只讀 DMG 中無需特權安裝、可直接執行的 macOS `.app`
- 可直接從外接宗卷執行的 macOS `.app`
- 程式原生支援指定位置的媒體庫、下載、模型、遊戲資源等大型目錄
- 已實測支援軟連結的非沙盒程式資料
- 有專用資料夾授權轉接工具的沙盒程式
- 鳴潮 / Wuthering Waves 的原始碼級安全作用域啟動器
- Docker Desktop 稀疏虛擬磁碟的官方原生位置遷移與降級證明邊界

預設拒絕整個 `~/Library`、整個容器、活動資料庫、同步根目錄、非 APFS 目標以及未明確識別為外接的目標宗卷。

## 從 DMG 直接安裝

DMG 中的 `.app` 是臨時只讀源，不是等待刪除的內建舊程式。流程會記錄 DMG 指紋和掛載身份，先預演並複製到外接 APFS，再在映象仍掛載時完成源目標全量校驗、嚴格程式碼簽名和系統策略檢查；macOS 14 及以上優先 `syspolicy_check distribution`。沒有既有內建 `.app` 時不執行 Finder 刪除交接，下載的 DMG 也不會自動刪除。

程式包、使用者配置和後續整合分別驗收：大型 `.app` 可以在外接盤，偏好、外掛、登入狀態或 MCP/命令列配置仍可能留在使用者目錄。詳見[從 DMG 直接安裝到外接 APFS](skills/migrate-macos-app-data/references/dmg-install.zh-CN.md)及[匿名化 Blender 驗收案例](docs/cases/2026-08-08-blender-dmg-external-install.md)。

## 安裝與使用

將倉庫克隆到任意位置，然後把 Skill 目錄連結到 Codex：

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

在 Codex 中呼叫：

```text
$migrate-macos-app-data 帮我把这个程序及其大型数据迁移到外接 APFS；内置盘接近 0 空间，所有交接都使用访达、必须先取得我的明确授权，并且绝不自动清空废纸篓。
```

Skill 會先只讀審計，再逐步停在每個真實審查門檻。不要從 README 中複製示例路徑直接執行；所有路徑都必須來自當前機器的只讀發現。

## 鳴潮轉接工具

鳴潮 macOS 版受 App Sandbox 約束，普通軟連結無法單獨授予遊戲訪問外接資源的許可權。倉庫包含一個從 Swift 原始碼構建的小型啟動器：使用者透過系統資料夾選擇器授權外接 `Resources`，啟動器把安全作用域交給遊戲，並在資源控制代碼建立後關閉無害提示。

構建必須顯式指定外接輸出路徑；編譯快取和臨時目錄同樣位於該外接宗卷。生成的 `.app` 含本機絕對路徑和 ad-hoc 簽名，已被忽略，不能提交到 GitHub。

真實 APFS 跨宗卷遷移的故障鏈、校驗證據與回滾狀態見[鳴潮 APFS 跨宗卷遷移驗收記錄](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md)。

## Docker Desktop 轉接工具

`Docker.raw` 是邏輯大小可遠大於實際分配的稀疏虛擬磁碟。只讀審計會同時報告邏輯資料、源端實際分配、稀疏檔案數和無法可靠檢測空洞的檔案數；通用 `ditto` 複製會展開空洞，因此遷移器在執行前安全停止。底層檔案系統不支援可靠空洞檢測時也會失敗關閉，不把未知結果當作非稀疏檔案。請改用 Docker Desktop 官方 Disk image location 流程，並按 [Docker Desktop 稀疏虛擬磁碟說明](skills/migrate-macos-app-data/references/docker-desktop.zh-CN.md) 完成停機、回滾核對、實際分配和容器讀寫/重啟驗收。跳過 SHA-256 不能獲得 `verified` 狀態。

## 開發驗證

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

測試使用一次性的外接 APFS RAM 宗卷承載目標副本、遷移日誌、partial、構建目錄和編譯快取；內建臨時目錄中只有很小的測試源夾具，並且不會接觸當前真實遷移結果。測試覆蓋真實 xattr/ACL 複製與篡改拒絕、軟連結祖先路徑拒絕、訪達廢紙簍/同級備份交接和目標檔案損壞；生產遷移器本身不提供刪除原始檔的命令或內部宗卷繞過引數。

## 倉庫結構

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

## 發布前審查

請逐項核對 [REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md)。在所有者明確確認審查結果前，請勿推送或釋出。

## 許可

[MIT](LICENSE)
