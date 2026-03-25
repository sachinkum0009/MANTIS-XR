extends Node3D

@export var id: int = 8765

@onready var xr_init_manager: Node = $XRInitManager
@onready var video_stream_manager: Node = $VideoStreamManager
@onready var controller_tracker: Node = $ControllerTracker

func _ready():
    if xr_init_manager and xr_init_manager.has_method("initialize"):
        xr_init_manager.initialize()

    if video_stream_manager and video_stream_manager.has_method("start"):
        video_stream_manager.start()

    if controller_tracker and controller_tracker.has_method("set_stream_manager"):
        controller_tracker.set_stream_manager(video_stream_manager)

    if controller_tracker and controller_tracker.has_method("start"):
        controller_tracker.start()

func _exit_tree():
    if video_stream_manager and video_stream_manager.has_method("stop"):
        video_stream_manager.stop()
