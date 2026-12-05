import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/env_config.dart';
import '../data/marketplace_models.dart';
import '../data/marketplace_repository.dart';

class MarketplaceState {
  const MarketplaceState({
    this.catalog = const [],
    this.cart = const [],
    this.orders = const [],
    this.filterType = 'Tất cả',
  });

  final List<MarketplaceItem> catalog;
  final List<CartEntry> cart;
  final List<MarketplaceOrder> orders;
  final String filterType;

  int get cartTotalVnd =>
      cart.fold<int>(0, (sum, e) => sum + e.item.priceVnd * e.quantity);

  int get cartCount => cart.fold<int>(0, (sum, e) => sum + e.quantity);

  MarketplaceState copyWith({
    List<MarketplaceItem>? catalog,
    List<CartEntry>? cart,
    List<MarketplaceOrder>? orders,
    String? filterType,
  }) => MarketplaceState(
    catalog: catalog ?? this.catalog,
    cart: cart ?? this.cart,
    orders: orders ?? this.orders,
    filterType: filterType ?? this.filterType,
  );
}

class MarketplaceNotifier extends Notifier<MarketplaceState> {
  @override
  MarketplaceState build() {
    Future.microtask(load);
    return const MarketplaceState();
  }

  Future<void> load() async {
    try {
      final repo = ref.read(marketplaceRepositoryProvider);
      final catalog = await repo.getCatalog();
      List<CartEntry> cart = const [];
      List<MarketplaceOrder> orders = const [];
      try {
        cart = await repo.getCart();
        orders = await repo.getOrders();
      } catch (_) {}
      state = state.copyWith(catalog: catalog, cart: cart, orders: orders);
    } catch (_) {}
  }

  void setFilter(String type) => state = state.copyWith(filterType: type);

  Future<void> addToCart(MarketplaceItem item) async {
    if (!EnvConfig.useMock) {
      try {
        final next = await ref
            .read(marketplaceRepositoryProvider)
            .mutateCart(item.id, 1);
        state = state.copyWith(cart: next);
        return;
      } catch (_) {}
    }
    final idx = state.cart.indexWhere((e) => e.item.id == item.id);
    if (idx == -1) {
      state = state.copyWith(
        cart: [...state.cart, CartEntry(item: item, quantity: 1)],
      );
    } else {
      final next = [...state.cart];
      next[idx] = next[idx].copyWith(quantity: next[idx].quantity + 1);
      state = state.copyWith(cart: next);
    }
  }

  Future<void> updateQty(String itemId, int delta) async {
    if (!EnvConfig.useMock) {
      try {
        final next = await ref
            .read(marketplaceRepositoryProvider)
            .mutateCart(itemId, delta);
        state = state.copyWith(cart: next);
        return;
      } catch (_) {}
    }
    final next = <CartEntry>[];
    for (final e in state.cart) {
      if (e.item.id != itemId) {
        next.add(e);
      } else {
        final q = e.quantity + delta;
        if (q > 0) next.add(e.copyWith(quantity: q));
      }
    }
    state = state.copyWith(cart: next);
  }

  Future<void> checkout() async {
    if (state.cart.isEmpty) return;
    try {
      final order = await ref
          .read(marketplaceRepositoryProvider)
          .checkout(state.cart);
      state = state.copyWith(
        cart: const [],
        orders: [order, ...state.orders],
      );
    } catch (_) {}
  }
}

final marketplaceProvider =
    NotifierProvider<MarketplaceNotifier, MarketplaceState>(
      MarketplaceNotifier.new,
    );
