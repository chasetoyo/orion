import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'channel_shared_documents.dart';
import 'document_picker.dart';
import 'file_selector_document_picker.dart';
import 'shared_documents.dart';

/// **The swap point.** Overridden in tests with a fake that hands back a file
/// without opening the platform's browser.
final Provider<DocumentPicker> documentPickerProvider =
    Provider<DocumentPicker>(
      (Ref ref) => const FileSelectorDocumentPicker(),
      name: 'documentPicker',
    );

/// **The swap point** for files other apps share to Orion.
final Provider<SharedDocuments> sharedDocumentsProvider =
    Provider<SharedDocuments>((Ref ref) {
      final ChannelSharedDocuments documents = ChannelSharedDocuments();
      ref.onDispose(documents.dispose);
      return documents;
    }, name: 'sharedDocuments');
