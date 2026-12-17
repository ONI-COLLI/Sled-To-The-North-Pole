"""Generates dist/demo.html: interactive CSS border-image 9-slice demo."""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"

LAB_LABELS = {
    "cranberry": "Играть",
    "pine": "Далее",
    "ice": "Инфо",
    "gilded": "Купить",
    "snowdrift": "Назад",
    "ember": "Выйти",
    "sugarplum": "Бонус",
    "night": "Меню",
}
ROLE_CARDS = {
    "cranberry": "Главное действие: «Играть», «Начать», подтвердить",
    "pine": "Второстепенное действие и позитивный ответ",
    "ice": "Информация, альтернатива, холодный акцент",
    "gilded": "Награды, магазин, премиум, события",
    "snowdrift": "Нейтральное: «Назад», «Отмена», навигация",
    "ember": "Опасное действие: выход, удаление, сброс",
    "sugarplum": "Сезонное и особенное: бонусы, магия, ивент",
    "night": "Третичное и тёмный UI; в паре с иконками",
}
ICON_CARDS = {
    "play": "Играть",
    "gamepad": "Управление",
    "back": "Назад",
    "close": "Закрыть",
    "settings": "Настройки",
    "users": "Друзья",
    "sound_on": "Звук вкл.",
    "sound_off": "Звук выкл.",
    "music": "Музыка",
    "info": "Инфо",
    "check": "Подтвердить",
    "plus": "Плюс",
    "minus": "Минус",
    "gift": "Подарок",
    "star": "Звезда",
    "lock": "Замок",
}


def build_demo() -> str:
    meta = json.loads((DIST / "new_year_ui_atlas.json").read_text(encoding="utf-8"))
    data_roles = {}
    role_cards = []
    role_options = []
    for role in meta["roles"]:
        key = role["key"]
        data_roles[key] = {
            "titleRu": role["titleRu"],
            "label": LAB_LABELS[key],
            "text": role["text"],
            "images": {s: f"cells/button_{key}_{s}.png" for s in meta["meta"]["states"]},
        }
        role_cards.append(
            f'''<div class="role-card">
  <img src="cells/button_{key}_normal.png" width="160" height="80" alt="Кнопка «{role["titleRu"]}», обычное состояние" draggable="false">
  <div class="role-name">{role["titleRu"]}</div>
  <div class="role-use">{ROLE_CARDS[key]}</div>
</div>'''
        )
        role_options.append(f'<option value="{key}">{role["titleRu"]}</option>')

    data_icons = {}
    icon_cells = []
    for icon in meta["icons"]:
        key = icon["key"]
        data_icons[key] = {"images": {s: f"cells/icon_{key}_{s}.png" for s in meta["meta"]["states"]}}
        icon_cells.append(
            f'''<div class="icon-cell">
  <button type="button" class="px-icon live" data-icon="{key}" aria-label="{ICON_CARDS[key]}">
    <img src="cells/icon_{key}_normal.png" width="120" height="120" alt="" draggable="false">
  </button>
  <div class="icon-name">{ICON_CARDS[key]}</div>
  <div class="icon-key">{key}</div>
</div>'''
        )

    data = {"roles": data_roles, "icons": data_icons}
    tpl = (ROOT / "src" / "demo_template.html").read_text(encoding="utf-8")
    return (
        tpl.replace("%%ATLAS%%", json.dumps(data, ensure_ascii=False))
        .replace("%%ROLE_CARDS%%", "\n".join(role_cards))
        .replace("%%ROLE_OPTIONS%%", "\n".join(role_options))
        .replace("%%ICON_CELLS%%", "\n".join(icon_cells))
    )


if __name__ == "__main__":
    html = build_demo()
    (DIST / "demo.html").write_text(html, encoding="utf-8")
    print("demo.html written:", len(html), "bytes")
