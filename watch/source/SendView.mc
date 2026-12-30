import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class SendView extends WatchUi.View {
    private const MODULE = 8;
    private const QR_TOP = 32;
    private const FOOTER_TOP = 304;

    private var _store as RouteStore;
    private var _site as String;
    private var _qr as QrCode;
    private var _message as String = "Tap when sent";
    private var _loading as Boolean = false;
    private var _downloading as Boolean = false;

    function initialize(store as RouteStore) {
        View.initialize();
        _store = store;
        _site = WatchUi.loadResource(Rez.Strings.Site) as String;
        _qr = new QrCode("https://" + _site + "/#" + store.code);
    }

    function getRoute() as Void {
        if (_loading) {
            return;
        }
        startLoading("Looking");
        _store.findRoutes(_site, method(:onFound));
    }

    function load(id as String) as Void {
        startLoading("Getting route");
        _downloading = true;
        _store.download(_site, id, method(:onDownloaded));
    }

    function onFound(status as Number) as Void {
        _loading = false;
        var routes = _store.available;
        if (status != 200) {
            showFailure(status);
        } else if (routes.size() == 0) {
            _message = "No route sent yet";
        } else if (routes.size() == 1) {
            load(routes[0]["id"] as String);
        } else {
            _message = "Tap when sent";
            showChoices(routes);
        }
        WatchUi.requestUpdate();
    }

    function onDownloaded(status as Number) as Void {
        _loading = false;
        _downloading = false;
        if (status == 200) {
            WatchUi.switchToView(new HomeView(_store), new HomeDelegate(_store), WatchUi.SLIDE_RIGHT);
            return;
        }
        showFailure(status);
        WatchUi.requestUpdate();
    }

    private function startLoading(message as String) as Void {
        _loading = true;
        _message = message;
        WatchUi.requestUpdate();
    }

    private function showFailure(status as Number) as Void {
        if (status == Communications.BLE_CONNECTION_UNAVAILABLE) {
            _message = "Connect your phone";
        } else if (status < 0 && status >= Communications.BLE_REQUEST_CANCELLED) {
            _message = "Lost phone, tap again";
        } else {
            _message = "Failed (" + status + ")";
        }
    }

    private function showChoices(routes as Array<RouteSummary>) as Void {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.ChooseRoute});
        for (var i = 0; i < routes.size(); i++) {
            var length = ((routes[i]["metres"] as Number) / 1000.0).format("%.1f") + " km";
            menu.addItem(new WatchUi.MenuItem(routes[i]["name"] as String, length, routes[i]["id"] as String, null));
        }
        WatchUi.pushView(menu, new ChooseRouteDelegate(self), WatchUi.SLIDE_UP);
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
        dc.clear();
        _qr.draw(dc, (dc.getWidth() - QrCode.SIZE * MODULE) / 2, QR_TOP, MODULE);
        dc.fillRectangle(0, FOOTER_TOP, dc.getWidth(), dc.getHeight() - FOOTER_TOP);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var footer = _downloading ? _message + " " + _store.progress + "%" : _message;
        dc.drawText(dc.getWidth() / 2, FOOTER_TOP + 25, Graphics.FONT_XTINY, footer, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
