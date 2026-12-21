# Nébula

IA conversationnelle en Flutter/Dart, propulsée par l'API gratuite Gemini, avec comptes et historique via Supabase.

Identité visuelle : indigo `#14093A` + lilas `#C77DFF`. Tous les champs de saisie sont des pilules très arrondies.

## Mettre le projet sur GitHub

1. Dézippe `nebula.zip`. Tous les fichiers sont à plat, à la racine.
2. Envoie-les tels quels à la racine de ton dépôt (GitHub > Add file > Upload files).
3. Ajoute le fichier `build.yml` dans `.github/workflows/build.yml`.
4. À chaque push sur `main`, l'onglet **Actions** compile l'APK. Télécharge-le dans les **Artifacts** du run (`Nebula-apk`).

L'étape « Ranger les fichiers » de `build.yml` classe tout dans `lib/`, `assets/`, `supabase/`, `test/` avant la compilation, et génère le dossier `android/` si besoin.

## Supabase

Le projet Supabase `nebula` est déjà créé, avec le schéma appliqué (tables `conversations` et `messages`, sécurité par utilisateur). L'URL et la clé publique sont dans `app_config.dart`. `supabase_schema.sql` est fourni à titre de référence.

Dans Supabase > Authentication > Providers, garde Email activé. Désactive « Confirm email » si tu veux te connecter sans valider ton adresse.

## Fonctions

- Pièces jointes (📎) : images, PDF, texte/code, audio (10 Mo par fichier, 5 fichiers, 15 Mo au total). Les fichiers sont envoyés à Gemini mais pas sauvegardés dans Supabase, seul leur nom l'est.
- Dictée vocale (🎤) : la parole est transcrite dans le champ de saisie, en français si disponible.

## Gemini

La clé et le modèle sont dans `app_config.dart`. Le modèle par défaut est `gemini-flash-latest`, modifiable dans Réglages. Si le modèle est introuvable, Nébula en cherche un autre automatiquement.

## Structure après rangement

```
lib/main.dart
lib/core/        app_config, app_strings, app_theme, validators
lib/models/      message_model, conversation_model, attachment_model
lib/services/    gemini_service, auth_service, chat_repository, settings_service
lib/screens/     splash, auth_gate, auth, chat, settings
lib/widgets/     pill_text_field, nebula_button, nebula_background, message_bubble, typing_indicator, history_drawer
assets/icon/     icon.png
supabase/        supabase_schema.sql
test/            widget_test.dart
```
