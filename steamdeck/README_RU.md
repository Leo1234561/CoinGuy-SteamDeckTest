# Coin Guy — SteamOS / Steam Deck

Это неофициальный персональный установщик для Steam Deck / SteamOS. Игровые файлы загружаются напрямую из официального релиза DarkmasEvgen; оригинальный репозиторий и файлы игры не меняются.

## Установка одной командой

В Desktop Mode открой Konsole и используй команду со страницы [Steam Deck Edition](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/blob/main/STEAM-DECK-EDITION.md). Она скачивает последний installer Release, проверяет SHA-256, распаковывает его и запускает установку.

## Если игра уже скачана, но не появилась в Steam

Не скачивай игровую сборку повторно. В Desktop Mode открой Konsole и вставь команду:

```bash
(
tmp="$(mktemp -d)" &&
trap 'rm -rf "$tmp"' EXIT &&
curl -fL --retry 3 --retry-all-errors --connect-timeout 20 https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases/latest/download/CoinGuy-SteamDeck-Installer.zip -o "$tmp/CoinGuy-SteamDeck-Installer.zip" &&
curl -fL --retry 3 --retry-all-errors --connect-timeout 20 https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases/latest/download/CoinGuy-SteamDeck-Installer.zip.sha256 -o "$tmp/CoinGuy-SteamDeck-Installer.zip.sha256" &&
(cd "$tmp" && sha256sum -c CoinGuy-SteamDeck-Installer.zip.sha256) &&
unzip -q "$tmp/CoinGuy-SteamDeck-Installer.zip" -d "$tmp/installer" &&
bash "$tmp/installer/Repair-CoinGuy-Steam.sh"
)
```

Она скачивает только ZIP установщика с правильным именем файла, проверяет SHA-256 и запускает Repair без жёстко заданного пути. Игра автоматически ищется в домашней папке и на подключённых накопителях. При выборе показываются имена Steam-аккаунтов (PersonaName и AccountName) из `loginusers.vdf`, а не только номера.
## Что делает установщик

- Скачивает оригинальный ZIP игры и проверяет SHA-256 и ZIP CRC.
- Устанавливает игру в `~/Games/CoinGuy`.
- Добавляет стороннюю игру в Steam и задаёт Proton Experimental; запуск использует стандартный механизм Steam без дополнительной Gamescope-обёртки.
- Устанавливает отдельные capsule, wide, hero, header, Big Picture, icon и прозрачный logo artwork.
- Сохраняет резервные копии Steam-конфигурации и старых обложек.
- Устанавливает скрипты восстановления и удаления.

Установщик не требует `sudo`. Steam должен быть установлен и хотя бы один раз запущен; требуется около 4.5 ГБ свободного места.

## Установка из уже скачанного ZIP

1. Распакуй `CoinGuy-SteamDeck-Installer.zip`.
2. Открой Konsole в распакованной папке.
3. Выполни:

   ```bash
   bash Install-CoinGuy-SteamOS.sh
   ```

## Удаление

В Konsole выполни:

```bash
bash "$HOME/Games/CoinGuy/Uninstall-CoinGuy.sh"
```

Игра и её запись/оформление удаляются, предыдущие обложки восстанавливаются. Сохранения и Proton prefix остаются.

## Источники

- [Последний GitHub Release установщика](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases/latest)
- [Инструкция Steam Deck Edition](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/blob/main/STEAM-DECK-EDITION.md)
- [Оригинальный релиз игры](https://github.com/DarkmasEvgen/CoinGuy/releases/latest)
