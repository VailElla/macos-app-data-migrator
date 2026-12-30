#!/bin/zsh
set -eu
cd "${0:A:h:h}"

python3 -m py_compile \
  skills/migrate-macos-app-data/scripts/migrate_app_data.py \
  skills/migrate-macos-app-data/scripts/inspect_app.py
zsh -n skills/migrate-macos-app-data/scripts/build_wuthering_waves_launcher.sh
# The internal-volume fixture must stay internal even when TMPDIR points to an external drive.
TMPDIR=/private/tmp python3 -m unittest discover -s tests -v
macos_sdk_path="$(xcrun --sdk macosx --show-sdk-path)"
xcrun swiftc -sdk "$macos_sdk_path" -parse-as-library -typecheck \
  -framework AppKit \
  -framework ApplicationServices \
  skills/migrate-macos-app-data/assets/wuthering-waves-launcher/main.swift
