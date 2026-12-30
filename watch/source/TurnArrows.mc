import Toybox.Lang;

class TurnArrows {
    private const TURN_FIELDS = 3;
    private const MOST_TURNS = 8;
    private const PIXELS_BEFORE = 16 * Layout.SCALE;
    private const PIXELS_AFTER = 32 * Layout.SCALE;
    private const PIXELS_APART = 34 * Layout.SCALE;
    private const PIXELS_CLEAR = 27 * Layout.SCALE;
    private const PIXELS_HEAD = 20 * Layout.SCALE;

    private var _line as RouteLine;
    private var _turns as Line;

    function initialize(line as RouteLine, turns as Line) {
        _line = line;
        _turns = turns;
    }

    function draw(painter as MapPainter, walked as Float, metresPerPixel as Float) as Void {
        var first = 0;
        while (first < _turns.size() && _turns[first] < walked) {
            first += TURN_FIELDS;
        }
        var stop = first + MOST_TURNS * TURN_FIELDS;
        if (stop > _turns.size()) {
            stop = _turns.size();
        }
        var clear = 0.0;
        while (first < stop) {
            var last = lastTogether(first, stop, metresPerPixel);
            var from = _turns[first] - PIXELS_BEFORE * metresPerPixel;
            var to = _turns[last] + PIXELS_AFTER * metresPerPixel;
            if (last + TURN_FIELDS < _turns.size()) {
                var room = _turns[last + TURN_FIELDS] - PIXELS_CLEAR * metresPerPixel;
                to = room < to ? room : to;
            }
            from = from < clear ? clear : from;
            var corner = _line.findSegment(_turns[first].toFloat());
            var reach = _line.lengthOf(corner) + to - from;
            if (painter.isNear(_line.points[corner], _line.points[corner + 1], reach)) {
                painter.drawTurnArrow(lineBetween(from, to));
            }
            clear = to + PIXELS_HEAD * metresPerPixel;
            first = last + TURN_FIELDS;
        }
    }

    function lastTogether(first as Number, stop as Number, metresPerPixel as Float) as Number {
        var last = first;
        while (last + TURN_FIELDS < stop && _turns[last + TURN_FIELDS] - _turns[last] < PIXELS_APART * metresPerPixel) {
            last += TURN_FIELDS;
        }
        return last;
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
