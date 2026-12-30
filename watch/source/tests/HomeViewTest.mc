import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:debug)
function makeHome(routes as Number) as HomeView {
    Application.Storage.clearValues();
    var store = new RouteStore();
    for (var i = routes; i > 0; i--) {
        store.saved.add("id" + i, makePack("Route " + i));
    }
    return new HomeView(store);
}

(:debug)
function isSelected(home as HomeView, name as String) as Boolean {
    var route = home.selected();
    return route != null && name.equals(route["name"] as String);
}

(:test)
function buttonsReachEveryRouteThenGetRoute(logger as Logger) as Boolean {
    var home = makeHome(4);
    home.move(-1);
    Test.assert(isSelected(home, "Route 1"));
    home.move(3);
    Test.assert(isSelected(home, "Route 4"));
    home.move(1);
    Test.assert(home.selected() == null && !home.isOnSettings());
    home.move(-1);
    Test.assert(isSelected(home, "Route 4"));
    return true;
}

(:test)
function buttonsReachSettingsAfterGetRoute(logger as Logger) as Boolean {
    var home = makeHome(4);
    home.move(9);
    Test.assert(home.selected() == null);
    Test.assert(home.isOnSettings() == Layout.HAS_ARROW_BUTTONS);
    home.selectAt(Layout.HOME_ACTION);
    Test.assert(home.isOnSettings() == Layout.HAS_ARROW_BUTTONS);
    home.move(-1);
    Test.assert(!home.isOnSettings());
    return true;
}

(:test)
function tapsPickTheRouteUnderTheFinger(logger as Logger) as Boolean {
    var home = makeHome(4);
    Test.assert(home.selectAt(Layout.HOME_TOP + Layout.HOME_ROW + 5));
    Test.assert(isSelected(home, "Route 2"));
    home.turnPage(1);
    Test.assert(!home.selectAt(Layout.HOME_TOP + Layout.HOME_ROW + 5));
    Test.assert(home.selectAt(Layout.HOME_TOP + 5));
    Test.assert(isSelected(home, "Route 4"));
    Test.assert(home.selectAt(Layout.HOME_ACTION));
    Test.assert(home.selected() == null);
    return true;
}

(:test)
function keepsThePickedRouteWhenOneArrives(logger as Logger) as Boolean {
    if (!Layout.HAS_ARROW_BUTTONS) {
        return true;
    }
    Application.Storage.clearValues();
    var store = new RouteStore();
    var home = new HomeView(store);
    store.saved.add("id1", makePack("First"));
    home.onRouteLoaded();
    Test.assert(isSelected(home, "First"));
    store.saved.add("id2", makePack("Second"));
    home.onRouteLoaded();
    Test.assert(isSelected(home, "First"));
    return true;
}

(:test)
function gearTakesOnlyTapsNearIt(logger as Logger) as Boolean {
    var gear = Layout.GEAR;
    Test.assert(gear.size() == 0 || Gear.isAt(gear[0], gear[1]));
    Test.assert(!Gear.isAt(100, Layout.HOME_ACTION) && !Gear.isAt(284, Layout.HOME_TOP + 20));
    return true;
}
