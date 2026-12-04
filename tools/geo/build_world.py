# -*- coding: utf-8 -*-
"""Carte du monde hors ligne pour l'onglet carte de Météo Toboo.

    python -I tools/geo/build_world.py <dossier_naturalearth>

Entrées (Natural Earth, domaine public) :
    ne_50m_admin_0_countries.geojson
    ne_10m_populated_places_simple.geojson

Sortie : assets/geo/world.json, compact :
    {"v":1,"c":{"DZ":{"n":"Algérie","p":[[x,y,...],...],"g":[0,...],"t":[["Alger",x,y],...]}}}
    x = round(lon*100), y = round(lat*100), longitudes déroulées par pays
    p : contours extérieurs simplifiés (plus grande partie en premier)
    g : groupe de chaque contour (0 = groupe de la plus grande partie)
    t : grandes villes, capitale d'abord, noms en français
"""
import json
import math
import os
import sys
import unicodedata

ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.normpath(os.path.join(ICI, '..', '..', 'assets', 'geo', 'world.json'))

# Entités sans code ISO rattachées à un pays (par ADM0_A3), les autres sont ignorées.
FUSIONS = {'SOL': 'SO', 'CYN': 'CY'}
# Codes de villes sans contour dans le fichier des frontières.
CODES_VILLES = {'SJ': 'NO'}
# Classes de lieux qui ne sont pas des villes.
CLASSES_EXCLUES = {'Scientific station', 'Meteorological Station', 'Historic place'}
# Erreurs connues du fichier des villes (population fausse).
EXCLUSIONS = {('DZ', 'Arak')}
# Noms de pays plus courants que NAME_FR.
NOMS_PAYS = {'CN': 'Chine', 'SX': 'Sint Maarten', 'PN': 'Îles Pitcairn'}

TOL_MIN = 0.008          # tolérance minimale de simplification (degrés)
TOL_REL = 0.0035         # tolérance relative à la diagonale de la plus grande partie
AIRE_MIN = 0.004         # aire minimale relative à la plus grande partie
GROUPE_MIN = 1.0         # distance minimale de regroupement (degrés)
GROUPE_REL = 0.2         # distance de regroupement relative à la diagonale
ARCHIPEL_MIN = 12        # parties gardées au minimum pour un archipel
ARCHIPEL_AIRE = 0.75     # archipel : moins de 75 % de l'aire gardée
OUEST_US = -129.0        # Alaska et Hawaï ne rejoignent jamais les États contigus
VILLES_MAX = 40
VILLES_MIN = 3
POP_MIN = 50000
PRES_VILLE = 0.1         # une ville à moins de 0,1 degré d'une île la rattache

