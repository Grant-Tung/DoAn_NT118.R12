import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/marketplace_chat_repository.dart';

/// State số tin nhắn chưa đọc của chat đối tác Marketplace.
///
/// WIRING (chưa áp dụng): màn chat Marketplace
/// (`lib/features/marketplace/presentation/*`) thuộc agent khác nên
/// chưa gắn badge — khi được phép, trong màn chat dùng
/// `ref.watch(marketplaceChatProvider)` để hiển thị badge chưa đọc.
class MarketplaceChatState {
  const MarketplaceChatState({this.unreadCount = 0, this.isLoading = false});

  final int unreadCount;
  final bool isLoading;

  MarketplaceChatState copyWith({int? unreadCount, bool? isLoading}) =>
      MarketplaceChatState(
        unreadCount: unreadCount ?? this.unreadCount,
        isLoading: isLoading ?? this.isLoading,
      );
}

class MarketplaceChatNotifier extends Notifier<MarketplaceChatState> {
  @override
  MarketplaceChatState build() {
    Future.microtask(load);
    return const MarketplaceChatState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true);
    try {
      final count = await ref
          .read(marketplaceChatRepositoryProvider)
          .getUnreadCount();
      state = state.copyWith(unreadCount: count, isLoading: false);
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }
}

final marketplaceChatProvider =
    NotifierProvider<MarketplaceChatNotifier, MarketplaceChatState>(
      MarketplaceChatNotifier.new,
    );
