#!/usr/bin/env bash
# Removes only Coin Guy files and its own Steam shortcut/Proton mapping.
set -Eeuo pipefail
SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
ROOT="$(cd -- "$(dirname -- "$SELF")" && pwd -P)"
MANIFEST="$ROOT/.coin-guy-install.json"
GAME_DIR="$(python3 - "$MANIFEST" <<'PY'
import json,sys
try:
    print(json.load(open(sys.argv[1], encoding="utf-8")).get("game_dir", ""))
except Exception:
    print("")
PY
)"
[[ -n "$GAME_DIR" ]] || GAME_DIR="$ROOT/CoinGuy-v1.0.0"
HELPER="$ROOT/SteamTools/steam_helper.py"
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
[[ -f "$MARKER" && -f "$HELPER" && -f "$GAME_DIR/Coin Guy - A Flarewake Story.exe" ]] || fail "Не найдена отметка установки Coin Guy; отмена для защиты файлов."
[[ "$ROOT" != "/" && "$ROOT" != "$HOME" && "$ROOT" != "$HOME/Games" ]] || fail "Небезопасный путь установки."
say "Будет удалена Coin Guy, её ярлык Steam, её обложки и только её Proton mapping. Ранее существовавшие обложки будут восстановлены; другие игры, сохранения и Proton prefix останутся."
read -r -p "Продолжить удаление? [y/N]: " answer
[[ "$answer" =~ ^[YyДд]$ ]] || exit 0

STEAM_ROOT=""
for candidate in "${COINGUY_STEAM_ROOT:-}" "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.steam/root" "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"; do
  [[ -n "$candidate" && -d "$candidate" ]] || continue
  resolved="$(readlink -f -- "$candidate" 2>/dev/null || true)"
  [[ -n "$resolved" && -d "$resolved/userdata" ]] || continue
  mapfile -t found_profiles < <(find -L "$resolved/userdata" -mindepth 2 -maxdepth 3 -type d -name config -print 2>/dev/null | sort -u)
  if (("${#found_profiles[@]}" > 0)); then STEAM_ROOT="$resolved"; break; fi
done
[[ -n "$STEAM_ROOT" ]] || fail "Steam не найден; файлы игры не удалены."
USER_CONFIG="$(python3 - "$MANIFEST" <<'PY'
import json,sys
try: print(json.load(open(sys.argv[1], encoding='utf-8')).get('steam_user_config',''))
except Exception: print('')
PY
)"
if [[ -z "$USER_CONFIG" || ! -d "$USER_CONFIG" ]]; then
  mapfile -t PROFILES < <(find -L "$STEAM_ROOT/userdata" -mindepth 2 -maxdepth 3 -type d -name config -print | sort)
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
say "Выбран аккаунт: $(python3 "$HELPER" profile-label "$STEAM_ROOT" "$USER_CONFIG")"
fi
if pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 || pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then
  read -r -p "Steam запущен. Закрыть штатно? [Y/n]: " close
  [[ "$close" =~ ^[NnНн]$ ]] && fail "Закрой Steam и повтори удаление."
  if command -v steam >/dev/null 2>&1; then steam -shutdown >/dev/null 2>&1 || true
  elif command -v flatpak >/dev/null 2>&1; then flatpak kill com.valvesoftware.Steam >/dev/null 2>&1 || true; fi
  for _ in {1..30}; do
    if ! pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && ! pgrep -u "$(id -u)" -f steamwebhelper >/dev/null 2>&1; then break; fi
    sleep 1
  done
  pgrep -u "$(id -u)" -x steam >/dev/null 2>&1 && fail "Steam ещё работает; файлы не удалены."
fi
say "Удаляю Coin Guy из библиотеки Steam и снимаю её Proton mapping…"
COINGUY_MANIFEST_ROOT="$ROOT" python3 "$HELPER" remove "$USER_CONFIG" "$GAME_DIR" "$STEAM_ROOT" || fail "Не удалось безопасно удалить запись Steam; игровые файлы оставлены."
say "Удаляю установленные файлы Coin Guy…"
rm -rf -- "$GAME_DIR" "$ROOT/SteamTools" "$ROOT/SteamArtwork" "$ROOT/Uninstall-CoinGuy.sh" "$ROOT/Repair-CoinGuy-Steam.sh" "$ROOT/.coin-guy-install.json" "$ROOT/.coinguy-install-marker" "$ROOT/README-STEAMOS.txt"
rmdir -- "$ROOT" 2>/dev/null || true
say "Готово. Другие ярлыки Steam, игры, сохранения и Proton prefix не затронуты."
