import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    static const DIVIDER = 180;
    private const ACTION_COLOUR = 0xFFD400;

    private var _store as RouteStore;

    function initialize(store as RouteStore) {
        View.initialize();
        _store = store;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);
        var pack = _store.pack;
        if (pack != null) {
            drawLine(dc, 45, Graphics.FONT_SMALL, pack.name);
            dc.setColor(ACTION_COLOUR, Graphics.COLOR_TRANSPARENT);
            drawLine(dc, 115, Graphics.FONT_MEDIUM, "Start");
        } else {
            drawLine(dc, 90, Graphics.FONT_SMALL, "No route yet");
        }
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(30, DIVIDER, dc.getWidth() - 30, DIVIDER);
        dc.setColor(ACTION_COLOUR, Graphics.COLOR_TRANSPARENT);
        drawLine(dc, 260, Graphics.FONT_MEDIUM, "Get route");
    }

    private function drawLine(dc as Dc, y as Number, font as FontDefinition, text as String) as Void {
        var fitted = Graphics.fitTextToArea(text, font, dc.getWidth() - 30, dc.getFontHeight(font), true);
        dc.drawText(dc.getWidth() / 2, y, font, fitted != null ? fitted : text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
