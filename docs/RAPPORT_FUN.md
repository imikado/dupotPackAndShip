# Pack & Ship : analyse critique et pistes pour un jeu plus fun

26 décembre 2026, version 0.1.1.

## L'essentiel

Le jeu a une bonne base : une boucle emballer / charger / livrer originale, un lancer agréable sur le papier, des personnages drôles (Canon Rex, T-Rex livreur, mouton qui fait la sieste). Ce qui lui manque n'est pas du contenu, mais **des raisons de rejouer**.

1. **L'argent gagné ne sert à rien.** Tout le jeu parle de chiffre d'affaires, mais on ne peut rien acheter.
2. **La récompense arrive trop tard.** Le score affiche 0 pendant tout le premier entrepôt, et une défaite à ce moment donne un score final de 0.
3. **Un cycle est long, et la ville en prend la plus grosse part**, alors que l'entrepôt est le stage le plus nerveux.
4. **Toutes les parties se ressemblent.** Mêmes étagères, même ville, aucun choix qui change la façon de jouer.

**Si tu ne fais que trois choses** : remettre le combo et montrer l'argent dès le stage 1, raccourcir le cycle, puis ajouter un choix d'amélioration « 1 parmi 3 » entre les cycles.

### Comment lire ce rapport

- **Constaté** : vérifié dans le code, les docs ou les captures. **Calculé** : déduit des constantes. **Avis** : mon jugement de conception.
- Je n'ai pas joué au jeu. Tout ce qui touche au ressenti (conduite, lancer, chariot) reste à confirmer manette en main.
- Les tendances viennent de résumés de recherche web : je n'ai pas ouvert les articles un par un. Les chiffres donnent un ordre de grandeur.
- Effort : **S** (réglage ou petite fonction), **M** (un nouveau système simple), **L** (gros chantier).

## 1. Ce qui plaît aux joueurs en ce moment

| Tendance | Exemples | Ce que ça veut dire pour Pack & Ship |
|---|---|---|
| Parties courtes, améliorations, progression qui reste | *Ball x Pit* : 750 000 ventes annoncées, porté par des parties courtes et des améliorations permanentes [1] | Des cycles plus courts et un gain à chaque partie, même perdue |
| Jeux incrémentaux | Environ 3 500 sorties sur Steam en 2026, contre 1 300 en 2025 [2] | Dépenser son argent pour devenir plus fort colle parfaitement au thème. Le genre est aussi très encombré : il faut s'en inspirer, pas en devenir un de plus |
| Choix entre les manches | *PlateUp!* : 2 cartes au choix en fin de journée, qui changent les clients ou les recettes [3] | C'est le cousin le plus proche : du travail sous pression, puis une décision |
| Combos préparés puis déclenchés | *Balatro* : on monte une combinaison, puis on regarde si elle suffit [4] | Le score doit pouvoir s'emballer grâce au joueur |
| Coop drôle et pas chère | *R.E.P.O.*, *Peak* [5] | Un entrepôt en coop locale serait très naturel, mais c'est cher à faire |
| « Le fun d'abord », même brut | *Megabonk* : 1 million de ventes en 2 semaines [6] | Mieux vaut une idée exagérée et drôle qu'une règle de plus |

**Le contre-exemple utile** : *Deliver At All Costs*, un jeu de livraison chaotique, plafonne à 71 de moyenne sur OpenCritic, avec 49 % de critiques qui le recommandent. Le chaos amuse, puis la répétition et le manque de tension lassent [7]. C'est le risque principal de ton stage 3.

## 2. Ce qui marche déjà, à protéger

- **Le lancer** : risque et récompense dans un seul geste. C'est la meilleure mécanique du jeu.
- **Le ton** : un T-Rex qui pousse un chariot et un mouton qui dort dans l'allée. C'est ce qui rend le jeu reconnaissable.
- **Le lien entre les stages** : ce qui est emballé est chargé, puis livré. Peu de jeux d'arcade le font.
- **La tournée groupée par quartier** : une vraie décision, dont l'effet se sent ensuite en ville.
- **L'accessibilité** : touches modifiables, manette, tactile, trois difficultés, jouable dans le navigateur.

