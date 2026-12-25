extends Node
## Global signal bus. Systems talk through here instead of holding references.
@warning_ignore_start("unused_signal")

signal stats_changed
signal inventory_changed
signal skills_changed
signal hotkeys_changed
signal quests_changed
signal goals_changed
signal settings_changed
signal toast(text: String, color: Color)
signal level_up(level: int)
signal exp_gained(amount: int)
signal monster_killed(monster_id: String)
signal map_changed(map_id: String)
signal ultimate_cast(skill_id: String)
signal player_died(lost_exp: int, lost_item: String)
## Shared runs: a fallen hero is up again, and the party goes to the next area.
signal hero_rose
signal run_moves_on
signal boss_started(monster: Node)
signal boss_ended
## What a boss asks of the whole party, shown large for a moment.
signal task_given(text: String)
signal input_device_changed(gamepad: bool)
