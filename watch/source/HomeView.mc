import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    private const ROWS = 3;
    private const DIVIDER = Layout.HOME_TOP + ROWS * Layout.HOME_ROW;
    private const ACTION_COLOUR = 0xFFD400;
    private const SELECTED_COLOUR = 0x333333;

    private var _store as RouteStore;
    private var _selected as Number = 0;

    function initialize(store as RouteStore) {
        View.initialize();
        _store = store;
    }

    function onShow() as Void {
        _store.report();
    }

    function move(step as Number) as Void {
        select(_selected + step);
    }

    function turnPage(step as Number) as Void {
        var page = currentPage() + step;
        if (page >= 0 && page < pageCount()) {
            select(page * ROWS);
        }
    }

    function selected() as SavedRoute? {
        var routes = _store.saved.list;
        return _selected < routes.size() ? routes[_selected] : null;
    }

    function selectAt(y as Number) as Boolean {
        var routes = _store.saved.list.size();
        if (y >= DIVIDER) {
            select(routes);
            return true;
        }
        var row = (y - Layout.HOME_TOP) / Layout.HOME_ROW;
        var index = currentPage() * ROWS + row;
        if (y < Layout.HOME_TOP || index >= routes) {
            return false;
        }
        select(index);
        return true;
    }

    private function select(index as Number) as Void {
        var last = _store.saved.list.size();
        _selected = index < 0 ? 0 : (index > last ? last : index);
        WatchUi.requestUpdate();
    }

    private function pageCount() as Number {
        return (_store.saved.list.size() + ROWS - 1) / ROWS;
    }

    private function currentPage() as Number {
        var page = _selected / ROWS;
        return page > 0 && page >= pageCount() ? pageCount() - 1 : page;
    }

    function onUpdate(dc as Dc) as Void {
        var routes = _store.saved.list;
        if (_selected > routes.size()) {
            _selected = routes.size();
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);
        if (routes.size() == 0) {
            Label.draw(dc, (Layout.HOME_TOP + DIVIDER) / 2, Graphics.FONT_SMALL, "No routes yet");
        }
        var first = currentPage() * ROWS;
        for (var row = 0; row < ROWS && first + row < routes.size(); row++) {
            var top = Layout.HOME_TOP + row * Layout.HOME_ROW;
            drawRoute(dc, top, routes[first + row], first + row == _selected);
        }
        PageDots.draw(dc, pageCount(), currentPage());
        drawAction(dc, _selected == routes.size());
    }

    private function drawRoute(dc as Dc, top as Number, route as SavedRoute, isSelected as Boolean) as Void {
        if (Layout.MARKS_SELECTION && isSelected) {
            dc.setColor(SELECTED_COLOUR, Graphics.COLOR_TRANSPARENT);
            fillPill(dc, top + Layout.HOME_ROW / 2, Layout.HOME_ROW - 8);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        Label.draw(dc, top + Layout.HOME_NAME, Graphics.FONT_SMALL, route["name"] as String);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        Label.draw(dc, top + Layout.HOME_LENGTH, Graphics.FONT_XTINY, Distance.format((route["metres"] as Number).toFloat()));
        if (!Layout.MARKS_SELECTION) {
            var bottom = top + Layout.HOME_ROW;
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawLine(30, bottom, dc.getWidth() - 30, bottom);
        }
    }

    private function drawAction(dc as Dc, isSelected as Boolean) as Void {
        var isMarked = Layout.MARKS_SELECTION && isSelected;
        dc.setColor(ACTION_COLOUR, Graphics.COLOR_TRANSPARENT);
        if (isMarked) {
            fillPill(dc, Layout.HOME_ACTION, dc.getFontHeight(Graphics.FONT_MEDIUM));
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        }
        Label.draw(dc, Layout.HOME_ACTION, Graphics.FONT_MEDIUM, "Get route");
    }

    private function fillPill(dc as Dc, y as Number, height as Number) as Void {
        var width = Layout.roomAt(y, height * 2 / 3);
        dc.fillRoundedRectangle((dc.getWidth() - width) / 2, y - height / 2, width, height, height / 3);
    }
}
