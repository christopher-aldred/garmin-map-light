import Toybox.Graphics;
import Toybox.Lang;

class MapCanvas {
    private const MIDDLE = Layout.CANVAS_SIZE / 2;

    private var _bitmap as BufferedBitmap;
    private var _x as Float = 0.0;
    private var _y as Float = 0.0;
    private var _scale as Float = 0.0;
    private var _turn as Number = 0;
    private var _transform as Graphics.AffineTransform = new Graphics.AffineTransform();

    function initialize() {
        var options = {:width => Layout.CANVAS_SIZE, :height => Layout.CANVAS_SIZE};
        _bitmap = Graphics.createBufferedBitmap(options).get() as BufferedBitmap;
    }

    function isStale(x as Float, y as Float, scale as Float, turn as Number) as Boolean {
        var dx = (x - _x) * scale;
        var dy = (y - _y) * scale;
        return scale != _scale || turn != _turn || dx * dx + dy * dy > Layout.CANVAS_SPARE * Layout.CANVAS_SPARE;
    }

    function startPainting(x as Float, y as Float, scale as Float, turn as Number) as MapPainter {
        _x = x;
        _y = y;
        _scale = scale;
        _turn = turn;
        var dc = _bitmap.getDc();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);
        return new MapPainter(dc, MIDDLE, MIDDLE, 0, x, y, 0.0, scale);
    }

    function draw(dc as Dc, centreX as Number, centreY as Number, x as Float, y as Float, heading as Float) as Void {
        _transform.setToRotation(-heading);
        _transform.translate(-MIDDLE - (x - _x) * _scale, -MIDDLE + (y - _y) * _scale);
        dc.drawBitmap2(centreX, centreY, _bitmap, {
            :transform => _transform,
            :filterMode => Graphics.FILTER_MODE_BILINEAR
        });
    }
}
