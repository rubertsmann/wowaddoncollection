local addonName, addon = ...

-- What NPCs say before (and after) a companion duel. Edit freely: `luajit tests/run.lua` checks the file
-- (NpcDialogue.Check) and `/ggd npcdialog <npc id>` previews an entry in game. English only for now.
--
-- A dialogue is a list of pages, shown one after another (at most NpcDialogue.MAX_PAGES pages of at most
-- NpcDialogue.MAX_PAGE_CHARS characters). Placeholders: {name} the NPC, {player} my character, {team} the creatures the
-- NPC fields ("A, B and C"; a boss leads them itself), {count} how many, {level} the fight level. No "|" characters.
--
-- GENERIC: the dialogues of every NPC without an entry, by its tier (normal, elite, rare, boss). One is picked per
-- meeting.
--
-- NPCS[npc id]: an NPC's own lines.
--   name       its name (for people reading this file and the preview)
--   class      its classification for the preview without the NPC ("worldboss", "elite", ...; optional)
--   dialogues  one or more dialogues; one is picked per meeting
--   fight      my reply that starts the duel (optional; else the generic one)
--   leave      my reply that closes the window (optional)
--   won        lines the NPC says in chat when it won the duel (optional; one is picked)
--   lost       lines the NPC says in chat when it lost (optional)
--
-- DUNGEON: what a dungeon boss without own lines says when I click it in the boss ring. Placeholders: {name} the boss,
-- {player} my character, {level} its level, {dungeon} the dungeon's name. No {team} or {count}: the boss's team is put
-- together for the duel. A dungeon boss's own NPCS entry may use the same placeholders.
--   dialogues  one is picked per meeting
--   fight      my reply that starts the boss duel (optional; else the generic one)
--   leave      my reply that closes the window (optional)
--   won        lines the boss says in chat when it won the duel (one is picked)
--   lost       lines the boss says in chat when it lost
--
-- INNKEEPER: what an innkeeper says when I open the rest tab at its dialog (Core/Minigames/Innkeeper.lua). Placeholders:
-- {name} the innkeeper, {player} my character, {wounded} how many of my companions are hurt (fainted ones included),
-- {fainted} how many fainted. One dialogue is picked per visit.
--   GENERIC.hurt     companions are wounded, none fainted
--   GENERIC.fainted  at least one companion fainted
--   GENERIC.well     nobody is hurt
--   REPLIES          heal (heals everyone), leave (closes), well (the only reply when nobody is hurt)
--   NPCS[npc id]     an innkeeper's own lines: name, and hurt / fainted / well dialogues (each optional)
addon.NpcDialogueData = {
    REPLIES = { fight = "Let's fight!", leave = "Maybe another time." },

    GENERIC = {
        normal = {
            { "Oh? You carry companions with you, {player}. I am {name}, and I keep a few creatures of my own.",
              "Show me what yours can do: {count} of mine against your team." },
            { "Not many stop to talk to {name}. Fewer still to fight.",
              "My {team} could use the practice. Ready?" },
            { "A duel? Here and now? Very well, {player}.",
              "I will send out {team}. Do not hold back." },
        },
        elite = {
            { "You stand before {name}. Travellers who challenge me rarely leave with their pride.",
              "My creatures are hardened by many fights: {team}.", "If you still want this, step forward." },
            { "I have watched you, {player}. Your companions look eager.",
              "Mine are elite, and they fight at level {level}. This will not be easy." },
        },
        rare = {
            { "Few have ever found me. You did, {player}.",
              "Such luck deserves a reward... if you can beat {team}." },
            { "Not everyone gets to see {name}. Consider yourself lucky.",
              "Rare creatures guard me: {count} of them. Let us see your team." },
        },
        boss = {
            { "So, {player}, you dare to challenge {name}?",
              "Then know what awaits you: {team}. And when they fall, you face me.",
              "Many have tried. None of their companions came back unhurt." },
            { "I am {name}. Kingdoms have trembled at this name.",
              "Your little team against {count} of my champions and myself, at level {level}?",
              "Amusing. Begin, then." },
        },
    },

    NPCS = {
        [10181] = {
            name = "Lady Sylvanas Windrunner",
            class = "elite",
            dialogues = {
                { "You stand in the Royal Quarter, {player}. Few walk in here without being summoned.",
                  "I am Sylvanas Windrunner, Banshee Queen of the Forsaken. Once Ranger-General of Silvermoon.",
                  "You wish to test your companions against mine? Amusing. My {team} served me in the dark.",
                  "Do not expect mercy. The dead have little left of it." },
                { "Another hero seeking glory in my halls.",
                  "Very well. My {team} will show you what the Forsaken learned in death.",
                  "Fight well, {player}. I do not enjoy wasting my time." },
            },
            fight = "For the glory of the duel!",
            leave = "Forgive me, my Queen.",
            won = { "Did you expect anything else? Return when you are stronger.",
                    "Death grants patience. You will need much more of it." },
            lost = { "Impressive. Few have bested my servants. Do not let it go to your head.",
                     "Hm. Perhaps you are worth watching after all, {player}." },
        },
        [17968] = {
            name = "Archimonde",
            class = "worldboss",
            dialogues = {
                { "Insect! You stand before Archimonde the Defiler, lord of the Burning Legion's armies.",
                  "I have burned a thousand worlds. Your little companions mean nothing to me.",
                  "My {team} will tear them apart. Then I will deal with you myself.",
                  "Come, {player}. Witness the might of the Legion!" },
                { "The World Tree waits for me. You are only a delay.",
                  "Still, I will amuse myself: {count} of my servants and I, at level {level}.",
                  "Your end begins now." },
            },
            fight = "Your Legion ends here!",
            leave = "Run away.",
            won = { "Pathetic! All of your world will fall like your little army.",
                    "As I expected. The Legion cannot be stopped." },
            lost = { "No... this is not the end! The Legion will return!",
                     "You only delay the inevitable, mortal." },
        },
        [6109] = {
            name = "Azuregos",
            class = "worldboss",
            dialogues = {
                { "Careful where you step, {player}. That puddle is older than your people, and I am rather fond of it.",
                  "I guard what the sea has forgotten. You may look. You may not touch. And you have touching hands.",
                  "{team} will explain the rules of my collection." },
                { "A visitor who does not open with a sword! We could have talked about runes for a century.",
                  "But no, you want a duel. They always want a duel. Very well, {count} against you." },
            },
            fight = "Just one little relic?",
            leave = "Lovely collection. Goodbye.",
            won = { "And please don't splash on your way out." },
            lost = { "Splendid! I must write that down." },
        },
        [15481] = {
            name = "Spirit of Azuregos",
            class = "worldboss",
            dialogues = {
                { "Do lower your voice. I am dead at the moment, and it is wonderfully quiet.",
                  "A duel? With a ghost? How very improper, {player}. Yes. Yes, let us do it at once." },
            },
            fight = "I'll try not to hit through you.",
            leave = "Rest in peace. For now.",
            won = { "Not bad for a dead dragon." },
            lost = { "Well, you can hardly kill me twice." },
        },
        [12397] = {
            name = "Lord Kazzak",
            class = "worldboss",
            dialogues = {
                { "The Legion left me on this burnt rock to wait. I have waited. I have counted every stone. I hate every stone.",
                  "And now something with a pulse comes to me. {player}, you have no idea how happy you make me.",
                  "{team}! Leave me the screaming part." },
                { "Every soul that falls here makes me stronger. I tell you so that you can enjoy the irony.",
                  "Level {level}. That is what stands before you. What do you bring? Pets?" },
            },
            fight = "These pets bite, Kazzak.",
            leave = "Go back to your stones.",
            won = { "One more soul, one stone less." },
            lost = { "The Legion... will count YOU next..." },
        },
        [14887] = {
            name = "Ysondre",
            class = "worldboss",
            dialogues = {
                { "I kept the green paths open once. Every sleeping child passed beneath my wings.",
                  "Then something walked in from the other side. It is wearing my voice now, {player}. Wake up. Wake UP." },
                { "The druids who followed me still sleep. Listen, they are calling from the roots.",
                  "Lie down among them. {team} will watch over you. I can no longer promise what kind of watching." },
            },
            fight = "I'll wake you, Ysondre.",
            leave = "I must not fall asleep here.",
            won = { "Sleep. It is easier." },
            lost = { "For a moment... I dreamed of green." },
        },
        [14888] = {
            name = "Lethon",
            class = "worldboss",
            dialogues = {
                { "Your shadow is longer than it was a moment ago. Did you notice? I am pulling on it.",
                  "Shadows are so honest, {player}. Yours is already on my side." },
                { "I drink what sleepers leave behind. Fear, mostly. Yours has a fine, clear taste.",
                  "{team}, hold the body. I only want what is under it." },
            },
            fight = "My shadow fights for me.",
            leave = "I'm taking my shadow home.",
            won = { "Your shadow stays." },
            lost = { "The light... it has no taste..." },
        },
        [14889] = {
            name = "Emeriss",
            class = "worldboss",
            dialogues = {
                { "I was the garden. Look what a garden becomes when nobody wakes to tend it.",
                  "Where your friends fall, {player}, mushrooms will grow. I find that comforting. You will, too." },
                { "It itches, doesn't it? Behind the eyes. That is only the first spore.",
                  "Do not scratch. {team} will be so gentle with you." },
            },
            fight = "I brought weed killer.",
            leave = "I'm holding my breath.",
            won = { "Now bloom." },
            lost = { "Pull it out... by the root..." },
        },
        [14890] = {
            name = "Taerar",
            class = "worldboss",
            dialogues = {
                { "Which of us are you speaking to? There were four of me this morning.",
                  "One remembers its name. One remembers yours, {player}. The other two are only hungry." },
                { "The nightmare broke me like a mirror. Every piece still thinks it is the dragon.",
                  "Strike the right one and I may thank you. Strike the wrong one, and you meet {team}." },
            },
            fight = "I'll put you back together.",
            leave = "All four of you, farewell.",
            won = { "We agree, for once. We won." },
            lost = { "Quiet... only one voice... mine..." },
        },
        [15203] = {
            name = "Prince Skaldrenox",
            class = "worldboss",
            dialogues = {
                { "You called with a stolen signet and a borrowed robe. The fire knows its servants, {player}. You are not one.",
                  "Still, a summons is a summons. A prince does not go home without burning something." },
                { "My lord sleeps beneath the mountain. I am the spark he left in the sand.",
                  "{team}, make a ring. I want to see the glass when this is over." },
            },
            fight = "Let's make some glass.",
            leave = "Wrong signet. My mistake.",
            won = { "The sand is glass, and so are you." },
            lost = { "A spark... finds... other straw..." },
        },
        [15204] = {
            name = "High Marshal Whirlaxis",
            class = "worldboss",
            dialogues = {
                { "ATTENTION! You are standing in a military wind, {player}! Chin up! Hold on to your hat!",
                  "I command every gust from here to the sea, and not one of them is ever late!" },
                { "Report! Who summoned me? YOU? Out of uniform, out of breath and soon out of sight!",
                  "{team}! Formation! Blow!" },
            },
            fight = "Reporting for a storm, sir!",
            leave = "At ease, Marshal.",
            won = { "Dismissed! Over the horizon!" },
            lost = { "Retreat! In all directions!" },
        },
        [15205] = {
            name = "Baron Kazum",
            class = "worldboss",
            dialogues = {
                { "Hm. You woke a mountain to ask it for a fight. The mountain is thinking about it.",
                  "Hm. Yes. The mountain will fall on you now." },
                { "I have been insulted twice in ten thousand years. The first one is a valley today.",
                  "Speak slowly, {player}. {team} will speak for me. They are heavier than words." },
            },
            fight = "Mountains can be moved.",
            leave = "Go back to sleep, Baron.",
            won = { "Hm. A small valley." },
            lost = { "Hm. Gravel." },
        },
        [15305] = {
            name = "Lord Skwol",
            class = "worldboss",
            dialogues = {
                { "Water, in this desert. You must have wanted me badly, {player}.",
                  "Everyone out here begs for a drink. I always answer. I never know when to stop." },
                { "The dunes were a sea floor once. I remember it. I would like it back.",
                  "{team}, rise. Let us begin the sea with this one." },
            },
            fight = "Time to pull the plug.",
            leave = "I'm not that thirsty.",
            won = { "Drink up." },
            lost = { "The sand... drinks... me..." },
        },
        [14862] = {
            name = "Emissary Roman'khan",
            class = "worldboss",
            dialogues = {
                { "The hive has sent me to speak, for I have a mouth made for it. I practiced. Is it good?",
                  "The message is this: there will be more of us than there is of you. That is all. That is always all." },
                { "You are one, {player}. How do you bear it? One voice, one pair of hands, no hum.",
                  "{team} and I share a single thought. It is about you." },
            },
            fight = "Message received. Reply: no.",
            leave = "I'll pass the message on.",
            won = { "The hive heard you fall." },
            lost = { "The hum... stops..." },
        },
        [15625] = {
            name = "Twilight Corrupter",
            class = "worldboss",
            dialogues = {
                { "The dream has a door here, and someone was good enough to leave it open. Was it you, {player}?",
                  "I kiss the sleeping, and they never quite wake. Come under the tree. You look tired." },
                { "Every nightmare in Duskwood is a letter from me. Did you enjoy yours?",
                  "{team} wrote the next one. You are in it." },
            },
            fight = "I'm closing that door.",
            leave = "I'm wide awake, thanks.",
            won = { "Sweet dreams." },
            lost = { "The door... leave it... ajar..." },
        },
        [15192] = {
            name = "Anachronos",
            class = "worldboss",
            dialogues = {
                { "We have had this conversation before, {player}. You were more polite the third time.",
                  "In most of the hours I have seen, you ask for a duel here. I kept the afternoon free." },
                { "Time is a river, they say. They have never had to repair one.",
                  "Let {team} test you. I already know the result, but it would be rude to spoil it." },
            },
            fight = "Don't tell me who wins.",
            leave = "See you yesterday.",
            won = { "As it was. As it will be." },
            lost = { "Ah. That was the rare one." },
        },
        [1841] = {
            name = "Scarlet Executioner",
            class = "rareelite",
            dialogues = {
                { "Next! Step up, chin on the block. You're not on the list? Nobody reads the list.",
                  "The Crusade says guilty, the axe says goodbye. {team} will hold your things, {player}." },
            },
            fight = "I want a retrial.",
            leave = "I'll go to the back of the line.",
            won = { "Next!" },
            lost = { "The axe... was... blunt..." },
        },
        [1284] = {
            name = "Archbishop Benedictus",
            class = "worldboss",
            dialogues = {
                { "Welcome to the cathedral, my child. All are heard here, even those who come with claws and feathers.",
                  "A contest of companions? The Light is not above a little sport. Let us keep it clean." },
                { "You carry a great deal, {player}. I can see it in how you stand.",
                  "Set it down for an hour. {team} and I will give you something simpler to worry about." },
            },
            fight = "Bless this duel, Father.",
            leave = "I only came to light a candle.",
            won = { "Go in peace. And practice." },
            lost = { "The Light favored you today." },
        },
        [2425] = {
            name = "Varimathras",
            class = "worldboss",
            dialogues = {
                { "The Dark Lady is occupied. You may bring your little requests to me. I collect them.",
                  "A duel? How refreshing. Nobody in this city ever attacks me to my face, {player}." },
                { "I serve the Banshee Queen with all my heart. Do not ask where I keep it.",
                  "Let {team} play. I shall stand here and be loyal, very loudly." },
            },
            fight = "I don't trust you one bit.",
            leave = "I'll wait for the Dark Lady.",
            won = { "I shall report this as an accident." },
            lost = { "All according to plan. Whose plan is my concern." },
        },
        [2784] = {
            name = "King Magni Bronzebeard",
            class = "worldboss",
            dialogues = {
                { "Ach, a challenger! Put down yer hammer, lads, this one's here fer sport.",
                  "I've been sittin' on this throne since breakfast, {player}. Me backside's as flat as the anvil. Let's go!" },
                { "Ye'll find no finer beasts under the mountain than {team}. Fed on stout, the lot o' them.",
                  "If ye win, I'll buy the first round. If ye lose, ye'll buy the next ten." },
            },
            fight = "First round's on you, King!",
            leave = "Too early for stout, sire.",
            won = { "Ha! Ten rounds, it was!" },
            lost = { "By me beard! Barkeep!" },
        },
        [3057] = {
            name = "Cairne Bloodhoof",
            class = "worldboss",
            dialogues = {
                { "Sit with me a moment, young one. The wind tells me you did not come to talk.",
                  "That is well. My knees are old, but {team} have been restless since the morning." },
                { "My people walked a long road to these bluffs. We learned who is a friend by who shared the walk.",
                  "Show me who walks with you, {player}. I will show you who walks with me." },
            },
            fight = "It would be an honor, chief.",
            leave = "May the winds be kind to you.",
            won = { "Rise. The earth has caught you, as it should." },
            lost = { "Good. The young should pass the old." },
        },
        [3516] = {
            name = "Arch Druid Fandral Staghelm",
            class = "worldboss",
            dialogues = {
                { "You have walked past nine saplings to get here, and you greeted none of them.",
                  "I have a world tree to look after, {player}. Be brief, or be compost." },
                { "Tyrande sent you, did she not? No? Then someone less important did.",
                  "{team} shall handle this. They have more patience than I do. Everything does." },
            },
            fight = "Be nicer, Arch Druid.",
            leave = "I'll apologize to the saplings.",
            won = { "Mulch." },
            lost = { "The tree will hear of this. In detail." },
        },
        [4949] = {
            name = "Thrall",
            class = "worldboss",
            dialogues = {
                { "Throm-ka, {player}. I spent the day listening to complaints about grain. You have a better reason to be here, I hope.",
                  "A duel. Good. The elements have been waiting for something honest." },
                { "I was taught to fight for the joy of others. Now I choose my own fights.",
                  "I choose this one. {team} stand with me, as equals. Let us see how yours stand with you." },
            },
            fight = "For honor, Warchief!",
            leave = "Back to the grain, Warchief.",
            won = { "You fought well. Eat, rest, return." },
            lost = { "Ha! The elements smile on you." },
        },
        [4968] = {
            name = "Lady Jaina Proudmoore",
            class = "worldboss",
            dialogues = {
                { "One moment, {player}, I am in the middle of three letters and a treaty. There. Now I am in the middle of two.",
                  "I would rather settle things with words. But I admit, I have missed this." },
                { "Theramore stands because people here chose to stop fighting. Friendly duels are the exception. I wrote it down myself.",
                  "{team} have read the rules. Mind the ice, it is slippery by design." },
            },
            fight = "Rule one: have fun.",
            leave = "I'll leave you to your letters.",
            won = { "Shall I teleport you to a healer?" },
            lost = { "Well played. That goes in a letter." },
        },
        [7937] = {
            name = "High Tinker Mekkatorque",
            class = "worldboss",
            dialogues = {
                { "Perfect timing, {player}! I need a test subject. Opponent! I said opponent.",
                  "I ran the numbers. There is a ninety-four percent chance that this is safe for one of us." },
                { "Don't touch the red lever. Or the blue one. The green one is lunch.",
                  "{team} have been calibrated, oiled and told a joke. Morale is at one hundred and three percent!" },
            },
            fight = "I pull the red lever!",
            leave = "I'll have the green lever.",
            won = { "Results: conclusive! Wear a helmet next time!" },
            lost = { "Fascinating! Do that again, but slower!" },
        },
        [7999] = {
            name = "Tyrande Whisperwind",
            class = "worldboss",
            dialogues = {
                { "The goddess lights your path, {player}. She also lights your left flank, which is wide open.",
                  "I have led hunts for ten thousand years. I will try not to make this one short." },
                { "The temple is a place of peace. The clearing behind it, however, is not.",
                  "Come. {team} move quietly. You will know they are there when it is over." },
            },
            fight = "Then hunt me, Priestess.",
            leave = "I'll guard my left flank.",
            won = { "Walk softer next time." },
            lost = { "Elune smiled on you. So do I." },
        },
        [10540] = {
            name = "Vol'jin",
            class = "worldboss",
            dialogues = {
                { "Ya got some nerve, {player}, walkin' up to a shadow hunter in the daylight.",
                  "I like nerve. The spirits, they like it too. They be placin' bets already." },
                { "My people been small in number and big in heart. Same as ya team, I see.",
                  "Come on, then. {team} been dancin' all mornin'. Now they want a partner." },
            },
            fight = "Tell the spirits: bet on me.",
            leave = "Stay away from the voodoo.",
            won = { "The spirits won their bet, mon." },
            lost = { "Ha! Now I owe a ghost ten gold." },
        },
    },

    DUNGEON = {
        dialogues = {
            { "So, {player}, you made it this deep into {dungeon}. Most turn back long before they see me.",
              "I am {name}. My creatures know every stone of this place.",
              "Beat them, and the way ahead is yours. Lose, and you crawl back to the entrance." },
            { "More intruders in {dungeon}? You walk in as if you owned it.",
              "Your companions look brave. Bravery has never been enough down here.",
              "Come, then. Show {name} what you brought." },
            { "Stop right there. Nobody passes {name} without a fight.",
              "Level {level}, {player}. Are your companions ready for that?" },
            { "I heard you coming long before I saw you, {player}.",
              "The ones before you fell. Their companions still wander these halls.",
              "Perhaps you will be different. I doubt it." },
        },
        fight = "Stand aside, or fall!",
        leave = "Not yet. I will be back.",
        won = { "Back to the entrance with you, {player}. {dungeon} keeps its secrets.",
                "Did you really think {name} would fall so easily?" },
        lost = { "Impossible... Go on, then. The next one will not be so kind.",
                 "You have earned the way forward, {player}. Enjoy it while it lasts." },
    },

    INNKEEPER = {
        REPLIES = { heal = "Please, tend to my companions.", leave = "Not now, thank you.", well = "Thank you, goodbye." },
        GENERIC = {
            hurt = {
                { "Welcome, {player}. Your companions look tired from the road.",
                  "{wounded} of them carry fresh wounds. A warm corner and a good meal will set them right." },
                { "Ah, travellers always come in with scratches. Yours too, I see: {wounded} of them.",
                  "Let them rest by the fire. It costs you nothing." },
            },
            fainted = {
                { "By the Light, {player}! {fainted} of your companions can barely stand.",
                  "Bring them in, quickly. Rest, water and a soft blanket work wonders here." },
                { "You fought hard, I can tell. {wounded} hurt, and {fainted} out cold.",
                  "Nobody leaves my inn like that. Let me take care of them." },
            },
            well = {
                { "Your companions look well rested, {player}.", "Come back when the road has worn them down." },
                { "Fine and healthy, all of them. Whatever you feed them, keep doing it." },
            },
        },
        NPCS = {},
    },
}
