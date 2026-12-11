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
    this.filterCity = 'Tất cả',
    this.hotelBookings = const [],
    this.activityBookings = const [],
    this.conversations = const [],
    this.isBooking = false,
    this.bookingError,
    this.isLoading = false,
    this.error,
  });

  final List<MarketplaceItem> catalog;
  final List<CartEntry> cart;
  final List<MarketplaceOrder> orders;
  final String filterType;

  /// Lọc theo thành phố: 'Tất cả' | 'Hà Nội' | 'Huế' | 'Đà Lạt' | 'Khác'
  /// ('Khác' = mọi thành phố ngoài 3 thành phố chính, vd Quảng Ninh,
  /// Hội An). Kết hợp với [filterType] khi hiển thị danh mục.
  final String filterCity;

  /// đơn đặt thật (khách sạn / hoạt động) + hội thoại đối tác.
  final List<HotelBooking> hotelBookings;
  final List<ActivityBooking> activityBookings;
  final List<PartnerConversation> conversations;
  final bool isBooking;
  final String? bookingError;

  /// trạng thái tải danh mục — trước đây `load()` nuốt mọi lỗi
  /// (`catch (_) {}`) nên backend lỗi thì màn hình chỉ còn hàng chip lọc,
  /// không spinner, không lỗi, không nút thử lại.
  final bool isLoading;
  final String? error;

  int get cartTotalVnd =>
      cart.fold<int>(0, (sum, e) => sum + e.item.priceVnd * e.quantity);

  int get cartCount => cart.fold<int>(0, (sum, e) => sum + e.quantity);

  MarketplaceState copyWith({
    List<MarketplaceItem>? catalog,
    List<CartEntry>? cart,
    List<MarketplaceOrder>? orders,
    String? filterType,
    String? filterCity,
    List<HotelBooking>? hotelBookings,
    List<ActivityBooking>? activityBookings,
    List<PartnerConversation>? conversations,
    bool? isBooking,
    String? bookingError,
    bool? isLoading,
    String? error,
  }) => MarketplaceState(
    catalog: catalog ?? this.catalog,
    cart: cart ?? this.cart,
    orders: orders ?? this.orders,
    filterType: filterType ?? this.filterType,
    filterCity: filterCity ?? this.filterCity,
    hotelBookings: hotelBookings ?? this.hotelBookings,
    activityBookings: activityBookings ?? this.activityBookings,
    conversations: conversations ?? this.conversations,
    isBooking: isBooking ?? this.isBooking,
    bookingError: bookingError,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class MarketplaceNotifier extends Notifier<MarketplaceState> {
  @override
  MarketplaceState build() {
    Future.microtask(load);
    // bắt đầu ở trạng thái đang tải — nếu để isLoading=false
    // thì frame đầu tiên hiện nhầm empty state "Chưa có sản phẩm nào"
    // rồi mới nhấp nháy sang skeleton khi microtask load() chạy.
    return const MarketplaceState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final repo = ref.read(marketplaceRepositoryProvider);
      final catalog = await repo.getCatalog();
      List<CartEntry> cart = const [];
      List<MarketplaceOrder> orders = const [];
      try {
        cart = await repo.getCart();
        orders = await repo.getOrders();
      } catch (_) {}
      state = state.copyWith(
        catalog: catalog,
        cart: cart,
        orders: orders,
        isLoading: false,
      );
      await loadBookings();
      await loadConversations();
    } catch (_) {
      // Danh mục là dữ liệu chính của màn hình — lỗi thì báo rõ để màn
      // hình hiện nút thử lại; giỏ/đơn (phụ) vẫn nuốt lỗi như trước.
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được danh mục Marketplace.',
      );
    }
  }

  void setFilter(String type) => state = state.copyWith(filterType: type);

  void setCity(String city) => state = state.copyWith(filterCity: city);

  /// Xóa cả hai bộ lọc (nút 'Xóa bộ lọc' ở empty state).
  void clearFilters() =>
      state = state.copyWith(filterType: 'Tất cả', filterCity: 'Tất cả');

  /// Xóa sạch giỏ — gọi sau khi thanh toán giỏ tạo đơn thành công
  /// (onCreated của BookingConfirmSheet kind order).
  void clearCart() => state = state.copyWith(cart: const []);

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
        cart: [
          ...state.cart,
          CartEntry(item: item, quantity: 1),
        ],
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
      state = state.copyWith(cart: const [], orders: [order, ...state.orders]);
    } catch (_) {}
  }

  // --- đặt thật + chat đối tác ---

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
      // Giữ hội thoại người bán (seller_*) tạo local trong lúc chờ tải —
      // ghi đè thẳng sẽ làm mất hội thoại vừa mở từ thẻ sản phẩm.
      final sellerConvs = state.conversations
          .where(
            (c) =>
                c.id.startsWith('seller_') &&
                !convs.any((remote) => remote.id == c.id),
          )
          .toList();
      state = state.copyWith(conversations: [...sellerConvs, ...convs]);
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

  /// Mở (hoặc tái dùng) hội thoại với người bán của [item].
  ///
  /// Hội thoại local id `seller_<item.id>`, tiêu đề/đối tác là
  /// [MarketplaceItem.partnerName]; [PartnerConversation.lastMessage]
  /// là lời chào gợi ý nhắc tên sản phẩm để màn chat hiện tin chào
  /// của người bán. Bấm Chat nhiều lần vẫn vào đúng một hội thoại.
  PartnerConversation openSellerConversation(MarketplaceItem item) {
    final id = 'seller_${item.id}';
    for (final c in state.conversations) {
      if (c.id == id) return c;
    }
    final conversation = PartnerConversation(
      id: id,
      title: item.partnerName,
      partnerName: item.partnerName,
      lastMessage:
          'Chào bạn! ${item.partnerName} sẵn sàng tư vấn về '
          '"${item.title}". Bạn cần hỗ trợ gì thêm không?',
    );
    state = state.copyWith(
      conversations: [conversation, ...state.conversations],
    );
    return conversation;
  }

  void _touchConversation(String conversationId, String lastMessage) {
    state = state.copyWith(
      conversations: [
        for (final c in state.conversations)
          if (c.id == conversationId)
            PartnerConversation(
              id: c.id,
              title: c.title,
              partnerName: c.partnerName,
              lastMessage: lastMessage,
              updatedAt: c.updatedAt,
            )
          else
            c,
      ],
    );
  }

  Future<PartnerMessage?> sendPartnerMessage(
    String conversationId,
    String text,
  ) async {
    // Hội thoại người bán (seller_*) là local: không gọi repository
    // (backend không có hội thoại này) — tạo tin nhắn ngay và cập
    // nhật lastMessage để danh sách chat hiện tin mới nhất.
    if (conversationId.startsWith('seller_')) {
      final msg = PartnerMessage(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
        text: text,
        isMine: true,
      );
      _touchConversation(conversationId, text);
      return msg;
    }
    try {
      final msg = await ref
          .read(marketplaceRepositoryProvider)
          .sendPartnerMessage(conversationId, text);
      _touchConversation(conversationId, text);
      return msg;
    } catch (_) {
      return null;
    }
  }
}

final marketplaceProvider =
    NotifierProvider<MarketplaceNotifier, MarketplaceState>(
      MarketplaceNotifier.new,
    );
