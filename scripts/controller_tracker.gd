extends Node3D

const ControllerPayloadSerializer = preload("res://scripts/network/controller_payload_serializer.gd")

@export var xr_origin_path: NodePath = NodePath("../XROrigin3D")
@export var left_tracker_name: String = "left_hand"
@export var right_tracker_name: String = "right_hand"
@export var print_interval: float = 0.5
@export var send_interval: float = 0.1

var left_label: Label3D
var right_label: Label3D
var left_controller: XRController3D
var right_controller: XRController3D
var stream_manager: Node

var print_timer: float = 0.0
var send_timer: float = 0.0

func start() -> void:
    setup_controller_labels()
    find_controllers()

func set_stream_manager(manager: Node) -> void:
    stream_manager = manager

func find_controllers() -> void:
    var xr_origin := get_node_or_null(xr_origin_path)
    if xr_origin:
        left_controller = xr_origin.get_node_or_null("LeftHand")
        right_controller = xr_origin.get_node_or_null("RightHand")

        if left_controller:
            print("Found left controller")
        else:
            print("Left controller not found")

        if right_controller:
            print("Found right controller")
        else:
            print("Right controller not found")
    else:
        print("XROrigin3D not found")

func setup_controller_labels() -> void:
    left_label = Label3D.new()
    left_label.name = "LeftControllerLabel"
    left_label.text = "Left: N/A"
    left_label.font_size = 24
    left_label.pixel_size = 0.001
    left_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    left_label.modulate = Color(0, 1, 0)
    add_child(left_label)

    right_label = Label3D.new()
    right_label.name = "RightControllerLabel"
    right_label.text = "Right: N/A"
    right_label.font_size = 24
    right_label.pixel_size = 0.001
    right_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    right_label.modulate = Color(1, 0, 0)
    add_child(right_label)

func _process(delta: float) -> void:
    update_controller_displays()

    print_timer += delta
    if print_timer >= print_interval:
        print_timer = 0.0
        print_controller_positions()

    send_timer += delta
    if send_timer >= send_interval:
        send_timer = 0.0
        send_controller_positions()

func update_controller_displays() -> void:
    var left_tracker = XRServer.get_tracker(left_tracker_name)
    if left_tracker:
        var left_pose = left_tracker.get_pose("default")
        if left_pose:
            var left_pos = left_pose.transform.origin
            left_label.text = "L: %.2f, %.2f, %.2f" % [left_pos.x, left_pos.y, left_pos.z]
            left_label.position = left_pos + Vector3(-0.1, 0.15, 0)
            left_label.visible = true
        else:
            left_label.text = "L: No pose"
            left_label.visible = false
    else:
        left_label.text = "L: Not found"
        left_label.visible = false

    var right_tracker = XRServer.get_tracker(right_tracker_name)
    if right_tracker:
        var right_pose = right_tracker.get_pose("default")
        if right_pose:
            var right_pos = right_pose.transform.origin
            right_label.text = "R: %.2f, %.2f, %.2f" % [right_pos.x, right_pos.y, right_pos.z]
            right_label.position = right_pos + Vector3(0.1, 0.15, 0)
            right_label.visible = true
        else:
            right_label.text = "R: No pose"
            right_label.visible = false
    else:
        right_label.text = "R: Not found"
        right_label.visible = false

func print_controller_positions() -> void:
    var left_tracker = XRServer.get_tracker(left_tracker_name)
    if left_tracker:
        var left_pose = left_tracker.get_pose("default")
        if left_pose:
            print("Left Controller: ", left_pose.transform.origin)
        else:
            print("Left Controller: No pose available")
    else:
        print("Left Controller: Not found")

    var right_tracker = XRServer.get_tracker(right_tracker_name)
    if right_tracker:
        var right_pose = right_tracker.get_pose("default")
        if right_pose:
            print("Right Controller: ", right_pose.transform.origin)
        else:
            print("Right Controller: No pose available")
    else:
        print("Right Controller: Not found")

func send_controller_positions() -> void:
    if stream_manager == null:
        return
    if not stream_manager.has_method("is_stream_connected"):
        return
    if not stream_manager.is_stream_connected():
        return

    var left_pos := Vector3.ZERO
    var left_rot := Quaternion.IDENTITY
    var left_valid := false
    var right_pos := Vector3.ZERO
    var right_rot := Quaternion.IDENTITY
    var right_valid := false

    var left_tracker = XRServer.get_tracker(left_tracker_name)
    if left_tracker:
        var left_pose = left_tracker.get_pose("default")
        if left_pose:
            left_pos = left_pose.transform.origin
            left_rot = left_pose.transform.basis.get_rotation_quaternion()
            left_valid = true

    var right_tracker = XRServer.get_tracker(right_tracker_name)
    if right_tracker:
        var right_pose = right_tracker.get_pose("default")
        if right_pose:
            right_pos = right_pose.transform.origin
            right_rot = right_pose.transform.basis.get_rotation_quaternion()
            right_valid = true

    var left_grip := 0.0
    var left_trigger := 0.0
    var right_grip := 0.0
    var right_trigger := 0.0

    if left_controller:
        left_grip = left_controller.get_float("grip")
        left_trigger = left_controller.get_float("trigger")

    if right_controller:
        right_grip = right_controller.get_float("grip")
        right_trigger = right_controller.get_float("trigger")

    var json_string := ControllerPayloadSerializer.build_controller_payload(
        left_valid,
        left_pos,
        left_rot,
        left_grip,
        left_trigger,
        right_valid,
        right_pos,
        right_rot,
        right_grip,
        right_trigger
    )

    var error = stream_manager.send_text(json_string)
    if error != OK:
        print("Error sending controller positions: ", error)
