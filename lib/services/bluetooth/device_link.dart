/// Where a device's Bluetooth link stands, from this app's point of view.
///
/// Only three states, and none of them means "in range". A device the app has
/// never connected to in this session is [disconnected] even if it is sitting
/// on the passenger seat, because that is the honest answer to "can I talk to
/// it right now".
enum DeviceLinkState {
  disconnected,
  connecting,
  connected;

  bool get isConnected => this == DeviceLinkState.connected;
}
