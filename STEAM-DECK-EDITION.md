# Coin Guy — Steam Deck Edition

Неофициальный персональный форк с установщиком для Steam Deck / SteamOS. Игровые файлы скачиваются из [официального релиза автора](https://github.com/DarkmasEvgen/CoinGuy/releases/latest); оригинальный репозиторий не изменяется.

## Установка одной командой

Переключись в **Desktop Mode**, открой Konsole и выполни:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Leo1234561/CoinGuy-SteamDeckTest/steamdeck-installer/steamdeck/Install-CoinGuy-SteamOS.sh)
```

> Примечание: установщик проверяет наличие папки `artwork` рядом с собой. Для запуска по прямой ссылке используйте загрузку полного архива форка командой ниже — так все необходимые файлы будут рядом.

### Надёжный запуск из полного ZIP

```bash
tmp="$(mktemp -d)" && curl -fL https://github.com/Leo1234561/CoinGuy-SteamDeckTest/archive/refs/heads/steamdeck-installer.zip -o "$tmp/fork.zip" && unzip -q "$tmp/fork.zip" -d "$tmp" && cd "$tmp/CoinGuy-SteamDeckTest-steamdeck-installer/steamdeck" && bash Install-CoinGuy-SteamOS.sh
```

## Что делает установщик

- Загружает ZIP игры с официального GitHub-релиза.
- Проверяет SHA-256 и целостность ZIP перед установкой.
- Устанавливает игру в `~/Games/CoinGuy` (можно изменить через `COINGUY_INSTALL_DIR`).
- Добавляет игру в библиотеку Steam как стороннюю.
- Выбирает Proton Experimental.
- Устанавливает обложки и отдельный логотип из комплекта `artwork`.
- Создаёт резервные копии конфигурации Steam перед изменениями.
- Устанавливает скрипт деинсталляции.

## Пошаговая установка

1. На Steam Deck нажми кнопку питания и выбери **Switch to Desktop**.
2. Открой приложение **Konsole**.
3. Выполни команду надёжного запуска из полного ZIP.
4. Подтверди установку и, если требуется, выбери профиль Steam.
5. После завершения перезапусти Steam и найди Coin Guy в библиотеке.

## Удаление

Запусти через Konsole:

```bash
bash "$HOME/Games/CoinGuy/Uninstall-CoinGuy.sh"
```

Деинсталлятор удаляет установленную игру и оформление форка, восстанавливает прежние обложки из резервных копий. Сохранения и Proton prefix оставляет.

## Ограничения и безопасность

- Нужен Desktop Mode, установленный/запущенный хотя бы один раз Steam и около 4.5 ГБ свободного места.
- Установщик не требует `sudo`.
- Перед запуском проверь содержимое скриптов и скачивай форк только из этого репозитория.
- Это сторонний установщик SteamOS, не официальный релиз автора игры.

## Ссылки

- [Репозиторий форка](https://github.com/Leo1234561/CoinGuy-SteamDeckTest)
- [Ветка Steam Deck Installer](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/tree/steamdeck-installer)
- [Файлы установщика](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/tree/steamdeck-installer/steamdeck)
- [Официальный релиз игры](https://github.com/DarkmasEvgen/CoinGuy/releases/latest)
- [Pull Request #1](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/pull/1)

