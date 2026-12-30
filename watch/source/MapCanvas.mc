import Toybox.Graphics;
import Toybox.Lang;

class MapCanvas {
    var size as Number;
    private var _middle as Number;
    private var _bitmap as BufferedBitmap;
    private var _x as Float = 0.0;
    private var _y as Float = 0.0;
    private var _scale as Float = 0.0;
    private var _turn as Number = 0;
    private var _background as Number = 0;
    private var _transform as Graphics.AffineTransform = new Graphics.AffineTransform();

    function initialize(pixels as Number) {
        size = pixels;
        _middle = pixels / 2;
        var options = {:width => pixels, :height => pixels};
        _bitmap = Graphics.createBufferedBitmap(options).get() as BufferedBitmap;
    }

    function isStale(x as Float, y as Float, scale as Float, turn as Number) as Boolean {
        var dx = (x - _x) * scale;
        var dy = (y - _y) * scale;
        return scale != _scale || turn != _turn || Theme.background != _background || dx * dx + dy * dy > Layout.CANVAS_SPARE * Layout.CANVAS_SPARE;
    }

    function startPainting(x as Float, y as Float, scale as Float, turn as Number) as MapPainter {
        _x = x;
        _y = y;
        _scale = scale;
        _turn = turn;
        _background = Theme.background;
        var dc = _bitmap.getDc();
        dc.setColor(Theme.text, Theme.background);
        dc.clear();
        dc.setAntiAlias(true);
        return new MapPainter(dc, _middle, _middle, 0, x, y, 0.0, scale);
    }

    function draw(dc as Dc, centreX as Number, centreY as Number, x as Float, y as Float, heading as Float) as Void {
        _transform.setToRotation(-heading);
        _transform.translate(-_middle - (x - _x) * _scale, -_middle + (y - _y) * _scale);
        dc.drawBitmap2(centreX, centreY, _bitmap, {
            :transform => _transform,
            :filterMode => Graphics.FILTER_MODE_BILINEAR
        });
    }
}