## 3. Ce qui freine l'envie de rejouer

### 3.1 L'argent ne sert à rien
*Constaté.* Le CA est uniquement un score. Après la partie, il ne reste qu'une ligne dans le top 10 local. Rien ne se débloque et rien ne s'améliore.

### 3.2 Le score reste à 0 pendant le premier stage
*Constaté.* Le bandeau de l'entrepôt affiche `GlobalGame.score`, donc l'argent **livré**. Au niveau 1, il reste à 0 même après 4 colis (voir `export/screenshots/late_game.png`). Pire : perdre ses 3 cœurs avant la première livraison donne 0 point, et `save_score` n'enregistre pas les scores nuls. Un débutant peut donc bien jouer plusieurs minutes et repartir sans rien.

### 3.3 Le combo a disparu, mais il est toujours annoncé
*Constaté.* Le README et la page itch.io promettent des combos x2, x3, x4 et un bonus EXPRESS quand un carton est fini en moitié moins de temps. Au stage 1, ni l'un ni l'autre n'existe plus : ils semblent partis avec le passage aux 3 stages (commit `4408eb0`). La série ne sert plus qu'à rendre un cœur tous les 8 colis, et rien à 3 cœurs. **Bien jouer et jouer correctement rapportent presque la même chose.**

### 3.4 Le rythme est déséquilibré
*Calculé*, en difficulté normale, 3 minutes d'entrepôt, un seul carton en attente en moyenne :

| Niveau | Colis | Entrepôt | Quai (max) | Ville (max) | Cycle (max) |
|---|---|---|---|---|---|
| 1 | 13 | 3 min | 2,7 min | 6,9 min | 12,7 min |
| 3 | 14 | 3 min | 2,7 min | 7,0 min | 12,7 min |
| 6 | 12 | 3 min | 2,0 min | 5,4 min | 10,4 min |

Ce sont des plafonds : on peut finir le quai et la ville avant la fin du chrono. Mais la ville peut prendre plus de la moitié du cycle, et **mieux on joue au stage 1, plus elle s'allonge**. Il faut aussi attendre le niveau 3 pour voir le premier évènement d'entrepôt : à ce rythme, jusqu'à 25 minutes de jeu.

### 3.5 Le danger n'est pas au bon endroit
*Constaté.*

| Erreur | Conséquence |
|---|---|
| Rater un carton | −1 cœur |
| Perdre des colis au quai | Argent perdu, pas de cœur |
| Rater toute la tournée | On recommence, sans limite et sans autre coût |
| 3 feux grillés avec le même véhicule | **Fin de la partie entière** |

Une faute de conduite coûte plus cher qu'une tournée ratée. La sanction la plus lourde tombe dans le stage le plus long, ce qui donne envie d'arrêter plutôt que de relancer.

### 3.6 Le choix de la flotte n'en est pas vraiment un
*Calculé.* Le parking accepte 6 gros camions, soit 36 colis. Une partie en produit environ 10 à 17 : 3 gros camions suffisent et la moitié du parking reste vide. Le petit camion prend autant de place que le gros pour 2 colis de moins. La contrainte ne force donc jamais à renoncer à quelque chose.

### 3.7 Les parties se ressemblent
*Constaté.* Étagères, plan de la ville et quai sont fixes. Après le niveau 6, seuls les délais diminuent : plus aucune nouveauté.

### 3.8 Le son est très pauvre
*Constaté.* 12 effets sonores et 2 musiques pour tout le jeu. Les 3 stages partagent la même musique, il n'y a pas de bruit de moteur dans une ville où l'on conduit, et `pickup_life` sert à la fois pour les cœurs et pour les colis finis. Il n'y a ni vibration de manette, ni micro-pause à l'impact.

### 3.9 Le quai paraît vide
*Avis, d'après les captures.* Un grand sol nu entre la file à gauche et les véhicules à droite : beaucoup d'allers-retours, peu d'évènements. C'est aussi le stage qui a le plus de règles à apprendre (chariot, klaxon, zone de tri, express, quartiers, véhicule pressé).

