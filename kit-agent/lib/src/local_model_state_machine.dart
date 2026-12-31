import 'dart:async';

import 'local_model_state.dart';

/// 驱动本地模型状态机的事件（纯数据，和平台 / Flutter 解耦）。
sealed class LocalModelEvent {
  const LocalModelEvent();
}

/// 探测结果：设备是否支持（原因码）、模型文件是否已就绪、是否发热。
final class LocalSupportChecked extends LocalModelEvent {
  const LocalSupportChecked({
    required this.supported,
    this.reason,
    this.installed = false,
    this.thermalThrottled = false,
  });

  final bool supported;
  final String? reason;
  final bool installed;
  final bool thermalThrottled;
}

final class LocalDownloadStarted extends LocalModelEvent {
  const LocalDownloadStarted();
}

final class LocalDownloadProgressed extends LocalModelEvent {
  const LocalDownloadProgressed(this.progress);

  final double progress;
}

final class LocalDownloadFinished extends LocalModelEvent {
  const LocalDownloadFinished();
}

final class LocalDownloadCancelled extends LocalModelEvent {
  const LocalDownloadCancelled();
}

final class LocalDownloadFailed extends LocalModelEvent {
  const LocalDownloadFailed(this.message);

  final String message;
}

final class LocalDeleted extends LocalModelEvent {
  const LocalDeleted();
}

final class LocalThermalUpdated extends LocalModelEvent {
  const LocalThermalUpdated(this.throttled);

  final bool throttled;
}

/// 本地模型状态机：五态 + error，非法迁移一律忽略（保持原状态）。
///
/// 迁移表（见 docs/LOCAL_AI.md）：
/// - 探测：支持 + 已装 → ready（发热时 thermal）；支持 + 未装 → notDownloaded；
///   不支持 → deviceUnsupported(reason)。
/// - 下载：notDownloaded / error --start--> downloading(0)；
///   downloading --progress--> downloading(clamp 0..1)；--finish--> ready；
///   --cancel--> notDownloaded；--fail--> error(message)。
/// - 删除：任意态 → notDownloaded（设备不支持时保持 deviceUnsupported）。
/// - 发热：ready --hot--> thermal；thermal --cool--> ready；其余态不受影响
///   （下载不受热状态拦截；deviceUnsupported 不可恢复）。
class LocalModelStateMachine {
  LocalModelStateMachine({
    LocalModelState initial = const LocalModelNotDownloaded(),
  }) : _state = initial;

  final StreamController<LocalModelState> _changes =
      StreamController<LocalModelState>.broadcast();
  LocalModelState _state;
  bool _deviceSupported = true;
  String _unsupportedReason = 'unsupported';

  LocalModelState get state => _state;

  /// 状态变更流（广播；只在状态真的变化时发事件）。
  Stream<LocalModelState> get changes => _changes.stream;

  /// 应用一个事件，返回新状态；非法迁移忽略并返回原状态。
  LocalModelState apply(LocalModelEvent event) {
    final next = _reduce(_state, event);
    if (next == _state) return _state;
    final wasUnsupported = _state is LocalModelDeviceUnsupported;
    _state = next;
    if (event is LocalSupportChecked) {
      _deviceSupported = event.supported;
      if (!event.supported) _unsupportedReason = event.reason ?? 'unsupported';
    } else if (next is LocalModelDeviceUnsupported) {
      _deviceSupported = false;
    } else if (wasUnsupported && event is LocalDeleted) {
      _deviceSupported = true;
    }
    if (!_changes.isClosed) _changes.add(next);
    return next;
  }

  LocalModelState _reduce(LocalModelState current, LocalModelEvent event) {
    switch (event) {
      case LocalSupportChecked(
        :final supported,
        :final reason,
        :final installed,
        :final thermalThrottled,
      ):
        if (!supported) {
          return LocalModelDeviceUnsupported(reason ?? 'unsupported');
        }
        if (installed) {
          return thermalThrottled
              ? const LocalModelThermalThrottled()
              : const LocalModelReady();
        }
        return const LocalModelNotDownloaded();
      case LocalDownloadStarted():
        if (current is LocalModelNotDownloaded || current is LocalModelError) {
          return const LocalModelDownloading(0);
        }
        return current;
      case LocalDownloadProgressed(:final progress):
        if (current is LocalModelDownloading) {
          final clamped = progress.isNaN
              ? 0.0
              : progress.clamp(0.0, 1.0).toDouble();
          return LocalModelDownloading(clamped);
        }
        return current;
      case LocalDownloadFinished():
        if (current is LocalModelDownloading) return const LocalModelReady();
        return current;
      case LocalDownloadCancelled():
        if (current is LocalModelDownloading) {
          return const LocalModelNotDownloaded();
        }
        return current;
      case LocalDownloadFailed(:final message):
        if (current is LocalModelDownloading) return LocalModelError(message);
        return current;
      case LocalDeleted():
        return _deviceSupported
            ? const LocalModelNotDownloaded()
            : LocalModelDeviceUnsupported(_unsupportedReason);
      case LocalThermalUpdated(:final throttled):
        if (throttled) {
          return current is LocalModelReady
              ? const LocalModelThermalThrottled()
              : current;
        }
        return current is LocalModelThermalThrottled
            ? const LocalModelReady()
            : current;
    }
  }

  Future<void> dispose() async {
    await _changes.close();
  }
}
