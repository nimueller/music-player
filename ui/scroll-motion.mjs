// The motion of SmoothScroll.qml. Without QML, so that Node can test it
// (tests/scroll-motion.test.mjs).

const NOTCH_ANGLE = 120;
// Pixels per notch of a mouse wheel
const NOTCH_DISTANCE = 120;
// Turning the wheel fast goes further: at this remaining distance, a notch
// counts twice, up to the maximum.
const DOUBLING_DISTANCE = 1000;
const MAXIMUM_FACTOR = 1.5;
// After a stutter, the motion goes on from where it was instead of jumping.
const LONGEST_FRAME = 0.05;
const ARRIVED_DISTANCE = 0.5;
const ARRIVED_VELOCITY = 10;

// Whether an event comes from a mouse wheel, not from a touchpad. Qt can't be
// asked: on Wayland it has reported a mouse as a touchpad, with 15 pixels and
// an angle of 120 per notch. But a wheel turns by whole notches and, unlike
// fingers, doesn't begin or end a gesture.
export function isWheel(pixels, angle, hasPhase) {
    if (pixels === 0) {
        return true;
    }
    return !hasPhase && angle !== 0 && angle % NOTCH_ANGLE === 0;
}

// Where a turn of the wheel leads. In the other direction, what is left of the
// earlier turns doesn't count.
export function wheelTarget(position, target, angle) {
    const direction = -Math.sign(angle);
    const remaining = Math.max(0, (target - position) * direction);
    const factor = Math.min(MAXIMUM_FACTOR, 1 + remaining / DOUBLING_DISTANCE);
    const distance = Math.abs(angle) / NOTCH_ANGLE * NOTCH_DISTANCE * factor;
    return position + direction * (remaining + distance);
}

// One frame of a critically damped spring: the velocity never jumps, also when
// the target does, and the result doesn't depend on the frame rate.
export function advance(position, velocity, target, seconds, stiffness) {
    const time = Math.min(seconds, LONGEST_FRAME);
    const offset = position - target;
    const pull = velocity + stiffness * offset;
    const decay = Math.exp(-stiffness * time);
    return {
        position: target + (offset + pull * time) * decay,
        velocity: (velocity - stiffness * pull * time) * decay,
    };
}

export function hasArrived(position, velocity, target) {
    const isClose = Math.abs(target - position) < ARRIVED_DISTANCE;
    return isClose && Math.abs(velocity) < ARRIVED_VELOCITY;
}
