# GUI-8 — карточка предмета в руках

Дата: 18.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-8` (от `origin/main` `7ca634c`)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/HeldItemCard.client.luau`:

- `ScreenGui` `HeldItemGui` (`DisplayOrder = 2`, `Ui.autoScale`), карточка `HeldItemCard` 264×124 справа внизу (`AnchorPoint 1,1`, позиция `-16,-16`), скрыта, пока ничего нет в руках или открыто окно.
- Данные берутся из предмета с тегом `Prop` и `Holder == player.UserId` (как в `PropClient`): `ItemId` → `Config.Cargo.Items[ItemId]`.
- Содержимое:
  - `IconPlate` 52×52 и `ItemIcon` 40×40 — `Ui.icon` из `def.Icon` (иконка пересоздаётся при смене типа предмета);
  - `ItemTitle` — название;
  - `AmmoText` — крупно 27 px золотым: у оружия `5 / 6` (атрибуты `Ammo` и `Mag`), у патронов `18 rounds` (`Rounds`), у факела `120 s` (`BurnTime`); у остальных скрыт;
  - `StateText` — `Reloading...`, если у оружия атрибут `Reloading = true`;
  - `KeysText` — подсказки клавиш в две строки: `LMB shoot · T reload` / `G drop · F attach`; для инструментов `hit`, для остальных `use`. Клавиши читаются из `InputAction` (`GrabUse`, `DropItem`, `AttachItem`, `ReloadGun`) с запасными `LMB/G/F/T`, для геймпада — короткие имена кнопок.
- Строка над предметом, на который смотрит игрок (`PropClient.hint`), не трогается.
- Стиль `Ui.skin`/`UiSkin` ляжет на карточку автоматически.

## Патч для Opus: убрать старую строку о предмете в руках из `PropClient.client.luau`

В ветке `if holding and h then` (район строк 293–308) оставить физику/позу/`outline`, но убрать вывод предмета в руках в общую строку `hint`:

```lua
		local title = def.Icon .. " " .. def.Title
		local useText = if def.Breaks then "hit" else USE_TEXT[id]
		if chop then useText = "chop the tree" elseif mine then useText = "break it" end
		if def.Gun then
			title ..= (" %d/%d"):format((holding:GetAttribute("Ammo") :: number?) or 0, def.Mag)
			useText = if holding:GetAttribute("Reloading") then "reloading..." else ("shoot  ·  %s reload"):format(keyName(reloadAction))
		elseif def.Rounds then
			title ..= (" (%d rounds)"):format((holding:GetAttribute("Rounds") :: number?) or 0)
		elseif def.BurnTime then
			title ..= (" %d s"):format((holding:GetAttribute("Burn") :: number?) or 0)
		end
		local useHint = if useText then ("  ·  %s %s"):format(keyName(grabAction), useText) else ""
		local attachText = if inAttachZone(h.Position) then ("%s attach to sled"):format(keyName(attachAction)) else "bring to sled to attach"
		Ui.setText(hint, ("%s%s  ·  %s  ·  %s drop"):format(title, useHint, attachText, keyName(dropAction)))
```

Заменить весь этот блок на одну строку:

```lua
		Ui.setText(hint, "")
```

Тогда `hint` показывает только строку над предметом, на который смотрит игрок (ветка `hovered` ниже), а информация о предмете в руках уходит в карточку. Если старую строку оставить, карточка и `hint` будут дублировать друг друга.

## Проверка

- В Studio не переносилось и в Play не проверялось (MCP без подключения). Нужно проверить кирку, топор, пистолет, патроны, факел, подарок и переключение клавиатуры/геймпада.
