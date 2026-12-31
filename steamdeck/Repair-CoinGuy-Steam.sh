#!/usr/bin/env bash
# Re-add the installed Coin Guy shortcut; locate the game automatically when no path is supplied.
set -Eeuo pipefail

SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd -- "$(dirname -- "$SELF")" && pwd -P)"
REQUESTED_ROOT="${1:-${COINGUY_INSTALL_DIR:-}}"
EXE_NAME="Coin Guy - A Flarewake Story.exe"
say(){ printf '\n%s\n' "$*"; }
fail(){ printf '\nОШИБКА: %s\n' "$*" >&2; exit 1; }
need(){ command -v "$1" >/dev/null 2>&1 || fail "Не найдена команда: $1"; }

if [[ ! -t 0 ]]; then
  command -v konsole >/dev/null 2>&1 || fail "Открой Konsole в Desktop Mode."
  if [[ -n "$REQUESTED_ROOT" ]]; then
    exec konsole --hold -e bash "$SELF" "$REQUESTED_ROOT"
  fi
  exec konsole --hold -e bash "$SELF"
fi
for c in python3 pgrep find readlink; do need "$c"; done

# Prefer the current installer bundle; otherwise use the tools copied into the installation.
if [[ -f "$SCRIPT_DIR/steam_helper.py" && -d "$SCRIPT_DIR/artwork" ]]; then
  HELPER="$SCRIPT_DIR/steam_helper.py"
  ARTWORK="$SCRIPT_DIR/artwork"
  BUNDLE_MODE=1
else
  HELPER=""
  ARTWORK=""
  BUNDLE_MODE=0
fi

# Locate the executable instead of assuming that it lives in ~/Games/CoinGuy.
declare -a SEARCH_ROOTS=()
add_root() {
  local candidate="$1" resolved
  [[ -n "$candidate" && -d "$candidate" ]] || return 0
  resolved="$(readlink -f -- "$candidate" 2>/dev/null || true)"
  [[ -n "$resolved" && -d "$resolved" ]] || return 0
  local existing
  for existing in "${SEARCH_ROOTS[@]:-}"; do
    [[ "$existing" == "$resolved" ]] && return 0
  done
  SEARCH_ROOTS+=("$resolved")
}
add_root "$REQUESTED_ROOT"
add_root "$HOME/Games/CoinGuy"
add_root "$HOME/Games"
add_root "$HOME/Downloads"
add_root "$HOME/Desktop"
add_root "$HOME/Documents"
add_root "/run/media/$USER"
add_root "/media/$USER"
add_root "/mnt"

declare -a FOUND_EXES=()
declare -A SEEN_EXES=()
for root in "${SEARCH_ROOTS[@]}"; do
  while IFS= read -r path; do
    [[ -n "$path" && -z "${SEEN_EXES[$path]+x}" ]] || continue
    SEEN_EXES["$path"]=1
    FOUND_EXES+=("$path")
  done < <(
    find "$root" -maxdepth 12 \
      -type d \( -name .cache -o -name shadercache -o -name compatdata -o -name .Trash-1000 \) -prune -o \
      -type f -iname "$EXE_NAME" -print 2>/dev/null
  )
done

if (("${#FOUND_EXES[@]}" == 0)); then
  say "Не удалось найти готовые файлы игры:"
  say "  $EXE_NAME"
  say "Проверены домашняя папка, Games, подключённые SD-карты (/run/media, /media) и /mnt."
  if [[ -n "$REQUESTED_ROOT" ]]; then
    say "Переданный путь: $REQUESTED_ROOT"
  fi

  # A repair bundle is also a complete installer. If the game was never
  # downloaded (or an earlier download was interrupted), continue with a
  # normal installation instead of leaving the user at a dead end.
  if ((BUNDLE_MODE == 1)) && [[ -f "$SCRIPT_DIR/Install-CoinGuy-SteamOS.sh" ]]; then
    INSTALL_TARGET="${COINGUY_INSTALL_DIR:-$HOME/Games/CoinGuy}"
    if [[ -d "$INSTALL_TARGET" ]] && [[ -n "$(find "$INSTALL_TARGET" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null || true)" ]]; then
      base="$HOME/Games/CoinGuy-SteamOS"
      INSTALL_TARGET="$base"
      suffix=2
      while [[ -e "$INSTALL_TARGET" ]] && [[ -n "$(find "$INSTALL_TARGET" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null || true)" ]]; do
        INSTALL_TARGET="$base-$suffix"
        ((suffix+=1))
      done
      say "Папка по умолчанию уже содержит другие файлы. Чтобы ничего не перезаписать, выбрана новая папка:"
    fi
    say "Запускаю полную установку игры."
    say "Игровой архив будет скачан с официального релиза автора (около 435 МБ)."
    say "Папка установки: $INSTALL_TARGET"
    COINGUY_INSTALL_DIR="$INSTALL_TARGET" bash "$SCRIPT_DIR/Install-CoinGuy-SteamOS.sh"
    exit $?
  fi

  fail "Готовые файлы игры не найдены, а полный установщик рядом отсутствует. Запусти Install-CoinGuy-SteamOS.sh из ZIP установщика."
