import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

class MapPainter {
    private const BOUNDS_LENGTH = 4;
    private const ARROW_HEAD = 14 * Layout.SCALE;
    private const HINT_COLOUR = 0xE6E6E6;
    private const HINT_HALF_WIDTH = 8.0;
    private const HINT_FRONT = 6.5;
    private const HINT_BACK = 1.5;
    private const HINT_BORDER = 1.5;
    private const SMALL_HINT = 0.8;
    private const DASH = 7 * Layout.SCALE;
    private const DASH_STEP = 12 * Layout.SCALE;
    private const MAX_DASHES = 500;
    private const EDGE = 8;
    private const TICK = 7 * Layout.SCALE;
    private const TICK_STEP = 8 * Layout.SCALE;
    private const MAX_TICKS = 300;
    private const DESTINATION_COLOUR = 0xE01B24;

    private var _dc as Dc;
    private var _centreX as Number;
    private var _centreY as Number;
    private var _x as Float;
    private var _y as Float;
    private var _cos as Float;
    private var _sin as Float;
    private var _minX as Float;
    private var _minY as Float;
    private var _maxX as Float;
    private var _maxY as Float;
    private var _dashesLeft as Number = MAX_DASHES;
    private var _ticksLeft as Number = MAX_TICKS;

    function initialize(dc as Dc, centreX as Number, centreY as Number, top as Number, x as Float, y as Float, heading as Float, scale as Float) {
        _dc = dc;
        _centreX = centreX;
        _centreY = centreY;
        _x = x;
        _y = y;
        _cos = (scale * Math.cos(heading)).toFloat();
        _sin = (scale * Math.sin(heading)).toFloat();
        var middleY = (top + dc.getHeight()) / 2 - centreY;
        var halfWidth = dc.getWidth() / 2 + EDGE;
        var halfHeight = (dc.getHeight() - top) / 2 + EDGE;
        var square = scale * scale;
        var middleMapX = x - middleY * _sin / square;
        var middleMapY = y - middleY * _cos / square;
        var reachX = (halfWidth * _cos.abs() + halfHeight * _sin.abs()) / square;
        var reachY = (halfWidth * _sin.abs() + halfHeight * _cos.abs()) / square;
        _minX = middleMapX - reachX;
        _maxX = middleMapX + reachX;
        _minY = middleMapY - reachY;
        _maxY = middleMapY + reachY;
    }

    function drawMap(pack as RoutePack, bold as Boolean, close as Boolean) as Void {
        var thin = bold ? 3 : 2;
        var wide = bold ? 7 : 4;
        if (!close) {
            fillLayer(pack.farWoods, Theme.wood);
        }
        fillLayer(pack.woods, Theme.wood);
        if (Layout.SHOWS_RELIEF) {
            drawContours(pack, bold);
        }
        if (!close) {
            drawLayer(pack.farStreams, Theme.stream, thin, false);
            fillLayer(pack.farWater, Theme.water);
        }
        drawLayer(pack.streams, Theme.stream, thin, false);
        fillLayer(pack.water, Theme.water);
        if (!close) {
            drawLayer(pack.farRoads, Theme.road, wide, false);
            drawLayer(pack.farPaths, Theme.path, thin, false);
        }
        drawLayer(pack.roads, Theme.road, wide, false);
        drawLayer(pack.paths, Theme.path, thin, close);
        if (Layout.SHOWS_RELIEF) {
            drawCliffs(pack.cliffs, bold);
        }
    }

    private function drawContours(pack as RoutePack, bold as Boolean) as Void {
        if (bold) {
            drawLayer(pack.contours, Theme.contour, 2, false);
        }
        drawLayer(pack.mainContours, Theme.mainContour, bold ? 3 : 2, false);
    }

    private function drawCliffs(cliffs as Layer, ticked as Boolean) as Void {
        drawLayer(cliffs, Theme.cliff, 2, false);
        var visible = ticked ? pickVisible(cliffs) : [] as Layer;
        for (var i = 0; i < visible.size(); i++) {
            var line = visible[i];
            var toTick = TICK_STEP / 2;
            for (var j = BOUNDS_LENGTH + 2; j < line.size(); j += 2) {
                var fromX = screenX(line[j - 2], line[j - 1]);
                var fromY = screenY(line[j - 2], line[j - 1]);
                toTick = drawTicks(fromX, fromY, screenX(line[j], line[j + 1]), screenY(line[j], line[j + 1]), toTick);
            }
        }
    }

