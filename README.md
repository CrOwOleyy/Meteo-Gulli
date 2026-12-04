# Météo Toboo

Appli Android de météo pour les enfants et la famille. **Toboo**, un singe
cartoon en 3D, présente la météo à voix haute, avec une animation adaptée au
temps qu'il fait.

- Au lancement, l'appli s'ouvre directement sur l'accueil : Toboo saute, fait
  coucou, dit bonjour selon le moment de la journée et présente la météo.
- Météo du jour : ville, température, min et max, grosse icône, vent,
  probabilité de pluie. Toboo parle (`talk`), puis mime la météo (`sun`,
  `cloud`, `rain`, `cold`).
- Heures : les 24 heures de la journée choisie, ouvertes sur l'heure actuelle.
  Touche une heure, Toboo l'annonce. Le bouton doré « + d'infos » (ou un appui
  long sur une heure) ouvre « La météo en détail » : ressenti, humidité, vent
  et sa direction, pression, lever et coucher du soleil, indice UV,
  visibilité, qualité de l'air, pluie et nuages, chaque case avec son dessin.
  Touche une case, Toboo l'explique avec des mots d'enfant. L'humidité et
  l'heure du coucher du soleil sont aussi dans le panneau bleu.
- 7 jours : touche un jour, Toboo l'annonce.
- Répliques : 70 par type de temps (soleil, nuages, pluie, neige, orage, nuit,
  froid sec) dans `lib/domain/phrases/`, tirées sans répétition. Pour une ville
  étrangère, Toboo cite le pays, dit bonjour dans la langue locale et raconte
  une anecdote ; il parle aussi des saisons inversées de l'hémisphère sud.
- Voix d'enfant : très aiguë et posée par défaut, réglable (hauteur, vitesse,
  choix de la voix française installée) dans les réglages.
- Bulle de Toboo : elle s'agrandit quand il a beaucoup à dire, se replie
  après, et s'ouvre ou se ferme d'un toucher.
