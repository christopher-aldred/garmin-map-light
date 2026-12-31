import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Attention;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;

class Walk {
    private const LOW_NOTE = 2600;
    private const HIGH_NOTE = 3500;
    private const NOTE_MILLIS = 150;

    var view as MapView;
    private var _pack as RoutePack;
    private var _follower as RouteFollower;
    private var _session as Session;
    private var _routeId as String;
    private var _sport as Activity.Sport;
    private var _totals as WalkTotals;
    private var _foundGps as Boolean = false;

    function initialize(pack as RoutePack, routeId as String, sport as Activity.Sport, paused as PausedState?) {
        _pack = pack;
        _follower = new RouteFollower(pack.route, pack.turns);
        _routeId = routeId;
        _sport = sport;
        _totals = new WalkTotals(paused);
        if (paused != null && paused.hasKey("along")) {
            _follower.resumeFrom(paused["along"] as Float, paused["joinedAt"] as Float);
        }
        view = new MapView(pack, _follower, new DataScreens(_follower, pack.heights, sport == Activity.SPORT_CYCLING, _totals));
        _session = createSession(pack.name.substring(0, 15) as String, sport);
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<SensorType>);
        _session.start();
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
    }

    private function createSession(name as String, sport as Activity.Sport) as Session {
        try {
            return ActivityRecording.createSession({:name => name, :sport => sport});
        } catch (refusal instanceof Lang.Exception) {
            var nearest = sport == Activity.SPORT_MOUNTAINEERING ? Activity.SPORT_HIKING : Activity.SPORT_WALKING;
            return ActivityRecording.createSession({:name => name, :sport => nearest});
        }
    }

    function pause() as Void {
        PausedWalk.save(_routeId, _sport, _totals, _follower);
        saveRecording();
    }

    function save() as Void {
        PausedWalk.forget(_routeId);
        saveRecording();
    }

    function discard() as Void {
        PausedWalk.forget(_routeId);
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
        var event = _follower.update(metres[0], metres[1]);
        if (!_foundGps && (event == EVENT_NONE || event == EVENT_BACK_ON_ROUTE)) {
            announceGps();
        } else {
            alert(event);
        }
        _foundGps = true;
        view.moveTo(metres[0], metres[1], info.heading, info.speed);
    }

    private function saveRecording() as Void {
        stop();
        _session.save();
    }

    private function stop() as Void {
        WalkStarter.current = null;
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        view.stop();
        Sensor.setEnabledSensors([] as Array<SensorType>);
        _session.stop();
    }

    private function announceGps() as Void {
        if (Layout.BEEPS) {
            Attention.playTone({:toneProfile => [new Attention.ToneProfile(HIGH_NOTE, NOTE_MILLIS)] as Array<ToneProfile>});
        }
        Attention.vibrate([new Attention.VibeProfile(100, 400)] as Array<VibeProfile>);
    }

    private function alert(event as RouteEvent) as Void {
        if (event == EVENT_NONE) {
            return;
        }
        view.showMap();
        if (Layout.BEEPS) {
            beep(event);
        }
        var buzz = new Attention.VibeProfile(100, 400);
        var pause = new Attention.VibeProfile(0, 200);
        if (event == EVENT_TURN_SOON || event == EVENT_BACK_ON_ROUTE) {
            Attention.vibrate([buzz] as Array<VibeProfile>);
        } else if (event == EVENT_OFF_ROUTE || event == EVENT_WRONG_WAY) {
            Attention.vibrate([buzz, pause, buzz, pause, buzz] as Array<VibeProfile>);
        } else {
            Attention.vibrate([buzz, pause, buzz] as Array<VibeProfile>);
        }
    }

    private function beep(event as RouteEvent) as Void {
        var low = new Attention.ToneProfile(LOW_NOTE, NOTE_MILLIS);
        if (event == EVENT_TURN_SOON) {
            Attention.playTone({:toneProfile => [low] as Array<ToneProfile>});
        } else if (event == EVENT_TURN_NOW) {
            var high = new Attention.ToneProfile(HIGH_NOTE, NOTE_MILLIS);
            Attention.playTone({:toneProfile => [low, high] as Array<ToneProfile>});
        } else if (event == EVENT_WRONG_WAY) {
            var top = new Attention.ToneProfile(HIGH_NOTE, NOTE_MILLIS);
            Attention.playTone({:toneProfile => [top, low, top, low] as Array<ToneProfile>});
        }
    }
}