## 4. Améliorations proposées

### Priorité 1 : récompenser tout de suite

**1. Afficher l'argent dès l'entrepôt (S).** Montrer « EN COLIS 240 » pendant le stage 1, `ca_boxed` étant déjà calculé. Les pièces s'envolent du carton vers le compteur, avec un son qui monte.

**2. Ne jamais finir à 0 (S).** En cas de défaite au stage 1, compter une partie du CA emballé, par exemple 25 %, sur une ligne « VENTE DE SECOURS ».

**3. Remettre le combo et l'EXPRESS (S/M).**
- 3 colis d'affilée : x1,5 ; 6 : x2 ; 10 : x3. Carton raté : retour à x1.
- Carton fini avec plus de la moitié du temps restant : « EXPRESS », +25 %.
- Petit bonus de lancer selon la distance, pour encourager le beau geste.
- Multiplicateur affiché en grand, note plus aiguë à chaque colis, tapis qui s'illumine à x3.
- Point d'accroche : `Warehouse._complete_box`. Afficher ce gain sur sa propre ligne du bilan, sinon le CA emballé dépassera le CA commandé.

**4. Renforcer les impacts (S).** Micro-pause de 40 à 60 ms sur un carton doré ou un choc, vibration de manette, colis qui s'écrase puis rebondit, traînée sur les longs lancers. Prévoir une option pour couper secousses et vibrations.

**5. Un vrai habillage sonore (M).** Dans l'ordre : moteur dont le ton suit la vitesse, klaxon, carton fermé, lancer réussi, cri du T-Rex, bêlement, puis une musique par stage. C'est probablement le meilleur gain de fun par effort après le combo.

### Priorité 2 : trouver le bon rythme

**6. Viser un cycle de 5 à 6 minutes (S).** Entrepôt 2 min, quai environ 1 min, ville 2 à 3 min.
- `DEFAULT_STEP_MINUTES` à 2, ce qui réduit aussi le nombre de colis à livrer.
- En ville, **regrouper les adresses** : plusieurs colis pour un même client ou des clients voisins. C'est mieux que de baisser le chrono seul, car on garde la récompense sans allonger la route.
- Baisser ensuite le temps par colis en ville, après mesure de vrais temps de jeu.

**7. Rééquilibrer les sanctions (S).**
- 3 feux grillés : amende et véhicule saisi avec ses colis, mais la partie continue.
- Tournée ratée : −1 cœur. C'est l'étape 17 du suivi du 25 décembre, qui attend ta décision. **Je recommande de la valider en même temps que l'amende**, sinon la ville devient trop punitive.

**8. Montrer les surprises plus tôt (S).** Mouton dès le niveau 1, carton doré dès la première minute, premier évènement au niveau 2. Les joueurs du web décident vite s'ils restent.

**9. Un premier cycle guidé et court (M).** Moins de colis, une consigne à la fois à l'entrepôt et en ville, comme au quai. Zone de tri et véhicule pressé n'apparaissent qu'aux niveaux suivants. Au tout premier lancement, passer directement de JOUER au jeu, sans l'écran TOUCHES.

### Priorité 3 : donner des raisons de rejouer

**10. Une amélioration au choix entre les cycles (M). C'est la proposition la plus importante.** Après la ville, le joueur choisit **1 carte parmi 3**, valable jusqu'à la fin de la partie. Quelques idées, surtout à base de réglages existants :

| Carte | Effet | Contrepartie |
|---|---|---|
| Baskets | Vitesse +15 % | |
| Grand sac | 2 produits en permanence | Vitesse −10 % |
| Bras d'or | Un long lancer réussi double le prix | Un lancer raté casse le produit |
| Café serré | Le café dure 2 fois plus longtemps | |
| Contrat luxe | 2 fois plus de cartons dorés | Cartons normaux à −20 % |
| Verre fragile | Colis fragiles x2 | Ils arrivent plus souvent |
| T-Rex motivé | Réassort immédiat | Il bouscule Gordon |
| Berger | Le mouton rapporte de l'argent quand on le contourne | Il y a 2 moutons |
| Pneus sport | Accélération et adhérence +20 % | |
| Pot-de-vin | Un feu grillé pardonné par cycle | −10 % sur la tournée |

