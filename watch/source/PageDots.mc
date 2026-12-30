import Toybox.Graphics;
import Toybox.Lang;

module PageDots {
    function draw(dc as Dc, pages as Number, page as Number) as Void {
        var x = dc.getWidth() - Layout.DOT_RIGHT;
        for (var i = 0; pages > 1 && i < pages; i++) {
            var y = dc.getHeight() / 2 + (i * 16 - (pages - 1) * 8) * Layout.SCALE;
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, 6 * Layout.SCALE);
            dc.setColor(i == page ? Graphics.COLOR_WHITE : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, 4 * Layout.SCALE);
        }
    }
}
