import 'package:flutter_test/flutter_test.dart';
import 'package:orion/features/devices/presentation/device_label.dart';
import 'package:orion/l10n/generated/app_strings_en.dart';
import 'package:orion/services/api/models/api_device.dart';

void main() {
  final AppStringsEn strings = AppStringsEn();

  test('names the model or the job, never a serial or an adapter brand', () {
    const Map<(ApiDeviceType, String), String>
    cases = <(ApiDeviceType, String), String>{
      (ApiDeviceType.raceBoxMini, 'RaceBox Mini 3241059358'): 'RaceBox Mini',
      (ApiDeviceType.raceBoxMini, 'RaceBox Mini S 3241059358'):
          'RaceBox Mini S',
      (ApiDeviceType.raceBoxMini, 'RaceBox Micro 3241059358'): 'RaceBox Micro',
      (ApiDeviceType.raceBoxMini, ''): 'RaceBox',
      (ApiDeviceType.raceBoxMini, 'My logger'): 'RaceBox',
      (ApiDeviceType.dragy, 'DRG70-000000'): 'Dragy',
      (ApiDeviceType.veepeak, 'VEEPEAK'): 'OBD-II adapter',
    };
    cases.forEach(((ApiDeviceType, String) device, String label) {
      expect(deviceLabel(strings, device.$1, device.$2), label);
    });
  });
}
