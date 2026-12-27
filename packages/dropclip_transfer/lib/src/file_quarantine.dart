import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

/// Applies OS-native untrusted-download provenance metadata to received files
/// (`com.apple.quarantine` extended attribute on macOS, NTFS `Zone.Identifier`
/// Mark-of-the-Web Alternate Data Stream on Windows) so Gatekeeper /
/// SmartScreen inspect downloaded executables before launch.
///
/// Best-effort: filesystems lacking extended attributes or ADS (e.g. FAT32 /
/// exFAT USB drives) never fail a verified file transfer.
Future<void> markReceivedFileUntrusted(
  File file, {
  bool? isMacOS,
  bool? isWindows,
  DateTime? timestamp,
  File Function(File target)? windowsZoneStreamForTest,
}) async {
  final mac = isMacOS ?? Platform.isMacOS;
  final win = isWindows ?? Platform.isWindows;
  final ts = timestamp ?? DateTime.now();

  if (mac) {
    try {
      final secsHex =
          (ts.millisecondsSinceEpoch ~/ 1000).toRadixString(16).padLeft(8, '0');
      setMacQuarantineXattr(file.path, '0081;$secsHex;DropClip;');
    } on Object {
      // Ignore filesystems without xattr support.
    }
  }

  if (win) {
    try {
      final ads = windowsZoneStreamForTest != null
          ? windowsZoneStreamForTest(file)
          : File('${file.path}:Zone.Identifier');
      await ads.writeAsString('[ZoneTransfer]\r\nZoneId=3\r\n', flush: true);
    } on Object {
      // Ignore non-NTFS volumes (FAT32 / exFAT) where ADS is unsupported.
    }
  }
}

typedef _MallocNative = Pointer<Uint8> Function(IntPtr size);
typedef _MallocDart = Pointer<Uint8> Function(int size);
typedef _FreeNative = Void Function(Pointer<Uint8> ptr);
typedef _FreeDart = void Function(Pointer<Uint8> ptr);
typedef _SetxattrNative = Int32 Function(
  Pointer<Uint8> path,
  Pointer<Uint8> name,
  Pointer<Uint8> value,
  IntPtr size,
  Uint32 position,
  Int32 options,
);
typedef _SetxattrDart = int Function(
  Pointer<Uint8> path,
  Pointer<Uint8> name,
  Pointer<Uint8> value,
  int size,
  int position,
  int options,
);
typedef _GetxattrNative = IntPtr Function(
  Pointer<Uint8> path,
  Pointer<Uint8> name,
  Pointer<Uint8> value,
  IntPtr size,
  Uint32 position,
  Int32 options,
);
typedef _GetxattrDart = int Function(
  Pointer<Uint8> path,
  Pointer<Uint8> name,
  Pointer<Uint8> value,
  int size,
  int position,
  int options,
);

const String _kQuarantineAttr = 'com.apple.quarantine';

Pointer<Uint8> _allocCString(_MallocDart alloc, String s) {
  final bytes = utf8.encode(s);
  final ptr = alloc(bytes.length + 1);
  ptr.asTypedList(bytes.length + 1)
    ..setAll(0, bytes)
    ..[bytes.length] = 0;
  return ptr;
}

/// Writes `com.apple.quarantine` on macOS via `libc` `setxattr`.
void setMacQuarantineXattr(String path, String value) {
  final libc = DynamicLibrary.process();
  final alloc = libc.lookupFunction<_MallocNative, _MallocDart>('malloc');
  final release = libc.lookupFunction<_FreeNative, _FreeDart>('free');
  final setxattr =
      libc.lookupFunction<_SetxattrNative, _SetxattrDart>('setxattr');
  final valBytes = utf8.encode(value);
  final pPath = _allocCString(alloc, path);
  final pName = _allocCString(alloc, _kQuarantineAttr);
  final pVal = alloc(valBytes.isEmpty ? 1 : valBytes.length);
  try {
    if (valBytes.isNotEmpty) {
      pVal.asTypedList(valBytes.length).setAll(0, valBytes);
    }
    final rc = setxattr(pPath, pName, pVal, valBytes.length, 0, 0);
    if (rc != 0) throw FileSystemException('setxattr failed ($rc)', path);
  } finally {
    release(pVal);
    release(pName);
    release(pPath);
  }
}

/// Reads `com.apple.quarantine` on macOS via `libc` `getxattr` (null if unset).
String? readMacQuarantineXattr(String path) {
  final libc = DynamicLibrary.process();
  final alloc = libc.lookupFunction<_MallocNative, _MallocDart>('malloc');
  final release = libc.lookupFunction<_FreeNative, _FreeDart>('free');
  final getxattr =
      libc.lookupFunction<_GetxattrNative, _GetxattrDart>('getxattr');
  final pPath = _allocCString(alloc, path);
  final pName = _allocCString(alloc, _kQuarantineAttr);
  try {
    final len = getxattr(pPath, pName, nullptr, 0, 0, 0);
    if (len < 0) return null;
    if (len == 0) return '';
    final buf = alloc(len);
    try {
      final got = getxattr(pPath, pName, buf, len, 0, 0);
      if (got < 0) return null;
      return utf8.decode(buf.asTypedList(got));
    } finally {
      release(buf);
    }
  } finally {
    release(pName);
    release(pPath);
  }
}