    private function drawTicks(fromX as Float, fromY as Float, toX as Float, toY as Float, toTick as Float) as Float {
        var dx = toX - fromX;
        var dy = toY - fromY;
        var length = Math.sqrt(dx * dx + dy * dy).toFloat();
        while (toTick < length && _ticksLeft > 0) {
            var x = fromX + dx * toTick / length;
            var y = fromY + dy * toTick / length;
            if (isOnScreen(x, y)) {
                _dc.drawLine(x, y, x - dy * TICK / length, y + dx * TICK / length);
                _ticksLeft--;
            }
            toTick += TICK_STEP;
        }
        return toTick - length;
    }

    private function isOnScreen(x as Float, y as Float) as Boolean {
        return x >= 0 && y >= 0 && x <= _dc.getWidth() && y <= _dc.getHeight();
    }

    function drawRoute(line as RouteLine, walked as Float, bold as Boolean) as Void {
        var width = scaled(bold ? 7 : 5);
        _dc.setPenWidth(width);
        var route = line.points;
        var here = line.findSegment(walked);
        drawStretch(route, 2, here, Theme.walked, width);
        var ax = route[here - 2];
        var ay = route[here - 1];
        var bx = route[here];
        var by = route[here + 1];
        var length = line.lengthOf(here);
        var share = length > 0 ? (walked - line.startOf(here)) / length : 1.0;
        var midX = ax + share * (bx - ax);
        var midY = ay + share * (by - ay);
        drawRoutePart(ax, ay, midX, midY, Theme.walked, width);
        drawRoutePart(midX, midY, bx, by, Theme.route, width);
        drawStretch(route, here + 2, route.size(), Theme.route, width);
    }

    private function drawStretch(route as Line, from as Number, to as Number, colour as ColorType, width as Number) as Void {
        var dc = _dc;
        var x = _x;
        var y = _y;
        var cos = _cos;
        var sin = _sin;
        var centreX = _centreX;
        var centreY = _centreY;
        var minX = _minX;
        var minY = _minY;
        var maxX = _maxX;
        var maxY = _maxY;
        var bx = route[from - 2];
        var by = route[from - 1];
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        for (var i = from; i < to; i += 2) {
            var ax = bx;
            var ay = by;
            bx = route[i];
            by = route[i + 1];
            if ((ax < minX && bx < minX) || (ax > maxX && bx > maxX) || (ay < minY && by < minY) || (ay > maxY && by > maxY)) {
                continue;
            }
            var dx = ax - x;
            var dy = ay - y;
            var endDx = bx - x;
            var endDy = by - y;
            var endX = centreX + endDx * cos - endDy * sin;
            var endY = centreY - endDx * sin - endDy * cos;
            dc.drawLine(centreX + dx * cos - dy * sin, centreY - dx * sin - dy * cos, endX, endY);
            dc.fillCircle(endX, endY, width / 2);
        }
    }

    function isInView(point as Array<Float>) as Boolean {
        return point[0] >= _minX && point[0] <= _maxX && point[1] >= _minY && point[1] <= _maxY;
    }

    function drawDirectionHint(tail as Array<Float>, tip as Array<Float>, bold as Boolean) as Void {
        var x = screenX((tail[0] + tip[0]) / 2, (tail[1] + tip[1]) / 2);
        var y = screenY((tail[0] + tip[0]) / 2, (tail[1] + tip[1]) / 2);
        var dx = screenX(tip[0], tip[1]) - screenX(tail[0], tail[1]);
        var dy = screenY(tip[0], tip[1]) - screenY(tail[0], tail[1]);
        var length = Math.sqrt(dx * dx + dy * dy).toFloat();
        if (length == 0) {
            return;
        }
        var size = bold ? Layout.SCALE : Layout.SCALE * SMALL_HINT;
        fillChevron(x, y, dx / length, dy / length, size, HINT_BORDER, Graphics.COLOR_BLACK);
        fillChevron(x, y, dx / length, dy / length, size, 0.0, HINT_COLOUR);
    }

