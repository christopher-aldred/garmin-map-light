import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class SendView extends WatchUi.View {
    private var _store as RouteStore;
    private var _qr as QrCode;

    function initialize(store as RouteStore) {
        View.initialize();
        _store = store;
        _qr = new QrCode("https://" + store.site + "/#" + store.code);
    }

    function onShow() as Void {
        _store.startPolling(self);
    }

    function onHide() as Void {
        _store.stopPolling(self);
    }

    function getRoute() as Void {
        _store.offerRoutes(method(:onOffer));
    }

    function onOffer(routes as Array<RouteSummary>) as Void {
        if (routes.size() == 1) {
            load(routes[0]["id"] as String);
        } else if (routes.size() > 1) {
            showChoices(routes);
        }
    }

    function load(id as String) as Void {
        _store.load(id);
    }

    function onRouteLoaded() as Void {
        HomeDelegate.show(_store);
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
        var footer = _store.isDownloading ? "Getting route " + _store.progress + "%" : _store.message;
        Label.draw(dc, Layout.QR_MESSAGE, Graphics.FONT_XTINY, footer);
    }
}
