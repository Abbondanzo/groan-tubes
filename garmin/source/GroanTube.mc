import Toybox.Application;
import Toybox.Attention;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// The forearm is the tube. The accelerometer's x axis runs from 9 o'clock to 3 o'clock,
// which on the left wrist is elbow to hand, and an axis pointing up reads +1000 mG. So
// with the hand pointing down, x reads −1000 and gravity pulls the weight to the hand.
// If the weight slides uphill on screen, the sign is the other way: flip this.
const GRAVITY_SIGN = -1.0;

class Preset {
    var name as String;
    // Pitch (Hz) at the start of a fall.
    var pitch as Float;
    // Pitch change over a full fall: the first flip climbs by this fraction and flipping
    // back sags by it. Negative sags both ways (a moo).
    var glide as Float;
    // Flipping back starts this much lower.
    var reverse as Float;

    function initialize(n as String, hz as Float, g as Float, r as Float) {
        name = n;
        pitch = hz;
        glide = g;
        reverse = r;
    }
}

// Reads the wrist's tilt, runs the weight and makes the groan.
//
// A watch can't synthesize sound the way the web app does. It can only play a list of
// tones through its beeper or speaker. So when the weight starts sliding, this plans the
// rest of the slide (assuming the tilt holds) and plays it as a pitch glide, then plans
// again whenever the weight turns around, the tilt changes or the plan runs out.
class GroanTube {
    // Timer period. Most watches won't run a timer faster than 50 ms.
    const TICK_MS = 50;
    // Smoothing on the accelerometer (seconds).
    const SMOOTHING = 0.06;
    // Below this flow the reed is silent.
    const MIN_FLOW = 0.03;
    // A groan has to sound this long to count (as in src/stats.ts).
    const MIN_GROAN_S = 0.25;
    // Each tone in a planned groan, and the most in one plan.
    const SEGMENT_MS = 40;
    const MAX_SEGMENTS = 30;
    // Watches take at most 8 steps in a vibration pattern.
    const MAX_VIBES = 8;
    // Plan again if the tilt changes this much, but no more often than every REPLAN_MS.
    const REPLAN_GRAVITY = 0.3;
    const REPLAN_MS = 150;

    var slider as Slider;
    var presets as Array<Preset>;
    var presetIndex as Number = 0;
    var groans as Number = 0;
    // Buzz the wrist along with the groan. It always does if the watch's tones are off.
    var buzz as Boolean = false;
    // False until the first accelerometer reading arrives.
    var accelSeen as Boolean = false;

    private var _gravity as Float = 1.0;
    private var _timer as Timer.Timer?;
    private var _lastMs as Number = 0;
    // Seconds into the groan in progress.
    private var _sounding as Float = 0.0;
    // The plan that's playing: direction, the tilt it assumed, when it was made and
    // when it runs out.
    private var _planDir as Number = 0;
    private var _planGravity as Float = 0.0;
    private var _planAt as Number = 0;
    private var _planEnds as Number = 0;

    function initialize() {
        slider = new Slider();
        presets =
            [
                new Preset("Groan", 636.0, 0.2, 0.94),
                new Preset("Big tube", 410.0, 0.2, 0.94),
                new Preset("Moo", 300.0, -0.3, 0.95),
            ] as Array<Preset>;

        var i = Application.Storage.getValue("preset");
        if (i instanceof Number && i >= 0 && i < presets.size()) {
            presetIndex = i;
        }
        var n = Application.Storage.getValue("groans");
        if (n instanceof Number) {
            groans = n;
        }
        var b = Application.Storage.getValue("buzz");
        if (b instanceof Boolean) {
            buzz = b;
        }
    }

    function start() as Void {
        Sensor.enableSensorEvents(method(:onSensor));
        _lastMs = System.getTimer();
        var t = new Timer.Timer();
        t.start(method(:onTick), TICK_MS, true);
        _timer = t;
    }

    function stop() as Void {
        var t = _timer;
        if (t != null) {
            t.stop();
            _timer = null;
        }
        Sensor.enableSensorEvents(null);
        Application.Storage.setValue("groans", groans);
    }

    // Keeps the sensors awake; the readings themselves come from Sensor.getInfo().
    function onSensor(info as Sensor.Info) as Void {}

    function preset() as Preset {
        return presets[presetIndex];
    }

    function nextPreset() as Void {
        presetIndex = (presetIndex + 1) % presets.size();
        Application.Storage.setValue("preset", presetIndex);
    }

    function toggleBuzz() as Void {
        buzz = !buzz;
        Application.Storage.setValue("buzz", buzz);
    }

