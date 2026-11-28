import assert from "node:assert/strict";
import test from "node:test";

import { advance, hasArrived, isWheel, wheelTarget } from "../ui/scroll-motion.mjs";

const STIFFNESS = 20;

function run(frameRate, duration, target) {
    let state = { position: 0, velocity: 0 };
    const positions = [0];
    for (let frame = 0; frame < frameRate * duration; frame++) {
        state = advance(state.position, state.velocity, target, 1 / frameRate, STIFFNESS);
        positions.push(state.position);
    }
    return { ...state, positions };
}

test("arrives without going too far or back", () => {
    const { position, velocity, positions } = run(60, 1, 300);
    assert.ok(hasArrived(position, velocity, 300));
    for (let frame = 1; frame < positions.length; frame++) {
        assert.ok(positions[frame] >= positions[frame - 1]);
        assert.ok(positions[frame] <= 300);
    }
});

test("moves the same way at every frame rate", () => {
    const slow = run(60, 0.1, 300);
    const fast = run(240, 0.1, 300);
    assert.ok(Math.abs(slow.position - fast.position) < 0.001);
});

test("keeps the velocity when the target moves", () => {
    const before = run(60, 0.1, 300);
    const after = advance(before.position, before.velocity, 600, 0.0001, STIFFNESS);
    assert.ok(Math.abs(after.velocity - before.velocity) < 20);
});

test("doesn't jump after a stutter", () => {
    const stutter = advance(0, 0, 300, 2, STIFFNESS);
    assert.deepEqual(stutter, advance(0, 0, 300, 0.05, STIFFNESS));
});

test("goes further when the wheel turns fast", () => {
    const first = wheelTarget(0, 0, -120);
    const second = wheelTarget(0, first, -120);
    assert.equal(first, 120);
    assert.ok(second - first > 120);
    assert.ok(wheelTarget(0, 100000, -120) - 100000 <= 180);
});

test("turns around at once", () => {
    assert.equal(wheelTarget(1000, 2000, 120), 880);
});

test("adds up the small steps of a fine wheel", () => {
    let target = 0;
    for (let step = 0; step < 8; step++) {
        target = wheelTarget(0, target, -15);
    }
    assert.ok(target >= 120 && target < 160);
});

test("recognises a wheel that Qt reports as a touchpad", () => {
    assert.ok(isWheel(-15, -120, false));
    assert.ok(isWheel(30, 240, false));
});

test("recognises a wheel without pixels, also a fine one", () => {
    assert.ok(isWheel(0, -120, false));
    assert.ok(isWheel(0, -15, false));
});

test("recognises a touchpad, with and without phases", () => {
    assert.ok(!isWheel(-15, -120, true));
    assert.ok(!isWheel(-3, -24, false));
});
