import Toybox.Graphics;
import Toybox.Lang;

class ElevationProfile {
    private const LEAST_RANGE = 400;
    private const STEEPEST = 0.2;
    private const REDRAW_METRES = 10;

    private var _heights as Line;
    private var _follower as RouteFollower;
    private var _lowest as Number = 0;
    private var _highest as Number = 0;
    private var _colours as Array<Number> = [] as Array<Number>;
    private var _drawnAlong as Float = 0.0;

    function initialize(heights as Line, follower as RouteFollower) {
        _heights = heights;
        _follower = follower;
        if (heights.size() > 0) {
            _lowest = heights[0];
            _highest = heights[0];
        }
        for (var i = 1; i < heights.size(); i++) {
            if (heights[i] < _lowest) {
                _lowest = heights[i];
            } else if (heights[i] > _highest) {
                _highest = heights[i];
            }
        }
        var bars = heights.size() - 1;
        if (bars < 1) {
            return;
        }
        var metres = follower.line.length / bars;
        for (var i = 0; i < bars; i++) {
            _colours.add(steepnessColour(steepness(i, metres)));
        }
    }

    function hasMoved() as Boolean {
        return (_follower.match.along - _drawnAlong).abs() >= REDRAW_METRES;
    }

    function draw(dc as Dc) as Void {
        var centred = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var middle = dc.getWidth() / 2;
        var length = _follower.line.length;
        var along = _follower.match.along;
        _drawnAlong = along;
        if (_heights.size() < 2 || length <= 0) {
            dc.drawText(middle, dc.getHeight() / 2 - 18, Graphics.FONT_XTINY, "No elevation data.", centred);
            dc.drawText(middle, dc.getHeight() / 2 + 18, Graphics.FONT_XTINY, "Send the route again.", centred);
            return;
        }
        var bars = _heights.size() - 1;
        var done = along / length * bars;
        for (var i = 0; i < bars; i++) {
            var colour = _colours[i];
            if (done >= i + 1) {
                drawBar(dc, i, i.toFloat(), i + 1.0, dim(colour));
            } else if (done <= i) {
                drawBar(dc, i, i.toFloat(), i + 1.0, colour);
            } else {
                drawBar(dc, i, i.toFloat(), done, dim(colour));
                drawBar(dc, i, done, i + 1.0, colour);
            }
        }
        drawPlace(dc, done);
        dc.setColor(Theme.faintText, Graphics.COLOR_TRANSPARENT);
        dc.drawText(middle, Layout.PROFILE_TITLE, Graphics.FONT_XTINY, "Elevation", centred);
        dc.drawText(middle, Layout.PROFILE_RANGE, Graphics.FONT_XTINY, formatHeight(_lowest) + " to " + formatHeight(_highest) + " m", centred);
        dc.setColor(Theme.text, Graphics.COLOR_TRANSPARENT);
        dc.drawText(middle, Layout.PROFILE_PLACE, Layout.PROFILE_FONT, Distance.format(along) + " of " + Distance.format(length), centred);
    }

    function steepness(bar as Number, metres as Float) as Float {
        return (_heights[bar + 1] - _heights[bar]).abs() / 10.0 / metres;
    }

    function steepnessColour(slope as Float) as Number {
        var share = slope / STEEPEST;
        if (share >= 1) {
            return 0xFF0000;
        }
        if (share >= 0.5) {
            return 0xFF0000 + ((2 - 2 * share) * 200).toNumber() * 256;
        }
        return (2 * share * 255).toNumber() * 65536 + 200 * 256;
    }

    private function dim(colour as Number) as Number {
        var dimmed = 0;
        for (var unit = 65536; unit > 0; unit /= 256) {
            var ink = colour / unit % 256;
            var paper = Theme.background / unit % 256;
            dimmed += (ink * 2 + paper * 3) / 5 * unit;
        }
        return dimmed;
    }

    private function drawBar(dc as Dc, bar as Number, from as Float, to as Float, colour as Number) as Void {
        var left = xAt(dc, from);
        var right = xAt(dc, to);
        if (left == right) {
            return;
        }
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [left, Layout.PROFILE_BOTTOM],
            [left, yAt(bar, from)],
            [right, yAt(bar, to)],
            [right, Layout.PROFILE_BOTTOM]
        ] as Array<Point2D>);
    }

    private function drawPlace(dc as Dc, done as Float) as Void {
        var bar = done.toNumber();
        if (bar > _heights.size() - 2) {
            bar = _heights.size() - 2;
        }
        var x = xAt(dc, done);
        var y = yAt(bar, done);
        dc.setPenWidth(3 * Layout.SCALE);
        dc.setColor(Theme.text, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x, y, x, Layout.PROFILE_BOTTOM);
        dc.setColor(Theme.background, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 11 * Layout.SCALE);
        dc.setColor(Theme.text, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 8 * Layout.SCALE);
    }

    private function xAt(dc as Dc, bars as Float) as Number {
        var width = dc.getWidth() - Layout.PROFILE_LEFT - Layout.PROFILE_RIGHT;
        return (Layout.PROFILE_LEFT + bars * width / (_heights.size() - 1)).toNumber();
    }

    private function yAt(bar as Number, bars as Float) as Number {
        var height = _heights[bar] + (bars - bar) * (_heights[bar + 1] - _heights[bar]);
        var range = _highest - _lowest;
        if (range < LEAST_RANGE) {
            range = LEAST_RANGE;
        }
        return (Layout.PROFILE_BOTTOM - 10 - (height - _lowest) * (Layout.PROFILE_BOTTOM - Layout.PROFILE_TOP - 10) / range).toNumber();
    }

    private function formatHeight(tenths as Number) as String {
        return (tenths / 10.0).format("%.0f");
    }
}