- Widgets d'écran d'accueil (appui long sur l'écran d'accueil, puis
  *Widgets*, *Météo Toboo*) : mini (2x1), rond (2x2), carré (2x2), bandeau
  (4x1), heures (4x2), semaine (4x3) et « Toboo parle » (2x3). Ils sont mis à
  jour à chaque ouverture de l'appli et toutes les heures en arrière-plan
  (WorkManager, ville et unité de l'appli). Les icônes des widgets se
  régénèrent avec `flutter test tool/render_widget_icons_test.dart`.
- Carte : la carte montre le pays de la ville choisie. Pour la France, la
  carte en relief avec 10 grandes villes ; pour une ville étrangère (Alger,
  Tokyo...), son pays dessiné en relief orange avec ses grandes villes (la
  France et la Corse ensemble, les États-Unis sans l'Alaska, La Réunion
  seule). Un seul appel Open-Meteo pour toutes les villes. Touche une ville,
  Toboo te dit le temps qu'il y fait. Une épingle montre ta ville.
- Recherche de ville avec historique, réglages de la voix, du volume, de l'unité
  et de la position.
- Hors ligne : la dernière météo reste affichée.

Données : [Open-Meteo](https://open-meteo.com) (prévisions et qualité de
l'air, gratuit, sans clé d'API). Contours des pays et grandes villes :
[Natural Earth](https://www.naturalearthdata.com) (domaine public), réduits
dans `assets/geo/world.json` par `tools/geo/build_world.py`.

## Look « bulletin météo télé »

Les éléments visuels sont de vrais rendus 3D faits dans Blender
(`assets/ui/`) : nuages volumineux, soleil, gouttes, flocons, éclair, lune,
logo en relief doré, carte de France en relief, portrait et silhouette du
singe. L'interface les anime (rayons qui tournent, nuages qui flottent,
pluie et neige qui tombent, éclair qui clignote). Autour : titres en capitales
arrondies contourées, panneaux brillants avec ombre « sticker », ciel pailleté
façon plateau télé, transitions en soleil et en carton qui se retourne. Tout
est original : aucun logo ni nom de chaîne.

| Soleil et heures | Carte | 7 jours | Nuit | Neige | Orage | Réglages |
|---|---|---|---|---|---|---|
| ![](docs/captures/soleil.png) | ![](docs/captures/carte.png) | ![](docs/captures/7jours.png) | ![](docs/captures/nuit.png) | ![](docs/captures/neige.png) | ![](docs/captures/orage.png) | ![](docs/captures/reglages.png) |

(Captures des tests de rendu : la WebView n'existant pas en test, le singe y
apparaît via son rendu fixe ; dans l'appli, c'est le modèle 3D animé.)

Pour régénérer les rendus (après avoir changé le singe, par exemple) :

```powershell
& "C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe" --background --factory-startup --python tools/blender/render_ui_assets.py -- --out assets/ui --monkey build/singe_perso/perso.blend --icons android/app/src/main/res
```

Le script écrit aussi `lib/core/france_3d_layout.dart` (projection de la carte
en relief, pour placer les villes).

Pour régénérer les contours des pays (fichiers GeoJSON de Natural Earth,
`ne_50m_admin_0_countries` et `ne_10m_populated_places_simple`, posés dans un
même dossier) :

```powershell
python tools/geo/build_world.py C:/chemin/vers/naturalearth
```

## Lancer le projet

Prérequis : Flutter 3.50 ou plus récent (Dart 3.14), Android SDK (API 36), JDK 17 ou plus.

```powershell
flutter pub get
flutter run
```

(téléphone branché en débogage USB, ou émulateur Android)

## Générer et installer l'APK

```powershell
flutter build apk --release
```

L'APK est dans `build/app/outputs/flutter-apk/app-release.apk`. Pour l'installer
sur un téléphone branché :

```powershell
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Tu peux aussi copier le fichier sur le téléphone et l'ouvrir (autoriser
« Installer des applis inconnues »). `flutter build apk --split-per-abi` produit
des APK plus légers, un par type de processeur.

**Intégration continue** : à chaque push sur `main`, GitHub Actions
(`.github/workflows/build-apk.yml`) lance l'analyse, les tests, puis compile
l'APK release et le publie dans la release « latest ». Le dernier APK se
télécharge toujours au même lien :
[meteo-toboo.apk](https://github.com/CrOwOleyy/Meteo-Gulli/releases/download/latest/meteo-toboo.apk)
(ou page *Releases* du dépôt). Chaque build garde aussi une copie zippée dans
l'onglet *Actions*, rubrique *Artifacts* (30 jours). On peut relancer un
build à la main avec *Run workflow*.

**Signature** : sans configuration, l'APK release est signé avec la clé de debug.
Ça suffit pour l'installer, pas pour le Play Store. Pour une vraie clé :

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\toboo.jks -keyalg RSA -keysize 2048 -validity 10000 -alias toboo
```

puis crée `android/key.properties` (ignoré par git) :

```
storeFile=C:/Users/<toi>/toboo.jks
storePassword=...
keyAlias=toboo
keyPassword=...
```

## Permissions Android

Déclarées dans [`android/app/src/main/AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml) :

| Permission               | Pourquoi                                                    |
|--------------------------|-------------------------------------------------------------|
| `INTERNET`               | météo et géocodage Open-Meteo, serveur local du singe 3D     |
| `ACCESS_COARSE_LOCATION` | trouver la ville (une position approximative suffit)         |
| `ACCESS_FINE_LOCATION`   | proposée par Android avec la précédente, jamais obligatoire  |

Le manifeste déclare aussi :

- une requête `TTS_SERVICE`, pour trouver le moteur de synthèse vocale (Android 11+) ;
- `network_security_config.xml` : HTTPS obligatoire partout sauf `127.0.0.1`,
  où le visualiseur 3D sert model-viewer et le GLB à sa WebView ;
- l'orientation portrait et le nom affiché « Météo Toboo ».

Si la position est refusée, l'appli reprend la dernière ville choisie, ou
propose la recherche.

## Le singe 3D

`assets/models/singe.glb` (tenue normale) et `singe_froid.glb` (bonnet et
écharpe, utilisé à 6 °C ou moins, ou quand il neige). Clips : `idle`, `talk`,
`wave`, `jump`, `sun`, `cold`, `rain`, `cloud`. Un clip manquant est remplacé
par `idle`. Si le GLB ne charge pas, un Toboo 2D prend le relais.

Les GLB actuels viennent du modèle de l'utilisateur, allégé, rhabillé (t-shirt
jaune, short en jean), riggé et animé par `tools/blender/rig_perso.py`. Le
singe d'origine, entièrement procédural, se régénère avec
`tools/blender/build_toboo.py`. Les deux méthodes, ainsi que le rig d'un autre
modèle, sont décrites dans [`docs/GUIDE_RIG.md`](docs/GUIDE_RIG.md).

## Architecture

```
lib/
  core/     thème, couleurs, polices, constantes, dates en français,
            contours des pays (world_geo.dart)
  data/     client Open-Meteo, modèles, cache local, position, voix (TTS)
  domain/   correspondance WMO → météo (weather_mapping.dart), phrases de Toboo,
            contrôleurs Riverpod (météo, réglages, metteur en scène du singe)
  ui/       écrans (accueil, recherche, réglages), singe 3D, décors animés, fiche détaillée,
            style télé (tv_style.dart), carte de France (france_map.dart)
tools/blender/rig_perso.py     rig et animations du modèle fourni (GLB actuels)
tools/blender/render_ui_assets.py  rendus 3D de l'interface (assets/ui/)
tools/blender/build_toboo.py   singe procédural d'origine (modèle, rig, animations)
test/       correspondance des 6 cas météo, phrases, cache, unités
```

Tests : `flutter test` ; analyse : `flutter analyze`.

## Crédits

- Météo : Open-Meteo.com, données sous licence CC BY 4.0 ; qualité de l'air
  d'après les données Copernicus Atmosphere Monitoring Service (CAMS)
- Contours des pays et villes : Natural Earth, domaine public
- Polices : Fredoka et Varela Round, SIL Open Font License (`assets/fonts/OFL-*.txt`)
- Rendu 3D : model-viewer (Apache 2.0), via `flutter_3d_controller`
- Toboo est un personnage original créé pour ce projet.
