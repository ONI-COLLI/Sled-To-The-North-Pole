# GUI-7 — экран итогов

Дата: 18.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-7` (от `origin/main` `7ca634c`)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/ResultsScreen.client.luau`:

- `ScreenGui` `ResultsGui` (`DisplayOrder = 6`, `Ui.autoScale`), окно `RUN OVER` (`ResultsWindow`, 540×490) через `Ui.window`; стиль `Ui.skin`/`UiSkin` применится сам.
- Слушает `Remotes.RunResult` (поля текущей main: `success`, `reason`, `stages`, `distance`, `totalDistance`, `earned`, `gifts`, `time`, `restartIn`; опционально `best`, `flight`, `ready`).
- Элементы:
  - `Title` — `NORTH POLE REACHED!` золотым / `RUN OVER` красным, `Reason` под ним;
  - `PathBar` — доля пути от 0 до `100 000 м`;
  - `Stats` — Distance, Camps, Gifts, Time;
  - `Earned` — `❄ N` крупно 34 px; число набегает за 1 секунду через `Ui.setText` (иконка ❄ из листа Opus);
  - `Record` — `NEW RECORD!`, видно только при `r.best == true`;
  - `Flight` — `Longest flight: N m`, видно только если `r.flight` число;
  - `ReadyButton` — текст `Ready` / `Ready 1/3` из `r.ready` (таблица/число/строка); по нажатию шлёт `Remotes.RunReady:FireServer()`, если RemoteEvent есть, иначе показывает `Ready needs server support`;
  - `DoubleButton` — `x2 Snowflakes`, скрыта пока `Config.Monetization.DoubleSnowflakesPass == 0`, иначе `PromptGamePassPurchase`;
  - `Timer` — `New run in N` по `restartIn`.
- Старый экран в `RunHud` слушает то же событие. После открытия нашего окна `Ui.openWindow` закрывает все `Menu`-окна, включая старый результат; дополнительно `task.defer` повторно открывает наше окно после всех обработчиков события. При смене `RunInfo.State` на `Waiting` / `Riding` / `Camp` окно скрывается.
- Поля `best` / `flight` / `ready` отсутствуют — строки скрыты, ошибок нет.

## Что нужно от Opus

- Для `Ready`: добавить `RemoteEvent Remotes.RunReady`, когда все готовы — новый заезд сразу; в `RunResult` передавать `ready = { count = ..., total = ... }`.
- Для `NEW RECORD!`: в `RunResult` передавать `best = true`, если дистанция больше прежней лучшей.
- Для `Longest flight`: в `RunResult` передавать `flight` (метры) — по желанию, строка появится сама.
- Проверить в Play финиш и провал, на 1280×720 и 1920×1080.

## Проверка

- В Studio не переносилось и в Play не проверялось (MCP без подключения).
