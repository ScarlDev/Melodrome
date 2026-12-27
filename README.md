# Melodrome

Reproductor de música ligero, moderno y multiplataforma (**Fedora Linux Desktop** y **Android**) construido con un único código base en **Flutter / Dart**, diseñado específicamente para servidores personales **Navidrome** mediante la API **OpenSubsonic / Subsonic 1.16.1**.

---

## 1. Características principales

- **Autenticación segura OpenSubsonic (`1.16.1`):**
  - Derivación criptográfica con sal aleatoria de 128 bits (`Random.secure()`): `t = md5(password + salt)` (`c=houseo-music`, `f=json`).
  - **Cero contraseñas en texto plano:** la contraseña original se descarta tras derivar el token en el inicio de sesión; nunca viaja por red (`p=...` prohibido) ni se almacena en texto plano en disco.
  - Almacenamiento cifrado nativo con `flutter_secure_storage` (`libsecret` / KWallet en Fedora Linux y Keystore en Android).
- **Motor de audio nativo por plataforma (*gapless* en FLAC, Opus, MP3, M4A/AAC):**
  - **Fedora Linux:** `media_kit` (`libmpv`) en modo exclusivo de audio (`vo: 'null'`, caché de stream de 8 MB) + integración nativa **MPRIS2** sobre D-Bus (`org.mpris.MediaPlayer2.melodrome`) compatible con teclas multimedia, auriculares Bluetooth y el widget multimedia de **KDE Plasma 6 / GNOME**.
  - **Android:** `just_audio` (ExoPlayer) + `audio_service` (`FOREGROUND_SERVICE_MEDIA_PLAYBACK` + `WAKE_LOCK`) para reproducción continua con pantalla apagada, controles en pantalla de bloqueo, notificación compacta con carátula reescalada (`300×300`) y botones Bluetooth.
- **Interfaz responsiva estilo Spotify (tema oscuro `#121212` + acento `#1DB954`):**
  - **Escritorio (`>= 840 px`):** barra lateral izquierda con acceso directo a playlists, área principal redondeada, panel derecho desplegable de cola reordenable, barra fija inferior de reproducción con control de volumen y atajo `Espacio` (Play/Pausa).
  - **Móvil (`< 840 px`):** barra de navegación inferior, mini-reproductor flotante con gestos horizontales (*swipe* para cambiar pista) y reproductor expandible a pantalla completa con degradado dinámico según el color dominante de la carátula.
- **Catálogo, búsqueda y *scrobbling*:**
  - Inicio (*Escuchados recientemente*, *Añadidos*, *Más reproducidos*, *Aleatorios*).
  - Búsqueda global en tiempo real (`/rest/search3.view`) con *debounce* de `280 ms` y cancelación HTTP (`CancelToken`).
  - Biblioteca virtualizada (*Álbumes*, *Artistas*, *Favoritos*, *Playlists*), marcado optimista de favoritos (`star.view` / `unstar.view`) y *scrobbling* automático (`scrobble.view` con `submission=false` y `submission=true`).
  - Selector en vivo de calidad y *transcoding* (ej. **Original `raw`** en Wi-Fi/PC y **Opus 128/192 kbps** en datos móviles).

---

## 2. Consumo real medido (`--release`)

Medición empírica realizada en **Fedora Linux 45 (`x86_64`, KDE Plasma 6 Wayland)** con `./tool/benchmark_linux_release.sh`:

| Métrica | Valor real medido | Objetivo de diseño |
| :--- | :--- | :--- |
| **Huella real en RAM (PSS) — Fedora Linux** | **85.4 MiB** (`87,494 kB`) | ~90–140 MB |
| **Heap privado anónimo (`RssAnon`) — Fedora Linux** | **51.8 MiB** (`53,020 kB`) | Mínimo indispensable |
| **Estado de CPU en reposo — Fedora Linux** | **`S (sleeping)` / ~0 %** | < 1 % en reposo |
| **Tamaño total del bundle Linux `x86_64` (`--release`)** | **26 MB** | Ligero y autocontenido |
| **Tamaño del APK Android `arm64-v8a` (`--release`)** | **19.8 MB** | Sin `libmpv` duplicado en Android |
| **Límite explícito de `ImageCache` en RAM** | **50 MB / 150 bitmaps** | Carátulas `size=300` / `size=600` |

