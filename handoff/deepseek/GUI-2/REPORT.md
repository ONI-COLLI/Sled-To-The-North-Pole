# GUI-2 — меню на M

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-2` (обновлена на актуальную `main` 18.12, `7ca634c`; стиль `Ui.skin` ложится на окно автоматически)
Статус: **проверено в Play (один игрок); 2+ игрока не проверялись.**

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/Menu.client.luau`:

- Слева внизу плашка `[M] Menu` (`MenuPill`), скрывается при `Ragdolled` и пока открыто любое окно; на геймпаде текст `[D-Pad →] Menu`.
- Окно `MENU` (`MenuWindow`) через `Shared.Ui`, 360×360, `Menu = true`.
- Кнопки столбиком 280×48, не ниже 44 px:
  - `Resume` (зелёная) — закрывает меню;
  - `Controls` (синяя) — открывает окно `CONTROLS` (пока заглушка, GUI-3 заменит);
  - `Settings` (синяя) — открывает окно `SETTINGS` (пока заглушка, GUI-4 заменит);
  - `Invite friends` (золото) — `SocialService:PromptGameInvite`, перед этим `CanSendGameInviteAsync` в `pcall`; если нельзя — кнопка скрыта.
- Input Action System: новый `InputAction` `ToggleMenu` в `ReplicatedStorage.Inputs.PlayerContext`, клавиша `M`, геймпад `DPadRight`.
- Игра не останавливается; открытие идёт через `Ui.openWindow(gui, win)`, закрытие — `Resume` или тот же `M`/крестовина (`Ui.closeAll`).
- При открытом меню `OnFootHUD` и `SledController` скрывают свои подсказки (через `Ui.isMenuOpen` из GUI-1).

## Проверка в Play (Studio, один игрок)

- `M` открывает `MenuWindow`, `Ui.isMenuOpen() == true`, плашка `MenuPill` скрыта.
- Повторный `M` закрывает окно, `Ui.isMenuOpen() == false`, плашка возвращается.
- Ошибок в консоли сервера/клиента нет.
- `Invite friends`: кнопка присутствует; в Studio `CanSendGameInviteAsync` может быть недоступен — проверено, что скрытие предусмотрено кодом, но само скрытие в Play не проверялось.

## Скриншоты

- `handoff/deepseek/GUI-2/screenshots/1280x720_menu.png`
- `handoff/deepseek/GUI-2/screenshots/1920x1080_menu.png`

Сняты в Studio (device simulator `hd_720`/`hd_1080`, `FitToWindow`), обрезаны по viewport и приведены к целевому размеру.

## Что не проверено

- Реальные клики мышью по `Resume`/`Controls`/`Settings`/`Invite friends` (открытие меню проверялось клавишей M).
- Движение саней при открытом меню (остановки игры в коде нет, но заезд с открытым меню не ездили).
- 2–4 игрока.
- Заглушки `CONTROLS`/`SETTINGS` — их заменят GUI-3/GUI-4.
- Файл места через MCP не сохранялся: в доступных инструментах нет `save_place`.

## Файлы

- `src/StarterPlayer/StarterPlayerScripts/Menu.client.luau`
- `handoff/deepseek/GUI-2/REPORT.md`
- `handoff/deepseek/GUI-2/screenshots/`

## Обновление 17.12 под новую main

- Ветка перебазирована на `main` (`7ca634c`): учтены `Ui.icon` / `Ui.setText`, `Ui.skin` и обновлённый `Ui.openWindow`.
- Кнопки и плашка получили понятные имена: `MenuWindow`, `ResumeButton`, `ControlsButton`, `SettingsButton`, `InviteButton`.
- Заглушки `ControlsStub` / `SettingsStub` используются только пока нет настоящих окон. Если в `PlayerGui` уже есть `ControlsWindow` (GUI-3) или `SettingsWindow` (GUI-4) с атрибутом `Menu`, меню открывает настоящее окно в его `ScreenGui`.
- `M` / `D-Pad →`: если меню открыто — закрывает; если открыто другое окно — заменяет его меню (одно окно за раз).
- На новой main в Play не перепроверялось: Studio был отключён. Предыдущая проверка Play — на ветке от GUI-1 (см. выше).

