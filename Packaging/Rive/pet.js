'use strict';

const canvas = document.getElementById('sheep');
const machine = 'Sheep';
const durations = Object.freeze({
    Write: 800, Discard: 850, Recover: 817, Wake: 700, Blink: 817,
    Tea: 2450, Music: 2767, Work: 2483, Read: 2783
});
const activities = new Set(['Blink', 'Tea', 'Music', 'Work', 'Read']);
const queue = [];
let inputs = new Map();
let runtime;
let processing = false;
let reduced = false;
let pauseTimer;
let scheduleTimer;
let selectedActivities = [];
let intervalSeconds = 20;
let lastActivity;

function bytes(encoded) {
    return Uint8Array.from(atob(encoded), character => character.charCodeAt(0)).buffer;
}

function drain() {
    if (!runtime || processing || queue.length === 0) return;
    const action = queue.shift();
    const trigger = inputs.get(action);
    if (!trigger) return;
    processing = true;
    trigger.fire();
    setTimeout(() => {
        processing = false;
        drain();
    }, durations[action] + 95);
}

function scheduleIdleActivity() {
    clearInterval(scheduleTimer);
    if (reduced || document.hidden || inputs.size === 0 || selectedActivities.length === 0) return;
    scheduleTimer = setInterval(() => {
        if (document.hidden || processing || queue.length > 0) return;
        const choices = selectedActivities.length > 1
            ? selectedActivities.filter(activity => activity !== lastActivity)
            : selectedActivities;
        lastActivity = choices[Math.floor(Math.random() * choices.length)];
        window.queueSheepAction(lastActivity);
    }, intervalSeconds * 1000);
}

window.setSheepSchedule = function (selection, seconds) {
    selectedActivities = [...new Set(selection.filter(activity => activities.has(activity)))];
    intervalSeconds = Math.max(5, Math.min(300, seconds));
    lastActivity = undefined;
    scheduleIdleActivity();
};

window.queueSheepAction = function (action, count = 1) {
    if (reduced || !Object.hasOwn(durations, action)) return;
    for (let index = 0; index < Math.min(count, 20); index += 1) queue.push(action);
    drain();
};

window.setSheepMode = function (upright) {
    const switchInput = inputs.get('Upright');
    if (!switchInput) return;
    switchInput.value = Boolean(upright);
    if (reduced) {
        runtime.play(machine);
        clearTimeout(pauseTimer);
        pauseTimer = setTimeout(() => runtime.pause(machine), 90);
    }
};

window.resizeSheep = function () {
    if (runtime) runtime.resizeDrawingSurfaceToCanvas();
};

window.loadSheep = function (wasm, asset, reduceMotion = false, upright = false) {
    reduced = reduceMotion;
    rive.RuntimeLoader.setWasmBinary(bytes(wasm));
    rive.RuntimeLoader.setWasmFallbackUrl(null);
    runtime = new rive.Rive({
        buffer: bytes(asset),
        canvas,
        autoplay: true,
        stateMachines: machine,
        layout: new rive.Layout({ fit: rive.Fit.Contain, alignment: rive.Alignment.Center }),
        onLoad: () => {
            inputs = new Map(runtime.stateMachineInputs(machine).map(input => [input.name, input]));
            runtime.resizeDrawingSurfaceToCanvas();
            window.setSheepMode(upright);
            if (!reduceMotion) drain();
            scheduleIdleActivity();
            window.webkit?.messageHandlers?.pet?.postMessage('ready');
        },
        onLoadError: event => window.webkit?.messageHandlers?.pet?.postMessage('failed: ' + String(event.data ?? event))
    });
    addEventListener('resize', () => runtime.resizeDrawingSurfaceToCanvas());
    if (typeof ResizeObserver !== 'undefined') {
        new ResizeObserver(() => runtime?.resizeDrawingSurfaceToCanvas()).observe(canvas);
    }
    document.addEventListener('visibilitychange', scheduleIdleActivity);
};
