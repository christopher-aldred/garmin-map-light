import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Attention;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;

class Walk {
    var view as MapView;
    private var _pack as RoutePack;
    private var _follower as RouteFollower;
    private var _session as Session;

    function initialize(pack as RoutePack, sport as Activity.Sport) {
        _pack = pack;
        _follower = new RouteFollower(pack.route, pack.turns);
        view = new MapView(pack, _follower, sport == Activity.SPORT_CYCLING);
        _session = ActivityRecording.createSession({
            :name => pack.name.substring(0, 15) as String,
            :sport => sport
        });
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<SensorType>);
        _session.start();
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
    }

    function save() as Void {
        stop();
        _session.save();
    }

    function discard() as Void {
        stop();
        _session.discard();
    }

    function onPosition(info as Position.Info) as Void {
        var position = info.position;
        if (position == null || info.accuracy < Position.QUALITY_USABLE) {
            view.loseFix();
            return;
        }
        var metres = _pack.toMetres(position.toDegrees() as Array<Double>);
        alert(_follower.update(metres[0], metres[1]));
        view.moveTo(metres[0], metres[1], info.heading);
    }

    private function stop() as Void {
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        view.stop();
        Sensor.setEnabledSensors([] as Array<SensorType>);
        _session.stop();
    }

    private function alert(event as RouteEvent) as Void {
        if (event == EVENT_NONE) {
            return;
        }
        view.showMap();
        var buzz = new Attention.VibeProfile(100, 400);
        var pause = new Attention.VibeProfile(0, 200);
        if (event == EVENT_TURN_SOON || event == EVENT_BACK_ON_ROUTE) {
            Attention.vibrate([buzz] as Array<VibeProfile>);
        } else if (event == EVENT_OFF_ROUTE) {
            Attention.vibrate([buzz, pause, buzz, pause, buzz] as Array<VibeProfile>);
        } else {
            Attention.vibrate([buzz, pause, buzz] as Array<VibeProfile>);
        }
    }
}
