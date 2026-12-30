import Toybox.Application;
import Toybox.Communications;
import Toybox.Cryptography;
import Toybox.Lang;
import Toybox.WatchUi;

typedef RouteSummary as Dictionary<String, String or Number or Boolean>;

class RouteStore {
    private const CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private const CODE_LENGTH = 8;
    private const CODE_KEY = "code";
    private const ROUTE_KEY = "route";
    private const MOST_TRIES = 4;

    var code as String;
    var pack as RoutePack?;
    var available as Array<RouteSummary> = [] as Array<RouteSummary>;
    var progress as Number = 0;
    private var _address as String = "";
    private var _part as Number = 0;
    private var _tries as Number = 0;
    private var _partial as PackData = {} as PackData;
    private var _onDone as (Method(status as Number) as Void)?;

    function initialize() {
        var savedCode = Application.Storage.getValue(CODE_KEY) as String?;
        code = savedCode != null ? savedCode : makeCode();
        Application.Storage.setValue(CODE_KEY, code);
        var savedRoute = Application.Storage.getValue(ROUTE_KEY) as PackData?;
        if (savedRoute != null) {
            pack = new RoutePack(savedRoute);
        }
    }

    function findRoutes(site as String, onDone as Method(status as Number) as Void) as Void {
        _onDone = onDone;
        _address = addressOf(site);
        _tries = 0;
        requestRoutes();
    }

    function download(site as String, id as String, onDone as Method(status as Number) as Void) as Void {
        _onDone = onDone;
        _address = addressOf(site) + "/" + id;
        _part = 0;
        _tries = 0;
        _partial = {} as PackData;
        progress = 0;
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
            Application.Storage.setValue(ROUTE_KEY, _partial as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
            pack = new RoutePack(_partial);
        }
        _partial = {} as PackData;
        finish(status);
    }

    private function shouldRetry(status as Number) as Boolean {
        _tries++;
        var dropped = status == Communications.BLE_ERROR
            || status == Communications.BLE_HOST_TIMEOUT
            || status == Communications.BLE_SERVER_TIMEOUT
            || status == Communications.BLE_NO_DATA
            || status == Communications.NETWORK_REQUEST_TIMED_OUT;
        return dropped && _tries < MOST_TRIES;
    }

    private function requestRoutes() as Void {
        Communications.makeWebRequest(_address, null, jsonRequest(), method(:onRoutes));
    }

    private function requestPart() as Void {
        Communications.makeWebRequest(_address, {"part" => _part}, jsonRequest(), method(:onRoute));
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

    private function addressOf(site as String) as String {
        return "https://" + site + "/api/routes/" + code;
    }

    private function jsonRequest() as { :method as Communications.HttpRequestMethod, :responseType as Communications.HttpResponseContentType } {
        return {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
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
