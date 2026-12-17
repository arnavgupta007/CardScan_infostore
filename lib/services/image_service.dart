import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

/// Describes a permission or picker issue without throwing into the UI.
enum ImagePickIssue {
  permissionDenied,
  permissionPermanentlyDenied,
  failed,
}

/// Result of requesting an image from the camera or gallery.
///
/// A result with neither a file nor an issue means the user cancelled.
class ImagePickResult {
  const ImagePickResult._({this.file, this.issue});

  const ImagePickResult.success(XFile file) : this._(file: file);

  const ImagePickResult.cancelled() : this._();

  const ImagePickResult.failure(ImagePickIssue issue) : this._(issue: issue);

  final XFile? file;
  final ImagePickIssue? issue;
}

/// Captures card photos or selects an existing image from the photo picker.
class ImageService {
  ImageService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Opens the rear camera after requesting camera permission if needed.
  Future<ImagePickResult> takePhoto() async {
    try {
      var permission = await Permission.camera.status;
      if (!permission.isGranted) {
        permission = await Permission.camera.request();
      }

      if (!permission.isGranted) {
        return ImagePickResult.failure(
          permission.isPermanentlyDenied
              ? ImagePickIssue.permissionPermanentlyDenied
              : ImagePickIssue.permissionDenied,
        );
      }

      final file = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1800,
        imageQuality: 90,
      );

      return file == null
          ? const ImagePickResult.cancelled()
          : ImagePickResult.success(file);
    } catch (_) {
      return const ImagePickResult.failure(ImagePickIssue.failed);
    }
  }

  /// Opens the platform photo picker. It grants access to the selected image,
  /// so the app does not request broad photo-library access.
  Future<ImagePickResult> chooseFromGallery() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        imageQuality: 90,
      );

      return file == null
          ? const ImagePickResult.cancelled()
          : ImagePickResult.success(file);
    } catch (_) {
      return const ImagePickResult.failure(ImagePickIssue.failed);
    }
  }
}
