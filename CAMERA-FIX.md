# Camera fix report
The previous world.gd relocation code called
player.get_node("Camera2D").reset_smoothing(). The dynamically created
camera had no explicitly assigned node name, so that lookup could return
null. Both door relocation and respawn use relocate().

player.gd now retains the created Camera2D as follow_camera, names it
FollowCamera, and activates it. snap_camera() validates the reference and
scene-tree lifecycle, activates the intended camera and resets smoothing.
world.gd calls snap_camera() after relocation. Movement values are unchanged.

No explicit application quit call was found in project scripts. Whether
Godot stopped execution on the debugger error remains unverified.
Godot runtime tests were NOT RUN because the engine is unavailable here.
