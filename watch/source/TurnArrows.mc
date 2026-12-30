import Toybox.Lang;

class TurnArrows {
    private const TURN_FIELDS = 3;
    private const MOST_ARROWS = 8;
    private const PIXELS_BEFORE = 16 * Layout.SCALE;
    private const PIXELS_AFTER = 32 * Layout.SCALE;

    private var _line as RouteLine;
    private var _turns as Line;

    function initialize(line as RouteLine, turns as Line) {
        _line = line;
        _turns = turns;
    }

    function draw(painter as MapPainter, walked as Float, metresPerPixel as Float) as Void {
        var before = PIXELS_BEFORE * metresPerPixel;
        var after = PIXELS_AFTER * metresPerPixel;
        var drawnTo = -before;
        var ahead = 0;
        for (var i = 0; i < _turns.size() && ahead < MOST_ARROWS; i += TURN_FIELDS) {
            var along = _turns[i].toFloat();
            if (along < walked || along - before < drawnTo) {
                continue;
            }
            ahead++;
            var end = _line.findSegment(along);
            if (painter.isNear(_line.points[end], _line.points[end + 1], _line.lengthOf(end))) {
                painter.drawTurnArrow(lineBetween(along - before, along + after));
                drawnTo = along + after;
            }
        }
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
