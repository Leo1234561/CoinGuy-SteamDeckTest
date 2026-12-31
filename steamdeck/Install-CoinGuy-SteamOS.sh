#!/usr/bin/env bash
# Steam Deck installer. Game files come from the original author's release.
set -Eeuo pipefail

SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd -- "$(dirname -- "$SELF")" && pwd -P)"
DEST="${COINGUY_INSTALL_DIR:-$HOME/Games/CoinGuy}"
GAME_DIR="$DEST/CoinGuy-v1.0.0"
EXE_NAME="Coin Guy - A Flarewake Story.exe"
EXISTING_EXE=""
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
Скачивает официальный ZIP, проверяет SHA-256 и ZIP CRC,
добавляет игру в Steam, назначает Proton Experimental и ставит artwork.
Если игра уже установлена, но не появилась в Steam, запусти Repair-CoinGuy-Steam.sh.
HELP
  exit 0
fi
if [[ ! -t 0 ]]; then
  command -v konsole >/dev/null 2>&1 || fail "Открой Konsole в Desktop Mode."
  exec konsole --hold -e bash "$SELF" --terminal
fi

for c in curl unzip python3 sha256sum df pgrep readlink find; do need "$c"; done
[[ -d "$SCRIPT_DIR/artwork" ]] || fail "Не найдена папка artwork рядом с установщиком."
for asset in coin_guy_capsule.png coin_guy_wide.png coin_guy_hero.png coin_guy_header.png coin_guy_bigpicture.png coin_guy_icon.png coin_guy_logo.png; do
  [[ -s "$SCRIPT_DIR/artwork/$asset" ]] || fail "Не найдено оформление: artwork/$asset"
done
[[ -f "$SCRIPT_DIR/steam_helper.py" && -f "$SCRIPT_DIR/Repair-CoinGuy-Steam.sh" ]] || fail "В архиве отсутствует Steam helper или Repair-CoinGuy-Steam.sh."
[[ "$DEST" != "/" && "$DEST" != "$HOME" && "$DEST" != "$HOME/Games" ]] || fail "Небезопасный путь установки: $DEST"

say "Coin Guy — личная установка из официального релиза."
read -r -p "Продолжить личную установку? [y/N]: " consent
[[ "$consent" =~ ^[YyДд]$ ]] || exit 0

# Reuse a previous installation even when the marker file is missing.
if [[ -d "$DEST" ]]; then
  EXISTING_EXE="$(find "$DEST" -maxdepth 10 \
    -type d \( -name .cache -o -name shadercache -o -name compatdata \) -prune -o \
    -type f -iname "$EXE_NAME" -print -quit 2>/dev/null || true)"
  if [[ -n "$EXISTING_EXE" ]]; then
    GAME_DIR="$(dirname -- "$EXISTING_EXE")"
    say "Найдена существующая игра: $EXISTING_EXE"
    read -r -p "Использовать существующие файлы без повторного скачивания? [Y/n]: " reuse
    [[ "$reuse" =~ ^[NnНн]$ ]] && exit 0
  elif [[ -n "$(find "$DEST" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null)" && ! -f "$DEST/.coinguy-install-marker" ]]; then
    fail "Папка уже существует и не содержит Coin Guy: $DEST. Выбери другую COINGUY_INSTALL_DIR; чужие файлы не затронуты."
  fi
fi
if [[ -f "$DEST/.coinguy-install-marker" && -z "$EXISTING_EXE" ]]; then
  read -r -p "Найдена старая отметка Coin Guy, но исполняемый файл отсутствует. Скачать игру заново? [y/N]: " update
  [[ "$update" =~ ^[YyДд]$ ]] || exit 0
fi
mkdir -p "$(dirname -- "$DEST")"
free_kb="$(df -Pk "$(dirname -- "$DEST")" | awk 'END{print $4}')"
[[ "$free_kb" =~ ^[0-9]+$ && "$free_kb" -ge 4500000 ]] || fail "Нужно не менее 4.5 ГБ свободного места."

# Find the Steam installation that actually contains a logged-in user's config.
STEAM_ROOT=""
PROFILES=()
STEAM_CANDIDATES=(
  "${COINGUY_STEAM_ROOT:-}"
  "$HOME/.local/share/Steam"
  "$HOME/.steam/steam"
  "$HOME/.steam/root"
  "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"
)
for candidate in "${STEAM_CANDIDATES[@]}"; do
  [[ -n "$candidate" && -d "$candidate" ]] || continue
  resolved="$(readlink -f -- "$candidate" 2>/dev/null || true)"
  [[ -n "$resolved" && -d "$resolved/userdata" ]] || continue
  mapfile -t found_profiles < <(find -L "$resolved/userdata" -mindepth 2 -maxdepth 3 -type d -name config -print 2>/dev/null | sort -u)
  if (("${#found_profiles[@]}" > 0)); then
    STEAM_ROOT="$resolved"
    PROFILES=("${found_profiles[@]}")
    break
  fi
