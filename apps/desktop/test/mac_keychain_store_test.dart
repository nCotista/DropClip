import 'package:dropclip_desktop/src/node/os_key_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dropclip/keychain_test');
  late Map<String, Uint8List> memory;
  late List<MethodCall> calls;

  setUp(() {
    memory = <String, Uint8List>{};
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final args = (call.arguments as Map<Object?, Object?>?) ?? const {};
      final key = args['key'] as String? ?? '';
      if (key.isEmpty) {
        throw PlatformException(code: 'BAD_ARGS', message: 'empty key');
      }
      switch (call.method) {
        case 'read':
          return memory[key];
        case 'write':
          memory[key] = Uint8List.fromList(args['value']! as Uint8List);
          return null;
        case 'delete':
          memory.remove(key);
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('round-trips binary secrets over native channel without CLI processes',
      () async {
    const store = MacKeychainKeyStore(channel);
    final secret = Uint8List.fromList([0, 1, 127, 128, 255, 42]);

    expect(await store.read('dropclip.identity.p256'), isNull);
    await store.write('dropclip.identity.p256', secret);
    expect(await store.read('dropclip.identity.p256'), secret);
    expect(calls.map((c) => c.method), ['read', 'write', 'read']);
  });

  test('overwrites existing key and deletes idempotently', () async {
    const store = MacKeychainKeyStore(channel);
    await store.write('k', Uint8List.fromList([1, 2]));
    await store.write('k', Uint8List.fromList([9, 8, 7]));
    expect(await store.read('k'), Uint8List.fromList([9, 8, 7]));

    await store.delete('k');
    expect(await store.read('k'), isNull);
    await expectLater(store.delete('k'), completes);
  });

  test('propagates native channel errors cleanly', () async {
    const store = MacKeychainKeyStore(channel);
    await expectLater(store.read(''), throwsA(isA<PlatformException>()));
    await expectLater(
      store.write('', Uint8List(0)),
      throwsA(isA<PlatformException>()),
    );
  });
}
