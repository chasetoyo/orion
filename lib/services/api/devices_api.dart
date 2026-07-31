import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  /// A 409 comes back when the hardware is already paired, to this account or
  /// any other: the identifier names a physical device, so it is unique
  /// globally rather than per user.
  Future<Result<ApiDevice>> createDevice(CreateDeviceRequest request) {
    return _http.post<ApiDevice>(
      ApiEndpoints.devices,
      body: request.toJson(),
      decode: Decode.object<ApiDevice>(ApiDevice.fromJson),
    );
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
