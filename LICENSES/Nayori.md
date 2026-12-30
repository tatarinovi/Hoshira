# Dynamic Island из Nayori

Исходник — [Nayori, Tatarinov Igor и участники](https://github.com/tatarinovi/Nayori/tree/fa5bb76e8e03f2e31df7099141f9c7a85797446c). Перенесённый код распространяется на условиях [GPL-3.0-only](Nayori-GPL-3.0.txt). Сохранён [NOTICE исходного проекта](Nayori-NOTICE). Он описывает также материалы, которые в Hoshira не переносились.

Изменения в оболочке от 27 декабря 2026 года

- Без изменений перенесены `services/island/{Behavior.js,FoxController.qml}` и `services/system/CpuSampler.qml` в `ui/services/island`, а также `surfaces/island/{FoxSprite.js,AlbumArt.qml,MusicTransportIcon.qml}` в `ui/modules/island`.
- В `ui/modules/island` адаптированы компоненты из `surfaces/island`. Геометрия и поведение DynamicIsland и MorphingIsland объединены. Обновлены импорты, оформление, карточки плеера и календаря, состав раскрытой панели и привязки к сервисам.
- В `ui/services/island/IslandMedia.qml` адаптированы выбор источника, удержание кнопок и управление звуком. Для реакции на звук используется монитор Quickshell. Палитра лисы перенесена в `ui/design/Tokens.qml`. Выборочные проверки из `tests/island-controller.cjs` адаптированы в `tests/fox.cjs`.

В этапе 03.1 из того же снимка без изменений перенесён `surfaces/launcher/LauncherGlyph.qml` в `ui/modules/launcher`. Внешний вид поиска и строк опирается на Launcher и LauncherRow из Nayori. Поиск, выбор экрана и запуск приложений реализованы в Hoshira.

31 декабря 2026 года в `ui/modules/island/FoxSprite.js` изменена растеризация лисы. Многоугольники заполняются по строкам, а каждый сегмент хвоста и лап обрабатывается в собственных границах.
При последующем профилировании оставили поля для проверки границ только в диагностике, а в обычном режиме рисуем прямо в сетку 52×30. Геометрия и цвета сохранены.

Визуализаторы Hoshira используют файлы из Nayori surfaces/visualizer/vendor (Ryoku 2befae30, включая материалы iNiR). Оригинальные файлы и QSB находятся в ui/modules/desktop/vendor. AudioVisualizer.qml адаптирует VisualizerView.qml к палитре, расположению, предпросмотру и аудио Hoshira. Сведения об исходной поставке Nayori и условия распространения находятся в [visualizer](visualizer/). Based on iNiR by snowarch (https://github.com/snowarch/inir).

## CalDAV

Из Nayori адаптированы `services/calendar/{CalendarService.qml,caldav_worker.py}`, `surfaces/island/CalendarPane.qml` и `tests/calendar.py` (GPL-3.0-only). В Hoshira изменены управление процессом, хранение учётной записи, интеграция с KWallet, проверка ответов, оформление и тесты. Пароли Nayori не импортируются.
