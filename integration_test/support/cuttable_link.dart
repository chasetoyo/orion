import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:orion/services/api/api_endpoints.dart';

/// What the connection between the phone and Perseus is doing.
enum LinkState {
  up,

  /// Nothing gets through.
  down,

  /// Goes [down] part way through sending the next recording.
  dropsMidUpload,

  /// Goes [down] once Perseus has stored the next recording, before the phone
  /// hears so. The phone can't tell this from an upload that never arrived.
  losesTheReply,
}

/// Stands between the app and Perseus, and can be cut at an exact moment.
///
/// Switching the device's own network off would be closer to the real thing,
/// but where in an upload that lands is luck.
class CuttableLink {
  CuttableLink._(this._server, this._target);

  /// How much of a recording gets out before [LinkState.dropsMidUpload] cuts.
  static const int _sentBeforeDrop = 4096;

  static const String _upload = 'POST ${ApiEndpoints.sessionBackfill} ';

  final ServerSocket _server;
  final Uri _target;
  final Set<Socket> _open = <Socket>{};

  /// Uploads that were started and cut.
  int cutUploads = 0;

  LinkState _state = LinkState.up;

  static Future<CuttableLink> to(String target) async {
    final ServerSocket server = await ServerSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    final CuttableLink link = CuttableLink._(server, Uri.parse(target));
    server.listen((Socket phone) => unawaited(link._carry(phone)));
    return link;
  }

  String get url => 'http://127.0.0.1:${_server.port}';

  LinkState get state => _state;

  set state(LinkState next) {
    _state = next;
    if (next == LinkState.down) _cutAll();
  }

  Future<void> close() async {
    _cutAll();
    await _server.close();
  }

  void _cutAll() {
    for (final Socket socket in _open.toList()) {
      socket.destroy();
    }
    _open.clear();
  }

  void _cutUpload() {
    cutUploads++;
    state = LinkState.down;
  }

  Future<void> _carry(Socket phone) async {
    if (_state == LinkState.down) {
      phone.destroy();
      return;
    }
    final Socket perseus;
    try {
      perseus = await Socket.connect(_target.host, _target.port);
    } on SocketException {
      phone.destroy();
      return;
    }
    _open
      ..add(phone)
      ..add(perseus);

    void end() {
      phone.destroy();
      perseus.destroy();
      _open
        ..remove(phone)
        ..remove(perseus);
    }

    // Bytes of the recording sent on this connection, or null when it isn't
    // carrying one.
    int? sent;

    phone.listen(
      (List<int> bytes) {
        if (latin1.decode(bytes).contains(_upload)) sent = 0;
        final int? before = sent;
        if (before != null && _state == LinkState.dropsMidUpload) {
          final int left = _sentBeforeDrop - before;
          perseus.add(bytes.sublist(0, math.min(left, bytes.length)));
          sent = before + bytes.length;
          if (bytes.length >= left) {
            unawaited(perseus.flush().whenComplete(_cutUpload));
          }
          return;
        }
        perseus.add(bytes);
      },
      onError: (Object _) => end(),
      onDone: end,
    );
    perseus.listen(
      (List<int> bytes) {
        if (sent != null && _state == LinkState.losesTheReply) {
          _cutUpload();
          return;
        }
        sent = null;
        phone.add(bytes);
      },
      onError: (Object _) => end(),
      onDone: end,
    );
    // A write to a socket the other end has closed fails here, not above.
    unawaited(phone.done.catchError((Object _) => end()));
    unawaited(perseus.done.catchError((Object _) => end()));
  }
}
