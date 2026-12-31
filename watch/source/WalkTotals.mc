import Toybox.Activity;
import Toybox.Lang;

class WalkTotals {
    private var _earlierMillis as Number = 0;
    private var _earlierMetres as Float = 0.0;

    function initialize(paused as PausedState?) {
        if (paused != null) {
            _earlierMillis = paused["millis"] as Number;
            _earlierMetres = paused["metres"] as Float;
        }
    }

    function millis(info as Activity.Info?) as Number {
        var now = info != null ? info.timerTime : null;
        return _earlierMillis + (now != null ? now : 0);
    }

    function metres(info as Activity.Info?) as Float {
        var now = info != null ? info.elapsedDistance : null;
        return _earlierMetres + (now != null ? now : 0.0);
    }

    function averageSpeed(info as Activity.Info) as Float? {
        return _earlierMillis > 0 ? metres(info) * 1000 / millis(info) : info.averageSpeed;
    }
}
