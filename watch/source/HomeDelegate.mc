import Toybox.Lang;
import Toybox.WatchUi;

class HomeDelegate extends WatchUi.BehaviorDelegate {
    private var _store as RouteStore;

    function initialize(store as RouteStore) {
        BehaviorDelegate.initialize();
        _store = store;
    }

    function onTap(event as ClickEvent) as Boolean {
        if (event.getCoordinates()[1] > HomeView.DIVIDER) {
            showSend();
        } else {
            chooseSport();
        }
        return true;
    }

    function onKey(event as KeyEvent) as Boolean {
        if (event.getKey() != WatchUi.KEY_ENTER) {
            return false;
        }
        if (_store.pack == null) {
            showSend();
        } else {
            chooseSport();
        }
        return true;
    }

    private function showSend() as Void {
        var view = new SendView(_store);
        WatchUi.switchToView(view, new SendDelegate(view, _store), WatchUi.SLIDE_LEFT);
    }

    private function chooseSport() as Void {
        var pack = _store.pack;
        if (pack == null) {
            return;
        }
        WatchUi.pushView(ChooseSportDelegate.makeMenu(), new ChooseSportDelegate(pack), WatchUi.SLIDE_LEFT);
    }
}
