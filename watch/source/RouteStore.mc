import Toybox.Application;
import Toybox.Attention;
import Toybox.Communications;
import Toybox.Cryptography;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

typedef RouteSummary as Dictionary<String, String or Number or Boolean>;
typedef RouteScreen as interface { function onRouteLoaded() as Void; };

class RouteStore {
    private const WATCH_FULL = 507;
    private const POLL_MILLIS = 10000;
    private const CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private const CODE_LENGTH = 8;
    private const CODE_KEY = "code";
    private const STARTED_KEY = "started";
    private const MOST_TRIES = 4;

    var code as String;
    var site as String;
    var saved as SavedRoutes = new SavedRoutes();
    var message as String = "Looking";
    var progress as Number = 0;
    var isDownloading as Boolean = false;
    var isFull as Boolean = false;
    private var _available as Array<RouteSummary> = [] as Array<RouteSummary>;
    private var _start as Dictionary<String, String>?;
    private var _described as Number = -1;
    private var _screen as RouteScreen?;
    private var _timer as Timer.Timer = new Timer.Timer();
    private var _isLooking as Boolean = false;
    private var _lostPhone as Boolean = false;
    private var _id as String = "";
    private var _part as Number = 0;
    private var _tries as Number = 0;
    private var _partial as PackData = {} as PackData;
    private var _onOffer as (Method(routes as Array<RouteSummary>) as Void)?;

    function initialize() {
        var savedCode = Application.Storage.getValue(CODE_KEY) as String?;
        code = savedCode != null ? savedCode : makeCode();
        Application.Storage.setValue(CODE_KEY, code);
        site = WatchUi.loadResource(Rez.Strings.Site) as String;
    }

    function remove(route as SavedRoute) as Void {
        var id = route["id"] as String;
        saved.remove(id);
        saved.decline(id);
        isFull = false;
    }

    function startPolling(screen as RouteScreen) as Void {
        _screen = screen;
        _timer.stop();
        _timer.start(method(:poll), POLL_MILLIS, true);
        poll();
    }

    function stopPolling(screen as RouteScreen) as Void {
        if (screen == _screen) {
            _screen = null;
            _timer.stop();
        }
    }

    function cancel() as Void {
        _isLooking = false;
        isDownloading = false;
        _partial = {} as PackData;
        Communications.cancelAllRequests();
    }

    function poll() as Void {
        if (_isLooking || isDownloading || System.getDisplayMode() == System.DISPLAY_MODE_OFF) {
            return;
        }
        if (System.getDeviceSettings().phoneConnected) {
            lookForRoutes();
        } else {
            finishLooking(Communications.BLE_CONNECTION_UNAVAILABLE);
        }
    }

    function offerRoutes(onOffer as Method(routes as Array<RouteSummary>) as Void) as Void {
        if (isDownloading) {
            return;
        }
        _onOffer = onOffer;
        show("Looking");
        poll();
    }

    function load(id as String) as Void {
        _id = id;
        _part = 0;
        _tries = 0;
        _partial = {} as PackData;
        progress = 0;
        _isLooking = false;
        isDownloading = true;
        requestPart();
        WatchUi.requestUpdate();
    }

    private function lookForRoutes() as Void {
        _isLooking = true;
        _tries = 0;
        requestRoutes();
    }

    function onRoutes(status as Number, data as Dictionary or String or Null) as Void {
        if (!_isLooking) {
            return;
        }
        if (shouldRetry(status)) {
            requestRoutes();
            return;
        }
        if (status == 200 && data instanceof Dictionary) {
            _available = data["routes"] as Array<RouteSummary>;
            _start = data["start"] as Dictionary<String, String>?;
            var toRemove = data["remove"] as Array<String>;
            if (toRemove.size() > 0) {
                removeAll(toRemove);
                lookForRoutes();
                return;
            }
        }
        finishLooking(status);
    }

    private function finishLooking(status as Number) as Void {
        _isLooking = false;
        var onOffer = _onOffer;
        _onOffer = null;
        if (_screen == null) {
            return;
        }
        if (status != 200) {
            _lostPhone = status == Communications.BLE_CONNECTION_UNAVAILABLE;
            if (_lostPhone || onOffer != null) {
                showFailure(status);
            }
            return;
        }
        if (_lostPhone || onOffer != null || _available.size() != _described) {
            describeAvailable();
        }
        _lostPhone = false;
        if (startAsked()) {
            return;
        }
        if (onOffer != null) {
            onOffer.invoke(_available);
        } else {
            loadNext();
        }
    }

