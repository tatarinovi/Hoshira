pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick

UmbrielMotionChoices {
    id: picker
    required property var source
    required property string path
    required property string kind
    property var bundled: []
    readonly property bool workspace: path === "animation.workspaces.effect"
    readonly property string stylePath: "animation.workspaces.style"
    readonly property var presets: source.get("effects.preset", {})
    readonly property var pools: source.get("effects.pool", {})
    objectName: path
    current: source.get(path, "")
    canReset: source.has(path) || (workspace && source.has(stylePath))
    visible: options.length > 1 || canReset

    // Имена пресетов и наборов общие. Не подключаем одноимённый системный
    // файл поверх определения из конфигурации пользователя.
    function defined(name: string): bool {
        return Object.keys(presets).includes(name) || Object.keys(pools).includes(name);
    }

    options: {
        const entries = [["", kind === "animation" ? Tr.t("umbrielMotionPreset.standard") : Tr.t("common.no")]];
        for (const [name, label] of bundled) {
            if (!defined(name) || presets[name]?.kind === kind) entries.push([name, label]);
        }
        for (const name of Object.keys(presets)) {
            if (presets[name].kind !== kind || bundled.some(item => item[0] === name)) continue;
            // Штатные шейдеры предназначены для конкретных переходов.
            if (kind === "animation" && ["reveal", "squash", "workspace_wipe"].includes(name)) continue;
            entries.push([name, name]);
        }
        for (const name of Object.keys(pools)) {
            if (pools[name].kind === kind) entries.push([name, Tr.t("umbrielMotionPreset.presetPrefix") + name]);
        }
        if (!entries.some(item => item[0] === current)) entries.push([current, current]);
        return entries;
    }

    onChosen: name => {
        if (bundled.some(item => item[0] === name) && !defined(name)) {
            const file = "/usr/share/umbriel/effects/" + kind + "/" + name + "/effect.toml";
            const files = source.local("include.files", []);
            if (!files.includes(file) && !source.local("include.optional.files", []).includes(file))
                source.set("include.files", files.concat([file]));
        }
        if (workspace && name === "workspace_wipe") source.set(stylePath, "reveal");
        if (workspace && !name) source.set(stylePath, "slide");
        source.set(path, name);
    }
    onReset: {
        if (workspace) source.reset(stylePath);
        source.reset(path);
    }
}
