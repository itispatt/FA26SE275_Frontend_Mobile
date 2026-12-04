import 'dart:async';

import 'package:flutter/foundation.dart';
import '../../../../core/api/cart_service.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../products/domain/entities/product.dart';
import '../../domain/entities/cart.dart';

/// App-wide cart, read through `CartScope`.
///
/// A guest's cart lives in memory only. After [signIn] it is backed by
/// `/api/v1/carts`: every change shows immediately and is then pushed to the
/// server in order, by making the server quantity of that unit match the
/// local one. A rejected change is reported on [errors] and rolled back.
class CartController extends ChangeNotifier {
  List<CartItem> _items = [];

  Cart get cart => Cart(items: List.unmodifiable(_items));

  CartService? _service;
  String? _userId;

  /// Whether the server cart has been merged into [_items] since [signIn].
  bool _loaded = false;

  /// True from [signIn] until the first read of the server cart ends, so the
  /// screen doesn't call a cart that is still loading "empty".
  bool get isLoading => _isLoading;
  bool _isLoading = false;

  /// Server lines by unit id.
  final Map<String, RemoteCartLine> _remote = {};

  /// Number of not-yet-finished pushes per unit id.
  final Map<String, int> _pending = {};

  /// Bumped on every sign-in/out so queued work of an old session is dropped.
  int _session = 0;
  Future<void> _queue = Future.value();
  bool _disposed = false;

  final _errors = StreamController<String>.broadcast();

  /// Messages for changes the server refused.
  Stream<String> get errors => _errors.stream;

  /// Completes once every queued server call has finished.
  @visibleForTesting
  Future<void> get settled => _queue;

  /// Switches to the server cart of [userId]; lines collected as a guest are
  /// added to it.
  void signIn(String userId, {required CartService service}) {
    if (_userId == userId) return;
    if (_userId != null) signOut();
    _session++;
    _userId = userId;
    _service = service;
    _isLoading = true;
    notifyListeners();
    refresh().whenComplete(() {
      if (_disposed || !_isLoading) return;
      _isLoading = false;
      notifyListeners();
    });
  }

  /// Empties the cart on this device; the server keeps the account's cart.
  void signOut() {
    if (_userId == null) return;
    _session++;
    _userId = null;
    _service = null;
    _loaded = false;
    _isLoading = false;
    _remote.clear();
    _pending.clear();
    _items = [];
    notifyListeners();
  }

  /// Re-reads the server cart (it may have changed on another device). No-op
  /// for guests; failures keep what is on screen.
  Future<void> refresh() => _enqueue((session) async {
    try {
      await _pull(session);
    } catch (e) {
      _report(session, e, 'Không thể tải giỏ hàng từ máy chủ.');
    }
  });

  Future<void> _enqueue(Future<void> Function(int session) task) {
    if (_service == null) return Future.value();
    final session = _session;
    return _queue = _queue.then((_) async {
      if (session != _session || _disposed) return;
      await task(session);
    });
  }

  void _report(int session, Object error, String fallback) {
    if (session != _session || _disposed) return;
    _errors.add(apiErrorMessage(error, fallback: fallback));
  }

  /// Replaces [_items] with the server cart. The first pull of a session
  /// instead adds the local (guest) lines on top and pushes them.
  Future<void> _pull(int session) async {
    final lines = await _service!.fetch();
    if (session != _session || _disposed) return;

    _storeRemote(lines);
    final server = [for (final line in lines) line.item];

    final firstPull = !_loaded;
    final merged = [...server];
    final toPush = <String>[];
    for (final local in _items) {
      final unitId = local.unit?.id;
      final index = unitId == null ? -1 : merged.indexWhere((item) => item.unit?.id == unitId);
      if (unitId == null) {
        merged.add(local); // Unit-less: the server cart can't hold it.
      } else if (firstPull) {
        toPush.add(unitId);
        if (index == -1) {
          merged.add(local);
        } else {
          merged[index] = merged[index].copyWith(quantity: merged[index].quantity + local.quantity);
        }
      } else if (_pending.containsKey(unitId)) {
        // Changed while we were reading: the local value is the newer one.
        index == -1 ? merged.add(local) : merged[index] = local;
      }
    }
    if (!firstPull) {
      // Lines removed locally whose delete hasn't been sent yet.
      merged.removeWhere(
        (item) => _pending.containsKey(item.unit?.id) && !_items.any((local) => local.unit?.id == item.unit?.id),
      );
    }
    _items = merged;
    _loaded = true;
    notifyListeners();
    for (final unitId in toPush) {
      await _push(session, unitId);
    }
  }

