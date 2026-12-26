# Changelog

## 0.31.1

- **Upgrades show on your gear.** The icon carries a violet +2 for two scrolls that worked, and what they added stands in violet behind each stat
  and in the Equipment window. The text counts what worked, failed and is left. The upgrade window says how each try went, and stays open after the last scroll

## 0.31.0

- **Completed quests are hidden** in the quest log. **Show** lists them, and the game remembers your choice
- **Gear is compared with what you wear**, in the bag, shop, trunk, workshop and trades. Point at a piece or select it: better in green, worse in red,
  with what you would lose and what happens to your sets
- **Sort your bag** by type, level, rarity or name. The best comes first, split stacks become one and free slots go to the end. The shared trunk sorts too
- **No more pits without a way out.** Steps lead up from the pit in the Honeycomb Cliffs and from the last room of the Mirror Halls. A test now
  looks for such pits on every map and in random dungeons

## 0.30.1

- **Skills without a button.** Double-click a skill in the Skills window, or tap it twice, to use it at once. The window closes for it, and says why if
  the skill cannot be used yet
- **Test heroes may enter the Shifting Wood**, alone, in a party or as its leader, with every endless depth down to 50 open. Their runs stay off the board
- **Test heroes on the web can be switched off on GitHub**, in `switches.json`, without publishing again. See [Publishing](docs/publishing.md#switches)

## 0.30.0

- **The Duelist line has a Rival.** Slip Through, or a first hit from behind, marks one enemy with two crossed rapiers. Attacks on the Rival earn one more
  combo point, finishers cut it 20% deeper, and when it falls Slip Through is ready at once. Last Waltz deals 12% less in return
- **Bosses mean what they ask of a party.** Shared blows, standing apart, lanterns and roots now cost a share of your health, whatever your armour, and
  never miss by luck. Before, a party could ignore them
- **Smoother with friends.** Friends' effects are drawn less often and with fewer particles. In a fight of four, effects take about a third of the time
- **EXP on touch screens** stands beside the EXP bar, and quick kills add up. On a computer it stays at the lower right
- **Rides show in the hotbar** with their key (V) once you own one. The [play guide](docs/play-guide.md#rides) says how to get them
- `tools/balance/party.py` lets real parties of one to four games fight a boss

## 0.29.1

- The Windmate looks the way you look, and sits on the shoulder behind you. The wind of Sprint, Quick Step and Haste turns with you too
- The [play guide](docs/play-guide.md#classes) shows a portrait of every job, and says how each line plays, what it is best at and how hard it is

## 0.29.0

- **Every line looks like itself.** All twelve lines were compared, and effects that several of them shared were redrawn. Damage and timing are the same
  - **Wings belong to the Fletcher line.** Only the Phoenix and the Choir of Dawn still show some for a moment. The Seraph's halo is gone, that one is the Cleric's
  - **Windhover, Galewing, Skyreaver:** Hover opens the four blades of a weather vane. The Windmate is a real falcon. Open Sky sends great blades of wind
    across the ground from both sides, and hits leave teal crescents instead of white cuts
  - **Phoenix and Hawk Eye** show a bird of prey instead of an owl
  - **Blademaster, Sword Saint, Blade Sovereign:** steel with golden rims, to tell them from the Cleric
  - **Seraph:** more mint, less violet. Ten Thousand Feathers ends in a rain of fletchings
  - The star circle on the floor is left to magic and the moon, and sunrays to fire and light
  - Shadow Leap has a moon, Quick Step a breeze, Storm of Feathers leaves and wind

## 0.28.1

- **New floating arrows.** Only the fletching is there now: three swept vanes around a quill of light, in mint and violet, slowly turning. Shots, Arrowfall
  and the giant arrow of the Spear use it as well

## 0.28.0

- **A third way for the Ranger: Fletcher, Arrowwing and Seraph.** Now every class has three. Arrows float around you, and you fight with them
  - **Three formations.** The Halo circles you and takes hits, the Fan shoots along with you, the Spear lends your shots its point. Release fires all
    arrows, as a ring, one for each enemy, or as one giant arrow
  - **Ascend** turns the arrows into wings. Glide, jump again in the air, and shoot feathers, until the last one is gone. One pair at level 30, two at
    level 60, three at level 90
  - **Arrowwing**, level 60: with four wings two formations work at once. Prism Shot breaks in three, Arrowfall rains in the shape of your formation,
    and Guardian Quill shields the whole party
  - **Seraph**, level 90: Constellation hangs stars in the air with beams between them, and Ten Thousand Feathers opens the sky and gives you your wings
  - **Skyfletch Set** at level 100, to craft or to find. Its fourth piece lets winged shots keep their feather now and then

## 0.27.0

- **The Windhover line is complete.** Every Shade can now choose it at level 30, next to Nightblade and Duelist
  - **Galewing**, level 60: the wind comes after you, so every cut lands a second time. Updraft throws you into the air, Crosswind makes the skill
    after a turn stronger, and Storm Front is a different finisher in each stance
  - **Skyreaver**, level 90: a Windmate made of wind fights at your side, always in the other stance. The ultimate, Open Sky, gives you both
    stances at once
  - **Weathervane Set** at level 100, to craft or to find. Its fourth piece lets slashes keep their Wind now and then
- **Stances are easy to tell apart:** teal wind streams around you in Stoop, golden wings open in Hover. The Wind gauge changes colour too, and a
  turn shows the name of the new stance. Friends see your stance as well
- **Fixed: falling through platforms.** Leaving a map while on a rope or ladder let you fall through every wooden platform until you climbed
  again. In Driftlight Harbor, where there is nothing to climb, Lark could not be reached. All platforms of all maps were checked, and hold

## 0.26.0

- **Windhover, a sample job for test heroes:** a third path for the Shade with two stances. Pick it in Test Tools
  - **Stoop:** the blade is folded. Windcut dashes through everyone ahead and gives Wind for each enemy passed. Hold the key to go back and forth
  - **Hover:** the blade is open. Windcut spends Wind on slashes that fly through the whole line
  - **Turn the Wind** changes between them in a moment. With full Wind the change itself cuts everything around you
  - Eight skills, among them Slipstream, a dash through danger, and Crossing Gale, three slashes that spread
  - Normal heroes cannot choose it yet, because its third and fourth jobs are not made

## 0.25.1

- **Two new costumes** at Stylist Lark. As always, for looks only, and for every class, level and gender
  - **Lantern Festival**, 10,000 coins: a pine green kimono, striped hakama and straw sandals, with paper lanterns on a carved frame
  - **Storm Flight**, 25,000 coins: a long slate-blue coat with a hem of barred feathers, flying goggles and a scarf that is always in the wind

## 0.25.0

- **Costumes:** wear what you like over your real gear. A costume only changes how you look. Your stats keep coming from the gear underneath, and it
  shows again when you take the costume off
  - Seven sets, each with a hat, an outfit and a cape: Field Watcher, Honey Keeper, Blossom Dance, Opening Night, First Snow, Lantern Moth and Deep Bell
  - No class, level or gender limits. Put a whole set on at once, or mix the parts. You can also hide your hat or cape
  - Stylist Lark sells four of them for coins. The other three come with achievements, also with those you already have
  - Open **Costumes** from the Equipment window or at the stylist. Trying on is free
  - Friends see your costume, and it shows on the title screen and wherever else your hero appears

## 0.24.1

- **Web, choosing a save folder:** the browser asks a second question, if the site may edit files. The game now says so beforehand, and explains what
  to do if the answer was "Don't Allow". Before, it only showed the same page again
- The page with your heroes says where they are saved
- **Get the new version** is also on the page that asks for the folder

## 0.24.0

- **The game saves by itself every 5 seconds**, in every version and in menus too, and again when you close or leave the window. A crash costs a few
  seconds at most. The pause menu therefore only says **Exit to title**, which still saves
- **Web: choose a folder for your heroes** before you start. Every save goes there as a file, so clearing the browser no longer loses them: choose
  the same folder again and they are back. Works in Chrome and Edge. Other browsers keep saving in their own storage
  - The newer copy of a hero always wins, and the older one stays beside it as a `.before.json` file
  - **Save folder** on the title screen changes it later

## 0.23.2

- **Test heroes can no longer enter the Shifting Wood**, neither alone nor with a party, nor the Wood of the Day. The party window marks them

## 0.23.1

- **Fixed:** after "Save and quit to title" while in a party, the title screen was frozen, so no hero could be chosen or made

## 0.23.0

- **Buffs for the whole party:** friends near you get half of Blessing (attack and defense), Rally (attack, spells included) and Hyper Body
  (health and mana). The same buff never counts twice
- **Aegis of Dawn** washes ailments off friends too, and gives them a shield for 12 seconds with half your shield's strength
- A trailer, filmed inside the game. How it is made is in [docs/trailer.md](docs/trailer.md)

## 0.22.0

- **Balance pass:** all jobs now deal within about 20% of the average, where the spread was more than 30%. The numbers and the method are in
  [docs/balance.md](docs/balance.md)
  - Stronger: the Lancer, Crusher, Blademaster, Pyromancer and Frostcaller lines
  - A little weaker: the Marksman and Duelist lines. Full Heat burns a Pyromancer less
- **The Lancer line is easier to get into:** you float a moment after each attack in the air, a skill pressed a little early still counts, dives
  bend towards the enemy and keep you safe on the way back up, and the gauge says "Dive!" when it is time
- **Endless Wood:** each depth adds 10% health instead of 13%, and a tenth to the chest, so going deeper pays
- Early bosses are a real fight when they grow to your level, in company or in the Shifting Wood

## 0.21.0

- **Goals**, a new page in the menu (G):
  - 44 **achievements** with rewards, and titles that friends see under your name
  - A **monster book** with 49 pages. Stars tell you where a monster is weak and what it carries, and give 2% more damage to it each
  - **Three tasks a day**, a chest for all three, and a better one every seventh day in a row
  - **Best times** in the Shifting Wood, alone and with friends, and a list of all heroes on this device
- **Wood of the Day:** the same paths, monsters and boss for everybody until midnight, to compare times with friends

## 0.20.0

- **Chapter five: the Shore of Yesterdays**, for levels 98 to 100. A sea that keeps everything people forgot, with a harbor town, eight new maps,
  five new monsters, 11 quests and new music. The boat is in Firstlight Hollow
- **Levels 1 to 30 go by much faster: 36 new quests** in Hearthwick and the Old Mine. There is always something to do, and level 30 takes about
  40 minutes
  - They show you around: stats and skills, scrolls, the trunk, crafting, the wagon, playing with friends
  - Some pay with a weapon or hat made for your job. The first quests also give more EXP, and three ask for less
  - Find out what ails Grandmother Oak, with help from Kestrel and Maren
- Quest signs show on the minimap and the world map. Small jobs from long ago get a pale sign
- The quest list on the screen shows finished quests first, then the newest. Offers name every reward
- **Swimming:** under water you sink slowly, and every jump is a stroke. Hold jump to keep going up
- **A seahorse to ride**, from the postmistress in Driftlight Harbor
- **Two new bosses:** Madame Nacre, who keeps what she finds, and Lethea, the whale who forgot whom she was bringing home. Both ask something of
  a party
- The Homecoming Set: an earring, ring, pendant and cape for every class
- Some areas of the Shifting Wood are now under water
- The world map shows the whole name of every place

## 0.19.0

- **Trade with friends:** gear, potions, materials and coins, wherever you both are. Things change hands when both of you agree
- **Bosses of the Shifting Wood ask something of a party of two to four:** share a blow, stand apart, break lanterns that protect the boss, cut
  a friend free from roots. Each of the twelve bosses has its own mix
- **Eight gestures:** wave, cheer, dance, bow, sit, nap, laugh and love, with T, also when you play alone
- What a weapon hand holds is put away on ropes and during gestures
- [How to play with a code](docs/coop.md#play), step by step

## 0.18.2

- Room codes work without typing a server address, in every version including the web: the game now knows its relay

## 0.18.1

- The web version can be **installed as an app** from Chrome and Edge, with the Install button on the title screen. It then starts without a connection too
- On phones the installed game stays in **landscape**. In the browser, "Turn for me" goes to full screen and landscape
- When there is a new version, the title screen of the web version offers it

## 0.18.0

- **Direct lines between friends**, an option for parties over the internet. You still meet with the room code. If both of you turn it on, your
  games talk to each other without the relay, and fall back to it when that does not work: [how it works](docs/coop.md#direct-lines)
- The party window shows the delay to each friend
- The web version publishes itself to GitHub Pages with every push to `main`, once Pages is on
- The Windows game now comes with a DLL that has to stay beside it. Without it everything but direct lines works

## 0.17.0

- **Fight together everywhere.** Friends on the same map fight the same monsters. Everybody gets EXP, quest credit and their own loot
  - Monsters are never weaker than you while a friend is near, and never weaker than they were
  - A boss comes if it is back for one of you, is sturdier for each friend, and gives its treasure to those who have not beaten it lately
  - Help a fallen friend up: stay beside them for two seconds, and the fall costs them nothing
  - When a hero leaves a map, or their game stops, another game takes over the same monsters
- Runs through the Shifting Wood go on when somebody leaves, also when it is the hero who opened the gate
- Less traffic: only what changes is sent

## 0.16.0

- **The whole world together.** See friends on every map and in town, not only in the Shifting Wood
  - The world map shows where they are, and **Go to** takes you there if your level opens the way
  - Call out to them: eight lines on T, on a controller or by touch
  - A party on the internet goes on when the hero who opened it leaves. The next one leads
  - Windows pause the game only while no friend is on your map

## 0.15.0

- **Play with friends.** Up to four heroes go through the Shifting Wood together, from the pause menu or Somni
  - Over the internet with a six-digit code, in the browser too, or on the same Wi-Fi without any server
  - Levels may differ. Everybody fights monsters of their own level and finds their own loot, with 10% more EXP and fuller chests per friend
  - Shared revives, healing that reaches friends, friends' health on the screen and their places on the minimap
  - A small relay server is included and runs for free on Render, in Docker or with Node.js: [how to set it up](docs/coop.md)
- The Android version asks for network access, which co-op needs

## 0.14.0

- **A [play guide](docs/play-guide.md)** with pictures: classes and their combos, equipment, scrolls, crafting, dungeons and the end game
- [All 217 skills](docs/skills.md) with icon, mana and waiting time, made from the game's own data

## 0.13.0

- **The Shifting Wood: random dungeons.** Talk to Somni in any town. The paths, monsters and boss are new every time
  - Near Wood from level 30, Far Wood from 60, Deep Wood from 90, and the Endless Wood at 100, where every finished run opens one
    depth more. Monsters and bosses from anywhere in the world are brought to your level
  - Clear an area to open its gate. One area hides a champion or a vault. A boss and a chest wait at the end
  - From depth 3 omens change the run: sturdier, faster, fiercer or more monsters, or a revive fewer. They also fill the chest
  - Three revives per run. Falling costs nothing else, on every difficulty. Permadeath still counts
- **Crafting.** Talk to Brindle in any town: gear from level 20 to 100, the class sets, scrolls, charms, food and potions, from what
  monsters leave behind. You always get what the recipe says, and gear gets up to 20% more on each stat
  - Take old gear apart for Dream Dust. Dream Thread and Dream Hearts come from the deeper woods
- Test tools fit on the screen again

## 0.12.0

- **Enemies attack in their own ways.** 20 monsters have a special attack: stomps, eruptions, poison clouds, swoops, fans, rings and
  volleys. Shots now curve, bounce, lob, home in or come back, look different for each monster, have a dark red rim, and draw
  where they will land. Bosses have their own shots as well
- **A set for every class.** Ten level 100 sets of five pieces. Four pieces change how the line plays: a Blademaster keeps some Edge
  after spending it, a Dragoon dives harder, a Hunter's pets are faster. They drop from Aurelion, Nidra and the strongest monsters
- **Levels come faster after level 20.** Level 100 takes about 7 hours of fighting, half of what it was. The first 20 levels are the same
- **The skills window shows what is passive and what is active.** Passive skills are round, active ones are square and show their
  button, and each skill says which it is
- Test tools can put on the class set
- Fixed: "Save and quit to title" could close the game instead. The hero was saved first, so no progress was lost
- GitHub Actions also builds a test APK on every push
- An Android preset, and [steps to build an APK](docs/building.md#android-apk). On a phone, Back closes a window or pauses instead
  of quitting, and the game saves when it goes to the background

## 0.11.1

- **The whole game can be played with a controller.** Before, a controller could move through menus but not press anything
  - A selects and B closes or goes back, in every window, dialogue and title page. The focus always stays in the open one
  - Held directions repeat, LT and RT turn pages, LB and RB switch menus, and the right stick scrolls long lists
  - The selected item, skill or shop button shows its details, and a line at the bottom names the buttons
  - Pick a hero's name letter by letter, or take a suggestion
- **All eight skills, four potions, riding and the map have a button.** Hold LT, the Second set button, and the others get a
  second use. If you never changed your controller layout you get the new one, otherwise yours stays
- **More mapping options** in Settings, Gamepad: two-button combinations, clear a button, walk with either stick, stick dead
  zone, swapped confirm and back, vibration, and button names for Xbox, PlayStation or Nintendo. Giving an action a button that
  is taken swaps the two, and Pause always keeps one
- Resetting one device's buttons leaves the other's alone
- Unplugging the controller pauses the game

## 0.11.0

- **Touch controls.** Touch the screen and a stick and buttons appear: attack, jump, all eight skills with their cooldowns,
  four potions, ride, menu and pause. A button shows up when a door or a villager is near. A key or gamepad hides them again
  - Settings has a Touch page: button size, visibility, stick on the right, or always on or off
  - The web version works in a phone or tablet browser held sideways, with the on-screen keyboard for names
- **Accessibility page in Settings**
  - Text in four sizes. Windows that outgrow the screen scroll
  - Colour-blind friendly colours: stripes on danger areas, dots for item rarity, and new colours for bars, notes and rarity
  - Game speed from 100% down to 60%
  - Calm scenery darkens the background, and Fewer flashes stops blinking and flashing
  - Screen shake and Skip dialogue typing moved here
- Minimap marks have shapes: portals are diamonds, villagers squares and monsters triangles. The bars say HP and MP
- On and off switches are larger and show a tick

## 0.10.0

- **Shared storage.** Mabbit the porter stands in all eight towns with a trunk of 48 slots and room for coins. Every hero of the
  same difficulty shares it, so one can pass gear to another. Test heroes have a trunk of their own, and quest items stay with
  their hero
- **The bag can grow to 96 slots per tab.** Mabbit sews in more pockets at levels 20, 55 and 85, and the fourth new quest is the
  jump quest below
- **Moonbell Crossing, a jump quest.** Nessa in Stiltwater sends you from level 36, and the way out is on the boardwalk there.
  Cross drifting rafts, lily pads that sink underfoot and water spouts to ring the bell. Skills and mounts do not work there and
  every class moves alike. Falling costs time but no health, and lamps on the way catch you
  - The clock keeps your best time. A silver time (1:30) pays 30,000 coins, a gold time (1:00) unlocks Aurora hair
- **Stylists** in Hearthwick, Emberrest, Highharbor and Firstlight change skin, hair and hair colour. Trying on is free
- Four new hairstyles (twin tails, braid, spikes and curls) and five new hair colours, for new heroes too

## 0.9.0

The balance pass. All ten job lines were played by a bot at levels 28, 48, 78 and 98, against groups and against bosses.

- **Job lines are much closer together.** Against a boss, the strongest third and fourth jobs used to do up to ten times the
  damage of the weakest. Now it is about two times
  - Stronger: Lancer, Crusher, Frostcaller and Cleric lines. The Lancer line's extra power is mostly in its dives
  - Weaker: Duelist, Hunter, Marksman and Nightblade lines, from the third job on
  - Archer and rogue third and fourth jobs get more of their power from their main attack and less from passive skills. Arrow
    Tempest and Ghost Flurry are now a real step up from the second job
- **Skills that were not worth pressing are stronger:** Ice Bolt, Volley, Venom Edge, Ember Burst, Frost Arrow, Hallowed Ground
  and Stone Garden. Arcane Bolt now passes through to a second target
- **Levelling is slower from level 20 on**, to fit the planned 20 to 40 hours to level 100. It took about four hours of
  fighting, now about 14, plus quests, bosses and travel. The first 20 levels are as quick as before. Quests and bosses give
  the same EXP as before, so they matter more
- **Bosses from the Tidemother on have more health.** Most fell in about a minute, now they take two to four
- Monsters from level 31 on drop gear, scrolls and potions less often, because each level takes more of them. From level 60
  they drop a quarter fewer coins
- Red and Blue Potions are cheaper, and the first two monsters drop more coins

## 0.8.0

Chapter four: the Aurora Wood itself.

- Level cap raised from 90 to 100
- **Ten fourth jobs at level 90**, one for each third job. Each has five skills: a stronger main attack, a mastery, a second
  tool, a passive skill that changes a rule of the playstyle, and an ultimate. Isolde in Hearthwick has the trial, behind a new
  portal to the Hall of Tomorrows
- Ultimates can be used once a minute and show the hero's face across the screen
- **A new region of 8 maps behind the Observatory**, with a town, Firstlight Hollow, on the wagon route, and five new
  kinds of monsters
- Three new bosses: the Unchosen in the trial, Nidra under the roots and Aurelion on the Antler Crown. The last two have four
  phases, and three new attacks: rings of shots, a cage of pillars, and three waves in a row
- Three new gear sets and 54 new pieces of equipment, with a sixth and grandest look for the best of them
- 8 new quests and two new pieces of music
- **Slip Through and other blinks no longer hold the hero still**: an attack can follow at once, and the enemy needs longer to
  turn round. With nobody near, Slip Through is now a short dash
- Test Tools goes up to level 100 and offers the fourth jobs

## 0.7.0

The other eight job lines now have a playstyle of their own too. Every line has its own gauge under the health bar, and at
most one buff to renew; the other buffs are now always on.

- **Lancer and Dragoon: fight in the air.** Attacks keep you aloft and reach what is below. Dives hit harder the further
  you fall and bounce you back up. Call Wyvern is now Wyvern Lift, which throws you high above the fight
- **Crusher and Earthbreaker: hold and shatter.** Hold a skill to charge it while you shrug off hits. A full charge raises a
  pillar of rock that blocks monsters and shots, and heavy blows shatter it. New: Stone Garden
- **Pyromancer and Emberlord: burn and blow up.** Fire builds Heat, which helps you until it burns you. New: Detonate, Vent
  and Chain Fire. Flash Step throws you backwards, and Phoenix is a firebird that carries your Heat away
- **Frostcaller and Stormsage: freeze and shatter.** Five layers of Chill freeze an enemy, lightning shatters it, and every
  shatter feeds Skybreak. New: Winter Breath
- **Cleric and Lightbringer: shield and holy ground.** Extra healing becomes a shield of Light that Judgement can throw.
  Sanctuary is now holy ground, and Light Step takes you back to it
- **Marksman and Hawkshot: aim and reload.** Stand still to aim, make five bolts count, and Tumble to reload. New: Far Sight
- **Nightblade and Moonshade: returning stars and a shadow.** Stars cut again on their way back. Shadow Twin leaves a shadow
  that copies your throws and changes places with you
- **Duelist and Phantom: from behind.** Slip Through lands behind the enemy, hits from behind are stronger, and finishers
  spend combo points. New: Vanish
- Gone: Magma Pool, Poison Mist, Ember Veil, Sea of Embers, Winter Circle, Powder Trap and Smoke Garden. Heroes keep their
  level and gear, and get those points back
- The Wildwarden's wolf no longer stutters when it follows close behind

## 0.6.0

Two job lines now have a playstyle of their own, as samples for the rest.

- **Blademaster and Sword Saint: stand your ground.** Parry just before a hit lands: it does nothing, you strike back at
  once and gain Edge. Charges, shots and boss strikes give two Edge, and shots fly back. Edge Cut and Perfect Draw spend
  all Edge for more damage, and Blade Oath makes every held Edge strengthen your attacks. Steel Mirror parries everything
  for a few seconds. This line no longer dashes, and Counter Stance, Lunge and Sword Garden are gone
- **Hunter and Wildwarden: fight beside your animals.** A grey wolf stays with you for good, and a great owl joins at level
  60 and also fetches loot. Pack Order switches them between hunting and guarding, Mark Prey names their target, and Pounce
  and Howl are carried out by the wolf. This line keeps walking while it shoots. Wild Heart, Arrow Rain, Ember Arrow, Nimble
  Draw and Thorn Snare are gone
- Edge, or the pack's order and target, shows under the health bar
- Heroes keep their level and gear, and get back the points of skills that are gone
- The reminder for unspent skill points now counts every job of the hero

## 0.5.1

- Fixed the stutter: every coin or item picked up made the game load the hero's clothes again, which froze it for up to
  0.15 seconds
- Skill effects need far fewer drawing steps, about half as many in a busy fight
- Monster, loot and effect pictures load with the map, and sounds load on the title screen, not in the middle of a fight
- The short pause when a signature skill lands is shorter, so it no longer feels like a hitch

## 0.5.0

- Equipment looks grander as its level rises, in five steps: simple, fine from level 20, heroic from 40, legendary from 60
  and mythic from 76. Weapons grow and gain gems, wings and glowing edges; helmets gain horns and plumes
- From level 40, heavy, cloth and light armour each have their own shapes
- Every piece has its own main, trim and gem colours, and 80 new bag icons match what the hero wears
- The best weapons shine and sparkle, and a full set of top gear has a faint aura. "Full skill effects" turns this off
- The hero has expressions: hurt, fierce, shouting, worried at low health, happy and knocked out
- The hero and the villagers blink
- Redrawn face and hair, and a soft breath while standing still
- Item stats are unchanged

## 0.4.0

- The skill revamp now covers every job: all 92 remaining active skills have their own effect, gesture and sound
- Each line has its own style: dragons and lances, rock and lava, fire and suns, ice and lightning, light and wings, leaves
  and beasts, sights and bolts, stars and moons, mirrors and petals
- Ten third-job signature skills darken the scenery and end in a big finish
- All 167 skills, passive ones too, have their own icon. The frame's colour shows the job, and its shape shows the kind of
  skill: square for attacks, eight-sided for buffs, notched for movement, round for passive skills
- Every weapon type has its own three-step basic attack
- 55 new sounds
- Damage, range and cooldowns are unchanged

## 0.3.1

- First part of the skill revamp: the whole Novice, Vanguard, Blademaster and Sword Saint line has its own gestures, effects,
  sounds and icons
- Thirteen new hero gestures, and basic attack combos for swords, greatswords and axes
- Multi-hit skills of that line land their hits one after another; damage and cooldowns are unchanged
- Dash skills stop where they should instead of sliding on for up to three times the distance, and Lunge is shorter
- Test Tools shows the game version and highest level, and says when a picked level or class is not applied yet
- New setting "Full skill effects": turn it off for fewer particles and no dimming or hit pauses

## 0.3.0

- Level cap raised from 60 to 90
- Ten third jobs at level 60, each with six new skills and a signature skill, opened by a trial in the Mirror Halls
- New kinds of skill: fields that keep striking an area, and companions that fight beside you
- Three regions with 18 maps, counting the trial: Sunscour (levels 60 to 70), Cloudreach (70 to 80) and the Starfall Ruins
  (80 to 90)
- Four new bosses: the Reflection, Old Sunback, Nimbus and the Stargazer, with two new attack patterns
- Gear sets that give bonuses for wearing 2, 3 or 4 pieces, and 99 new pieces of equipment
- A sand strider to ride
- 18 new quests, three new towns on the wagon route, and three new pieces of music
- Test heroes can become any third job, up to level 90
- Scenery, monsters and heroes take less than half the space, which keeps the web build under 50 MB

## 0.2.1

- Test heroes: pick any level, class and map from the pause menu to try builds
- A Max button in the Skills window spends as many points as a skill takes
- Fixed the Vanguard skill tree, which failed to draw, so Vanguards could not learn skills

## 0.2.0

- Level cap raised from 30 to 60
- Ten second jobs at level 30, each with eight new skills, opened by a trial in the Hall of Echoes
- Two regions with 13 maps: the Mirefen (levels 30 to 45) and the Aurora Peaks (levels 45 to 60)
- Ten new kinds of monster, including two three-phase bosses: the Tidemother and the Aurora King
- 86 new pieces of equipment, stronger potions and 14 new quests
- A wagon between the towns you have visited
- Three new pieces of music

- 12 save slots, up from 3, shown four to a page
- Moved from Godot 4.6.2 to 4.8
- Smooth scrolling on every refresh rate: motion is now interpolated between physics steps
- Optional frame rate display in Settings
- Local build guide for Linux and Windows
- Ready-to-play Windows archive in `downloads/`, and `tools/package.sh` to rebuild it
- Guides for running locally and for publishing to Netlify and GitHub Pages
- Fixed the run-from-source steps, which missed the first import

## 0.1.0

First playable version.

- Movement with ropes, ladders, drop-through platforms, coyote time and jump buffering
- Novice and four first jobs, with skill trees and level scaling to 30
- 13 maps, 12 monsters, a mini-boss and a three-phase boss
- Equipment, upgrade scrolls, shops, quests, drops and three difficulties
- Save slots with backups, migration, export and import
- Keyboard and gamepad play with rebinding
- Original Blender and code-generated art and sound effects, CC0 music
- Web, Windows, Linux and macOS builds from GitHub Actions