done
[[ -n "$STEAM_ROOT" ]] || fail "Не найден профиль Steam с папкой userdata/<SteamID>/config. Открой Steam в Desktop Mode, войди в аккаунт и повтори установку."
[[ -f "$STEAM_ROOT/config/config.vdf" ]] || fail "Не найден файл $STEAM_ROOT/config/config.vdf. Запусти Steam один раз в Desktop Mode и повтори."
say "Найден Steam: $STEAM_ROOT"

if (("${#PROFILES[@]}" == 1)); then
  STEAM_USER_CONFIG="${PROFILES[0]}"
else
  say "Найдено несколько Steam-аккаунтов. Выбери свой:"
  for i in "${!PROFILES[@]}"; do
    label="$(python3 "$SCRIPT_DIR/steam_helper.py" profile-label "$STEAM_ROOT" "${PROFILES[$i]}")"
    printf '  %d) %s\n' "$((i+1))" "$label"
  done
  read -r -p "Номер аккаунта [1]: " pick
  pick="${pick:-1}"
  [[ "$pick" =~ ^[0-9]+$ ]] && ((pick>=1 && pick<=${#PROFILES[@]})) || fail "Неверный номер профиля."
  STEAM_USER_CONFIG="${PROFILES[$((pick-1))]}"
fi
say "Выбран аккаунт: $(python3 "$SCRIPT_DIR/steam_helper.py" profile-label "$STEAM_ROOT" "$STEAM_USER_CONFIG")"

if pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 || pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then
  read -r -p "Steam запущен. Штатно закрыть его перед изменением библиотеки? [Y/n]: " close
  [[ "$close" =~ ^[NnНн]$ ]] && fail "Закрой Steam вручную и запусти установщик повторно."
  if command -v steam >/dev/null 2>&1; then
    steam -shutdown >/dev/null 2>&1 || true
  elif command -v flatpak >/dev/null 2>&1; then
    flatpak kill com.valvesoftware.Steam >/dev/null 2>&1 || true
  fi
  for _ in {1..30}; do
    if ! pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && ! pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then break; fi
    sleep 1
  done
  pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && fail "Steam ещё работает. Изменения не внесены."
fi

if [[ -z "$EXISTING_EXE" ]]; then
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
  EXE_SOURCE="$(find "$WORK/unpacked" -type f -name "$EXE_NAME" -print -quit)"
  [[ -n "$EXE_SOURCE" ]] || fail "В архиве не найдена ожидаемая Windows-сборка."
  GAME_SOURCE="$(dirname -- "$EXE_SOURCE")"

  say "[3/4] Устанавливаю файлы и инструменты восстановления…"
  mkdir -p "$DEST/SteamTools"
  [[ ! -d "$GAME_DIR" ]] || rm -rf -- "$GAME_DIR"
  mv "$GAME_SOURCE" "$GAME_DIR"
else
  say "[1/4] Использую уже установленные файлы игры — повторное скачивание не требуется."
  say "Найденная папка игры: $GAME_DIR"
  mkdir -p "$DEST/SteamTools"
fi
cp "$SCRIPT_DIR/steam_helper.py" "$DEST/SteamTools/steam_helper.py"
rm -rf -- "$DEST/SteamArtwork"
cp -a "$SCRIPT_DIR/artwork" "$DEST/SteamArtwork"
cp "$SCRIPT_DIR/Uninstall-CoinGuy.sh" "$DEST/Uninstall-CoinGuy.sh"
cp "$SCRIPT_DIR/Repair-CoinGuy-Steam.sh" "$DEST/Repair-CoinGuy-Steam.sh"
chmod +x "$DEST/Uninstall-CoinGuy.sh" "$DEST/Repair-CoinGuy-Steam.sh"
printf 'Coin Guy SteamOS install marker\n' > "$DEST/.coinguy-install-marker"

say "[4/4] Добавляю Coin Guy в библиотеку Steam и выбираю Proton Experimental…"
python3 "$DEST/SteamTools/steam_helper.py" add "$STEAM_USER_CONFIG" "$GAME_DIR" "$DEST/SteamArtwork" "$STEAM_ROOT" || fail "Не удалось записать ярлык Steam. Игра и файлы уже сохранены; для повторной попытки запусти: bash \"$DEST/Repair-CoinGuy-Steam.sh\""
cat > "$DEST/README-STEAMOS.txt" <<EOF
Coin Guy — SteamOS
Установлена из официального релиза DarkmasEvgen/CoinGuy.
Ярлык Steam: Coin Guy (сторонняя игра).
Совместимость назначена на Proton Experimental.
Если игра отсутствует в библиотеке: bash "$DEST/Repair-CoinGuy-Steam.sh"
Удаление: bash "$DEST/Uninstall-CoinGuy.sh"
Сохранения и Proton prefix деинсталлятор оставляет.
EOF

say "Регистрация в Steam завершена. Закрывающее окно можно закрыть после проверки."
say "Папка: $DEST"
say "Для повторного добавления в Steam: bash \"$DEST/Repair-CoinGuy-Steam.sh\""
if command -v steam >/dev/null 2>&1; then
  (steam -silent >/dev/null 2>&1 &) || true
elif command -v flatpak >/dev/null 2>&1; then
  (flatpak run com.valvesoftware.Steam -silent >/dev/null 2>&1 &) || true
fi
say "Steam запускается. Открой Библиотека → Все игры → Coin Guy."
