import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';

class _QuestItem {
  const _QuestItem({
    required this.id,
    required this.title,
    required this.city,
    required this.difficulty,
    required this.rewardStars,
    required this.question,
    required this.choices,
    required this.correctIndex,
  });

  final String id;
  final String title;
  final String city;
  final String difficulty;
  final int rewardStars;
  final String question;
  final List<String> choices;
  final int correctIndex;
}

/// Quest (Trò chơi truy tìm) theo mục 4.8 đặc tả (mock).
class QuestListScreen extends StatelessWidget {
  const QuestListScreen({super.key});

  static const _quests = [
    _QuestItem(
      id: 'q_hn_1',
      title: 'Bí ẩn 36 Phố Phường',
      city: 'Hà Nội',
      difficulty: 'Dễ',
      rewardStars: 15,
      question: 'Tháp Rùa nằm trên hồ nào ở trung tâm Hà Nội?',
      choices: ['Hồ Tây', 'Hồ Hoàn Kiếm', 'Hồ Trúc Bạch'],
      correctIndex: 1,
    ),
    _QuestItem(
      id: 'q_hue_1',
      title: 'Dấu ấn Cố Đô Huế',
      city: 'Huế',
      difficulty: 'Trung bình',
      rewardStars: 25,
      question: 'Ngôi chùa nổi tiếng 7 tầng bên sông Hương là chùa nào?',
      choices: ['Chùa Thiên Mụ', 'Chùa Từ Đàm', 'Chùa Huyền Không'],
      correctIndex: 0,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quest Truy Tìm')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _quests.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final q = _quests[i];
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                child: const Icon(LucideIcons.trophy, color: Color(0xFFF59E0B)),
              ),
              title: Text(
                q.title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${q.city} · Độ khó: ${q.difficulty} · Thưởng +${q.rewardStars} sao',
              ),
              trailing: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _QuestPlayScreen(quest: q),
                  ),
                ),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                child: const Text('Chơi'),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuestPlayScreen extends StatefulWidget {
  const _QuestPlayScreen({required this.quest});

  final _QuestItem quest;

  @override
  State<_QuestPlayScreen> createState() => _QuestPlayScreenState();
}

class _QuestPlayScreenState extends State<_QuestPlayScreen> {
  int? _picked;
  bool _completed = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.quest;
    return Scaffold(
      appBar: AppBar(title: Text(q.title)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: AppColors.onboardingLightBlue,
              child: const ListTile(
                leading: Icon(LucideIcons.flame, color: AppColors.accentPink),
                title: Text(
                  'Gợi ý Nóng/Lạnh: Rất gần (cách 45m)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBackground,
                  ),
                ),
                subtitle: Text(
                  'Checkpoint 1/1 · AR & QR sẵn sàng (Mock)',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              q.question,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            const SizedBox(height: 12),
            ...q.choices.asMap().entries.map((e) {
              final selected = _picked == e.key;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: _completed
                      ? null
                      : () => setState(() => _picked = e.key),
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: selected ? AppColors.accentPink : AppColors.textMuted,
                  ),
                  title: Text(e.value),
                ),
              );
            }),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        showTopAppToast(context, 'Đã quét mã QR checkpoint'),
                    icon: const Icon(LucideIcons.qr_code),
                    label: const Text('Quét QR'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _picked == null || _completed
                        ? null
                        : () {
                            if (_picked == q.correctIndex) {
                              setState(() => _completed = true);
                              showTopAppToast(
                                context,
                                'Chính xác! +${q.rewardStars} sao',
                              );
                            } else {
                              showTopAppToast(
                                context,
                                'Chưa đúng, thử lại nhé!',
                              );
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accentPink,
                    ),
                    child: Text(_completed ? 'Đã hoàn thành' : 'Trả lời'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
