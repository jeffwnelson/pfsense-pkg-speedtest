// Copyright 2026 Jeff Nelson
// Licensed under the Apache License, Version 2.0.
// Run the widget script with controlled AJAX responses and interval ticks.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const template = fs.readFileSync('files/usr/local/www/widgets/widgets/speedtest.widget.php', 'utf8');
const script = template.split('<script>')[1].split('</script>')[0]
    .replace(/<\?=json_encode\(gettext\('([^']*)'\)\)\?>/g, (_, text) => JSON.stringify(text))
    .replace(/<\?=.*?\?>/g, 'false');

function widget() {
    const timers = new Map();
    const clicks = {};
    const events = [];
    const state = { rows: 'original', disabled: false, timers };
    const element = {
        on(event, selector, handler) {
            if (handler) clicks[selector] = handler;
            else clicks.reload = selector;
        },
        text(value) { state.message = value; return this; },
        html(value) { state.rows = value; return this; },
        attr(name, value) {
            if (name === 'data-gw') return 'WAN';
            if (name === 'disabled') state.disabled = !!value;
            return this;
        },
        prop(name, value) {
            if (value === undefined) return state.disabled;
            return this.attr(name, value);
        },
        removeAttr(name) { return this.attr(name, false); },
        hasClass() { return false; },
    };
    for (const name of ['closest','find','first','prepend','not','each','filter','trigger',
        'toggleClass','removeClass','addClass']) element[name] = () => element;
    const $ = () => element;
    $.ajax = options => {
        assert.equal(options.dataType, 'json');
        const callbacks = {};
        const req = {
            done(fn) { callbacks.done = fn; return this; },
            fail(fn) { callbacks.fail = fn; return this; },
            always(fn) { callbacks.always = fn; return this; },
            abort() {},
        };
        state.reply = (value) => {
            if (typeof value === 'string') callbacks.fail({responseText: value, status: 200}, 'parsererror');
            else if (!value) callbacks.fail({status: 503}, 'error');
            else callbacks.done(value);
            if (callbacks.always) callbacks.always();
        };
        return req;
    };
    vm.runInNewContext(script, {
        $, events,
        setInterval(fn, ms) { timers.set(ms, fn); return ms; },
        clearInterval(ms) { timers.delete(ms); },
        window: {location: {reload() { state.reloaded = true; }}},
    });
    events[0]();
    state.click = key => clicks[key].call(element, {preventDefault() {}});
    state.tick = ms => timers.get(ms)();
    return state;
}

for (const phase of ['idle', 'start', 'poll']) {
    const w = widget();
    if (phase === 'idle') w.tick(60000);
    else w.click('.speedtest-run');
    if (phase === 'poll') {
        w.reply({ok: true});
        w.tick(2000);
    }
    w.reply('SESSION_TIMEOUT\n');
    assert.equal(w.rows, 'original');
    assert.match(w.message, /Session expired/);
    assert.equal(w.timers.size, 0);
    assert.equal(w.disabled, true);
    w.click('reload');
    assert.equal(w.reloaded, true);
}

const w = widget();
w.click('.speedtest-run');
w.reply({ok: true});
for (let i = 0; i < 2; i++) {
    w.tick(2000);
    w.reply(null);
    assert.equal(w.disabled, true);
}
w.tick(2000);
w.reply({running: {gateway: 'WAN'}, rows_html: 'running'});
for (let i = 0; i < 3; i++) {
    w.tick(2000);
    w.reply(null);
}
assert.equal(w.rows, 'running');
assert.equal(w.disabled, false);
assert.equal(w.timers.has(2000), false);
w.tick(60000);
w.reply({running: null, rows_html: 'complete'});
assert.equal(w.rows, 'complete');
assert.equal(w.message, '');
