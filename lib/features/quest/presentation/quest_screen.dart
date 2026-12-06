import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../explore/data/explore_repository.dart';
import '../../tracker/data/tracker_models.dart';
import '../application/quest_provider.dart';
import '../data/quest_models.dart';
import 'qr_scan_screen.dart';

/// Quest (Trò chơi truy tìm) theo mục 4.8 đặc tả.
/// P0-5: nối backend thật — GET /quests, POST /quest-runs/,
/// POST /quest-runs/{id}/checkpoints (sai -> 400 kèm hint, hết checkpoint
/// -> finished + cộng sao). Quiz mock cũ giữ làm fallback khi offline hoặc
/// server chưa có quest. QR/AR thật làm ở P1.
///
/// Deep link QR checkpoint (hướng 3): khi mở bằng link
/// `ondetour://quest/{id}/checkpoint/{cpId}?answer=...` (parser đã map
/// sang `?quest=&checkpoint=&answer=`), màn này tự mở đúng quest và —
/// khi có đáp án — nộp đáp án đó như quét QR trong app. Quest id lạ thì
/// chỉ báo toast, không mở nhầm quest khác.
class QuestListScreen extends ConsumerStatefulWidget {
  const QuestListScreen({
    super.key,
    this.deepLinkQuestId,
    this.deepLinkCheckpointId,
    this.deepLinkAnswer,
  });

  final String? deepLinkQuestId;
  final String? deepLinkCheckpointId;
  final String? deepLinkAnswer;

  @override
  ConsumerState<QuestListScreen> createState() => _QuestListScreenState();
}

class _QuestListScreenState extends ConsumerState<QuestListScreen> {
  /// Khóa của link đã xử lý — tránh mở lại khi rebuild; link mới (khác
  /// quest/checkpoint/answer) thì xử lý lại.
  String? _handledDeepLinkKey;

  String? get _deepLinkKey {
    final q = widget.deepLinkQuestId;
    if (q == null || q.isEmpty) return null;
    return '$q|${widget.deepLinkCheckpointId ?? ''}|'
        '${widget.deepLinkAnswer ?? ''}';
  }

