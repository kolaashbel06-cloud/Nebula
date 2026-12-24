# Changelog

## 1.8.0
- Création d'images avec Cloudflare Workers AI.
- Analyse d'images plus fiable : plusieurs modèles gratuits essayés tour à tour.
- Blocs de code avec en-tête, coloration, plein écran et aperçu HTML.
- Accueil : logo seul et phrase qui change (parfois avec ton prénom), suggestions retirées.
- Pièces jointes en vignettes ; appui long sur un message : copier, sélectionner, modifier, partager.

## 1.7.0
- Ulysse continue d'écrire sa réponse quand tu quittes l'appli (service au premier plan) et envoie une notification quand elle est prête.
- Si la connexion tombe pendant que tu es parti, la requête est relancée à ton retour.
- Réglage Application > Continuer en arrière-plan.

## 1.6.0
- L'application s'appelle désormais Ulysse.
- Mémoire à long terme : Ulysse retient les infos durables d'une conversation à l'autre (Paramètres > Mémoire).
- Ulysse ne se présente plus à chaque « salut ».
- Boutons du menu et de nouvelle conversation ronds, bouton pour redescendre en bas, bouton Réessayer en cas d'erreur.

## 1.5.1
- Ulysse répond que Belop l'a créé quand on lui demande son créateur.

## 1.5.0
- Nouveau menu latéral : Conversations avec recherche, Rétrospective, récents triables, profil et bouton Nouvelle conversation.
- Paramètres en sous-pages, inspirés de l'app Claude.
- Rétrospective mensuelle : résumé écrit par l'IA et statistiques.
- Personnalisation (prénom, instructions), retour haptique, verrouillage par code, dictée (langue, envoi automatique), historique désactivable.

## 1.4.0
- Recherche web avec sources cliquables (Tavily).
- À l'envoi, ta bulle monte en haut de l'écran, le bouton devient « stop » tout de suite et « Envoi… » s'affiche sous la bulle jusqu'à son départ.

## 1.3.0
- Nouvelle identité visuelle tirée de l'icône (bleu marine et blanc), thème clair, sombre ou système.
- Police serif par défaut, au choix dans Réglages > Apparence.
- Zone de saisie façon carte avec bouton +, choix du modèle, micro et envoi/stop.
- Prendre une photo, régénérer une réponse, renommer une conversation.

## 1.2.0
- Passage à une API gratuite compatible OpenAI (Groq par défaut) à la place de Gemini.
- Clé API, modèles et serveur modifiables dans Réglages, sans recompiler.

## 1.1.0
- Bouton pour joindre des fichiers (images, PDF, texte, audio).
- Bouton micro avec transcription vocale.
- Mention « by belop » sous le titre.

## 1.0.0
- Première version de Ulysse : chat avec Gemini (réponses en streaming).
- Authentification et historique des conversations via Supabase.
- Interface sombre indigo et lilas, champs de saisie en pilules.
