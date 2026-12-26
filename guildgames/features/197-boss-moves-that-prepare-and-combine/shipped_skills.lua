-- The move of every shipped boss: own = its own move (the last two bosses of a dungeon, rares left out),
-- else the id of the existing catalog skill it uses. Bosses in fighting order; names for reading only.
return {
    ragefire = {
        { npc = 11517, skill = "headbutt" },   -- Oggleflint
        { npc = 11520, skill = "searingClaw" },   -- Taragaman the Hungerer
        { npc = 11518, own = true },   -- Jergosh the Invoker
        { npc = 11519, own = true },   -- Bazzalan
    },
    wailing = {
        { npc = 3653, skill = "toughenHide" },   -- Kresh
        { npc = 3671, skill = "venomFang" },   -- Lady Anacondra
        { npc = 3669, skill = "entangle" },   -- Lord Cobrahn
        { npc = 3670, skill = "chainLightning" },   -- Lord Pythas
        { npc = 3674, skill = "toxicCloud" },   -- Skum
        { npc = 3673, skill = "dread" },   -- Lord Serpentis
        { npc = 5775, own = true },   -- Verdan the Everliving
        { npc = 3654, own = true },   -- Mutanus the Devourer
    },
    deadmines = {
        { npc = 644, skill = "bodySlam" },   -- Rhahk'Zor
        { npc = 643, skill = "hamstring" },   -- Sneed
        { npc = 1763, skill = "cinderToss" },   -- Gilnid
        { npc = 646, skill = "thunderclap" },   -- Mr. Smite
        { npc = 647, skill = "gust" },   -- Captain Greenskin
        { npc = 645, own = true },   -- Cookie
        { npc = 639, own = true },   -- Edwin VanCleef
    },
    shadowfang = {
        { npc = 3914, skill = "lifeTap" },   -- Rethilgore
        { npc = 3886, skill = "rendingBite" },   -- Razorclaw the Butcher
        { npc = 3887, skill = "gloomStrike" },   -- Baron Silverlaine
        { npc = 4278, skill = "judgment" },   -- Commander Springvale
        { npc = 4279, skill = "hex" },   -- Odo the Blindwatcher
        { npc = 4274, skill = "venomFang" },   -- Fenrus the Devourer
        { npc = 3927, own = true },   -- Wolf Master Nandos
        { npc = 4275, own = true },   -- Archmage Arugal
    },
    blackfathom = {
        { npc = 4887, skill = "toughenHide" },   -- Ghamoo-ra
        { npc = 4831, skill = "iceShard" },   -- Lady Sarevess
        { npc = 6243, skill = "snowball" },   -- Gelihast
        { npc = 12902, skill = "shockJolt" },   -- Lorgus Jett
        { npc = 12876, skill = "chillingMist" },   -- Baron Aquanis
        { npc = 4830, skill = "rendingBite" },   -- Old Serra'kis
        { npc = 4832, own = true },   -- Twilight Lord Kelris
        { npc = 4829, own = true },   -- Aku'mai
    },
    stockade = {
        { npc = 1696, skill = "hamstring" },   -- Targorr the Dread
        { npc = 1666, skill = "counterStance" },   -- Kam Deepfury
        { npc = 1717, skill = "headbutt" },   -- Hamhock
        { npc = 1716, own = true },   -- Bazil Thredd
        { npc = 1663, own = true },   -- Dextren Ward
        { npc = 1720, skill = "sunderArmor" },   -- Bruegal Ironknuckle
    },
    gnomeregan = {
        { npc = 7361, skill = "hamstring" },   -- Grubbis
        { npc = 7079, skill = "toxicCloud" },   -- Viscous Fallout
        { npc = 6235, skill = "chainLightning" },   -- Electrocutioner 6000
        { npc = 6229, own = true },   -- Crowd Pummeler 9-60
        { npc = 7800, own = true },   -- Mekgineer Thermaplugg
    },
    razorfenkraul = {
        { npc = 6168, skill = "shockJolt" },   -- Roogug
        { npc = 4424, skill = "thornLash" },   -- Aggem Thorncurse
        { npc = 4428, skill = "hex" },   -- Death Speaker Jargba
        { npc = 4420, skill = "sunderArmor" },   -- Overlord Ramtusk
        { npc = 4422, own = true },   -- Agathelos the Raging
        { npc = 4421, own = true },   -- Charlga Razorflank
    },
    scarlet = {
        { npc = 3983, skill = "searingClaw" },   -- Interrogator Vishas
        { npc = 4543, skill = "siphon" },   -- Bloodmage Thalnos
        { npc = 3974, skill = "taunt" },   -- Houndmaster Loksey
        { npc = 6487, skill = "arcaneMissiles" },   -- Arcanist Doan
        { npc = 3975, skill = "finishingBlow" },   -- Herod
        { npc = 4542, skill = "mendingLight" },   -- High Inquisitor Fairbanks
        { npc = 3976, own = true },   -- Scarlet Commander Mograine
        { npc = 3977, own = true },   -- High Inquisitor Whitemane
    },
    razorfendowns = {
        { npc = 7355, skill = "venomFang" },   -- Tuten'kash
        { npc = 7357, skill = "flameShield" },   -- Mordresh Fire Eye
        { npc = 8567, skill = "rendingBite" },   -- Glutton
        { npc = 7354, own = true },   -- Ragglesnout
        { npc = 7358, own = true },   -- Amnennar the Coldbringer
    },
    uldaman = {
        { npc = 6910, skill = "chainLightning" },   -- Revelosh
        { npc = 6906, skill = "sunderArmor" },   -- Baelog
        { npc = 7228, skill = "bodySlam" },   -- Ironaya
        { npc = 7023, skill = "arcaneBolt" },   -- Obsidian Sentinel
        { npc = 7206, skill = "thunderclap" },   -- Ancient Stone Keeper
        { npc = 7291, skill = "flameShield" },   -- Galgann Firehammer
        { npc = 4854, own = true },   -- Grimlok
        { npc = 2748, own = true },   -- Archaedas
    },
    zulfarrak = {
        { npc = 8127, skill = "shockJolt" },   -- Antu'sul
        { npc = 7272, skill = "oakhide" },   -- Theka the Martyr
        { npc = 7271, skill = "hex" },   -- Witch Doctor Zum'rah
        { npc = 7795, skill = "frostArmor" },   -- Hydromancer Velratha
        { npc = 7273, skill = "iceShard" },   -- Gahz'rilla
        { npc = 7796, skill = "rendingBite" },   -- Nekrum Gutchewer
        { npc = 7275, own = true },   -- Shadowpriest Sezz'ziz
        { npc = 7267, own = true },   -- Chief Ukorz Sandscalp
    },
    maraudon = {
        { npc = 13282, skill = "sporeCloud" },   -- Noxxion
        { npc = 12258, skill = "thornLash" },   -- Razorlash
        { npc = 12236, skill = "shadowStep" },   -- Lord Vyletongue
        { npc = 12225, skill = "sappingRoots" },   -- Celebras the Cursed
        { npc = 12203, skill = "bodySlam" },   -- Landslide
        { npc = 13601, skill = "cinderToss" },   -- Tinkerer Gizlock
        { npc = 13596, own = true },   -- Rotgrip
        { npc = 12201, own = true },   -- Princess Theradras
    },
    sunkentemple = {
        { npc = 8580, skill = "thunderclap" },   -- Atal'alarion
        { npc = 5721, skill = "emberSpit" },   -- Dreamscythe
        { npc = 5720, skill = "nightmare" },   -- Weaver
        { npc = 5710, skill = "hex" },   -- Jammal'an the Prophet
        { npc = 5719, skill = "scorch" },   -- Morphaz
        { npc = 5722, skill = "searingClaw" },   -- Hazzas
        { npc = 8443, own = true },   -- Avatar of Hakkar
        { npc = 5709, own = true },   -- Shade of Eranikus
    },
    blackrockdepths = {
        { npc = 9018, skill = "dread" },   -- High Interrogator Gerstahn
        { npc = 9025, skill = "bodySlam" },   -- Lord Roccor
        { npc = 9319, skill = "taunt" },   -- Houndmaster Grebmar
        { npc = 9027, skill = "doubleSwipe" },   -- Gorosh the Dervish
        { npc = 9024, skill = "immolate" },   -- Pyromancer Loregrain
        { npc = 9017, skill = "inferno" },   -- Lord Incendius
        { npc = 9041, skill = "frostArmor" },   -- Warder Stilgiss
        { npc = 9056, skill = "sunderArmor" },   -- Fineous Darkvire
        { npc = 9016, skill = "heatWave" },   -- Bael'Gar
        { npc = 9033, skill = "headbutt" },   -- General Angerforge
        { npc = 8983, skill = "staticCharge" },   -- Golem Lord Argelmach
        { npc = 9537, skill = "smokeScreen" },   -- Hurley Blackbreath
        { npc = 9502, skill = "toughenHide" },   -- Phalanx
        { npc = 9543, skill = "shadowStep" },   -- Ribbly Screwspigot
        { npc = 9499, skill = "hamstring" },   -- Plugger Spazzring
        { npc = 9156, skill = "kindle" },   -- Ambassador Flamelash
        { npc = 9039, skill = "gloomStrike" },   -- Doom'rel
        { npc = 9938, own = true },   -- Magmus
        { npc = 9019, own = true },   -- Emperor Dagran Thaurissan
    },
    blackrockspire = {
        { npc = 9196, skill = "headbutt" },   -- Highlord Omokk
        { npc = 9236, skill = "hex" },   -- Shadow Hunter Vosh'gajin
        { npc = 9237, skill = "counterStance" },   -- War Master Voone
        { npc = 10596, skill = "venomFang" },   -- Mother Smolderweb
        { npc = 10584, skill = "rendingBite" },   -- Urok Doomhowl
        { npc = 9736, skill = "cinderToss" },   -- Quartermaster Zigris
        { npc = 10268, skill = "hamstring" },   -- Gizrul the Slavener
        { npc = 10220, skill = "rake" },   -- Halycon
        { npc = 9568, skill = "sunderArmor" },   -- Overlord Wyrmthalak
        { npc = 9816, skill = "flameShield" },   -- Pyroguard Emberseer
        { npc = 10264, skill = "scorch" },   -- Solakar Flamewreath
        { npc = 10429, skill = "finishingBlow" },   -- Warchief Rend Blackhand
        { npc = 10430, own = true },   -- The Beast
        { npc = 10363, own = true },   -- General Drakkisath
    },
    diremaul = {
        { npc = 11490, skill = "thornLash" },   -- Zevrim Thornhoof
        { npc = 13280, skill = "iceShard" },   -- Hydrospawn
        { npc = 14327, skill = "siphon" },   -- Lethtendris
        { npc = 11492, skill = "wildGrowth" },   -- Alzzin the Wildshaper
        { npc = 11489, skill = "oakhide" },   -- Tendris Warpwood
        { npc = 11488, skill = "taunt" },   -- Illyanna Ravenoak
        { npc = 11487, skill = "nightmare" },   -- Magister Kalendris
        { npc = 11496, skill = "arcaneMissiles" },   -- Immol'thar
        { npc = 11486, skill = "arcaneBarrage" },   -- Prince Tortheldrin
        { npc = 14326, skill = "toughenHide" },   -- Guard Mol'dar
        { npc = 14322, skill = "headbutt" },   -- Stomper Kreeg
        { npc = 14321, skill = "sunderArmor" },   -- Guard Fengus
        { npc = 14323, skill = "frostArmor" },   -- Guard Slip'kik
        { npc = 14325, skill = "bodySlam" },   -- Captain Kromcrush
        { npc = 14324, own = true },   -- Cho'Rush the Observer
        { npc = 11501, own = true },   -- King Gordok
    },
    scholomance = {
        { npc = 10506, skill = "gloomStrike" },   -- Kirtonos the Herald
        { npc = 10503, skill = "mirrorImage" },   -- Jandice Barov
        { npc = 11622, skill = "bodySlam" },   -- Rattlegore
        { npc = 10433, skill = "shadowStep" },   -- Marduk Blackpool
        { npc = 10432, skill = "immolate" },   -- Vectus
        { npc = 10508, skill = "iceLance" },   -- Ras Frostwhisper
        { npc = 10505, skill = "toxicCloud" },   -- Instructor Malicia
        { npc = 11261, skill = "sunderArmor" },   -- Doctor Theolen Krastinov
        { npc = 10901, skill = "venomFang" },   -- Lorekeeper Polkelt
        { npc = 10507, skill = "rendingBite" },   -- The Ravenian
        { npc = 10504, skill = "siphon" },   -- Lord Alexei Barov
        { npc = 10502, own = true },   -- Lady Illucia Barov
        { npc = 1853, own = true },   -- Darkmaster Gandling
    },
    stratholme = {
        { npc = 10516, skill = "dread" },   -- The Unforgiven
        { npc = 10558, skill = "smokeScreen" },   -- Hearthsinger Forresten
        { npc = 10808, skill = "rendingBite" },   -- Timmy the Cruel
        { npc = 11032, skill = "divineAegis" },   -- Malor the Zealous
        { npc = 10997, skill = "cinderToss" },   -- Cannon Master Willey
        { npc = 10811, skill = "scorch" },   -- Archivist Galford
        { npc = 10813, skill = "nightmare" },   -- Balnazzar
        { npc = 10436, skill = "soulRend" },   -- Baroness Anastari
        { npc = 10437, skill = "entangle" },   -- Nerub'enkan
        { npc = 10438, skill = "iceLance" },   -- Maleki the Pallid
        { npc = 10435, skill = "finishingBlow" },   -- Magistrate Barthilas
        { npc = 10439, own = true },   -- Ramstein the Gorger
        { npc = 10440, own = true },   -- Baron Rivendare
    },
}
