# GUI-1 — общий модуль Ui и уборка наложений

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-1`
Статус: **код написан; в Play и на скриншотах 1280×720 / 1920×1080 не проверено.**

## Что сделано

### Новый файл `src/ReplicatedStorage/Shared/Ui.luau`

Экспортирует:

- `Ui.Font = Enum.Font.FredokaOne`;
- `Ui.Colors` — `Dark 30,42,56`, `Blue 21,101,192`, `Green 67,160,71`, `Orange 255,160,0`, `Red 198,40,40`, `Gold 255,193,7`, `Grey 176,190,197`, `White`, `Row`;
- `Ui.label(parent, text, size?, props?)` — `TextLabel` без фона, шрифт `FredokaOne`;
- `Ui.pill(parent, size, pos?, anchor?)` — тёмная плашка, прозрачность 0.15, скругление;
- `Ui.bar(parent, props?)` — возвращает `back, fill`, полоска с заливкой;
- `Ui.button(parent, text, color?, props?)` — кнопка не ниже 44 px, скругление 8, hover-подсветка, без `AutoButtonColor`;
- `Ui.window(gui, title, opts?)` — окно с заголовком, `CloseButton` 44×44, атрибутом `Menu = true` на самом кадре; по умолчанию 420×360, `BackgroundTransparency = 0.05`;
- `Ui.autoScale(gui)` — `UIScale` по `clamp(min(X/1280, Y/720), 0.6, 1.2)` с обновлением по `ViewportSize`;
- `Ui.openWindow(gui, win)` — закрывает все остальные окна (реестр + все `Menu`-кадры в `PlayerGui`) и показывает `win`;
- `Ui.closeAll()` — закрывает все окна;
- `Ui.isMenuOpen()` — есть ли видимое окно с `Menu = true`.

### Исправлено в своём файле

`src/StarterPlayer/StarterPlayerScripts/OnFootHUD.client.luau`:

- подключён `Shared.Ui`;
- в `Heartbeat` при `Ui.isMenuOpen()` скрываются `waitLabel` и `arrow` — плашка `Sled 21 m` больше не рисуется поверх кнопки `Sled parts` в верстаке.

## Точные правки для файлов Opus

### `StarterPlayer/StarterPlayerScripts/SledController.client.luau`

1. После `local Config = require(ReplicatedStorage.Shared.Config)` добавить:

```lua
local Ui = require(ReplicatedStorage.Shared.Ui)
```

2. Заменить строку `local hpIcon = ...` (район строки 63) на:

```lua
local hpIcon = Instance.new("TextLabel"); hpIcon.Size = UDim2.fromOffset(44, 34); hpIcon.Position = UDim2.fromOffset(10, 0)
hpIcon.BackgroundTransparency = 1
hpIcon.Font = FONT; hpIcon.TextSize = 16; hpIcon.TextColor3 = Color3.new(1, 1, 1); hpIcon.TextXAlignment = Enum.TextXAlignment.Left; hpIcon.Text = "SLED"; hpIcon.Parent = hpPill
```

3. В блоке подсказки (район строк 294–307) заменить начало:

```lua
	local char = player.Character
	if char and char:GetAttribute("Ragdolled") then
```

на:

```lua
	local char = player.Character
	if Ui.isMenuOpen() then
		hint.Text = ""
	elseif char and char:GetAttribute("Ragdolled") then
```

### `StarterPlayer/StarterPlayerScripts/RunHud.client.luau`

1. После `local Config = require(ReplicatedStorage.Shared.Config)` добавить:

```lua
local Ui = require(ReplicatedStorage.Shared.Ui)
```

2. Строку `label(warmPill, "WARM", 16, {Size = UDim2.fromOffset(52, 34)})` заменить на:

```lua
label(warmPill, "WARM", 16, {Size = UDim2.fromOffset(44, 34), Position = UDim2.fromOffset(10, 0), TextXAlignment = Enum.TextXAlignment.Left})
```

3. У `feed` заменить `Position = UDim2.new(1, -16, 0, 66)` на:

```lua
Position = UDim2.new(1, -16, 0, 104)
```

4. В `RunService.Heartbeat` (после `flakeLabel.Text = ...`) добавить:

```lua
	msgLabel.Visible = not Ui.isMenuOpen()
```

## Проверка в Studio (17.12)

- `Ui.luau` загружен в `ReplicatedStorage.Shared.Ui`; `Ui.window`, `Ui.button`, `Ui.label`, `Ui.autoScale`, `Ui.openWindow`, `Ui.closeAll`, `Ui.isMenuOpen` отработали без ошибок консоли.
- Создано тестовое окно `MENU` с кнопками `Resume`, `Controls`, `Settings`, `Invite friends`: открылось, `Ui.isMenuOpen() == true`.
- Открыт настоящий `RunHud.Workbench`: `Ui.isMenuOpen() == true`, `OnFootHUD` скрыл `Sled N m` и подсказки, `SledController` очистил строку подсказки (`[0][SLED][100]` без `Run back...`).
- Открыт настоящий `RunHud.PartsShop` (`SLED PARTS`): `Ui.isMenuOpen() == true`, `OnFootHUD` скрыт.
- После `Ui.closeAll()`: `Ui.isMenuOpen() == false`, `OnFootHUD` снова показывает `Sled 9 m ←` и подсказку о холоде.
- Консоль сервера/клиента: ошибок нет.
- В `RunHud` и `SledController` правки внесены в Studio и в репозиторий (владелец разрешил правку этих файлов).

## Скриншоты

Сняты в Studio, device simulator `hd_720` / `hd_1080` (`FitToWindow`), обрезаны по viewport и приведены к целевому размеру:

- `handoff/deepseek/GUI-1/screenshots/1280x720_workbench.png`
- `handoff/deepseek/GUI-1/screenshots/1920x1080_workbench.png`
- `handoff/deepseek/GUI-1/screenshots/1280x720_parts_shop.png`
- `handoff/deepseek/GUI-1/screenshots/1920x1080_parts_shop.png`
- `handoff/deepseek/GUI-1/screenshots/1280x720_closed.png`

## Что не проверено

- Не проверялись реальные клики мышью по кнопкам тестового окна и настоящий ввод `M` (GUI-2 ещё нет).
- Не проверено поведение на 2+ игроках.
- Не проверено, что `Ui.isMenuOpen()` не вызывает просадку: он обходит `PlayerGui` раз в кадр из `OnFootHUD`.
- Файл места через MCP не сохранялся: в доступных инструментах нет `save_place`; изменения скриптов внесены в Studio, сохранить их должен владелец/Opus.

## Файлы

- `src/ReplicatedStorage/Shared/Ui.luau`
- `src/StarterPlayer/StarterPlayerScripts/OnFootHUD.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/RunHud.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/SledController.client.luau`
- `handoff/deepseek/GUI-1/REPORT.md`
- `handoff/deepseek/GUI-1/screenshots/`
