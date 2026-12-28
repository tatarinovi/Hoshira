# Сумерки

Встроенные обои [dusk.png](dusk.png) созданы для Sorae встроенным генератором изображений OpenAI. Исходный запрос

> Create a 16:9 widescreen high resolution desktop wallpaper, full bleed, original artwork for Sorae Linux desktop. Exquisite understated cinematic hand painted Japanese landscape illustration. A small elegant red fox viewed from behind with bushy ivory-tipped tail seated on a rocky headland at 67% of width and 73% of height, contemplating a luminous thin crescent moon above a still deep teal fjord and many receding layers of sweeping hazy indigo and dark pine mountains, tall dark silhouetted grasses, delicate softly illuminated wisps of apricot evening clouds low along horizon, clear gradient from midnight ink blue to dusky lavender to soft peach. Exquisite fine brushwork, warm vermilion rim light separating fox from dark foreground, a restrained handful of tiny stars. Strong elegant graphic silhouettes, spacious uncluttered quiet sky across upper half, calm atmospheric depth, subtly textured matte gouache, dark tranquil desktop-friendly tonal range, muted colors. No type, no lettering or symbols or text, no interface, no frames. Landscape orientation.

## Шрифты

Переменные шрифты [Onest](https://github.com/google/fonts/tree/main/ofl/onest) и [Inter](https://github.com/google/fonts/tree/main/ofl/inter) загружаются внутри приложения. Системная установка необязательна. При распространении сохраняйте лицензии [Onest](fonts/Onest-OFL.txt) и [Inter](fonts/Inter-OFL.txt).

## Медиатека

Пять локальных обложек в `music/` созданы для Sorae генератором изображений OpenAI. При показе коллекций сетевые запросы за иллюстрациями не нужны.

## Погода

Встроенный генератор изображений OpenAI создал для раскрытого острова четыре листа с шестью сценами на каждом. В репозитории они хранятся в WebP. Исходный запрос одинаков для всех листов, вместо PHASE подставлено описание освещения из списка ниже.

- [day.webp](weather/day.webp) — Sunny late morning, cool blue sapphire sky, sunlit alpine ridges in hazy cyan, forest greens, subtle soft cream and pale gold rim light.
- [night.webp](weather/night.webp) — Deep night, navy blue-black sky, slim crescent moon high slightly right of centre (clear, partly cloudy only), sparse pinprick stars and subtle silver moonlight, glossy midnight lake reflections. Dark silhouettes and soft teal highlights.
- [dawn.webp](weather/dawn.webp) — Blue hour at first light before sunrise, faint gold on the distant ridge, soft peach and rose pink sky blending into cool periwinkle, luminous silver mist drifting across the teal water. Quiet and fresh.
- [dusk.webp](weather/dusk.webp) — Late sunset afterglow, copper-coral to violet gradient sky reflecting on the water, warm apricot light behind hazy plum mountains blending into cobalt and deep navy blue silhouettes.

> Production background texture atlas for a desktop weather widget, a SINGLE 3:2 landscape sheet with a precise 2 COLUMN by 3 ROWS grid of SIX equal panoramic rectangles. 1536x1024. No gutters, borders, edges or writing anywhere. The vertical seam is exactly x=50%, horizontal seams exactly y=33.33% and 66.67%. Fill the entire sheet to all four edges. Each individual cell is a complete wide 2.25:1 cinematic hand-painted digital Japanese countryside landscape, painterly gouache, original quiet and refined fine brushwork, matte atmospheric depth, beautiful miniature naturalistic illustration. Each cell depicts the same scene and time of day with distinct weather. A secluded mountain lake with receding layers of forested ridges, delicate pine silhouettes framing the right side, the horizon across the middle reflecting in the lake. Concentrate the brightest focal point and the most interesting detail about 70 percent from the left halfway down EACH panorama, preserve calm dark low-contrast negative space on the left half of EACH panorama for future white text. No people, no animals, no buildings, no symbols, no UI, no frames, no letters, no typography, no watermarks. Consistent lighting throughout all six panels: PHASE
> STRICT order by row:
> Upper left: clear sky, calm lake, excellent visibility. Upper right: picturesque billowing cumulus clouds with light diffusing through them.
> Middle left: very thick rolling mist, desaturated, pines ghosted in pale fog. Middle right: steady rain, stormy cloud ceiling, slanting silver streaks of rain and ripples, no lightning.
> Lower left: soft white falling snowflakes, white snow-covered peaks and frosted pine trees. Lower right: dark thunderstorm clouds, a bright narrow natural fork of lightning at 70% width inside the cell, lake reflecting the flash. Exactly 6 separate panoramas.
