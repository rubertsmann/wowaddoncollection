local addonName, addon = ...

-- The catalog skill a boss fights with, by npc id: its team's lead uses it as the first move, and catching a dungeon boss
-- gives its book (DuelAbilities.BossSkill). A dungeon boss without an entry uses its own move (BossMoveData); that is
-- the case for the last two bosses of each dungeon only. Use common, rare or epic abilities every creature type may
-- learn, and each one at most once per dungeon (tests/test_boss_skill.lua checks it).
addon.BossSkillData = {
    -- ragefire
    [11517] = "headbutt",   -- Oggleflint
    [11520] = "searingClaw",   -- Taragaman the Hungerer
    -- wailing
    [3653] = "toughenHide",   -- Kresh
    [3671] = "venomFang",   -- Lady Anacondra
    [3669] = "entangle",   -- Lord Cobrahn
    [3670] = "chainLightning",   -- Lord Pythas
    [3674] = "toxicCloud",   -- Skum
    [3673] = "dread",   -- Lord Serpentis
    -- deadmines
    [644] = "bodySlam",   -- Rhahk'Zor
    [643] = "hamstring",   -- Sneed
    [1763] = "cinderToss",   -- Gilnid
    [646] = "thunderclap",   -- Mr. Smite
    [647] = "gust",   -- Captain Greenskin
    -- shadowfang
    [3914] = "lifeTap",   -- Rethilgore
    [3886] = "rendingBite",   -- Razorclaw the Butcher
    [3887] = "gloomStrike",   -- Baron Silverlaine
    [4278] = "judgment",   -- Commander Springvale
    [4279] = "hex",   -- Odo the Blindwatcher
    [4274] = "venomFang",   -- Fenrus the Devourer
    -- blackfathom
    [4887] = "toughenHide",   -- Ghamoo-ra
    [4831] = "iceShard",   -- Lady Sarevess
    [6243] = "snowball",   -- Gelihast
    [12902] = "shockJolt",   -- Lorgus Jett
    [12876] = "chillingMist",   -- Baron Aquanis
    [4830] = "rendingBite",   -- Old Serra'kis
    -- stockade
    [1696] = "hamstring",   -- Targorr the Dread
    [1666] = "counterStance",   -- Kam Deepfury
    [1717] = "headbutt",   -- Hamhock
    [1720] = "sunderArmor",   -- Bruegal Ironknuckle
    -- gnomeregan
    [7361] = "hamstring",   -- Grubbis
    [7079] = "toxicCloud",   -- Viscous Fallout
    [6235] = "chainLightning",   -- Electrocutioner 6000
    -- razorfenkraul
    [6168] = "shockJolt",   -- Roogug
    [4424] = "thornLash",   -- Aggem Thorncurse
    [4428] = "hex",   -- Death Speaker Jargba
    [4420] = "sunderArmor",   -- Overlord Ramtusk
    -- scarlet
    [3983] = "searingClaw",   -- Interrogator Vishas
    [4543] = "siphon",   -- Bloodmage Thalnos
    [3974] = "taunt",   -- Houndmaster Loksey
    [6487] = "arcaneMissiles",   -- Arcanist Doan
    [3975] = "finishingBlow",   -- Herod
    [4542] = "mendingLight",   -- High Inquisitor Fairbanks
    -- razorfendowns
    [7355] = "venomFang",   -- Tuten'kash
    [7357] = "flameShield",   -- Mordresh Fire Eye
    [8567] = "rendingBite",   -- Glutton
    -- uldaman
    [6910] = "chainLightning",   -- Revelosh
    [6906] = "sunderArmor",   -- Baelog
    [7228] = "bodySlam",   -- Ironaya
    [7023] = "arcaneBolt",   -- Obsidian Sentinel
    [7206] = "thunderclap",   -- Ancient Stone Keeper
    [7291] = "flameShield",   -- Galgann Firehammer
    -- zulfarrak
    [8127] = "shockJolt",   -- Antu'sul
    [7272] = "oakhide",   -- Theka the Martyr
    [7271] = "hex",   -- Witch Doctor Zum'rah
    [7795] = "frostArmor",   -- Hydromancer Velratha
    [7273] = "iceShard",   -- Gahz'rilla
    [7796] = "rendingBite",   -- Nekrum Gutchewer
    -- maraudon
    [13282] = "sporeCloud",   -- Noxxion
    [12258] = "thornLash",   -- Razorlash
    [12236] = "shadowStep",   -- Lord Vyletongue
    [12225] = "sappingRoots",   -- Celebras the Cursed
    [12203] = "bodySlam",   -- Landslide
    [13601] = "cinderToss",   -- Tinkerer Gizlock
    -- sunkentemple
    [8580] = "thunderclap",   -- Atal'alarion
    [5721] = "emberSpit",   -- Dreamscythe
    [5720] = "nightmare",   -- Weaver
    [5710] = "hex",   -- Jammal'an the Prophet
    [5719] = "scorch",   -- Morphaz
    [5722] = "searingClaw",   -- Hazzas
    -- blackrockdepths
    [9018] = "dread",   -- High Interrogator Gerstahn
    [9025] = "bodySlam",   -- Lord Roccor
    [9319] = "taunt",   -- Houndmaster Grebmar
    [9027] = "doubleSwipe",   -- Gorosh the Dervish
    [9024] = "immolate",   -- Pyromancer Loregrain
    [9017] = "inferno",   -- Lord Incendius
    [9041] = "frostArmor",   -- Warder Stilgiss
    [9056] = "sunderArmor",   -- Fineous Darkvire
    [9016] = "heatWave",   -- Bael'Gar
    [9033] = "headbutt",   -- General Angerforge
    [8983] = "staticCharge",   -- Golem Lord Argelmach
    [9537] = "smokeScreen",   -- Hurley Blackbreath
    [9502] = "toughenHide",   -- Phalanx
    [9543] = "shadowStep",   -- Ribbly Screwspigot
    [9499] = "hamstring",   -- Plugger Spazzring
    [9156] = "kindle",   -- Ambassador Flamelash
    [9039] = "gloomStrike",   -- Doom'rel
    -- blackrockspire
    [9196] = "headbutt",   -- Highlord Omokk
    [9236] = "hex",   -- Shadow Hunter Vosh'gajin
    [9237] = "counterStance",   -- War Master Voone
    [10596] = "venomFang",   -- Mother Smolderweb
    [10584] = "rendingBite",   -- Urok Doomhowl
    [9736] = "cinderToss",   -- Quartermaster Zigris
    [10268] = "hamstring",   -- Gizrul the Slavener
    [10220] = "rake",   -- Halycon
    [9568] = "sunderArmor",   -- Overlord Wyrmthalak
    [9816] = "flameShield",   -- Pyroguard Emberseer
    [10264] = "scorch",   -- Solakar Flamewreath
    [10429] = "finishingBlow",   -- Warchief Rend Blackhand
    -- diremaul
    [11490] = "thornLash",   -- Zevrim Thornhoof
    [13280] = "iceShard",   -- Hydrospawn
    [14327] = "siphon",   -- Lethtendris
    [11492] = "wildGrowth",   -- Alzzin the Wildshaper
    [11489] = "oakhide",   -- Tendris Warpwood
    [11488] = "taunt",   -- Illyanna Ravenoak
    [11487] = "nightmare",   -- Magister Kalendris
    [11496] = "arcaneMissiles",   -- Immol'thar
    [11486] = "arcaneBarrage",   -- Prince Tortheldrin
    [14326] = "toughenHide",   -- Guard Mol'dar
    [14322] = "headbutt",   -- Stomper Kreeg
    [14321] = "sunderArmor",   -- Guard Fengus
    [14323] = "frostArmor",   -- Guard Slip'kik
    [14325] = "bodySlam",   -- Captain Kromcrush
    -- scholomance
    [10506] = "gloomStrike",   -- Kirtonos the Herald
    [10503] = "mirrorImage",   -- Jandice Barov
    [11622] = "bodySlam",   -- Rattlegore
    [10433] = "shadowStep",   -- Marduk Blackpool
    [10432] = "immolate",   -- Vectus
    [10508] = "iceLance",   -- Ras Frostwhisper
    [10505] = "toxicCloud",   -- Instructor Malicia
    [11261] = "sunderArmor",   -- Doctor Theolen Krastinov
    [10901] = "venomFang",   -- Lorekeeper Polkelt
    [10507] = "rendingBite",   -- The Ravenian
    [10504] = "siphon",   -- Lord Alexei Barov
    -- stratholme
    [10516] = "dread",   -- The Unforgiven
    [10558] = "smokeScreen",   -- Hearthsinger Forresten
    [10808] = "rendingBite",   -- Timmy the Cruel
    [11032] = "divineAegis",   -- Malor the Zealous
    [10997] = "cinderToss",   -- Cannon Master Willey
    [10811] = "scorch",   -- Archivist Galford
    [10813] = "nightmare",   -- Balnazzar
    [10436] = "soulRend",   -- Baroness Anastari
    [10437] = "entangle",   -- Nerub'enkan
    [10438] = "iceLance",   -- Maleki the Pallid
    [10435] = "finishingBlow",   -- Magistrate Barthilas
    -- the open world: world bosses, faction leaders, rares
    [6109] = "manaShield",   -- Azuregos
    [15481] = "blink",   -- Spirit of Azuregos
    [12397] = "soulRend",   -- Lord Kazzak
    [14887] = "staticSpark",   -- Ysondre
    [14888] = "dread",   -- Lethon
    [14889] = "sporeCloud",   -- Emeriss
    [14890] = "mirrorImage",   -- Taerar
    [15203] = "inferno",   -- Prince Skaldrenox
    [15204] = "gust",   -- High Marshal Whirlaxis
    [15205] = "bodySlam",   -- Baron Kazum
    [15305] = "glacialGrip",   -- Lord Skwol
    [14862] = "doubleSwipe",   -- Emissary Roman'khan
    [15625] = "nightmare",   -- Twilight Corrupter
    [15192] = "counterspell",   -- Anachronos
    [1841] = "finishingBlow",   -- Scarlet Executioner
    [1284] = "holyNova",   -- Archbishop Benedictus
    [2425] = "hex",   -- Varimathras
    [2784] = "thunderclap",   -- King Magni Bronzebeard
    [3057] = "oakhide",   -- Cairne Bloodhoof
    [3516] = "entangle",   -- Arch Druid Fandral Staghelm
    [4949] = "chainLightning",   -- Thrall
    [4968] = "hailstorm",   -- Lady Jaina Proudmoore
    [7937] = "staticCharge",   -- High Tinker Mekkatorque
    [7999] = "radiantSpark",   -- Tyrande Whisperwind
    [10540] = "gloomStrike",   -- Vol'jin
}