# Noms français usuels des villes, par pays (clé : champ `name`, espaces normalisés).
# Seuls les noms qui changent en français sont listés.
EXONYMS_FR = {
    'AD': {'Andorra': 'Andorre-la-Vieille'},
    'AE': {'Abu Dhabi': 'Abou Dabi', 'Dubai': 'Dubaï', 'Sharjah': 'Charjah', 'Al Ayn': 'Al-Aïn',
           'Ras al Khaymah': 'Ras el Khaïmah', 'Al Fujayrah': 'Fujaïrah', 'Jabal Ali': 'Jebel Ali'},
    'AF': {'Kabul': 'Kaboul', 'Herat': 'Hérat'},
    'AM': {'Yerevan': 'Erevan'},
    'AT': {'Vienna': 'Vienne', 'Salzburg': 'Salzbourg'},
    'AU': {'Adelaide': 'Adélaïde'},
    'AZ': {'Baku': 'Bakou', 'Ganca': 'Gandja', 'Sumqayt': 'Soumgaït', 'Naxcivan': 'Nakhitchevan'},
    'BD': {'Dhaka': 'Dacca', 'Chattogram': 'Chittagong', 'Jashore': 'Jessore', 'Barishal': 'Barisal'},
    'BE': {'Brussels': 'Bruxelles', 'Antwerpen': 'Anvers', 'Antwerp': 'Anvers', 'Gent': 'Gand',
           'Ghent': 'Gand', 'Brugge': 'Bruges', 'Leuven': 'Louvain', 'Kortrijk': 'Courtrai',
           'Mechelen': 'Malines', 'Oostende': 'Ostende'},
    'BF': {'Bobo Dioulasso': 'Bobo-Dioulasso'},
    'BG': {'Burgas': 'Bourgas', 'Ruse': 'Roussé', 'Dobrich': 'Dobritch', 'Shumen': 'Choumen',
           'Khaskovo': 'Haskovo', 'Turnovo': 'Veliko Tarnovo'},
    'BR': {'Brasília': 'Brasilia'},
    'BT': {'Thimphu': 'Thimphou'},
    'BY': {'Homyel': 'Gomel', 'Mahilyow': 'Moguilev', 'Vitsyebsk': 'Vitebsk', 'Hrodna': 'Grodno',
           'Babruysk': 'Babrouïsk', 'Baranavichy': 'Baranovitchi', 'Barysaw': 'Borissov',
           'Orsha': 'Orcha', 'Mazyr': 'Mozyr', 'Maladzyechna': 'Molodetchno', 'Polatsk': 'Polotsk'},
    'CA': {'Quebec': 'Québec', 'Montreal': 'Montréal'},
    'CG': {'Loubomo': 'Dolisie'},
    'CH': {'Bern': 'Berne', 'Geneva': 'Genève', 'Zürich': 'Zurich', 'Basel': 'Bâle',
           'Luzern': 'Lucerne', 'Biel': 'Bienne', 'Saint Gallen': 'Saint-Gall'},
    'CI': {'Grand Bassam': 'Grand-Bassam'},
    'CN': {'Beijing': 'Pékin', 'Guangzhou': 'Canton', 'Nanjing': 'Nankin', 'Xian': "Xi'an",
           'Shenyeng': 'Shenyang'},
    'CO': {'Cartagena': 'Carthagène'},
    'CU': {'Havana': 'La Havane'},
    'CY': {'Nicosia': 'Nicosie', 'Lemosos': 'Limassol', 'Larnaka': 'Larnaca',
           'Famagusta': 'Famagouste'},
    'CZ': {'Pizen': 'Plzeň', 'Usti Nad Labem': 'Ústí nad Labem'},
    'DE': {'Frankfurt': 'Francfort', 'Hamburg': 'Hambourg', 'Nürnberg': 'Nuremberg',
           'Bremen': 'Brême', 'Hanover': 'Hanovre', 'Saarbrücken': 'Sarrebruck', 'Dresden': 'Dresde',
           'Aachen': 'Aix-la-Chapelle', 'Mainz': 'Mayence', 'Koblenz': 'Coblence', 'Trier': 'Trèves',
           'Braunschweig': 'Brunswick', 'Freiburg': 'Fribourg-en-Brisgau', 'Regensburg': 'Ratisbonne',
           'Augsburg': 'Augsbourg', 'Würzburg': 'Wurtzbourg', 'Magdeburg': 'Magdebourg',
           'Köln': 'Cologne', 'München': 'Munich'},
    'DJ': {'Ali Sabih': 'Ali Sabieh'},
    'DK': {'København': 'Copenhague', 'Copenhagen': 'Copenhague', 'Århus': 'Aarhus'},
    'DO': {'Santo Domingo': 'Saint-Domingue'},
    'DZ': {'Algiers': 'Alger', 'Tlimcen': 'Tlemcen', 'Sidi bel Abbes': 'Sidi Bel Abbès',
           'Tiarat': 'Tiaret'},
    'EG': {'Cairo': 'Le Caire', 'Alexandria': 'Alexandrie', 'Giza': 'Gizeh', 'Bur Said': 'Port-Saïd',
           'Port Said': 'Port-Saïd', 'Luxor': 'Louxor', 'El Mansura': 'Mansourah',
           'Damanhûr': 'Damanhour', 'El Minya': 'Minya', 'Beni Suef': 'Beni Souef',
           'Asyut': 'Assiout', 'El Faiyum': 'Fayoum', 'Aswan': 'Assouan'},
    'ER': {'Massawa': 'Massaoua'},
    'ES': {'Barcelona': 'Barcelone', 'Seville': 'Séville', 'Valencia': 'Valence',
           'Zaragoza': 'Saragosse', 'Málaga': 'Malaga', 'Murcia': 'Murcie', 'Granada': 'Grenade',
           'La Coruña': 'La Corogne', 'San Sebastián': 'Saint-Sébastien', 'Córdoba': 'Cordoue',
           'Cartagena': 'Carthagène', 'Salamanca': 'Salamanque', 'Toledo': 'Tolède',
           'Cádiz': 'Cadix', 'Pamplona': 'Pampelune',
           'Santiago de Compostela': 'Saint-Jacques-de-Compostelle', 'Segovia': 'Ségovie',
           'Tarragona': 'Tarragone', 'Lleida': 'Lérida', 'Girona': 'Gérone'},
    'ET': {'Addis Ababa': 'Addis-Abeba'},
    'FR': {'St.-Denis': 'Saint-Denis', 'St.-Benoit': 'Saint-Benoît', 'Basse-terre': 'Basse-Terre'},
    'GB': {'London': 'Londres', 'Edinburgh': 'Édimbourg', 'Dover': 'Douvres',
           'Canterbury': 'Cantorbéry'},
    'GE': {'Tbilisi': 'Tbilissi', 'Kutaisi': 'Koutaïssi', 'Rustavi': 'Roustavi', 'Batumi': 'Batoumi',
           'Sukhumi': 'Soukhoumi'},
    'GR': {'Athens': 'Athènes', 'Thessaloniki': 'Thessalonique', 'Piraeus': 'Le Pirée',
           'Patra': 'Patras', 'Iraklio': 'Héraklion', 'Ioanina': 'Ioannina', 'Hania': 'La Canée',
           'Chalkida': 'Chalcis', 'Rodos': 'Rhodes', 'Seres': 'Serrès', 'Kerkyra': 'Corfou'},
    'GT': {'Guatemala City': 'Guatemala'},
    'IL': {'Jerusalem': 'Jérusalem', 'Haifa': 'Haïfa', 'Beer Sheva': 'Beer-Sheva'},
    'IN': {'Kolkata': 'Calcutta', 'Bengaluru': 'Bangalore', 'Haora': 'Howrah'},
    'IQ': {'Baghdad': 'Bagdad', 'Mosul': 'Mossoul', 'Duhok': 'Dohouk', 'Irbil': 'Erbil',
           'Basra': 'Bassorah', 'As Sulaymaniyah': 'Souleimaniye', 'Najaf': 'Nadjaf',
           'Kirkuk': 'Kirkouk', 'Al Hillah': 'Hilla', 'Karbala': 'Kerbala',
           'An Nasiriyah': 'Nassiriya', 'Ad Diwaniyah': 'Diwaniya', 'Al Amarah': 'Amara',
           'Al Kut': 'Kout', 'Baqubah': 'Baqouba', 'Ar Ramadi': 'Ramadi'},
    'IR': {'Tehran': 'Téhéran', 'Mashhad': 'Mechhed', 'Isfahan': 'Ispahan', 'Esfahan': 'Ispahan',
           'Shiraz': 'Chiraz', 'Kermanshah': 'Kermanchah', 'Rasht': 'Racht', 'Urmia': 'Ourmia'},
    'IS': {'Reykjavík': 'Reykjavik'},
    'IT': {'Salerno': 'Salerne', 'Palermo': 'Palerme', 'Catania': 'Catane', 'Genoa': 'Gênes',
           'Bologna': 'Bologne', 'Verona': 'Vérone', 'Venice': 'Venise', 'Messina': 'Messine',
           'Padua': 'Padoue', 'Taranto': 'Tarente', 'Reggio di Calabria': 'Reggio de Calabre',
           'Parma': 'Parme', 'Modena': 'Modène', 'Livorno': 'Livourne', 'Mantua': 'Mantoue',
           'Siena': 'Sienne', 'Pisa': 'Pise', 'Ferrara': 'Ferrare', 'Ravenna': 'Ravenne',
           'Perugia': 'Pérouse', 'Trento': 'Trente', 'Ancona': 'Ancône', 'Milano': 'Milan',
           'Napoli': 'Naples', 'Torino': 'Turin', 'Firenze': 'Florence', 'Roma': 'Rome'},
    'JO': {'Az Zarqa': 'Zarqa', 'As Salt': 'Salt', 'Al Aqabah': 'Aqaba', 'Al Karak': 'Kerak',
           'Al Mafraq': 'Mafraq', "Ma'an": 'Maan'},
    'KG': {'Bishkek': 'Bichkek', 'Osh': 'Och', 'Jalal Abad': 'Djalal-Abad'},
    'KR': {'Seoul': 'Séoul', 'Songnam': 'Seongnam'},
    'KW': {'Kuwait City': 'Koweït', 'Kuwait': 'Koweït'},
    'KZ': {'Nur-Sultan': 'Astana', 'Shymkent': 'Chymkent', 'Qaraghandy': 'Karaganda',
           'Oostanay': 'Kostanaï', 'Oral': 'Ouralsk', 'Aqtobe': 'Aktioubé', 'Qyzylorda': 'Kyzylorda',
           'Semey': 'Semeï', 'Petropavlovsk': 'Petropavl'},
    'LA': {'Louangphrabang': 'Luang Prabang', 'Pakxe': 'Paksé'},
    'LB': {'Beirut': 'Beyrouth', 'Ṭarābulus': 'Tripoli', 'Saida': 'Saïda',
           'Nabatiye et Tahta': 'Nabatieh'},
    'LV': {'Liepaga': 'Liepaja'},
    'LY': {'Banghazi': 'Benghazi', 'Tubruq': 'Tobrouk', 'Al Khums': 'Khoms', 'Az Zawiyah': 'Zaouïa',
           'Zuwara': 'Zouara', 'Surt': 'Syrte', 'Darnah': 'Derna', 'Sabha': 'Sebha',
           'Marzuq': 'Mourzouk'},
    'MA': {'Fez': 'Fès', 'Marrakesh': 'Marrakech', 'Tangier': 'Tanger', 'Meknes': 'Meknès',
           'Kenitra': 'Kénitra', 'Er Rachidia': 'Errachidia', 'Laayoune': 'Laâyoune',
           'Tetouan': 'Tétouan', 'Sale': 'Salé', 'Beni Mellal': 'Béni Mellal'},
    'ML': {'Timbuktu': 'Tombouctou'},
    'MM': {'Yangon': 'Rangoun', 'Rangoon': 'Rangoun'},
    'MN': {'Ulaanbaatar': 'Oulan-Bator'},
    'MO': {'Macau': 'Macao'},
    'MR': {'Nema': 'Néma', 'Zouirat': 'Zouérate'},
    'MT': {'Valletta': 'La Valette'},
    'MX': {'Mexico City': 'Mexico'},
    'MY': {'Kelang': 'Klang'},
    'NL': {'The Hague': 'La Haye', "'s-Hertogenbosch": 'Bois-le-Duc', 'Groningen': 'Groningue',
           'Nijmegen': 'Nimègue', 'Vlissingen': 'Flessingue'},
    'NP': {'Kathmandu': 'Katmandou'},
    'OM': {'Muscat': 'Mascate', 'Suhar': 'Sohar'},
    'PA': {'Panama City': 'Panama'},
    'PE': {'Cusco': 'Cuzco'},
    'PG': {'Mt. Hagen': 'Mount Hagen'},
    'PH': {'Manila': 'Manille'},
    'PK': {'Sialkote': 'Sialkot'},
    'PL': {'Warsaw': 'Varsovie', 'Kraków': 'Cracovie'},
    'PS': {'Gaza City': 'Gaza', 'Al Khalil': 'Hébron', 'Nablus': 'Naplouse'},
    'PT': {'Lisbon': 'Lisbonne'},
    'PY': {'Asunción': 'Asuncion'},
    'RO': {'Bucharest': 'Bucarest', 'Tirgu Mures': 'Târgu Mureș'},
    'RU': {'Moscow': 'Moscou', 'St. Petersburg': 'Saint-Pétersbourg',
           'Saint Petersburg': 'Saint-Pétersbourg', 'Novosibirsk': 'Novossibirsk',
           'Yekaterinburg': 'Iekaterinbourg', 'Nizhny Novgorod': 'Nijni Novgorod',
           'Chelyabinsk': 'Tcheliabinsk', 'Rostov': 'Rostov-sur-le-Don', 'Ufa': 'Oufa',
           'Krasnoyarsk': 'Krasnoïarsk', 'Voronezh': 'Voronej', 'Irkutsk': 'Irkoutsk',
           'Murmansk': 'Mourmansk', 'Yakutsk': 'Iakoutsk', 'Tolyatti': 'Togliatti',
           'Sochi': 'Sotchi', 'Izhevsk': 'Ijevsk', 'Ulyanovsk': 'Oulianovsk',
           'Yaroslavl': 'Iaroslavl', 'Tyumen': 'Tioumen', 'Orenburg': 'Orenbourg',
           'Ryazan': 'Riazan', 'Tula': 'Toula', 'Cheboksary': 'Tcheboksary', 'Kursk': 'Koursk',
           'Bryansk': 'Briansk', 'Chita': 'Tchita', 'Kaluga': 'Kalouga', 'Kurgan': 'Kourgan',
           'Surgut': 'Sourgout', 'Makhachkala': 'Makhatchkala'},
    'SA': {'Riyadh': 'Riyad', 'Jeddah': 'Djeddah', 'Makkah': 'La Mecque', 'Mecca': 'La Mecque',
           'Medina': 'Médine', 'At Taif': 'Taïf', 'Tabuk': 'Tabouk', 'Hail': 'Haïl',
           'Al-Qatif': 'Qatif', 'Yanbu al Bahr': 'Yanbu'},
    'SD': {'Omdurman': 'Omdourman', 'Port Sudan': 'Port-Soudan', 'Al-Ubayyid': 'El-Obeid',
           'Medani': 'Wad Madani', 'Atbarah': 'Atbara', 'Geneina': 'El Geneina'},
    'SG': {'Singapore': 'Singapour'},
    'SM': {'San Marino': 'Saint-Marin'},
    'SO': {'Mogadishu': 'Mogadiscio', 'Kismaayo': 'Kismayo'},
    'SY': {'Damascus': 'Damas', 'Aleppo': 'Alep', 'Latakia': 'Lattaquié', 'Hamah': 'Hama',
           'Dayr az Zawr': 'Deir ez-Zor', 'Ar Raqqah': 'Raqqa', 'Tartus': 'Tartous',
           "Dar'a": 'Deraa', 'Al Hasakah': 'Hassaké', 'Al Qamishli': 'Qamichli',
           'Abu Kamal': 'Boukamal'},
    'TJ': {'Dushanbe': 'Douchanbé', 'Khujand': 'Khodjent', 'Kulob': 'Kouliab',
           'Uroteppa': 'Istaravchan'},
    'TM': {'Ashgabat': 'Achgabat'},
    'TN': {'Qairouan': 'Kairouan', "L'Ariana": 'Ariana', 'Qasserine': 'Kasserine',
           'Medenine': 'Médenine'},
    'TR': {'Icel': 'Mersin'},
    'TT': {'Port-of-Spain': "Port-d'Espagne"},
    'TW': {'New Taipei': 'Nouveau Taipei'},
    'TZ': {'Dar es Salaam': 'Dar es Salam'},
    'UA': {'Kyiv': 'Kiev', 'Zaporizhzhya': 'Zaporijjia', 'Kryvyy Rih': 'Kryvyï Rih',
           'Mykolayiv': 'Mykolaïv', 'Mariupol': 'Marioupol', 'Luhansk': 'Louhansk',
           'Khmelnytskyy': 'Khmelnytskyï', 'Makiyivka': 'Makiïvka', 'Vinnytsya': 'Vinnytsia'},
    'US': {'Washington, D.C.': 'Washington', 'Philadelphia': 'Philadelphie',
           'New Orleans': 'La Nouvelle-Orléans'},
    'UZ': {'Tashkent': 'Tachkent', 'Fargona': 'Ferghana', 'Samarkand': 'Samarcande',
           'Qarshi': 'Karchi', 'Qoqon': 'Kokand', 'Bukhara': 'Boukhara', 'Jizzax': 'Djizak',
           'Nukus': 'Noukous', 'Shahrisabz': 'Chakhrisabz'},
    'VA': {'Vatican City': 'Cité du Vatican'},
    'VN': {'Hanoi': 'Hanoï', 'Ho Chi Minh City': 'Hô Chi Minh-Ville', 'Haiphong': 'Haïphong',
           'Hue': 'Hué'},
    'XK': {'Pec': 'Peć'},
    'YE': {'Al Hudaydah': 'Hodeïda', 'Taizz': 'Taëz', 'Al Mukalla': 'Moukalla', 'Sadah': 'Saada'},
    'ZA': {'Cape Town': 'Le Cap', 'Johannesburg': 'Johannesbourg'},
}

