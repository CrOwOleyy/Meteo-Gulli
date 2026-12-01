# Guide : rigger et animer le singe (GLB)

Ce guide explique comment produire `assets/models/singe.glb` (et sa version
d'hiver `singe_froid.glb`) avec les animations attendues par l'appli.

Trois chemins :

- **A. Le script fourni** : génère Toboo, un singe cartoon original, déjà riggé et animé.
- **B. Ton propre modèle** : rig avec Mixamo ou à la main dans Blender, puis export GLB.
- **C. Un modèle statique déjà fait** (par exemple généré par IA) : `rig_perso.py`
  l'allège, lui met la tenue de Toboo, le rigge et l'anime automatiquement.

---

## 0. Ce que l'appli attend

| Clip    | Lecture        | Rôle                                               |
|---------|----------------|----------------------------------------------------|
| `idle`  | boucle         | respiration, léger balancement, clignement des yeux |
| `talk`  | boucle         | bouche qui bouge + petits gestes des mains          |
| `wave`  | une fois (1,8 s) | coucou                                           |
| `jump`  | une fois (1,5 s) | saut d'intro                                     |
| `sun`   | boucle         | danse joyeuse (soleil)                              |
| `cold`  | boucle         | grelotte, bras serrés (froid, neige)                |
| `rain`  | boucle         | s'abrite sous un parapluie (pluie, orage)           |
| `cloud` | boucle         | pose pensive, main au menton (nuageux, nuit)        |

Règles :

- Les noms doivent être **exactement** ceux-là (minuscules, sans accent).
- Un clip manquant n'est pas grave : l'appli rejoue `idle` à la place.
- Si `wave` ou `jump` n'ont pas la même durée, mets à jour
  `AppConstants.waveDuration` et `jumpDuration` dans `lib/core/constants.dart`.
- Dans Blender, le personnage regarde vers **-Y**, pieds à **z = 0**,
  taille d'environ 1,3 m. Échelle et rotations appliquées (Ctrl+A > All Transforms).
- `singe_froid.glb` (facultatif) = même squelette, mêmes clips, avec bonnet et écharpe.
  L'appli bascule dessus quand il fait 6 °C ou moins, ou quand il neige.

---

## A. Le script fourni

```powershell
& "C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe" --background --factory-startup `
  --python tools/blender/build_toboo.py -- `
  --out assets/models --blend tools/blender/toboo.blend --preview build/preview
```

Le script (`tools/blender/build_toboo.py`, Blender 4.2 ou plus récent) :

1. modélise Toboo avec des formes simples (t-shirt jaune à nuage, short en jean, baskets rouges) ;
2. crée une armature de 31 os : `root`, `hips`, `spine`, `chest`, `neck`, `head`,
   `jaw` (mâchoire), `eye_L/R` (clignement), bras, jambes, `tail_1..6`,
   plus deux os d'accessoires `prop_umbrella` et `prop_glasses` ;
3. pondère chaque partie du maillage sur son os (torse et queue avec des poids fondus) ;
4. calcule les 8 clips de façon procédurale, avec une IK à deux os pour placer les mains
   (menton, parapluie, bras croisés) et garder les pieds au sol ;
5. exporte `singe.glb` et `singe_froid.glb`, vérifie que les 8 clips sont présents,
   et enregistre `toboo.blend` pour retoucher à la main.

Options : `--preview dossier` rend une planche d'images de contrôle,
`--icons android/app/src/main/res` régénère l'icône de l'appli.

---

## B. Ton propre modèle

### B1. Préparer le maillage (Blender)

1. `Fichier > Importer > glTF 2.0` (ou FBX/OBJ).
2. Mets le personnage en **T-pose ou A-pose**, bras écartés du corps, doigts séparés.
   Un modèle livré en pose dynamique (bras pliés, doigts pointés) se rigge mal :
   il faut d'abord le remettre droit.
3. Regroupe le corps en un seul objet (Ctrl+J). Garde à part les accessoires
   (parapluie, lunettes, bonnet).
4. Face vers -Y, pieds au sol, puis Ctrl+A > All Transforms.
5. Vérifie les normales (Maille > Normales > Recalculer à l'extérieur) et supprime
   les doublons (Maille > Nettoyer > Fusionner par distance).

### B2. Squelette et poids, voie rapide : Mixamo

1. Exporte le maillage en FBX (Path Mode : Copy, Embed Textures coché).
2. Sur mixamo.com, téléverse le FBX et place les marqueurs (menton, poignets,
   coudes, genoux, aine). Choisis « Standard Skeleton ».
3. Télécharge le personnage riggé (FBX, **With Skin**), puis chaque animation
   en **Without Skin**, 30 images/s. « In Place » pour le saut. Pistes de recherche :
   *breathing idle* (idle), *talking* (talk), *waving* (wave), *jump* (jump),
   *dancing* (sun), *shiver* ou *cold* (cold), *thinking* (cloud).
   Pour `rain`, prends une pose debout et ajoute le parapluie (voir B5).
4. Dans Blender, importe le FBX « With Skin », puis chaque animation.
   Dans l'éditeur d'actions, assigne chaque action à l'armature principale,
   **renomme-la** (`idle`, `talk`…), coche le bouclier (« fake user »),
   et supprime les armatures importées en double.

### B2 bis. Squelette et poids à la main

1. `Ajouter > Armature`. En mode Édition, crée les os : bassin, colonne, poitrine,
   cou, tête, puis bras, avant-bras et mains de chaque côté, cuisses, tibias et
   pieds, et la queue en 4 à 6 os. Nomme les côtés `_L` et `_R`.
2. Vérifie le roll des os (Ctrl+R) : l'axe Z local de chaque os doit pointer dans
   la même direction des deux côtés.
3. Sélectionne le maillage puis l'armature, Ctrl+P > **Avec poids automatiques**.
4. En mode Pose, plie chaque articulation. Corrige les zones qui se déforment mal
   en Weight Paint (épaules, aisselles, bassin, base de la queue).
5. `Poids > Limiter le total = 4` puis `Poids > Normaliser tout` (glTF accepte
   au maximum 4 influences par sommet).

### B3. La bouche : os de mâchoire (recommandé) ou shape key

**Os `jaw`** (ce que fait Toboo) :

1. En mode Édition de l'armature, ajoute un os `jaw` enfant de `head`.
   Sa tête se place sous les oreilles (charnière), sa queue vers le menton.
2. En Weight Paint, peins le menton et la lèvre inférieure sur `jaw` à 1,0,
   avec une transition douce vers 0 au niveau des joues. Les dents et la langue
   du bas vont à 100 % sur `jaw`.
3. Si la bouche s'ouvre sur du vide, ajoute dans la tête une forme sombre
   (« intérieur de bouche ») pondérée sur `head`.

**Shape key** (alternative) :

1. Sur le maillage, ajoute une clé de base, puis une clé `bouche_ouverte`.
   Sculpte la bouche ouverte dans cette clé.
2. Anime sa valeur (0 → 1) dans le clip `talk`. À l'export, coche
   *Shape Keys* et *Shape Key Animations*.

### B4. Animer les clips

- Une action par clip, nommée exactement comme dans le tableau.
- Clips en boucle : la première et la dernière image doivent être identiques.
- `talk` : mâchoire de 0° à 15-20° toutes les 3 à 4 images, en variant l'amplitude.
  Ajoute un hochement de tête et un geste de main. Une boucle d'environ 1,2 s suffit,
  l'appli la répète tant que Toboo parle.
- `wave` et `jump` commencent et finissent dans la pose de `idle` : la transition
  reste douce.
- Garde les pieds au sol (IK sur les jambes ou contrainte « Child Of » désactivée
  avant export), puis cuis les contraintes : `Pose > Animation > Cuire l'action`,
  avec *Visual Keying* et *Clear Constraints* cochés.

### B5. Accessoires visibles dans un seul clip (parapluie, lunettes)

glTF ne sait pas masquer un objet clip par clip. L'astuce : **l'échelle d'un os**.

1. Ajoute un os `prop_umbrella` enfant de la main droite (ou `prop_glasses`
   enfant de la tête).
2. Pondère le parapluie à 100 % sur cet os.
3. Dans **tous** les clips, clé d'échelle 0,001 sur cet os. Seul `rain` a
   l'échelle 1.
4. À l'export, décoche *Use Rest Position Armature* : la pose exportée par
   défaut a ainsi le parapluie caché.

### B6. Tenue d'hiver

Duplique le fichier, ajoute bonnet et écharpe pondérés sur `head` et `chest`,
et exporte `singe_froid.glb` avec les mêmes actions. Sans ce fichier, supprime
la constante `modelWinter` ou garde la même valeur que `modelSummer`.

### B7. Export GLB

`Fichier > Exporter > glTF 2.0` :

- Format : **glTF Binary (.glb)**
- Inclure : *Objets sélectionnés* (armature et maillages)
- Données > Maillage : *Appliquer les modificateurs* **décoché** (l'Armature doit rester)
- Données > Armature : *Use Rest Position Armature* décoché si tu utilises B5
- Animation : mode **Actions**, *Toujours échantillonner les animations* coché,
  *Optimiser la taille des animations* décoché
- Shape keys : coché seulement si tu as suivi l'option shape key

Copie le fichier dans `assets/models/singe.glb`, puis lance `flutter run`.
Les clips trouvés s'affichent dans les journaux si l'un d'eux manque.

### B8. Vérifier sans téléphone

Réimporte le GLB dans un Blender vide : les 8 actions doivent apparaître dans
l'éditeur d'actions. Tu peux aussi relancer `build_toboo.py` avec `--preview`
pour comparer avec Toboo.

---

## C. Rigger un modèle statique avec `rig_perso.py`

Pour un singe livré d'un bloc, sans squelette ni animation (typiquement un
modèle généré par IA : un seul maillage très dense, textures en atlas).

```powershell
& "C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe" --background --factory-startup `
  --python tools/blender/rig_perso.py -- `
  --src C:\chemin\vers\model.glb --joints tools/blender/perso_joints.json `
  --out build/singe_perso --preview build/singe_perso/preview --blend build/singe_perso/perso.blend
```

Le script enchaîne :

1. **Préparation** : soudure des coutures UV (le fichier d'origine est découpé
   en milliers de morceaux), allègement à environ 42 000 faces, hauteur 1,35 m,
   pieds au sol, face vers -Y.
2. **Tenue originale** : la chemise devient un t-shirt jaune et le short un
   jean. La recoloration se fait dans la texture, uniquement dans des masques
   calculés à partir des faces du torse et du short (l'atlas est éparpillé :
   une recoloration globale toucherait aussi les yeux). Un petit nuage blanc
   est ajouté sur la poitrine.
3. **Squelette** lu dans `perso_joints.json`, plus `root`, `prop_glasses` et
   `prop_umbrella` (dans la main gauche).
4. **Poids** : la diffusion de chaleur de Blender échoue sur ce genre de
   maillage. Elle est donc calculée sur un clone remaillé en voxels, puis
   transférée au vrai maillage. Les mélanges impossibles (main/cuisse,
   gauche/droite…) sont retirés, la mâchoire reçoit un dégradé sous la ligne
   de bouche, et chaque sommet garde au maximum 4 influences.
5. **Accessoires** placés d'après le corps : lunettes devant les yeux,
   parapluie, bonnet et écharpe (taille du cou mesurée sur le maillage).
6. **Les 8 clips**, avec des cibles relatives à ce corps.
7. **Export** de `singe.glb` et `singe_froid.glb` (environ 3,1 Mo chacun,
   textures 1K en JPEG), vérification des clips, et une planche d'aperçus
   dans `preview/planche.png`.

**`perso_joints.json`** contient les articulations, mesurées sur le modèle
*après* l'étape 1 : vues orthographiques quadrillées, centres des sommets
voisins, puis squelette superposé en transparence pour contrôle. Pour un autre
modèle, il faut refaire ces mesures. Les repères des yeux, du menton et de la
pose de repos des bras sont aussi en tête des sections « Poses et clips » et
« Accessoires » du script.

**Limites propres au modèle actuel :**

- Son bras droit pend collé au dos et au short, et la géométrie est soudée à
  cet endroit. Lever ce bras étire la peau, quels que soient les poids. Le
  bras droit ne fait donc que de petits gestes, et le bras gauche (levé et
  libre dans la pose d'origine) porte le coucou, le parapluie, la main au
  menton et les gestes de la parole.
- La bouche fait partie du maillage, sans intérieur modélisé : la mâchoire
  s'ouvre au maximum de 9°.
- Pas de paupières, donc pas de clignement des yeux.

Les fichiers sont produits dans `build/singe_perso/`, puis copiés dans
`assets/models/` : ce sont eux que l'appli utilise actuellement. Pour revenir
au singe procédural, relance `build_toboo.py` (chemin A).
