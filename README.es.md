<p align="center">
  <a href="./README.md">English</a> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="./README.zh-TW.md">繁體中文</a> &nbsp;·&nbsp; <a href="./README.ja.md">日本語</a> &nbsp;·&nbsp; <a href="./README.ko.md">한국어</a><br>
  <strong>Español</strong> &nbsp;·&nbsp; <a href="./README.fr.md">Français</a> &nbsp;·&nbsp; <a href="./README.de.md">Deutsch</a> &nbsp;·&nbsp; <a href="./README.ru.md">Русский</a> &nbsp;·&nbsp; <a href="./README.pt-BR.md">Português</a>
</p>

# macOS App & Data Migrator Skill

Un skill bilingüe de Codex para instalar una aplicación macOS desde un DMG directamente en APFS externo, o para migrar allí un directorio de aplicación/app-data existente con alcance preciso cuando el espacio libre interno está casi agotado, manteniendo al mismo tiempo un punto de retroceso sin pérdidas verificable.

## Enlaces rápidos

[Instalar directamente desde un DMG](#instalar-directamente-desde-un-dmg) · [Instalar e invocar](#instalar-e-invocar) · [Validación de desarrollo](#validación-del-desarrollo)

## Lo que resuelve este proyecto

Las herramientas convencionales de "mover" a menudo eliminan los archivos de origen mientras copian o almacenan internamente un archivo/duplicado temporal. Esta habilidad utiliza cinco puertas explícitas:

```text
read-only audit → external-only copy → full source/destination verification → Finder handoff → live acceptance
```

- La aplicación/data de origen interno permanece en modo lectura solamente durante la copia y la verificación. El migrador no tiene comandos de eliminación de origen, movimiento de origen ni restauración automática; el posterior paso de datos solo se produce a través de Finder.
- Los diarios, las copias parciales, los directorios de compilación Swift y los cachés permanecen en el volumen externo de destino.
- Cada archivo regular se verifica con SHA-256; la verificación completa también compara el árbol, los permisos, las ACL, los atributos extendidos, las fork de recursos, los symlinks y los hardlinks. Los atributos de instancia de macOS listados en el script en la raíz `.app` (incluido `com.apple.provenance`) son metadatos de instancia y pueden diferir entre origen y destino. Para los descendientes de aplicaciones, solo se permite `com.apple.provenance` protegido exclusivamente para destino; cuando el origen ya lo tiene, el origen y el destino deben coincidir exactamente. Las migraciones de datos y cualquier otro xattr siguen siendo estrictas.
- Un `.app` recibe además una verificación estricta de firma de código profunda.
- La instalación directa de DMG valida la imagen, la monta en modo lectura-solo con `diskutil image attach`, envía la aplicación fuente montada a través del mismo copiador, completa la verificación completa antes de extraerla, y evalúa el destino externo mediante firma estricta además de la política actual del sistema.
- Para un `.app` interno, el ayudante solo revela el elemento exacto y el usuario lo mueve a la Papelera. Para un directorio de datos, tras autorización explícita Codex normalmente mueve la fuente exacta a la Papelera mediante Finder, sin vaciar la Papelera; se utiliza un hermano `.internal-backup` solo cuando el usuario lo prefiere explícitamente. Antes de `link`, proporciona la ruta exacta de recuperación y la atestación explícita de transferencia a Finder; el ayudante compara la instantánea guardada de la fuente, el inode y el dispositivo, de modo que una fuente ausente no pueda confundirse con eliminación permanente.
- Nunca solicita una contraseña de administrador, utiliza `sudo` ni elimina rutas de aplicaciones/datos internas desde Terminal.
- No supone que el symlink cruce la sandbox de la aplicación. Sin un ajuste de ubicación nativo o un adaptador probado, se detiene con la fuente intacta.

## Qué significa "espacio libre cercano a cero"

No se escriben intencionalmente datos temporales de carga útil del usuario ni de herramientas internamente. El volumen externo necesita la capacidad del conjunto de datos final más aproximadamente 64 MiB de espacio libre en la cabeza de la herramienta. La compatibilidad con la ruta original puede requerir un pequeño enlace simbólico en el sistema de archivos interno.

macOS aún puede escribir pequeños registros, registros TCC, marcadores de seguridad o preferencias. No se puede garantizar honestamente que los escritos del sistema operativo de ceros literales sean posibles; la garantía válida es que este proyecto no genera ninguna carga de migración, duplicado completo ni caché de compilación internamente.

La propia aplicación también puede regenerar shaders derivados, índices u otros cachés durante un lanzamiento real. Estos no son copias de migración, pero consumen espacio interno real y deben medirse y divulgarse por separado; el payload de migración exclusivamente externo no implica crecimiento de tiempo de ejecución nulo.

La migración no es una copia de seguridad. Después de que la fuente interna en la papelera se elimine de forma permanente, la copia externa se convierte en la única copia funcional. Este proyecto protege la transición frente a la pérdida de datos, y no frente a un posterior fallo físico del disco externo; los datos importantes todavía necesitan una copia de seguridad independiente.

## ¿Por qué el migrador nunca elimina automáticamente el contenido de origen?

La identidad Byte no es compatibilidad de aplicación. Después de la verificación completa, la aplicación aún necesita pruebas de lanzamiento real, lectura, escritura, salida, reinicio y actualizador. Mantener la fuente interna a través de ese umbral es lo que hace que la protección contra pérdida de datos y el funcionamiento postmigración sean compatibles.

Para un directorio de datos, tras la autorización explícita, Codex normalmente mueve la fuente exacta a la Papelera mediante Finder sin vaciar la Papelera, y el ayudante luego crea un enlace simbólico. Si el test falla, elimine el enlace en Finder y seleccione Volver a colocar para la fuente original. Utilice un archivo hermano `.internal-backup` solo cuando el usuario lo prefiera explícitamente; ese fallback restaura el nombre original. Ninguna de las rutas de recuperación vuelve a copiar el conjunto de datos completo.

## Componentes compatibles

- Paquetes `.app` de macOS que se pueden ejecutar directamente dentro de un DMG de solo lectura que no requieren instalador con privilegios
- Paquetes `.app` de macOS que permiten ejecución con volumen externo
- Grandes bibliotecas, descargas, modelos o recursos de juego con una configuración de ubicación nativa para aplicaciones
- Datos de aplicaciones no en sandbox con una integración probada de enlaces simbólicos
- Datos en sandbox con un adaptador de autorización de carpetas diseñado específicamente para ello
- El lanzador de seguridad con ámbito de escopo Wuthering Waves / 鸣潮 incluido a nivel de fuente
- Discos de VM esparcidos de Docker Desktop mediante la reubicación nativa para aplicaciones compatible con Docker y límites explícitos de garantía de degradación

La política predeterminada rechaza todo en `~/Library`, todos los contenedores, bases de datos en tiempo real, raíces de sincronización, destinos que no sean APFS y volúmenes que no estén identificados explícitamente como externos.

## Instalar directamente desde un DMG

Una aplicación dentro de un DMG es una fuente transitoria de solo lectura, no un antiguo programa interno que aguarda eliminación. El flujo de trabajo registra la huella del DMG y la identidad del volumen montado, ejecuta pruebas en modo secuencial y copias a APFS externo, y finaliza la verificación completa de fuente/destino, la validación estricta de firma de código y la evaluación de políticas del sistema mientras la imagen permanece montada; macOS 14 o posterior prefiere `syspolicy_check distribution`. Al no existir una aplicación interna preexistente, no hay transferencia de eliminación mediante Finder y el DMG descargado nunca se elimina automáticamente.

El paquete de aplicaciones, la configuración del usuario y las integraciones posteriores a la instalación se aceptan por separado: la aplicación grande puede residir externamente, mientras que las preferencias, los plugins, el estado de inicio de sesión, la configuración MCP o los puentes de línea de comandos permanecen bajo el perfil de usuario. Véase [Instalar directamente desde un DMG para APFS externo](skills/migrate-macos-app-data/references/dmg-install.en.md) y el [caso de aceptación de Blender anonimizado](docs/cases/2026-08-08-blender-dmg-external-install.md).

## Instalar e invocar

Clona el repositorio en cualquier lugar, luego vincula su directorio Skill en Codex de la siguiente manera.

```bash
ln -s "/absolute/path/macos-app-data-migrator/skills/migrate-macos-app-data" \
  "$HOME/.codex/skills/migrate-macos-app-data"
```

Invoca la habilidad con este prompt.

```text
$migrate-macos-app-data Move this app and its large data to external APFS. Internal free space is nearly zero; use Finder for every handoff, require my explicit authorization, and never empty Trash automatically.
```

La habilidad comienza en modo solo lectura y se detiene en cada puerta de revisión real. Nunca copie rutas de ejemplo a ciegas; derive todas las rutas a partir del descubrimiento en modo solo lectura en tiempo real.

## Adaptador Wuthering Waves

El juego de macOS está restringido por App Sandbox, por lo que un enlace simbólico simple no otorga de forma independiente acceso a recursos externos. El iniciador Swift incluido pide al usuario que autorice el directorio `Resources` externo exacto, transmite su alcance de seguridad al juego y descarta la advertencia sobre la carpeta inofensiva después de que se establezcan los manejadores de recursos.

El constructor requiere una salida externa explícita. Su caché de compilador y directorio temporal permanecen en ese mismo volumen externo. Un `.app` generado incorpora rutas absolutas locales y una firma ad hoc; Git lo ignora y nunca debe publicarse.

Vea el [caso real de migración entre volúmenes de APFS](docs/cases/2026-07-29-wuthering-waves-cross-volume-migration.md) para la cadena de fallos observada, evidencia de verificación y estado de rollback.

## Adaptador de Docker Desktop

`Docker.raw` es un disco VM esparcido cuyo tamaño lógico puede superar en gran medida la asignación física. Los informes de auditoría de solo lectura muestran el payload lógico, la asignación de origen, el número de archivos esparcidos y los archivos cuyos agujeros no pueden clasificarse de forma fiable. Dado que la ruta genérica `ditto` asigna agujeros, el migrador se detiene antes de ejecutarse y dirige la tarea al flujo de trabajo de imagen de disco compatible de Docker Desktop. También se cierra con error cuando el sistema de archivos de origen no puede proporcionar detección fiable de agujeros, en lugar de tratar un resultado desconocido como no esparcido. Sigue [Migración de disco VM esparcido de Docker Desktop](skills/migrate-macos-app-data/references/docker-desktop.en.md) para la quietud, comprobaciones de rollback, revisión de asignación y aceptación de lectura/escritura/reinicio de contenedores. El rechazo de SHA-256 nunca produce el estado `verified`.

## Validación del desarrollo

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

La suite de pruebas coloca copias de destino, journals, partials, directorios de compilación y cachés del compilador en un volumen RAM APFS externo desechable. Solo pequeños fixtures de fuente residen en el directorio temporal interno, y no se interviene en migración en vivo. La suite cubre la immutabilidad de la fuente, el comportamiento de dry-run, el reinicio de copia, el hashing completo, la preservación real de xattr/ACL y la rechazo de manipulaciones, hardlinks, symlinks, rutas de lanzador canónicas, manipulación de destino, transferencia de Finder, compilación/signatura del lanzador, verificación de firma de copia de aplicaciones y la ausencia de comandos CLI de eliminación de fuente o sobrescritura del volumen interno.

## Disposición del repositorio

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

## Revisión antes de la publicación

Por favor, trabaje en [REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md). El repositorio no debe ser pushado ni publicado hasta que el propietario confirme explícitamente la revisión.

## Licencia

[MIT](LICENSE)
