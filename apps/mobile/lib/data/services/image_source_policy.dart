import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

/// `ImageSource.camera` on Flutter Web relies on the HTML `<input capture>`
/// attribute, which is built for mobile browsers — on desktop Chrome/Edge/
/// Firefox the picker dialog can open and then silently never resolve after
/// a file is chosen. The gallery/file-picker source uses a plain `<input
/// type=file>` instead, which is reliable everywhere. Real devices (the
/// actual target platform for this app) get the real camera as intended.
ImageSource scanImageSource() =>
    kIsWeb ? ImageSource.gallery : ImageSource.camera;
