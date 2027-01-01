# Плитки центра управления

Based on iNiR by snowarch (https://github.com/snowarch/inir).

Исходный компонент [AndroidQuickToggleButton.qml](https://github.com/snowarch/inir-hub/blob/1bdf51fde0fbc71295e1aba85352486db411baf4/families/ii/sidebarRight/quickToggles/androidStyle/AndroidQuickToggleButton.qml) входит в [семейство Material 2.36.55](https://github.com/snowarch/inir-hub/blob/1bdf51fde0fbc71295e1aba85352486db411baf4/families/ii/hub.json) автора snowarch и распространяется под [GPL-3.0-only](Nayori-GPL-3.0.txt). См. также [уведомление iNiR](visualizer/iNiR-NOTICE).

В `ui/modules/ExpressiveTile.qml` от 1 января 2027 года адаптировано только содержимое плитки. Сохранены компоновка значка и двух строк, сворачивание подписи при недостатке места и обрезка длинного текста. Графика и типографика используют Glyph и Tokens Hoshira. Обработчики действий, глобальные стили, редактор, настройки и службы исходного проекта не перенесены.

## Цветовые роли

[Material Color Utilities](https://github.com/material-foundation/material-color-utilities), Copyright 2021 Google LLC, [Apache License 2.0](MCU-Apache-2.0.txt). В `ui/design/MaterialColors.js` адаптирован расчёт тона HctSolver для линейных каналов от 0 до 1. `ui/design/MaterialTable.js` содержит рассчитанные библиотекой версии 0.4.0 значения Tonal Spot.