    function onTick() as Void {
        var now = System.getTimer();
        var dt = (now - _lastMs) / 1000.0;
        _lastMs = now;
        // After a pause (a notification, the app in the background), carry on smoothly.
        if (dt <= 0.0 || dt > 0.5) {
            dt = TICK_MS / 1000.0;
        }

        var raw = readGravity();
        if (raw != null) {
            accelSeen = true;
            _gravity += (raw - _gravity) * (1.0 - Math.pow(Math.E, -dt / SMOOTHING).toFloat());
        }

        var impact = slider.step(dt, _gravity);

        if (slider.flow() >= MIN_FLOW) {
            _sounding += dt;
            var turned = slider.direction() != _planDir;
            var ranOut = now + TICK_MS >= _planEnds;
            var retilted =
                absf(_gravity - _planGravity) > REPLAN_GRAVITY && now - _planAt >= REPLAN_MS;
            if (turned || ranOut || retilted) {
                groan(now);
            }
        } else {
            if (_sounding >= MIN_GROAN_S) {
                groans++;
            }
            _sounding = 0.0;
            _planDir = 0;
            _planEnds = 0;
        }

        if (impact > 0.0) {
            thunk(impact);
        }
        WatchUi.requestUpdate();
    }

    // Gravity along the forearm, −1..1 (positive pulls toward the hand), or null without
    // a usable reading.
    private function readGravity() as Float? {
        var a = Sensor.getInfo().accel;
        if (a == null || a.size() < 3) {
            return null;
        }
        var x = a[0].toFloat();
        var y = a[1].toFloat();
        var z = a[2].toFloat();
        var g = Math.sqrt(x * x + y * y + z * z).toFloat();
        // A hard swing or a drop: no sense of which way is down.
        if (g < 300.0) {
            return null;
        }
        return clampf((GRAVITY_SIGN * x) / g, -1.0, 1.0);
    }

    // Plans the rest of this slide and plays it.
    private function groan(now as Number) as Void {
        var p = preset();
        var sim = slider.copy();
        var pitches = [] as Array<Number>;
        var flows = [] as Array<Float>;
        while (pitches.size() < MAX_SEGMENTS) {
            sim.step(SEGMENT_MS / 1000.0, _gravity);
            if (sim.flow() < MIN_FLOW) {
                break;
            }
            pitches.add(pitchOf(p, sim));
            flows.add(sim.flow());
        }

        _planDir = slider.direction();
        _planGravity = _gravity;
        _planAt = now;
        _planEnds = now + pitches.size() * SEGMENT_MS;
        if (pitches.size() == 0) {
            return;
        }

        var settings = System.getDeviceSettings();
        if (settings.tonesOn && Attention has :playTone && Attention has :ToneProfile) {
            var tones = [] as Array<Attention.ToneProfile>;
            for (var i = 0; i < pitches.size(); i++) {
                tones.add(new Attention.ToneProfile(pitches[i], SEGMENT_MS));
            }
            Attention.playTone({ :toneProfile => tones, :repeatCount => 0 });
        }
        if ((buzz || !settings.tonesOn) && settings.vibrateOn && Attention has :vibrate) {
            buzzAlong(flows);
        }
    }

    // Forward (toward the elbow) the air column shrinks and the pitch climbs; flipping
    // back it grows and the pitch sags. As in src/audio.ts, exaggerated: a single tone
    // has no timbre to sweep.
    private function pitchOf(p as Preset, s as Slider) as Number {
        var t = s.travel();
        var hz =
            s.direction() > 0
                ? p.pitch * p.reverse * (1.0 - absf(p.glide) * t)
                : p.pitch * (1.0 + p.glide * t);
        return hz.toNumber();
    }

    // A vibration that follows the airflow, in at most MAX_VIBES steps.
    private function buzzAlong(flows as Array<Float>) as Void {
        var per = (flows.size() + MAX_VIBES - 1) / MAX_VIBES;
        var vibes = [] as Array<Attention.VibeProfile>;
        for (var i = 0; i < flows.size(); i += per) {
            var sum = 0.0;
            var count = 0;
            for (var j = i; j < i + per && j < flows.size(); j++) {
                sum += flows[j];
                count++;
            }
            var duty = (20 + (50 * sum) / count).toNumber();
            vibes.add(new Attention.VibeProfile(duty, count * SEGMENT_MS));
        }
        Attention.vibrate(vibes);
    }

    // The weight hitting the end cap: a knock on the wrist.
    private function thunk(strength as Float) as Void {
        if (!System.getDeviceSettings().vibrateOn || !(Attention has :vibrate)) {
            return;
        }
        var duty = (40 + 60 * clampf(strength, 0.0, 1.0)).toNumber();
        Attention.vibrate([new Attention.VibeProfile(duty, 60)] as Array<Attention.VibeProfile>);
    }
}