# Le français n'écrit pas les macrons ni le I pointé turc (Ōsaka -> Osaka, İzmir -> Izmir).
LETTRES = str.maketrans('āēīōūĀĒĪŌŪİ', 'aeiouAEIOUI')


def lire(chemin):
    with open(chemin, encoding='utf-8') as f:
        return json.load(f)


# Géométrie plane (degrés, x déjà réduit par le cosinus de la latitude).

def aire(pts):
    """Aire signée (lacet) d'un anneau ouvert."""
    s = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        s += x1 * y2 - x2 * y1
    return s / 2.0


def centroide(pts):
    a = aire(pts)
    n = len(pts)
    if abs(a) < 1e-12:
        return sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n
    cx = cy = 0.0
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        c = x1 * y2 - x2 * y1
        cx += (x1 + x2) * c
        cy += (y1 + y2) * c
    return cx / (6 * a), cy / (6 * a)


def boite(pts):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    return min(xs), min(ys), max(xs), max(ys)


def diagonale(b):
    return math.hypot(b[2] - b[0], b[3] - b[1])


def ecart_boites(a, b):
    gx = max(0.0, max(a[0], b[0]) - min(a[2], b[2]))
    gy = max(0.0, max(a[1], b[1]) - min(a[3], b[3]))
    return math.hypot(gx, gy)


