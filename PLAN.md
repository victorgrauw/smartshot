# SmartShot — plan de développement

Plan établi le 2026-12-14 à partir du brief, relu par un agent critique puis arbitré par un second agent. Mac cible : macOS 26.5, Apple Silicon, Swift 6.2.3, Command Line Tools seuls (pas de Xcode), aucune identité de signature. Outillage repris de Nododo.

## 1. Ce que fait la V1

1. Une icône SmartShot dans le Dock. Un clic affiche en éventail les dernières captures d'écran, la plus récente en bas.
2. Au survol d'une capture, elle s'affiche en grand à côté de l'éventail.
3. À l'appui sur une capture, l'aperçu disparaît ; en glissant, on dépose le fichier dans une autre app. L'éventail se ferme à la fin du glisser.
4. Au premier lancement, l'app propose d'envoyer les captures de macOS dans son dossier (réglage réversible).
5. Hors V1 : plusieurs dossiers, une icône par dossier, icône modifiable, raccourci clavier, distribution publique.

## 2. Décisions

6. **Forme : app agent pilotée par un document dans le Dock (plan A).** L'app tourne en fond sans icône d'application (`LSUIElement`), absente de ⌘Tab. Elle crée un fichier `Captures.smartshot` ; glissé une fois dans la partie droite du Dock (là où sont les piles), il porte l'icône SmartShot. Chaque clic dessus ouvre le document avec l'app, qui affiche l'éventail. Le document contient le chemin du dossier : en V2, un document par dossier, chacun son icône.
7. **Repli : app normale dans le Dock**, côté applications, clic reçu par `applicationShouldHandleReopen`. Visible dans ⌘Tab. Retenu si l'essai de l'étape 0 montre, en plan A, un clic perdu sur 20, un rebond, une entrée ⌘Tab, un retard visible face à la pile native ou une barre de menus qui clignote.
8. **Point d'entrée AppKit pur** (`main.swift`, délégué). L'éventail est une seule `NSView` dans un `NSPanel` sans bordure, non activant, présent sur tous les Spaces et au-dessus du plein écran. SwiftUI ne sert qu'à la fenêtre Réglages. Le cycle de vie SwiftUI de Nododo n'est pas repris : il ne reçoit pas les clics du Dock de façon fiable.
9. **Position de l'éventail** : position de la souris au moment du clic, sur l'écran sous la souris, borné pour rester à l'écran. Pas d'API d'accessibilité (permission à redonner à chaque recompilation).
10. **Dossier : `~/Pictures/Screenshots`** (existe, vide). Hors zone protégée par macOS : aucune demande d'accès, même après recompilation. `~/Documents` et `~/Downloads` redemanderaient l'accès à chaque mise à jour, la signature ad hoc changeant à chaque compilation.
11. **Anciennes captures** : déplacées par une commande `mv` unique, hors de l'app. Tri par date de création.
12. **Réglage macOS** : `com.apple.screencapture location`, écrit par `CFPreferences`, ancienne valeur sauvegardée pour « Rétablir ». `killall SystemUIServer` seulement si l'essai le montre nécessaire.
13. **Gestes** : survol = aperçu ; appui = l'aperçu disparaît ; glisser = drag du fichier (AppKit, `beginDraggingSession`). Un clic simple ouvre la capture dans l'app Aperçu et ferme l'éventail (décision de Victor).
14. **Aperçu** : à côté de l'éventail, du côté le plus large, jamais sous le curseur, jamais plus grand que la taille réelle. Vignette agrandie tout de suite, image pleine définition ensuite.
15. **Éventail** : autant de vignettes que 70 % de la hauteur de l'écran en contient, 10 au plus ; pas de défilement ; dernière entrée « Ouvrir dans le Finder ».
16. **Fermeture** : Échap, clic ailleurs, second clic sur l'icône, activation d'une autre app (hors glisser), fin du glisser.
17. **Contenu** : tous les fichiers visibles du dossier. Images : vignette et aperçu. Autres (`.mov`, zip) : icône système, pas d'aperçu, glissables.
18. **Mise à jour de la liste** : `DispatchSource` sur le dossier, liste et vignettes prêtes avant le clic.
19. **Ouverture à la session** : `LoginItem.swift` de Nododo repris tel quel, activé par défaut. L'éventail ne s'ouvre jamais au lancement, seulement à l'ouverture du document.
20. **Réglages** : ouvrir l'app elle-même (Spotlight, Finder) affiche la fenêtre : emplacement des captures, ouverture à la session, Quitter.
21. **Outillage** : SwiftPM, cibles `SmartShotCore` (logique testable) et `SmartShot` (app), tests sur Core ; `build.sh` (assemblage du `.app`, signature ad hoc), `install.sh`, `uninstall.sh`, `test.sh` ; macOS 14 minimum, mode Swift 5, aucune dépendance ; identifiant `fr.grauw.smartshot` ; README en français.
22. **Vignette flottante de macOS** : l'app propose de la couper (`show-thumbnail`), pour que le fichier arrive tout de suite. À la place, chaque nouvelle capture s'affiche seule quelques secondes au-dessus de l'icône SmartShot, prête à être glissée (décision de Victor).
23. **Publication** : prévue, comme Nododo (`get.sh`, archive universelle, dépôt GitHub), après la V1.
24. **Reporté** : certificat auto-signé (V2, avec Téléchargements).

