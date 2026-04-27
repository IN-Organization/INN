import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/plan_vendor_row.dart';

/// Detail for a row from [InnApiService.listPublicActivities].
class PublicActivityDetailScreen extends StatefulWidget {
  final AppUser user;
  final Map<String, dynamic> listing;

  const PublicActivityDetailScreen({
    super.key,
    required this.user,
    required this.listing,
  });

  @override
  State<PublicActivityDetailScreen> createState() =>
      _PublicActivityDetailScreenState();
}

class _PublicActivityDetailScreenState extends State<PublicActivityDetailScreen> {
  final InnApiService _api = InnApiService();
  bool _submitting = false;

  String _str(List<String> keys) {
    final m = widget.listing;
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  DateTime? _parseDt(List<String> keys) {
    final s = _str(keys);
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  String get _listingId => _str(['id']);

  String get _vendorId => _str(['vendorId', 'vendor_id']);

  String get _hostUserId => _str(['hostUserId', 'host_user_id']);

  Future<void> _requestJoin() async {
    final id = _listingId;
    if (id.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await _api.createPublicActivityJoinRequest(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Request sent. The host will review it.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final title = _str(['title']);
    final start = _parseDt(['scheduledStart', 'scheduled_start']);
    final end = _parseDt(['scheduledEnd', 'scheduled_end']);
    final fmt = DateFormat('EEE, MMM d · h:mm a');
    String timeLine = '';
    if (start != null) {
      timeLine = fmt.format(start.toLocal());
      if (end != null) {
        timeLine += ' – ${DateFormat('h:mm a').format(end.toLocal())}';
      }
    }
    final isHost = _hostUserId.isNotEmpty
        ? widget.user.uid == _hostUserId
        : widget.user.uid == _vendorId;

    final tcMain = isDark ? const Color(0xFFE8EAED) : const Color(0xFF141414);
    final tcSub = isDark ? const Color(0xFF9AA0A6) : const Color(0xFF666666);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Public activity'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          PlanVendorRow(
            vendorId: _vendorId,
            isDark: isDark,
            textColor: tcMain,
            sub: tcSub,
            activityScheduleLine: timeLine.isNotEmpty ? timeLine : null,
          ),
          const SizedBox(height: 24),
          Text(
            title.isNotEmpty ? title : 'Activity',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 28),
          if (isHost)
            Text(
              'This is your public listing.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            )
          else
            FilledButton(
              onPressed: _submitting
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      _requestJoin();
                    },
              style: FilledButton.styleFrom(
                backgroundColor: innGreen,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Request to join'),
            ),
        ],
      ),
      backgroundColor: isDark ? theme.scaffoldBackgroundColor : Colors.white,
    );
  }
}
