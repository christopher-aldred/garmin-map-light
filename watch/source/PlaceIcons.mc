import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

class PlaceIcons {
    private const PLACE_FIELDS = 3;
    private const REACH_PIXELS = 390;
    private const GAP_PIXELS = 34;
    private const HALF_ICON = 18;
    private const LANDMARK_KINDS = 2;

    private var _places as Line;
    private var _icons as Array<BitmapType> = [] as Array<BitmapType>;
    private var _picked as Line = [] as Line;

    function initialize(places as Line) {
        _places = places;
        for (var i = 0; places.size() > 0 && i < Layout.PLACE_ICONS.size(); i++) {
            _icons.add(WatchUi.loadResource(Layout.PLACE_ICONS[i]) as BitmapType);
        }
    }

    function pick(x as Float, y as Float, scale as Float, landmarksOnly as Boolean, taken as Array<Float>) as Array<Number> {
        var places = _places;
        var reach = REACH_PIXELS / scale;
        var gap = GAP_PIXELS / scale;
        var size = _icons.size() > 0 ? places.size() : 0;
        _picked = [] as Line;
        for (var i = 0; i < size; i += PLACE_FIELDS) {
            if (landmarksOnly && places[i] >= LANDMARK_KINDS) {
                break;
            }
            var placeX = places[i + 1];
            var placeY = places[i + 2];
            if ((placeX - x).abs() < reach && (placeY - y).abs() < reach && isFree(placeX, placeY, gap, taken)) {
                _picked.addAll([places[i], placeX, placeY]);
                taken.add(placeX.toFloat());
                taken.add(placeY.toFloat());
            }
        }
        return _picked;
    }

    function draw(dc as Dc, painter as MapPainter) as Void {
        var picked = _picked;
        for (var i = 0; i < picked.size(); i += PLACE_FIELDS) {
            var x = painter.screenX(picked[i + 1], picked[i + 2]);
            var y = painter.screenY(picked[i + 1], picked[i + 2]);
            dc.drawBitmap(Math.round(x) - HALF_ICON, Math.round(y) - HALF_ICON, _icons[picked[i]]);
        }
    }

    private function isFree(x as Number, y as Number, gap as Float, taken as Array<Float>) as Boolean {
        for (var i = 0; i < taken.size(); i += 2) {
            var dx = x - taken[i];
            var dy = y - taken[i + 1];
            if (dx * dx + dy * dy < gap * gap) {
                return false;
            }
        }
        return true;
    }
}
