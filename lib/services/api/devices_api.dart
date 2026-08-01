import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import '../http/http_providers.dart';
import '../http/http_service.dart';
import 'api_endpoints.dart';
import 'models/api_device.dart';

/// Typed access to the signed-in account's paired devices.
class DevicesApi {
  const DevicesApi(this._http);

  final HttpService _http;

  /// `GET /api/v1/devices` — every device this account has paired.
  ///
  /// Returns a bare JSON array, unlike tracks and sessions which nest theirs
  /// under a key, so this is [Decode.list] rather than [Decode.listAt].
  Future<Result<List<ApiDevice>>> listDevices() {
    return _http.get<List<ApiDevice>>(
      ApiEndpoints.devices,
      decode: Decode.list<ApiDevice>(ApiDevice.fromJson),
    );
  }

  /// `POST /api/v1/devices` — pairs a device to this account.
  ///
  /// Two different 409s, told apart here so the screen can say which:
  ///
  /// * the hardware is already paired, to this account or any other — the
  ///   identifier names a physical device and is unique globally;
  /// * this account already holds a device of that type, which Perseus permits
  ///   one of.
  ///
  /// Only the second is something the driver can act on.
  Future<Result<ApiDevice>> createDevice(CreateDeviceRequest request) async {
    final Result<ApiDevice> result = await _http.post<ApiDevice>(
      ApiEndpoints.devices,
      body: request.toJson(),
      decode: Decode.object<ApiDevice>(ApiDevice.fromJson),
    );

    if (result case Err<ApiDevice>(
      :final AppFailure failure,
    ) when failure is ServerFailure && failure.statusCode == 409) {
      return Err<ApiDevice>(
        DeviceConflictFailure(
          _conflictReason(failure.serverMessage),
          cause: failure,
        ),
      );
    }
    return result;
  }

  /// The message Perseus sends for a `(user_id, device_type)` conflict.
  ///
  /// Matching on the body text is a contract between the two repos, written
  /// down on both sides: `device_handler.go` picks these strings precisely so
  /// this can tell them apart. It is not machine-readable because
  /// `{"error": "..."}` is the shape every endpoint already returns, and
  /// adding a code field for one route would be a wider change than the
  /// problem deserves.
  static const String _typeConflictMessage = 'device type already paired';

  /// Anything unrecognised reads as the hardware conflict, which is what every
  /// 409 on this route meant before the second rule existed — so an older
  /// server keeps behaving exactly as it used to.
  static DeviceConflictReason _conflictReason(String? serverMessage) {
    return serverMessage != null &&
            serverMessage.toLowerCase().contains(_typeConflictMessage)
        ? DeviceConflictReason.typeAlreadyPaired
        : DeviceConflictReason.hardwareClaimed;
  }

  /// `DELETE /api/v1/devices/{deviceID}` — unpairs a device. 204 on success.
  Future<Result<void>> deleteDevice(String deviceId) {
    return _http.delete<void>(
      ApiEndpoints.device(deviceId),
      decode: Decode.nothing,
    );
  }
}

final Provider<DevicesApi> devicesApiProvider = Provider<DevicesApi>(
  (Ref ref) => DevicesApi(ref.watch(httpServiceProvider)),
  name: 'devicesApi',
);
