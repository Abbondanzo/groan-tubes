import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The tube runs across the face, along the forearm (9 o'clock to 3 o'clock), so the
// weight slides toward whichever side of the screen is down.
//
// Colours are picked to survive two-colour screens (Instinct): light grey and yellow
// map to white there, while orange or dark grey would vanish into the black.
class GroanTubeView extends WatchUi.View {
    private var _tube as GroanTube;

    function initialize(tube as GroanTube) {
        View.initialize();
        _tube = tube;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var len = (w * 7) / 10;
        var thick = h / 7;
        var x0 = (w - len) / 2;
        var y0 = (h - thick) / 2;
        var cap = thick / 4;

        // Glass, then the end caps.
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRectangle(x0, y0, len, thick);
        dc.fillRectangle(x0 - cap, y0 - 3, cap, thick + 6);
        dc.fillRectangle(x0 + len, y0 - 3, cap, thick + 6);

        // The weight.
        var puck = thick - 6;
        var x = x0 + 3 + ((len - 6 - puck) * _tube.slider.pos).toNumber();
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y0 + 3, puck, puck, puck / 4);

        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var small = Graphics.FONT_SMALL;
        var tiny = Graphics.FONT_XTINY;
        var gap = dc.getFontHeight(small) / 2 + 8;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, y0 - gap, small, _tube.preset().name, center);

        // Lines below the tube hang from its bottom edge, so two-line text can't creep up
        // over the glass.
        var top = Graphics.TEXT_JUSTIFY_CENTER;
        var below = y0 + thick + 8;
        if (!_tube.accelSeen) {
            dc.drawText(w / 2, below, tiny, "Waiting for the\naccelerometer", top);
            return;
        }
        var n = _tube.groans;
        dc.drawText(w / 2, below, tiny, n == 1 ? "1 groan" : n.format("%d") + " groans", top);
        if (_tube.buzz) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, below + dc.getFontHeight(tiny), tiny, "Buzz on", top);
        }
    }
}

class GroanTubeDelegate extends WatchUi.BehaviorDelegate {
    private var _tube as GroanTube;

    function initialize(tube as GroanTube) {
        BehaviorDelegate.initialize();
        _tube = tube;
    }

    // START, or a tap on touchscreen watches: the next sound.
    function onSelect() as Boolean {
        _tube.nextPreset();
        WatchUi.requestUpdate();
        return true;
    }

    // MENU (hold UP on most watches): buzz the wrist along with the groan.
    function onMenu() as Boolean {
        _tube.toggleBuzz();
        WatchUi.requestUpdate();
        return true;
    }

    // A long press on the screen does the same. Touch watches with only two buttons
    // (Venu 4) have no MENU key.
    function onHold(event as WatchUi.ClickEvent) as Boolean {
        return onMenu();
    }
}
