import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    static const DIVIDER = 270;
    private const ROWS = 3;
    private const ROW_HEIGHT = 90;
    private const ACTION_COLOUR = 0xFFD400;

    private var _store as RouteStore;
    private var _page as Number = 0;

    function initialize(store as RouteStore) {
        View.initialize();
        _store = store;
    }

    function onShow() as Void {
        _store.report();
    }

    function turnPage(step as Number) as Void {
        _page += step;
        WatchUi.requestUpdate();
    }

    function routeAt(y as Number) as SavedRoute? {
        var routes = _store.saved.list;
        var index = _page * ROWS + y / ROW_HEIGHT;
        return index < routes.size() ? routes[index] : null;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);
        var pages = (_store.saved.list.size() + ROWS - 1) / ROWS;
        _page = _page >= pages ? pages - 1 : _page;
        _page = _page < 0 ? 0 : _page;
        if (pages == 0) {
            drawLine(dc, DIVIDER / 2, Graphics.FONT_SMALL, "No routes yet");
        }
        for (var row = 0; row < ROWS; row++) {
            drawRoute(dc, row * ROW_HEIGHT);
        }
        for (var i = 0; pages > 1 && i < pages; i++) {
            dc.setColor(i == _page ? Graphics.COLOR_WHITE : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(dc.getWidth() - 9, DIVIDER / 2 + i * 16 - (pages - 1) * 8, 4);
        }
        dc.setColor(ACTION_COLOUR, Graphics.COLOR_TRANSPARENT);
        drawLine(dc, (DIVIDER + dc.getHeight()) / 2, Graphics.FONT_MEDIUM, "Get route");
    }

    private function drawRoute(dc as Dc, top as Number) as Void {
        var route = routeAt(top);
        if (route == null) {
            return;
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        drawLine(dc, top + 32, Graphics.FONT_SMALL, route["name"] as String);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        drawLine(dc, top + 65, Graphics.FONT_XTINY, Distance.format((route["metres"] as Number).toFloat()));
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(30, top + ROW_HEIGHT, dc.getWidth() - 30, top + ROW_HEIGHT);
    }

    private function drawLine(dc as Dc, y as Number, font as FontDefinition, text as String) as Void {
        var fitted = Graphics.fitTextToArea(text, font, dc.getWidth() - 44, dc.getFontHeight(font), true);
        dc.drawText(dc.getWidth() / 2, y, font, fitted != null ? fitted : text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