Les cartes à contrepartie sont les plus intéressantes, car elles changent la façon de jouer. Il faut quelques paires qui se renforcent, comme *Bras d'or* et *Contrat luxe*.

**11. Une boutique permanente (M).** L'argent livré alimente aussi une cagnotte gardée entre les parties, séparée du score. On y achète :
- de nouvelles cartes et de nouveaux véhicules (triporteur, fourgon réfrigéré) ;
- des tenues pour Gordon, des couleurs de camion, des klaxons ;
- des décorations visibles dans l'entrepôt.

Privilégier la variété et le cosmétique aux bonus de puissance, pour que les scores restent comparables.

**12. Objectifs et succès (S/M).** 3 petits contrats par partie (« 5 lancers longs », « aucun feu grillé », « un camion pour un seul quartier »), récompensés en cagnotte. Ils servent aussi à enseigner les mécaniques cachées.

**13. Un écran de fin qui relance (S).** Écart avec le record (« IL MANQUAIT 45 »), meilleur combo, plus long lancer, progression vers le prochain déblocage. REJOUER est déjà sélectionné par défaut : à garder.

**14. Défi du jour (M).** Même tirage pour tous, un score par jour, texte à copier pour le partager. Une graine liée à la date suffit pour une première version sans serveur. Un classement en ligne viendrait ensuite (**L** : hébergement, triche, données personnelles).

### Priorité 4 : renouveler chaque stage

**Entrepôt**
- **15. Modificateurs de journée (M)** : panne de courant éclairée à la lampe, sol verglacé, Black Friday, inspection. Annoncés avant le stage.
- **16. Un « boss » tous les 3 niveaux (M)** : commande géante à remplir en plusieurs étapes, ou Canon Rex enragé qui tire en rafale.
- **17. Dispositions variables (M)** : 3 ou 4 plans d'étagères, faisables dans l'éditeur puisque chaque armoire est réglable dans la scène.

**Quai**
- **18. Resserrer l'espace (S)** : rapprocher la file et les véhicules, ou meubler le centre.
- **19. Une flotte qui coûte (S)** : moins de places de parking au départ ou un prix par véhicule, pour rendre le choix réel. À relier à la boutique.
- **20. Lancer les colis dans les véhicules (M)** : reprendre au quai le meilleur geste du jeu, interdit pour les fragiles.

**Ville**
- **21. Livrer en lançant (M)** : jeter un petit colis depuis le véhicule vers le repère, avec un pourboire selon la précision. C'est à mon avis la meilleure façon de casser la répétition « s'arrêter, descendre, prendre, poser, remonter ». La livraison à pied resterait pour les colis fragiles et géants.
- **22. Conduite à récompenses (M)** : frôlements, dérapages et feux verts enchaînés rapportent un pourboire.
- **23. De la vie et de la casse (M)** : poubelles et cartons destructibles, mouton qui traverse, raccourcis. À doser : la critique reproche à *Deliver At All Costs* des rues trop chargées, où les chocs deviennent inévitables [7].
- **24. Aide de direction (S)** : une flèche discrète en FACILE. L'absence de GPS est un bon défi, mais elle peut perdre un débutant.

### Plus tard

- **25. Coop locale à 2 (L).** Très fort potentiel pour l'entrepôt et le quai, mais caméra, touches, équilibrage et ville sont à repenser. À prototyper sur l'entrepôt seul, une fois la boucle solo solide.
- **26. Mode « Entrepôt sans fin » (S/M).** Le stage 1 seul, pour des parties de 3 à 5 minutes. Un bon candidat pour le défi du jour et le mobile.

## 5. Ce que je déconseille

