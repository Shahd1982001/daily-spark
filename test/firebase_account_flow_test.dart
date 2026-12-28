import 'package:daily_spark/data/cloud/firebase_account_service.dart';
import 'package:daily_spark/state/auth_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAccountService extends Mock implements FirebaseAccountService {}

class MockUserCredential extends Mock implements UserCredential {}

class MockUser extends Mock implements User {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockAccountService service;
  late MockUser user;
  late MockUserCredential credential;
  late ProviderContainer c;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'ds_auth_pass': 'legacy'});
    service = MockAccountService();
    user = MockUser();
    credential = MockUserCredential();
    when(() => service.currentUser).thenReturn(null);
    when(() => user.uid).thenReturn('account-1');
    when(() => user.email).thenReturn('person@example.test');
    when(() => user.displayName).thenReturn('Name');
    when(() => user.isAnonymous).thenReturn(false);
    when(() => credential.user).thenReturn(user);
    when(
      () => service.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => credential);
    when(() => service.signOut()).thenAnswer((_) async {});
    c = ProviderContainer(
      overrides: [
        firebaseAccountsEnabledProvider.overrideWithValue(true),
        firebaseAccountServiceProvider.overrideWithValue(service),
      ],
    );
    c.read(authProvider);
    await Future<void>.delayed(const Duration(milliseconds: 30));
  });
  tearDown(() => c.dispose());
  test('firebase login authenticates and never stores password', () async {
    final error = await c
        .read(authProvider.notifier)
        .signIn(email: 'person@example.test', password: 'pass1234');
    expect(error, isNull);
    expect(c.read(authProvider).uid, 'account-1');
    expect(
      (await SharedPreferences.getInstance()).containsKey('ds_auth_pass'),
      false,
    );
    verify(
      () => service.signIn(email: 'person@example.test', password: 'pass1234'),
    ).called(1);
  });
  test('failed authentication does not enter account', () async {
    when(
      () => service.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenThrow(FirebaseAuthException(code: 'invalid-credential'));
    expect(
      await c
          .read(authProvider.notifier)
          .signIn(email: 'person@example.test', password: 'wrong'),
      isNotNull,
    );
    expect(c.read(authProvider).mode, AuthMode.none);
  });
  test('guest signs out Firebase before starting guest session', () async {
    await c.read(authProvider.notifier).signInAsGuest();
    expect(c.read(authProvider).mode, AuthMode.guest);
    verify(() => service.signOut()).called(1);
  });
}