## 3. Étapes

Chaque étape se termine par une app installée dans `/Applications`, testée par Victor.

### Étape 0 — Essai technique (binaire jetable)

23. Forme : 20 clics sur 20 reçus en plan A (app lancée, éventail ouvert ou fermé, à froid), sans rebond, sans entrée ⌘Tab, sans retard ; mêmes clics en repli ; second clic qui ferme.
24. Fenêtre : position avec Dock masqué, sur chaque écran et au-dessus d'une app en plein écran ; survol et Échap dans un panneau non activant ; retour du focus à l'app précédente.
25. Bord : glisser vers Finder, Slack, navigateur et Claude, avec une cible située sous l'éventail ; effet du réglage screencapture sans `killall` ; ouverture à la session qui survit à une recompilation.

### Étape 1 — Squelette

26. Package, scripts, `Info.plist`, type de document `.smartshot`, icône provisoire.
27. Clic → éventail avec les vraies captures, fermetures, focus rendu, « Ouvrir dans le Finder ».
28. `SmartShotCore` : listing, tri, bornage de la position, tests.

### Étape 2 — Aperçu et glisser-déposer

29. Survol par `NSTrackingArea` et calcul de la rangée survolée ; aperçu placé selon la décision 14.
30. Glisser-déposer du fichier, éventail invisible pendant le glisser.

### Étape 3 — Premier lancement et Réglages

31. Création du document, explication du glisser dans le Dock.
32. « Envoyer mes captures ici », « Rétablir », ouverture à la session, Quitter.
33. États vides : dossier absent ou vide, captures envoyées vers le presse-papiers.

### Étape 4 — Capture instantanée

- Couper la vignette flottante de macOS (réversible dans Réglages).
- À l'arrivée d'une capture : vignette seule au-dessus de l'icône, glissable, qui disparaît après quelques secondes ; un clic l'ouvre dans Aperçu.

### Étape 5 — Finition et publication

34. Icône, courbure et animation de l'éventail, README.
35. Essais sur deux écrans et en plein écran ; Victor retire la pile native du Dock.
36. Dépôt GitHub, `release.sh`, `get.sh`.

## 4. Changements après la première version (2026-12-14)