---

## 3. Artefactos compilados e instalación

### A. Fedora Linux Desktop (`x86_64`)

El paquete compilado se encuentra en:
```text
build/linux/x64/release/bundle/melodrome
```

Para instalarlo de forma independiente en tu usuario (`~/.local/opt/melodrome`, comando `melodrome` en `~/.local/bin` y acceso directo en el menú de aplicaciones de KDE Plasma):
```bash
./tool/install_fedora_local.sh
```

Después podrás abrir **Melodrome** directamente desde el lanzador de aplicaciones de Fedora o ejecutando `melodrome`.

### B. Android (`ARM64` / `arm64-v8a`)

El APK optimizado se encuentra en:
```text
build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

- **Opción 1 (por cable USB / Depuración inalámbrica con `adb`):**
  ```bash
  adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
  ```
- **Opción 2 (transferencia directa):** copia `app-arm64-v8a-release.apk` a tu teléfono (KDE Connect, cable USB o nube) y ábrelo para instalarlo.

---

## 4. Primer uso

1. Abre **Melodrome** en Fedora o Android.
2. Verifica la URL del servidor (precargada por defecto con `https://musica.houseoconnection.dev`; puedes pulsar el icono de red para probar `/rest/ping.view`).
3. Introduce tu usuario y contraseña de Navidrome y pulsa **Iniciar sesión**.
4. En **Ajustes** puedes elegir perfiles de calidad diferenciados para **Wi-Fi / Escritorio** (Original sin pérdida) y **Datos móviles** (Opus 128 o 192 kbps).

---

## 5. Limpieza opcional de herramientas de compilación (liberar espacio en disco)

Una vez instalado el binario en `~/.local/opt/melodrome` (con `./tool/install_fedora_local.sh`) y copiado tu APK `app-arm64-v8a-release.apk` a lugar seguro, **Melodrome NO necesita Flutter, ni JDK 21, ni Android SDK/NDK, ni los compiladores para funcionar**.

### Opción A: Quedarte con Melodrome funcionando y borrar todos los SDKs pesados (~5+ GB liberados)
1. Asegúrate primero de haber ejecutado `./tool/install_fedora_local.sh` y guardado una copia de `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`.
2. Elimina los SDKs y cachés de compilación en espacio de usuario:
   ```bash
   rm -rf ~/.local/share/flutter ~/.local/share/jdk-21 ~/Android ~/.gradle ~/.pub-cache ~/.dart-tool ~/.flutter ~/.config/flutter
   rm -f ~/.local/bin/flutter ~/.local/bin/dart
   ```
3. *(Opcional)* Elimina el bloque `# >>> Melodrome Flutter/Android Toolchain >>>` al final de `~/.zshrc`.
4. *(Opcional)* Desinstala los compiladores y cabeceras `-devel` de Fedora **conservando `mpv-libs`** (necesaria para el audio de Melodrome en Linux):
   ```bash
   sudo dnf remove clang cmake lld gcc-c++ gtk3-devel libepoxy-devel mpv-devel libsecret-devel jsoncpp-devel
   ```

### Opción B: Desinstalar absolutamente todo (app + SDKs)
Si en algún momento deseas eliminar también la aplicación instalada localmente en Fedora:
```bash
rm -rf ~/.local/opt/melodrome ~/.local/bin/melodrome ~/.local/share/applications/dev.houseoconnection.melodrome.desktop
```

---

## 6. Comandos de desarrollo (si conservas el entorno)

```bash
# Análisis estático
flutter analyze

# Batería de tests unitarios, motor de audio, MPRIS y UI responsiva
flutter test

# Verificación de conectividad HTTPS real contra Navidrome
dart run tool/verify_navidrome_ping.dart

# Recompilar releases
flutter build linux --release
flutter build apk --release --target-platform android-arm64 --split-per-abi
```
