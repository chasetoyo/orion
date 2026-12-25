import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';

/// What one paired device is called, everywhere it is named.
///
/// A RaceBox goes by its model, which only its advertised [name] carries. An
/// OBD-II adapter goes by what it is: the same hardware is sold under dozens of
/// names, and none of them helps a driver who owns one.
String deviceLabel(
  AppStrings strings,
  ApiDeviceType type, [
  String name = '',
]) => switch (type) {
  ApiDeviceType.raceBoxMini =>
    _raceBoxModel.firstMatch(name.trim())?.group(1) ??
        strings.devicesBrandRaceBox,
  ApiDeviceType.dragy => strings.devicesBrandDragy,
  ApiDeviceType.veepeak => strings.devicesTypeAdapter,
  ApiDeviceType.unknown => strings.devicesTypeUnknown,
};

/// `RaceBox Mini S 3241059358`, less the serial.
final RegExp _raceBoxModel = RegExp(
  r'^(RaceBox\s+.*?)(?:\s+\d+)?$',
  caseSensitive: false,
);
