# GUI: пиксельный шрифт — решение и отчёт

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-all`

## Что зафиксировано

По решению владельца интерфейс игры должен использовать **пиксельный шрифт**. Это заменяет `FredokaOne` из первоначального `TZ_GUI.md` (FredokaOne — не пиксельный, округлый шрифт).

## Почему заменён Pixelify Sans

- В `PixelifySans.ttf` отсутствуют/криво выглядят отдельные кириллические глифы (в частности `О`, `П`), нет стрелок и `❄`/`⚙`.
- Для кириллицы Pixelify Sans признан неподходящим.

## Выбранный шрифт

**Handjet Bold** (статический инстанс вариативного Handjet, `wght=700`, `ELGR=1`, `ELSH=2`), лицензия **SIL OFL 1.1**.

- Полная кириллица, латиница, цифры, стрелки `→↑↓←`, знак `❄`.
- Нет `⚙` — для него нужен fallback или замена на иконку/текст `scrap`.
- Пиксельный, читаемый в размерах 13–34 px, подходит к пиксельному атласу.

Файлы:

- `ny_pixel_ui_atlas/assets/fonts/Handjet-Bold.ttf`
- `ny_pixel_ui_atlas/assets/fonts/OFL.txt`
- `ny_pixel_ui_atlas/dist/fonts/Handjet-Bold.ttf`
- `ny_pixel_ui_atlas/dist/fonts/OFL.txt`

## Где уже применён

- `ny_pixel_ui_atlas/src/build_preview.py`, `build_atlas.py`, `demo_template.html`, `verify.py` — превью, каталог, демо и проверки переведены на Handjet Bold; `verify.py`: `ALL CHECKS PASSED`.
- `handoff/deepseek/GUI-atlas-preview/build_preview.py` и `preview_game_panels.png` — макет всех панелей с новым шрифтом.
- `ny_pixel_ui_atlas/README.md` обновлён: шрифт Handjet Bold.

## Что нужно для Roblox

- Загрузить `Handjet-Bold.ttf` как Font asset (Creator Dashboard / Open Cloud `asset:write`) и подключить через `FontFace` / `Font.new("rbxassetid://<id>")`.
- До загрузки в `Ui.luau` остаётся `Enum.Font.FredokaOne`; после получения ID заменить `Ui.Font` на Handjet Bold и проверить кириллицу в Studio.
- MCP `upload_asset` без ключа возвращает `No auth configured` — загрузка на стороне Opus/владельца.

## Следующий шаг

Запустить отдельного агента-ревьюера для оценки атласа, виджетов, стилистики и композиции; результат — в отдельном отчёте.
