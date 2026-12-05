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
    this.hotelBookings = const [],
    this.activityBookings = const [],
    this.conversations = const [],
    this.isBooking = false,
    this.bookingError,
  });

  final List<MarketplaceItem> catalog;
  final List<CartEntry> cart;
  final List<MarketplaceOrder> orders;
  final String filterType;

  /// P1-4: đơn đặt thật (khách sạn / hoạt động) + hội thoại đối tác.
  final List<HotelBooking> hotelBookings;
  final List<ActivityBooking> activityBookings;
  final List<PartnerConversation> conversations;
  final bool isBooking;
  final String? bookingError;

  int get cartTotalVnd =>
      cart.fold<int>(0, (sum, e) => sum + e.item.priceVnd * e.quantity);

  int get cartCount => cart.fold<int>(0, (sum, e) => sum + e.quantity);

  MarketplaceState copyWith({
    List<MarketplaceItem>? catalog,
    List<CartEntry>? cart,
    List<MarketplaceOrder>? orders,
    String? filterType,
    List<HotelBooking>? hotelBookings,
    List<ActivityBooking>? activityBookings,
    List<PartnerConversation>? conversations,
    bool? isBooking,
    String? bookingError,
  }) => MarketplaceState(
    catalog: catalog ?? this.catalog,
    cart: cart ?? this.cart,
    orders: orders ?? this.orders,
    filterType: filterType ?? this.filterType,
    hotelBookings: hotelBookings ?? this.hotelBookings,
    activityBookings: activityBookings ?? this.activityBookings,
    conversations: conversations ?? this.conversations,
    isBooking: isBooking ?? this.isBooking,
    bookingError: bookingError,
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
      await loadBookings();
      await loadConversations();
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

  // --- P1-4: đặt thật + chat đối tác ---

  Future<void> loadBookings() async {
    try {
      final repo = ref.read(marketplaceRepositoryProvider);
      final hotels = await repo.getHotelBookings();
      final activities = await repo.getActivityBookings();
      state = state.copyWith(
        hotelBookings: hotels,
        activityBookings: activities,
      );
    } catch (_) {}
  }

  Future<void> loadConversations() async {
    try {
      final convs = await ref
          .read(marketplaceRepositoryProvider)
          .getPartnerConversations();
      state = state.copyWith(conversations: convs);
    } catch (_) {}
  }

  /// Trả về true nếu đặt thành công; false + bookingError nếu lỗi.
  Future<bool> bookHotel({
    required String hotelId,
    required String checkIn,
    required String checkOut,
    int rooms = 1,
    int guests = 2,
  }) async {
    state = state.copyWith(isBooking: true, bookingError: null);
    try {
      final booking = await ref
          .read(marketplaceRepositoryProvider)
          .bookHotel(
            hotelId: hotelId,
            checkIn: checkIn,
            checkOut: checkOut,
            rooms: rooms,
            guests: guests,
          );
      state = state.copyWith(
        isBooking: false,
        hotelBookings: [booking, ...state.hotelBookings],
      );
      return true;
    } catch (e) {
      state = state.copyWith(isBooking: false, bookingError: e.toString());
      return false;
    }
  }

  Future<bool> bookActivity({
    required String activityId,
    required String date,
    int quantity = 1,
  }) async {
    state = state.copyWith(isBooking: true, bookingError: null);
    try {
      final booking = await ref
          .read(marketplaceRepositoryProvider)
          .bookActivity(activityId: activityId, date: date, quantity: quantity);
      state = state.copyWith(
        isBooking: false,
        activityBookings: [booking, ...state.activityBookings],
      );
      return true;
    } catch (e) {
      state = state.copyWith(isBooking: false, bookingError: e.toString());
      return false;
    }
  }

  Future<PartnerMessage?> sendPartnerMessage(
    String conversationId,
    String text,
  ) async {
    try {
      return await ref
          .read(marketplaceRepositoryProvider)
          .sendPartnerMessage(conversationId, text);
    } catch (_) {
      return null;
    }
  }
}

final marketplaceProvider =
    NotifierProvider<MarketplaceNotifier, MarketplaceState>(
      MarketplaceNotifier.new,
    );
