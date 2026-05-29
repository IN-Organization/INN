import 'package:app/models/plan_models.dart';

/// Client-side mirror of backend plan hosting rules (see `planHosting.util.ts`).
/// Prefer [PlanService.getHostingStatus] when possible — it includes unpaid / non-listed plans.
class PlanHostingRules {
  PlanHostingRules._();

  static DateTime? _activityEndUtc(PlanActivity a) {
    final raw = a.scheduledEnd ?? a.scheduledStart;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  static DateTime? _maxActivityEndUtc(HostedPlan plan) {
    DateTime? max_;
    for (final a in plan.template.activities) {
      final t = _activityEndUtc(a);
      if (t != null && (max_ == null || t.isAfter(max_))) max_ = t;
    }
    return max_;
  }

  static bool _planScheduledDatePassed(HostedPlan plan, DateTime nowUtc) {
    final raw = plan.scheduledDate;
    if (raw == null || raw.isEmpty) return false;
    final d = DateTime.tryParse(raw);
    if (d == null) return false;
    final day = DateTime.utc(d.year, d.month, d.day);
    final today = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
    return day.isBefore(today);
  }

  static DateTime? _lastActivityAtUtc(HostedPlan plan) {
    final raw = plan.lastActivityAt;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  /// `completed` / `cancelled`, or published but past last activity instant / plan date.
  static bool isHostedPlanFinished(HostedPlan plan, {DateTime? now}) {
    final n = now?.toUtc() ?? DateTime.now().toUtc();
    final st = plan.status.toLowerCase();
    if (st == 'completed' || st == 'cancelled') return true;
    if (st != 'published') return true;

    // Summary list responses omit nested activities; use lastActivityAt from API.
    final maxEnd = _maxActivityEndUtc(plan) ?? _lastActivityAtUtc(plan);
    if (maxEnd != null && !maxEnd.isAfter(n)) return true;
    if (maxEnd == null && _planScheduledDatePassed(plan, n)) return true;
    return false;
  }

  /// My Plans only lists hosts with recorded payment; match that when inferring from the list.
  static bool listShowsActiveBlockingHost(Iterable<HostedPlan> plans) {
    for (final p in plans) {
      final paid = p.hostPaidAmount != null && p.hostPaidAmount! > 0;
      if (paid &&
          p.status.toLowerCase() == 'published' &&
          !isHostedPlanFinished(p)) {
        return true;
      }
    }
    return false;
  }
}
