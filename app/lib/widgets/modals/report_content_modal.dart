import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../services/api_reframing_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Payload object passed when submitting an in-app AI issue report.
class AiIssueReportPayload {
  final String reason;
  final String? comment;
  final String affectedFeature;
  final String appVersion;
  final String? aiOutputExcerpt;
  final String? originalPromptExcerpt;
  final String? reframeId;

  const AiIssueReportPayload({
    required this.reason,
    this.comment,
    required this.affectedFeature,
    required this.appVersion,
    this.aiOutputExcerpt,
    this.originalPromptExcerpt,
    this.reframeId,
  });
}

/// 🚩 ReportContentModal: Privacy-first user-facing AI issue & objectionable content
/// reporting sheet (Apple Guideline 1.2 & Google Play AI-Generated Content Policy).
///
/// Privacy invariants:
/// - By default, ALL optional content attachments are OFF; only `reason`, optional
///   `comment`, `affected_feature`, and `app_version` are sent.
/// - Users can optionally attach visible, editable excerpts of AI output and/or their
///   original thought and review exactly what will be transmitted before sending.
/// - Cancelling sends nothing. Offline/failed submissions stay open and offer Retry
///   without background submission.
class ReportContentModal extends StatefulWidget {
  final String? contentSnippet;
  final String? originalPrompt;
  final String affectedFeature;
  final String? reframeId;
  final Future<bool> Function(AiIssueReportPayload payload)? onSubmitOverride;

  const ReportContentModal({
    super.key,
    this.contentSnippet,
    this.originalPrompt,
    this.affectedFeature = 'reframe_result',
    this.reframeId,
    this.onSubmitOverride,
  });

  static Future<void> show(
    BuildContext context, {
    String? contentSnippet,
    String? originalPrompt,
    String affectedFeature = 'reframe_result',
    String? reframeId,
    Future<bool> Function(AiIssueReportPayload payload)? onSubmitOverride,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReportContentModal(
        contentSnippet: contentSnippet,
        originalPrompt: originalPrompt,
        affectedFeature: affectedFeature,
        reframeId: reframeId,
        onSubmitOverride: onSubmitOverride,
      ),
    );
  }

  @override
  State<ReportContentModal> createState() => _ReportContentModalState();
}

class _ReportContentModalState extends State<ReportContentModal> {
  final _detailsController = TextEditingController();
  late final TextEditingController _aiOutputController;
  late final TextEditingController _promptController;

  String _selectedReason = 'inaccurate';
  bool _includeAiOutput = false;
  bool _includeOriginalPrompt = false;
  bool _isSubmitting = false;
  String? _submitError;

  static const Map<String, String> _reasons = {
    'inaccurate': '❓ Inaccurate or unhelpful perspective',
    'tone_mismatch': '🎯 Wrong tone or off-topic suggestion',
    'harmful': '🚨 Harmful or dangerous advice',
    'offensive': '⚠️ Offensive or inappropriate output',
    'other': '💬 Other issue',
  };

  @override
  void initState() {
    super.initState();
    _aiOutputController = TextEditingController(text: widget.contentSnippet ?? '');
    _promptController = TextEditingController(text: widget.originalPrompt ?? '');
    _detailsController.addListener(_onFieldsChanged);
    _aiOutputController.addListener(_onFieldsChanged);
    _promptController.addListener(_onFieldsChanged);
  }

  void _onFieldsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _detailsController.dispose();
    _aiOutputController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  bool get _hasAiOutputOption =>
      widget.contentSnippet != null && widget.contentSnippet!.trim().isNotEmpty;

  bool get _hasOriginalPromptOption =>
      widget.originalPrompt != null && widget.originalPrompt!.trim().isNotEmpty;

  AiIssueReportPayload _buildPayload() {
    final trimmedComment = _detailsController.text.trim();
    final trimmedAiExcerpt = _includeAiOutput ? _aiOutputController.text.trim() : '';
    final trimmedPromptExcerpt =
        _includeOriginalPrompt ? _promptController.text.trim() : '';

    return AiIssueReportPayload(
      reason: _selectedReason,
      comment: trimmedComment.isNotEmpty ? trimmedComment : null,
      affectedFeature: widget.affectedFeature,
      appVersion: AppConfig.appVersion,
      aiOutputExcerpt: trimmedAiExcerpt.isNotEmpty ? trimmedAiExcerpt : null,
      originalPromptExcerpt:
          trimmedPromptExcerpt.isNotEmpty ? trimmedPromptExcerpt : null,
      reframeId: widget.reframeId,
    );
  }

