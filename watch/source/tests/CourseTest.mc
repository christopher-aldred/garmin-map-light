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

(:test)
function isNotSteadyAtTwoKilometresAnHourOrSlower(logger as Logger) as Boolean {
    var course = new Course();
    walkStraight(course, 1.0);
    course.update(1.0, 0.55);
    Test.assert(!course.isSteady());
    for (var i = 0; i < 5; i++) {
        course.update(1.0, 0.55);
    }
    Test.assert(!course.isSteady());
    for (var i = 0; i < 3; i++) {
        course.update(1.0, 0.57);
    }
    Test.assert(course.isSteady());
    return true;
}

(:test)
function needsThreeKilometresAnHourToOvertakeTheCompass(logger as Logger) as Boolean {
    var course = new Course();
    course.shareWithCompass(true);
    for (var i = 0; i < 5; i++) {
        course.update(1.0, 0.82);
    }
    Test.assert(!course.isMoving());
    for (var i = 0; i < 3; i++) {
        course.update(1.0, 0.85);
    }
    Test.assert(course.isSteady());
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