- **Ajouter des règles au quai.** Il en a déjà beaucoup.
- **Agrandir la ville.** Elle prend déjà trop de temps.
- **Un multijoueur en ligne.** Coût disproportionné pour le projet.
- **Les mécaniques de pression** : énergie limitée, récompenses de connexion perdues si on saute un jour, coffres aléatoires payants. L'objectif est « encore une partie » par plaisir, pas par peur de rater quelque chose.

## 6. Ordre conseillé

| Lot | Contenu | Résultat attendu |
|---|---|---|
| **A. Sensations** | 1, 2, 3, 4, 7, 8, 13 | Chaque colis fait plaisir, chaque défaite est acceptée |
| **B. Rythme et son** | 5, 6, 9, 18, 24 | Un cycle court et vivant |
| **C. Rejouabilité** | 10, puis 12 et 11 | Deux parties ne se ressemblent plus |
| **D. Variété** | 21, 15, 19, 16 | La ville et les niveaux élevés se renouvellent |
| **E. Communauté** | 26, 14, puis 25 | Raisons de revenir et de partager |

Le lot A est surtout fait de petites modifications : c'est là qu'il faut commencer. Pour le lot C, commencer avec 6 à 8 cartes et vérifier que le choix amuse avant d'en créer 30.

**À corriger dans tous les cas** : le README et la page itch.io (variables de `generate_itchio.sh`) annoncent encore le combo et l'EXPRESS du stage 1. Il faut les remettre dans le jeu ou les retirer des textes.

## 7. Vérifier que ça marche

Faire jouer 5 personnes qui ne connaissent pas le jeu, sans rien expliquer, et noter :

| Question | Bon signe |
|---|---|
| Combien de temps avant le premier colis expédié ? | Moins de 30 secondes |
| Finissent-elles le premier cycle ? | Au moins 4 sur 5 |
| Relancent-elles une partie d'elles-mêmes ? | Au moins 3 sur 5 |
| Où s'arrêtent-elles ? | Pas toujours au même stage |
| Que racontent-elles ensuite ? | Une anecdote, pas une règle |

Ces seuils sont des repères de ma part, pas des normes du secteur. La question de la relance est la plus importante : refaire le test après les lots A et C.

## Sources

1. [AppMagic, *Ball x Pit* sur Steam](https://appmagic.rocks/blog/BallxPit-10M-Steam)
2. [Automaton, sorties de jeux incrémentaux en 2026 (japonais)](https://automaton-media.com/articles/newsjp/20261224-486881/)
3. [Discussion Steam sur les cartes de *PlateUp!*](https://steamcommunity.com/app/1599600/discussions/0/3439081454521828666) et [Nintendo Life, test de *PlateUp!*](https://www.nintendolife.com/reviews/switch-eshop/plateup)
4. [Game Maker's Toolkit, *Balatro's « Cursed » Design Problem*](https://gmtk.substack.com/p/balatros-cursed-design-problem) et [Journal du Geek, pourquoi *Balatro* est si addictif](https://www.journaldugeek.com/2025/03/15/game-design-pourquoi-balatro-est-le-jeu-le-plus-addictif-de-sa-generation/)
5. [AppMagic, le succès des jeux coop chaotiques sur Steam](https://appmagic.rocks/blog/friendslop-steam-games-2025) et [Kotaku, ventes Steam 2025](https://kotaku.com/steam-top-selling-2025-friendslop-rpgs-sales-2000654157)
6. [Notebookcheck, ventes de *Megabonk*](https://www.notebookcheck.net/Vampire-Survivors-esque-indie-reverse-bullet-hell-game-Megabonk-sells-1-million-copies-in-just-two-weeks.1132354.0.html) et [GamesRadar, « le fun d'abord »](https://www.gamesradar.com/games/steam-expert-hails-pc-gaming-golden-age-of-rough-but-fun-games-that-devs-can-make-quickly-and-players-love-from-peak-to-megabonk-steam-players-want-fun-first)
7. [OpenCritic, *Deliver At All Costs*](https://opencritic.com/game/18398/deliver-at-all-costs) et [GamingBolt, test](https://gamingbolt.com/deliver-at-all-costs-review-lukewarm-goods)
