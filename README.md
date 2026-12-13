# VHK Knives

Site vitrine statique en français, sans dépendance ni serveur applicatif.

L’identité visuelle retenue est « Forge contemporaine » : charbon, acier et cuivre.

## Prévisualiser

Ouvrir `index.html` dans un navigateur. Les photos de la galerie et la composition d’accueil sont servies depuis `assets/images/`. `presentation-couteaux.png` reprend la rosace du premier slide de `VHK-composition-couteaux.pptx` ; le médaillon VHK est superposé en HTML/CSS et aligné sur son cercle central. Ces éléments ne sont pas régénérés par le script de galerie.

## Mettre à jour la galerie depuis le classeur

Après avoir modifié `Base_donnée.xlsx` ou ajouté des photos dans `Couteaux`, `Cuir` ou `Photos`, lancer `build-gallery.ps1` depuis PowerShell. Le script reprend les ordres, descriptions et caractéristiques du classeur, puis met à jour `gallery-data.js`. Les fichiers contenus dans les sous-dossiers nommés `Archive` ou `Archives` sont ignorés. Les images du site sont redimensionnées à 1 800 px maximum et enregistrées en JPEG optimisé ; les originaux ne sont pas modifiés.

Les caractéristiques affichées pour les couteaux proviennent directement de `Base_donnée.xlsx`. Les pièces sans fiche complète restent présentées sans spécifications inventées.
