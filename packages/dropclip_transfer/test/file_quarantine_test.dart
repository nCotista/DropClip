import 'dart:io';

import 'package:dropclip_transfer/dropclip_transfer.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dc_quarantine_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true).catchError((Object _) => tempDir);
  });

  test('writes Zone.Identifier Mark-of-the-Web payload on Windows path',
      () async {
    final target = File('${tempDir.path}/setup.exe')
      ..writeAsBytesSync([1, 2, 3]);
    final fakeAds = File('${tempDir.path}/setup.exe.zone_ads');

    await markReceivedFileUntrusted(
      target,
      isMacOS: false,
      isWindows: true,
      windowsZoneStreamForTest: (_) => fakeAds,
    );

    expect(await fakeAds.exists(), isTrue);
    expect(await fakeAds.readAsString(), '[ZoneTransfer]\r\nZoneId=3\r\n');
  });

  test('is a safe no-op on mobile/other platforms', () async {
    final target = File('${tempDir.path}/note.txt')..writeAsStringSync('hi');
    await markReceivedFileUntrusted(target, isMacOS: false, isWindows: false);
    expect(await target.readAsString(), 'hi');
  });

  test('swallows unsupported-filesystem errors without failing transfer',
      () async {
    final missing = File('${tempDir.path}/nonexistent_dir/missing.bin');
    await expectLater(
      markReceivedFileUntrusted(
        missing,
        isMacOS: Platform.isMacOS,
        isWindows: true,
        windowsZoneStreamForTest: (_) =>
            File('${tempDir.path}/no_such_parent/ads'),
      ),
      completes,
    );
  });

  test('sets com.apple.quarantine xattr on macOS downloads', () async {
    if (!Platform.isMacOS) return;
    final target = File('${tempDir.path}/DropClip.dmg')
      ..writeAsBytesSync([0xca, 0xfe]);
    final ts = DateTime.fromMillisecondsSinceEpoch(0x67000000 * 1000);

    await markReceivedFileUntrusted(
      target,
      isMacOS: true,
      isWindows: false,
      timestamp: ts,
    );

    final attr = readMacQuarantineXattr(target.path);
    expect(attr, '0081;67000000;DropClip;');
  });
}
