import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ApproachApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var store = new RouteStore();
        var view = new HomeView(store);
        return [view, new HomeDelegate(view, store)];
    }
}
