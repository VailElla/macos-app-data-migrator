<p align="center">
  <a href="./README.md">English</a> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="./README.zh-TW.md">繁體中文</a> &nbsp;·&nbsp; <a href="./README.ja.md">日本語</a> &nbsp;·&nbsp; <a href="./README.ko.md">한국어</a><br>
  <a href="./README.es.md">Español</a> &nbsp;·&nbsp; <a href="./README.fr.md">Français</a> &nbsp;·&nbsp; <strong>Deutsch</strong> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <a href="./README.pt-BR.md">Português</a>
</p>

# macOS App & Data Migrator Skill

Ein zweisprachiger Codex-Skill zur direkten Installation einer macOS-App aus einem DMG auf externen APFS oder zur Migration einer präzise abgegrenzten bestehenden App-/App-Datendatei dorthin, wenn der interne freie Speicher fast erschöpft ist, wobei ein verifizierbarer verlustfreier Rollback-Punkt erhalten bleibt.

## Schnelleinstieg

[Installieren direkt von einem DMG](#installieren-sie-direkt-von-einem-dmg) · [Installieren und aufrufen](#installieren-und-aufrufen) · [Entwicklungsvalidierung](#entwicklungsvalidierung)

## Was dieses Projekt löst

Konventionelle „Move“-Tools löschen oft Quelldateien, während sie intern ein Archiv/einen temporären Duplikat kopieren oder auf dem Stage speichern. Diese Fähigkeit verwendet fünf explizite Gates:

```text
read-only audit → external-only copy → full source/destination verification → Finder handoff → live acceptance
```

- Die interne Quell-App/Daten bleiben während der Kopie und Überprüfung nur lesbar. Der Migrator verfügt über keine Befehle für Quellentfernen, Quellverschieben oder automatische Wiederherstellung; der spätere Handover erfolgt ausschließlich über Finder.
- Journals, Teilkopien, Swift-Build-Verzeichnisse und Caches bleiben auf dem Ziel-externen Volume.
- Jedes reguläre Datei-Objekt wird mit SHA-256 geprüft; die vollständige Überprüfung vergleicht außerdem den Baum, Berechtigungen, ACLs, erweiterten Attributen, Resource-Fork-Objekte, Symlinks und Hardlinks. Die in der Skriptliste aufgeführten macOS-Instanzattribute am `.app`-Root (einschließlich `com.apple.provenance`) sind Instanzmetadaten und können sich zwischen Quelle und Ziel unterscheiden. Bei App-Abkömmlingen ist nur ein ausschließlich für das Ziel geschütztes `com.apple.provenance` erlaubt; wenn die Quelle bereits dieses Attribut besitzt, müssen Quelle und Ziel genau übereinstimmen. Datenmigrationsvorgänge und jede andere xattr-Operation bleiben streng.
- Ein `.app`-Objekt erhält zusätzlich eine strenge tiefe Code-Signaturprüfung.
- Eine direkte DMG-Installation validiert das Image, macht es mit `diskutil image attach` nur für Leseberechtigung mountbar, sendet die montierte Quell-App über denselben Kopierer, vollendet die vollständige Überprüfung vor dem Entfernen und bewertet das externe Ziel unter Berücksichtigung strenger Signierung sowie der aktuellen Systemrichtlinie.
- Für eine interne `.app` zeigt der Helper nur den genauen Element, und der Benutzer verschiebt ihn in den Papierkorb. Für eine Datenverzeichnis-Datei verschiebt Codex nach expliziter Autorisierung normalerweise die genaue Quelle über Finder in den Papierkorb, ohne den Papierkorb leeren zu lassen; ein neues `.internal-backup`-Element wird nur verwendet, wenn der Benutzer dies explizit bevorzugt. Vor `link` geben Sie den genauen Wiederherstellungspfad und die explizite Finder-Übergabestätigung an; der Helper vergleicht das gespeicherte Quell-Snapshot, das Inode und das Gerät, sodass eine fehlende Quelle nicht mit dauerhafter Löschung verwechselt werden kann.
- Er fragt niemals nach einem Administratorpasswort, verwendet `sudo` oder löscht interne App-/Datenpfade aus Terminal.
- Es geht davon aus, dass ein Symlink eine App-Sandbox überschreitet. Ohne eine native Ortsbelegung oder getesteten Adapter stoppt es, wobei die Quelle unverändert bleibt.

## Was „nahezu null freier Raum“ bedeutet

Kein Benutzer-Payload oder temporäre Daten des Tools werden intern absichtlich geschrieben. Das externe Volumen benötigt die Kapazität des endgültigen Datensatzes plus etwa 64 MiB Tool-Reserve. Die Kompatibilität mit der Originalpfadstruktur kann eine winzige Symlink-Referenz im internen Dateisystem erfordern.

macOS kann weiterhin kleine Protokolle, TCC-Protokolle, Sicherheitsmarkierungen oder Einstellungen schreiben. Eindeutig können OS-Schreibvorgänge ohne Byte-Zero nicht zuverlässig garantiert werden; die verbindliche Garantie ist, dass dieses Projekt weder interne Migrationen, vollständige Duplikate noch Build-Caches erzeugt.

Die App selbst kann während eines tatsächlichen Starts auch erneute abgeleitete Shader, Indizes oder andere Caches regenerieren. Diese sind keine Migrationskopien, aber sie beanspruchen tatsächlichen internen Speicher und müssen getrennt gemessen und offengelegt werden; eine nur externen Migrationslast bedeutet nicht, dass es zu keiner Runtime-Zunahme kommt.

Migration ist keine Sicherung. Nachdem die interne Quelle im Papierkorb dauerhaft gelöscht wurde, wird die externe Kopie die einzige aktive Kopie. Dieses Projekt schützt den Übergang vor Datenverlust, nicht vor einem späteren physischen Ausfall der externen Festplatte; wichtige Daten benötigen weiterhin eine unabhängige Sicherung.

## Warum der Migrator Quellinhalt nicht automatisch löscht

Byte-Identität ist keine Anwendungskompatibilität. Nach vollständiger Überprüfung benötigt die App weiterhin Tests für echten Start, Lesen, Schreiben, Beenden, Neustart und Updater. Dass die interne Quelle durch diesen Schritt gelangt, ist es, was die Datenverlustschutzfunktion und die Betriebsfähigkeit nach der Migration kompatibel macht.

Für eine Datenverzeichnis-Datei verschiebt Codex nach expliziter Autorisierung normalerweise die exakte Quelle über Finder in den Papierkorb, ohne den Papierkorb zu leeren, und der Assistent erstellt anschließend einen Symlink. Falls die Tests fehlschlagen, entfernen Sie den Link in Finder und wählen Sie „Zurücklegen“ für die ursprüngliche Quelle. Verwenden Sie den Bruder-Dateinamen `.internal-backup` nur, wenn der Benutzer ihn explizit bevorzugt; dieser Fallback setzt den ursprünglichen Namen wieder her. Keiner der Wiederherstellungspfade kopiert das vollständige Datenset erneut.

## Unterstützte Komponenten

- Direkt ausführbare macOS-App-Pakete (`.app`) innerhalb eines schreibgeschützten DMG, die keinen privilegierten Installer benötigen
- macOS-App-Pakete (`.app`), die die Ausführung über externes Volume ermöglichen
- Große Bibliotheken, Downloads, Modelle oder Spielressourcen mit einer Speicherorteinstellung in der App
- Nicht-sandboxierte App-Daten mit einer bewährten Symlink-Integration
- Daten in einer Sandbox mit einem speziell entwickelten Ordnerberechtigungsadapter
- Der enthaltene Wuthering Waves-/鸣潮-Sicherheitsbereichsbegrenzte Launcher auf Quellebene
- Docker Desktop-sparse VM-Disks über Docker's unterstützte app-native Relocation und explizite Degraded-Assurance-Grenzen

Die Standardrichtlinie lehnt `~/Library`, Container, Live-Datenbanken, Sync-Roots, nicht-APFS-Ziele und Volumes ab, die nicht ausdrücklich als extern identifiziert sind.

## Installieren Sie direkt von einem DMG

Eine App innerhalb eines DMG ist eine vorübergehende, nur-lesequelle, nicht ein alter interner Programm, der zur Entfernung bereitsteht. Der Workflow erfasst die DMG-Fingerabdruck und die Identität des montierten Volumes, führt Trockenläufe und Kopien in externe APFS durch und beendet die vollständige Quelle/Ziel-Verifizierung, die strenge Code-Signatur-Validierung und die Systemrichtlinien-Analyse, während das Image noch montiert ist; macOS 14 oder neuer bevorzugt `syspolicy_check distribution`. Da es keine vorhandene interne App gibt, gibt es keinen Handover zur Entfernung durch Finder, und das heruntergeladene DMG wird niemals automatisch gelöscht.

Das App-Bundle, die Benutzerkonfiguration und die Post-Install-Integrationen werden separat akzeptiert: Das große App kann extern liegen, während Präferenzen, Plugins, Login-Zustand, MCP-Konfiguration oder Befehlszeilenbrücken weiterhin im Benutzerprofil verbleiben. Siehe [Installieren direkt aus einem DMG in externen APFS](skills/migrate-macos-app-data/references/dmg-install.en.md) und den [anonymisierten Blender-Akzeptanzfall](docs/cases/2026-08-08-blender-dmg-external-install.md).

## Installieren und aufrufen

Klonen Sie das Repository überall, und verbinden Sie anschließend seine Skill-Verzeichnis in Codex wie folgt.

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

Rufe die Fähigkeit mit diesem Prompt auf.

```text
$migrate-macos-app-data Move this app and its large data to external APFS. Internal free space is nearly zero; use Finder for every handoff, require my explicit authorization, and never empty Trash automatically.
```

Die Fähigkeit beginnt als nur-Lesen und unterbricht sich bei jedem echten Überprüfungsgate. Kopiere niemals Beispielpfade blind; leite alle Pfade aus der Live-Only-Lesungssuche ab.

## Wuthering Waves-Adapter

Das macOS-Spiel ist durch App Sandbox eingeschränkt; daher gewährt ein einfacher Symlink nicht unabhängig Zugriff auf externe Ressourcen. Der mitgelieferte Swift-Launcher bittet den Benutzer, den genauen externen `Resources`-Ordner zu autorisieren, überträgt sein Sicherheitsumfang auf das Spiel und schließt die harmlose Ordnerwarnung nachdem die Ressourceneinstellungen etabliert wurden.

Der Builder benötigt eine explizite externe Ausgabe. Sein Compiler-Cache und der temporäre Ordner bleiben auf demselben externen Volume. Eine generierte `.app`-Datei enthält lokale absolute Pfade und eine ad-hoc Signatur, wird von Git ignoriert und darf niemals veröffentlicht werden.

Siehe [den echten APFS-Cross-Volume-Migrationfall](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md) für die beobachtete Fehlerkette, Beweismittel zur Verifizierung und den Rollback-Zustand.

## Docker Desktop-Adapter

`Docker.raw` ist ein spärlicher VM-Disk, dessen logischer Umfang deutlich die physische Zuweisung überschreiten kann. Nur-Lese-Auditberichte zu logischem Inhalt, Quellzuweisung, Anzahl spärlicher Dateien und Dateien, deren Löcher nicht zuverlässig klassifiziert werden können. Da der generische `ditto`-Pfad Löcher zuweist, stoppt der Migrator vor der Ausführung und leitet die Aufgabe an den von Docker Desktop unterstützten Workflow für Disk-Image-Locations weiter. Er schließt auch fehlgeschlagen ab, wenn das Quell-Filesystem keine zuverlässige Löcherdetektion bieten kann, anstatt ein unbekanntes Ergebnis als nicht spärlich zu behandeln. Folgen Sie [Docker Desktop: Spärliche VM-Disk-Migration](skills/migrate-macos-app-data/references/docker-desktop.en.md), um auf Ruhe, Rückroll-Checks, Zuweisungsprüfung und Akzeptanz von Container-Lese-/Schreib-/Neustarts zuzugreifen. Ein ablehnender SHA-256-Prüfbericht erzeugt niemals den `verified`-Zustand.

## Entwicklungsvalidierung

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

Die Testumgebung legt Zielkopien, Journals, Partials, Build-Verzeichnisse und Compiler-Caches auf einen einmaligen externen APFS-RAM-Volume. Nur kleine Quell-Fixtures befinden sich im internen temporären Verzeichnis, und es wird keine Live-Migration betreten. Die Umgebung deckt Quell-Immutabilität, Dry-Run-Verhalten, Kopierfortsetzung, vollständiges Hashing, tatsächliche xattr/ACL-Beibehaltung und Tamper-Rejection, Hardlinks, Symlinks, kanonische Launcher-Pfade, Zielmanipulation, Finder-Handoff, Launcher-Build/Signing, App-Copy-Signaturenüberprüfung sowie das Fehlen von CLI-Befehlen für Quellenträger-Entfernung oder Übernahme des internen Volumens ab.

## Repository-Struktur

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

## Überprüfung vor Veröffentlichung

Bitte bearbeiten Sie [REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md). Das Repository sollte nicht gepusht oder veröffentlicht werden, bis der Besitzer die Überprüfung ausdrücklich bestätigt.

## Lizenz

[MIT](LICENSE)