def douglas_peucker(pts, tol):
    """Simplification d'une polyligne ouverte (version itérative)."""
    n = len(pts)
    if n < 3:
        return pts[:]
    garde = [False] * n
    garde[0] = garde[-1] = True
    tol2 = tol * tol
    pile = [(0, n - 1)]
    while pile:
        i, j = pile.pop()
        if j <= i + 1:
            continue
        ax, ay = pts[i]
        bx, by = pts[j]
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy
        best, idx = -1.0, -1
        for k in range(i + 1, j):
            px, py = pts[k]
            if l2 == 0:
                d = (px - ax) ** 2 + (py - ay) ** 2
            else:
                t = ((px - ax) * dx + (py - ay) * dy) / l2
                t = 0.0 if t < 0 else (1.0 if t > 1 else t)
                qx, qy = ax + t * dx - px, ay + t * dy - py
                d = qx * qx + qy * qy
            if d > best:
                best, idx = d, k
        if best > tol2:
            garde[idx] = True
            pile.append((i, idx))
            pile.append((idx, j))
    return [p for p, g in zip(pts, garde) if g]


def simplifier_anneau(pts, tol):
    """Anneau ouvert : coupé au point le plus loin du premier, chaque moitié simplifiée."""
    if len(pts) < 4:
        return pts[:]
    x0, y0 = pts[0]
    m = max(range(len(pts)), key=lambda k: (pts[k][0] - x0) ** 2 + (pts[k][1] - y0) ** 2)
    a = douglas_peucker(pts[:m + 1], tol)
    b = douglas_peucker(pts[m:] + [pts[0]], tol)
    return a[:-1] + b[:-1]


