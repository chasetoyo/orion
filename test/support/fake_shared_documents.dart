import 'dart:async';

import 'package:orion/core/result/result.dart';
import 'package:orion/services/files/document_picker.dart';
import 'package:orion/services/files/shared_documents.dart';

/// A [SharedDocuments] that holds whatever [share] was last given.
class FakeSharedDocuments implements SharedDocuments {
  final StreamController<void> _arrivals = StreamController<void>.broadcast();
  Result<PickedDocument?> waiting = const Ok<PickedDocument?>(null);

  void share(Result<PickedDocument?> document) {
    waiting = document;
    _arrivals.add(null);
  }

  @override
  Stream<void> get arrivals => _arrivals.stream;

  @override
  Future<Result<PickedDocument?>> take({required int maxBytes}) async {
    final Result<PickedDocument?> taken = waiting;
    waiting = const Ok<PickedDocument?>(null);
    return taken;
  }
}
