import Toybox.Application;
import Toybox.Communications;
import Toybox.Cryptography;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

typedef RouteSummary as Dictionary<String, String or Number or Boolean>;

class RouteStore {
    static const WATCH_FULL = 507;
    private const CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private const CODE_LENGTH = 8;
    private const CODE_KEY = "code";
    private const MOST_TRIES = 4;

    var code as String;
    var site as String;
    var saved as SavedRoutes = new SavedRoutes();
    var available as Array<RouteSummary> = [] as Array<RouteSummary>;
    var progress as Number = 0;
    var isDownloading as Boolean = false;
    private var _id as String = "";
    private var _unreported as Boolean = true;
    private var _reportTries as Number = 0;
    private var _part as Number = 0;
    private var _tries as Number = 0;
    private var _partial as PackData = {} as PackData;
    private var _onDone as (Method(status as Number) as Void)?;

    function initialize() {
        var savedCode = Application.Storage.getValue(CODE_KEY) as String?;
        code = savedCode != null ? savedCode : makeCode();
        Application.Storage.setValue(CODE_KEY, code);
        site = WatchUi.loadResource(Rez.Strings.Site) as String;
    }

    function remove(route as SavedRoute) as Void {
        saved.remove(route["id"] as String);
        _unreported = true;
    }

    function report() as Void {
        if (_unreported && System.getDeviceSettings().phoneConnected) {
            _unreported = false;
            _reportTries = 0;
            matchSite(method(:onReported));
        }
    }

    function onReported(status as Number, data as Dictionary or String or Null) as Void {
        _reportTries++;
        if (wasDropped(status) && _reportTries < MOST_TRIES) {
            matchSite(method(:onReported));
        } else if (status == 200 && data instanceof Dictionary) {
            removeAll(data["remove"] as Array<String>);
            WatchUi.requestUpdate();
            report();
        } else {
            _unreported = true;
        }
    }

    function findRoutes(onDone as Method(status as Number) as Void) as Void {
        _onDone = onDone;
        _tries = 0;
        requestRoutes();
    }

    function download(id as String, onDone as Method(status as Number) as Void) as Void {
        _onDone = onDone;
        _id = id;
        _part = 0;
        _tries = 0;
        _partial = {} as PackData;
        progress = 0;
        isDownloading = true;
        requestPart();
    }

    function onRoutes(status as Number, data as Dictionary or String or Null) as Void {
        if (shouldRetry(status)) {
            requestRoutes();
            return;
        }
        available = [] as Array<RouteSummary>;
        if (status == 200 && data instanceof Dictionary) {
            available = data["routes"] as Array<RouteSummary>;
            removeAll(data["remove"] as Array<String>);
        }
        finish(status);
    }

    function onRoute(status as Number, data as Dictionary or String or Null) as Void {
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
            _unreported = true;
            if (!saved.add(_id, _partial)) {
                status = WATCH_FULL;
            }
        }
        _partial = {} as PackData;
        isDownloading = false;
        finish(status);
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
        matchSite(method(:onRoutes));
    }

    private function matchSite(onDone as Method(status as Number, data as Dictionary or String or Null) as Void) as Void {
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {"Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON},
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(address() + "/watch", {"on" => saved.ids()}, options, onDone);
    }

    private function removeAll(ids as Array<String>) as Void {
        for (var i = 0; i < ids.size(); i++) {
            saved.remove(ids[i]);
            _unreported = true;
        }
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

    private function finish(status as Number) as Void {
        var onDone = _onDone;
        if (onDone != null) {
            onDone.invoke(status);
        }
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