37. **Panneau droit au lieu de l'éventail** (demande de Victor) : un panneau translucide à bordure, coins arrondis, avec un en-tête (icône, nom, « Ouvrir dans le Finder ») et une rangée droite de cartes, la plus récente à gauche, sur le modèle de l'aperçu des fenêtres du Dock. Même panneau, avec une seule carte, pour une nouvelle capture. L'aperçu en grand se place au-dessus.
38. **Noms masqués** par défaut, réglables ; toujours affichés pour les fichiers qui ne sont pas des images.
39. **Animation** : le panneau monte de 10 points en apparaissant (0,16 s), et s'efface à la fermeture (0,1 s).
40. **Plusieurs dossiers** : un document `.smartshot` par dossier, ajouté depuis les réglages, icône modifiable par document (`NSWorkspace.setIcon`). Vignettes Coup d'œil pour les fichiers non-image. La capture seule ne concerne que le dossier où macOS envoie les captures.
41. **Dossiers protégés** : `scripts/make-cert.sh` crée un certificat local ; `build.sh` s'en sert s'il existe. L'archive publiée reste en signature ad hoc.
42. **Publication** : `scripts/release.sh` et `get.sh` prêts, dépôt git local. Restent à faire avec l'accord de Victor : créer le dépôt GitHub `victorgrauw/smartshot`, pousser, publier la version.
43. **Colonne, pas rangée** (précision de Victor) : les cartes restent en vertical comme dans l'éventail, la plus récente en bas, dans le panneau à bordure. L'aperçu en grand revient à côté du panneau.
44. **Réglages d'affichage** : taille des cartes (petite, moyenne, grande), nombre de fichiers affichés (1 à 15, réduit si l'écran est trop petit), taille de l'aperçu au survol (moyen, grand, maximum).
45. **Publication** : en attente du feu vert de Victor, quand il jugera l'app terminée.
46. **Liste au-dessus des cartes** (demande de Victor, 2026-12-15) : seuls les fichiers les plus récents restent en carte (5 par défaut, réglable de 1 à 15) ; les suivants sont dans une liste d'une ligne par fichier (petite vignette et nom), qui occupe la hauteur restante et défile vers les plus anciens, jusqu'à 60 fichiers en tout. Survol, clic et glisser marchent sur les lignes comme sur les cartes. Avec la liste, le panneau fait au moins 240 points de large pour que les noms restent lisibles.
47. **Tout défile d'un bloc** (demande de Victor, 2026-12-15) : cartes et liste forment une seule colonne sous l'en-tête ; en remontant vers les fichiers plus anciens, tout descend et les cartes sortent par le bas. Le nombre de cartes n'est plus réduit selon l'écran, puisqu'elles défilent.
48. **Réglages** : « Photos mises en avant en bas » (1 à 15, 3 par défaut) et « Largeur du panneau » (140 à 480 points, 240 par défaut), dans les réglages par défaut et par dossier. La taille des cartes ne règle plus que leur hauteur.
49. **Aperçu au survol** (demande de Victor, 2026-12-15) : il a le même cadre que le panneau (fond translucide, coins arrondis, bordure) et porte toujours le nom du fichier en bas. Un PDF y est dessiné en grand à partir de sa première page (avant, il était lu comme une petite image). Un fichier sans aperçu possible montre son icône et son nom.
50. **Nouveau fichier affiché seul** (demande de Victor, 2026-12-15) : une flèche vers le haut à côté du titre ouvre toute la liste au même endroit (tout le titre est cliquable) ; un bouton « Copier » tout à droite met le fichier dans le presse-papiers (le fichier, et son image quand c'en est une) puis ferme le panneau. Vaut pour tous les dossiers.
51. **Lot du 2026-12-15, décidé avec Victor** : navigation au clavier (flèches, Entrée, Espace pour Coup d'œil, ⌘C) ; raccourci global ⌃⌥⌘S modifiable, qui ouvre le panneau tout à droite de l'écran ; menu du clic droit ; option « date à la place du nom » dans la liste ; recherche par nom dans tout le dossier ; chargement des fichiers plus anciens par tranches de 60 ; sélection multiple par ⌘-clic ; bouton Corbeille sur le nouveau fichier ; mise à jour automatique depuis les versions GitHub.
52. **Épingles** : une épingle par fichier au survol ; les fichiers épinglés restent dans une colonne au bord droit de l'écran principal (glisser, clic pour ouvrir, bouton pour désépingler), gardés d'un lancement à l'autre.
53. **Sans icône dans le Dock** : le raccourci suffit, et un nouveau fichier s'affiche en bas à droite de l'écran.
54. **Certificat local** créé sur le Mac de Victor (« SmartShot Local ») : l'accès à Téléchargements n'est plus redemandé à chaque compilation. L'archive publiée reste en signature ad hoc.
55. **Écartés par Victor** : pages suivantes d'un PDF dans l'aperçu, reconnaissance du texte des captures, nettoyage automatique.
56. **Précisions de Victor (2026-12-15)** : la colonne des épingles se déplace où l'on veut (poignée en haut, position gardée) ; un nouveau fichier s'affiche toujours en bas à droite de l'écran principal, qu'il y ait ou non une icône dans le Dock.
57. **Écran d'affichage** (demande de Victor, 2026-12-15) : le nouveau fichier et la colonne des épingles s'affichent sur l'écran où l'on travaille (celui de la fenêtre au premier plan de l'app active, à défaut celui de la souris). Un réglage dans Général permet de les garder sur l'écran principal. La position de la colonne des épingles est gardée en décalage depuis le coin haut droit, pour valoir sur n'importe quel écran.
58. **Bibliothèque d'icônes** (demande de Victor, 2026-12-15) : dans les réglages, le bouton « Icône » de chaque dossier ouvre un choix de 130 symboles (dossiers et fichiers, images et médias, travail, argent, code, études, vie quotidienne) en 12 couleurs. L'icône est dessinée par l'app : symbole blanc sur un carré arrondi en dégradé, aux proportions de l'icône SmartShot. « Choisir une image… » et « Icône par défaut » restent proposés en dessous.
59. **Publication** (feu vert de Victor, 2026-12-15) : dépôt GitHub passé en public et version 0.1 publiée. Le README présente l'app avec des captures : les vraies vues, dessinées hors écran avec des fichiers de démonstration (`scripts/make-screenshots.sh`).
60. **Redirection des captures sans effet** (signalé par Victor, 2026-12-15, sur le Mac d'un ami) : le réglage était bien écrit, mais macOS le gardait en mémoire et les captures arrivaient encore à l'ancien endroit. Après chaque changement des réglages de capture, l'app relance les services de macOS qui les lisent (`screencaptureui`, `SystemUIServer`) ; la désinstallation aussi. Version 0.2.
