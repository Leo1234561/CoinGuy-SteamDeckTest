#!/usr/bin/env bash
# Personal SteamOS installer. Downloads Coin Guy from its official upstream release.
set -Eeuo pipefail
SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd -- "$(dirname -- "$SELF")" && pwd -P)"
DEST="${COINGUY_INSTALL_DIR:-$HOME/Games/CoinGuy}"
GAME_DIR="$DEST/CoinGuy-v1.0.0"
RELEASE_URL="https://github.com/DarkmasEvgen/CoinGuy/releases/download/1.0.0/CoinGuy-v1.0.0.zip"
EXPECTED_SHA256="139f3bbd963871d1424396fa2d5cf0f1226c7eeefbf299170df6bf105824cb72"

say(){ printf '\n%s\n' "$*"; }
fail(){ printf '\nОШИБКА: %s\n' "$*" >&2; exit 1; }
need(){ command -v "$1" >/dev/null 2>&1 || fail "Не найдена команда: $1"; }

if [[ "${1:-}" == "--help" ]]; then
  cat <<'HELP'
Coin Guy — установщик SteamOS / Steam Deck
Запуск: bash Install-CoinGuy-SteamOS.sh (Desktop Mode)
Папка по умолчанию: ~/Games/CoinGuy
Изменить её можно через COINGUY_INSTALL_DIR.
Скачивает ZIP из официального релиза, проверяет SHA-256 и ZIP CRC,
добавляет Coin Guy в библиотеку как стороннюю игру, задаёт Proton Experimental и ставит обложки из папки artwork.
Игровой ZIP загружается с официального релиза; экран не захватывается, sudo не используется.
HELP
  exit 0
fi
if [[ ! -t 0 ]]; then
  command -v konsole >/dev/null 2>&1 || fail "Открой Konsole в Desktop Mode."
  exec konsole --hold -e bash "$SELF" --terminal
fi
for c in curl unzip python3 sha256sum df pgrep; do need "$c"; done
[[ -d "$SCRIPT_DIR/artwork" ]] || fail "Не найдена папка artwork рядом с установщиком."
for asset in coin_guy_capsule.png coin_guy_wide.png coin_guy_hero.png coin_guy_header.png coin_guy_bigpicture.png coin_guy_icon.png coin_guy_logo.png; do
  [[ -f "$SCRIPT_DIR/artwork/$asset" ]] || fail "Не найден файл оформления: artwork/$asset"
done
[[ "$DEST" != "/" && "$DEST" != "$HOME" && "$DEST" != "$HOME/Games" ]] || fail "Небезопасный путь установки: $DEST"

say "Coin Guy — личная установка из официального релиза."
say "Автор письменно разрешил форк и упрощённую установку на Steam Deck без изменения оригинальных файлов (31.12.2026)."
read -r -p "Продолжить личную установку? [y/N]: " consent
[[ "$consent" =~ ^[YyДд]$ ]] || exit 0

if [[ -e "$DEST" && ! -f "$DEST/.coinguy-install-marker" ]]; then
  fail "Папка уже существует и не помечена как Coin Guy: $DEST"
fi
if [[ -f "$DEST/.coinguy-install-marker" ]]; then
  read -r -p "Coin Guy уже установлена. Обновить её файлы? [y/N]: " update
  [[ "$update" =~ ^[YyДд]$ ]] || exit 0
fi
mkdir -p "$(dirname -- "$DEST")"
free_kb="$(df -Pk "$(dirname -- "$DEST")" | awk 'END{print $4}')"
[[ "$free_kb" =~ ^[0-9]+$ && "$free_kb" -ge 4500000 ]] || fail "Нужно не менее 4.5 ГБ свободного места."

STEAM_ROOT=""
for candidate in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"; do
  if [[ -d "$candidate/userdata" ]]; then STEAM_ROOT="$(readlink -f "$candidate")"; break; fi
