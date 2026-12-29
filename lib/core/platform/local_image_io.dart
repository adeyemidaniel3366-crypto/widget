import 'dart:io';

import 'package:material_ui/material_ui.dart';

Widget buildLocalImage(String path, {required Widget fallback}) {
  final file = File(path);
  return Image.file(
    file,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback,
  );
}
