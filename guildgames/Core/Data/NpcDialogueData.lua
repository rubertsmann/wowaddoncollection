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
