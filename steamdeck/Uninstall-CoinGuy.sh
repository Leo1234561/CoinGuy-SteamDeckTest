#!/usr/bin/env bash
# Removes only Coin Guy files and its own Steam shortcut/Proton mapping.
set -Eeuo pipefail

SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
ROOT="$(cd -- "$(dirname -- "$SELF")" && pwd -P)"
MANIFEST="$ROOT/.coin-guy-install.json"
EXE_NAME="Coin Guy - A Flarewake Story.exe"
HELPER="$ROOT/SteamTools/steam_helper.py"
[[ -f "$HELPER" ]] || HELPER="$ROOT/steam_helper.py"

manifest_value() {
  python3 - "$MANIFEST" "$1" <<'PY'
import json, sys
try:
    value = json.load(open(sys.argv[1], encoding="utf-8")).get(sys.argv[2], "")
    print(value if isinstance(value, str) else "")
except Exception:
    print("")
PY
}

GAME_DIR="$(manifest_value game_dir)"
[[ -n "$GAME_DIR" ]] || GAME_DIR="$ROOT/CoinGuy-v1.0.0"
MANIFEST_STEAM_ROOT="$(manifest_value steam_root)"
MANIFEST_USER_CONFIG="$(manifest_value steam_user_config)"
MARKER="$ROOT/.coinguy-install-marker"

say(){ printf '\n%s\n' "$*"; }
fail(){ printf '\nОШИБКА: %s\n' "$*" >&2; exit 1; }

if [[ "${1:-}" == "--help" ]]; then
  echo "Запуск: ./Uninstall-CoinGuy.sh — удаляет игру, её ярлык Steam и Proton mapping. Сохранения и Proton prefix остаются."
  exit 0
fi
if [[ ! -t 0 ]]; then
  command -v konsole >/dev/null 2>&1 || fail "Открой Konsole в Desktop Mode."
  exec konsole --hold -e bash "$SELF" --terminal
fi
command -v python3 >/dev/null 2>&1 || fail "Не найден python3."
[[ -f "$HELPER" ]] || fail "Не найден Steam helper: $HELPER"
[[ -f "$MANIFEST" || -f "$MARKER" ]] || fail "Не найдены данные установки Coin Guy; отмена для защиты файлов."
[[ -f "$GAME_DIR/$EXE_NAME" ]] || fail "Не найдены файлы игры в '$GAME_DIR'; ничего не удалено."

GAME_DIR="$(readlink -f -- "$GAME_DIR")"
[[ "$ROOT" != "/" && "$ROOT" != "$HOME" && "$ROOT" != "$HOME/Games" ]] || fail "Небезопасный путь установки: $ROOT"
[[ "$GAME_DIR" != "/" && "$GAME_DIR" != "$HOME" && "$GAME_DIR" != "$HOME/Games" ]] || fail "Небезопасный каталог игры: $GAME_DIR"

say "Будет удалена Coin Guy, её ярлык Steam, её обложки и только её Proton mapping. Сохранения и Proton prefix останутся."
read -r -p "Продолжить удаление? [y/N]: " answer
[[ "$answer" =~ ^[YyДд]$ ]] || exit 0

# Prefer the exact Steam installation recorded during setup, then fall back
# to common SteamOS locations for older manifests.
STEAM_ROOT=""
declare -a STEAM_CANDIDATES=(
  "$MANIFEST_STEAM_ROOT"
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
  if [[ -d "$resolved/config" ]]; then STEAM_ROOT="$resolved"; break; fi
done
[[ -n "$STEAM_ROOT" ]] || fail "Steam не найден; файлы игры не удалены."

USER_CONFIG=""
if [[ -n "$MANIFEST_USER_CONFIG" && -d "$MANIFEST_USER_CONFIG" ]]; then
  saved_config="$(readlink -f -- "$MANIFEST_USER_CONFIG" 2>/dev/null || true)"
  case "$saved_config" in
    "$STEAM_ROOT"/userdata/*/config) USER_CONFIG="$saved_config" ;;
  esac
fi

if [[ -z "$USER_CONFIG" ]]; then
  mapfile -t PROFILES < <(find -L "$STEAM_ROOT/userdata" -mindepth 2 -maxdepth 3 -type d -name config -print 2>/dev/null | sort -u)
  (("${#PROFILES[@]}")) || fail "Не найдены профили Steam; файлы игры не удалены."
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
fi
say "Используется Steam-профиль: $(python3 "$HELPER" profile-label "$STEAM_ROOT" "$USER_CONFIG")"

steam_running() {
  pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 || pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1
}
if steam_running; then
  read -r -p "Steam запущен. Закрыть штатно перед удалением? [Y/n]: " close
  [[ "$close" =~ ^[NnНн]$ ]] && fail "Закрой Steam и повтори удаление."
  if command -v steam >/dev/null 2>&1; then steam -shutdown >/dev/null 2>&1 || true; fi
  if command -v flatpak >/dev/null 2>&1; then flatpak kill com.valvesoftware.Steam >/dev/null 2>&1 || true; fi
  for _ in {1..30}; do
    steam_running || break
    sleep 1
  done
  steam_running && fail "Steam ещё работает; файлы игры не удалены."
fi

say "Удаляю Coin Guy из библиотеки Steam и снимаю её Proton mapping…"
COINGUY_MANIFEST_ROOT="$ROOT" python3 "$HELPER" remove "$USER_CONFIG" "$GAME_DIR" "$STEAM_ROOT" || fail "Не удалось безопасно удалить запись Steam; игровые файлы оставлены."

say "Удаляю установленные файлы Coin Guy…"
rm -rf -- "$GAME_DIR"
rm -rf -- "$ROOT/SteamTools" "$ROOT/SteamArtwork"
rm -f -- "$ROOT/Uninstall-CoinGuy.sh" "$ROOT/Repair-CoinGuy-Steam.sh" "$ROOT/.coin-guy-install.json" "$ROOT/.coinguy-install-marker" "$ROOT/README-STEAMOS.txt"
rmdir -- "$ROOT" 2>/dev/null || true
say "Готово. Ярлык и обложки Coin Guy удалены. Другие игры, сохранения и Proton prefix не затронуты."
