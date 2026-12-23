import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

/// A capped, list-valued [ValueNotifier] that is cheap to append to.
///
/// Appending is O(1): the immutable snapshot exposed through [value] is only
/// built when somebody reads it. Notifications are coalesced into a microtask,
/// so a burst of writes causes one rebuild, and a write that happens while
/// widgets are building (for example a `print` inside a `build` method) never
/// triggers "setState() called during build".
class BoundedListNotifier<T> extends ValueNotifier<List<T>> {
  /// Creates an empty notifier that keeps at most [capacity] items.
  BoundedListNotifier(this.capacity) : assert(capacity > 0), super(List<T>.empty());

  /// Maximum number of items kept. The oldest items are dropped first.
  final int capacity;

  final ListQueue<T> _items = ListQueue<T>();
  List<T>? _snapshot;
  bool _notificationScheduled = false;
  bool _disposed = false;

  /// Number of items currently held.
  int get length => _items.length;

  /// Items from newest to oldest, without building a snapshot.
  Iterable<T> get newestFirst sync* {
    for (int i = _items.length - 1; i >= 0; i--) {
      yield _items.elementAt(i);
    }
  }

  @override
  List<T> get value => _snapshot ??= List<T>.unmodifiable(_items);

  @override
  set value(List<T> newValue) {
    final Iterable<T> kept = newValue.length > capacity
        ? newValue.skip(newValue.length - capacity)
        : newValue;
    final List<T> copy = List<T>.of(kept);
    _items
      ..clear()
      ..addAll(copy);
    _changed();
  }

  /// Appends [item], dropping the oldest one when full.
  void add(T item) {
    _items.addLast(item);
    if (_items.length > capacity) {
      _items.removeFirst();
    }
    _changed();
  }

  /// Replaces the newest item matching [test]. Returns whether one was found.
  bool updateLastWhere(bool Function(T item) test, T Function(T item) update) {
    for (int i = _items.length - 1; i >= 0; i--) {
      final T item = _items.elementAt(i);
      if (!test(item)) {
        continue;
      }
      final List<T> tail = <T>[update(item)];
      for (int j = _items.length - 1; j > i; j--) {
        tail.add(_items.removeLast());
      }
      _items
        ..removeLast()
        ..addLast(tail.first)
        ..addAll(tail.skip(1).toList().reversed);
      _changed();
      return true;
    }
    return false;
  }

  /// Removes every item.
  void clear() {
    if (_items.isEmpty) {
      return;
    }
    _items.clear();
    _changed();
  }

  void _changed() {
    _snapshot = null;
    if (_notificationScheduled || !hasListeners) {
      return;
    }
    _notificationScheduled = true;
    scheduleMicrotask(() {
      _notificationScheduled = false;
      if (!_disposed) {
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
