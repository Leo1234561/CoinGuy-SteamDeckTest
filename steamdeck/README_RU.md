# Coin Guy — SteamOS / Steam Deck

Это неофициальный персональный установщик для Steam Deck / SteamOS. Игровые файлы загружаются напрямую из официального релиза DarkmasEvgen; оригинальный репозиторий и файлы игры не меняются.

## Установка одной командой

В Desktop Mode открой Konsole и используй команду со страницы [Steam Deck Edition](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/blob/main/STEAM-DECK-EDITION.md). Она скачивает последний installer Release, проверяет SHA-256, распаковывает его и запускает установку.

## Если игра уже скачана, но не появилась в Steam

Скачай актуальный `CoinGuy-SteamDeck-Installer.zip` из [последнего Release](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases/latest), распакуй ZIP и в Konsole выполни из распакованной папки:

```bash
bash Repair-CoinGuy-Steam.sh "$HOME/Games/CoinGuy"
```

Этот Repair-скрипт **не скачивает игру заново**. Он находит действующий Steam-профиль, безопасно закрывает Steam, повторно регистрирует Coin Guy, назначает Proton Experimental, обновляет artwork и запускает Steam. Если профиль не найден, открой Steam в Desktop Mode и войди в аккаунт.

## Что делает установщик

- Скачивает оригинальный ZIP игры и проверяет SHA-256 и ZIP CRC.
- Устанавливает игру в `~/Games/CoinGuy`.
- Добавляет стороннюю игру в Steam и задаёт Proton Experimental.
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
