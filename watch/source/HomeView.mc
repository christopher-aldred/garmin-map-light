import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    private const IDLE_MILLIS = 300000;
    private const ROWS = 3;
    private const DIVIDER = Layout.HOME_TOP + ROWS * Layout.HOME_ROW;

    private var _store as RouteStore;
    private var _selected as Number = 0;
    private var _paused as PausedState? = PausedWalk.load();
    private var _idle as Timer.Timer = new Timer.Timer();

    function initialize(store as RouteStore) {
        View.initialize();
        _store = store;
        selectPaused();
    }

    private function selectPaused() as Void {
        var routes = _store.saved.list;
        for (var i = 0; i < routes.size(); i++) {
            if (isPaused(routes[i])) {
                _selected = i;
            }
        }
    }

    private function isPaused(route as SavedRoute) as Boolean {
        var paused = _paused;
        return paused != null && (route["id"] as String).equals(paused["id"] as String);
    }

    function onShow() as Void {
        restartIdle();
        _store.startPolling(self);
    }

    function onHide() as Void {
        _idle.stop();
        _store.stopPolling(self);
    }

    function onIdle() as Void {
        if (_store.isDownloading) {
            restartIdle();
        } else {
            System.exit();
        }
    }

    private function restartIdle() as Void {
        _idle.stop();
        _idle.start(method(:onIdle), IDLE_MILLIS, false);
    }

    function onRouteLoaded() as Void {
        restartIdle();
        if (Layout.HAS_ARROW_BUTTONS && _store.saved.list.size() > 1) {
            move(1);
        }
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
            select(isOnSettings() ? lastIndex() : routes);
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

    function isOnSettings() as Boolean {
        return _selected > _store.saved.list.size();
    }

    private function lastIndex() as Number {
        var routes = _store.saved.list.size();
        return Layout.HAS_ARROW_BUTTONS ? routes + 1 : routes;
    }

    private function select(index as Number) as Void {
        var last = lastIndex();
        _selected = index < 0 ? 0 : (index > last ? last : index);
        restartIdle();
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
        if (_selected > lastIndex()) {
            _selected = lastIndex();
        }
        dc.setColor(Theme.text, Theme.background);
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
        drawAction(dc, _selected >= routes.size());
        Gear.draw(dc);
    }

    private function drawRoute(dc as Dc, top as Number, route as SavedRoute, isSelected as Boolean) as Void {
        if (Layout.HAS_ARROW_BUTTONS && isSelected) {
            dc.setColor(Theme.selected, Graphics.COLOR_TRANSPARENT);
            fillPill(dc, top + Layout.HOME_ROW / 2, Layout.HOME_ROW - 8);
        }
        dc.setColor(Theme.text, Graphics.COLOR_TRANSPARENT);
        Label.draw(dc, top + Layout.HOME_NAME, Graphics.FONT_SMALL, route["name"] as String);
        dc.setColor(Theme.faintText, Graphics.COLOR_TRANSPARENT);
        Label.draw(dc, top + Layout.HOME_LENGTH, Graphics.FONT_XTINY, describe(route));
        if (!Layout.HAS_ARROW_BUTTONS) {
            var bottom = top + Layout.HOME_ROW;
            dc.setColor(Theme.line, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawLine(30, bottom, dc.getWidth() - 30, bottom);
        }
    }

    private function describe(route as SavedRoute) as String {
        var metres = route["metres"] as Number;
        var paused = _paused;
        return paused != null && isPaused(route) ? PausedWalk.describe(paused, metres) : Distance.format(metres.toFloat());
    }

    private function drawAction(dc as Dc, isSelected as Boolean) as Void {
        var isMarked = Layout.HAS_ARROW_BUTTONS && isSelected;
        dc.setColor(Theme.action, Graphics.COLOR_TRANSPARENT);
        if (isMarked) {
            fillPill(dc, Layout.HOME_ACTION, dc.getFontHeight(Graphics.FONT_MEDIUM));
            dc.setColor(Theme.background, Graphics.COLOR_TRANSPARENT);
        }
        var centred = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.drawText(Layout.HOME_ACTION_X, Layout.HOME_ACTION, Graphics.FONT_MEDIUM, actionText(), centred);
    }

    private function actionText() as String {
        if (isOnSettings()) {
            return "Settings";
        }
        if (_store.isDownloading) {
            return "Getting " + _store.progress + "%";
        }
        return _store.isFull ? "Watch is full" : "Get route";
    }

    private function fillPill(dc as Dc, y as Number, height as Number) as Void {
        var width = Layout.roomAt(y, height * 2 / 3);
        dc.fillRoundedRectangle((dc.getWidth() - width) / 2, y - height / 2, width, height, height / 3);
    }
}
