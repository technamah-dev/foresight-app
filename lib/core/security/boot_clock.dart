import 'dart:ffi';
import 'dart:io' show Platform;

/// Time since the device started, deep sleep included, or null where it
/// cannot be read.
///
/// Unlike the wall clock, nobody can set it: anyone holding an unlocked
/// phone can move the date back to hide how long the app was in the
/// background. A restart ends the process, so readings are only ever compared
/// within one run.
Duration? readBootClock([String? operatingSystem]) {
  final clockId = bootClockId(operatingSystem ?? Platform.operatingSystem);
  return clockId == null ? null : readClock(clockId);
}

/// The clock_gettime id of the boot clock on [operatingSystem] (as
/// `Platform.operatingSystem` names it), or null where none is known.
int? bootClockId(String operatingSystem) => switch (operatingSystem) {
  // CLOCK_BOOTTIME.
  'android' || 'linux' => 7,
  // CLOCK_MONOTONIC, which keeps counting while Apple devices sleep.
  'ios' || 'macos' => 6,
  _ => null,
};

/// Reads [clockId] with clock_gettime, or returns null if the call fails.
Duration? readClock(int clockId) => _LibC.instance?.read(clockId);

final class _Timespec extends Struct {
  @Long()
  external int seconds;

  @Long()
  external int nanoseconds;
}

typedef _ClockGettimeC = Int Function(Int clockId, Pointer<_Timespec> time);
typedef _ClockGettime = int Function(int clockId, Pointer<_Timespec> time);
typedef _MallocC = Pointer<Void> Function(Size size);
typedef _Malloc = Pointer<Void> Function(int size);
typedef _FreeC = Void Function(Pointer<Void> memory);
typedef _Free = void Function(Pointer<Void> memory);

/// The three C library calls the clock needs, without a package.
final class _LibC {
  _LibC(DynamicLibrary library)
    : _clockGettime = library.lookupFunction<_ClockGettimeC, _ClockGettime>(
        'clock_gettime',
        isLeaf: true,
      ),
      _malloc = library.lookupFunction<_MallocC, _Malloc>(
        'malloc',
        isLeaf: true,
      ),
      _free = library.lookupFunction<_FreeC, _Free>('free', isLeaf: true);

  /// Null if the C library cannot be opened, which no supported platform does.
  static final _LibC? instance = _open();

  static const _nanosecondsPerMicrosecond = 1000;

  static _LibC? _open() {
    try {
      return _LibC(DynamicLibrary.process());
    } on Object {
      return null;
    }
  }

  final _ClockGettime _clockGettime;
  final _Malloc _malloc;
  final _Free _free;

  Duration? read(int clockId) {
    final time = _malloc(sizeOf<_Timespec>()).cast<_Timespec>();
    if (time == nullptr) return null;
    try {
      if (_clockGettime(clockId, time) != 0) return null;
      return Duration(
        microseconds:
            time.ref.seconds * Duration.microsecondsPerSecond +
            time.ref.nanoseconds ~/ _nanosecondsPerMicrosecond,
      );
    } finally {
      _free(time.cast());
    }
  }
}
