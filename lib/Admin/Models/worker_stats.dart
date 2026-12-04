import 'package:aral_project/Admin/Models/transactions_model.dart';

/// What one stock keeper has done so far (shown on the Staff page).
class WorkerStats {
  const WorkerStats({
    this.total = 0,
    this.inCount = 0,
    this.outCount = 0,
    this.lastActivity,
  });

  /// A worker with no transactions yet.
  static const WorkerStats none = WorkerStats();

  final int total;
  final int inCount;
  final int outCount;

  final DateTime? lastActivity;

  /// Groups [transactions] by the worker who made them, in ONE pass.
  /// Key = the worker's account id (`createdBy` on the transaction, which is
  /// the same id as the `users/<id>` record).
  ///
  /// Reversals are skipped
  static Map<String, WorkerStats> byWorker(
    Iterable<TransactionModel> transactions,
  ) {
    final counts = <String, List<int>>{}; // id -> [IN, OUT]
    final last = <String, DateTime>{};

    for (final tx in transactions) {
      final id = tx.stockKeeperId;
      if (id.isEmpty || tx.isReversal) continue;

      final c = counts.putIfAbsent(id, () => [0, 0]);
      final direction = tx.direction.toUpperCase();
      if (direction == 'IN') c[0]++;
      if (direction == 'OUT') c[1]++;

      final newest = last[id];
      if (newest == null || tx.timestamp.isAfter(newest)) {
        last[id] = tx.timestamp;
      }
    }

    return {
      for (final e in counts.entries)
        e.key: WorkerStats(
          total: e.value[0] + e.value[1],
          inCount: e.value[0],
          outCount: e.value[1],
          lastActivity: last[e.key],
        ),
    };
  }
}
