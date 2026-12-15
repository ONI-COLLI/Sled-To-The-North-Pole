# M9 — покупка простых запчастей на верстаке

Дата: 16.12.2026, DeepSeek 4.1
Ветка: `deepseek/M9-shop`
Статус: **код написан, в Play не проверен.**

## Что сделано

- `Config.PartsLoot.ShopCost`: Plow 30, WolfGuard 25, Canopy 25, Lanterns 20, Stove 35 ⚙.
- `PartsShopService.server.luau`:
  - на детали с тегом `Workbench` добавляется `ProximityPrompt` «Buy parts» с атрибутом `OpensUI = "PartsShop"`;
  - `Remotes.BuyPart` (`RemoteFunction`) проверяет: `State == "Camp"`, игрок в 20 studs от верстака, тип id, цену, наличие модели в `ServerStorage.Models.Sled`, свободный слот, металлолом;
  - покупка ставит запчасть через `SledLook.install`; если установка не удалась, металлолом возвращается.
- `PartsShopHud.client.luau`: окно со списком пяти простых запчастей, ценой, текущим металлоломом и кнопками. Открывается по `ProximityPromptService.PromptTriggered`.
- Сервер сам тратит металлолом и ставит запчасть; клиент только показывает.

## Ограничение

Если слот уже занят другой запчастью, покупка отклоняется с сообщением «Slot is occupied: replace it with a found part first». Автоматически выбить старую и положить рядом в этом модуле нельзя: `spawnLoose` живёт внутри `PartsService`. Для запуска пяти простых запчастей слоты изначально пусты, этого достаточно; замену делает найденная запчасть.

## Что не проверено

- В Play не запускалось.
- Не проверено, что два prompt на верстаке (`UpgradePrompt` и `PartsShopPrompt`) не мешают друг другу.
- Не проверено, что окно не конфликтует с `Workbench` из `RunHud` и `ViewCamera`.
- Не проверено, что `RemoteFunction` не спамится; rate limit не добавлен.
- Не проверено, что `ShopCost` сбалансирован (см. D7 — металлолома сейчас много).

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — только `PartsLoot.ShopCost`.
- `src/ServerScriptService/Services/PartsShopService.server.luau`
- `src/StarterPlayer/StarterPlayerScripts/PartsShopHud.client.luau`
- `handoff/deepseek/M9-shop/REPORT.md`
