import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Chuẩn hóa ảnh được chọn thành JPEG để API nhận đúng MIME image/jpeg.
class ImageConversionService {
  const ImageConversionService();

  Future<File> toJpeg(File source) async {
    final targetPath =
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'locket_${DateTime.now().microsecondsSinceEpoch}.jpg';

    final converted = await FlutterImageCompress.compressAndGetFile(
      source.absolute.path,
      targetPath,
      minWidth: 1440,
      minHeight: 1440,
      quality: 85,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
    );

    if (converted == null) {
      throw const FormatException('Không thể chuyển ảnh sang JPG.');
    }

    final output = File(converted.path);
    if (!await output.exists() || await output.length() == 0) {
      throw const FormatException('Ảnh JPG sau chuyển đổi không hợp lệ.');
    }

    return output;
  }
}
