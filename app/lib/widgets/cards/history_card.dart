import 'package:flutter/material.dart';
import '../../models/history_item.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../glass_card.dart';
import '../modals/report_content_modal.dart';

/// 📜 HistoryCard: Reusable card component displaying a single saved reframed perspective
/// Preserves the original user input, labels the AI-assisted suggestion, allows editing
/// saved reflections, and exposes privacy-first "Report AI issue".
class HistoryCard extends StatelessWidget {
  final HistoryItem item;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;

  const HistoryCard({
    super.key,
    required this.item,
    required this.onToggleFavorite,
    required this.onDelete,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: item.isFavorite ? AppColors.secondary : AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(item.dateString, style: AppTypography.subtitle),
              Row(
                children: [
                  if (onEdit != null)
                    IconButton(
                      key: const ValueKey('btn_edit_history_item'),
                      tooltip: 'Edit reflection',
                      icon: const Icon(Icons.edit_outlined, color: Colors.white54, size: 19),
                      onPressed: onEdit,
                    ),
                  IconButton(
                    key: const ValueKey('btn_report_history_item'),
                    tooltip: 'Report AI issue',
                    icon: const Icon(Icons.flag_outlined, color: Colors.white54, size: 19),
                    onPressed: () => ReportContentModal.show(
                      context,
                      contentSnippet: item.response.reframedText,
                      originalPrompt: item.promptText,
                      affectedFeature: 'history_review',
                      reframeId: item.id,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('btn_favorite_toggle'),
                    icon: Icon(
                      item.isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: item.isFavorite ? AppColors.secondary : Colors.grey,
                      size: 20,
                    ),
                    onPressed: onToggleFavorite,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.grey, size: 20),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
          Text('"${item.promptText}"', style: AppTypography.titleBold),
          const SizedBox(height: 8),
          Text(item.response.reframedText ?? '', style: AppTypography.bodyMuted),
          const SizedBox(height: 10),
          const Text(
            'AI-assisted suggestion • Review critically',
            style: TextStyle(color: Colors.white38, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
