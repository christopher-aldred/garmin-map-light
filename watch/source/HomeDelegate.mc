import Toybox.Lang;
import Toybox.WatchUi;

class HomeDelegate extends WatchUi.BehaviorDelegate {
    private var _view as HomeView;
    private var _store as RouteStore;

    static function show(store as RouteStore) as Void {
        var view = new HomeView(store);
        WatchUi.switchToView(view, new HomeDelegate(view, store), WatchUi.SLIDE_RIGHT);
    }

    function initialize(view as HomeView, store as RouteStore) {
        BehaviorDelegate.initialize();
        _view = view;
        _store = store;
    }

    function onTap(event as ClickEvent) as Boolean {
        var y = event.getCoordinates()[1];
        if (y >= HomeView.DIVIDER) {
            showSend();
        } else {
            chooseSport(_view.routeAt(y));
        }
        return true;
    }

    function onKey(event as KeyEvent) as Boolean {
        if (event.getKey() != WatchUi.KEY_ENTER) {
            return false;
        }
        if (_store.saved.list.size() == 0) {
            showSend();
        } else {
            chooseSport(_view.routeAt(0));
        }
        return true;
    }

    function onNextPage() as Boolean {
        _view.turnPage(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.turnPage(-1);
        return true;
    }

    private function showSend() as Void {
        var view = new SendView(_store);
        WatchUi.switchToView(view, new SendDelegate(view, _store), WatchUi.SLIDE_LEFT);
    }

    private function chooseSport(route as SavedRoute?) as Void {
        if (route != null) {
            WatchUi.pushView(ChooseSportDelegate.makeMenu(route), new ChooseSportDelegate(_store, route), WatchUi.SLIDE_LEFT);
        }
    }
}
