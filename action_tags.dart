import 'dart:convert';

/// Une action à faire sur le téléphone (alarme, minuteur, événement d'agenda).
class PhoneAction {
  PhoneAction(this.type, this.data);

  final String type;
  final Map<String, dynamic> data;
  bool done = false;

  static String _two(int n) => n.toString().padLeft(2, '0');

  String get _label => (data['label'] ?? data['title'] ?? '').toString().trim();

  String get title {
    switch (type) {
      case 'alarm':
        return 'Alarme à ${_two(_int('hour'))}:${_two(_int('minute'))}';
      case 'timer':
        final s = _int('seconds');
        if (s >= 3600) return 'Minuteur de ${s ~/ 3600} h ${_two((s % 3600) ~/ 60)} min';
        if (s >= 60) return 'Minuteur de ${s ~/ 60} min${s % 60 > 0 ? ' ${s % 60} s' : ''}';
        return 'Minuteur de $s s';
      default:
        final d = DateTime.tryParse((data['start'] ?? '').toString());
        final when = d == null
            ? ''
            : ' · ${_two(d.day)}/${_two(d.month)} à ${_two(d.hour)}:${_two(d.minute)}';
        return 'Événement$when';
    }
  }

  String get subtitle => _label;

  int _int(String key) {
    final v = data[key];
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }

  /// Arguments envoyés au code Android.
  Map<String, dynamic> toChannel() {
    switch (type) {
      case 'alarm':
        return {
          'type': 'alarm',
          'hour': _int('hour').clamp(0, 23),
          'minute': _int('minute').clamp(0, 59),
          'label': _label,
        };
      case 'timer':
        return {'type': 'timer', 'seconds': _int('seconds'), 'label': _label};
      default:
        final start = DateTime.tryParse((data['start'] ?? '').toString()) ?? DateTime.now();
        final end = DateTime.tryParse((data['end'] ?? '').toString()) ??
            start.add(const Duration(hours: 1));
        return {
          'type': 'event',
          'title': (data['title'] ?? 'Rappel').toString(),
          'begin': start.millisecondsSinceEpoch,
          'end': end.millisecondsSinceEpoch,
          'location': (data['location'] ?? '').toString(),
          'description': (data['description'] ?? '').toString(),
        };
    }
  }
}

/// Balises <action>{json}</action> ajoutées par le modèle, retirées de l'affichage.
class ActionTags {
  static final RegExp _complete =
      RegExp(r'<action>(.*?)</action>', dotAll: true, caseSensitive: false);
  static const String _open = '<action';

  static String clean(String s) {
    var t = s.replaceAll(_complete, '');
    final i = t.toLowerCase().indexOf(_open);
    if (i >= 0) t = t.substring(0, i);
    for (var k = _open.length; k >= 1; k--) {
      if (t.toLowerCase().endsWith(_open.substring(0, k))) {
        t = t.substring(0, t.length - k);
        break;
      }
    }
    return t.trimRight();
  }

  static List<PhoneAction> extract(String s) {
    final out = <PhoneAction>[];
    for (final m in _complete.allMatches(s)) {
      try {
        final json = jsonDecode((m.group(1) ?? '').trim());
        if (json is! Map<String, dynamic>) continue;
        final type = (json['type'] ?? '').toString();
        if (type == 'alarm' && json['hour'] != null && json['minute'] != null) {
          out.add(PhoneAction(type, json));
        } else if (type == 'timer' && json['seconds'] != null) {
          out.add(PhoneAction(type, json));
        } else if (type == 'event' &&
            json['title'] != null &&
            DateTime.tryParse((json['start'] ?? '').toString()) != null) {
          out.add(PhoneAction(type, json));
        }
      } catch (_) {}
    }
    return out;
  }
}
