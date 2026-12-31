import Toybox.Lang;
import Toybox.Math;

enum RouteEvent {
    EVENT_NONE,
    EVENT_TURN_SOON,
    EVENT_TURN_NOW,
    EVENT_OFF_ROUTE,
    EVENT_BACK_ON_ROUTE,
    EVENT_WRONG_WAY,
    EVENT_ARRIVED
}

class RouteMatch {
    var off as Float = 1000000.0;
    var along as Float = 0.0;
    var x as Float = 0.0;
    var y as Float = 0.0;

    function initialize() {
    }
}

class RouteFollower {
    static const SOON_METRES = 50;
    private const NOW_METRES = 15;
    private const ARRIVED_METRES = 15;
    private const OFF_METRES = 35;
    private const BACK_ON_METRES = 20;
    private const OFF_FIXES = 3;
    private const FAR_METRES = 150;
    private const FAR_FIXES = 4;
    private const LOOK_BACK = 50;
    private const LOOK_AHEAD = 100.0;
    private const AT_START_METRES = 70;
    private const FOLLOWED_METRES = 200;
    private const WRONG_WAY_METRES = 25.0;
    private const RIGHT_WAY_METRES = 10.0;
    private const JUMP_METRES = 30;
    private const TURN_FIELDS = 3;
    private const BACKWARD_COST = 0.5;
    private const FORWARD_COST = 0.1;

    var line as RouteLine;
    var joined as Boolean = false;
    var onRoute as Boolean = false;
    var arrived as Boolean = false;
    var wrongWay as Boolean = false;
    var match as RouteMatch = new RouteMatch();
    var turnIndex as Number = 0;
    var joinedAt as Float = 0.0;
    var furthest as Float = 0.0;

    private var _turns as Line;
    private var _lookAhead as Float;
    private var _nearest as RouteMatch = new RouteMatch();
    private var _likeliest as RouteMatch = new RouteMatch();
    private var _backMetres as Float = 0.0;
    private var _strayFixes as Number = 0;
    private var _farFixes as Number = FAR_FIXES;
    private var _soonAlerted as Number = -1;
    private var _nowAlerted as Number = -1;

    function initialize(route as Line, turns as Line) {
        line = new RouteLine(route);
        _turns = turns;
        _lookAhead = least(LOOK_AHEAD, line.length / 3);
    }

    function update(x as Float, y as Float) as RouteEvent {
        if (onRoute) {
            return follow(x, y);
        }
        match.off = distance(x - match.x, y - match.y);
        if (match.off > FAR_METRES && _farFixes < FAR_FIXES) {
            _farFixes++;
            return EVENT_NONE;
        }
        _farFixes = 0;
        return rejoin(x, y);
    }

    function resumeFrom(along as Float, start as Float) as Void {
        var place = line.pointAt(along);
        match.along = along;
        match.x = place[0];
        match.y = place[1];
        furthest = along;
        joinedAt = start;
        joined = true;
        turnIndex = findNextTurn();
    }

    function hasTurn() as Boolean {
        return turnIndex < _turns.size();
    }

    function metresToTurn() as Float {
        return _turns[turnIndex] - match.along;
    }

    function turnsRight() as Boolean {
        return _turns[turnIndex + 1] > 0;
    }

    function turnsOntoRoad() as Boolean {
        return _turns[turnIndex + 2] == 1;
    }

    function metresLeft() as Float {
        return line.length - match.along;
    }

    private function follow(x as Float, y as Float) as RouteEvent {
        var from = line.findSegment(match.along - LOOK_BACK);
        search(x, y, from, match.along + _lookAhead, from);
        var near = _likeliest;
        if (near.off > OFF_METRES) {
            _strayFixes += 1;
            if (_strayFixes >= OFF_FIXES) {
                onRoute = false;
                forgetWrongWay();
                match = findPlace(x, y);
                return EVENT_OFF_ROUTE;
            }
            return EVENT_NONE;
        }
        _strayFixes = 0;
        var turnedRound = noticeWrongWay(near.along - match.along);
        match = near;
        if (match.along > furthest) {
            furthest = match.along;
        }
        var event = checkProgress();
        if (arrived) {
            forgetWrongWay();
            return event;
        }
        if (turnedRound) {
            return wrongWay ? EVENT_WRONG_WAY : (event == EVENT_NONE ? EVENT_BACK_ON_ROUTE : event);
        }
        return event;
    }

    private function noticeWrongWay(progress as Float) as Boolean {
        if (progress.abs() > JUMP_METRES) {
            return false;
        }
        var back = _backMetres - progress;
        if (back < 0) {
            back = 0.0;
        }
        _backMetres = back > WRONG_WAY_METRES ? WRONG_WAY_METRES : back;
        var before = wrongWay;
        wrongWay = _backMetres >= (before ? RIGHT_WAY_METRES : WRONG_WAY_METRES);
        return wrongWay != before;
    }

    private function forgetWrongWay() as Void {
        wrongWay = false;
        _backMetres = 0.0;
    }

    private function rejoin(x as Float, y as Float) as RouteEvent {
        match = findPlace(x, y);
        if (match.off > BACK_ON_METRES) {
            return EVENT_NONE;
        }
        var wasJoined = joined;
        if (!wasJoined) {
            joinedAt = match.along;
        }
        joined = true;
        onRoute = true;
        furthest = match.along;
        _strayFixes = 0;
        var event = checkProgress();
        if (wasJoined && event == EVENT_NONE) {
            return EVENT_BACK_ON_ROUTE;
        }
        return event;
    }

