<p align="center">
  <a href="./README.md">English</a> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="./README.zh-TW.md">繁體中文</a> &nbsp;·&nbsp; <a href="./README.ja.md">日本語</a> &nbsp;·&nbsp; <strong>한국어</strong><br>
  <a href="./README.es.md">Español</a> &nbsp;·&nbsp; <a href="./README.fr.md">Français</a> &nbsp;·&nbsp; <a href="./README.de.md">Deutsch</a> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <a href="./README.pt-BR.md">Português</a>
</p>

# macOS App & Data Migrator Skill

DMG에서 macOS 앱을 외부 APFS에 직접 설치하거나, 내부 여유 공간이 거의 고갈될 때 정확히 범위가 정해진 기존 앱/앱 데이터 디렉터리를 그곳으로 이전할 때 사용하는 이중 언어 코덱스 스킬로, 검증 가능한 무손실 롤백 지점을 유지합니다.

## 이 프로젝트가 해결하는 문제

일반적인 "이동" 도구는 아카이브/임시 복사본을 복사하거나 내부적으로 스테이지화할 때 자주 소스 파일을 삭제합니다. 이 기술은 다섯 개의 명시적인 게이트를 사용합니다:

```text
read-only audit → external-only copy → full source/destination verification → Finder handoff → live acceptance
```

- 복사 및 검증 중 내부 소스 앱/데이터는 읽기 전용 상태로 유지됩니다. 마이그레이터에는 소스 삭제, 소스 이동 또는 자동 복원 명령이 없으며, 이후 전환은 Finder를 통해서만 이루어집니다.
- 저널, 부분 복사본, Swift 빌드 디렉터리 및 캐시는 대상 외부 볼륨에 그대로 유지됩니다.
- 모든 정규 파일은 SHA-256 검사를 받으며, 전체 검증에서는 트리, 권한, ACL, 확장 속성, 리소스 포크, 심볼링크, 하드링크도 비교합니다. `.app` 루트의 스크립트에 나열된 macOS 인스턴스 속성(`com.apple.provenance` 포함)은 인스턴스 메타데이터이며 소스와 대상 간에 다를 수 있습니다. 앱 후손의 경우, 대상 전용으로 보호된 `com.apple.provenance`만 허용되며, 소스에 이미 이 속성이 있는 경우 소스와 대상은 정확히 일치해야 합니다. 데이터 마이그레이션 및 기타 모든 xattr은 엄격하게 적용됩니다.
- `.app`은 추가로 엄격한 깊은 코드 서명 검증을 받습니다.
- 직접 DMG 설치는 이미지를 검증하고 `diskutil image attach`로 읽기 전용으로 마운트한 뒤, 마운트된 소스 앱을 동일한 복사기를 통해 전송하고, 제거 전에 완전한 검증을 완료하며, 엄격한 서명과 현재 시스템 정책을 적용해 외부 대상을 평가한다.
- 내부 `.app`의 경우 도우미는 정확한 항목만 표시하고 사용자는 그 항목을 휴지통으로 이동시킵니다. 데이터 디렉터리의 경우 명시적 권한 부여 후 Codex는 일반적으로 Finder를 통해 정확한 소스를 휴지통으로 이동시키지만 휴지통을 비우지는 않습니다. 자매 `.internal-backup`는 사용자가 명시적으로 선호할 때만 사용됩니다. `link` 이전에 정확한 복구 경로와 명시적인 Finder 전달 인증을 제공해야 합니다. 도우미는 저장된 소스 스냅샷, inode, 장치를 비교하므로 누락된 소스가 영구 삭제로 오인되지 않도록 합니다.
- 이는 관리자 비밀번호를 요청하지도 않고 `sudo`를 사용하지도 않으며 터미널에서 내부 앱/데이터 경로를 삭제하지 않습니다.
- 이는 심링크가 앱 사바нд를 통과한다는 전제를 하지 않습니다. 네이티브 위치 설정이나 테스트된 어댑터가 없으면, 소스는 그대로 유지된 채 작동을 멈춥니다.

## "남은 공간이 거의 없는 상태"이란 무엇인가

사용자 페이로드나 도구 임시 데이터는 내부에서 의도적으로 기록되지 않습니다. 외부 볼륨에는 최종 데이터셋 용량에 더해 약 64 MiB의 도구 여유 공간이 필요합니다. 원본 경로 호환성은 내부 파일 시스템에 작은 심링크 하나가 필요할 수 있습니다.

