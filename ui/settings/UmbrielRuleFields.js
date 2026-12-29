.pragma library
.import "RuleInfo.js" as Info

const templates = [
    ["Без шаблона", {}],
    ["Мессенджер", {default_floating:true, default_floating_size_px:{width:520,height:720}, corner_radius:16}],
    ["Игра", {default_fullscreen:true, vrr:"fullscreen", confine_pointer:true}],
    ["Поверх окон", {default_floating:true, default_pinned:true, default_focused:false,
        default_position:{x:20,y:20,anchor:"bottom_right"}}],
    ["Скрыть на снимках и в записи", {block_capture:true}]
]

const patterns = [["app_id","ID приложения"], ["title","Заголовок"], ["output","Монитор"], ["xdg_tag","Метка XDG"]]
const sides = [["left","Слева"], ["right","Справа"]]
const anchors = [
    ["top_left","Сверху слева"], ["top","Сверху"], ["top_right","Сверху справа"],
    ["left","Слева"], ["center","По центру"], ["right","Справа"],
    ["bottom_left","Снизу слева"], ["bottom","Снизу"], ["bottom_right","Снизу справа"]
]

// Поле без указанного типа — необязательный флаг. Отсутствие ключа и false различны.
const sections = [
    ["Условия","rules","Разные условия должны выполняться одновременно.", [
        ["match.layout","Раскладка","many",[["scrolling","Прокрутка"],["dwindle","Деление"],["master","Главное окно"],["stacking","Стопка"]]],
        ["match.content_type","Содержимое","choice",[["none","Без типа"],["photo","Фото"],["video","Видео"],["game","Игра"]]],
        ["match.is_dialog","Диалог"],
        ["match.is_focused","В фокусе"],
        ["match.is_floating","Плавающее"],
        ["match.is_fullscreen","Полноэкранное"],
        ["match.is_maximized","Развёрнуто"],
        ["match.is_maximized_to_edges","Развёрнуто до краёв"],
        ["match.is_pinned","Закреплено"],
        ["match.is_scratchpad","В блокноте окон"],
        ["match.is_cast_target","Идёт трансляция окна"],
        ["match.is_alone","Без соседей"],
        ["match.is_only_window","Единственное окно"],
        ["match.at_startup","При запуске сеанса"]
    ]],
    ["Размещение","panels","Эти параметры действуют при открытии окна.", [
        ["default_workspace","Рабочее пространство","workspace","Номер 1–64 или имя"],
        ["default_output","Монитор","text","Например, DP-1"],
        ["default_scratchpad","Блокнот окон","text","Имя scratchpad"],
        ["default_floating","Плавающее окно"],
        ["default_pinned","Закрепить"],
        ["default_focused","Передать фокус"],
        ["default_fullscreen","На весь экран"],
        ["default_maximize","Развернуть"],
        ["default_maximize_to_edges","Развернуть до краёв"],
        ["default_column_display","Режим колонки","choice",[["normal","Обычный"],["tabbed","Вкладки"]]],
        ["default_scrolling_column","Колонка","text","Общее имя для группы окон"],
        ["default_scrolling_column_order","Порядок в колонке","int",-2147483648,2147483647]
    ]],
    ["Размер и позиция","window","Укажите размеры в пикселях или долях. Для позиции нужны обе координаты. Пропущенная координата равна нулю.", [
        ["default_floating_size_px.width","Ширина, пикс.","int",1,100000],
        ["default_floating_size_px.height","Высота, пикс.","int",1,100000],
        ["default_floating_size.width","Доля ширины","float",0.1,1],
        ["default_floating_size.height","Доля высоты","float",0.1,1],
        ["default_position.anchor","Точка привязки","choice",anchors],
        ["default_position.x","Смещение по X","int",-100000,100000],
        ["default_position.y","Смещение по Y","int",-100000,100000],
        ["default_scrolling_extent","Размер в прокрутке, доля","float",0.1,4],
        ["default_scrolling_extent_px","Размер в прокрутке, пикс.","int",1,100000]
    ]],
    ["Оформление","palette","Цвета задаются в формате #RRGGBB или #RRGGBBAA.", [
        ["opacity","Непрозрачность","float",0,1],
        ["dim_behind","Затемнение фона","float",0,1],
        ["corner_radius","Радиус углов","int",0,100],
        ["shadow","Тень"],
        ["border_width","Толщина рамки","int",0,100],
        ["outer_border_width","Толщина внешней рамки","int",0,100],
        ["border_color_focused","Рамка в фокусе","color"],
        ["border_color_unfocused","Рамка без фокуса","color"],
        ["border_color_outer","Внешняя рамка","color"],
        ["blur","Размытие"],
        ["blur_popups","Размывать фон всплывающих окон"],
        ["blur_optimized","Оптимизация размытия"],
        ["blur_client_requests","Запросы размытия от приложения"],
        ["blur_ignore_alpha","Порог прозрачности","float",0,1],
        ["window_effect","Эффект окна","text","Имя эффекта или off"],
        ["backdrop_effect","Эффект фона","text","Имя эффекта или off"],
        ["border_effect","Эффект рамки","text","Имя эффекта или off"],
        ["border_effect_unfocused","Эффект рамки без фокуса"]
    ]],
    ["Поведение","settings","", [
        ["block_capture","Скрыть на снимках и в записи"],
        ["focus_on_activate","Фокус при активации"],
        ["attach_to_parent","Прикрепить к родителю"],
        ["windowed_fullscreen","Полноэкранный режим внутри окна"],
        ["allow_shortcuts_inhibit","Разрешить блокировку сочетаний клавиш"],
        ["background_render","Отрисовывать в фоне"],
        ["confine_pointer","Удерживать указатель в окне"],
        ["touchpad_scroll_factor","Прокрутка тачпада","float",0.1,10],
        ["tearing","Разрешить разрыв кадра"],
        ["vrr","Переменная частота","choice",[["disabled","Выкл."],["always","Всегда"],["fullscreen","На весь экран"]]],
        ["hdr","HDR","choice",[["off","Выкл."],["on","Вкл."],["auto","Авто"],["fullscreen","На весь экран"]]]
    ]],
    ["Заголовок","window","Порядок выбора кнопок задаёт их расположение от текста к краю окна.", [
        ["title_bar","Полоса заголовка","choice",[["on","Вкл."],["negotiated","По согласованию"],["forced","Всегда"],["off","Выкл."]]],
        ["title_bar_height","Высота","int",16,128],
        ["title_bar_font","Шрифт","text","Например, Onest 10"],
        ["title_bar_title_align","Текст","choice",[...sides,["center","По центру"]]],
        ["title_bar_buttons","Кнопки","many",[["minimize","Свернуть"],["maximize","Развернуть"],["close","Закрыть"]]],
        ["title_bar_button_position","Расположение кнопок","choice",sides],
        ["title_bar_button_size","Размер кнопок","int",-1,128],
        ["title_bar_button_padding","Отступ","int",-1,100],
        ["title_bar_button_gap","Расстояние","int",0,100],
        ["title_bar_button_corner_radius","Радиус углов","int",-1,100],
        ["title_bar_button_background","Фон кнопок"],
        ["title_bar_button_glyph","Значки","choice",[["always","Всегда"],["hover","При наведении"],["never","Никогда"]]],
        ["title_bar_button_glyph_size","Размер значков","int",-1,128],
        ["title_bar_button_glyph_stroke","Толщина штриха","float",-1,16]
    ]],
    ["Цвета заголовка","palette","", [
        ["title_bar_background","Фон в фокусе","color"],
        ["title_bar_background_unfocused","Фон без фокуса","color"],
        ["title_bar_text","Текст в фокусе","color"],
        ["title_bar_text_unfocused","Текст без фокуса","color"],
        ...[["minimize","Свернуть"],["maximize","Развернуть"],["close","Закрыть"]].reduce((rows,button) => rows.concat([
            ["title_bar_"+button[0],button[1]+" · фон","color"],
            ["title_bar_"+button[0]+"_glyph",button[1]+" · значок","color"],
            ["title_bar_"+button[0]+"_glyph_hover",button[1]+" · при наведении","color"]
        ]), [])
    ]]
]

