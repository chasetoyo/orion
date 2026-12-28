import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'document_picker.dart';
import 'file_selector_document_picker.dart';

/// **The swap point.** Overridden in tests with a fake that hands back a file
/// without opening the platform's browser.
final Provider<DocumentPicker> documentPickerProvider =
    Provider<DocumentPicker>(
      (Ref ref) => const FileSelectorDocumentPicker(),
      name: 'documentPicker',
    );
