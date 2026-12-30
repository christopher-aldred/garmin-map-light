import Toybox.Lang;

class DirectionHints {
    private const STEP_PIXELS = 58 * Layout.SCALE;
    private const CLEAR_PIXELS = 30 * Layout.SCALE;
    private const HALF_PIXELS = 5 * Layout.SCALE;
    private const MOST_HINTS = 12;

    private var _line as RouteLine;

    function initialize(line as RouteLine) {
        _line = line;
    }

    function draw(painter as MapPainter, along as Float, taken as Array<Float>, metresPerPixel as Float) as Void {
        var half = HALF_PIXELS * metresPerPixel;
        var places = pick(along, taken, metresPerPixel);
        for (var i = 0; i < places.size(); i++) {
            painter.drawDirectionHint(_line.pointAt(places[i] - half), _line.pointAt(places[i] + half));
        }
    }

    function pick(along as Float, taken as Array<Float>, metresPerPixel as Float) as Array<Float> {
        var step = STEP_PIXELS * metresPerPixel;
        var clear = CLEAR_PIXELS * metresPerPixel;
        var places = [] as Array<Float>;
        var busy = [] as Array<Float>;
        busy.addAll(taken);
        var first = (along / step).toNumber() + 1;
        for (var i = first; i < first + MOST_HINTS && i * step < _line.length; i++) {
            var place = i * step;
            var point = _line.pointAt(place);
            if (isClear(point, busy, clear)) {
                places.add(place);
                busy.addAll(point);
            }
        }
        return places;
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