    private function findPlace(x as Float, y as Float) as RouteMatch {
        var from = line.findSegment(furthest - LOOK_BACK);
        search(x, y, 2, line.length, from);
        var near = _likeliest.off <= BACK_ON_METRES ? _likeliest : _nearest;
        if (!skipsToFinish(near.along, x, y)) {
            return near;
        }
        search(x, y, from, furthest + _lookAhead, from);
        return _nearest;
    }

    private function skipsToFinish(along as Float, x as Float, y as Float) as Boolean {
        return along > line.length - _lookAhead && along - furthest > line.length / 2 && isNear(furthest, x, y);
    }

    private function isNear(along as Float, x as Float, y as Float) as Boolean {
        var place = line.pointAt(along);
        return distance(x - place[0], y - place[1]) <= AT_START_METRES;
    }

    private function hasOnlyReachedTheStart() as Boolean {
        return match.along - joinedAt < least(FOLLOWED_METRES, line.length / 3) && isNear(0.0, match.x, match.y);
    }

    private function startAgain() as Void {
        joined = false;
        onRoute = false;
        furthest = 0.0;
        _soonAlerted = -1;
        _nowAlerted = -1;
        forgetWrongWay();
    }

    private function least(a as Numeric, b as Numeric) as Float {
        return (a < b ? a : b).toFloat();
    }

    private function checkProgress() as RouteEvent {
        if (metresLeft() <= ARRIVED_METRES) {
            if (arrived) {
                return EVENT_NONE;
            }
            if (hasOnlyReachedTheStart()) {
                startAgain();
                return EVENT_NONE;
            }
            arrived = true;
            return EVENT_ARRIVED;
        }
        turnIndex = findNextTurn();
        if (!hasTurn() || wrongWay) {
            return EVENT_NONE;
        }
        if (metresToTurn() <= NOW_METRES && _nowAlerted < turnIndex) {
            _nowAlerted = turnIndex;
            _soonAlerted = turnIndex;
            return EVENT_TURN_NOW;
        }
        if (metresToTurn() <= SOON_METRES && _soonAlerted < turnIndex) {
            _soonAlerted = turnIndex;
            return EVENT_TURN_SOON;
        }
        return EVENT_NONE;
    }

    private function findNextTurn() as Number {
        var turns = _turns;
        var along = match.along;
        var next = 0;
        while (next < turns.size() && turns[next] < along) {
            next += TURN_FIELDS;
        }
        return next;
    }

    private function search(x as Float, y as Float, from as Number, to as Float, inOrderFrom as Number) as Void {
        var points = line.points;
        var starts = line.starts;
        var size = points.size();
        var reached = furthest;
        var nearestSquare = 1000000000000.0;
        var nearestEnd = from;
        var nearestShare = 0.0;
        var likeliestCost = 1000000.0;
        var likeliestSquare = 1000000000000.0;
        var likeliestEnd = from;
        var likeliestShare = 0.0;
        var bx = points[from - 2];
        var by = points[from - 1];
        var start = starts[from / 2 - 1];
        for (var i = from; i < size && start <= to; i += 2) {
            var ax = bx;
            var ay = by;
            bx = points[i];
            by = points[i + 1];
            var end = starts[i / 2];
            var length = end - start;
            if (length > 0) {
                var dx = bx - ax;
                var dy = by - ay;
                var offX = x - ax;
                var offY = y - ay;
                var share = (offX * dx + offY * dy) / (length * length);
                if (share < 0) {
                    share = 0.0;
                } else if (share > 1) {
                    share = 1.0;
                }
                offX -= share * dx;
                offY -= share * dy;
                var square = offX * offX + offY * offY;
                if (square < nearestSquare) {
                    nearestSquare = square;
                    nearestEnd = i;
                    nearestShare = share;
                }
                if (square < likeliestSquare && i >= inOrderFrom) {
                    var ahead = start + share * length - reached;
                    var cost = Math.sqrt(square).toFloat() + (ahead < 0 ? -ahead * BACKWARD_COST : ahead * FORWARD_COST);
                    if (cost < likeliestCost) {
                        likeliestCost = cost;
                        likeliestSquare = cost * cost;
                        likeliestEnd = i;
                        likeliestShare = share;
                    }
                }
            }
            start = end;
        }
        _nearest = matchAt(nearestEnd, nearestShare, x, y);
        _likeliest = matchAt(likeliestEnd, likeliestShare, x, y);
    }

    private function matchAt(end as Number, share as Float, x as Float, y as Float) as RouteMatch {
        var points = line.points;
        var found = new RouteMatch();
        found.x = points[end - 2] + share * (points[end] - points[end - 2]);
        found.y = points[end - 1] + share * (points[end + 1] - points[end - 1]);
        found.along = line.startOf(end) + share * line.lengthOf(end);
        found.off = distance(x - found.x, y - found.y);
        return found;
    }

    private function distance(dx as Float, dy as Float) as Float {
        return Math.sqrt(dx * dx + dy * dy).toFloat();
    }
}
