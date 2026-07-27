import 'package:raceline/services/links/link_service.dart';

/// Records what was asked to open instead of reaching a platform channel.
class FakeLinkService implements LinkService {
  FakeLinkService({this.succeeds = true});

  /// What [open] returns. Set to false to exercise the "couldn't open"
  /// path.
  final bool succeeds;

  final List<Uri> opened = <Uri>[];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return succeeds;
  }
}
