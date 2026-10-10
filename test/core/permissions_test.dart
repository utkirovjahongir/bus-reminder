import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/system/permissions.dart';
import 'package:vaqtida/core/system/phone_maker.dart';

void main() {
  test('phone makers as Android reports them', () {
    expect(PhoneMaker.fromManufacturer('Xiaomi'), PhoneMaker.xiaomi);
    expect(PhoneMaker.fromManufacturer('POCO'), PhoneMaker.xiaomi);
    expect(PhoneMaker.fromManufacturer('samsung'), PhoneMaker.samsung);
    expect(PhoneMaker.fromManufacturer('TECNO'), PhoneMaker.transsion);
    expect(
      PhoneMaker.fromManufacturer('INFINIX MOBILITY LIMITED'),
      PhoneMaker.transsion,
    );
    expect(PhoneMaker.fromManufacturer('itel'), PhoneMaker.transsion);
    expect(PhoneMaker.fromManufacturer('HONOR'), PhoneMaker.huawei);
    expect(PhoneMaker.fromManufacturer('realme'), PhoneMaker.bbk);
    expect(PhoneMaker.fromManufacturer('Google'), PhoneMaker.other);
    expect(PhoneMaker.other.needsBatteryGuide, isFalse);
    expect(PhoneMaker.xiaomi.needsBatteryGuide, isTrue);
  });

  PermissionsSnapshot snapshot({
    bool notifications = true,
    bool exact = true,
    bool battery = true,
    PhoneMaker maker = PhoneMaker.xiaomi,
  }) => PermissionsSnapshot(
    notifications: notifications,
    exactAlarms: exact,
    batteryUnrestricted: battery,
    maker: maker,
  );

  test('one Home banner at a time, most important first', () {
    expect(
      snapshot(notifications: false, exact: false, battery: false).topProblem,
      PermissionProblem.notificationsOff,
    );
    expect(
      snapshot(exact: false, battery: false).topProblem,
      PermissionProblem.exactAlarmsOff,
    );
    expect(
      snapshot(battery: false).topProblem,
      PermissionProblem.batteryLimited,
    );
    expect(snapshot().topProblem, isNull);
  });

  test('no battery hint on phones that do not need it', () {
    expect(
      snapshot(battery: false, maker: PhoneMaker.other).topProblem,
      isNull,
    );
  });
}
