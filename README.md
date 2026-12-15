<p align="center">
  <img src="docs/icone.png" width="128" alt="Icône de SmartShot">
</p>

<h1 align="center">SmartShot</h1>

<p align="center">
  <strong>Vos captures d'écran et vos fichiers récents, à un clic du Dock.</strong><br>
  Survolez pour voir en grand. Glissez où vous voulez. C'est tout.
</p>

<p align="center">
  macOS 14 ou plus récent · Apple Silicon et Intel · Gratuit · Aucun compte, aucune donnée envoyée
</p>

<p align="center">
  <img src="docs/apercu.jpg" alt="Le panneau de SmartShot au-dessus du Dock, avec l'aperçu en grand d'une capture et la colonne des épingles">
</p>

```sh
curl -fsSL https://raw.githubusercontent.com/victorgrauw/smartshot/main/get.sh | bash
```

## Retrouver une capture ne devrait pas prendre dix secondes

Vous venez de prendre une capture d'écran. Elle est quelque part : sur le Bureau, dans un dossier, sous une vignette minuscule qui ne vous dit rien. Il faut ouvrir le Finder, chercher, ouvrir trois fichiers avant de tomber sur le bon, puis le glisser enfin là où vous en aviez besoin.

SmartShot remplace tout ça par un geste. Un clic sur son icône dans le Dock, et vos derniers fichiers sont là, les plus récents en bas, sous la main. Vous passez la souris dessus : chacun s'affiche en grand, à sa taille réelle, sans rien ouvrir. Vous avez trouvé le bon ? Glissez-le dans votre message, votre document, votre maquette.

Et ça ne s'arrête pas aux captures. Téléchargements, Documents, le dossier de votre projet en cours : chaque dossier peut avoir sa propre icône dans le Dock, et se parcourt de la même façon.

## Ce que SmartShot fait pour vous

### Voir tout de suite, en grand

Le survol suffit. Une capture, une photo, un PDF, une vidéo, un document Pages ou Word : l'aperçu s'ouvre à côté du panneau, aussi grand que l'écran le permet, jusqu'à la taille réelle du fichier. Le nom du fichier est toujours écrit dessous. Vous parcourez vingt fichiers en quelques secondes, sans en ouvrir un seul.

<p align="center">
  <img src="docs/pdf.jpg" alt="Aperçu en grand d'une facture PDF au survol">
</p>

### Glisser, copier, épingler

- **Glissez** un fichier depuis le panneau vers n'importe quelle app. L'original reste à sa place.
- **Copiez** d'un ⌘C, ou avec le bouton Copier qui apparaît à chaque nouvelle capture.
- **Sélectionnez-en plusieurs** par ⌘-clic pour les glisser ou les copier ensemble.
- **Épinglez** ceux qui vont resservir : ils restent dans une petite colonne au bord de l'écran, que vous placez où vous voulez. Vous les glissez autant de fois que nécessaire, et ils s'en vont quand vous les désépinglez.

### Une liste qui va vite

Les fichiers les plus récents sont en grandes vignettes, les suivants dans une liste compacte au-dessus. Tout défile d'un bloc vers les plus anciens, sans limite : la suite du dossier se charge à mesure que vous remontez.

Et si vous savez ce que vous cherchez, tapez-le. La liste se réduit aussitôt aux fichiers dont le nom correspond, dans tout le dossier.

<p align="center">
  <img src="docs/panneaux.jpg" alt="Le panneau avec sa liste, la recherche au clavier et le panneau d'une nouvelle capture">
</p>

### La nouvelle capture, prête avant vous

À chaque capture, à chaque téléchargement terminé, le fichier apparaît seul quelques secondes en bas à droite de l'écran où vous travaillez. Vous le glissez, vous le copiez, vous le jetez, ou vous ouvrez toute la liste. Sans attendre : SmartShot coupe la vignette flottante de macOS, qui retarde l'arrivée du fichier d'environ cinq secondes.