macOS는 여전히 작은 로그, TCC 기록, 보안 북마크 또는 설정을 기록할 수 있습니다. 실제로 0바이트 기록은 정직하게 보장할 수 없으며, 보장 가능한 조건은 이 프로젝트가 내부적으로 이동 데이터 payload, 완전한 중복본 또는 빌드 캐시를 생성하지 않는다는 것입니다.

앱 자체는 실제 실행 중에 파생 셰이더, 인덱스 또는 기타 캐시를 재생성할 수도 있습니다. 이들은 마이그레이션 복사본이 아니지만 실제 내부 공간을 소비하며 별도로 측정하고 공개해야 합니다. 외부 전용 마이그레이션 페이로드가 런타임 성장이 0이라는 것을 의미하지는 않습니다.

마이그레이션은 백업이 아닙니다. Trash 내부 소스가 영구적으로 삭제된 후, 외부 복사본이 유일한 작동 가능한 복사본이 됩니다. 이 프로젝트는 외부 디스크의 이후 물리적 고장이 아니라 데이터 손실로부터의 전환을 보호합니다; 중요한 데이터는 여전히 별도의 백업이 필요합니다.

## 마이그레이션 도구가 원본을 자동으로 삭제하지 않는 이유

바이트 단위로 내용이 일치해도 앱 호환성이 보장되지는 않습니다. 완전한 검증 후에도 앱은 여전히 실제 실행, 읽기, 쓰기, 종료, 재실행, 업데이터 테스트가 필요합니다. 그 검증 단계를 통과한 내부 소스를 유지하는 것이 데이터 손실 방지와 이주 후 운영이 호환되는 이유입니다.

데이터 디렉터리의 경우, 명시적 권한 부여 후 Codex는 일반적으로 Finder를 통해 정확한 소스를 Trash로 이동시키되 Trash를 비우지는 않으며, 그 후 도우미는 심볼링크를 생성합니다. 테스트가 실패하면 Finder의 링크를 제거하고 원본 소스에 대해 Put Back을 선택하십시오. 사용자가 명시적으로 선호하는 경우에만 자매 파일인 `.internal-backup`를 사용하십시오. 그 대체 경로는 원래 이름을 복원합니다. 두 복구 경로 모두 전체 데이터 세트를 다시 복사하지 않습니다.

## 지원되는 구성 요소

- 프리패스 설치 프로그램이 필요한 읽기 전용 DMG 내에서 직접 실행 가능한 macOS `.app` 번들
- 외부 볼륨 실행을 허용하는 macOS `.app` 번들
- 앱 네이티브 위치 설정을 갖춘 대규모 라이브러리, 다운로드, 모델 또는 게임 리소스
- 검증된 심링크 통합을 갖춘 샌드박스화되지 않은 앱 데이터
- 목적에 맞게 구축된 폴더 권한 부여 어댑터를 갖춘 샌드박스화된 데이터
- 포함된 소스 수준의 Wuthering Waves / 鸣潮 보안 범위 지정 런처
- Docker의 지원되는 앱 네이티브 재배치 및 명시적인 약화 보장 경계를 통해 Docker Desktop sparse VM 디스크

기본 정책은 `~/Library`, 전체 컨테이너, 실시간 데이터베이스, 동기화 루트, APFS가 아닌 대상, 그리고 명시적으로 외부로 지정되지 않은 볼륨을 모두 거부합니다.

## DMG에서 바로 설치

DMG 내의 앱은 제거 대기 중인 오래된 내부 프로그램이 아니라 일시적인 읽기 전용 소스입니다. 워크플로우는 DMG 지문과 마운트 볼륨 식별자를 기록하고, 드라이런 및 외부 APFS로 복사하며, 이미지가 마운트된 상태에서 전체 소스/대상 검증, 엄격한 코드 서명 검증, 시스템 정책 평가를 완료합니다. macOS 14 이상에서는 `syspolicy_check distribution`을 선호합니다. 기존 내부 앱이 없으므로 Finder 제거 전환이 없으며, 다운로드된 DMG는 자동으로 삭제되지 않습니다.

