# Coin Guy — Steam Deck Edition

Неофициальный персональный форк с установщиком для Steam Deck / SteamOS. Игровые файлы скачиваются из [официального релиза автора](https://github.com/DarkmasEvgen/CoinGuy/releases/latest); оригинальный репозиторий не изменяется.

## Установка одной командой

Переключись в **Desktop Mode**, открой Konsole и вставь команду целиком. Она скачает последний GitHub Release, проверит SHA-256, распакует установщик, запустит его и удалит временные файлы:

```bash
(
tmp="$(mktemp -d)" &&
trap 'rm -rf "$tmp"' EXIT &&
curl -fL --retry 3 --retry-all-errors --connect-timeout 20 https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases/latest/download/CoinGuy-SteamDeck-Installer.zip -o "$tmp/CoinGuy-SteamDeck-Installer.zip" &&
curl -fL --retry 3 --retry-all-errors --connect-timeout 20 https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases/latest/download/CoinGuy-SteamDeck-Installer.zip.sha256 -o "$tmp/CoinGuy-SteamDeck-Installer.zip.sha256" &&
(cd "$tmp" && sha256sum -c CoinGuy-SteamDeck-Installer.zip.sha256) &&
unzip -q "$tmp/CoinGuy-SteamDeck-Installer.zip" -d "$tmp/installer" &&
cd "$tmp/installer" &&
bash Install-CoinGuy-SteamOS.sh
)
```

Команда не требует `sudo`. Установщик попросит подтвердить установку и при наличии нескольких Steam-профилей покажет имена аккаунтов для выбора. Если Steam открыт, он предложит штатно закрыть его на время изменения библиотеки.

## Если игра скачалась, но не добавилась в Steam

Для восстановления **не нужно скачивать игровую сборку повторно**. В Desktop Mode открой Konsole и вставь эту команду целиком:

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

Архив установщика и файл SHA-256 скачиваются под одинаковыми с их содержимым именами. После проверки Repair-скрипт автоматически ищет Coin Guy в домашней папке, стандартных каталогах Games и на подключённых SD-картах (/run/media, /media, /mnt), затем повторно добавляет ярлык, настраивает Proton Experimental и режим 1280×800 (16:10), ставит оформление и запускает Steam. Путь вручную указывать не нужно. Если найдено несколько копий, скрипт попросит выбрать нужную. Если ни одной копии нет, Repair автоматически запускает полную установку из того же ZIP и скачивает игровой архив автора (около 435 МБ); существующие посторонние файлы не перезаписываются — при необходимости выбирается новая папка.

При выборе профиля показываются PersonaName и имя аккаунта Steam из `config/loginusers.vdf`, а не только номер и путь. Если Steam не сохранил имя в этом файле, будет показан Steam ID с пояснением.
## Скачать вручную

Открой [последний GitHub Release](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases/latest) и скачай:
- `CoinGuy-SteamDeck-Installer.zip` — установщик, вспомогательный скрипт, деинсталлятор и готовые обложки.
- `CoinGuy-SteamDeck-Installer.zip.sha256` — контрольная сумма архива.

После распаковки архива открой Konsole в его папке и выполни `bash Install-CoinGuy-SteamOS.sh`.

## Что делает установщик

- Загружает ZIP игры с [официального GitHub-релиза](https://github.com/DarkmasEvgen/CoinGuy/releases/latest).
- Проверяет SHA-256 игрового архива и целостность ZIP перед установкой.
- Устанавливает игру в `~/Games/CoinGuy` (можно изменить через `COINGUY_INSTALL_DIR`).
- Добавляет игру в библиотеку Steam как стороннюю.
- Выбирает Proton Experimental и запускает игру через Gamescope с полноэкранной поверхностью 1280×800 (16:10) для экрана Steam Deck.
- Устанавливает отдельные capsule, wide, hero, header, Big Picture и icon-изображения, а также прозрачный логотип.
- Создаёт резервные копии конфигурации Steam и ранее существовавших обложек.
- Устанавливает скрипт восстановления ярлыка Steam и деинсталлятор.

## Удаление

Запусти через Konsole:

```bash
bash "$HOME/Games/CoinGuy/Uninstall-CoinGuy.sh"
```

Деинсталлятор удаляет установленную игру и оформление форка, восстанавливает прежние обложки из резервных копий. Сохранения и Proton prefix оставляет.

## Форматы оформления

- Library Capsule — 600×900.
- Wide capsule — 920×430.
- Library Hero — 3840×1240, без отдельного логотипа поверх фонового изображения.
- Library Header — 920×430.
- Big Picture artwork — 1920×1080.
- Icon — 256×256.
- Logo — прозрачный PNG 1280×720.
- Дополнительные store-кропы: Header 920×430, Small 462×174, Main 1232×706 и Vertical 748×896.

Размеры соответствуют библиотечным требованиям Steamworks для capsule, header, hero и logo; дополнительные store-варианты предназначены для самостоятельного использования. Это оформление для личной библиотеки, не Steam Store listing и не официальный релиз автора.

## Ограничения и безопасность

- Нужен Desktop Mode, Steam должен быть установлен и хотя бы один раз запущен, свободное место — около 4.5 ГБ.
- Установщик не требует `sudo`, не записывает ничего в оригинальный репозиторий и скачивает игру с официального источника.

## Ссылки

- [Репозиторий форка](https://github.com/Leo1234561/CoinGuy-SteamDeckTest)
- [Исходники установщика](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/tree/main/steamdeck)
- [GitHub Releases](https://github.com/Leo1234561/CoinGuy-SteamDeckTest/releases)
- [Официальный релиз игры](https://github.com/DarkmasEvgen/CoinGuy/releases/latest)