fi

if (("${#FOUND_EXES[@]}" == 1)); then
  FOUND_EXE="${FOUND_EXES[0]}"
else
  say "Найдено несколько копий Coin Guy. Выбери нужную:"
  for i in "${!FOUND_EXES[@]}"; do
    printf '  %d) %s\n' "$((i+1))" "${FOUND_EXES[$i]}"
  done
  read -r -p "Номер копии [1]: " pick
  pick="${pick:-1}"
  [[ "$pick" =~ ^[0-9]+$ ]] && ((pick>=1 && pick<=${#FOUND_EXES[@]})) || fail "Неверный номер копии."
  FOUND_EXE="${FOUND_EXES[$((pick-1))]}"
fi

GAME_DIR="$(dirname -- "$FOUND_EXE")"
if [[ "$(basename -- "$GAME_DIR")" == "CoinGuy-v1.0.0" ]]; then
  INSTALL_ROOT="$(dirname -- "$GAME_DIR")"
elif [[ -n "$REQUESTED_ROOT" && -d "$REQUESTED_ROOT" && "$FOUND_EXE" == "$(readlink -f -- "$REQUESTED_ROOT")/"* ]]; then
  INSTALL_ROOT="$(readlink -f -- "$REQUESTED_ROOT")"
elif [[ -f "$GAME_DIR/.coin-guy-install.json" || -f "$GAME_DIR/.coinguy-install-marker" || -d "$GAME_DIR/SteamTools" ]]; then
  INSTALL_ROOT="$GAME_DIR"
else
  INSTALL_ROOT="$GAME_DIR"
fi
say "Найдены файлы игры: $FOUND_EXE"
say "Каталог файлов игры: $GAME_DIR"
say "Каталог служебных файлов: $INSTALL_ROOT"

if ((BUNDLE_MODE == 0)); then
  HELPER="$INSTALL_ROOT/SteamTools/steam_helper.py"
  ARTWORK="$INSTALL_ROOT/SteamArtwork"
fi
[[ -f "$HELPER" && -d "$ARTWORK" ]] || fail "Не найдены Steam helper или artwork. Запусти Repair из свежего ZIP установщика."
for asset in coin_guy_capsule.png coin_guy_wide.png coin_guy_hero.png coin_guy_header.png coin_guy_bigpicture.png coin_guy_icon.png coin_guy_logo.png; do
  [[ -s "$ARTWORK/$asset" ]] || fail "В архиве отсутствует artwork/$asset"
done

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

say "Восстанавливаю ярлык Coin Guy в Steam…"
mkdir -p "$INSTALL_ROOT"
COINGUY_MANIFEST_ROOT="$INSTALL_ROOT" python3 "$HELPER" add "$USER_CONFIG" "$GAME_DIR" "$ARTWORK" "$STEAM_ROOT" || fail "Steam отклонил регистрацию. Ошибка выше сообщает причину; исходные shortcuts.vdf/config.vdf сохранены."
printf 'Coin Guy SteamOS install marker\n' > "$INSTALL_ROOT/.coinguy-install-marker"

if ((BUNDLE_MODE == 1)); then
  mkdir -p "$INSTALL_ROOT/SteamTools"
  cp "$HELPER" "$INSTALL_ROOT/SteamTools/steam_helper.py"
  NEW_ART="$INSTALL_ROOT/.SteamArtwork.new"
  rm -rf -- "$NEW_ART"
  cp -a "$ARTWORK" "$NEW_ART"
  rm -rf -- "$INSTALL_ROOT/SteamArtwork"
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
