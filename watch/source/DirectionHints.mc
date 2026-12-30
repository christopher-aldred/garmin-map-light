import Toybox.Lang;

class DirectionHints {
    private const STEP_PIXELS = 50 * Layout.SCALE;
    private const CLEAR_PIXELS = 26 * Layout.SCALE;
    private const HALF_PIXELS = 8 * Layout.SCALE;
    private const METRES_AHEAD = 1000;
    private const STRAIGHT_SHARE = 0.98;

    private var _line as RouteLine;

    function initialize(line as RouteLine) {
        _line = line;
    }

    function draw(painter as MapPainter, along as Float, taken as Array<Float>, metresPerPixel as Float, bold as Boolean) as Void {
        var half = HALF_PIXELS * metresPerPixel;
        var places = pick(along, taken, metresPerPixel);
        for (var i = 0; i < places.size(); i++) {
            if (painter.isInView(_line.pointAt(places[i]))) {
                painter.drawDirectionHint(_line.pointAt(places[i] - half), _line.pointAt(places[i] + half), bold);
            }
        }
    }

    function pick(along as Float, taken as Array<Float>, metresPerPixel as Float) as Array<Float> {
        var step = STEP_PIXELS * metresPerPixel;
        var clear = CLEAR_PIXELS * metresPerPixel;
        var places = [] as Array<Float>;
        var busy = [] as Array<Float>;
        busy.addAll(taken);
        var first = (along / step).toNumber() + 1;
        for (var i = first; i * step <= along + METRES_AHEAD && i * step < _line.length; i++) {
            var place = i * step;
            var point = _line.pointAt(place);
            if (isClear(point, busy, clear) && isStraight(place, HALF_PIXELS * metresPerPixel)) {
                places.add(place);
                busy.addAll(point);
            }
        }
        return places;
    }

    private function isStraight(place as Float, half as Float) as Boolean {
        var tail = _line.pointAt(place - half);
        var tip = _line.pointAt(place + half);
        var dx = tip[0] - tail[0];
        var dy = tip[1] - tail[1];
        var least = 2 * half * STRAIGHT_SHARE;
        return dx * dx + dy * dy > least * least;
    }

    private function isClear(point as Array<Float>, busy as Array<Float>, clear as Float) as Boolean {
        for (var i = 0; i < busy.size(); i += 2) {
            var dx = busy[i] - point[0];
            var dy = busy[i + 1] - point[1];
            if (dx * dx + dy * dy < clear * clear) {
                return false;
            }
        }
        return true;
    }
}
