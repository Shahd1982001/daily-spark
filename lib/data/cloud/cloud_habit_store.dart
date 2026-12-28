import '../local/habit_store.dart';
import 'cloud_habit_repository.dart';

class CloudHabitStore implements HabitStore {
  CloudHabitStore(this._cloud);
  final CloudHabitRepository _cloud;
  int? _version;
  @override
  Future<Map<String, dynamic>?> read() async {
    final snapshot = await _cloud.read();
    _version = snapshot?.version ?? 0;
    return snapshot?.payload;
  }

  @override
  Future<void> write(Map<String, dynamic> data) async {
    final version = _version;
    if (version == null) throw StateError('Cloud data must be loaded first.');
    _version = await _cloud.write(data, expectedVersion: version);
  }

  @override
  Future<void> clear() async =>
      throw UnsupportedError('Cloud deletion is not supported.');
}
