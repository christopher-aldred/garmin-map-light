import Toybox.Lang;
import Toybox.Test;

const WALKING = 1.3;

function walkStraight(course as Course, heading as Float) as Void {
    for (var i = 0; i < 3; i++) {
        course.update(heading, WALKING);
    }
}

(:test)
function isSteadyAfterThreeFixesTheSameWay(logger as Logger) as Boolean {
    var course = new Course();
    course.update(1.0, WALKING);
    course.update(1.2, WALKING);
    Test.assert(!course.isSteady());
    course.update(0.9, WALKING);
    Test.assert(course.isSteady());
    Test.assert(course.heading == 0.9);
    return true;
}

(:test)
function isSteadyWalkingAcrossNorthAndSouth(logger as Logger) as Boolean {
    var course = new Course();
    course.update(3.1, WALKING);
    course.update(-3.1, WALKING);
    course.update(3.1, WALKING);
    Test.assert(course.isSteady());
    return true;
}

function walkAt(course as Course, kilometresAnHour as Float, fixes as Number) as Void {
    for (var i = 0; i < fixes; i++) {
        course.update(1.0, kilometresAnHour / 3.6);
    }
}

(:test)
function gpsTakesOverAboveFourKilometresAnHour(logger as Logger) as Boolean {
    var course = new Course();
    walkAt(course, 3.9, 10);
    Test.assert(!course.isSteady());
    walkAt(course, 4.1, 2);
    Test.assert(!course.isSteady());
    walkAt(course, 4.1, 1);
    Test.assert(course.isSteady());
    return true;
}

(:test)
function gpsLetsGoBelowTwoKilometresAnHour(logger as Logger) as Boolean {
    var course = new Course();
    walkAt(course, 4.1, 3);
    walkAt(course, 2.1, 10);
    Test.assert(course.isSteady());
    walkAt(course, 1.9, 1);
    Test.assert(!course.isSteady() && !course.isMoving());
    walkAt(course, 3.5, 10);
    Test.assert(!course.isSteady());
    return true;
}

(:test)
function followsGpsOnASlowClimbWithoutACompass(logger as Logger) as Boolean {
    var course = new Course();
    course.hasCompass = false;
    walkAt(course, 2.1, 1);
    Test.assert(course.isMoving() && !course.isSteady());
    walkAt(course, 2.1, 2);
    Test.assert(course.isSteady());
    walkAt(course, 1.9, 1);
    Test.assert(!course.isMoving());
    return true;
}

(:test)
function isNotSteadyRightAfterASharpTurn(logger as Logger) as Boolean {
    var course = new Course();
    walkStraight(course, 0.0);
    course.update(1.57, WALKING);
    Test.assert(!course.isSteady());
    course.update(1.57, WALKING);
    course.update(1.57, WALKING);
    Test.assert(course.isSteady());
    return true;
}

(:test)
function isNotSteadyWithoutAHeadingSpeedOrFix(logger as Logger) as Boolean {
    var course = new Course();
    walkStraight(course, 1.0);
    course.update(null, WALKING);
    Test.assert(!course.isSteady() && course.heading == 1.0);
    walkStraight(course, 1.0);
    course.update(1.0, null);
    Test.assert(!course.isSteady());
    walkStraight(course, 1.0);
    course.lose();
    Test.assert(!course.isSteady());
    return true;
}
