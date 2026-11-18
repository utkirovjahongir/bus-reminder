/// Minutes as doubles: the live formula works in fractions of a minute.
library;

double minutesBetween(DateTime from, DateTime to) =>
    to.difference(from).inMilliseconds / Duration.millisecondsPerMinute;

DateTime plusMinutes(DateTime t, double minutes) =>
    t.add(Duration(milliseconds: (minutes * 60000).round()));
