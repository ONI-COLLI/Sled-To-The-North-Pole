# Sled to the North Pole

Кооперативная зимняя поездка на санях для Roblox (место 106209136873153). Запуск — 28.12.

## Что где лежит

| Путь | Что это |
|---|---|
| `src/` | Все скрипты игры. Единственный источник правды для кода |
| `default.project.json` | Конфиг Rojo: какая папка `src/` в какой сервис Studio попадает |
| `TZ_Sled_Full.md` | Полное ТЗ одним файлом (собирается из трёх файлов ниже) |
| `TZ_Launch_Split.md` | Кто что делает до запуска, правила работы, календарь |
| `TZ_Mechanics.md` | Механики и каталог запчастей |
| `TZ_Sled_Trip.md`, `GDD_Sled_Trip.md` | Исходное ТЗ и диздок |
| `Models/<Раздел>/manifest.json` | Список моделей раздела: размеры, части, материалы, заметки |
| `Models/<Раздел>/audit.json` | Отчёт проверки моделей |
| `blender/` | Скрипты, которые собирают модели в Blender 4.5 |
| `web/` | Страница 3D-просмотра моделей (без геометрии) |
| `handoff/STUDIO_LOG.md` | Журнал работы в Studio |

Самих моделей (FBX, текстуры, картинки — 1,2 ГБ) в репозитории нет. Они собираются скриптами: `blender --background --factory-startup --python blender/<раздел>_models.py -- Models/<Раздел> render`.

## Соответствие файлов и Studio

| Папка | Сервис в Studio |
|---|---|
| `src/ServerScriptService/Services` | `ServerScriptService.Services` |
| `src/ServerStorage/TrackGen.luau` | `ServerStorage.TrackGen` |
| `src/ReplicatedStorage/Shared` | `ReplicatedStorage.Shared` |
| `src/StarterPlayer/StarterPlayerScripts` | `StarterPlayer.StarterPlayerScripts` |
| `src/StarterPlayer/StarterCharacterScripts` | `StarterPlayer.StarterCharacterScripts` |

Имя файла задаёт тип: `Name.server.luau` — Script, `Name.client.luau` — LocalScript, `Name.luau` — ModuleScript.

В файле места, а не в репозитории, живёт всё остальное: модели, `ServerStorage.SledTemplate`, `ReplicatedStorage.Remotes`, `ReplicatedStorage.Inputs`, `ReplicatedStorage.RunInfo`, свет, рельеф. Rojo их не трогает.

## Как работать

1. Установить Rojo 7 (программу и плагин для Studio).
2. `git clone`, в папке проекта запустить `rojo serve`, в Studio открыть место и нажать Connect в плагине Rojo. Скрипты из `src/` заменят скрипты в Studio.
3. Код править только в файлах. Правка скрипта прямо в Studio пропадёт при следующей синхронизации.
4. Каждая задача — в своей ветке: `opus/<задача>` или `deepseek/<задача>`. В `main` — только через pull request после проверки в Play.

Полные правила — в `TZ_Launch_Split.md`, раздел 2.2.

## Состояние выгрузки

Скрипты выгружены из Studio 15.12. В выгрузку попали правки необязательных лагерей (`TrackGen`, `RunManager`), которые в Play ещё не проверены. Конфиг Rojo после выгрузки не проверен: первая синхронизация — на копии места.