    private function fillChevron(x as Float, y as Float, ux as Float, uy as Float, size as Float, border as Float, colour as ColorType) as Void {
        var half = (HINT_HALF_WIDTH + border) * size;
        var front = (HINT_FRONT + border * 1.4) * size;
        var back = (HINT_BACK - border * 1.4) * size;
        var alongs = [front, front - half, back - half, back, back - half, front - half] as Array<Float>;
        var acrosses = [0.0, half, half, 0.0, -half, -half] as Array<Float>;
        var points = [] as Array<Point2D>;
        for (var i = 0; i < alongs.size(); i++) {
            points.add([x + alongs[i] * ux - acrosses[i] * uy, y + alongs[i] * uy + acrosses[i] * ux] as Point2D);
        }
        _dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        _dc.fillPolygon(points);
    }

    function drawTurnArrow(line as Array<Float>) as Void {
        var points = [] as Array<Float>;
        for (var i = 0; i < line.size(); i += 2) {
            points.add(screenX(line[i], line[i + 1]));
            points.add(screenY(line[i], line[i + 1]));
        }
        strokeArrow(points, Theme.background, scaled(11), scaled(4));
        strokeArrow(points, Theme.text, scaled(5), 0);
    }

    private function strokeArrow(points as Array<Float>, colour as ColorType, width as Number, border as Number) as Void {
        _dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        _dc.setPenWidth(width);
        var last = points.size() - 2;
        for (var i = 2; i <= last; i += 2) {
            _dc.drawLine(points[i - 2], points[i - 1], points[i], points[i + 1]);
            if (i < last) {
                _dc.fillCircle(points[i], points[i + 1], width / 2);
            }
        }
        var from = last - 2;
        while (from > 0 && isShort(points, from, last)) {
            from -= 2;
        }
        var dx = points[last] - points[from];
        var dy = points[last + 1] - points[from + 1];
        var length = Math.sqrt(dx * dx + dy * dy).toFloat();
        if (length == 0) {
            return;
        }
        var ux = dx / length;
        var uy = dy / length;
        var tip = ARROW_HEAD + border * 1.5;
        var half = ARROW_HEAD * 0.75 + border * 1.4;
        var x = points[last] - ux * border;
        var y = points[last + 1] - uy * border;
        _dc.fillPolygon([
            [x + ux * (tip + border), y + uy * (tip + border)],
            [x - uy * half, y + ux * half],
            [x + uy * half, y - ux * half]
        ] as Array<Point2D>);
    }

    private function isShort(points as Array<Float>, from as Number, to as Number) as Boolean {
        var dx = points[to] - points[from];
        var dy = points[to + 1] - points[from + 1];
        return dx * dx + dy * dy < ARROW_HEAD * ARROW_HEAD;
    }

    function drawDestination(route as Line) as Void {
        var last = route.size() - 2;
        var x = screenX(route[last], route[last + 1]);
        var y = screenY(route[last], route[last + 1]);
        _dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        _dc.fillCircle(x, y, scaled(14));
        _dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        _dc.fillCircle(x, y, scaled(12));
        _dc.setColor(DESTINATION_COLOUR, Graphics.COLOR_TRANSPARENT);
        _dc.fillCircle(x, y, scaled(7));
    }

    function drawWayBack(x as Float, y as Float) as Void {
        _dc.setColor(Theme.wayBack, Graphics.COLOR_TRANSPARENT);
        _dc.setPenWidth(scaled(4));
        drawDashes(_centreX.toFloat(), _centreY.toFloat(), screenX(x, y), screenY(x, y));
    }

    function drawPosition() as Void {
        fillArrow(Theme.background, scaled(4));
        fillArrow(Theme.text, 0);
    }

    function screenX(x as Numeric, y as Numeric) as Float {
        return (_centreX + (x - _x) * _cos - (y - _y) * _sin).toFloat();
    }

    function screenY(x as Numeric, y as Numeric) as Float {
        return (_centreY - (x - _x) * _sin - (y - _y) * _cos).toFloat();
    }

    private function fillArrow(colour as ColorType, border as Number) as Void {
        var side = scaled(12) + border;
        _dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        _dc.fillPolygon([
            [_centreX, _centreY - scaled(17) - border * 2],
            [_centreX + side, _centreY + side],
            [_centreX, _centreY + scaled(5) + border],
            [_centreX - side, _centreY + side]
        ] as Array<Point2D>);
    }

