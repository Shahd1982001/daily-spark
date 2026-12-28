import 'package:daily_spark/data/cloud/cloud_habit_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

void main() {
  late MockAuth auth;
  late MockUser user;
  late FakeFirebaseFirestore db;
  late CloudHabitRepository repo;
  final snapshot = {
    'habits': <Object>[],
    'log': <String, Object>{},
    'amounts': <String, Object>{},
  };

  setUp(() {
    auth = MockAuth();
    user = MockUser();
    db = FakeFirebaseFirestore();
    when(() => auth.currentUser).thenReturn(user);
    when(() => user.uid).thenReturn('alice');
    when(() => user.isAnonymous).thenReturn(false);
    repo = CloudHabitRepository(auth: auth, firestore: db);
  });

  test('unsigned and anonymous access is refused', () async {
    when(() => auth.currentUser).thenReturn(null);
    await expectLater(repo.read(), throwsStateError);
    when(() => auth.currentUser).thenReturn(user);
    when(() => user.isAnonymous).thenReturn(true);
    await expectLater(repo.read(), throwsStateError);
  });
  test('creates and reads account-specific snapshot', () async {
    expect(await repo.write(snapshot, expectedVersion: 0), 1);
    final saved = await repo.read();
    expect(saved?.version, 1);
    expect(saved?.payload['habits'], isEmpty);
    expect(
      (await db.doc('users/alice/habit_data/snapshot').get()).exists,
      isTrue,
    );
    when(() => user.uid).thenReturn('bob');
    expect(await repo.read(), isNull);
  });
  test('stale version cannot overwrite newer data', () async {
    await repo.write(snapshot, expectedVersion: 0);
    await expectLater(
      repo.write(snapshot, expectedVersion: 0),
      throwsA(isA<CloudSnapshotConflict>()),
    );
    expect(await repo.write(snapshot, expectedVersion: 1), 2);
    expect((await repo.read())?.version, 2);
  });
  test('invalid and oversized data are rejected', () async {
    await expectLater(repo.write({}, expectedVersion: 0), throwsArgumentError);
    await expectLater(
      repo.write(snapshot, expectedVersion: -1),
      throwsArgumentError,
    );
    await expectLater(
      repo.write({
        'habits': <Object>[],
        'extra': 'x' * (701 * 1024),
      }, expectedVersion: 0),
      throwsStateError,
    );
  });
}
