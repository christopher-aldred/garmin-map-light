import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

module Gear {
    const TEETH = 8;
    const REACH = 42;

    function isAt(x as Number, y as Number) as Boolean {
        var gear = Layout.GEAR;
        return gear.size() > 0 && (x - gear[0]).abs() <= REACH && (y - gear[1]).abs() <= REACH;
    }

    function draw(dc as Dc) as Void {
        var gear = Layout.GEAR;
        if (gear.size() == 0) {
            return;
        }
        var x = gear[0];
        var y = gear[1];
        dc.setColor(Theme.faintText, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth((5 * Layout.SCALE).toNumber());
        var reach = 14 * Layout.SCALE;
        for (var i = 0; i < TEETH; i++) {
            var angle = i * 2 * Math.PI / TEETH;
            dc.drawLine(x, y, x + reach * Math.sin(angle), y + reach * Math.cos(angle));
        }
        dc.fillCircle(x, y, 10 * Layout.SCALE);
        dc.setColor(Theme.background, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 4 * Layout.SCALE);
    }
}
