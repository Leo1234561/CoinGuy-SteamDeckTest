# Coin Guy — SteamOS / Steam Deck

Это неофициальный персональный установщик для Steam Deck / SteamOS. Игровые файлы загружаются напрямую из официального релиза DarkmasEvgen; оригинальный репозиторий и файлы игры не меняются.

## Установка одной командой из Konsole

Переключись в Desktop Mode, открой Konsole и используй команду со страницы [Steam Deck Edition](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/blob/main/STEAM-DECK-EDITION.md). Она скачивает последний installer Release, проверяет SHA-256, распаковывает его и запускает установку.

## Установка из уже скачанного ZIP

1. Распакуй `CoinGuy-SteamDeck-Installer.zip`.
2. Открой Konsole в распакованной папке.
3. Выполни:

   ```bash
   bash Install-CoinGuy-SteamOS.sh
   ```

4. Подтверди установку; при необходимости выбери Steam-профиль.
5. Перезапусти Steam и найди Coin Guy в библиотеке.

## Что делает установщик

- Скачивает оригинальный ZIP игры и проверяет SHA-256 и ZIP CRC.
- Устанавливает игру в `~/Games/CoinGuy`.
- Добавляет стороннюю игру в Steam и задаёт Proton Experimental.
- Устанавливает отдельные library capsule, wide, hero, header, Big Picture, icon и прозрачный logo artwork.
- Сохраняет резервные копии Steam-конфигурации и старых обложек.
- Устанавливает деинсталлятор.

Установщик не требует `sudo`. Steam должен быть установлен и хотя бы один раз запущен; требуется около 4.5 ГБ свободного места.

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