function array(value) {
    return value == null ? [] : Array.isArray(value) ? value : [value]
}

// В Umbriel 1.1 нет ключа exclude. Якорь обязателен — поиск идёт по подстроке.
const negative = "^(?![\\s\\S]*(?:"
const ending = "))[\\s\\S]*$"
function exclude(pattern) {
    return negative + pattern + ending
}
function excluded(value) {
    return typeof value === "string" && value.startsWith(negative) && value.endsWith(ending)
}
function expression(value) {
    return excluded(value) ? value.slice(negative.length,-ending.length) : value
}
function describe(pattern) {
    const text = expression(pattern)
    return (excluded(pattern) ? "кроме " : "") + (Info.literal(text) || text)
}

function read(rule, path) {
    return path.split(".").reduce((obj, part) => obj?.[part], rule)
}

function change(rule, path, value) {
    const result = Object.assign({}, rule)
    const [key, sub] = path.split(".")
    if (sub) {
        const group = change(rule[key] ?? {}, sub, value)
        if (key === "default_position") {
            if (value != null) {
                group.x = group.x ?? 0
                group.y = group.y ?? 0
            } else if (sub !== "anchor") {
                delete group.x
                delete group.y
                delete group.anchor
            }
        }
        value = Object.keys(group).length ? group : null
    }
    if (value == null) delete result[key]
    else result[key] = value
    return result
}

function summary(rule, conditions) {
    const parts = []
    const groups = conditions ? sections.slice(0,1) : sections.slice(1)
    if (conditions) {
        for (const [key,title] of patterns) {
            const values = array(rule.match?.[key])
            if (values.length) parts.push((key === "app_id" ? "" : title+" · ") + values.map(describe).join(" или "))
        }
    }
    for (const section of groups) {
        for (const [path,title,kind,options] of section[3]) {
            const value = read(rule,path)
            if (value == null) continue
            if (!kind) parts.push((value ? "" : "Нет · ") + title)
            else if (kind === "choice" || kind === "many") {
                if (kind === "many" && path === "match.layout" && !array(value).length) continue
                const labels = array(value).map(v => options.find(o => o[0] === v)?.[1] ?? v)
                parts.push(title + " · " + (labels.join(", ") || "нет"))
            } else parts.push(title + " " + value)
        }
    }
    const known = groups.reduce((keys,s) => keys.concat(s[3].map(f => f[0].split(".")[conditions ? 1 : 0])), [])
    if (conditions) known.push(...patterns.map(p => p[0]))
    else known.push("match")
    for (const key of Object.keys(conditions ? (rule.match ?? {}) : rule)) {
        if (!known.includes(key)) parts.push(key)
    }
    return parts.join("  ·  ")
}
