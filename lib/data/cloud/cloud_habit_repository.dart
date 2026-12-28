import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CloudHabitRepository {
  CloudHabitRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    String? expectedUid,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _expectedUid = expectedUid;
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final String? _expectedUid;
  DocumentReference<Map<String, dynamic>> _document() {
    final user = _auth.currentUser;
    if (user == null ||
        user.isAnonymous ||
        (_expectedUid != null && user.uid != _expectedUid)) {
      throw StateError('A signed-in account is required.');
    }
    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('habit_data')
        .doc('snapshot');
  }

  Future<CloudSnapshot?> read() async {
    final doc = await _document().get(const GetOptions(source: Source.server));
    final data = doc.data();
    if (data == null) return null;
    final version = data['version'];
    final payload = data['payload'];
    if (version is! int ||
        version < 1 ||
        payload is! Map ||
        payload['habits'] is! List) {
      throw const FormatException('Invalid cloud habit data.');
    }
    return CloudSnapshot(version, Map<String, dynamic>.from(payload));
  }

  Future<int> write(
    Map<String, dynamic> payload, {
    required int expectedVersion,
  }) async {
    if (expectedVersion < 0 || payload['habits'] is! List)
      throw ArgumentError('Invalid snapshot or version.');
    if (utf8.encode(jsonEncode(payload)).length > 700 * 1024)
      throw StateError('Habit history is too large for one snapshot.');
    final doc = _document();
    return _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(doc);
      final data = existing.data();
      final current = data == null ? 0 : data['version'];
      if (current is! int || current < 0 || current != expectedVersion)
        throw const CloudSnapshotConflict();
      final next = current + 1;
      transaction.set(doc, {
        'version': next,
        'payload': payload,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return next;
    });
  }
}

class CloudSnapshot {
  const CloudSnapshot(this.version, this.payload);
  final int version;
  final Map<String, dynamic> payload;
}

class CloudSnapshotConflict implements Exception {
  const CloudSnapshotConflict();
  @override
  String toString() => 'The habit data changed on another device.';
}
