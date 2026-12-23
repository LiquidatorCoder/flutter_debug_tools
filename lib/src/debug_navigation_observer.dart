import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';

/// Feeds the current route name to the Screen Name overlay.
///
/// Create it once (for example in a `State` field) and pass it to
/// `navigatorObservers`. Use one instance per navigator.
class DebugNavigatorObserver extends NavigatorObserver {
  final List<Route<dynamic>> _routes = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _routes.add(route);
    _report();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _routes.remove(route);
    _report();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    final int index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (newRoute != null) {
      if (index < 0) {
        _routes.add(newRoute);
      } else {
        _routes[index] = newRoute;
      }
    }
    _report();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _routes.remove(route);
    _report();
  }

  void _report() {
    if (_routes.isEmpty) {
      updateScreenName(null);
      return;
    }
    final Route<dynamic> top = _routes.last;
    final String? name = top.settings.name;
    // Unnamed routes and dialogs still get a readable label.
    updateScreenName(name == null || name.isEmpty ? '${top.runtimeType}' : name);
  }

  /// Shows [screenName] in the overlay. Call it for screens that are not routes,
  /// such as tabs.
  void updateScreenName(String? screenName) {
    // Navigator callbacks can run while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LensController.instance.setCurrentScreen(screenName);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
