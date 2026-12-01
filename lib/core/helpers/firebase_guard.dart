import 'dart:async';

import '../../app/constants/app_constants.dart';
import '../errors/error_mapper.dart';
import 'app_logger.dart';

/// Runs a Firebase operation with a timeout and converts any failure into a
/// friendly `AppException`. Used by every Firebase service.
Future<T> guardFirebase<T>(
  String tag,
  Future<T> Function() operation, {
  Duration timeout = AppConstants.networkTimeout,
}) async {
  try {
    return await operation().timeout(timeout);
  } catch (e, st) {
    final mapped = ErrorMapper.map(e);
    AppLogger.error(tag, 'Operation failed (${mapped.code})', error: e, stackTrace: st);
    throw mapped;
  }
}