### Tout au clavier, si vous préférez

Un raccourci global ouvre le panneau depuis n'importe quelle app, même sans icône dans le Dock.

| Touche | Action |
| --- | --- |
| ⌃⌥⌘S (modifiable) | Ouvrir le panneau des captures |
| ↑ ↓ | Parcourir les fichiers, avec l'aperçu en grand |
| Entrée | Ouvrir le fichier |
| Espace | Coup d'œil |
| ⌘C | Copier |
| Du texte | Chercher par nom dans tout le dossier |
| Échap | Effacer la recherche, puis fermer |

Le clic droit propose le reste : ouvrir avec une autre app, afficher dans le Finder, renommer, épingler, mettre à la corbeille.

### Un Dock à votre image

Ajoutez autant de dossiers que vous voulez, et donnez à chacun son icône : 130 symboles, 12 couleurs, ou votre propre image. Chaque dossier garde aussi ses propres réglages : nombre de vignettes, taille, largeur du panneau, noms ou dates.

<p align="center">
  <img src="docs/icones.jpg" alt="La bibliothèque d'icônes de SmartShot">
</p>

### Discret et respectueux

SmartShot tourne en fond. Il n'apparaît ni parmi les apps du Dock ni dans ⌘Tab, et ne prend jamais la main sur l'app que vous utilisez. Vos fichiers ne quittent pas votre Mac : pas de compte, pas de statistiques. La seule connexion est une vérification quotidienne des mises à jour sur GitHub, que vous pouvez couper.

## Installer

Il faut un Mac sous macOS 14 ou plus récent (Apple Silicon ou Intel). Ouvrez l'app **Terminal**, collez cette ligne et appuyez sur Entrée :

```sh
curl -fsSL https://raw.githubusercontent.com/victorgrauw/smartshot/main/get.sh | bash
```

La commande télécharge la dernière version, la copie dans `/Applications/SmartShot.app` et la lance. Ensuite, SmartShot se met à jour tout seul.

**Pourquoi le Terminal ?** SmartShot n'est pas signé avec un compte développeur Apple (payant). Téléchargée depuis un navigateur, l'app serait bloquée par macOS à l'ouverture. Le script est court et lisible : [get.sh](get.sh).

### Premiers pas

Au premier lancement, la fenêtre de réglages s'ouvre :

1. Sur la ligne **Captures**, cliquez sur « Ajouter au Dock », puis glissez l'icône affichée jusque dans le Dock, à droite du trait de séparation.
2. Cliquez sur « Les envoyer dans ~/Pictures/Screenshots » pour que les captures de macOS arrivent dans ce dossier.
3. Prenez une capture (⇧⌘4) : elle apparaît en bas à droite de l'écran. Cliquez sur l'icône du Dock pour voir toutes les autres.

Pour retrouver les réglages ou quitter SmartShot, ouvrez l'app SmartShot (Spotlight ou dossier Applications), ou cliquez sur la roue dentée en haut du panneau.

## En détail

### Dans le panneau

- **Clic sur l'icône du Dock** : le panneau s'ouvre au-dessus du Dock. Un second clic, Échap ou un clic ailleurs le referme.
- **Survol** : le fichier s'affiche en grand à côté du panneau.
- **Clic** : le fichier s'ouvre dans son app habituelle (Aperçu pour une capture).
- **Glisser** : le fichier se dépose dans une app ou un dossier.
- **Épingle** : elle apparaît à droite du fichier survolé.
- **En haut du panneau** : la roue dentée ouvre les réglages, le dossier ouvre le Finder.

Les fichiers sont classés par date d'arrivée dans le dossier, comme dans les piles du Dock. Un téléchargement en cours n'apparaît qu'une fois terminé. Dans la liste, vous pouvez afficher la date d'arrivée à la place du nom.

### Types de fichiers

