// Runs the closeAllWindows() workaround from the shipped Dialogs.qml against a
// fake window list. Usage: node test-dialogs-close-all.js
const assert = require("assert"), fs = require("fs"), path = require("path");
const qml = fs.readFileSync(path.join(__dirname, "../../overlay/system/usr/share/lomiri/Components/Dialogs.qml"), "utf8");
const body = name => {
    const m = qml.match(new RegExp(`\\n    function ${name}\\(\\) \\{\\n[\\s\\S]*?\\n    \\}\\n`));
    assert(m, name + " not found");
    return m[0];
};
assert.strictEqual(qml.split("topLevelSurfaceList.closeAllWindows()").length - 1, 1, "a button still calls the crashing function");
assert(/function onCountChanged\(\) \{\s*finishClosingAllWindows\(\);/.test(qml));

function run(title, ids, onClose) {
    let later = [], done = 0, list = ids.slice(), api;
    const remove = id => { const i = list.indexOf(id); if (i >= 0) { list.splice(i, 1); api.finishClosingAllWindows(); } };
    const model = {
        get count() { return list.length; },
        idAt: i => list[i], indexForId: id => list.indexOf(id),
        windowAt: i => { const id = list[i]; return { close: () => onClose(id, remove, f => later.push(f), list) }; },
        closeAllWindows: () => { assert.strictEqual(list.length, 0, title + ": native loop ran with windows open"); done++; },
    };
    api = new Function("topLevelSurfaceList", "Qt", `let closingAllWindows = false;${body("closeAllWindows")}${body("finishClosingAllWindows")}return { closeAllWindows, finishClosingAllWindows };`)(model, { callLater: f => later.push(f) });
    api.closeAllWindows();
    assert.strictEqual(done, 0, title + ": finished inside the click handler");
    while (later.length) later.shift()();
    return { done, left: list.length };
}
const ok = { done: 1, left: 0 };
assert.deepStrictEqual(run("no apps", [], () => {}), ok);
assert.deepStrictEqual(run("closes at once", [1, 2, 3, 4], (id, rm) => rm(id)), ok);
assert.deepStrictEqual(run("closing one removes others", [1, 2, 3, 4], (id, rm) => { rm(id); rm(id + 1); }), ok);
assert.deepStrictEqual(run("closes later", [1, 2, 3], (id, rm, later) => later(() => rm(id))), ok);
assert.deepStrictEqual(run("app refuses to close", [1, 2], (id, rm) => { if (id === 1) rm(id); }), { done: 0, left: 1 });
console.log("PASS: power menu closes windows by id, finishes once, never runs the native loop with windows open");
