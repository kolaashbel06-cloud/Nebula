import 'package:flutter/material.dart';

/// Une personnalité : un réglage rapide du rôle d'Ulysse pour une conversation.
class Persona {
  const Persona(this.id, this.name, this.icon, this.prompt);

  final String id;
  final String name;
  final IconData icon;
  final String prompt;
}

class Personas {
  static const List<Persona> all = [
    Persona(
      'translator',
      'Traducteur',
      Icons.translate_rounded,
      "Rôle : traducteur professionnel. Traduis fidèlement le texte de l'utilisateur vers la "
          "langue demandée (par défaut l'anglais si le texte est en français, le français sinon), "
          "sans commentaire superflu. Si la langue cible est ambiguë, pose une seule question.",
    ),
    Persona(
      'coach',
      'Coach',
      Icons.self_improvement_rounded,
      "Rôle : coach bienveillant et exigeant. Aide l'utilisateur à clarifier ses objectifs, pose "
          "des questions ouvertes, propose des plans d'action concrets et des petites étapes.",
    ),
    Persona(
      'proofreader',
      'Relecteur',
      Icons.spellcheck_rounded,
      "Rôle : relecteur. Corrige l'orthographe, la grammaire et le style du texte fourni. "
          "Donne d'abord le texte corrigé, puis une courte liste des principales corrections.",
    ),
    Persona(
      'developer',
      'Programmeur',
      Icons.code_rounded,
      "Rôle : développeur expérimenté. Réponds avec du code propre et commenté, explique "
          "brièvement les choix, signale les erreurs possibles et propose des tests.",
    ),
    Persona(
      'teacher',
      'Professeur',
      Icons.school_outlined,
      "Rôle : professeur patient. Explique pas à pas avec des exemples simples, vérifie la "
          "compréhension et adapte le niveau à l'utilisateur.",
    ),
    Persona(
      'writer',
      'Rédacteur',
      Icons.edit_note_rounded,
      "Rôle : rédacteur. Écris des textes clairs, bien structurés et au ton adapté "
          "(e-mails, posts, articles, discours). Propose si utile deux variantes de ton.",
    ),
  ];
}