- **Images** (PNG, JPEG, HEIC, GIF, TIFF, WebP, PSD, RAW…) : vignette, et aperçu au survol jusqu'à leur taille réelle.
- **Documents que Coup d'œil sait afficher** : PDF, vidéos (première image), documents Word, Excel, PowerPoint, Pages, Numbers, Keynote, texte, Markdown, code, CSV, JSON, HTML, RTF, SVG, polices, modèles 3D, et tout format pour lequel une app installée fournit un aperçu. Vignette, et aperçu au survol en grand (première page).
- **Le reste** (archives, images disque, apps, sous-dossiers) : l'icône du fichier et son nom.

### Plusieurs dossiers

Dans les réglages, « Ajouter un dossier… » crée une icône pour un autre dossier. Ajoutez-la au Dock comme la première. Le bouton « Icône » de sa ligne ouvre la bibliothèque : choisissez la couleur, puis cliquez sur un symbole. Si le Dock garde l'ancienne icône, retirez-la du Dock et glissez-la de nouveau.

### Plusieurs écrans

Le nouveau fichier et la colonne des épingles s'affichent sur l'écran où vous travaillez. Un réglage permet de les garder sur l'écran principal.

### Dossiers protégés

macOS protège Téléchargements, Documents et le Bureau : au premier clic, il demande si SmartShot peut y accéder. Cette autorisation est liée à la signature de l'app. SmartShot n'étant pas signé avec un compte développeur Apple, sa signature change à chaque version : **l'autorisation est redemandée après chaque mise à jour**. Le dossier des captures (`~/Pictures/Screenshots`) n'est pas concerné.

Si vous compilez vous-même, `./scripts/make-cert.sh` crée une fois pour toutes un certificat local dans votre trousseau ; `./scripts/install.sh` s'en sert ensuite, la signature reste stable et l'autorisation n'est plus redemandée sur ce Mac.

### Comment ça marche

- **Chaque icône du Dock est un document.** Les fichiers `.smartshot` de `~/Library/Application Support/SmartShot/` contiennent chacun le chemin d'un dossier. Un clic sur l'un d'eux l'ouvre avec SmartShot, qui affiche le panneau à l'endroit de la souris.
- **Les dossiers sont surveillés.** La liste et les vignettes sont prêtes avant le clic ; le panneau s'ouvre sans rien calculer.
- **Réglages de macOS modifiés.** `location` et `show-thumbnail` du domaine `com.apple.screencapture`. Les anciennes valeurs sont gardées et rétablies par les réglages ou par la désinstallation.

## Désinstaller

```sh
curl -fsSL https://raw.githubusercontent.com/victorgrauw/smartshot/main/scripts/uninstall.sh | bash -s -- --yes
```

Le script supprime l'app, son ouverture à la session, ses préférences et son journal, et rétablit les réglages de capture de macOS. Vos captures ne sont pas touchées. Retirez ensuite l'icône du Dock en la glissant hors du Dock.

## Développement

SmartShot est écrit en Swift avec AppKit, sans dépendance, et se compile sans Xcode : il suffit des outils en ligne de commande d'Apple (`xcode-select --install`).

- `./scripts/install.sh` : compile, installe dans `/Applications` et lance.
- `./scripts/build.sh` : compile et assemble `build/SmartShot.app` (certificat local s'il existe, sinon signature ad hoc).
- `./scripts/test.sh` : tests unitaires de `SmartShotCore` (tri, géométrie du panneau, placement de l'aperçu, document).
- `./scripts/release.sh` : prépare `build/SmartShot.zip`, l'archive universelle publiée sur GitHub.
- `./scripts/make-icon.sh` : régénère `Resources/AppIcon.icns` depuis `scripts/make-icon.swift`.
- `./scripts/make-screenshots.sh` : régénère les images de cette page. Ce sont les vraies vues de l'app, dessinées avec des fichiers de démonstration sur un fond d'illustration.
- Journal : `~/Library/Logs/SmartShot.log`.

Le plan et les décisions sont dans [PLAN.md](PLAN.md).
