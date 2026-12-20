<div align="center">

<img src="https://visitor-badge.laobi.icu/badge?page_id=dashnatn.zapret-fortnite" alt="visitors" />

# dashnatn/zapret-fortnite

Форк [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube), который чинит ошибки подбора матчей в **Fortnite** из-за ограничений РКН.

</div>

> [!IMPORTANT]
> Все исполняемые файлы в [`bin`](./bin) и скрипты в [`lua`](./lua) взяты напрямую из [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) `2.0.0`. Оригинальные стратегии `general*.bat` подтягиваются прямо с GitHub при установке.

> [!WARNING]
>
> ### АНТИВИРУСЫ
> WinDivert может вызвать реакцию антивируса - это инструмент для перехвата и фильтрации трафика, необходимый для работы zapret. Добавьте папку в исключения антивируса, если файл `WinDivert64.sys` попадает в карантин.

## Использование

1. Включите Безопасный DNS (Secure DNS) в Windows 11 или браузере (например, `https://dns.google/dns-query`).
2. Скачайте архив со [страницы последнего релиза](https://github.com/dashnatn/zapret-fortnite/releases/latest).
3. Распакуйте в папку **без кириллицы и спецсимволов** в пути (например, `C:\zapret-fortnite`).
4. Запустите **`zapret-fortnite.bat`** (права администратора запросятся автоматически).
   - Узнать рабочую стратегию для Fortnite: **`Run Diagnostics`** (проверит систему и прогонит все оригинальные стратегии по серверам Epic Games / Fortnite EU).
   - Поставить на автозапуск: **`Install Service`** -> выберите нужный батник.
