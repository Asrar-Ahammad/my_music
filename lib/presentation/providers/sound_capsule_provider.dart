import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../data/services/listening_history_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/sound_capsule_repository.dart';
import '../../domain/models/sound_capsule_stats.dart';

/// State for the Sound Capsule provider.
class SoundCapsuleState {
  final List<SoundCapsuleStats> monthlyCapsules;
  final SoundCapsuleStats? stats;
  final bool isLoading;
  final String? error;
  final CapsulePeriod selectedPeriod;
  final DateTime selectedDate; // month or week start
  final List<DateTime> availableMonths;

  const SoundCapsuleState({
    this.monthlyCapsules = const [],
    this.stats,
    this.isLoading = false,
    this.error,
    required this.selectedPeriod,
    required this.selectedDate,
    this.availableMonths = const [],
  });

  SoundCapsuleState copyWith({
    List<SoundCapsuleStats>? monthlyCapsules,
    SoundCapsuleStats? stats,
    bool? isLoading,
    String? error,
    CapsulePeriod? selectedPeriod,
    DateTime? selectedDate,
    List<DateTime>? availableMonths,
  }) {
    return SoundCapsuleState(
      monthlyCapsules: monthlyCapsules ?? this.monthlyCapsules,
      stats: stats ?? this.stats,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      selectedDate: selectedDate ?? this.selectedDate,
      availableMonths: availableMonths ?? this.availableMonths,
    );
  }
}

/// Riverpod notifier that drives the Sound Capsule screen.
class SoundCapsuleNotifier extends Notifier<SoundCapsuleState> {
  final _history = ListeningHistoryService();
  int _generation = 0;
  @override
  SoundCapsuleState build() {
    final subscription = _history.changes.listen((_) => loadStats());
    ref.onDispose(subscription.cancel);
    final now = DateTime.now();
    Future.microtask(loadStats);
    return SoundCapsuleState(
      isLoading: true,
      selectedPeriod: CapsulePeriod.monthly,
      selectedDate: DateTime(now.year, now.month),
    );
  }

  Future<void> loadStats() async {
    if (!ref.mounted) return;
    final generation = ++_generation;
    try {
      final query = (
        _history.getAllEvents(),
        state.selectedDate,
        state.selectedPeriod,
      );
      final (months, selected) = query.$1.length < 250
          ? buildCapsules(query)
          : await compute(buildCapsules, query);
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(
        isLoading: false,
        stats: selected,
        monthlyCapsules: months,
        availableMonths: months.map((m) => m.periodStart).toList(),
      );
    } catch (e) {
      if (ref.mounted && generation == _generation) {
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to load stats: $e',
        );
      }
    }
  }

  Future<void> switchPeriod(CapsulePeriod period) async {
    if (state.selectedPeriod == period) return;
    state = state.copyWith(selectedPeriod: period);
    await loadStats();
  }

  Future<void> selectMonth(DateTime month) async {
    state = state.copyWith(
      selectedPeriod: CapsulePeriod.monthly,
      selectedDate: DateTime(month.year, month.month),
    );
    await loadStats();
  }

  Future<void> selectWeek(DateTime weekStart) async {
    state = state.copyWith(
      selectedPeriod: CapsulePeriod.weekly,
      selectedDate: weekStart,
    );
    await loadStats();
  }

  void goToPreviousPeriod() {
    final current = state.selectedDate;
    if (state.selectedPeriod == CapsulePeriod.monthly) {
      selectMonth(DateTime(current.year, current.month - 1));
    } else {
      selectWeek(DateTime(current.year, current.month, current.day - 7));
    }
  }

  void goToNextPeriod() {
    final now = DateTime.now();
    final current = state.selectedDate;
    if (state.selectedPeriod == CapsulePeriod.monthly) {
      final next = DateTime(current.year, current.month + 1);
      if (next.isBefore(DateTime(now.year, now.month + 1))) {
        selectMonth(next);
      }
    } else {
      final next = DateTime(current.year, current.month, current.day + 7);
      if (next.isBefore(now)) selectWeek(next);
    }
  }

  bool get canGoNext {
    final now = DateTime.now();
    final current = state.selectedDate;
    if (state.selectedPeriod == CapsulePeriod.monthly) {
      return current.year < now.year ||
          (current.year == now.year && current.month < now.month);
    }
    return DateTime(current.year, current.month, current.day + 7).isBefore(now);
  }
}

final soundCapsuleProvider =
    NotifierProvider.autoDispose<SoundCapsuleNotifier, SoundCapsuleState>(
      SoundCapsuleNotifier.new,
    );
