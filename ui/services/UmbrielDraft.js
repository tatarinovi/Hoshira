.pragma library

function table(value) { return value !== null && typeof value === "object" && !Array.isArray(value); }
function parts(path) { return Array.isArray(path) ? path : path.split("."); }
function read(root, path, fallback) {
    let value = root;
    for (const k of parts(path)) {
        if (!table(value) || !Object.prototype.hasOwnProperty.call(value,k)) return fallback;
        value = value[k];
    }
    return value;
}

// Match Umbriel's overlay semantics, including the empty-list override for rules.
function merge(base, overlay) {
    if (Array.isArray(base) && Array.isArray(overlay) && overlay.length && base.every(table) && overlay.every(table))
        return base.concat(overlay);
    if (!table(base) || !table(overlay)) return overlay;
    const result = Object.assign(Object.create(null), base);
    for (const k of Object.keys(overlay)) result[k] = merge(result[k], overlay[k]);
    return result;
}

function update(root, path, value) {
    const result = Object.assign(Object.create(null), table(root) ? root : {});
    const key = path[0];
    if (path.length > 1) {
        const child = update(result[key], path.slice(1), value);
        if (Object.keys(child).length) result[key] = child;
        else delete result[key];
    } else if (value == null) delete result[key];
    else result[key] = value;
    return result;
}

function apply(original, changes) {
    return changes.reduce((root, entry) => update(root, entry.path, entry.value), original);
}

function prefix(parent, child) {
    return parent.length <= child.length && parent.every((key,i) => key === child[i]);
}

function patch(original, changes, path, value) {
    const keys = parts(path);
    if (!keys.length) return changes;
    const parent = changes.find(entry => prefix(entry.path, keys));
    const target = parent?.path ?? keys;
    const result = changes.filter(entry => !prefix(target, entry.path));
    const next = target.length === keys.length ? value : update(parent.value, keys.slice(target.length), value);
    if (JSON.stringify(read(original, target, null)) !== JSON.stringify(next))
        result.push({path:target, value:next});
    return result;
}
