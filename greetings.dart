import 'dart:math';

/// Phrases d'accueil qui changent selon l'heure, parfois avec le prénom.
class Greetings {
  static final Random _rnd = Random();

  static const List<String> _night = [
    "C'est une séance d'impro nocturne.",
    'Les idées de minuit sont les meilleures.',
    'La nuit porte conseil, on essaie ?',
    'Insomnie créative en vue ?',
    'Le monde dort, nous on réfléchit.',
    'Encore debout, {name} ?',
    'Une pensée de nuit, {name} ?',
  ];

  static const List<String> _morning = [
    'Un café, une idée.',
    'Le matin, tout est encore possible.',
    'On commence par quoi ce matin ?',
    'Une belle journée qui démarre.',
    'Bonjour {name}.',
    'Bien dormi, {name} ?',
    'Belle matinée, {name} !',
  ];

  static const List<String> _afternoon = [
    'Une pause qui a de l\'allure.',
    "L'après-midi est à nous.",
    'Quoi de neuf sous le soleil ?',
    "On s'y met ?",
    'Content de te voir, {name}.',
    'Alors {name}, on fait quoi ?',
  ];

  static const List<String> _evening = [
    'La soirée commence bien.',
    'On refait le monde ?',
    'Une idée pour ce soir ?',
    'Le calme du soir inspire.',
    'Bonsoir {name}.',
    'Quoi de beau ce soir, {name} ?',
  ];

  static const List<String> _generic = [
    "Qu'est-ce qui te trotte dans la tête ?",
    'Par où on commence ?',
    'Dis-moi tout.',
    "Je t'écoute.",
    "Je t'écoute, {name}.",
    'Alors {name}, une idée ?',
  ];

  static List<String> _forHour(int h) {
    if (h < 5) return _night;
    if (h < 12) return _morning;
    if (h < 18) return _afternoon;
    return _evening;
  }

  static String pick(String? name) {
    final n = (name ?? '').trim();
    final pool = [..._forHour(DateTime.now().hour), ..._generic];
    final named = pool.where((s) => s.contains('{name}')).toList();
    final plain = pool.where((s) => !s.contains('{name}')).toList();
    final useName = n.isNotEmpty && named.isNotEmpty && _rnd.nextDouble() < 0.4;
    final list = useName ? named : plain;
    return list[_rnd.nextInt(list.length)].replaceAll('{name}', n);
  }
}