  void _storeRemote(List<RemoteCartLine> lines) {
    _remote
      ..clear()
      ..addEntries([for (final line in lines) MapEntry(line.uomId, line)]);
  }

  /// Takes the server's latest price and availability for the lines on
  /// screen, keeping the local quantities (some may not be pushed yet).
  void _refreshDetails() {
    _items = [
      for (final item in _items)
        _remote[item.unit?.id]?.item.copyWith(quantity: item.quantity) ?? item,
    ];
    notifyListeners();
  }

  void _sync(String? unitId) {
    if (unitId == null || _service == null) return;
    final session = _session;
    _pending[unitId] = (_pending[unitId] ?? 0) + 1;
    _enqueue((_) async {
      try {
        if (_loaded) {
          await _push(session, unitId);
        } else {
          await _pull(session); // Also pushes every local line.
        }
      } catch (e) {
        _report(session, e, 'Không thể cập nhật giỏ hàng.');
      } finally {
        if (session == _session) _release(unitId);
      }
    });
  }

  /// Makes the server quantity of [unitId] equal the local one.
  Future<void> _push(int session, String unitId) async {
    final service = _service;
    if (service == null || session != _session) return;
    try {
      // Twice at most: an add lands on top of a line we didn't know about,
      // which the second pass then corrects.
      for (var attempt = 0; attempt < 2; attempt++) {
        final local = _items.where((item) => item.unit?.id == unitId).firstOrNull;
        final remote = _remote[unitId];
        final List<RemoteCartLine> lines;
        if (local == null) {
          if (remote == null) return;
          lines = await service.removeMany([remote.itemId]);
        } else if (remote == null) {
          lines = await service.add(productId: local.product.id, uomId: unitId, quantity: local.quantity);
        } else if (remote.item.quantity != local.quantity) {
          lines = await service.update(remote.itemId, local.quantity);
        } else {
          return;
        }
        if (session != _session) return;
        _storeRemote(lines);
        _refreshDetails();
      }
    } catch (e) {
      _report(session, e, 'Không thể cập nhật giỏ hàng.');
      await _rollBack(session, {unitId});
    }
  }

  /// Deletes the lines of [removed] with a single server call.
  void _removeOnServer(List<CartItem> removed) {
    final unitIds = {for (final item in removed) ?item.unit?.id};
    if (unitIds.isEmpty || _service == null) return;
    final session = _session;
    for (final unitId in unitIds) {
      _pending[unitId] = (_pending[unitId] ?? 0) + 1;
    }
    _enqueue((_) async {
      try {
        if (!_loaded) {
          await _pull(session);
          // The first pull brings the server lines back; drop them again.
          _items = _items.where((item) => !unitIds.contains(item.unit?.id)).toList();
          notifyListeners();
        }
        final itemIds = [
          for (final unitId in unitIds)
            // Skip a unit that was added again in the meantime.
            if (!_items.any((item) => item.unit?.id == unitId)) ?_remote[unitId]?.itemId,
        ];
        if (itemIds.isEmpty || session != _session) return;
        final lines = await _service!.removeMany(itemIds);
        if (session != _session || _disposed) return;
        _storeRemote(lines);
        _refreshDetails();
      } catch (e) {
        _report(session, e, 'Không thể cập nhật giỏ hàng.');
        await _rollBack(session, unitIds);
      } finally {
        if (session == _session) {
          for (final unitId in unitIds) {
            _release(unitId);
          }
        }
      }
    });
  }

