#!/usr/bin/env python3
"""Manage Coin Guy's non-Steam shortcut on SteamOS."""
import sys, os, re, json, struct, zlib, shutil, datetime
from pathlib import Path
TITLE = "Coin Guy"
# Preserve undocumented bytes Steam stores after the binary KeyValues root.
_SHORTCUTS_TRAILING = b""
EXE_NAME = "Coin Guy - A Flarewake Story.exe"

def cstr(data, pos):
    end = data.find(b"\0", pos)
    if end < 0: raise ValueError("Broken shortcuts.vdf string")
    return data[pos:end].decode("utf-8", "replace"), end + 1

def parse_obj(data, pos):
    fields = []
    while True:
        if pos >= len(data): raise ValueError("Unexpected end of shortcuts.vdf")
        typ = data[pos]; pos += 1
        if typ == 8: return fields, pos
        key, pos = cstr(data, pos)
        if typ == 0: val, pos = parse_obj(data, pos)
        elif typ == 1: val, pos = cstr(data, pos)
        elif typ == 2: val = struct.unpack_from("<i", data, pos)[0]; pos += 4
        elif typ == 3: val = struct.unpack_from("<f", data, pos)[0]; pos += 4
        elif typ in (4, 6): val = data[pos:pos+4]; pos += 4
        elif typ == 5:
            end = pos
            while end + 1 < len(data) and data[end:end+2] != b"\0\0": end += 2
            if end + 1 >= len(data): raise ValueError("Broken UTF-16 string in shortcuts.vdf")
            val = data[pos:end].decode("utf-16le", "replace"); pos = end + 2
        elif typ == 7: val = struct.unpack_from("<Q", data, pos)[0]; pos += 8
        elif typ == 9: val = struct.unpack_from("<q", data, pos)[0]; pos += 8
        else: raise ValueError(f"Unsupported shortcuts.vdf type: {typ}")
        fields.append((key, typ, val))

def encstr(s): return str(s).encode("utf-8") + b"\0"
def enc_fields(fields):
    out = bytearray()
    for key, typ, val in fields:
        out.append(typ); out.extend(encstr(key))
        if typ == 0: out.extend(enc_fields(val)); out.append(8)
        elif typ == 1: out.extend(encstr(val))
        elif typ == 2: out.extend(struct.pack("<i", int(val)))
        elif typ == 3: out.extend(struct.pack("<f", float(val)))
        elif typ in (4, 6): out.extend(bytes(val))
        elif typ == 5: out.extend(str(val).encode("utf-16le") + b"\0\0")
        elif typ == 7: out.extend(struct.pack("<Q", int(val)))
        elif typ == 9: out.extend(struct.pack("<q", int(val)))
        else: raise ValueError(f"Unsupported VDF field type: {typ}")
    return bytes(out)
def get(fields, name, default=None):
    for k, _, v in fields:
        if k == name: return v
    return default

def load_shortcuts(path):
    global _SHORTCUTS_TRAILING
    _SHORTCUTS_TRAILING = b""
    if not path.exists(): return []
    data = path.read_bytes()
    # Steam may create a zero-byte shortcuts.vdf before the first non-Steam game.
    if not data: return []
    if data[0] != 0: raise ValueError("Unknown shortcuts.vdf format; no changes made")
    # Steam may leave zero padding after the root object. It is not part
    # of the KeyValues tree and is safe to ignore when reading.
    name, pos = cstr(data, 1)
    if name.casefold() != "shortcuts":
        raise ValueError(
            f"Unsupported shortcuts.vdf root {name!r}; file left unchanged"
        )
    fields, end = parse_obj(data, pos)
    # Keep undocumented trailing bytes byte-for-byte. Some Steam builds may
    # append private metadata after the KeyValues root.
    _SHORTCUTS_TRAILING = data[end:]
    return fields

def save_shortcuts(path, fields):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\0" + encstr("shortcuts") + enc_fields(fields) + b"\x08" + _SHORTCUTS_TRAILING)

