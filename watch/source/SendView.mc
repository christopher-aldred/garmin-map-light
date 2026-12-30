import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class SendView extends WatchUi.View {
    private const POLL_MILLIS = 5000;

    private var _store as RouteStore;
    private var _qr as QrCode;
    private var _message as String = "Looking";
    private var _timer as Timer.Timer = new Timer.Timer();
    private var _shown as Boolean = false;
    private var _looking as Boolean = false;
    private var _tapped as Boolean = false;
    private var _lostPhone as Boolean = false;
    private var _waiting as Array<String>?;

    function initialize(store as RouteStore) {
        View.initialize();
        _store = store;
        _qr = new QrCode("https://" + store.site + "/#" + store.code);
    }

    function onShow() as Void {
        _shown = true;
        _timer.start(method(:poll), POLL_MILLIS, true);
        poll();
    }

    function onHide() as Void {
        _shown = false;
        _timer.stop();
    }

    function poll() as Void {
        if (!_looking && !_store.isDownloading && System.getDisplayMode() != System.DISPLAY_MODE_OFF) {
            _looking = true;
            _store.findRoutes(method(:onFound));
        }
    }

    function getRoute() as Void {
        if (_store.isDownloading) {
            return;
        }
        _tapped = true;
        show("Looking");
        poll();
    }

    function load(id as String) as Void {
        _store.download(id, method(:onDownloaded));
        WatchUi.requestUpdate();
    }

    function onFound(status as Number) as Void {
        var tapped = _tapped;
        _looking = false;
        _tapped = false;
        if (!_shown) {
            return;
        }
        if (status != 200) {
            _lostPhone = status == Communications.BLE_CONNECTION_UNAVAILABLE;
            if (tapped || _lostPhone) {
                showFailure(status);
            }
            return;
        }
        var routes = _store.available;
        var fresh = tapped ? routes : pickNew(routes);
        if (_lostPhone || tapped || hasChanged(routes)) {
            show(describe(routes.size()));
        }
        _lostPhone = false;
        _waiting = idsOf(routes);
        if (fresh.size() == 1) {
            load(fresh[0]["id"] as String);
        } else if (fresh.size() > 1) {
            showChoices(fresh);
        }
    }

    function onDownloaded(status as Number) as Void {
        if (!_shown) {
            WatchUi.requestUpdate();
        } else if (status == 200) {
            HomeDelegate.show(_store);
        } else {
            showFailure(status);
        }
    }

    private function pickNew(routes as Array<RouteSummary>) as Array<RouteSummary> {
        var fresh = [] as Array<RouteSummary>;
        var waiting = _waiting;
        for (var i = 0; waiting != null && i < routes.size(); i++) {
            if (waiting.indexOf(routes[i]["id"] as String) < 0) {
                fresh.add(routes[i]);
            }
        }
        return fresh;
    }

    private function hasChanged(routes as Array<RouteSummary>) as Boolean {
        var waiting = _waiting;
        return waiting == null || waiting.size() != routes.size() || pickNew(routes).size() > 0;
    }

    private function idsOf(routes as Array<RouteSummary>) as Array<String> {
        var ids = [] as Array<String>;
        for (var i = 0; i < routes.size(); i++) {
            ids.add(routes[i]["id"] as String);
        }
        return ids;
    }

    private function describe(waiting as Number) as String {
        if (waiting == 0) {
            return "Waiting for a route";
        }
        return waiting == 1 ? "1 route, tap to load" : waiting + " routes, tap to load";
    }

    private function show(message as String) as Void {
        _message = message;
        WatchUi.requestUpdate();
    }

    private function showFailure(status as Number) as Void {
        if (status == Communications.BLE_CONNECTION_UNAVAILABLE) {
            show("Connect your phone");
        } else if (status == RouteStore.WATCH_FULL) {
            show("Full: remove a route");
        } else if (status < 0 && status >= Communications.BLE_REQUEST_CANCELLED) {
            show("Lost phone, tap again");
        } else {
            show("Failed (" + status + ")");
        }
    }

    private function showChoices(routes as Array<RouteSummary>) as Void {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.ChooseRoute});
        for (var i = 0; i < routes.size(); i++) {
            var length = Distance.format((routes[i]["metres"] as Number).toFloat());
            menu.addItem(new WatchUi.MenuItem(routes[i]["name"] as String, length, routes[i]["id"] as String, null));
        }
        WatchUi.pushView(menu, new ChooseRouteDelegate(self), WatchUi.SLIDE_UP);
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
        dc.clear();
        _qr.draw(dc, (dc.getWidth() - QrCode.SIZE * Layout.QR_MODULE) / 2, Layout.QR_TOP, Layout.QR_MODULE);
        dc.fillRectangle(0, Layout.QR_FOOTER, dc.getWidth(), dc.getHeight() - Layout.QR_FOOTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var footer = _store.isDownloading ? "Getting route " + _store.progress + "%" : _message;
        Label.draw(dc, Layout.QR_MESSAGE, Graphics.FONT_XTINY, footer);
    }
}