  /// Sau khi danh sách quest đã tải: tìm đúng quest theo id trong link;
  /// không thấy thì báo rõ, không mở nhầm quest khác. Điều hướng/toast
  /// đều chạy sau frame để không chạm vào cây widget đang build.
  void _maybeOpenDeepLinkQuest(QuestState state) {
    final key = _deepLinkKey;
    if (key == null || key == _handledDeepLinkKey) return;
    if (state.isLoading) return;
    _handledDeepLinkKey = key;
    final questId = widget.deepLinkQuestId!;
    Quest? quest;
    for (final q in state.quests) {
      if (q.id == questId) {
        quest = q;
        break;
      }
    }
    final target = quest;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (target == null) {
        showTopAppToast(context, 'Không tìm thấy quest này.');
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _QuestPlayScreen(
            quest: target,
            initialCheckpointId: widget.deepLinkCheckpointId,
            initialAnswer: widget.deepLinkAnswer,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(questProvider);
    _maybeOpenDeepLinkQuest(state);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quest Truy Tìm'),
        actions: [
          // P2-2: AR chưa có thật — nút này mở màn giải thích lý do,
          // không giả vờ mở camera AR.
          IconButton(
            onPressed: () => context.push('/quests/ar'),
            icon: const Icon(Icons.view_in_ar),
            tooltip: 'Chế độ AR',
          ),
          TextButton.icon(
            onPressed: () => context.push('/quests/builder'),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('Tạo quest'),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoading && state.quests.isEmpty) {
            // Skeleton đúng hình card thay cho spinner trơ.
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, _) => const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      SkeletonBox(width: 48, height: 48, borderRadius: 24),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 170, height: 15),
                            SizedBox(height: 8),
                            SkeletonBox(width: 220, height: 12),
                            SizedBox(height: 6),
                            SkeletonBox(width: 120, height: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          if (state.quests.isEmpty) {
            return Center(
              child: AppEmptyState(
                icon: LucideIcons.trophy,
                title: 'Chưa có quest nào',
                subtitle:
                    state.error ??
                    'Hiện chưa có quest để chơi. Quay lại sau nhé.',
                actionLabel: 'Thử lại',
                onAction: () => ref.read(questProvider.notifier).load(),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.read(questProvider.notifier).load(),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount:
                  state.quests.length +
                  (state.quests.any((q) => !q.fromServer) ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (i == state.quests.length) {
                  return Text(
                    'Đang dùng quiz mẫu — server chưa có quest để chơi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  );
                }
                final q = state.quests[i];
                // Tiến độ checkpoint của lượt đang chơi (nếu có): vd 2/3.
                // Quest chưa chơi thì ghi rõ "Chưa chơi".
                final run = state.selectedQuest?.id == q.id
                    ? state.currentRun
                    : null;
                final total = q.checkpoints.length;
                final done = run == null
                    ? 0
                    : run.isFinished
                        ? total
                        : run.visited.length;
                final progressLabel = run == null
                    ? 'Chưa chơi · $total checkpoint'
                    : run.isFinished
                        ? 'Đã hoàn thành · $total/$total checkpoint'
                        : 'Đang chơi · $done/$total checkpoint';
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    leading: CircleAvatar(
                      backgroundColor: const Color(
                        0xFFF59E0B,
                      ).withValues(alpha: 0.16),
                      child: const Icon(
                        LucideIcons.trophy,
                        color: Color(0xFFF59E0B),
                      ),
                    ),
                    title: Text(
                      q.title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${q.city} · Độ khó: ${q.difficulty} · Thưởng +${q.rewardStars} sao',
                        ),
                        if (q.description.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            q.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          progressLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: run?.isFinished == true
                                ? Colors.green
                                : AppColors.textSecondary(context),
                          ),
                        ),
                        if (run != null) ...[
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: total == 0 ? 0 : done / total,
                              minHeight: 5,
                              backgroundColor: AppColors.border(context),
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    trailing: FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _QuestPlayScreen(quest: q),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      child: const Text('Chơi'),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _QuestPlayScreen extends ConsumerStatefulWidget {
  const _QuestPlayScreen({
    required this.quest,
    this.initialCheckpointId,
    this.initialAnswer,
  });

  final Quest quest;

  /// Deep link QR checkpoint (hướng 3): checkpoint + đáp án nhúng trong
  /// link mở app. Sau khi bắt đầu lượt chơi, đáp án được nộp như quét QR
  /// trong app — chỉ khi đúng checkpoint hiện tại, sai checkpoint thì báo
  /// rõ như luồng quét QR.
  final String? initialCheckpointId;
  final String? initialAnswer;

  @override
  ConsumerState<_QuestPlayScreen> createState() => _QuestPlayScreenState();
}

class _QuestPlayScreenState extends ConsumerState<_QuestPlayScreen> {
  int? _picked;
  final _answerCtrl = TextEditingController();
  bool _submitting = false;

  /// Khoảng cách tới checkpoint hiện tại (m) — null = chưa đo.
  double? _distanceM;
  bool _locLoading = false;
  String? _locError;
  String? _measuredForCpId;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(questProvider.notifier).startRun(widget.quest);
      if (!mounted) return;
      // Deep link QR: nộp đáp án nhúng trong link sau khi lượt chơi đã
      // bắt đầu (cần run + checkpoint hiện tại). Không có đáp án thì chỉ
      // mở màn chơi, user tự trả lời.
      final cpId = widget.initialCheckpointId;
      final answer = widget.initialAnswer;
      if (cpId == null || answer == null || answer.isEmpty) return;
      final current =
          ref.read(questProvider.notifier).currentCheckpoint;
      if (current?.id == cpId) {
        await _submitAnswer(answer);
      } else {
        showTopAppToast(
          context,
          'Mã QR này không phải của checkpoint hiện tại.',
        );
      }
    });
  }

  @override
  void dispose() {
    _answerCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAnswer(String answer) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final ok = await ref.read(questProvider.notifier).answer(answer);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (ok) _picked = null;
    });
    if (ok) {
      final state = ref.read(questProvider);
      if (state.currentRun?.isFinished ?? false) {
        showTopAppToast(
          context,
          'Hoàn thành quest! +${widget.quest.rewardStars} sao',
        );
      }
    } else {
      final hint = ref.read(questProvider).lastHint;
      if (hint != null) showTopAppToast(context, hint);
    }
  }

  /// Quét QR checkpoint: mã phải thuộc checkpoint hiện tại; đáp án nhúng
  /// trong QR được gửi lên server như đáp án thường.
  Future<void> _scanQr(QuestCheckpoint cp) async {
    final result = await Navigator.of(context).push<(String, String?)>(
      MaterialPageRoute<(String, String?)>(
        builder: (_) => QrScanScreen(questTitle: widget.quest.title),
      ),
    );
    if (result == null || !mounted) return;
    final (scannedCpId, scannedAnswer) = result;
    if (scannedCpId != cp.id) {
      showTopAppToast(
        context,
        'Mã QR này không phải của checkpoint hiện tại.',
      );
      return;
    }
    await _submitAnswer(scannedAnswer ?? scannedCpId);
  }

  /// Gợi ý nóng/lạnh: đo khoảng cách từ GPS hiện tại tới địa điểm của
  /// checkpoint (placeId -> tọa độ trong danh sách địa điểm).
  Future<void> _updateLocation(QuestCheckpoint cp) async {
    if (cp.placeId == null || cp.placeId!.isEmpty) {
      setState(() {
        _locError = 'Checkpoint này chưa gắn địa điểm nên không có gợi ý vị trí.';
        _distanceM = null;
      });
      return;
    }
    setState(() {
      _locLoading = true;
      _locError = null;
    });
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 8),
        ),
      );
      final places = await ref
          .read(exploreRepositoryProvider)
          .getPlaces();
      final place = places.where((p) => p.id == cp.placeId).firstOrNull;
      if (place == null) {
        setState(() {
          _locLoading = false;
          _locError = 'Không tìm thấy tọa độ địa điểm ${cp.placeId}.';
        });
        return;
      }
      final d = haversineMeters(
        pos.latitude,
        pos.longitude,
        place.lat,
        place.lng,
      );
      if (!mounted) return;
      setState(() {
        _locLoading = false;
        _distanceM = d;
        _measuredForCpId = cp.id;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locLoading = false;
        _locError = 'Không lấy được vị trí của bạn. Kiểm tra GPS rồi thử lại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(questProvider);
    final quest = widget.quest;
    final run = state.currentRun;
    final finished = run?.isFinished ?? false;
    final cp = finished
        ? null
        : ref.read(questProvider.notifier).currentCheckpoint;
    final total = quest.checkpoints.length;
    final idx = finished
        ? total
        : ref.read(questProvider.notifier).currentCheckpointIndex + 1;

    return Scaffold(
      appBar: AppBar(title: Text(quest.title)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: AppColors.onboardingLightBlue,
              child: ListTile(
                leading: const Icon(
                  LucideIcons.flame,
                  color: AppColors.accentPink,
                ),
                title: Text(
                  finished
                      ? 'Đã hoàn thành quest!'
                      : 'Checkpoint $idx/$total',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBackground,
                  ),
                ),
                subtitle: Text(
                  _distanceM != null &&
                          cp != null &&
                          _measuredForCpId == cp.id
                      ? hotColdLabel(_distanceM!)
                      : 'Quét QR tại địa điểm để qua checkpoint.',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            if (_locLoading) ...[
              const SizedBox(height: 12),
              const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ],
            if (_locError != null) ...[
              const SizedBox(height: 12),
              Text(
                _locError!,
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ],
            if (cp != null && cp.placeId != null && cp.placeId!.isNotEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _locLoading ? null : () => _updateLocation(cp),
                icon: const Icon(LucideIcons.navigation, size: 16),
                label: const Text('Tôi đang cách checkpoint bao xa?'),
              ),
            ],
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(
                state.error!,
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ],
            if (run == null && state.error == null) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ] else if (run == null) ...[
              // Bắt đầu lượt chơi thất bại (lỗi mạng/server): báo lỗi +
              // nút thử lại thay vì màn trắng.
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(questProvider.notifier).startRun(quest),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Thử lại'),
              ),
            ] else if (finished) ...[
              const SizedBox(height: 24),
              const Icon(
                LucideIcons.trophy,
                size: 64,
                color: Color(0xFFF59E0B),
              ),
              const SizedBox(height: 16),
              Text(
                'Chúc mừng! Bạn đã hoàn thành quest và nhận +${quest.rewardStars} sao.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                child: const Text('Về danh sách quest'),
              ),
            ] else if (cp != null) ...[
              const SizedBox(height: 18),
              Text(
                cp.question,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 12),
              if (cp.choices.isNotEmpty) ...[
                ...cp.choices.asMap().entries.map((e) {
                  final selected = _picked == e.key;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: finished
                          ? null
                          : () => setState(() => _picked = e.key),
                      leading: Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: selected
                            ? AppColors.accentPink
                            : AppColors.textMuted,
                      ),
                      title: Text(e.value),
                    ),
                  );
                }),
              ] else ...[
                TextField(
                  controller: _answerCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Câu trả lời của bạn',
                    hintText: 'Nhập đáp án...',
                  ),
                ),
                if (cp.hint != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Gợi ý: ${cp.hint}',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ],
              const Spacer(),
              if (state.lastHint != null) ...[
                Text(
                  state.lastHint!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting ? null : () => _scanQr(cp),
                      icon: const Icon(LucideIcons.qr_code),
                      label: const Text('Quét QR'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          (_submitting ||
                              (cp.choices.isNotEmpty && _picked == null) ||
                              (cp.choices.isEmpty &&
                                  _answerCtrl.text.trim().isEmpty))
                          ? null
                          : () {
                              if (cp.choices.isNotEmpty) {
                                _submitAnswer(cp.choices[_picked!]);
                              } else {
                                _submitAnswer(_answerCtrl.text.trim());
                                _answerCtrl.clear();
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentPink,
                      ),
                      child: Text(_submitting ? 'Đang gửi...' : 'Trả lời'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
