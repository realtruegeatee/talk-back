# Talk Back overhaul: design

**Intent.** Turn the prototype into something that looks, sounds and moves like
a real game: at least 60 fps, a much better UI, new locomotion and faster
punches, varied NPC behaviour, sound everywhere, a realistic city and a
photographic sky. Characters become realistic too.

**Goals**
- CPU: at most 4 ms physics + script per tick with the full crowd (was 8.7 ms
  on the reference container). At most 900 draw calls in the street view (was
  2,270). Automatic resolution and quality scaling below 60 fps, FPS counter.
- Player movement accelerates, leans, blends walk/run/sprint, no foot sliding.
- Punch contact at about 0.1 s, next punch possible at about 0.3 s, can be
  thrown while moving. New moves and directional hit reactions.
- NPCs: mocap walks and idles, phones, photos, dancing, chatting in pairs,
  fleeing, dodging and blocking, depending on temper.
- Footsteps, ambience, traffic, siren, helicopter, UI and combat sounds.
- Street grid with textured facades, storefronts, street furniture, moving cars.
- New HUD, start menu, pause menu and settings.

**Non-goals.** New game rules, multiplayer, story, building interiors.
Existing rules (anger, bumps, police heat, seats, disguise) stay as tested.

**Constraints.** Godot 4.4.1, GDScript. Only CC0 / MIT / OFL assets, listed in
CREDITS.md. No child characters. Real frame rate cannot be measured in the
build container (no GPU), so CPU time and draw calls are the evidence here.

**Approaches considered**
1. *Realistic city + realistic characters* (picked by the user): Microsoft
   Rocketbox avatars (MIT) with their mocap library, Poly Haven textures/sky.
2. Realistic city, existing cartoon characters: cheaper, but styles clash.
3. Stay cartoon, add detail: consistent, but not what was asked.

**Builder's calls.** Characters are baked offline into Godot resources with
LODs, so no FBX ships for them. Buildings are generated from facade modules and
merged per chunk. The player keeps the name Milo and the controls stay.