def signed32(n):
    n &= 0xffffffff
    return n if n < 0x80000000 else n - 0x100000000

def add_shortcut(cfg, game_dir):
    exe = (game_dir / EXE_NAME).resolve()
    if not exe.is_file(): raise FileNotFoundError(exe)
    shortcuts_path = cfg / "shortcuts.vdf"
    entries = load_shortcuts(shortcuts_path)
    used, old_id, kept = set(), None, []
    target = str(game_dir.resolve())
    for key, typ, fields in entries:
        if typ == 0:
            appid = get(fields, "appid")
            if isinstance(appid, int): used.add(appid & 0xffffffff)
            start = str(get(fields, "StartDir", "")).strip('"')
            if get(fields, "AppName") == TITLE and start == target and isinstance(appid, int):
                old_id = appid & 0xffffffff
                continue
        kept.append((key, typ, fields))
    appid = old_id or (zlib.crc32((str(exe) + TITLE).encode()) | 0x80000000)
    while appid in used and old_id is None:
        appid = zlib.crc32((str(exe) + TITLE + str(appid)).encode()) | 0x80000000
    fields = [
        ("appid", 2, signed32(appid)), ("AppName", 1, TITLE),
        ("Exe", 1, f'"{exe}"'), ("StartDir", 1, f'"{game_dir.resolve()}"'),
        ("icon", 1, ""), ("ShortcutPath", 1, ""),
        # Steam Deck native 16:10 panel: present the game a 1280x800 fullscreen surface.
        ("LaunchOptions", 1, "gamescope -w 1280 -h 800 -W 1280 -H 800 -f -- %command%"),
        ("IsHidden", 2, 0), ("AllowDesktopConfig", 2, 1), ("AllowOverlay", 2, 1),
        ("OpenVR", 2, 0), ("Devkit", 2, 0), ("DevkitGameID", 1, ""),
        ("DevkitOverrideAppID", 2, 0), ("LastPlayTime", 2, 0), ("FlatpakAppID", 1, ""),
        ("tags", 0, []),
    ]
    next_key = max([int(k) + 1 for k, _, _ in kept if str(k).isdigit()] + [0])
    kept.append((str(next_key), 0, fields))
    save_shortcuts(shortcuts_path, kept)
    return appid

def find_block(text, name, start=0, limit=None):
    if limit is None: limit = len(text)
    for m in re.finditer(r'"' + re.escape(name) + r'"\s*\{', text[start:limit]):
        a = start + m.end() - 1; depth = 0; quote = False; esc = False
        for i in range(a, limit):
            c = text[i]
            if quote:
                if esc: esc = False
                elif c == "\\": esc = True
                elif c == '"': quote = False
            else:
                if c == '"': quote = True
                elif c == "{": depth += 1
                elif c == "}":
                    depth -= 1
                    if depth == 0: return (start + m.start(), a, i)
    return None

def set_proton(config_path, appid, remove=False):
    text = config_path.read_text(encoding="utf-8-sig", errors="replace") if config_path.exists() else ""
    steam = find_block(text, "Steam")
    if not steam:
        if remove: return
        raise ValueError("Steam section not found in config.vdf")
    compat = find_block(text, "CompatToolMapping", steam[1] + 1, steam[2])
    if not compat:
        if remove: return
        text = text[:steam[2]] + '\n                "CompatToolMapping"\n                {\n                }\n' + text[steam[2]:]
        steam = find_block(text, "Steam"); compat = find_block(text, "CompatToolMapping", steam[1] + 1, steam[2])
    app = find_block(text, str(appid), compat[1] + 1, compat[2])
    if remove:
        if app:
            begin = text.rfind("\n", 0, app[0]) + 1
            end = app[2] + 1
            if end < len(text) and text[end] == "\n": end += 1
            text = text[:begin] + text[end:]
    else:
        block = f'"{appid}"\n                {{\n                    "name" "proton_experimental"\n                    "config" ""\n                    "priority" "250"\n                }}'
        if app: text = text[:app[0]] + block + text[app[2]+1:]
        else: text = text[:compat[2]] + "\n                " + block + "\n            " + text[compat[2]:]
    config_path.parent.mkdir(parents=True, exist_ok=True)
    config_path.write_text(text, encoding="utf-8")

