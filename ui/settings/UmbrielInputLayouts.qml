pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        us: Tr.t("layout.us"), ru: Tr.t("layout.ru"), ua: Tr.t("layout.ua"), by: Tr.t("layout.by"),
        kz: Tr.t("layout.kz"), de: Tr.t("layout.de"), fr: Tr.t("layout.fr"), gb: Tr.t("layout.gb"),
        az: Tr.t("layout.az"), al: Tr.t("layout.al"), et: Tr.t("layout.et"), au: Tr.t("layout.au"),
        gh: Tr.t("layout.gh"), cm: Tr.t("layout.cm"), ng: Tr.t("layout.ng"),
        nz: Tr.t("layout.nz"), za: Tr.t("layout.za"), ara: Tr.t("layout.ara"),
        eg: Tr.t("layout.eg"), iq: Tr.t("layout.iq"), ma: Tr.t("layout.ma"),
        sy: Tr.t("layout.sy"), am: Tr.t("layout.am"), ml: Tr.t("layout.ml"), be: Tr.t("layout.be"),
        bd: Tr.t("layout.bd"), dz: Tr.t("layout.dz"), mm: Tr.t("layout.mm"), bg: Tr.t("layout.bg"),
        ba: Tr.t("layout.ba"), brai: Tr.t("layout.brai"), hu: Tr.t("layout.hu"), vn: Tr.t("layout.vn"),
        gr: Tr.t("layout.gr"), ge: Tr.t("layout.ge"), dk: Tr.t("layout.dk"), af: Tr.t("layout.af"), bt: Tr.t("layout.bt"),
        mv: Tr.t("layout.mv"), il: Tr.t("layout.il"), in: Tr.t("layout.in"), id: Tr.t("layout.id"), ie: Tr.t("layout.ie"),
        is: Tr.t("layout.is"), es: Tr.t("layout.es"), latam: Tr.t("layout.latam"),
        it: Tr.t("layout.it"), kg: Tr.t("layout.kg"), cn: Tr.t("layout.cn"), kr: Tr.t("layout.kr"),
        kh: Tr.t("layout.kh"), la: Tr.t("layout.la"), lv: Tr.t("layout.lv"), lt: Tr.t("layout.lt"),
        mk: Tr.t("layout.mk"), my: Tr.t("layout.my"), mt: Tr.t("layout.mt"), md: Tr.t("layout.md"),
        mn: Tr.t("layout.mn"), at: Tr.t("layout.at"), ch: Tr.t("layout.ch"),
        np: Tr.t("layout.np"), nl: Tr.t("layout.nl"), gn: Tr.t("layout.gn"), no: Tr.t("layout.no"),
        ir: Tr.t("layout.ir"), pl: Tr.t("layout.pl"), pt: Tr.t("layout.pt"), br: Tr.t("layout.br"),
        ro: Tr.t("layout.ro"), rs: Tr.t("layout.rs"), lk: Tr.t("layout.lk"), sk: Tr.t("layout.sk"),
        si: Tr.t("layout.si"), ke: Tr.t("layout.ke"), tz: Tr.t("layout.tz"), tj: Tr.t("layout.tj"),
        tw: Tr.t("layout.tw"), th: Tr.t("layout.th"), bw: Tr.t("layout.bw"), tr: Tr.t("layout.tr"), tm: Tr.t("layout.tm"),
        uz: Tr.t("layout.uz"), pk: Tr.t("layout.pk"), fo: Tr.t("layout.fo"), ph: Tr.t("layout.ph"), fi: Tr.t("layout.fi"),
        ca: Tr.t("layout.ca"), cd: Tr.t("layout.cd"), tg: Tr.t("layout.tg"),
        hr: Tr.t("layout.hr"), me: Tr.t("layout.me"), cz: Tr.t("layout.cz"), se: Tr.t("layout.se"),
        epo: Tr.t("layout.epo"), ee: Tr.t("layout.ee"), jp: Tr.t("layout.jp"), custom: Tr.t("layout.custom")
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
            text: picker.codes.length ? Tr.t("layout.orderSwitch") + picker.codes.length + Tr.t("layout.ofFour") : Tr.t("layout.layout")
        }
        ResetButton {
            field: Tr.t("layout.field")
            hint: Tr.t("layout.removeSettings")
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
            Move { text: Tr.t("common.higher"); glyph: "up"; target: entry.index - 1; enabled: entry.index > 0 }
            Move { text: Tr.t("layout.lower"); glyph: "down"; target: entry.index + 1; enabled: target < picker.codes.length }
            Move { text: Tr.t("layout.remove"); glyph: "trash"; target: -1 }
        }
    }
    Field {
        id: search
        Layout.fillWidth: true
        visible: picker.codes.length < 4
        placeholderText: Tr.t("layout.addXkb")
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
        text: Tr.t("layout.noMatchesXkb")
    }
}
