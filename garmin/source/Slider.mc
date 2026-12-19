import Toybox.Lang;
import Toybox.Math;

// The sliding weight inside the tube: a port of src/physics.ts. Keep the two in step.
//
// Position runs 0 (the elbow end of the forearm) to 1 (the hand end). Gravity along the
// tube is −1..1: positive pulls toward the hand. Air drag means the weight quickly
// reaches a terminal speed, so velocity eases toward (terminal speed × gravity).

// Tube lengths per second when the tube is vertical.
const TERMINAL_SPEED = 1.25;
// How quickly the weight gets up to speed (seconds).
const RESPONSE = 0.09;
// Below this gravity component the weight sticks (static friction).
const STICTION = 0.12;
// A thunk needs a run-up: this much of the tube since the weight last started or turned.
const MIN_RUN = 0.2;
// …and an impact faster than this fraction of terminal speed.
const MIN_IMPACT = 0.25;

function absf(x as Float) as Float {
    return x < 0 ? -x : x;
}

function signf(x as Float) as Number {
    return x > 0 ? 1 : x < 0 ? -1 : 0;
}

function clampf(x as Float, lo as Float, hi as Float) as Float {
    return x < lo ? lo : x > hi ? hi : x;
}

class Slider {
    var pos as Float = 1.0;
    var vel as Float = 0.0;
    // Where the current run started (last rest or turnaround).
    var runStart as Float = 1.0;

    function initialize() {}

    function copy() as Slider {
        var s = new Slider();
        s.pos = pos;
        s.vel = vel;
        s.runStart = runStart;
        return s;
    }

    // Advances the simulation. Returns the impact speed (0..1) if the weight hit an end
    // cap after a real run-up, else 0.
    function step(dt as Float, gravity as Float) as Float {
        var g = absf(gravity) < STICTION && absf(vel) < 0.05 ? 0.0 : gravity;
        var target = g * TERMINAL_SPEED;

        // Resting against a cap with gravity pressing into it: stay put, or every slow
        // tick would register as a fresh hit.
        if ((pos >= 1.0 && target >= 0.0) || (pos <= 0.0 && target <= 0.0)) {
            vel = 0.0;
            runStart = pos;
            return 0.0;
        }

        var before = signf(vel);
        vel += (target - vel) * (1.0 - Math.pow(Math.E, -dt / RESPONSE).toFloat());
        var after = signf(vel);
        if (before == 0 || (after != 0 && after != before)) {
            runStart = pos;
        }
        pos += vel * dt;

        if (pos < 1.0 && pos > 0.0) {
            return 0.0;
        }

        var end = pos >= 1.0 ? 1.0 : 0.0;
        var speed = absf(vel) / TERMINAL_SPEED;
        var run = absf(end - runStart);
        pos = end;
        vel = 0.0;
        runStart = end;
        return run >= MIN_RUN && speed >= MIN_IMPACT ? speed : 0.0;
    }

    // Air flow through the reed, 0..1.
    function flow() as Float {
        var f = absf(vel) / TERMINAL_SPEED;
        return f > 1.0 ? 1.0 : f;
    }

    // +1 sliding toward the hand, −1 toward the elbow, 0 at rest.
    function direction() as Number {
        return signf(vel);
    }

    // How far through the fall the weight is, 0..1, measured against the whole tube.
    function travel() as Float {
        if (vel > 0) {
            return pos;
        }
        if (vel < 0) {
            return 1.0 - pos;
        }
        return 0.0;
    }
}
