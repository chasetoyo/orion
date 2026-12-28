import 'dart:async';

import 'package:flutter/services.dart';

import '../../core/result/app_failure.dart';
import '../../core/result/result.dart';
import 'document_picker.dart';
import 'shared_documents.dart';

/// [SharedDocuments] over the app's own native code:
/// `SharedDocumentsPlugin.swift` on iOS, `SharedDocuments.kt` on Android.
class ChannelSharedDocuments implements SharedDocuments {
  ChannelSharedDocuments() {
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'arrived') _arrivals.add(null);
    });
  }

  static const MethodChannel _channel = MethodChannel('orion/shared_documents');

  final StreamController<void> _arrivals = StreamController<void>.broadcast();

  @override
  Stream<void> get arrivals => _arrivals.stream;

  @override
  Future<Result<PickedDocument?>> take({required int maxBytes}) async {
    try {
      final Map<String, Object?>? file = await _channel
          .invokeMapMethod<String, Object?>('take', maxBytes);
      if (file == null) return const Ok<PickedDocument?>(null);
      return Ok<PickedDocument?>(
        PickedDocument(
          name: file['name']! as String,
          bytes: file['bytes']! as Uint8List,
        ),
      );
    } on MissingPluginException {
      // No native side, as in tests: nothing can have been shared.
      return const Ok<PickedDocument?>(null);
    } catch (error, stackTrace) {
      return Err<PickedDocument?>(
        SessionImportFailure(
          error is PlatformException && error.code == 'too_large'
              ? SessionImportFailureReason.tooLarge
              : SessionImportFailureReason.unopenable,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    unawaited(_arrivals.close());
  }
}
