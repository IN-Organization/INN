import 'package:flutter/material.dart';
import 'package:app/inn_route_observer.dart';

/// For invite/join [Stream]s: pause API polling when this route is covered by another.
mixin RouteVisiblePollMixin<T extends StatefulWidget> on State<T>, RouteAware {
  bool routePollVisible = true;
  bool _routePollSubscribed = false;

  /// Call from [didChangeDependencies] (once per State). Balanced in [disposeRoutePollSubscription].
  void subscribeRoutePollOnce() {
    if (_routePollSubscribed) return;
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) {
      innRouteObserver.subscribe(this, route);
      _routePollSubscribed = true;
    }
  }

  void disposeRoutePollSubscription() {
    if (!_routePollSubscribed) return;
    innRouteObserver.unsubscribe(this);
    _routePollSubscribed = false;
  }

  @override
  void didPushNext() {
    if (!mounted) return;
    setState(() => routePollVisible = false);
  }

  @override
  void didPopNext() {
    if (!mounted) return;
    setState(() => routePollVisible = true);
  }
}
