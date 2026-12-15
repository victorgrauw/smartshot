# SmartShot

SmartShot remplace la pile « captures d'écran » du Dock. Un clic sur son icône affiche les dernières captures dans un panneau au-dessus du Dock ; au survol, la capture s'affiche en grand ; on la glisse ensuite vers n'importe quelle app. Il peut afficher d'autres dossiers de la même façon, chacun avec son icône.

## Installer

Il faut un Mac sous macOS 14 ou plus récent (Apple Silicon ou Intel). Ouvrez l'app **Terminal**, collez cette ligne et appuyez sur Entrée :

```sh
curl -fsSL https://raw.githubusercontent.com/victorgrauw/smartshot/main/get.sh | bash
```

La commande télécharge la dernière version, la copie dans `/Applications/SmartShot.app` et la lance. Pour mettre à jour, relancez-la.

**Pourquoi le Terminal ?** SmartShot n'est pas signé avec un compte développeur Apple (payant). Téléchargée depuis un navigateur, l'app serait bloquée par macOS à l'ouverture.

Pour compiler depuis le code source, il faut les outils de développement en ligne de commande d'Apple (`xcode-select --install`, Xcode n'est pas nécessaire), puis `./scripts/install.sh` depuis le dossier du projet.

Au premier lancement, la fenêtre de réglages s'ouvre :

1. Sur la ligne **Captures**, cliquez sur « Ajouter au Dock », puis glissez l'icône affichée jusque dans le Dock, à droite du trait de séparation. C'est l'icône de SmartShot.
2. Cliquez sur « Les envoyer dans ~/Pictures/Screenshots » pour que les captures de macOS arrivent dans ce dossier.

SmartShot tourne en fond : il n'apparaît ni parmi les apps du Dock ni dans ⌘Tab. Pour retrouver ses réglages ou le quitter, ouvrez l'app SmartShot (Spotlight ou dossier Applications).

## Utilisation

- **Clic sur l'icône** : le panneau s'ouvre au-dessus du Dock, en colonne, la capture la plus récente en bas. Un second clic, Échap ou un clic ailleurs le referme.
- **Survol** : la capture s'affiche en grand à côté du panneau, à la hauteur de la carte survolée.
- **Glisser** : appuyez sur une capture et glissez-la vers une app ou un dossier. Le fichier est copié, l'original reste dans le dossier.
- **Clic simple** : la capture s'ouvre dans Aperçu.
- **Ouvrir dans le Finder** : l'icône de dossier en haut à droite du panneau ouvre le dossier. La roue dentée à côté ouvre les réglages.

Le panneau montre les fichiers les plus récents en grandes vignettes, en bas (trois par défaut), et les suivants dans une liste au-dessus, une ligne par fichier avec son icône et son nom. Tout défile d'un bloc vers les fichiers plus anciens, jusqu'à 60 fichiers : les vignettes descendent et sortent par le bas. Les lignes se survolent, s'ouvrent et se glissent comme les vignettes.

Les réglages par défaut fixent le nombre de photos mises en avant, leur hauteur, la largeur du panneau, l'affichage du nom des fichiers et la taille de l'aperçu au survol. Chaque dossier peut avoir ses propres réglages : le bouton à curseurs de sa ligne les ouvre.

Le nom des captures n'est pas affiché ; l'option « Afficher le nom des fichiers » des réglages le rétablit. Les fichiers qui ne sont pas des images gardent toujours leur nom et s'ouvrent au clic dans leur app habituelle.

### Clavier, recherche et actions

- **Raccourci global** (⌃⌥⌘S par défaut, modifiable dans les réglages) : ouvre le panneau des captures tout à droite de l'écran, même sans icône dans le Dock.
- **Flèches** haut et bas pour parcourir les fichiers, **Entrée** pour ouvrir, **Espace** pour Coup d'œil, **⌘C** pour copier, **Échap** pour fermer.
- **Recherche** : tapez du texte, la liste se réduit aux fichiers dont le nom le contient, dans tout le dossier. Échap efface la recherche.
- **⌘-clic** sélectionne plusieurs fichiers, à glisser ou copier ensemble.
- **Clic droit** : ouvrir, ouvrir avec, Coup d'œil, copier, afficher dans le Finder, épingler, renommer, mettre à la corbeille.
- **Épingle** : au survol d'un fichier, une épingle apparaît à droite. Un fichier épinglé reste dans une colonne au bord droit de l'écran, d'où il se glisse autant de fois qu'on veut, jusqu'à ce qu'on le désépingle.
- En haut de la liste, les fichiers plus anciens se chargent à mesure qu'on défile.