    private function startAsked() as Boolean {
        var start = _start;
        _start = null;
        if (start == null) {
            return false;
        }
        var token = start["token"] as String;
        if (token.equals(Application.Storage.getValue(STARTED_KEY) as String?)) {
            return false;
        }
        var route = saved.find(start["id"] as String);
        if (route == null) {
            return false;
        }
        Application.Storage.setValue(STARTED_KEY, token);
        Attention.vibrate([new Attention.VibeProfile(100, 500)] as Array<Attention.VibeProfile>);
        return WalkStarter.start(self, route, WalkStarter.findSport(start["sport"] as String));
    }

    private function loadNext() as Void {
        var onWatch = saved.ids();
        for (var i = 0; i < _available.size(); i++) {
            var id = _available[i]["id"] as String;
            var isWanted = "waiting".equals(_available[i]["start"] as String?) && !isFull;
            if (onWatch.indexOf(id) < 0 && (isWanted || !saved.isDeclined(id))) {
                load(id);
                return;
            }
        }
    }

    function onRoute(status as Number, data as Dictionary or String or Null) as Void {
        if (!isDownloading) {
            return;
        }
        if (shouldRetry(status)) {
            requestPart();
            return;
        }
        if (status == 200 && data instanceof Dictionary) {
            var parts = data["parts"] as Number;
            data.remove("parts");
            addPart(data as PackData);
            _part++;
            _tries = 0;
            progress = _part * 100 / parts;
            if (_part < parts) {
                WatchUi.requestUpdate();
                requestPart();
                return;
            }
            isFull = !saved.add(_id, _partial);
            status = isFull ? WATCH_FULL : status;
        }
        _partial = {} as PackData;
        isDownloading = false;
        finishLoading(status);
    }

    private function finishLoading(status as Number) as Void {
        var screen = _screen;
        if (status != 200) {
            if (status == WATCH_FULL) {
                saved.decline(_id);
            }
            showFailure(status);
        } else if (screen != null) {
            WatchUi.requestUpdate();
            screen.onRouteLoaded();
            poll();
        }
    }

    private function describeAvailable() as Void {
        _described = _available.size();
        if (_described == 0) {
            show("Waiting for a route");
        } else {
            show(_described == 1 ? "1 route, tap to load" : _described + " routes, tap to load");
        }
    }

    private function show(text as String) as Void {
        message = text;
        WatchUi.requestUpdate();
    }

    private function showFailure(status as Number) as Void {
        if (status == Communications.BLE_CONNECTION_UNAVAILABLE) {
            show("Connect your phone");
        } else if (status == WATCH_FULL) {
            show("Full: remove a route");
        } else if (status < 0 && status >= Communications.BLE_REQUEST_CANCELLED) {
            show("Lost phone, retrying");
        } else {
            show("Failed (" + status + ")");
        }
    }

    private function shouldRetry(status as Number) as Boolean {
        _tries++;
        return wasDropped(status) && _tries < MOST_TRIES;
    }

    private function wasDropped(status as Number) as Boolean {
        return status == Communications.BLE_ERROR
            || status == Communications.BLE_HOST_TIMEOUT
            || status == Communications.BLE_SERVER_TIMEOUT
            || status == Communications.BLE_NO_DATA
            || status == Communications.NETWORK_REQUEST_TIMED_OUT;
    }

    private function requestRoutes() as Void {
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {"Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON},
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(address() + "/watch", {"on" => saved.ids(), "mountaineer" => Layout.MOUNTAINEERS}, options, method(:onRoutes));
    }

    private function removeAll(ids as Array<String>) as Void {
        for (var i = 0; i < ids.size(); i++) {
            saved.remove(ids[i]);
        }
        isFull = false;
        WatchUi.requestUpdate();
    }

    private function requestPart() as Void {
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        var asked = {"part" => _part} as Dictionary<Object, Object>;
        if (Layout.SHOWS_RELIEF) {
            asked["relief"] = 1;
        }
        Communications.makeWebRequest(address() + "/" + _id, asked, options, method(:onRoute));
    }

    private function addPart(part as PackData) as Void {
        var keys = part.keys() as Array<String>;
        for (var i = 0; i < keys.size(); i++) {
            var joined = _partial[keys[i]];
            if (joined instanceof Array) {
                (joined as Array).addAll(part[keys[i]] as Array);
            } else {
                _partial[keys[i]] = part[keys[i]] as String or Line or Layer;
            }
        }
    }

    private function address() as String {
        return "https://" + site + "/api/routes/" + code;
    }

    private function makeCode() as String {
        var letters = CODE_LETTERS.toCharArray();
        var bytes = Cryptography.randomBytes(CODE_LENGTH);
        var made = "";
        for (var i = 0; i < CODE_LENGTH; i++) {
            made += letters[bytes[i] & 31].toString();
        }
        return made;
    }
}
