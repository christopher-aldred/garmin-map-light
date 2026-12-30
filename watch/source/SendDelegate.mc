import Toybox.Lang;
import Toybox.WatchUi;

class SendDelegate extends WatchUi.BehaviorDelegate {
    private var _view as SendView;
    private var _store as RouteStore;

    function initialize(view as SendView, store as RouteStore) {
        BehaviorDelegate.initialize();
        _view = view;
        _store = store;
    }

    function onSelect() as Boolean {
        _view.getRoute();
        return true;
    }

    function onKey(event as KeyEvent) as Boolean {
        if (event.getKey() != WatchUi.KEY_ENTER) {
            return false;
        }
        _view.getRoute();
        return true;
    }

    function onBack() as Boolean {
        WatchUi.switchToView(new HomeView(_store), new HomeDelegate(_store), WatchUi.SLIDE_RIGHT);
        return true;
    }
}