def encoder(pts, k):
    """Coordonnées réduites vers entiers (centièmes de degré), sans doublons consécutifs."""
    out = []
    for x, y in pts:
        p = (round(x / k * 100), round(y * 100))
        if not out or out[-1] != p:
            out.append(p)
    while len(out) > 1 and out[0] == out[-1]:
        out.pop()
    return out


def dans_anneau(x, y, pts):
    dedans = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            dedans = not dedans
        j = i
    return dedans


def dist_min(a, b):
    """Plus petite distance sommet à sommet entre deux listes de points."""
    best = float('inf')
    for ax, ay in a:
        for bx, by in b:
            d = (ax - bx) ** 2 + (ay - by) ** 2
            if d < best:
                best = d
    return math.sqrt(best)


def grouper(pts, ouest, seuil, aires):
    """Union de proche en proche des parties à moins de `seuil`.
    Renvoie le groupe de chaque partie : 0 pour celui de la partie 0, puis par aire décroissante."""
    n = len(pts)
    parent = list(range(n))

    def racine(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    boites = [boite(p) for p in pts]
    for i in range(n):
        for j in range(i + 1, n):
            if ouest[i] != ouest[j] or ecart_boites(boites[i], boites[j]) >= seuil:
                continue
            ri, rj = racine(i), racine(j)
            if ri != rj and dist_min(pts[i], pts[j]) < seuil:
                parent[rj] = ri
    membres = {}
    for i in range(n):
        membres.setdefault(racine(i), []).append(i)
    ordre = sorted(membres.values(), key=lambda m: (0 if 0 in m else 1, -sum(aires[i] for i in m)))
    g = [0] * n
    for num, m in enumerate(ordre):
        for i in m:
            g[i] = num
    return g


# Pays.

def souder(a, b):
    """Réunit deux anneaux voisins qui partagent une seule portion de frontière
    (mêmes sommets exacts). Renvoie None si ce n'est pas le cas."""
    sa, sb = set(a), set(b)
    commun = [p in sb for p in a]
    n, m = len(a), len(b)
    fins = [i for i in range(n) if commun[i] and not commun[(i + 1) % n]]
    debuts = [i for i in range(n) if commun[i] and not commun[(i - 1) % n]]
    if sum(commun) < 2 or len(fins) != 1 or len(debuts) != 1:
        return None
    e, s = fins[0], debuts[0]
    # Partie propre à a, de la fin de la frontière commune à son début.
    chemin, i = [a[e]], e
    while i != s:
        i = (i + 1) % n
        chemin.append(a[i])
    # Puis la partie propre à b, dans le sens qui évite la frontière commune.
    for pas in (1, -1):
        j, suite = b.index(a[s]), []
        while True:
            j = (j + pas) % m
            if b[j] == a[e]:
                break
            suite.append(b[j])
        if suite and not any(p in sa for p in suite):
            return chemin + suite
    return None


def charger_pays(feats):
    """Regroupe les contours extérieurs par code pays."""
    pays = {}
    a3_vers_code = {}
    for f in feats:
        pr = f['properties']
        code = pr['ISO_A2_EH']
        fusion = code == '-99'
        if fusion:
            code = FUSIONS.get(pr['ADM0_A3'])
            if code is None:
                continue
        a3_vers_code[pr['ADM0_A3']] = code
        g = f['geometry']
        polys = [g['coordinates']] if g['type'] == 'Polygon' else g['coordinates']
        entree = pays.setdefault(code, {'n': None, 'anneaux': [], 'fusion': []})
        if not fusion and entree['n'] is None:
            entree['n'] = pr['NAME_FR']
        for poly in polys:
            anneau = [(float(x), float(y)) for x, y in poly[0]]
            if len(anneau) > 1 and anneau[0] == anneau[-1]:
                anneau.pop()
            if len(anneau) >= 3:
                entree['fusion' if fusion else 'anneaux'].append(anneau)
    for code, e in pays.items():
        # Somaliland, Chypre du Nord : soudés au pays voisin pour effacer la frontière.
        for r in e.pop('fusion'):
            for i, h in enumerate(e['anneaux']):
                s = souder(h, r)
                if s is not None:
                    e['anneaux'][i] = s
                    break
            else:
                e['anneaux'].append(r)
        nom = NOMS_PAYS.get(code) or e['n'] or code
        e['n'] = nom[0].upper() + nom[1:]
    return pays, a3_vers_code


def construire_pays(code, e, villes, stats):
    anneaux = e['anneaux']

    # Plus grande partie : aire corrigée de la latitude propre à chaque partie.
    def aire_terrain(r):
        b = boite(r)
        return abs(aire(r)) * math.cos(math.radians((b[1] + b[3]) / 2))

    i_max = max(range(len(anneaux)), key=lambda i: aire_terrain(anneaux[i]))
    bg = boite(anneaux[i_max])
    # Déroulement autour du centroïde de la plus grande partie (sauf Antarctique).
    ref = centroide(anneaux[i_max])[0] if bg[2] - bg[0] < 300 else 0.0

    def derouler(lon):
        if lon - ref > 180:
            return lon - 360
        if lon - ref < -180:
            return lon + 360
        return lon

    anneaux = [[(derouler(x), y) for x, y in r] for r in anneaux]
    bg = boite(anneaux[i_max])
    k = max(math.cos(math.radians((bg[1] + bg[3]) / 2)), 0.05)
    reduits = [[(x * k, y) for x, y in r] for r in anneaux]
    boites = [boite(r) for r in reduits]
    diag = diagonale(boites[i_max])
    tol = max(TOL_MIN, TOL_REL * diag)
    seuil = max(GROUPE_MIN, GROUPE_REL * diag)

    aires = [abs(aire(r)) for r in reduits]
    a_max = aires[i_max]
    simples = [encoder(simplifier_anneau(r, tol), k) for r in reduits]
    # Très petits pays (Tuvalu, Vatican) : contour brut, sinon petit rectangle englobant.
    if len(simples[i_max]) < 4:
        simples[i_max] = encoder(reduits[i_max], k)
    if len(simples[i_max]) < 3:
        x0, y0, x1, y1 = boite(anneaux[i_max])
        a, b = math.floor(x0 * 100), math.floor(y0 * 100)
        c, d = max(math.ceil(x1 * 100), a + 1), max(math.ceil(y1 * 100), b + 1)
        simples[i_max] = [(a, b), (c, b), (c, d), (a, d)]

    # Villes du pays (déroulées, réduites) : une île habitée est toujours gardée.
    lieux = [(derouler(p['longitude']) * k, p['latitude']) for p in villes]

    def habitee(i):
        x0, y0, x1, y1 = boites[i]
        r = reduits[i]
        for x, y in lieux:
            if x0 - PRES_VILLE <= x <= x1 + PRES_VILLE and y0 - PRES_VILLE <= y <= y1 + PRES_VILLE:
                if dans_anneau(x, y, r):
                    return True
                if any((x - a) ** 2 + (y - b) ** 2 < PRES_VILLE ** 2 for a, b in r):
                    return True
        return False

    garde = {i_max}
    for i in range(len(reduits)):
        if i != i_max and len(simples[i]) >= 4 and (aires[i] >= AIRE_MIN * a_max or habitee(i)):
            garde.add(i)

    # Archipels : si presque tout a disparu, garder au moins les plus grandes parties.
    if sum(aires[i] for i in garde) < ARCHIPEL_AIRE * sum(aires):
        stats['archipels'].append(code)
        for i in sorted(range(len(reduits)), key=lambda i: -aires[i])[:ARCHIPEL_MIN]:
            if len(simples[i]) < 4:
                simples[i] = encoder(reduits[i], k)
            if len(simples[i]) >= 3:
                garde.add(i)

    def en_points(i):
        return [(x / 100 * k, y / 100) for x, y in simples[i]]

    def est_ouest(i):
        if code != 'US':
            return False
        return centroide([(x / 100, y / 100) for x, y in simples[i]])[0] < OUEST_US

    # Groupes provisoires.
    liste = sorted(garde, key=lambda i: -aires[i])
    g = grouper([en_points(i) for i in liste], [est_ouest(i) for i in liste], seuil,
                [aires[i] for i in liste])
    groupe_de = dict(zip(liste, g))

    # Groupes secondaires (îles lointaines, territoires d'outre-mer) : la carte les montre
    # seuls, donc tolérance et aire minimale suivent leur propre plus grande partie.
    nb = max(g) + 1
    if nb > 1:
        infos = {}
        for n in range(1, nb):
            membres = [i for i in liste if groupe_de[i] == n]
            lg = membres[0]
            tol_n = max(TOL_MIN, TOL_REL * diagonale(boites[lg]))
            if tol_n < tol:
                for i in membres:
                    s = encoder(simplifier_anneau(reduits[i], tol_n), k)
                    if len(s) >= len(simples[i]):
                        simples[i] = s
            infos[n] = (tol_n, aires[lg])
        pts_groupe = {n: [p for i in liste if groupe_de[i] == n for p in en_points(i)]
                      for n in range(nb)}
        boite_groupe = {n: boite(pts_groupe[n]) for n in range(nb)}
        for i in sorted(set(range(len(reduits))) - garde, key=lambda i: -aires[i]):
            proches = [n for n in range(nb)
                       if ecart_boites(boites[i], boite_groupe[n]) < seuil
                       and dist_min(reduits[i], pts_groupe[n]) < seuil]
            if len(proches) != 1 or proches[0] == 0:
                continue
            n = proches[0]
            tol_n, a_lg = infos[n]
            s = encoder(simplifier_anneau(reduits[i], tol_n), k)
            if len(s) >= 4 and aires[i] >= AIRE_MIN * a_lg:
                simples[i] = s
                garde.add(i)
                stats['ajouts'] += 1

    # Groupes définitifs.
    liste = sorted(garde, key=lambda i: -aires[i])
    g = grouper([en_points(i) for i in liste], [est_ouest(i) for i in liste], seuil,
                [aires[i] for i in liste])

    t = [[nom, round(derouler(p['longitude']) * 100), round(p['latitude'] * 100)]
         for nom, p in choisir_villes(code, villes)]
    return {'n': e['n'], 'p': [[c for xy in simples[i] for c in xy] for i in liste], 'g': g, 't': t}


# Villes.

def nom_propre(nom):
    """Supprime les caractères invisibles et normalise les espaces."""
    nom = ''.join(c for c in (nom or '') if unicodedata.category(c) != 'Cf')
    return ' '.join(nom.split())


def nom_fr(code, p):
    nom = nom_propre(p.get('name')) or nom_propre(p.get('nameascii'))
    nom = EXONYMS_FR.get(code, {}).get(nom, nom)
    return nom.translate(LETTRES)


def charger_villes(feats, codes, a3_vers_code):
    villes = {}
    for f in feats:
        pr = f['properties']
        if pr.get('featurecla') in CLASSES_EXCLUES:
            continue
        code = a3_vers_code.get(pr.get('adm0_a3'))
        if code is None:
            iso = pr.get('iso_a2')
            code = iso if iso in codes else CODES_VILLES.get(iso)
        if code is None or (code, nom_propre(pr.get('name'))) in EXCLUSIONS:
            continue
        villes.setdefault(code, []).append(pr)
    return villes


def choisir_villes(code, liste):
    """Capitale d'abord (la plus peuplée s'il y en a plusieurs), puis par population."""
    def pop(p):
        return p.get('pop_max') or 0

    caps = [p for p in liste if p.get('adm0cap') == 1]
    if not caps:
        caps = [p for p in liste if p.get('featurecla') == 'Admin-0 capital']
    capitale = max(caps, key=pop) if caps else None
    reste = sorted((p for p in liste if p is not capitale), key=pop, reverse=True)
    choix, vus = [], set()

    def ajouter(p):
        n = nom_fr(code, p)
        if n and n not in vus:
            vus.add(n)
            choix.append((n, p))

    if capitale is not None:
        ajouter(capitale)
    for p in reste:
        if len(choix) >= VILLES_MAX:
            break
        if pop(p) >= POP_MIN:
            ajouter(p)
    # Petits pays : compléter jusqu'à 3 villes avec les moins peuplées.
    for p in reste:
        if len(choix) >= VILLES_MIN:
            break
        if pop(p) < POP_MIN:
            ajouter(p)
    return choix


def afficher_groupes(sortie, codes):
    for code in codes:
        c = sortie[code]
        nb = max(c['g']) + 1
        print('%s : %d parties, %d groupes' % (code, len(c['p']), nb))
        for n in range(nb):
            xs, ys = [], []
            for p, g in zip(c['p'], c['g']):
                if g == n:
                    xs += p[0::2]
                    ys += p[1::2]
            print('   g%d : %2d parties, lon %8.2f .. %8.2f, lat %6.2f .. %6.2f' % (
                n, c['g'].count(n), min(xs) / 100, max(xs) / 100, min(ys) / 100, max(ys) / 100))


def main():
    if len(sys.argv) != 2:
        print('usage : python -I tools/geo/build_world.py <dossier_naturalearth>')
        sys.exit(1)
    sys.stdout.reconfigure(encoding='utf-8')
    src = sys.argv[1]
    frontieres = lire(os.path.join(src, 'ne_50m_admin_0_countries.geojson'))['features']
    lieux = lire(os.path.join(src, 'ne_10m_populated_places_simple.geojson'))['features']
    pays, a3_vers_code = charger_pays(frontieres)
    villes = charger_villes(lieux, set(pays), a3_vers_code)

    stats = {'archipels': [], 'ajouts': 0}
    sortie = {code: construire_pays(code, pays[code], villes.get(code, []), stats)
              for code in sorted(pays)}

    afficher_groupes(sortie, ('FR', 'ES', 'IT', 'US', 'JP', 'NO', 'RU', 'ID', 'PT', 'DZ'))
    print('archipels (12 plus grandes parties gardées) :', ' '.join(stats['archipels']) or '-')
    print('îles ajoutées aux groupes secondaires :', stats['ajouts'])
    print('pays sans ville :', ' '.join(c for c in sortie if not sortie[c]['t']) or '-')

    os.makedirs(os.path.dirname(SORTIE), exist_ok=True)
    with open(SORTIE, 'w', encoding='utf-8', newline='\n') as f:
        json.dump({'v': 1, 'c': sortie}, f, ensure_ascii=False, separators=(',', ':'))
    points = sum(len(p) // 2 for c in sortie.values() for p in c['p'])
    print('pays : %d, points : %d, taille : %d octets (%.0f Ko)' % (
        len(sortie), points, os.path.getsize(SORTIE), os.path.getsize(SORTIE) / 1024))


if __name__ == '__main__':
    main()