def remove_shortcut(cfg, game_dir, appid):
    path = cfg / "shortcuts.vdf"
    entries = load_shortcuts(path)
    target = str(game_dir.resolve()); kept = []; removed = False
    for key, typ, fields in entries:
        if typ == 0:
            aid = get(fields, "appid")
            start = str(get(fields, "StartDir", "")).strip('"')
            if isinstance(aid, int) and (aid & 0xffffffff) == appid and get(fields, "AppName") == TITLE and start == target:
                removed = True; continue
        kept.append((key, typ, fields))
    if removed: save_shortcuts(path, kept)
    return removed

def backup(path):
    if path.exists():
        stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        shutil.copy2(path, path.with_name(path.name + ".backup-coinguy-" + stamp))


def install_artwork(cfg, appid, artwork_dir):
    """Install per-game Steam grid artwork; preserve any pre-existing files."""
    if not artwork_dir or not artwork_dir.is_dir():
        return [], []
    grid = cfg / "grid"
    grid.mkdir(parents=True, exist_ok=True)
    mapping = {
        f"{appid}p.png": "coin_guy_capsule.png",
        f"{appid}.png": "coin_guy_wide.png",
        f"{appid}_hero.png": "coin_guy_hero.png",
        f"{appid}_header.png": "coin_guy_header.png",
        f"{appid}_bigpicture.png": "coin_guy_bigpicture.png",
        f"{appid}_icon.png": "coin_guy_icon.png",
        f"{appid}_logo.png": "coin_guy_logo.png",
    }
    installed, backups = [], []
    for target_name, source_name in mapping.items():
        source = artwork_dir / source_name
        if not source.is_file():
            continue
        target = grid / target_name
        backup_path = grid / (target_name + ".backup-coinguy")
        if target.exists() and not backup_path.exists():
            shutil.copy2(target, backup_path)
            backups.append(str(backup_path))
        elif backup_path.exists():
            backups.append(str(backup_path))
        shutil.copy2(source, target)
        installed.append(str(target))
    return installed, backups


def remove_artwork(manifest):
    for filename in manifest.get("art_files", []):
        path = Path(filename)
        if path.is_file():
            path.unlink()
    for backup_name in manifest.get("art_backups", []):
        backup_path = Path(backup_name)
        suffix = ".backup-coinguy"
        if backup_path.is_file() and backup_path.name.endswith(suffix):
            original = backup_path.with_name(backup_path.name[:-len(suffix)])
            shutil.copy2(backup_path, original)
            backup_path.unlink()


def profile_label(steam_root, cfg):
    """Resolve both legacy 32-bit userdata IDs and SteamID64 profile keys."""
    steam_root = Path(steam_root).expanduser().resolve()
    cfg = Path(cfg).expanduser().resolve()
    steam_id = cfg.parent.name
    loginusers = steam_root / "config" / "loginusers.vdf"
    if loginusers.is_file():
        text = loginusers.read_text(encoding="utf-8-sig", errors="replace")
        users = find_block(text, "users")
        if users:
            candidates = [steam_id]
            # userdata directory names are often legacy 32-bit AccountIDs,
            # while loginusers.vdf is keyed by the corresponding SteamID64.
            if steam_id.isdigit():
                account_id = int(steam_id)
                if 0 <= account_id <= 0xffffffff:
                    candidates.append(str(76561197960265728 + account_id))
            for profile_key in candidates:
                user = find_block(text, profile_key, users[1] + 1, users[2])
                if not user:
                    continue
                section = text[user[1]:user[2] + 1]
                def value(name):
                    match = re.search(r'"' + re.escape(name) + r'"\s*"([^"]*)"', section)
                    return match.group(1) if match else ""
                persona = value("PersonaName")
                account = value("AccountName")
                shown_id = profile_key
                if persona and account and persona.casefold() != account.casefold():
                    return f"{persona} (@{account}) — Steam ID {shown_id}"
                if persona:
                    return f"{persona} — Steam ID {shown_id}"
                if account:
                    return f"@{account} — Steam ID {shown_id}"
    return f"Steam ID {steam_id} (имя не найдено в loginusers.vdf)"

