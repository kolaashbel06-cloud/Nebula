import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Statistiques d'un mois d'utilisation de Nébula.
class RetroData {
  const RetroData({
    required this.start,
    required this.end,
    required this.conversations,
    required this.messages,
    required this.convsPerDay,
    required this.msgsPerDay,
    required this.activeDay,
    required this.peakHour,
    required this.titles,
  });

  final DateTime start;
  final DateTime end; // dernier jour pris en compte
  final int conversations;
  final int messages;
  final List<int> convsPerDay;
  final List<int> msgsPerDay;
  final String? activeDay;
  final int? peakHour;
  final List<String> titles;
}

class RetrospectiveService {
  SupabaseClient get _db => Supabase.instance.client;

  static const List<String> _weekdays = [
    'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche',
  ];

  Future<RetroData> load(DateTime monthStart) async {
    final next = DateTime(monthStart.year, monthStart.month + 1, 1);
    final days = DateUtils.getDaysInMonth(monthStart.year, monthStart.month);
    final from = monthStart.toUtc().toIso8601String();
    final to = next.toUtc().toIso8601String();

    final convRows = await _db
        .from('conversations')
        .select('title, created_at')
        .gte('created_at', from)
        .lt('created_at', to)
        .order('created_at');
    final msgRows = await _db
        .from('messages')
        .select('created_at, role')
        .gte('created_at', from)
        .lt('created_at', to)
        .limit(5000);

    final convsPerDay = List<int>.filled(days, 0);
    final msgsPerDay = List<int>.filled(days, 0);
    final weekdayCounts = List<int>.filled(7, 0);
    final hourCounts = List<int>.filled(24, 0);
    final titles = <String>[];

    for (final r in convRows) {
      final dt = DateTime.parse(r['created_at'].toString()).toLocal();
      if (dt.day >= 1 && dt.day <= days) convsPerDay[dt.day - 1]++;
      titles.add((r['title'] ?? '').toString());
    }
    var messages = 0;
    for (final r in msgRows) {
      final dt = DateTime.parse(r['created_at'].toString()).toLocal();
      messages++;
      if (dt.day >= 1 && dt.day <= days) msgsPerDay[dt.day - 1]++;
      if (r['role'] == 'user') {
        weekdayCounts[dt.weekday - 1]++;
        hourCounts[dt.hour]++;
      }
    }

    String? activeDay;
    final maxDay = weekdayCounts.fold<int>(0, (a, b) => a > b ? a : b);
    if (maxDay > 0) activeDay = _weekdays[weekdayCounts.indexOf(maxDay)];

    int? peakHour;
    final maxHour = hourCounts.fold<int>(0, (a, b) => a > b ? a : b);
    if (maxHour > 0) peakHour = hourCounts.indexOf(maxHour);

    final today = DateTime.now();
    final endDay = (today.year == monthStart.year && today.month == monthStart.month)
        ? today
        : DateTime(monthStart.year, monthStart.month, days);

    return RetroData(
      start: monthStart,
      end: endDay,
      conversations: convRows.length,
      messages: messages,
      convsPerDay: convsPerDay,
      msgsPerDay: msgsPerDay,
      activeDay: activeDay,
      peakHour: peakHour,
      titles: titles,
    );
  }
}
