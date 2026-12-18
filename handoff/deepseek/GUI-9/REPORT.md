# GUI-9 — выбор старта окном

Дата: 18.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-9` (от `origin/main` `7ca634c`)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/StartWindow.client.luau`:

- `ScreenGui` `StartGui` (`DisplayOrder = 5`, `Ui.autoScale`), окно `START POINT` (`StartWindow`, 460×430) через `Ui.window`; стиль `Ui.skin`/`UiSkin` применится сам.
- `StartList` — `ScrollingFrame` со списком кнопок 48 px: открытые лагеря синие, выбранный зелёный с `✓`, закрытые серые `Reach Camp N` без нажатия. Высота окна фиксированная, 9+ лагерей прокручиваются.
- Данные:
  - если есть `Remotes.GetStartOptions` (`RemoteFunction`, возвращает `{ options = {{stage, label, unlocked}}, selected }`) — список и выбранный берутся с сервера, подпись `StartHint` пустая;
  - выбор отправляется через `Remotes.SetStartStage` (`RemoteEvent`, `FireServer(stage)`), локально выбранный подсвечивается сразу;
  - пока серверных Remote нет — тестовые строки `Start · 0 km`, `Camp 3 · 10 km`, `Reach Camp 6` и подпись `Test data: server selection is not connected yet`.
- **Важно:** в текущей `main` табличка `StartPicker` в `RunManager` сама циклически меняет `StartStage` на `E`, а Remote `GetStartOptions`/`SetStartStage` ещё нет. Чтобы не было двойного переключения, окно не перехватывает обычный `Start point` без сервера:
  - откроется, если у prompt есть `OpensUI = "StartWindow"` (это выставит Opus после серверной части);
  - откроется на `Start point`, если уже есть `Remotes.GetStartOptions`;
  - для проверки на тестовых данных в Studio: `workspace:SetAttribute("DebugStartWindow", true)` (или включить окно с сервера) — показываются тестовые лагеря.
- Тестовые данные: stage 1 → `Start · 0 km`, stage 4 → `Camp 3 · 10 km`, stage 7 → `Reach Camp 6`.

## Что нужно от Opus (серверная часть)

1. `RemoteFunction Remotes.GetStartOptions` → `{ options = { { stage = s, label = ("Camp %d · %.0f km"):format(s - 1, estStart(s) / 1000), unlocked = bool }, ... }, selected = startStage }`. В `options` желательно отдавать все базовые лагеря (открытые и закрытые), чтобы окно показывало и `Reach Camp N`.
2. `RemoteEvent Remotes.SetStartStage` → проверять, что игрок открыл лагерь и состояние `Waiting`; вызывать `setStart(stage)`, обновлять `StartPicker`.
3. В `RunManager` заменить циклическое переключение по `Triggered` на `prompt.OpensUI = "StartWindow"` (атрибут на `StartPicker`) и открытие окна на клиенте; серверный `Triggered` больше не должен менять `startStage` по кругу.
4. Проверить в Play: выбор лагеря, закрытые строки, повторное открытие, 1280×720 / 1920×1080.

## Проверка

- В Studio не переносилось и в Play не проверялось (MCP без подключения).
