import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/travel_book_provider.dart';
import '../data/travel_book_models.dart';

/// Trình đọc sách ảnh: lật từng trang bằng [PageView] (vuốt ngang hoặc
/// nút ‹ ›), có chỉ số "2 / 6". Mở từ màn danh sách trang
/// ([TravelBookScreen]) — chạm 1 trang thì mở đúng trang đó.
class TravelBookReaderScreen extends ConsumerStatefulWidget {
  const TravelBookReaderScreen({super.key, this.initialPage = 0});

  final int initialPage;

  @override
  ConsumerState<TravelBookReaderScreen> createState() =>
      _TravelBookReaderScreenState();
}

class _TravelBookReaderScreenState
    extends ConsumerState<TravelBookReaderScreen> {
  late final PageController _controller;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _index = widget.initialPage;
    _controller = PageController(initialPage: widget.initialPage);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index, int count) {
    if (index < 0 || index >= count) return;
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(travelBookProvider).pages;
    final count = pages.length;
    final safeIndex = count == 0 ? 0 : _index.clamp(0, count - 1);

    return Scaffold(
      appBar: AppBar(title: const Text('Sách ảnh du lịch')),
      body: count == 0
          ? const AppEmptyState(
              icon: Icons.auto_stories_outlined,
              title: 'Chưa có trang nào',
              subtitle: 'Tạo sách từ một chuyến đi để đọc tại đây.',
            )
          : Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: count,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) =>
                        _BookPageView(page: pages[i]),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: safeIndex > 0
                              ? () => _goTo(safeIndex - 1, count)
                              : null,
                          icon: const Icon(Icons.chevron_left),
                          tooltip: 'Trang trước',
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${safeIndex + 1} / $count',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: safeIndex < count - 1
                              ? () => _goTo(safeIndex + 1, count)
                              : null,
                          icon: const Icon(Icons.chevron_right),
                          tooltip: 'Trang sau',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Một trang sách render theo layout: bìa / thống kê / ngày / kỷ niệm.
class _BookPageView extends StatelessWidget {
  const _BookPageView({required this.page});

  final TravelBookPage page;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: switch (page.layout) {
        'cover' => _CoverPage(page: page),
        'stats' => _StatsPage(page: page),
        'day' => _DayPage(page: page),
        'memories' => _MemoriesPage(page: page),
        _ => _GenericPage(page: page),
      },
    );
  }
}

class _CoverPage extends StatelessWidget {
  const _CoverPage({required this.page});

  final TravelBookPage page;

  @override
  Widget build(BuildContext context) {
    final slot = page.slots.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (slot != null && slot.image.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AppImage(path: slot.image, height: 300),
          ),
        const SizedBox(height: 20),
        if (slot != null && slot.title.isNotEmpty)
          Text(
            slot.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        if (slot != null && slot.subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            slot.subtitle,
            style: TextStyle(
              fontSize: 15,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
        if (slot != null && slot.value.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            slot.value,
            style: TextStyle(color: AppColors.textSecondary(context)),
          ),
        ],
      ],
    );
  }
}

class _StatsPage extends StatelessWidget {
  const _StatsPage({required this.page});

  final TravelBookPage page;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Thống kê chuyến đi',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.6,
          ),
          itemCount: page.slots.length,
          itemBuilder: (context, i) {
            final s = page.slots[i];
            final spent = int.tryParse(s.value);
            final display = s.title == 'Tổng chi' && spent != null
                ? formatVndExact(spent)
                : s.value;
            return Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      display,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _DayPage extends StatelessWidget {
  const _DayPage({required this.page});

  final TravelBookPage page;

  @override
  Widget build(BuildContext context) {
    final head = page.slots.firstOrNull;
    final stops = page.slots.length > 1 ? page.slots.sublist(1) : const <BookSlot>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (head != null)
          Text(
            '${head.title}${head.value.isNotEmpty ? ' · ${head.value} điểm đến' : ''}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        const SizedBox(height: 12),
        ...stops.map(
          (s) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              title: Text(
                s.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: s.subtitle.isEmpty ? null : Text(s.subtitle),
              trailing: _costText(s.value),
            ),
          ),
        ),
      ],
    );
  }

  Widget? _costText(String raw) {
    final v = int.tryParse(raw);
    if (v == null || v <= 0) return null;
    return Text(
      formatVndExact(v),
      style: const TextStyle(fontWeight: FontWeight.w700),
    );
  }
}

class _MemoriesPage extends StatelessWidget {
  const _MemoriesPage({required this.page});

  final TravelBookPage page;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Kỷ niệm',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        ...page.slots.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s.image.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AppImage(path: s.image, height: 180),
                  ),
                if (s.title.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    s.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GenericPage extends StatelessWidget {
  const _GenericPage({required this.page});

  final TravelBookPage page;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...page.slots.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s.image.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AppImage(path: s.image, height: 160),
                  ),
                  const SizedBox(height: 6),
                ],
                if (s.title.isNotEmpty)
                  Text(
                    s.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                if (s.subtitle.isNotEmpty) Text(s.subtitle),
                if (s.value.isNotEmpty)
                  Text(
                    s.value,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
