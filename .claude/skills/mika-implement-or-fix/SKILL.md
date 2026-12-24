---
name: mika-implement-or-fix
description: Implémente une feature ou corrige un bug en plusieurs étapes via un rapport de suivi markdown, chaque étape étant confiée à un nouvel agent Sonnet 5.6 au contexte vide, qui met à jour le rapport avant que l'étape suivante s'enchaîne. À utiliser quand l'utilisateur tape /mika-implement-or-fix, demande d'implémenter ou de corriger « étape par étape », ou de reprendre un fichier de suivi. Pas pour une petite correction faite d'un coup.
argument-hint: "[plan] <demande> | <fichier de suivi> [étape N]"
---

# Implémenter ou corriger, étape par étape

Deux rôles :
- **Toi, le pilote** : tu analyses, écris le rapport, lances les agents et contrôles. Tu n'écris pas le code des étapes.
- **Un agent Sonnet par étape** : il démarre sans aucun contexte. Le rapport est sa seule mémoire, et la seule chose transmise d'une étape à l'autre.

L'utilisateur demande ces agents en appelant ce skill : pas besoin de lui redemander l'autorisation de les lancer.

## Choisir le mode

| Arguments | Faire |
|---|---|
| `plan <demande>` | Phase 1, puis s'arrêter. Seul le rapport est créé. |
| `<demande>` | Phase 1, puis phase 2. |
| `<fichier de suivi>` | Phase 2, à partir de la première étape non faite. |
| `<fichier de suivi> étape N` | Phase 2, pour cette étape seulement. |
| rien | Un seul suivi en cours : le reprendre. Sinon, demander lequel. |

Si l'utilisateur dit de ne rien modifier ou ne veut qu'un rapport, c'est le mode `plan`.

## Phase 1 : écrire le rapport

1. Lire les règles du projet (`CLAUDE.md`) et le doc du périmètre, puis seulement le code utile.
2. **Feature** : relever ce qui existe, ce qui est réutilisable et ce que les tests imposent. **Bug** : le reproduire et trouver la cause avant de planifier. Sans cause prouvée, l'étape 1 est un test qui reproduit le bug.
3. Lancer une fois les tests du périmètre et noter le résultat de départ.
4. Créer le rapport depuis [modele-suivi.md](modele-suivi.md), dans le dossier et avec le nommage du projet (ici `docs/suivi/AAAA-MM-JJ_feature-<nom>.md` ou `_bug-<nom>.md`). À défaut : `docs/suivi/`.
5. Hors mode `plan`, l'inscrire dans l'index de suivi du projet s'il y en a un. En mode `plan`, le faire au début de la phase 2.

### Ce qui fait une bonne fiche d'étape

L'agent ne connaît ni la conversation ni ton analyse. Ce qui n'est pas écrit est perdu.

- **Autonome** : but, règle attendue, fichiers et fonctions à lire, changements, valeurs, textes, tests, commande, critère de fin.
- **Petite** : un seul sujet, testable seul, et le projet marche encore après.
- **Économe** : citer des noms de fonctions à chercher avec `grep`, jamais des numéros de ligne ni « lire tout le fichier ».
- **Précise là où l'erreur est probable** : ordre des appels, noms à garder, tests existants touchés. Un extrait de code seulement s'il évite une ambiguïté.
- **Honnête** : distinguer ce qui est mesuré, calculé ou supposé. Dire que les extraits n'ont pas été exécutés.

Ordonner par dépendance, puis par valeur. Mettre `pause` dans la colonne « Après » quand l'utilisateur doit essayer ou choisir avant la suite, seulement si sa réponse change les étapes suivantes. Pour les autres choix : une valeur par défaut, dans « À valider ».

## Phase 2 : enchaîner les étapes

Avant la première étape : `git status --short`, pour savoir ce qui était déjà modifié. Ne jamais annuler ces changements.

Pour chaque étape, **une à la fois** (les agents partagent les mêmes fichiers) :