def main():
    if len(sys.argv) < 2:
        raise SystemExit("usage: steam_helper.py add <steam-user-config> <game-dir> <artwork-dir> [steam-root] | remove <steam-user-config> <game-dir> [steam-root]")
    mode = sys.argv[1]
    if mode == "profile-label":
        if len(sys.argv) != 4:
            raise SystemExit("usage: steam_helper.py profile-label <steam-root> <steam-user-config>")
        print(profile_label(sys.argv[2], sys.argv[3]))
        return
    if mode == "add" and len(sys.argv) not in (5, 6):
        raise SystemExit("usage: steam_helper.py add <steam-user-config> <game-dir> <artwork-dir> [steam-root]")
    if mode == "remove" and len(sys.argv) not in (4, 5):
        raise SystemExit("usage: steam_helper.py remove <steam-user-config> <game-dir> [steam-root]")
    if mode not in ("add", "remove"):
        raise SystemExit("mode must be add or remove")
    cfg = Path(sys.argv[2]).expanduser().resolve()
    game_dir = Path(sys.argv[3]).expanduser().resolve()
    manifest_root = os.environ.get("COINGUY_MANIFEST_ROOT", "").strip()
    manifest_path = (Path(manifest_root).expanduser().resolve() / ".coin-guy-install.json"
                     if manifest_root else game_dir.parent / ".coin-guy-install.json")
    if mode == "add" and len(sys.argv) == 6:
        steam_root = Path(sys.argv[5]).expanduser().resolve()
    elif mode == "remove" and len(sys.argv) == 5:
        steam_root = Path(sys.argv[4]).expanduser().resolve()
    else:
        steam_root = cfg.parent.parent.parent
    config = steam_root / "config" / "config.vdf"

    if mode == "add":
        artwork_dir = Path(sys.argv[4]).expanduser().resolve()
        if not config.is_file():
            raise FileNotFoundError(f"Steam config.vdf not found: {config}")
        backup(cfg / "shortcuts.vdf")
        backup(config)
        appid = add_shortcut(cfg, game_dir)
        set_proton(config, appid, False)
        art_files, art_backups = install_artwork(cfg, appid, artwork_dir)
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        manifest_path.write_text(json.dumps({
            "appid": appid,
            "game_dir": str(game_dir),
            "steam_root": str(steam_root),
            "steam_user_config": str(cfg),
            "art_files": art_files,
            "art_backups": art_backups,
        }, indent=2) + "\n", encoding="utf-8")
        print(f"APPID={appid}")
        print(f"STEAM_ROOT={steam_root}")
        print(f"SHORTCUTS_FILE={cfg / 'shortcuts.vdf'}")
        print(f"ARTWORK_FILES={len(art_files)}")
        print("STEAM_REGISTRATION=OK")
    elif mode == "remove":
        if not manifest_path.is_file():
            raise ValueError("Install manifest not found")
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        appid = int(manifest["appid"])
        backup(cfg / "shortcuts.vdf")
        backup(config)
        remove_shortcut(cfg, game_dir, appid)
        set_proton(config, appid, True)
        remove_artwork(manifest)
        print(f"APPID_REMOVED={appid}")
        print(f"ARTWORK_REMOVED={len(manifest.get('art_files', []))}")
    else:
        raise SystemExit("mode must be add or remove")


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print(f"ERROR: {e}", file=sys.stderr)
        raise SystemExit(1)