앱 번들, 사용자 구성, 설치 후 통합은 별도로 허용됩니다: 대형 앱은 외부에 존재할 수 있으며, 기본 설정, 플러그인, 로그인 상태, MCP 구성 또는 명령줄 브리지는 사용자 프로필 내에 유지됩니다. [DMG에서 외부 APFS로 직접 설치하기](skills/migrate-macos-app-data/references/dmg-install.en.md) 및 [익명화된 Blender 수용 사례](docs/cases/2026-08-08-blender-dmg-external-install.md)를 참조하십시오.

## 설치 및 호출

저장소를 어디든 복사한 다음, 그 스킬 디렉터리를 다음과 같이 코덱스에 연결하세요.

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

다음과 같이 호출하세요.

```text
$migrate-macos-app-data Move this app and its large data to external APFS. Internal free space is nearly zero; use Finder for every handoff, require my explicit authorization, and never empty Trash automatically.
```

스킬은 읽기 전용 상태로 시작되며, 모든 실제 리뷰 게이트에서 중단됩니다. 예시 경로를 맹목적으로 복사하지 마세요; 모든 경로는 실시간 읽기 전용 발견에서 파생해야 합니다.

## 명조(Wuthering Waves) 어댑터

macOS 게임은 App Sandbox에 제한되어 있으므로 단순한 심링크만으로는 외부 리소스 접근 권한을 독립적으로 부여할 수 없습니다. 포함된 Swift 런처는 사용자에게 정확한 외부 `Resources` 디렉터리를 승인하도록 요청하고, 그 보안 범위를 게임에 전달하며, 리소스 핸들이 설정된 후 무해한 폴더 경고를 종료합니다.

빌더는 명시적인 외부 출력을 필요로 합니다. 그 컴파일러 캐시와 임시 디렉터리는 같은 외부 볼륨에 유지됩니다. 생성된 `.app` 파일은 로컬 절대 경로와 임시 서명을 내장하며, Git에 의해 무시되고 절대 공개되어서는 안 됩니다.

관찰된 실패 체인, 검증 증거 및 롤백 상태에 대해서는 [실제 APFS 크로스 볼륨 마이그레이션 사례](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md)를 참조하십시오.

## Docker Desktop 어댑터

`Docker.raw`은 논리적 크기가 물리적 할당량을 크게 초과할 수 있는 희박 VM 디스크입니다. 읽기 전용 감사 보고서의 논리적 페이로드, 소스 할당, 희박 파일 수, 그리고 구멍을 안정적으로 분류할 수 없는 파일들을 읽습니다. 일반적인 `ditto` 경로가 구멍을 할당하기 때문에, 이전자기는 실행 전에 중단되고 작업을 Docker Desktop의 지원하는 Disk 이미지 위치 워크플로로 라우팅합니다. 또한 소스 파일 시스템이 구멍 탐지를 안정적으로 제공할 수 없을 때는 알 수 없는 결과를 희박이 아닌 것으로 처리하는 대신 실패로 종료합니다. 정지 상태, 롤백 검사, 할당 검토, 컨테이너 읽기/쓰기/재시작 승인에 대해서는 [Docker Desktop 희박 VM-디스크 이전](skills/migrate-macos-app-data/references/docker-desktop.en.md)을 참조하십시오. 거부된 SHA-256은 `verified` 상태를 생성하지 않습니다.

## 개발 검증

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

테스트 스위트는 목적지 복사본, 저널, 파편, 빌드 디렉터리 및 컴파일러 캐시를 일회용 외부 APFS RAM 볼륨에 배치합니다. 내부 임시 디렉터리에는 소스 fixture만 소량 존재하며, 실시간 마이그레이션은 건드리지 않습니다. 이 스위트는 소스 불변성, 드라이-run 동작, 복사 재시작, 전체 해시, 실제 xattr/ACL 보존 및 변조 거부, 하드링크, 심링크, 정규화된 실행기 경로, 목적지 변조, Finder 전송, 실행기 빌드/서명, 앱 복사 서명 검증, 그리고 소스 삭제 또는 내부 볼륨 오버라이드 CLI 명령의 부재를 커버합니다.

## 저장소 레이아웃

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

## 공개 전 검토

[REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md)를 검토해 주세요. 소유자가 리뷰를 명시적으로 확인할 때까지 저장소는 푸시하거나 게시해서는 안 됩니다.

## 라이선스

[MIT](LICENSE)
