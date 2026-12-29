pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: picker
    required property var source
    required property var link
    Layout.fillWidth: true
    spacing: Tokens.gap
    readonly property string layoutPath: "input.keyboard.layout"
    readonly property string variantPath: "input.keyboard.variant"
    readonly property string layout: source.get(layoutPath, "")
    readonly property string variant: source.get(variantPath, "")
    readonly property var codes: layout ? layout.split(",") : []
    readonly property var variants: variant.split(",")
    readonly property var names: ({
        us: "Английская (США)", ru: "Русская", ua: "Украинская", by: "Белорусская",
        kz: "Казахская", de: "Немецкая", fr: "Французская", gb: "Английская (Британия)",
        az: "Азербайджанская", al: "Албанская", et: "Амхарская", au: "Английская (Австралия)",
        gh: "Английская (Гана)", cm: "Английская (Камерун)", ng: "Английская (Нигерия)",
        nz: "Английская (Новая Зеландия)", za: "Английская (ЮАР)", ara: "Арабская",
        eg: "Арабская (Египет)", iq: "Арабская (Ирак)", ma: "Арабская (Марокко)",
        sy: "Арабская (Сирия)", am: "Армянская", ml: "Бамбара", be: "Бельгийская",
        bd: "Бенгальская", dz: "Берберская", mm: "Бирманская", bg: "Болгарская",
        ba: "Боснийская", brai: "Брайль", hu: "Венгерская", vn: "Вьетнамская",
        gr: "Греческая", ge: "Грузинская", dk: "Датская", af: "Дари", bt: "Дзонг-кэ",
        mv: "Дивехи", il: "Иврит", in: "Индийская", id: "Индонезийская", ie: "Ирландская",
        is: "Исландская", es: "Испанская", latam: "Испанская (Латинская Америка)",
        it: "Итальянская", kg: "Киргизская", cn: "Китайская", kr: "Корейская",
        kh: "Кхмерская", la: "Лаосская", lv: "Латышская", lt: "Литовская",
        mk: "Македонская", my: "Малайская", mt: "Мальтийская", md: "Молдавская",
        mn: "Монгольская", at: "Немецкая (Австрия)", ch: "Немецкая (Швейцария)",
        np: "Непальская", nl: "Нидерландская", gn: "Нко", no: "Норвежская",
        ir: "Персидская", pl: "Польская", pt: "Португальская", br: "Португальская (Бразилия)",
        ro: "Румынская", rs: "Сербская", lk: "Сингальская", sk: "Словацкая",
        si: "Словенская", ke: "Суахили (Кения)", tz: "Суахили (Танзания)", tj: "Таджикская",
        tw: "Тайваньская", th: "Тайская", bw: "Тсвана", tr: "Турецкая", tm: "Туркменская",
        uz: "Узбекская", pk: "Урду", fo: "Фарерская", ph: "Филиппинская", fi: "Финская",
        ca: "Французская (Канада)", cd: "Французская (Конго)", tg: "Французская (Того)",
        hr: "Хорватская", me: "Черногорская", cz: "Чешская", se: "Шведская",
        epo: "Эсперанто", ee: "Эстонская", jp: "Японская", custom: "Пользовательская"
    })
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var matches: {
        const results = Object.keys(names).filter(code => code === query || names[code].toLowerCase().includes(query));
        if (query && names[query]) return [query].concat(results.filter(code => code !== query));
        return results;
    }

    // XKB связывает варианты с раскладками по позиции, включая пустые места.
    function edit(index: int, target: int, added: string): void {
        const ordered = codes.map((code, i) => [code, variants[i] ?? ""]);
        if (added) {
            if (ordered.length >= 4) return;
            ordered.push([added, variants[ordered.length] ?? ""]);
        } else {
            const moved = ordered.splice(index, 1)[0];
            if (target >= 0) ordered.splice(target, 0, moved);
        }
        const nextLayout = ordered.map(pair => pair[0]).join(",");
        const nextVariant = ordered.map(pair => pair[1]).join(",").replace(/,+$/, "");
        if (layout !== nextLayout) source.set(layoutPath, nextLayout);
        if (variant !== nextVariant) source.set(variantPath, nextVariant);
        search.clear();
    }

    RowLayout {
        Layout.fillWidth: true
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: picker.codes.length ? "Порядок переключения · " + picker.codes.length + " из 4" : "Раскладка системы"
        }
        ResetButton {
            field: "Порядок раскладок и варианты"
            hint: "Снять локальные настройки"
            enabled: picker.source.has(picker.layoutPath) || picker.source.has(picker.variantPath)
            onClicked: {
                picker.source.reset(picker.layoutPath);
                picker.source.reset(picker.variantPath);
            }
        }
    }
    Repeater {
        model: picker.codes.length
        RowLayout {
            id: entry
            required property int index
            readonly property string code: picker.codes[index] ?? ""
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                text: (entry.index + 1) + ".  " + (picker.names[entry.code] ?? entry.code) + (picker.variants[entry.index] ? " · " + picker.variants[entry.index] : "")
                color: Tokens.text
                font.pixelSize: Tokens.body
                wrapMode: Text.Wrap
            }
            component Move: ActionButton {
                id: moveButton
                required property string glyph
                required property int target
                implicitWidth: implicitHeight
                contentItem: Item { Glyph { anchors.centerIn: parent; kind: moveButton.glyph; size: 18 } }
                Accessible.name: text + " · " + entry.code
                onClicked: picker.edit(entry.index, target, "")
            }
            Move { text: "Выше"; glyph: "up"; target: entry.index - 1; enabled: entry.index > 0 }
            Move { text: "Ниже"; glyph: "down"; target: entry.index + 1; enabled: target < picker.codes.length }
            Move { text: "Убрать"; glyph: "trash"; target: -1 }
        }
    }
    Field {
        id: search
        Layout.fillWidth: true
        visible: picker.codes.length < 4
        placeholderText: "Добавить раскладку по названию или коду XKB"
        Accessible.name: placeholderText
        onAccepted: if (picker.matches.length === 1 || picker.matches[0] === picker.query) picker.edit(-1, -1, picker.matches[0])
    }
    Flow {
        id: suggestions
        Layout.fillWidth: true
        visible: search.visible && picker.matches.length > 0
        spacing: 6
        Repeater {
            model: picker.matches.slice(0, 6)
            ActionButton {
                required property string modelData
                width: Math.min(implicitWidth, suggestions.width)
                text: picker.names[modelData] + " · " + modelData
                leadingGlyph: "plus"
                onClicked: picker.edit(-1, -1, modelData)
            }
        }
    }
    PageText {
        visible: search.visible && !picker.matches.length
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Нет совпадений. Другой код можно ввести в разделе «Коды XKB»."
    }
}
