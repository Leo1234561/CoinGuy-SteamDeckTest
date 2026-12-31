#!/usr/bin/env bash
# Re-add the installed Coin Guy shortcut without downloading the game again.
set -Eeuo pipefail

SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd -- "$(dirname -- "$SELF")" && pwd -P)"
INSTALL_ROOT="${1:-${COINGUY_INSTALL_DIR:-$HOME/Games/CoinGuy}}"
GAME_DIR="$INSTALL_ROOT/CoinGuy-v1.0.0"
EXE_NAME="Coin Guy - A Flarewake Story.exe"
say(){ printf '\n%s\n' "$*"; }
fail(){ printf '\nОШИБКА: %s\n' "$*" >&2; exit 1; }
need(){ command -v "$1" >/dev/null 2>&1 || fail "Не найдена команда: $1"; }

if [[ ! -t 0 ]]; then
  command -v konsole >/dev/null 2>&1 || fail "Открой Konsole в Desktop Mode."
  exec konsole --hold -e bash "$SELF" "$INSTALL_ROOT"
fi
for c in python3 pgrep find readlink; do need "$c"; done
[[ -d "$INSTALL_ROOT" ]] || fail "Каталог установки не найден: $INSTALL_ROOT"

# Accept both the current layout and older installs without our marker file.
if [[ -f "$INSTALL_ROOT/CoinGuy-v1.0.0/$EXE_NAME" ]]; then
  GAME_DIR="$INSTALL_ROOT/CoinGuy-v1.0.0"
elif [[ -f "$INSTALL_ROOT/$EXE_NAME" ]]; then
  GAME_DIR="$INSTALL_ROOT"
else
  FOUND_EXE="$(find "$INSTALL_ROOT" -mindepth 2 -maxdepth 6 -type f -name "$EXE_NAME" -print -quit 2>/dev/null || true)"
  [[ -n "$FOUND_EXE" ]] || fail "В $INSTALL_ROOT не найден файл '$EXE_NAME'. Проверь папку, где находится игра."
  GAME_DIR="$(dirname -- "$FOUND_EXE")"
fi
say "Найдены файлы игры: $GAME_DIR"
if [[ ! -f "$INSTALL_ROOT/.coinguy-install-marker" ]]; then
  say "Старая установка без служебного маркера обнаружена — восстановлю его после регистрации."
fi

# When run from the downloaded installer ZIP, use its current helper and artwork.
if [[ -f "$SCRIPT_DIR/steam_helper.py" && -d "$SCRIPT_DIR/artwork" ]]; then
  HELPER="$SCRIPT_DIR/steam_helper.py"
  ARTWORK="$SCRIPT_DIR/artwork"
  BUNDLE_MODE=1
else
  HELPER="$INSTALL_ROOT/SteamTools/steam_helper.py"
  ARTWORK="$INSTALL_ROOT/SteamArtwork"
  BUNDLE_MODE=0
fi
[[ -f "$HELPER" && -d "$ARTWORK" ]] || fail "Не найдены Steam helper или artwork. Скачай свежий installer ZIP и запусти Repair-CoinGuy-Steam.sh из него."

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
[[ -n "$STEAM_ROOT" ]] || fail "Не найден профиль Steam. Открой Steam в Desktop Mode, войди в аккаунт и повтори."
[[ -f "$STEAM_ROOT/config/config.vdf" ]] || fail "Не найден $STEAM_ROOT/config/config.vdf. Запусти Steam один раз и повтори."
if (("${#PROFILES[@]}" == 1)); then
  USER_CONFIG="${PROFILES[0]}"
else
  say "Найдено несколько Steam-аккаунтов. Выбери свой:"
  for i in "${!PROFILES[@]}"; do
    label="$(python3 "$HELPER" profile-label "$STEAM_ROOT" "${PROFILES[$i]}")"
    printf '  %d) %s\n' "$((i+1))" "$label"
  done
  read -r -p "Номер аккаунта [1]: " pick
  pick="${pick:-1}"
  [[ "$pick" =~ ^[0-9]+$ ]] && ((pick>=1 && pick<=${#PROFILES[@]})) || fail "Неверный номер профиля."
  USER_CONFIG="${PROFILES[$((pick-1))]}"
fi
say "Выбран аккаунт: $(python3 "$HELPER" profile-label "$STEAM_ROOT" "$USER_CONFIG")"

if pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 || pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then
  read -r -p "Steam запущен. Закрыть его штатно перед восстановлением ярлыка? [Y/n]: " close
  [[ "$close" =~ ^[NnНн]$ ]] && fail "Закрой Steam и повтори."
  if command -v steam >/dev/null 2>&1; then steam -shutdown >/dev/null 2>&1 || true
  elif command -v flatpak >/dev/null 2>&1; then flatpak kill com.valvesoftware.Steam >/dev/null 2>&1 || true
  fi
  for _ in {1..30}; do
    if ! pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && ! pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then break; fi
    sleep 1
  done
  pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && fail "Steam ещё работает. Изменения не внесены."
fi

say "Восстанавливаю ярлык Coin Guy в Steam…"
COINGUY_MANIFEST_ROOT="$INSTALL_ROOT" python3 "$HELPER" add "$USER_CONFIG" "$GAME_DIR" "$ARTWORK" "$STEAM_ROOT" || fail "Steam отклонил регистрацию. Ошибка выше сообщает точную причину; исходные shortcuts.vdf/config.vdf сохранены."
printf 'Coin Guy SteamOS install marker\\n' > "$INSTALL_ROOT/.coinguy-install-marker"
if ((BUNDLE_MODE == 1)); then
  mkdir -p "$INSTALL_ROOT/SteamTools"
  cp "$HELPER" "$INSTALL_ROOT/SteamTools/steam_helper.py"
  NEW_ART="$INSTALL_ROOT/.SteamArtwork.new"
  rm -rf "$NEW_ART"
  cp -a "$ARTWORK" "$NEW_ART"
  rm -rf "$INSTALL_ROOT/SteamArtwork"
  mv "$NEW_ART" "$INSTALL_ROOT/SteamArtwork"
  cp "$SCRIPT_DIR/Repair-CoinGuy-Steam.sh" "$INSTALL_ROOT/Repair-CoinGuy-Steam.sh"
  cp "$SCRIPT_DIR/Uninstall-CoinGuy.sh" "$INSTALL_ROOT/Uninstall-CoinGuy.sh"
  [[ ! -f "$SCRIPT_DIR/README_RU.md" ]] || cp "$SCRIPT_DIR/README_RU.md" "$INSTALL_ROOT/README-STEAMOS.txt"
  chmod +x "$INSTALL_ROOT/Repair-CoinGuy-Steam.sh" "$INSTALL_ROOT/Uninstall-CoinGuy.sh"
fi
say "Ярлык Coin Guy повторно добавлен. Перезапускаю Steam…"
if command -v steam >/dev/null 2>&1; then
  (steam -silent >/dev/null 2>&1 &) || true
elif command -v flatpak >/dev/null 2>&1; then
  (flatpak run com.valvesoftware.Steam -silent >/dev/null 2>&1 &) || true
fi
say "Открой Библиотека → Все игры → Coin Guy."
