import Toybox.Lang;
import Toybox.WatchUi;

class ChooseRouteDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as SendView;

    function initialize(view as SendView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    function onSelect(item as MenuItem) as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        _view.load(item.getId() as String);
    }
}