    private function scaled(pixels as Number) as Number {
        return Math.round(pixels * Layout.SCALE).toNumber();
    }

    private function drawRoutePart(ax as Numeric, ay as Numeric, bx as Numeric, by as Numeric, colour as ColorType, width as Number) as Void {
        var endX = screenX(bx, by);
        var endY = screenY(bx, by);
        _dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        _dc.drawLine(screenX(ax, ay), screenY(ax, ay), endX, endY);
        _dc.fillCircle(endX, endY, width / 2);
    }

    private function pickVisible(layer as Layer) as Layer {
        var minX = _minX;
        var minY = _minY;
        var maxX = _maxX;
        var maxY = _maxY;
        var visible = [] as Layer;
        var count = layer.size();
        for (var i = 0; i < count; i++) {
            var line = layer[i];
            if (line[2] >= minX && line[0] <= maxX && line[3] >= minY && line[1] <= maxY) {
                visible.add(line);
            }
        }
        return visible;
    }

    private function fillLayer(layer as Layer, colour as ColorType) as Void {
        _dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        var visible = pickVisible(layer);
        for (var i = 0; i < visible.size(); i++) {
            fillShape(visible[i]);
        }
    }

    private function fillShape(line as Line) as Void {
        var x = _x;
        var y = _y;
        var cos = _cos;
        var sin = _sin;
        var centreX = _centreX;
        var centreY = _centreY;
        var size = line.size();
        var points = new [(size - BOUNDS_LENGTH) / 2] as Array<Point2D>;
        var next = 0;
        for (var i = BOUNDS_LENGTH; i < size; i += 2) {
            var dx = line[i] - x;
            var dy = line[i + 1] - y;
            points[next] = [centreX + dx * cos - dy * sin, centreY - dx * sin - dy * cos] as Point2D;
            next++;
        }
        _dc.fillPolygon(points);
    }

    private function drawLayer(layer as Layer, colour as ColorType, width as Number, dashed as Boolean) as Void {
        var dc = _dc;
        var x = _x;
        var y = _y;
        var cos = _cos;
        var sin = _sin;
        var centreX = _centreX;
        var centreY = _centreY;
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(scaled(width));
        var visible = pickVisible(layer);
        var count = visible.size();
        for (var i = 0; i < count; i++) {
            var line = visible[i];
            var size = line.size();
            var dx = line[BOUNDS_LENGTH] - x;
            var dy = line[BOUNDS_LENGTH + 1] - y;
            var fromX = centreX + dx * cos - dy * sin;
            var fromY = centreY - dx * sin - dy * cos;
            for (var j = BOUNDS_LENGTH + 2; j < size; j += 2) {
                dx = line[j] - x;
                dy = line[j + 1] - y;
                var toX = centreX + dx * cos - dy * sin;
                var toY = centreY - dx * sin - dy * cos;
                if (dashed) {
                    drawDashes(fromX, fromY, toX, toY);
                } else {
                    dc.drawLine(fromX, fromY, toX, toY);
                }
                fromX = toX;
                fromY = toY;
            }
        }
    }

    private function drawDashes(fromX as Float, fromY as Float, toX as Float, toY as Float) as Void {
        var dc = _dc;
        var width = dc.getWidth();
        var height = dc.getHeight();
        if ((fromX < 0 && toX < 0) || (fromX > width && toX > width) || (fromY < 0 && toY < 0) || (fromY > height && toY > height)) {
            return;
        }
        var dx = toX - fromX;
        var dy = toY - fromY;
        var length = Math.sqrt(dx * dx + dy * dy).toFloat();
        if (length <= DASH) {
            _dashesLeft--;
            dc.drawLine(fromX, fromY, toX, toY);
            return;
        }
        var stepX = dx * DASH_STEP / length;
        var stepY = dy * DASH_STEP / length;
        var dashX = dx * DASH / length;
        var dashY = dy * DASH / length;
        var dashes = ((length - DASH) / DASH_STEP).toNumber() + 1;
        if (dashes > _dashesLeft) {
            dc.drawLine(fromX, fromY, toX, toY);
            return;
        }
        _dashesLeft -= dashes;
        for (var i = 0; i < dashes; i++) {
            dc.drawLine(fromX, fromY, fromX + dashX, fromY + dashY);
            fromX += stepX;
            fromY += stepY;
        }
    }
}
