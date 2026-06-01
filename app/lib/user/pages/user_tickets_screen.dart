import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/widgets/profile_past_reservations_section.dart';

/// Orders tab: active and past plan and activity reservations.
class UserTicketsScreen extends StatefulWidget {
  final AppUser user;

  const UserTicketsScreen({super.key, required this.user});

  @override
  State<UserTicketsScreen> createState() => _UserTicketsScreenState();
}

class _UserTicketsScreenState extends State<UserTicketsScreen> {
  final GlobalKey<ProfilePastReservationsSectionState> _pastReservationsKey =
      GlobalKey<ProfilePastReservationsSectionState>();

  Future<void> _refresh() async {
    await _pastReservationsKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      primary: false,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 35)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Orders',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ProfilePastReservationsSection(
                    key: _pastReservationsKey,
                    user: widget.user,
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }
}
