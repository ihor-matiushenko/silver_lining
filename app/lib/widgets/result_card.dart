import 'package:flutter/material.dart';
import '../models/reframe_response.dart';
import 'cards/crisis_shield_card.dart';
import 'cards/error_feedback_card.dart';
import 'cards/policy_refusal_card.dart';
import 'cards/reframed_perspective_card.dart';

/// 🎯 Declarative Router Component that delegates to single-responsibility styled cards.
class ResultCard extends StatelessWidget {
  final ReframeResponse response;
  final String? originalPrompt;

  const ResultCard({
    super.key,
    required this.response,
    this.originalPrompt,
  });

  @override
  Widget build(BuildContext context) {
    if (response.crisisTriggered) {
      return CrisisShieldCard(
        key: const ValueKey('card_crisis_shield'),
        hotlinePhone: response.emergencyHotline ?? '988',
      );
    }

    if (response.isError) {
      return ErrorFeedbackCard(
        key: const ValueKey('card_error_feedback'),
        response: response,
        originalPrompt: originalPrompt,
      );
    }

    if (!response.isSafe) {
      return const PolicyRefusalCard(
        key: ValueKey('card_policy_refusal'),
      );
    }

    return ReframedPerspectiveCard(
      key: const ValueKey('card_perspective_result'),
      text: response.reframedText ?? '',
      originalPrompt: originalPrompt,
    );
  }
}