1. **Choisir** : lire le tableau « Étapes » et « Reprise », pas tout le rapport. Prendre la première étape non faite dont les dépendances sont faites. Une étape restée « en cours » a été interrompue : le signaler dans le prompt.
2. **Lancer** un nouvel agent avec l'outil Agent : `subagent_type: "general-purpose"`, `model: "sonnet"`, `effort: "low"`, et le prompt ci-dessous. Jamais de `fork` (il hérite du contexte), ni de `SendMessage` vers l'agent d'une étape précédente.
3. **Attendre** la notification de fin, sans interroger l'agent ni prédire son résultat.
4. **Contrôler**, sans relire tout le code :
   - relancer la commande de test de l'étape et n'en garder que la fin et les erreurs ;
   - `git status --short` : seuls les fichiers prévus ont bougé ;
   - le rapport : état « fait », compte rendu et « Reprise » à jour. S'il manque quelque chose, le compléter.
5. **Annoncer** en une ligne : étape, résultat des tests, réserve éventuelle.
6. **Enchaîner** aussitôt sur l'étape suivante, sans demander.

### Prompt de l'agent

Remplacer les `<…>` et ne rien ajouter que le rapport devrait contenir : corriger plutôt le rapport.

```
Tu implémentes UNE étape d'un plan, dans <chemin absolu du projet>.
Rapport de suivi : <chemin absolu du rapport>. Étape à faire : <N>.

1. Lis dans le rapport : « Règles communes », la fiche « Étape <N> », « Décisions »
   et « Reprise ». Ne lis ni les autres fiches, ni les archives.
2. Passe l'étape <N> à « en cours » dans le tableau « Étapes ».
3. Lis seulement les fonctions citées (grep, puis la plage utile), et implémente la
   fiche avec ses tests. Si le code contredit la fiche, le code fait foi : adapte et note-le.
4. Lance la commande de test de la fiche. Corrige ce que tu as cassé. N'affaiblis et ne
   supprime jamais un test pour le faire passer, sauf si la fiche le demande.
5. Mets à jour le rapport : état « fait », compte rendu (5 lignes max : fichiers et
   fonctions, valeurs, tests, écarts avec la fiche), et « Reprise » avec ce que l'étape
   suivante doit savoir. Corrige aussi la doc du projet si une règle a changé.
6. Arrête-toi. Ne commence pas l'étape suivante, ne fais pas de commit, ne lance pas d'agent.

Ne touche pas aux modifications déjà présentes sans rapport avec l'étape.
Si tu es bloqué, ou si un choix revient à l'utilisateur : mets l'état « bloqué »,
écris pourquoi dans « Reprise », et arrête-toi.

Réponds en 5 lignes max : état, fichiers modifiés, résultat exact des tests, réserves.
```

Si le rapport vient d'un autre modèle et que ses sections portent d'autres noms, adapter le prompt. Une consigne « une étape par session » y vaut pour l'agent, pas pour toi : tu enchaînes.

### En cas d'échec

- **Tests rouges ou étape incomplète** : noter l'échec exact dans « Reprise », puis relancer **une** fois un nouvel agent, avec `effort: "medium"`.
- **Deuxième échec** : état « bloqué », s'arrêter et donner à l'utilisateur l'erreur et ta recommandation. Ne pas passer à la suite.
- **Fiche fausse ou dépassée** : corriger la fiche, et les suivantes si elles en dépendent, avant de relancer.

### Quand s'arrêter

Seulement si : toutes les étapes sont faites, une `pause` est atteinte (ou la fiche demande de faire essayer l'utilisateur), une étape est bloquée, ou l'utilisateur le demande. Le rapport doit alors permettre de reprendre avec `/mika-implement-or-fix <fichier de suivi>`.

## Terminer

1. Lancer la suite de tests complète, une seule fois.
2. Reporter les règles durables dans la doc du projet, puis archiver le rapport et mettre à jour l'index selon les règles du projet.
3. Résumer à l'utilisateur : ce qui a changé, le résultat des tests, ce qui reste à essayer à la main. Pas de commit, sauf s'il le demande.