  void _release(String unitId) {
    final left = (_pending[unitId] ?? 1) - 1;
    left <= 0 ? _pending.remove(unitId) : _pending[unitId] = left;
  }

  /// Puts the lines of [unitIds] back to what the server has.
  Future<void> _rollBack(int session, Set<String> unitIds) async {
    try {
      final lines = await _service?.fetch();
      if (lines == null || session != _session || _disposed) return;
      _storeRemote(lines);
      final missing = unitIds.difference({for (final item in _items) ?item.unit?.id});
      _items = [
        for (final item in _items)
          if (!unitIds.contains(item.unit?.id)) item else ?_remote[item.unit?.id]?.item,
        for (final unitId in missing) ?_remote[unitId]?.item,
      ];
      notifyListeners();
    } catch (_) {
      // Offline: keep the local value; the next refresh settles it.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _errors.close();
    super.dispose();
  }

  /// Lines are keyed by product **and** unit — the same product added with
  /// a different unit (e.g. "1kg" vs "25kg") is a distinct line, since each
  /// unit has its own price and maps to a different `productUnitId` at
  /// checkout.
  void addProduct(Product product, {int quantity = 1, ProductUnit? unit}) {
    final resolvedUnit = unit ?? product.defaultUnit;
    final index = _items.indexWhere((item) => item.product.id == product.id && item.unit?.id == resolvedUnit?.id);
    // Stock is in base units, so the cap depends on the unit's size.
    final maxQty = product.cartLimitFor(resolvedUnit);
    if (index == -1) {
      final cappedQuantity = maxQty != null ? quantity.clamp(1, maxQty) : quantity;
      _items = [..._items, CartItem(product: product, quantity: cappedQuantity, unit: resolvedUnit)];
    } else {
      final newQuantity = _items[index].quantity + quantity;
      final cappedQuantity = maxQty != null ? newQuantity.clamp(1, maxQty) : newQuantity;
      _items = [..._items]..[index] = _items[index].copyWith(quantity: cappedQuantity);
    }
    notifyListeners();
    _sync(resolvedUnit?.id);
  }

  void updateQuantity(String productId, int quantity, {ProductUnit? unit}) {
    if (quantity <= 0) {
      removeProduct(productId, unit: unit);
      return;
    }
    final index = _items.indexWhere((item) => item.product.id == productId && item.unit?.id == unit?.id);
    if (index == -1) return;
    final maxQty = _items[index].product.cartLimitFor(_items[index].unit);
    final cappedQuantity = maxQty != null ? quantity.clamp(1, maxQty) : quantity;
    _items = [..._items]..[index] = _items[index].copyWith(quantity: cappedQuantity);
    notifyListeners();
    _sync(_items[index].unit?.id);
  }

  void removeProduct(String productId, {ProductUnit? unit}) {
    _items = _items.where((item) => !(item.product.id == productId && item.unit?.id == unit?.id)).toList();
    notifyListeners();
    _sync(unit?.id);
  }

  /// Removes exactly the given (product, unit) lines — used after an order
  /// is placed for a ticked subset of the cart, leaving anything the
  /// customer left unchecked in place.
  void removeItems(List<CartItem> items) {
    final keys = items.map((item) => (item.product.id, item.unit?.id)).toSet();
    _items = _items.where((item) => !keys.contains((item.product.id, item.unit?.id))).toList();
    notifyListeners();
    _removeOnServer(items);
  }

  void clear() {
    if (_items.isEmpty) return;
    final removed = _items;
    _items = [];
    notifyListeners();
    // By id, not "empty the cart": only what this screen showed goes.
    _removeOnServer(removed);
  }
}
