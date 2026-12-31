import 'session_record.dart';

abstract interface class HistoryRepository {
  /// Newest first.
  Future<List<SessionRecord>> all();
  Future<void> add(SessionRecord record);
  Future<void> delete(int id);
}
