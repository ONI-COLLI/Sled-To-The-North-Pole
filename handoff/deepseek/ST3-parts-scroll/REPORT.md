# Этап 3 — прокрутка в окне деталей (патч для Opus)

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/ST3-parts-scroll` (от `origin/main` `7ca634c`)

`PartsShopHud.client.luau` — модуль Opus, поэтому файл не меняю (правило TZ_GUI №9). Ниже точный патч: список в `ScrollingFrame`, высота окна не больше 560 px, у строки слот серым справа от названия.

## Патч `src/StarterPlayer/StarterPlayerScripts/PartsShopHud.client.luau`

1. Заменить размер окна (было `panel.Size = UDim2.fromOffset(480, 112 + #ids * 66)`):

```lua
local panelH = math.min(112 + #ids * 66, 560)
panel.Size = UDim2.fromOffset(480, panelH)
```

2. Сразу после `local busy = false` (перед циклом `for i, id in ids do`) создать список:

```lua
local MAX_H = 560
local list = Instance.new("ScrollingFrame")
list.Name = "PartsList"
list.Position = UDim2.fromOffset(16, 68)
list.Size = UDim2.new(1, -32, 1, -116)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ClipsDescendants = true
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = Color3.fromRGB(176, 190, 197)
list.CanvasSize = UDim2.fromOffset(0, math.max(0, #ids * 66 - 8))
list.Parent = panel
```

3. В цикле `for i, id in ids do` заменить создание строки, текстов и кнопки на:

```lua
	local row = Instance.new("Frame"); row.BackgroundColor3 = Color3.fromRGB(44, 60, 78); row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(0, (i - 1) * 66)
	row.Size = UDim2.new(1, -12, 0, 58)
	corner(row, 10); row.Parent = list
	Ui.icon(row, def.Icon, {Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(8, 8)})
	label(row, def.Title, 20, WHITE, UDim2.fromOffset(58, 5), UDim2.new(1, -270, 0, 26), true)
	label(row, def.Text, 14, GREY, UDim2.fromOffset(58, 31), UDim2.new(1, -190, 0, 20), true)
	local slot = label(row, def.Slot or "", 13, GREY, UDim2.new(1, -134, 0, 5), UDim2.fromOffset(70, 22))
	slot.Name = "SlotLabel"
	slot.AnchorPoint = Vector2.new(1, 0)
	slot.TextXAlignment = Enum.TextXAlignment.Right
	local b = button(row, "", ORANGE, UDim2.new(1, -124, 0.5, -22), UDim2.fromOffset(114, 44))
	buttons[id] = b
```

Остальное (`refresh`, `open`, `close`, `AttributeChanged`, тексты и кнопка `Sled parts`) не меняется.

## Что получается

- Сейчас в `ShopCost` 9 деталей (`LaunchSet` 10, без `Propeller`): старая формула даёт 706 px — окно не влезает в 720. С патчем окно 560 px, список 444 px, контент 586 px — вертикальная прокрутка 6 px полосой справа; кнопки `Buy` и заголовки не уезжают.
- Если деталей 5 и меньше: окно 442 px, список 326 px, контент 322 px — прокрутки нет.
- Слот (`Front`, `Sides`, `Top`, `Rear`, `Lights`, `Engine`, `Hitch`, …) стоит серым текстом 13 px справа от названия, перед кнопкой покупки; ширина названия 166 px, описания 246 px.

## Проверка

- Не проверялось в Play: правится модуль Opus после вставки. После вставки проверить 5 и 9 деталей в `ShopCost` на 1280×720 (окно 560 px), прокрутку колесом и перетаскиванием, читаемость слота у всех строк.