### Mises à jour

SmartShot vérifie une fois par jour s'il existe une version plus récente sur GitHub et l'installe (réglable dans Général).

### Types de fichiers

- **Images** (PNG, JPEG, HEIC, GIF, TIFF, WebP, PSD, RAW…) : vignette, et aperçu au survol à leur taille réelle au plus.
- **Documents que Coup d'œil sait afficher** : PDF, vidéos (première image), documents Word, Excel, PowerPoint, Pages, Numbers, Keynote, texte, Markdown, code, CSV, JSON, HTML, RTF, SVG, polices, modèles 3D, et tout format pour lequel une app installée fournit un aperçu. Vignette, et aperçu au survol en grand (première page).
- **Le reste** (archives, images disque, apps, sous-dossiers, sons sans pochette) : icône du système, pas d'aperçu au survol.

Tous se glissent de la même façon. Les fichiers sont classés par date d'arrivée dans le dossier, comme dans les piles du Dock ; un téléchargement en cours n'apparaît qu'une fois terminé.

### Après une capture

Avec l'option « Afficher chaque nouveau fichier au-dessus de l'icône de son dossier », chaque nouvelle capture ou chaque téléchargement terminé apparaît seul pendant quelques secondes au-dessus de l'icône, prêt à être glissé. Il reste tant que la souris est dessus.

Cette option coupe la vignette flottante que macOS affiche en bas à droite après une capture : tant qu'elle est affichée, macOS n'écrit pas le fichier, ce qui le retarde d'environ 5 secondes. Décocher l'option rétablit la vignette de macOS.

### Plusieurs dossiers

Dans les réglages, « Ajouter un dossier… » crée une icône pour un autre dossier (Téléchargements, Documents…). Ajoutez-la au Dock comme la première. Le bouton « Icône » d'une ligne ouvre une bibliothèque de 130 symboles en 12 couleurs : choisissez la couleur, puis cliquez sur un symbole. Vous pouvez aussi y choisir votre propre image, ou revenir à l'icône par défaut ; si le Dock garde l'ancienne, retirez l'icône du Dock et glissez-la de nouveau.

macOS protège Téléchargements, Documents et le Bureau : au premier clic, il demande si SmartShot peut y accéder. Voir aussi [Dossiers protégés](#dossiers-protégés).

## Comment ça marche

- **Chaque icône du Dock est un document.** Les fichiers `.smartshot` de `~/Library/Application Support/SmartShot/` contiennent chacun le chemin d'un dossier. Un clic sur l'un d'eux l'ouvre avec SmartShot, qui affiche le panneau à l'endroit de la souris.
- **Les dossiers sont surveillés.** La liste et les vignettes sont prêtes avant le clic ; le panneau s'ouvre sans rien calculer.
- **Pourquoi `~/Pictures/Screenshots`.** Le dossier Images n'est pas protégé par macOS : aucune autorisation n'est demandée.
- **Réglages de macOS modifiés.** `location` et `show-thumbnail` du domaine `com.apple.screencapture`. Les anciennes valeurs sont gardées et rétablies par les réglages ou par la désinstallation.

## Dossiers protégés

Pour Téléchargements, Documents ou le Bureau, macOS demande une autorisation, liée à la signature de l'app. SmartShot n'étant pas signé avec un compte développeur Apple, sa signature change à chaque version : **l'autorisation est redemandée après chaque mise à jour**.

Si vous compilez vous-même, `./scripts/make-cert.sh` crée une fois pour toutes un certificat local dans votre trousseau ; `./scripts/install.sh` s'en sert ensuite, la signature reste stable et l'autorisation n'est plus redemandée sur ce Mac.

## Désinstaller

```sh
./scripts/uninstall.sh
```

Le script supprime l'app, son ouverture à la session, ses préférences et son journal, et rétablit les réglages de capture de macOS. Vos captures ne sont pas touchées. Retirez ensuite l'icône du Dock en la glissant hors du Dock.

## Développement

- `./scripts/build.sh` : compile et assemble `build/SmartShot.app` (certificat local s'il existe, sinon signature ad hoc).
- `./scripts/test.sh` : tests unitaires de `SmartShotCore` (tri, géométrie du panneau, placement de l'aperçu, document).
- `./scripts/release.sh` : prépare `build/SmartShot.zip`, l'archive universelle publiée sur GitHub.
- `./scripts/make-icon.sh` : régénère `Resources/AppIcon.icns` depuis `scripts/make-icon.swift`.
- Journal : `~/Library/Logs/SmartShot.log`.

Le plan et les décisions sont dans [PLAN.md](PLAN.md).
