import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class GroanTubesApp extends Application.AppBase {
    private var _tube as GroanTube;

    function initialize() {
        AppBase.initialize();
        _tube = new GroanTube();
    }

    function onStart(state as Dictionary?) as Void {
        _tube.start();
    }

    // Leaving the app stops the sensors and the timer and saves the count.
    function onStop(state as Dictionary?) as Void {
        _tube.stop();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new GroanTubeView(_tube), new GroanTubeDelegate(_tube)];
    }
}
