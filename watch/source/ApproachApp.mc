import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ApproachApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var store = new RouteStore();
        return [new HomeView(store), new HomeDelegate(store)];
    }
}
