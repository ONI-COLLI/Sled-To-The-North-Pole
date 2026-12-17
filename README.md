# Sled to the North Pole

Кооперативная зимняя поездка на санях для Roblox (место 106209136873153). Запуск — 28.12.

## Что где лежит

| Путь | Что это |
|---|---|
| `src/` | Все скрипты игры. Единственный источник правды для кода |
| `tools/` | Сверка скриптов `src/` со скриптами в Studio |
| `TZ_Sled_Full.md` | Полное ТЗ одним файлом (собирается из трёх файлов ниже) |
| `TZ_Launch_Split.md` | Кто что делает до запуска, правила работы, календарь |
| `TZ_GUI.md` | Кнопки и элементы интерфейса: задачи DeepSeek |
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

В файле места, а не в репозитории, живёт всё остальное: модели, `ServerStorage.SledTemplate`, `ReplicatedStorage.Remotes`, `ReplicatedStorage.Inputs`, `ReplicatedStorage.RunInfo`, свет, рельеф.

## Как работать

Rojo не используется. Скрипты переносит в Studio через MCP та модель, которая их изменила.

1. Каждая задача — в своей ветке: `opus/<задача>` или `deepseek/<задача>`. В `main` — только через pull request после проверки в Play.
2. Каждая правка делается дважды: в файле `src/` и в скрипте Studio той же заменой.
3. Сверка перед pull request и после слияния:
   - выполнить в Studio `tools/studio_sums.luau` через `execute_luau`, вывод сохранить в файл;
   - `python tools/check_sync.py <файл>` — расхождений должно быть 0.
4. Файл места сохраняет только Opus.

Полные правила — в `TZ_Launch_Split.md`, раздел 2.2.

## Состояние

15.12: `src/` и Studio совпадают по всем 24 скриптам (сверка `tools/check_sync.py`). В коде есть правки необязательных лагерей (`TrackGen`, `RunManager`), которые в Play ещё не проверены.
