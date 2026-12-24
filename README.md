# Ulysse

IA conversationnelle en Flutter/Dart, avec une API gratuite compatible OpenAI (OpenRouter par défaut), des comptes et un historique via Supabase.

Identité visuelle : bleu marine `#020B4D` + blanc (tirés de l'icône), thème clair, sombre ou système, police serif par défaut. Les champs de saisie sont des pilules très arrondies.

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

- Création d'images (Cloudflare Workers AI, FLUX schnell, gratuit) : + > Créer une image, ou « génère une image de… ». Identifiant de compte et jeton à saisir dans Paramètres > Capacités. L'analyse d'images essaie plusieurs modèles gratuits capables de voir.
- Blocs de code façon ChatGPT (langage, copier, plein écran avec aperçu HTML), vignettes pour les pièces jointes, appui long sur un message (copier, sélectionner, modifier, partager).
- Réponse en arrière-plan : si tu quittes l'appli pendant qu'Ulysse écrit, un service Android (notification discrète « Ulysse écrit sa réponse… ») garde l'appli active, puis une notification t'annonce la réponse. Fichiers Android : MainActivity.kt, KeepAliveService.kt, UlysseNotif.kt, ic_stat_ulysse.xml (rangés par le workflow). Limite : si tu fermes l'appli en la balayant dans les applis récentes, la réponse s'arrête (il faudrait alors un serveur + FCM).
- Mémoire à long terme : Ulysse retient ce que tu lui confies (ou ce que tu lui demandes avec « souviens-toi que… ») et s'en sert dans toutes les conversations. Gérable dans Paramètres > Mémoire.
- Menu façon Claude : Conversations (avec recherche), Rétrospective du mois, récents triables, profil et nouvelle conversation.
- Paramètres en sous-pages : Compte, Apparence, Votre Ulysse (prénom, instructions), Capacités, Confidentialité, Application (retour haptique, verrouillage par code), Voix et dictée.
- Recherche web (+ > Recherche web) avec sources cliquables : fonctionne sans clé grâce à Tavily (quota gratuit), clé gratuite optionnelle dans Réglages.
- Bouton + : prendre une photo, ajouter des photos ou des fichiers.
- Choix du modèle depuis le chat, bouton stop, régénérer une réponse, renommer une conversation.
- Réglages > Apparence : thème clair / sombre / système et style de police.
- Pièces jointes : images et fichiers texte/code (10 Mo par fichier, 5 fichiers, 15 Mo au total). Les fichiers sont envoyés au modèle mais pas sauvegardés dans Supabase, seul leur nom l'est.
- Dictée vocale (🎤) : la parole est transcrite dans le champ de saisie, en français si disponible.

## Fournisseur d'IA (gratuit)

Ulysse utilise une API compatible OpenAI. Par défaut : **Groq**, gratuit et sans carte bancaire.

1. Crée une clé sur `console.groq.com/keys` (elle commence par `gsk_`).
2. Ouvre l'appli > Réglages > Clé API, colle-la et enregistre. Pas besoin de recompiler.

Pour changer de fournisseur (OpenRouter, Cerebras, Mistral…), modifie le serveur, la clé et le modèle dans Réglages.
Si un modèle n'existe plus, Ulysse en cherche un autre automatiquement.

## Structure après rangement

```
lib/main.dart
lib/core/        greetings, syntax_highlighter, app_config, app_strings, app_theme, app_state, validators
lib/models/      message_model, conversation_model, attachment_model, search_result_model
lib/services/    memory_service, llm_service, web_search_service, auth_service, chat_repository, settings_service
lib/screens/     splash, lock_gate, lock, auth_gate, auth, chat, conversations, retrospective, settings et ses sous-pages (dont memory)
lib/widgets/     settings_widgets, pill_text_field, nebula_button, nebula_background, message_bubble, typing_indicator, history_drawer, model_picker_sheet
assets/icon/     icon.png
supabase/        supabase_schema.sql
test/            widget_test.dart
```
