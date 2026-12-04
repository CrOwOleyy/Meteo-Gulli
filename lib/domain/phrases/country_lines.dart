// Répliques de Toboo propres à un pays ou territoire (codes ISO 3166-1 alpha-2).

/// Ce que Toboo peut dire d'un pays.
class CountryLines {
  const CountryLines({required this.inCountry, required this.greetings, required this.facts});

  /// Le lieu avec sa préposition, tel que Toboo le dit : « en Espagne », « au Japon », « aux États-Unis », « à La Réunion ».
  final String inCountry;

  /// Bonjour dans la langue du pays, avec la traduction pour les enfants.
  final List<String> greetings;

  /// Petites anecdotes vraies sur le climat, la nature, les animaux ou les saisons du pays.
  final List<String> facts;
}

const countryLines = <String, CountryLines>{
  // ------------------------------------------------------------ Europe
  'FR': CountryLines(
    inCountry: "en France",
    greetings: [],
    facts: [
      "En France, on a quatre saisons bien différentes, le printemps, l'été, l'automne et l'hiver !",
      "Le mont Blanc, dans les Alpes, est la plus haute montagne de France. Son sommet est blanc de neige toute l'année !",
      "Le mistral est un vent très fort qui souffle dans la vallée du Rhône jusqu'à la mer Méditerranée !",
      "En Auvergne, il y a des volcans endormis depuis très longtemps, tout couverts d'herbe et de forêts !",
      "La dune du Pilat, près d'Arcachon, est la plus haute dune de sable d'Europe !",
    ],
  ),
  'BE': CountryLines(
    inCountry: "en Belgique",
    greetings: [
      "Bonjour les amis ! En Belgique, on parle français, néerlandais et allemand !",
      "Hallo les amis ! Hallo, c'est bonjour en néerlandais, la langue de la Flandre !",
      "Salut les copains ! En Belgique, pour compter, on dit septante et nonante, c'est joli !",
    ],
    facts: [
      "En Belgique, quand il pleut très fort, on dit qu'il drache. C'est un joli mot pour une grosse averse !",
      "Dans les Hautes Fagnes, en Belgique, il y a des landes et des tourbières où la neige tombe souvent en hiver !",
      "La Belgique a une petite côte sur la mer du Nord, avec de longues plages de sable et des dunes !",
      "Dans la forêt des Ardennes, en Belgique, vivent des cerfs, des sangliers et des renards !",
    ],
  ),
  'CH': CountryLines(
    inCountry: "en Suisse",
    greetings: [
      "Gruezi les amis ! Gruezi, c'est bonjour en suisse allemand !",
      "Allegra les amis ! Allegra, c'est bonjour en romanche, une des quatre langues de la Suisse !",
      "Salut les amis ! En Suisse, on parle français, allemand, italien et romanche !",
    ],
    facts: [
      "La Suisse compte plus de mille lacs, comme le lac Léman, qu'elle partage avec la France !",
      "Le glacier d'Aletsch, en Suisse, est le plus grand glacier des Alpes. C'est un immense fleuve de glace !",
      "Le Cervin est une célèbre montagne suisse, toute pointue comme une pyramide !",
      "Dans les montagnes suisses, les marmottes dorment tout l'hiver bien au chaud dans leur terrier !",
      "En été, les vaches suisses montent dans les alpages pour brouter l'herbe fraîche des montagnes !",
    ],
  ),
  'LU': CountryLines(
    inCountry: "au Luxembourg",
    greetings: [
      "Moïen les amis ! Moïen, c'est bonjour en luxembourgeois !",
      "Moïen ! Au Luxembourg, on parle luxembourgeois, français et allemand !",
    ],
    facts: [
      "Le Luxembourg est un tout petit pays, mais il est plein de forêts, de collines et de rivières !",
      "Au nord du Luxembourg, l'Oesling fait partie du massif des Ardennes, avec ses forêts et ses vallées !",
      "La région du Mullerthal est surnommée la Petite Suisse luxembourgeoise, grâce à ses rochers et ses forêts !",
      "Au Luxembourg, au bord de la Moselle, les collines ensoleillées sont couvertes de vignes !",
    ],
  ),
  'MC': CountryLines(
    inCountry: "à Monaco",
    greetings: [
      "Bonjour les amis ! Bienvenue à Monaco, un tout petit pays au bord de la mer Méditerranée !",
      "Coucou de Monaco ! Ce pays est si petit qu'on peut le traverser à pied !",
    ],
    facts: [
      "Monaco est l'un des plus petits pays du monde, posé entre la montagne et la mer !",
      "À Monaco, le soleil brille très souvent, et les hivers sont doux grâce à la mer Méditerranée !",
      "Monaco a un célèbre Musée océanographique, construit au bord d'une falaise, avec un grand aquarium !",
      "Derrière Monaco, les montagnes protègent la ville des vents froids venus du nord !",
    ],
  ),
  'ES': CountryLines(
    inCountry: "en Espagne",
    greetings: [
      "Hola les amis ! Hola, c'est bonjour en espagnol !",
      "Buenos dias les amis ! Buenos dias, ça veut dire bonjour en espagnol !",
    ],
    facts: [
      "L'Espagne est l'un des pays les plus ensoleillés d'Europe, surtout au sud, en Andalousie !",
      "Les îles Canaries sont espagnoles. Il y fait doux toute l'année, on les surnomme les îles de l'éternel printemps !",
      "Le Teide, aux îles Canaries, est un volcan, et c'est la plus haute montagne d'Espagne !",
      "En Espagne, beaucoup de cigognes construisent leurs grands nids sur les toits et les cheminées !",
      "Au centre de l'Espagne, les étés sont très chauds et secs, et les hivers peuvent être bien froids !",
    ],
  ),
  'IT': CountryLines(
    inCountry: "en Italie",
    greetings: [
      "Ciao les amis ! Ciao, c'est bonjour en italien !",
      "Buongiorno les amis ! Buongiorno, ça veut dire bonjour en italien !",
    ],
    facts: [
      "L'Italie a la forme d'une grande botte qui trempe dans la mer Méditerranée !",
      "L'Etna, en Sicile, est le plus haut volcan actif d'Europe, avec de la neige sur son sommet en hiver !",
      "Dans le nord de l'Italie, les montagnes des Dolomites deviennent toutes roses au coucher du soleil !",
      "À Venise, en Italie, il y a des canaux à la place des rues, et on se déplace en bateau !",
      "Dans le sud de l'Italie poussent des citronniers et des oliviers, qui adorent le soleil !",
    ],
  ),
  'DE': CountryLines(
    inCountry: "en Allemagne",
    greetings: [
      "Hallo les amis ! Hallo, c'est bonjour en allemand !",
      "Guten Tag les amis ! Guten Tag, ça veut dire bonjour en allemand !",
    ],
    facts: [
      "La Forêt-Noire, en Allemagne, doit son nom à ses sapins très serrés qui la rendent toute sombre !",
      "Le Rhin est un grand fleuve qui traverse l'Allemagne, entre des collines et de vieux châteaux !",
      "Sur les côtes du nord de l'Allemagne, on peut voir des phoques se reposer sur les bancs de sable !",
      "La Zugspitze est la plus haute montagne d'Allemagne, avec de la neige une grande partie de l'année !",
      "En Allemagne, les hivers sont souvent froids, et il neige beaucoup dans les montagnes du sud !",
    ],
  ),
  'GB': CountryLines(
    inCountry: "au Royaume-Uni",
    greetings: [
      "Hello les amis ! Hello, c'est bonjour en anglais, la langue du Royaume-Uni !",
      "Good morning les amis ! Good morning, ça veut dire bonjour le matin en anglais !",
    ],
    facts: [
      "Au Royaume-Uni, le temps change très vite, et on peut voir du soleil et de la pluie dans la même journée !",
      "Grâce à un courant marin venu des pays chauds, les hivers sont plutôt doux au Royaume-Uni !",
      "Le Ben Nevis, en Écosse, est la plus haute montagne du Royaume-Uni. Son sommet est souvent dans les nuages !",
      "En Écosse, on peut croiser des écureuils roux, des cerfs et des aigles dans les forêts et les montagnes !",
      "Le Loch Ness est un grand lac d'Écosse, très profond, entouré de collines vertes !",
    ],
  ),
  'IE': CountryLines(
    inCountry: "en Irlande",
    greetings: [
      "Hello les amis ! Hello, c'est bonjour en anglais, la langue qu'on parle le plus en Irlande !",
      "Coucou les amis ! En Irlande, on parle anglais et aussi irlandais, une langue très ancienne !",
    ],
    facts: [
      "L'Irlande est si verte qu'on la surnomme l'île d'émeraude, grâce à la pluie qui tombe souvent !",
      "En Irlande, il pleut souvent, mais les hivers sont doux et la neige est plutôt rare !",
      "Les falaises de Moher, en Irlande, sont immenses et plongent droit dans l'océan Atlantique !",
      "Sur les falaises de l'Irlande, on peut voir des macareux, de jolis oiseaux au bec tout coloré !",
    ],
  ),
  'PT': CountryLines(
    inCountry: "au Portugal",
    greetings: [
      "Ola les amis ! Ola, c'est bonjour en portugais !",
      "Bom dia les amis ! Bom dia, ça veut dire bonjour en portugais !",
    ],
    facts: [
      "Le Portugal est au bord de l'océan Atlantique, avec de très longues plages et de belles vagues !",
      "À Nazaré, au Portugal, l'océan forme parmi les plus grandes vagues du monde, que les surfeurs adorent !",
      "Les îles de Madère et des Açores sont portugaises, et elles sont toutes vertes au milieu de l'océan !",
      "Au sud du Portugal, en Algarve, il fait doux et ensoleillé une grande partie de l'année !",
      "Le Portugal est le pays du chêne-liège, un arbre dont l'écorce sert à fabriquer des bouchons !",
    ],
  ),
  'NL': CountryLines(
    inCountry: "aux Pays-Bas",
    greetings: [
      "Hallo les amis ! Hallo, c'est bonjour en néerlandais !",
      "Dag les amis ! Dag, c'est une petite façon de dire bonjour aux Pays-Bas !",
    ],
    facts: [
      "Une grande partie des Pays-Bas se trouve sous le niveau de la mer, protégée par de grandes digues !",
      "Aux Pays-Bas, il y a beaucoup de vent, et autrefois, les moulins s'en servaient pour pomper l'eau !",
      "Au printemps, les champs de tulipes des Pays-Bas forment de longues bandes de toutes les couleurs !",
      "Aux Pays-Bas, le paysage est tout plat, et il y a même plus de vélos que d'habitants !",
    ],
  ),
  'AT': CountryLines(
    inCountry: "en Autriche",
    greetings: [
      "Servus les amis ! Servus, c'est une façon de dire salut en Autriche !",
      "Hallo les amis ! En Autriche, on parle allemand, alors hallo veut dire bonjour !",
    ],
    facts: [
      "L'Autriche est pleine de montagnes, ce sont les Alpes, où il neige beaucoup en hiver !",
      "Le Grossglockner est la plus haute montagne d'Autriche, avec un grand glacier à ses pieds !",
      "En Autriche, le Danube, un très long fleuve, traverse la ville de Vienne !",
      "Dans les Alpes autrichiennes vivent des bouquetins, des chamois et des marmottes !",
    ],
  ),
  'GR': CountryLines(
    inCountry: "en Grèce",
    greetings: [
      "Yassou les amis ! Yassou, c'est bonjour en grec !",
      "Kalimera les amis ! Kalimera, ça veut dire bonjour le matin en grec !",
    ],
    facts: [
      "La Grèce a des milliers d'îles, entourées d'une mer très claire et toute bleue !",
      "En Grèce, l'été est long, chaud et très sec, et le soleil brille presque tous les jours !",
      "Le mont Olympe est la plus haute montagne de Grèce, et son sommet est enneigé une partie de l'année !",
      "En été, un vent appelé meltem souffle sur la mer Égée et rafraîchit les îles grecques !",
      "Les oliviers poussent partout en Grèce, car ils adorent le soleil et la chaleur !",
    ],
  ),
  'TR': CountryLines(
    inCountry: "en Turquie",
    greetings: [
      "Merhaba les amis ! Merhaba, c'est bonjour en turc !",
      "Selam les amis ! Selam, c'est une façon de dire salut en turc !",
    ],
    facts: [
      "En Cappadoce, en Turquie, il y a d'étonnantes cheminées de fées, de grands rochers en forme de champignons !",
      "La Turquie touche quatre mers, la mer Noire, la mer de Marmara, la mer Égée et la Méditerranée !",
      "À Pamukkale, en Turquie, des bassins de pierre toute blanche font penser à une colline de neige !",
      "En Turquie, les étés sont chauds au bord de la mer, et les hivers sont neigeux dans les montagnes !",
    ],
  ),
  'NO': CountryLines(
    inCountry: "en Norvège",
    greetings: [
      "Hei les amis ! Hei, c'est bonjour en norvégien !",
      "God dag les amis ! God dag, ça veut dire bonjour en norvégien !",
    ],
    facts: [
      "En Norvège, on peut voir des aurores boréales, de grandes lumières vertes qui dansent dans le ciel en hiver !",
      "Au nord de la Norvège, en été, le soleil ne se couche pas pendant des semaines, c'est le soleil de minuit !",
      "Les fjords de Norvège sont de longs bras de mer entre de hautes montagnes, creusés par les glaciers !",
      "En Norvège vivent des rennes, des élans et même des bœufs musqués dans les montagnes !",
      "Au nord de la Norvège, en hiver, le soleil reste caché pendant des semaines, c'est la nuit polaire !",
    ],
  ),
  'SE': CountryLines(
    inCountry: "en Suède",
    greetings: [
      "Hej les amis ! Hej, c'est bonjour en suédois !",
      "God dag les amis ! God dag, c'est une façon polie de dire bonjour en suédois !",
    ],
    facts: [
      "La Suède a près de cent mille lacs et d'immenses forêts de pins et de bouleaux !",
      "Au nord de la Suède, en Laponie, on peut voir des rennes et des aurores boréales en hiver !",
      "En Suède, on fête le milieu de l'été, quand les jours sont les plus longs, en dansant autour d'un mât fleuri !",
      "En Suède, il existe un hôtel tout en glace, reconstruit chaque hiver avec la glace d'une rivière !",
    ],
  ),
  'FI': CountryLines(
    inCountry: "en Finlande",
    greetings: [
      "Terve les amis ! Terve, c'est salut en finnois !",
      "Hei les amis ! Hei, c'est bonjour en finnois !",
    ],
    facts: [
      "On surnomme la Finlande le pays des mille lacs, mais en vrai, elle en a beaucoup plus !",
      "En Laponie finlandaise, en hiver, on peut voir des aurores boréales danser dans le ciel !",
      "La Finlande est couverte de forêts, où vivent des élans, des ours bruns et des lynx !",
      "En hiver, la mer gèle près des côtes de Finlande, et des brise-glaces ouvrent la route aux bateaux !",
    ],
  ),
  'IS': CountryLines(
    inCountry: "en Islande",
    greetings: [
      "Hallo les amis ! Hallo, c'est bonjour en islandais !",
      "Coucou d'Islande, la grande île tout près du cercle polaire ! Ici, on dit hallo pour bonjour !",
    ],
    facts: [
      "L'Islande est surnommée le pays de la glace et du feu, car elle a des glaciers et des volcans !",
      "Le mot geyser vient d'Islande, du nom d'une source qui projette de l'eau chaude vers le ciel !",
      "Les macareux, de petits oiseaux au bec tout coloré, viennent nicher en Islande au printemps et en été !",
      "En Islande, on peut voir des aurores boréales pendant les longues nuits d'hiver !",
      "En Islande, l'eau chaude du sous-sol sert à chauffer les maisons et des piscines en plein air !",
    ],
  ),
  'DK': CountryLines(
    inCountry: "au Danemark",
    greetings: [
      "Hej les amis ! Hej, c'est bonjour en danois !",
      "Goddag les amis ! Goddag, ça veut dire bonjour en danois !",
    ],
    facts: [
      "Le Danemark est un pays tout plat, entouré par la mer, avec des centaines d'îles !",
      "Au Danemark, on n'est jamais très loin de la mer, il y a des plages partout !",
      "Au Danemark, le vent souffle souvent, alors on y trouve beaucoup d'éoliennes !",
      "Au Danemark, en été, les jours sont très longs, et le ciel reste clair très tard !",
    ],
  ),
  'PL': CountryLines(
    inCountry: "en Pologne",
    greetings: [
      "Dzien dobry les amis ! Dzien dobry, ça veut dire bonjour en polonais !",
      "Witaj ! Witaj, c'est bienvenue en polonais, et Toboo est content de te voir !",
    ],
    facts: [
      "En Pologne, dans la forêt de Bialowieza, des bisons d'Europe vivent en liberté !",
      "Près de la mer Baltique, en Pologne, il y a de grandes dunes de sable qui bougent avec le vent !",
      "Au sud de la Pologne, les monts Tatras se couvrent de neige en hiver !",
      "Les cigognes blanches sont très nombreuses en Pologne, et elles y reviennent chaque printemps !",
    ],
  ),
  'RU': CountryLines(
    inCountry: "en Russie",
    greetings: [
      "Privet les amis ! Privet, c'est salut en russe !",
      "Dobry den les amis ! Dobry den, ça veut dire bonjour en russe !",
    ],
    facts: [
      "La Russie est le plus grand pays du monde, avec d'immenses forêts qu'on appelle la taïga !",
      "Le lac Baïkal, en Russie, est le lac le plus profond du monde, et il gèle en hiver !",
      "Le tigre de Sibérie, l'un des plus grands tigres, vit dans les forêts enneigées de l'est de la Russie !",
      "En Sibérie, l'hiver est l'un des plus froids du monde, avec de la neige pendant de longs mois !",
    ],
  ),
  // ---------------------------------------------------------- Amériques
  'CA': CountryLines(
    inCountry: "au Canada",
    greetings: [
      "Allô les amis ! Au Québec, on dit souvent allô pour dire bonjour !",
      "Hello les amis ! Au Canada, on parle anglais et français, et hello, c'est bonjour en anglais !",
      "Salut les amis ! Au Québec, quand il neige beaucoup, on parle d'une bordée de neige !",
    ],
    facts: [
      "Le Canada est le deuxième plus grand pays du monde, avec d'immenses forêts et des milliers de lacs !",
      "La feuille d'érable est le symbole du Canada. En automne, les forêts deviennent rouges et orange !",
      "Au Canada, l'hiver est long et très neigeux, et on adore patiner dehors !",
      "Au Canada vivent des orignaux, des castors, des ours, et même des ours polaires tout au nord !",
      "Au printemps, au Québec, on récolte la sève des érables pour faire du sirop d'érable !",
    ],
  ),
  'US': CountryLines(
    inCountry: "aux États-Unis",
    greetings: [
      "Hello les amis ! Aux États-Unis, on parle anglais, et hello veut dire bonjour !",
      "Hey les amis ! Hey, c'est une façon de dire salut en anglais !",
    ],
    facts: [
      "Aux États-Unis, le parc de Yellowstone a des geysers qui projettent de l'eau chaude vers le ciel !",
      "Les séquoias géants de Californie sont parmi les plus grands arbres du monde !",
      "En Alaska, aux États-Unis, l'hiver est très long, et on peut y voir des aurores boréales !",
      "Le Grand Canyon, aux États-Unis, est une immense vallée creusée par une rivière pendant des millions d'années !",
      "En Floride, au sud des États-Unis, il fait chaud et humide, et on y trouve des alligators et des lamantins !",
    ],
  ),
  'MX': CountryLines(
    inCountry: "au Mexique",
    greetings: [
      "Hola les amis ! Hola, c'est bonjour en espagnol, la langue du Mexique !",
      "Buenos dias les amis ! Au Mexique, buenos dias veut dire bonjour !",
    ],
    facts: [
      "Chaque hiver, des millions de papillons monarques viennent se reposer dans les forêts du Mexique !",
      "Au Mexique, il y a des déserts avec d'immenses cactus, et aussi des forêts tropicales !",
      "Le Mexique a des plages sur l'océan Pacifique et sur la mer des Caraïbes !",
      "Au Mexique, la saison des pluies arrive en été, avec de grosses averses l'après-midi !",
    ],
  ),
  'BR': CountryLines(
    inCountry: "au Brésil",
    greetings: [
      "Ola les amis ! Ola, c'est bonjour en portugais, la langue du Brésil !",
      "Bom dia les amis ! Au Brésil, bom dia veut dire bonjour !",
      "Tudo bem les amis ? Tudo bem, ça veut dire tout va bien en portugais !",
    ],
    facts: [
      "La forêt amazonienne, au Brésil, est la plus grande forêt tropicale du monde !",
      "Dans la forêt amazonienne vivent des perroquets, des paresseux, des jaguars et des singes, mes cousins !",
      "Le fleuve Amazone traverse le Brésil, c'est le fleuve qui transporte le plus d'eau au monde !",
      "Presque tout le Brésil est dans l'hémisphère sud, alors les saisons y sont inversées par rapport à la France !",
      "Les chutes d'Iguaçu, entre le Brésil et l'Argentine, sont parmi les plus grandes chutes d'eau du monde !",
    ],
  ),
  'AR': CountryLines(
    inCountry: "en Argentine",
    greetings: [
      "Hola les amis ! Hola, c'est bonjour en espagnol, la langue de l'Argentine !",
      "Buen dia les amis ! En Argentine, buen dia veut dire bonjour !",
    ],
    facts: [
      "En Argentine, les saisons sont inversées. Quand c'est l'hiver en France, c'est l'été là-bas !",
      "En Patagonie, au sud de l'Argentine, il y a d'immenses glaciers, comme le Perito Moreno !",
      "La pampa est une immense plaine d'herbe au centre de l'Argentine, à perte de vue !",
      "Sur les côtes de Patagonie, on peut voir des manchots, des baleines et des éléphants de mer !",
      "L'Aconcagua, en Argentine, est la plus haute montagne de toutes les Amériques !",
    ],
  ),
  'CL': CountryLines(
    inCountry: "au Chili",
    greetings: [
      "Hola les amis ! Hola, c'est bonjour en espagnol, la langue du Chili !",
      "Buenos dias les amis ! Au Chili, buenos dias veut dire bonjour !",
    ],
    facts: [
      "Le Chili est un pays très long et très fin, entre la cordillère des Andes et l'océan Pacifique !",
      "Le désert d'Atacama, au Chili, est si sec et son ciel si clair qu'on y observe très bien les étoiles !",
      "Au sud du Chili, en Patagonie, il y a des glaciers, des fjords et des manchots !",
      "Au Chili, les saisons sont inversées, alors en décembre, c'est le début de l'été !",
      "Le Chili a beaucoup de volcans, et certains ont le sommet couvert de neige !",
    ],
  ),
  'PE': CountryLines(
    inCountry: "au Pérou",
    greetings: [
      "Hola les amis ! Hola, c'est bonjour en espagnol, une des langues du Pérou !",
      "Buenos dias les amis ! Au Pérou, buenos dias veut dire bonjour !",
    ],
    facts: [
      "Au Pérou, dans la cordillère des Andes, vivent des lamas et des alpagas tout doux !",
      "Le lac Titicaca, entre le Pérou et la Bolivie, est l'un des lacs navigables les plus hauts du monde !",
      "Le Machu Picchu est une très ancienne cité perchée dans les montagnes du Pérou !",
      "Au Pérou, il y a une côte au bord de l'océan, les hautes Andes, et un morceau de la forêt amazonienne !",
      "Sur la côte du Pérou, il ne pleut presque jamais, à cause d'un courant marin très froid !",
    ],
  ),
  // ------------------------------------------------------------ Afrique
  'MA': CountryLines(
    inCountry: "au Maroc",
    greetings: [
      "Salam les amis ! Au Maroc, salam est une façon de dire bonjour en arabe !",
      "Azul les amis ! Azul, c'est bonjour en amazigh, une des langues du Maroc !",
    ],
    facts: [
      "Au Maroc, les montagnes de l'Atlas se couvrent de neige en hiver, alors que le désert n'est pas loin !",
      "Au sud-est du Maroc, on trouve les grandes dunes du Sahara, le plus grand désert chaud du monde !",
      "Au Maroc, des chèvres grimpent dans les arganiers pour aller manger leurs fruits !",
      "Le Maroc a des côtes sur l'océan Atlantique et sur la mer Méditerranée !",
    ],
  ),
  'DZ': CountryLines(
    inCountry: "en Algérie",
    greetings: [
      "Salam les amis ! En Algérie, salam est une façon de dire bonjour en arabe !",
      "Azul les amis ! Azul, c'est bonjour en tamazight, une des langues de l'Algérie !",
    ],
    facts: [
      "L'Algérie est le plus grand pays d'Afrique, et le Sahara couvre une grande partie de son territoire !",
      "Le fennec, un petit renard du désert aux très grandes oreilles, est l'animal symbole de l'Algérie !",
      "Dans le Sahara algérien, le Tassili n'Ajjer a des rochers aux formes étonnantes et de très vieux dessins !",
      "Les dromadaires du Sahara peuvent rester plusieurs jours sans boire, ils sont faits pour le désert !",
      "Au nord de l'Algérie, au bord de la mer Méditerranée, les hivers sont doux et un peu pluvieux !",
    ],
  ),
  'TN': CountryLines(
    inCountry: "en Tunisie",
    greetings: [
      "Aslema les amis ! Aslema, c'est bonjour en tunisien !",
      "Salam les amis ! En Tunisie, on dit aussi salam pour dire bonjour en arabe !",
    ],
    facts: [
      "Au sud de la Tunisie commence le Sahara, avec ses grandes dunes de sable doré !",
      "Le chott el-Djérid, en Tunisie, est un immense lac salé qui sèche en été et brille comme un miroir !",
      "La Tunisie a de longues plages sur la mer Méditerranée, avec beaucoup de soleil en été !",
      "Dans le sud de la Tunisie, de grandes palmeraies donnent de délicieuses dattes !",
    ],
  ),
  'SN': CountryLines(
    inCountry: "au Sénégal",
    greetings: [
      "Nanga def les amis ? Nanga def, ça veut dire comment ça va en wolof !",
      "Bonjour les amis ! Au Sénégal, on parle français et aussi wolof !",
    ],
    facts: [
      "Le baobab est l'arbre symbole du Sénégal. Il peut vivre très longtemps et a un tronc énorme !",
      "Au Sénégal, l'eau du lac Rose devient rose grâce à de toutes petites algues et à beaucoup de sel !",
      "Au Sénégal, il y a une saison sèche et une saison des pluies, qui arrive en été !",
      "L'harmattan est un vent chaud et sec qui vient du Sahara et souffle sur le Sénégal en saison sèche !",
      "Le parc du Djoudj, au Sénégal, accueille des milliers de pélicans et de flamants roses !",
    ],
  ),
  'CI': CountryLines(
    inCountry: "en Côte d'Ivoire",
    greetings: [
      "Akwaba les amis ! Akwaba, ça veut dire bienvenue en Côte d'Ivoire !",
      "Bonjour les amis ! En Côte d'Ivoire, on parle français et beaucoup d'autres langues !",
    ],
    facts: [
      "En Côte d'Ivoire, il fait chaud toute l'année, avec des saisons des pluies et des saisons sèches !",
      "Le parc national de Taï, en Côte d'Ivoire, est une grande forêt tropicale où vivent des chimpanzés !",
      "La Côte d'Ivoire cultive beaucoup de cacao, dont les fèves servent à faire le chocolat !",
      "L'éléphant est le grand symbole de la Côte d'Ivoire !",
      "La Côte d'Ivoire a de longues plages bordées de cocotiers, au bord de l'océan Atlantique !",
    ],
  ),
  'CM': CountryLines(
    inCountry: "au Cameroun",
    greetings: [
      "Hello les amis ! Au Cameroun, on parle français et anglais, alors hello, c'est bonjour !",
      "Bonjour les amis ! Au Cameroun, on parle plus de deux cents langues, c'est incroyable !",
    ],
    facts: [
      "On surnomme le Cameroun l'Afrique en miniature, car on y trouve presque tous les paysages d'Afrique !",
      "Le mont Cameroun est un grand volcan, le plus haut sommet du pays, tout près de la mer !",
      "Au sud du Cameroun, la forêt tropicale abrite des gorilles, des chimpanzés et des éléphants de forêt !",
      "Au pied du mont Cameroun se trouve l'un des endroits les plus pluvieux du monde !",
      "Au nord du Cameroun, il fait plus sec, et la savane abrite des girafes et des lions !",
    ],
  ),
  'MG': CountryLines(
    inCountry: "à Madagascar",
    greetings: [
      "Salama les amis ! Salama, c'est bonjour en malgache !",
      "Manao ahoana les amis ! C'est une jolie façon de dire bonjour en malgache !",
    ],
    facts: [
      "Les lémuriens, avec leurs grands yeux et leur longue queue, vivent presque tous à Madagascar !",
      "L'allée des baobabs, à Madagascar, est un chemin bordé d'arbres géants qui ressemblent à des arbres à l'envers !",
      "Madagascar est une très grande île de l'océan Indien, la quatrième plus grande du monde !",
      "À Madagascar, les saisons sont inversées, et l'été est la saison des pluies !",
      "Près de la moitié des espèces de caméléons du monde vivent à Madagascar !",
    ],
  ),
  'EG': CountryLines(
    inCountry: "en Égypte",
    greetings: [
      "Ahlan les amis ! Ahlan, c'est bonjour en arabe !",
      "Ahlan wa sahlan les amis ! Ça veut dire bienvenue en Égypte !",
    ],
    facts: [
      "Le Nil est l'un des plus longs fleuves du monde, et il traverse toute l'Égypte du sud au nord !",
      "En Égypte, il ne pleut presque jamais, car le pays est en grande partie dans le désert du Sahara !",
      "Les grandes pyramides d'Égypte sont si anciennes qu'elles ont plus de quatre mille ans !",
      "La mer Rouge, en Égypte, est pleine de coraux et de poissons de toutes les couleurs !",
    ],
  ),
  'KE': CountryLines(
    inCountry: "au Kenya",
    greetings: [
      "Jambo les amis ! Jambo, c'est bonjour en swahili !",
      "Karibu les amis ! Karibu, ça veut dire bienvenue en swahili !",
    ],
    facts: [
      "L'équateur traverse le Kenya, alors le soleil s'y lève et s'y couche presque à la même heure toute l'année !",
      "Chaque année, d'immenses troupeaux de gnous et de zèbres traversent la savane du Kenya, c'est la grande migration !",
      "Au Kenya, il y a deux saisons des pluies, les longues pluies et les petites pluies !",
      "Le mont Kenya est si haut que de petits glaciers restent sur son sommet, tout près de l'équateur !",
      "Dans les parcs du Kenya vivent des éléphants, des girafes, des lions et des zèbres !",
    ],
  ),
  'ZA': CountryLines(
    inCountry: "en Afrique du Sud",
    greetings: [
      "Sawubona les amis ! Sawubona, c'est bonjour en zoulou !",
      "Molo les amis ! Molo, c'est bonjour en xhosa, une langue d'Afrique du Sud !",
      "Hallo les amis ! Hallo, c'est bonjour en afrikaans !",
    ],
    facts: [
      "En Afrique du Sud, les saisons sont inversées. En décembre, c'est l'été et les vacances au soleil !",
      "Près du Cap, en Afrique du Sud, des manchots vivent sur une plage, juste à côté des promeneurs !",
      "La montagne de la Table, au Cap, a un sommet tout plat, souvent recouvert d'une nappe de nuages !",
      "En Afrique du Sud vivent les cinq grands de la savane, l'éléphant, le lion, le buffle, le léopard et le rhinocéros !",
      "Chaque hiver, des baleines viennent près des côtes de l'Afrique du Sud avec leurs petits !",
    ],
  ),
  // -------------------------------------------------- Asie et Océanie
  'IN': CountryLines(
    inCountry: "en Inde",
    greetings: [
      "Namasté les amis ! Namasté, c'est bonjour en hindi !",
      "Vanakkam les amis ! Vanakkam, c'est bonjour en tamoul, une langue du sud de l'Inde !",
    ],
    facts: [
      "En Inde, la mousson apporte de très grosses pluies en été, très attendues pour les cultures !",
      "L'Himalaya, au nord de l'Inde, est la plus haute chaîne de montagnes du monde !",
      "Le tigre du Bengale vit dans les forêts de l'Inde, et c'est l'animal national du pays !",
      "En Inde, il y a des déserts, des forêts tropicales, des plages et des montagnes enneigées !",
      "Juste avant la mousson, au printemps, il fait très chaud dans une grande partie de l'Inde !",
    ],
  ),
  'CN': CountryLines(
    inCountry: "en Chine",
    greetings: [
      "Ni hao les amis ! Ni hao, c'est bonjour en chinois !",
      "Ni hao ma les amis ? Ni hao ma, ça veut dire comment ça va en chinois !",
    ],
    facts: [
      "Le panda géant vit dans les forêts de bambous des montagnes de Chine !",
      "La Chine est immense, avec des hivers glacés au nord et un climat tropical tout au sud !",
      "Le Yangtsé, en Chine, est le plus long fleuve d'Asie !",
      "Le mont Everest, la plus haute montagne du monde, se trouve entre la Chine et le Népal !",
      "À Harbin, au nord de la Chine, on construit chaque hiver une ville entière de sculptures de glace !",
    ],
  ),
  'JP': CountryLines(
    inCountry: "au Japon",
    greetings: [
      "Konnichiwa les amis ! Konnichiwa, c'est bonjour en japonais !",
      "Ohayo les amis ! Ohayo, ça veut dire bonjour le matin en japonais !",
    ],
    facts: [
      "Au printemps, au Japon, les cerisiers se couvrent de fleurs roses, et tout le monde vient les admirer !",
      "Le mont Fuji est un volcan, et c'est la plus haute montagne du Japon !",
      "Au Japon, des singes appelés macaques se baignent dans des sources chaudes quand il neige !",
      "En automne, au Japon, les feuilles des érables deviennent rouges, et les forêts flamboient !",
      "Au Japon, il y a une saison des pluies au début de l'été, qu'on appelle tsuyu !",
    ],
  ),
  'KR': CountryLines(
    inCountry: "en Corée du Sud",
    greetings: [
      "Annyeong les amis ! Annyeong, c'est salut en coréen !",
      "Annyeonghaseyo les amis ! C'est la façon polie de dire bonjour en coréen !",
    ],
    facts: [
      "En Corée du Sud, les quatre saisons sont bien marquées, avec des étés chauds et des hivers froids !",
      "Au printemps, en Corée du Sud, les cerisiers fleurissent et colorent les rues en rose !",
      "L'île de Jeju, en Corée du Sud, est une île volcanique avec des plages et des cascades !",
      "En été, la Corée du Sud a une saison des pluies, qu'on appelle jangma !",
      "En automne, les montagnes de Corée du Sud deviennent toutes rouges et dorées !",
    ],
  ),
  'TH': CountryLines(
    inCountry: "en Thaïlande",
    greetings: [
      "Sawatdi les amis ! Sawatdi, c'est bonjour en thaï !",
      "Sawatdi khrap les amis ! En Thaïlande, on dit bonjour en joignant les mains !",
    ],
    facts: [
      "La Thaïlande a trois saisons, une saison chaude, une saison des pluies et une saison plus fraîche !",
      "L'éléphant est l'animal symbole de la Thaïlande, et il est très aimé dans tout le pays !",
      "La Thaïlande a des plages de sable blanc et des îles avec de grandes falaises qui sortent de la mer !",
      "En Thaïlande, la mousson apporte de grosses pluies chaudes en été et au début de l'automne !",
    ],
  ),
  'AU': CountryLines(
    inCountry: "en Australie",
    greetings: [
      "Hello les amis ! Hello, c'est bonjour en anglais, la langue de l'Australie !",
      "G'day les amis ! G'day, c'est bonjour à l'australienne !",
    ],
    facts: [
      "En Australie, les kangourous sautent partout, et les mamans portent leur bébé dans une poche !",
      "En Australie, les saisons sont inversées. En décembre, c'est l'été, et on va à la plage !",
      "La Grande Barrière de corail, en Australie, est le plus grand récif de corail du monde !",
      "Les koalas d'Australie dorment presque toute la journée, bien accrochés aux eucalyptus !",
      "Le centre de l'Australie est un grand désert rouge, avec un énorme rocher appelé Uluru !",
    ],
  ),
  'NZ': CountryLines(
    inCountry: "en Nouvelle-Zélande",
    greetings: [
      "Kia ora les amis ! Kia ora, c'est bonjour en maori !",
      "Hello les amis ! En Nouvelle-Zélande, on dit hello, et aussi kia ora !",
    ],
    facts: [
      "Le kiwi est un oiseau de Nouvelle-Zélande qui ne sait pas voler, et c'est le symbole du pays !",
      "En Nouvelle-Zélande, les saisons sont inversées, alors l'hiver arrive en juin !",
      "La Nouvelle-Zélande a des glaciers, des volcans, des geysers et de magnifiques fjords !",
      "En Nouvelle-Zélande, il y a beaucoup plus de moutons que d'habitants !",
    ],
  ),
  // ------------------------------------------------- France d'outre-mer
  'RE': CountryLines(
    inCountry: "à La Réunion",
    greetings: [
      "Bonzour les amis ! Bonzour, c'est bonjour en créole réunionnais !",
      "Koman i lé les amis ? À La Réunion, ça veut dire comment ça va en créole !",
    ],
    facts: [
      "Le piton de la Fournaise, à La Réunion, est l'un des volcans les plus actifs du monde !",
      "À La Réunion, les saisons sont inversées. L'été est chaud et pluvieux, l'hiver est doux et plus sec !",
      "Pendant l'hiver de La Réunion, les baleines à bosse viennent près des côtes avec leurs bébés !",
      "Le piton des Neiges est le plus haut sommet de La Réunion, et il lui arrive d'avoir un peu de neige !",
      "À La Réunion, les cirques de Mafate, Cilaos et Salazie sont d'immenses cuvettes vertes entre les montagnes !",
    ],
  ),
  'GP': CountryLines(
    inCountry: "en Guadeloupe",
    greetings: [
      "Bonjou les amis ! Bonjou, c'est bonjour en créole guadeloupéen !",
      "Sa ou fè les amis ? En créole, ça veut dire comment ça va !",
    ],
    facts: [
      "La Guadeloupe a la forme d'un papillon, avec ses deux ailes, Basse-Terre et Grande-Terre !",
      "En Guadeloupe, les alizés, des vents réguliers, rafraîchissent les îles toute l'année !",
      "La Soufrière est un volcan de Guadeloupe, et c'est le plus haut sommet des Petites Antilles !",
      "En Guadeloupe, il y a une saison plus sèche et une saison des pluies, qu'on appelle l'hivernage !",
      "En Guadeloupe, la forêt tropicale cache de belles cascades, comme les chutes du Carbet !",
    ],
  ),
  'MQ': CountryLines(
    inCountry: "en Martinique",
    greetings: [
      "Bonjou les amis ! Bonjou, c'est bonjour en créole martiniquais !",
      "Sa ou fè les amis ? En Martinique, ça veut dire comment ça va en créole !",
    ],
    facts: [
      "La Martinique est surnommée l'île aux fleurs, grâce à ses fleurs de toutes les couleurs !",
      "La montagne Pelée est un grand volcan qui domine le nord de la Martinique !",
      "En Martinique, les alizés soufflent presque toute l'année et rafraîchissent l'air chaud !",
      "En Martinique, il fait chaud toute l'année, avec une saison plus sèche et une saison des pluies !",
      "Sur les plages de Martinique, des tortues marines viennent pondre leurs œufs dans le sable !",
    ],
  ),
  'GF': CountryLines(
    inCountry: "en Guyane",
    greetings: [
      "Bonjou les amis ! Bonjou, c'est bonjour en créole guyanais !",
      "Salut les amis ! En Guyane, on parle français, créole et beaucoup d'autres langues !",
    ],
    facts: [
      "La Guyane est presque entièrement couverte par la forêt amazonienne !",
      "Tout près de l'équateur, la Guyane a chaud toute l'année, avec beaucoup de pluie !",
      "En Guyane vivent des singes hurleurs, des paresseux, des toucans et des jaguars !",
      "Sur les plages de Guyane, les tortues luths, les plus grandes tortues du monde, viennent pondre leurs œufs !",
      "En Guyane, au milieu de la saison des pluies, il y a une petite pause qu'on appelle le petit été de mars !",
    ],
  ),
  'YT': CountryLines(
    inCountry: "à Mayotte",
    greetings: [
      "Jéjé les amis ! Jéjé, c'est bonjour en shimaoré, une langue de Mayotte !",
      "Coucou les amis ! Mayotte est une île de l'océan Indien, avec un immense lagon tout bleu !",
    ],
    facts: [
      "Mayotte a l'un des plus grands lagons fermés du monde, entouré par une barrière de corail !",
      "Dans le lagon de Mayotte, on peut voir des tortues marines, des dauphins et des baleines !",
      "À Mayotte, des makis, de petits lémuriens, sautent de branche en branche !",
      "À Mayotte, il fait chaud toute l'année, et la saison des pluies arrive pendant l'été, de novembre à avril !",
    ],
  ),
  'NC': CountryLines(
    inCountry: "en Nouvelle-Calédonie",
    greetings: [
      "Bozu les amis ! Bozu, c'est bonjour en drehu, une langue kanak de l'île de Lifou !",
      "Bonjour les amis ! En Nouvelle-Calédonie, on parle français et près de trente langues kanak !",
    ],
    facts: [
      "Le lagon de Nouvelle-Calédonie est l'un des plus grands du monde, et il est classé au patrimoine mondial !",
      "Le cagou est un oiseau gris qui ne sait pas voler, et il ne vit qu'en Nouvelle-Calédonie !",
      "En Nouvelle-Calédonie, les saisons sont inversées, et l'été est chaud et humide !",
      "Les pins colonnaires, très grands et tout fins, poussent au bord des plages de Nouvelle-Calédonie !",
      "Chaque hiver, les baleines à bosse viennent près de la Nouvelle-Calédonie pour avoir leurs petits !",
    ],
  ),
  'PF': CountryLines(
    inCountry: "en Polynésie française",
    greetings: [
      "Ia ora na les amis ! Ia ora na, c'est bonjour en tahitien !",
      "Maeva les amis ! Maeva, ça veut dire bienvenue en tahitien !",
    ],
    facts: [
      "La Polynésie française compte plus de cent îles, éparpillées au milieu de l'océan Pacifique !",
      "Bora Bora a un lagon d'un bleu turquoise incroyable, entouré de petits îlots appelés motus !",
      "La fleur de tiaré, blanche et parfumée, est le symbole de Tahiti !",
      "Chaque hiver, en Polynésie, les baleines à bosse viennent dans les lagons avec leurs petits !",
      "En Polynésie, il fait chaud toute l'année, avec une saison des pluies et une saison plus fraîche !",
    ],
  ),
  'PM': CountryLines(
    inCountry: "à Saint-Pierre-et-Miquelon",
    greetings: [
      "Bonjour les amis ! Saint-Pierre-et-Miquelon, ce sont de petites îles françaises tout près du Canada !",
      "Salut les amis ! Bienvenue dans un petit coin de France, au large de Terre-Neuve !",
    ],
    facts: [
      "À Saint-Pierre-et-Miquelon, l'hiver est long et neigeux, et le brouillard est fréquent en été !",
      "Autour de Saint-Pierre-et-Miquelon, on peut voir des baleines, des phoques et des macareux !",
      "Les maisons de Saint-Pierre sont peintes de couleurs vives, c'est très joli sous la neige !",
      "Miquelon et Langlade sont deux îles reliées par une longue bande de sable !",
    ],
  ),
};