  Future<void> _handleSubmit() async {
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final payload = _buildPayload();
    bool success = false;
    try {
      if (widget.onSubmitOverride != null) {
        success = await widget.onSubmitOverride!(payload);
      } else {
        success = await ApiReframingService().submitReport(
          reason: payload.reason,
          details: payload.comment,
          affectedFeature: payload.affectedFeature,
          appVersion: payload.appVersion,
          contentSnippet: payload.aiOutputExcerpt,
          originalPromptSnippet: payload.originalPromptExcerpt,
          reframeId: payload.reframeId,
        );
      }
    } catch (_) {
      success = false;
    }

    if (!mounted) return;

    if (success) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Row(
            children: const [
              Icon(Icons.check_circle, color: AppColors.success, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Report sent. Our support team will review this issue.',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      setState(() {
        _isSubmitting = false;
        _submitError =
            'Could not send report. If you are offline, check your connection and tap Retry. Nothing is sent in the background.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final previewPayload = _buildPayload();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Material(
        key: const ValueKey('report_ai_issue_modal'),
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Modal Drag Handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Title Header
              Row(
                children: const [
                  Icon(Icons.flag_rounded, color: AppColors.warning, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Report AI issue',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Tell us what went wrong. By default, no personal thought or AI output is attached unless you choose to include it below.',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 14),

              // Reason Selector
              const Text(
                'Reason for report',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              ..._reasons.entries.map((entry) {
                final isSelected = _selectedReason == entry.key;
                return GestureDetector(
                  key: ValueKey('report_reason_${entry.key}'),
                  onTap: () => setState(() => _selectedReason = entry.key),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary.withValues(alpha: 0.2)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppColors.primary : Colors.white12,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.value,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white70,
                              fontWeight:
                                  isSelected ? FontWeight.bold : FontWeight.normal,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (isSelected)
                          const Icon(
                            Icons.check_circle,
                            color: AppColors.primary,
                            size: 18,
                          ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),

              // Optional Comment
              TextField(
                key: const ValueKey('report_comment_field'),
                controller: _detailsController,
                maxLines: 2,
                style: AppTypography.body,
                decoration: InputDecoration(
                  hintText: 'Optional comment (e.g. what you expected)...',
                  hintStyle: AppTypography.bodyMuted,
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Optional User-Controlled Attachments (OFF by default)
              if (_hasAiOutputOption || _hasOriginalPromptOption) ...[
                const Text(
                  'Optional attachments (off by default)',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              if (_hasAiOutputOption) ...[
                CheckboxListTile(
                  key: const ValueKey('checkbox_attach_ai_output'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primary,
                  value: _includeAiOutput,
                  title: const Text(
                    'Include editable excerpt of AI output',
                    style: TextStyle(color: Colors.white, fontSize: 12.5),
                  ),
                  onChanged: (val) =>
                      setState(() => _includeAiOutput = val ?? false),
                ),
                if (_includeAiOutput) ...[
                  TextField(
                    key: const ValueKey('field_editable_ai_excerpt'),
                    controller: _aiOutputController,
                    maxLines: 3,
                    style: AppTypography.body.copyWith(fontSize: 12.5),
                    decoration: InputDecoration(
                      labelText: 'AI output excerpt (you can edit or redact)',
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 11.5),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
              if (_hasOriginalPromptOption) ...[
                CheckboxListTile(
                  key: const ValueKey('checkbox_attach_original_prompt'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primary,
                  value: _includeOriginalPrompt,
                  title: const Text(
                    'Include editable excerpt of my original thought',
                    style: TextStyle(color: Colors.white, fontSize: 12.5),
                  ),
                  onChanged: (val) =>
                      setState(() => _includeOriginalPrompt = val ?? false),
                ),
                if (_includeOriginalPrompt) ...[
                  TextField(
                    key: const ValueKey('field_editable_prompt_excerpt'),
                    controller: _promptController,
                    maxLines: 2,
                    style: AppTypography.body.copyWith(fontSize: 12.5),
                    decoration: InputDecoration(
                      labelText: 'Original thought excerpt (you can edit or redact)',
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 11.5),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],

              const SizedBox(height: 8),

              // Pre-Send Review Summary (Shows EXACTLY what will be transmitted)
              Container(
                key: const ValueKey('report_payload_preview_box'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'What will be included in this report:',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• Reason: ${previewPayload.reason}\n'
                      '• Affected feature: ${previewPayload.affectedFeature}\n'
                      '• App version: ${previewPayload.appVersion}'
                      '${previewPayload.comment != null ? '\n• Comment: included' : ''}'
                      '${previewPayload.aiOutputExcerpt != null ? '\n• AI output excerpt: included (user-reviewed)' : ''}'
                      '${previewPayload.originalPromptExcerpt != null ? '\n• Original thought excerpt: included (user-reviewed)' : ''}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                    if (previewPayload.aiOutputExcerpt == null &&
                        previewPayload.originalPromptExcerpt == null) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'No personal thought or AI output will be sent.',
                        style: TextStyle(
                          color: AppColors.success,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Offline / Submission Failure Error Banner with Retry
              if (_submitError != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const ValueKey('report_submit_error_banner'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.danger.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.wifi_off_rounded, color: AppColors.danger, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _submitError!,
                          style: const TextStyle(color: Colors.white, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Action Buttons (Cancel sends nothing; explicit Send report / Retry)
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      key: const ValueKey('btn_cancel_report'),
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      key: const ValueKey('btn_send_report'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Icon(
                              _submitError != null
                                  ? Icons.refresh_rounded
                                  : Icons.send_rounded,
                              size: 16,
                            ),
                      label: Text(
                        _isSubmitting
                            ? 'Sending...'
                            : (_submitError != null ? 'Retry' : 'Send report'),
                      ),
                      onPressed: _isSubmitting ? null : _handleSubmit,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
