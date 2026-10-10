import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/domain/model/bus_route.dart';
import 'package:vaqtida/domain/model/recurrence.dart';
import 'package:vaqtida/domain/model/route_validation.dart';

import 'fixtures.dart';

void main() {
  final now = tk(friday, 9, 0);

  Set<RouteProblem> problems(BusRoute r) => validateRoute(r, now: now);

  test('the design route can be saved', () {
    expect(problems(route()), isEmpty);
    expect(problems(route(intervalMin: 15)), isEmpty);
  });

  test('name: required after trimming, at most 30 characters', () {
    expect(problems(route(name: '   ')), {RouteProblem.nameMissing});
    expect(problems(route(name: 'a' * 30)), isEmpty);
    expect(problems(route(name: 'a' * 31)), {RouteProblem.nameTooLong});
    // Uzbek letters count once each: 9 + 21 = 30.
    expect(problems(route(name: 'Uy → Ish ${'ʻ' * 21}')), isEmpty);
  });

  test('stop and bus number are required', () {
    expect(problems(route(stopName: ' ')), {RouteProblem.stopMissing});
    expect(problems(route(busNumber: '')), {RouteProblem.busNumberMissing});
  });

  test('numbers stay inside the stepper ranges', () {
    expect(problems(route(busTime: -1)), {RouteProblem.busTimeOutOfRange});
    expect(problems(route(busTime: 1440)), {RouteProblem.busTimeOutOfRange});
    expect(problems(route(walkMin: 0)), {RouteProblem.walkOutOfRange});
    expect(problems(route(walkMin: 61)), {RouteProblem.walkOutOfRange});
    expect(problems(route(bufferMin: -1)), {RouteProblem.bufferOutOfRange});
    expect(problems(route(bufferMin: 16)), {RouteProblem.bufferOutOfRange});
    expect(problems(route(leadMin: 0)), {RouteProblem.leadOutOfRange});
    expect(problems(route(leadMin: 35)), {RouteProblem.leadOutOfRange});
    final offStep = route(leadMin: 12); // the lead stepper moves by 5
    expect(problems(offStep), {RouteProblem.leadOutOfRange});
    expect(problems(route(intervalMin: 4)), {RouteProblem.intervalOutOfRange});
    expect(problems(route(intervalMin: 61)), {RouteProblem.intervalOutOfRange});
  });

  test('custom needs at least one day', () {
    expect(problems(route(recurrence: Custom({}))), {
      RouteProblem.noDaysChosen,
    });
  });

  test('once cannot be saved for a bus that has gone', () {
    expect(problems(route(recurrence: Once(friday))), {
      RouteProblem.onceInPast,
    });
    final later = route(busTime: 9 * 60 + 1, recurrence: Once(friday));
    expect(problems(later), isEmpty);
    expect(problems(route(recurrence: Once(friday.addDays(1)))), isEmpty);
  });
}
