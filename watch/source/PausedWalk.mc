import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;

typedef PausedState as Dictionary<String, String or Number or Float>;

module PausedWalk {
    const KEY = "paused";

    function load() as PausedState? {
        return Layout.RESUMES ? Application.Storage.getValue(KEY) as PausedState? : null;
    }

    function find(routeId as String) as PausedState? {
        var paused = load();
        return paused != null && routeId.equals(paused["id"] as String) ? paused : null;
    }

    function save(routeId as String, sport as Activity.Sport, totals as WalkTotals, follower as RouteFollower) as Void {
        var info = Activity.getActivityInfo();
        var paused = {
            "id" => routeId,
            "sport" => sport as Number,
            "millis" => totals.millis(info),
            "metres" => totals.metres(info)
        } as PausedState;
        if (follower.joined) {
            paused["along"] = follower.furthest;
            paused["joinedAt"] = follower.joinedAt;
        }
        Application.Storage.setValue(KEY, paused as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
    }

    function forget(routeId as String) as Void {
        if (find(routeId) != null) {
            Application.Storage.deleteValue(KEY);
        }
    }

    function describe(paused as PausedState, routeMetres as Number) as String {
        var along = paused["along"] as Float?;
        var left = along == null ? routeMetres.toFloat() : routeMetres - along;
        return "Paused, " + Distance.format(left < 0 ? 0.0 : left) + " to go";
    }
}
