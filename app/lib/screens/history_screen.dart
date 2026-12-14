import 'package:flutter/material.dart';
import '../models/history_item.dart';
import '../models/reframe_response.dart';
import '../screens/auth_screen.dart';
import '../services/api_reframing_service.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/cards/guest_history_banner.dart';
import '../widgets/cards/history_card.dart';

/// 📚 History & Favorites Screen Component (Dual-Mode: Cloud Sync & Offline Storage)
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  bool _showFavoritesOnly = false;
  bool _isLoading = true;
  List<HistoryItem> _historyItems = [];

  @override
  void initState() {
    super.initState();
    AuthService().addListener(_loadHistory);
    StorageService.historyRevision.addListener(_loadHistory);
    _loadHistory();
  }

  @override
  void dispose() {
    AuthService().removeListener(_loadHistory);
    StorageService.historyRevision.removeListener(_loadHistory);
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);


    if (AuthService().isAuthenticated) {
      // ☁️ Authenticated User: Fetch Cloud History from PostgreSQL Backend!
      final items = await ApiReframingService().fetchCloudHistory();
      if (!mounted) return;
      setState(() {
        _historyItems = items;
        _isLoading = false;
      });
    } else {
      // 🆓 Guest User: Load offline items from local device shared_preferences
      final items = await StorageService.loadHistoryItems();
      if (!mounted) return;
      setState(() {
        _historyItems = items;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleFavorite(HistoryItem item) async {
    setState(() {
      item.isFavorite = !item.isFavorite;
    });

    if (AuthService().isAuthenticated) {
      await ApiReframingService().toggleCloudFavorite(item.id);
    } else {
      await StorageService.toggleFavorite(item.id);
    }
  }

  Future<void> _deleteItem(HistoryItem item) async {
    setState(() {
      _historyItems.removeWhere((i) => i.id == item.id);
    });

    if (AuthService().isAuthenticated) {
      await ApiReframingService().deleteCloudRecord(item.id);
    } else {
      await StorageService.deleteHistoryItem(item.id);
    }
  }

  Future<void> _editLocalItem(HistoryItem item) async {
    final result = await showDialog<({String prompt, String reframed})>(
      context: context,
      builder: (ctx) => _EditReflectionDialog(
        initialPrompt: item.promptText,
        initialReframed: item.response.reframedText ?? '',
      ),
    );

    if (result != null) {
      final updated = HistoryItem(
        id: item.id,
        dateString: item.dateString,
        promptText: result.prompt.isNotEmpty ? result.prompt : item.promptText,
        response: ReframeResponse(
          isSafe: item.response.isSafe,
          safetyCategory: item.response.safetyCategory,
          reframedText: result.reframed,
          crisisTriggered: item.response.crisisTriggered,
          emergencyHotline: item.response.emergencyHotline,
        ),
        isFavorite: item.isFavorite,
      );
      await StorageService.updateHistoryItem(updated);
      await _loadHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayedItems = _showFavoritesOnly
        ? _historyItems.where((i) => i.isFavorite).toList()
        : _historyItems;

    final isAuth = AuthService().isAuthenticated;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAuth ? '☁️ Cloud History' : 'My Silver Linings'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: isAuth
            ? [
                IconButton(
                  tooltip: 'Sign Out',
                  icon: const Icon(Icons.logout, size: 20),
                  onPressed: () async {
                    await AuthService().signOut();
                    _loadHistory();
                  },
                ),
              ]
            : null,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
        child: Column(
          children: [
            // Mode Banner
            if (!isAuth) ...[
              GuestHistoryBanner(
                onSignInPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AuthScreen(
                        onAuthSuccess: () => Navigator.of(context).pop(),
                        onContinueAsGuest: () => Navigator.of(context).pop(),
                      ),
                    ),
                  );
                  _loadHistory();
                },
              ),
              const SizedBox(height: 12),
            ],

            // Filter Chips (All Saved vs Favorites)
            Row(
              children: [
                ChoiceChip(
                  key: const ValueKey('chip_filter_all'),
                  label: Text('All Saved (${_historyItems.length})'),
                  selected: !_showFavoritesOnly,
                  selectedColor: AppColors.primary,
                  onSelected: (_) => setState(() => _showFavoritesOnly = false),
                ),
                const SizedBox(width: 10),
                ChoiceChip(
                  key: const ValueKey('chip_filter_favorites'),
                  label: Text('♥ Favorites (${_historyItems.where((i) => i.isFavorite).length})'),
                  selected: _showFavoritesOnly,
                  selectedColor: AppColors.secondary,
                  onSelected: (_) => setState(() => _showFavoritesOnly = true),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // History Cards List View
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : displayedItems.isEmpty
                      ? const Center(
                          child: Text(
                            'No saved silver linings yet.',
                            style: AppTypography.subtitle,
                          ),
                        )
                      : ListView.separated(
                          itemCount: displayedItems.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final item = displayedItems[index];
                            return HistoryCard(
                              item: item,
                              onToggleFavorite: () => _toggleFavorite(item),
                              onDelete: () => _deleteItem(item),
                              onEdit: isAuth ? null : () => _editLocalItem(item),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditReflectionDialog extends StatefulWidget {
  final String initialPrompt;
  final String initialReframed;

  const _EditReflectionDialog({
    required this.initialPrompt,
    required this.initialReframed,
  });

  @override
  State<_EditReflectionDialog> createState() => _EditReflectionDialogState();
}

class _EditReflectionDialogState extends State<_EditReflectionDialog> {
  late final TextEditingController _promptController;
  late final TextEditingController _reframedController;

  @override
  void initState() {
    super.initState();
    _promptController = TextEditingController(text: widget.initialPrompt);
    _reframedController = TextEditingController(text: widget.initialReframed);
  }

  @override
  void dispose() {
    _promptController.dispose();
    _reframedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text(
        'Edit Saved Reflection',
        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('edit_reflection_prompt_field'),
              controller: _promptController,
              maxLines: 2,
              style: AppTypography.body,
              decoration: InputDecoration(
                labelText: 'Original thought',
                labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('edit_reflection_reframed_field'),
              controller: _reframedController,
              maxLines: 4,
              style: AppTypography.body,
              decoration: InputDecoration(
                labelText: 'AI-assisted perspective (editable)',
                labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop((
            prompt: _promptController.text.trim(),
            reframed: _reframedController.text.trim(),
          )),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