done
[[ -n "$STEAM_ROOT" ]] || fail "Steam не найден. Запусти его один раз в Desktop Mode."
mapfile -t PROFILES < <(find "$STEAM_ROOT/userdata" -mindepth 2 -maxdepth 2 -type d -name config -print | sort)
(("${#PROFILES[@]}")) || fail "Не найдены профили Steam."
if (("${#PROFILES[@]}" == 1)); then STEAM_USER_CONFIG="${PROFILES[0]}"; else
  say "Выбери Steam-профиль:"
  for i in "${!PROFILES[@]}"; do printf '  %d) %s\n' "$((i+1))" "${PROFILES[$i]}"; done
  read -r -p "Номер [1]: " pick; pick="${pick:-1}"
  [[ "$pick" =~ ^[0-9]+$ ]] && ((pick>=1 && pick<=${#PROFILES[@]})) || fail "Неверный номер профиля."
  STEAM_USER_CONFIG="${PROFILES[$((pick-1))]}"
fi

if pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 || pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then
  read -r -p "Steam запущен. Закрыть его штатно перед изменением библиотеки? [Y/n]: " close
  [[ "$close" =~ ^[NnНн]$ ]] && fail "Закрой Steam вручную и запусти установщик повторно."
  if command -v steam >/dev/null 2>&1; then steam -shutdown >/dev/null 2>&1 || true
  elif command -v flatpak >/dev/null 2>&1; then flatpak kill com.valvesoftware.Steam >/dev/null 2>&1 || true
  fi
  for _ in {1..30}; do
    if ! pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && ! pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then break; fi
    sleep 1
  done
  pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && fail "Steam ещё работает. Изменения не внесены."
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/coin-guy-install.XXXXXX")"
trap 'rm -rf -- "$WORK"' EXIT
say "[1/4] Скачиваю архив из официального релиза…"
curl -fL --retry 3 --connect-timeout 20 "$RELEASE_URL" -o "$WORK/CoinGuy.zip"
say "[2/4] Проверяю SHA-256 и целостность ZIP…"
actual="$(sha256sum "$WORK/CoinGuy.zip" | awk '{print $1}')"
[[ "$actual" == "$EXPECTED_SHA256" ]] || fail "SHA-256 не совпадает. Архив не установлен."
unzip -tq "$WORK/CoinGuy.zip" >/dev/null || fail "ZIP/CRC-проверка не пройдена."
mkdir "$WORK/unpacked"
unzip -q "$WORK/CoinGuy.zip" -d "$WORK/unpacked"
EXE_SOURCE="$(find "$WORK/unpacked" -type f -name 'Coin Guy - A Flarewake Story.exe' -print -quit)"
[[ -n "$EXE_SOURCE" ]] || fail "В архиве не найдена ожидаемая Windows-сборка."
GAME_SOURCE="$(dirname -- "$EXE_SOURCE")"

say "[3/4] Устанавливаю файлы и деинсталлятор…"
mkdir -p "$DEST/SteamTools"
[[ ! -d "$GAME_DIR" ]] || rm -rf -- "$GAME_DIR"
mv "$GAME_SOURCE" "$GAME_DIR"
cp "$SCRIPT_DIR/steam_helper.py" "$DEST/SteamTools/steam_helper.py"
rm -rf -- "$DEST/SteamArtwork"
cp -a "$SCRIPT_DIR/artwork" "$DEST/SteamArtwork"
cp "$SCRIPT_DIR/Uninstall-CoinGuy.sh" "$DEST/Uninstall-CoinGuy.sh"
chmod +x "$DEST/Uninstall-CoinGuy.sh"
printf 'Coin Guy SteamOS install marker\n' > "$DEST/.coinguy-install-marker"

SHORTCUTS="$STEAM_USER_CONFIG/shortcuts.vdf"
CONFIG="$STEAM_ROOT/config/config.vdf"
STAMP="$(date +%Y%m%d-%H%M%S)"
[[ ! -f "$SHORTCUTS" ]] || cp -a "$SHORTCUTS" "$SHORTCUTS.backup-coinguy-$STAMP"
[[ ! -f "$CONFIG" ]] || cp -a "$CONFIG" "$CONFIG.backup-coinguy-$STAMP"
say "[4/4] Добавляю стороннюю игру в библиотеку Steam и выбираю Proton Experimental…"
python3 "$DEST/SteamTools/steam_helper.py" add "$STEAM_USER_CONFIG" "$GAME_DIR" "$DEST/SteamArtwork" || fail "Не удалось обновить shortcuts.vdf/config.vdf или установить обложки. Резервные копии сохранены."
cat > "$DEST/README-STEAMOS.txt" <<EOF
Coin Guy — SteamOS
Установлена из официального релиза DarkmasEvgen/CoinGuy.
В Steam добавлена сторонняя запись Coin Guy.
Совместимость назначена на Proton Experimental.
Удаление: запусти Uninstall-CoinGuy.sh через Konsole.
Обложки Coin Guy установлены в Steam grid выбранного профиля.
Сохранения и Proton prefix деинсталлятор оставляет.
Удаление обложек и восстановление прежних файлов выполняется автоматически.
EOF
say "Готово. Перезапусти Steam и найди Coin Guy в разделе сторонних игр."
say "Папка: $DEST"
say "Деинсталлятор: $DEST/Uninstall-CoinGuy.sh"
