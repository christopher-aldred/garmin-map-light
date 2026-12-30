import Toybox.Lang;

class TurnArrow {
    private const TURN_FIELDS = 3;
    private const PIXELS_BEFORE = 16 * Layout.SCALE;
    private const PIXELS_AFTER = 32 * Layout.SCALE;
    private const LEAST_PIXELS_AFTER = 20 * Layout.SCALE;

    private var _line as RouteLine;
    private var _turns as Line;

    function initialize(line as RouteLine, turns as Line) {
        _line = line;
        _turns = turns;
    }

    function draw(painter as MapPainter, turn as Number, metresPerPixel as Float) as Array<Float> {
        var from = _turns[turn] - PIXELS_BEFORE * metresPerPixel;
        var line = lineBetween(from, endOf(turn, metresPerPixel));
        painter.drawTurnArrow(line);
        return line;
    }

    function endOf(turn as Number, metresPerPixel as Float) as Float {
        var end = _turns[turn] + PIXELS_AFTER * metresPerPixel;
        var least = _turns[turn] + LEAST_PIXELS_AFTER * metresPerPixel;
        var next = turn + TURN_FIELDS;
        if (next < _turns.size() && _turns[next] < end) {
            end = _turns[next].toFloat();
        }
        return end < least ? least : end;
    }

    function lineBetween(from as Float, to as Float) as Array<Float> {
        var part = [] as Array<Float>;
        var end = _line.findSegment(from);
        var last = _line.findSegment(to);
        addPoint(part, end, from);
        while (end < last) {
            part.add(_line.points[end].toFloat());
            part.add(_line.points[end + 1].toFloat());
            end += 2;
        }
        addPoint(part, last, to);
        return part;
    }

    private function addPoint(part as Array<Float>, end as Number, along as Float) as Void {
        var length = _line.lengthOf(end);
        var share = length > 0 ? (along - _line.startOf(end)) / length : 0.0;
        if (share < 0) {
            share = 0.0;
        } else if (share > 1) {
            share = 1.0;
        }
        var points = _line.points;
        part.add((points[end - 2] + share * (points[end] - points[end - 2])).toFloat());
        part.add((points[end - 1] + share * (points[end + 1] - points[end - 1])).toFloat());
    }
}
