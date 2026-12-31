.pragma library
.import "../i18n/Tr.js" as Tr

// Имена, содержащие точки, остаются одним сегментом. Индекс записи не попадает в IPC.
function resolve(field, names) {
    let i = 0
    return field.parts.map(p => p === "<name>" ? names[i++] : p.replace("[]", ""))
}

function keys(source, path) {
    const result = []
    for (const table of [source.get(path, {}), source.local(path, {}), source.inherited(path, {})]) {
        if (!table || typeof table !== "object") continue
        for (const key of Object.keys(table))
            if (!result.includes(key)) result.push(key)
    }
    return result.sort()
}

function lookup(table, path, fallback) {
    for (const key of path) {
        if (!table || !Object.prototype.hasOwnProperty.call(table, key)) return fallback
        table = table[key]
    }
    return table ?? fallback
}

function changed(table, path, value) {
    const copy = Object.assign({}, table)
    const key = path[0]
    const item = path.length === 1 ? value : changed(copy[key], path.slice(1), value)
    if (item === undefined || (value === undefined && !Object.keys(item).length))
        delete copy[key]
    else
        copy[key] = item
    return copy
}

function describeRow(row, index) {
    const match = row.match || {}
    const label = row.name ?? row.index ?? match.app_id ?? match.title ?? match.namespace ?? match.sandbox_engine
    return "№ " + (index + 1) + "  ·  " + (label ?? (Object.keys(row).join(", ") || Tr.t("common.newRecording")))
}

function saveRows(source, path, rows) {
    if (rows.length) source.set(path, rows)
    else source.reset(path)
}

// Сокращённая форма допускается у привязок и множителя прокрутки.
function expand(value) {
    if (typeof value === "string") return {action: value}
    if (typeof value === "number") return {horizontal: value, vertical: value}
    return value
}

function read(source, path, array, row) {
    if (array.length) {
        const value = lookup(row, path.slice(array.length), null)
        return {value, local: value !== null, inherited: null}
    }
    const parent = path.slice(0, -1)
    const key = path.slice(-1)
    const effective = source.get(parent, null)
    const included = source.inherited(parent, null)
    return {
        local: source.has(path),
        value: source.get(path, lookup(expand(effective), key, null)),
        inherited: source.inherited(path, lookup(expand(included), key, null))
    }
}

function write(source, path, array, index, value) {
    if (array.length) {
        const rows = source.local(array, []).slice()
        if (index < 0 || index >= rows.length) return
        rows[index] = changed(rows[index], path.slice(array.length), value)
        saveRows(source, array, rows)
        return
    }
    if (value === undefined) {
        source.reset(path)
        return
    }
    const parent = path.slice(0, -1)
    const old = source.get(parent, null)
    if (typeof old === "string" || typeof old === "number") {
        source.set(parent, changed(expand(old), path.slice(-1), value))
        return
    }
    source.set(path, value)
}

function variants(type) {
    switch (type) {
    case "string_or_table": return ["string", "table"]
    case "float_or_table": return ["float", "table"]
    case "int_or_string_array": return ["enum", "int", "string_array"]
    case "int_or_string": return ["int", "string"]
    case "string_or_string_array": return ["string", "string_array"]
    case "enum_or_array": return ["enum", "enum_array"]
    default: return [type]
    }
}

function variant(type, value) {
    const choices = variants(type)
    if (choices.length === 1 || value === null) return choices[0]
    if (Array.isArray(value)) return choices[choices.length - 1]
    if (typeof value === "object") return "table"
    if (typeof value === "number") return type === "float_or_table" ? "float" : "int"
    return choices.includes("enum") ? "enum" : "string"
}

function tuple(opt) {
    if (opt.format === "bezier") return [0, 0, 1, 1]
    if (opt.path === "input.tablet.calibration_matrix") return [1, 0, 0, 0, 1, 0]
    if (opt.path === "output.<name>.position") return [0, 0]
    return null
}

function parse(opt, kind, text) {
    if (kind === "color" && !/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(text)) return null
    if (kind !== "int" && kind !== "float") return text
    const normalized = text.trim().replace(",", ".")
    if (!/^[+-]?(\d+(\.\d*)?|\.\d+)([eE][+-]?\d+)?$/.test(normalized)) return null
    const n = Number(normalized)
    if (!Number.isFinite(n) || (kind === "int" && !Number.isSafeInteger(n))) return null
    return n < opt.min || n > opt.max ? null : n
}
