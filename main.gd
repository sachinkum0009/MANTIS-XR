extends Node3D

var xr_interface: XRInterface

# WebSocket video streaming
var ws: WebSocketPeer
var video_texture: ImageTexture
var video_material: StandardMaterial3D
var is_connected: bool = false
var reconnect_timer: float = 0.0
var frame_count: int = 0
var fps_timer: float = 0.0

# Controller tracking
var controller_print_timer: float = 0.0
const CONTROLLER_PRINT_INTERVAL = 0.5  # Print every 0.5 seconds
var left_label: Label3D = null
var right_label: Label3D = null
var controller_send_timer: float = 0.0
const CONTROLLER_SEND_INTERVAL = 0.1  # Send positions every 0.1 seconds (10 Hz)
var left_controller: XRController3D = null
var right_controller: XRController3D = null

# Configuration - Change this to your PC's IP address
const STREAM_SERVER_IP = "192.168.178.30"
const STREAM_SERVER_PORT = 8765
const RECONNECT_INTERVAL = 3.0

@onready var video_mesh: MeshInstance3D = null

func _ready():
    # Initialize XR
    xr_interface = XRServer.find_interface("OpenXR")
    
    if xr_interface:
        xr_interface.initialize()
        
        if xr_interface.is_initialized():
            print("OpenXR initialized successfully")
            
            get_viewport().use_xr = true
            XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
            
            DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
            print("XR active:", xr_interface.is_initialized())
            print("Viewport XR:", get_viewport().use_xr)
        else:
            print("OpenXR failed to initialize")
    else:
        print("OpenXR interface not found")
    
    # Setup video streaming
    setup_video_stream()
    
    # Setup controller position labels
    setup_controller_labels()
    
    # Find controller nodes
    find_controllers()

func find_controllers():
    """Find the left and right XRController3D nodes"""
    # Search for controllers in the scene tree
    var xr_origin = get_node_or_null("/root/Main/XROrigin3D")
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

func setup_controller_labels():
    """Create 3D labels to display controller positions"""
    # Left controller label
    left_label = Label3D.new()
    left_label.name = "LeftControllerLabel"
    left_label.text = "Left: N/A"
    left_label.font_size = 24
    left_label.pixel_size = 0.001
    left_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    left_label.modulate = Color(0, 1, 0)  # Green
    add_child(left_label)
    
    # Right controller label
    right_label = Label3D.new()
    right_label.name = "RightControllerLabel"
    right_label.text = "Right: N/A"
    right_label.font_size = 24
    right_label.pixel_size = 0.001
    right_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    right_label.modulate = Color(1, 0, 0)  # Red
    add_child(right_label)

func setup_video_stream():
    """Initialize video streaming components"""
    # Create video texture
    video_texture = ImageTexture.new()
    
    # Setup video material
    video_material = StandardMaterial3D.new()
    video_material.albedo_texture = video_texture
    video_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    video_material.cull_mode = BaseMaterial3D.CULL_DISABLED  # Show both sides
    
    # Find or create video mesh
    video_mesh = get_node_or_null("VideoMesh")
    if video_mesh == null:
        # Create a quad mesh to display video
        video_mesh = MeshInstance3D.new()
        video_mesh.name = "VideoMesh"
        
        var quad_mesh = QuadMesh.new()
        quad_mesh.size = Vector2(2.0, 1.5)  # 16:9-ish aspect ratio
        video_mesh.mesh = quad_mesh
        
        # Position the mesh in front of the XR origin
        video_mesh.position = Vector3(0, 1.5, 2)
        
        add_child(video_mesh)
    
    # Apply material to mesh
    video_mesh.material_override = video_material
    
    # Connect to WebSocket server
    connect_to_stream()

func connect_to_stream():
    """Connect to the video streaming server"""
    ws = WebSocketPeer.new()
    var url = "ws://%s:%d" % [STREAM_SERVER_IP, STREAM_SERVER_PORT]
    
    print("Connecting to video stream: ", url)
    var error = ws.connect_to_url(url)
    
    if error != OK:
        print("Failed to connect to stream server: ", error)
    else:
        print("Connection initiated...")

func _process(delta):
    if ws == null:
        return
    
    # Update controller position displays
    update_controller_displays()
    
    # Print controller positions periodically
    controller_print_timer += delta
    if controller_print_timer >= CONTROLLER_PRINT_INTERVAL:
        controller_print_timer = 0.0
        print_controller_positions()
    
    # Send controller positions to server
    controller_send_timer += delta
    if controller_send_timer >= CONTROLLER_SEND_INTERVAL:
        controller_send_timer = 0.0
        send_controller_positions()
    
    # Poll WebSocket
    ws.poll()
    var state = ws.get_ready_state()
    
    # Handle connection state
    if state == WebSocketPeer.STATE_CONNECTING:
        if not is_connected:
            pass  # Still connecting
    
    elif state == WebSocketPeer.STATE_OPEN:
        if not is_connected:
            is_connected = true
            print("Connected to video stream!")
            frame_count = 0
            fps_timer = 0.0
        
        # Receive video frames
        while ws.get_available_packet_count() > 0:
            var packet = ws.get_packet()
            var data = packet.get_string_from_utf8()
            
            if data.length() > 0:
                decode_and_display_frame(data)
    
    elif state == WebSocketPeer.STATE_CLOSING:
        pass  # Connection is closing
    
    elif state == WebSocketPeer.STATE_CLOSED:
        if is_connected:
            var close_code = ws.get_close_code()
            var close_reason = ws.get_close_reason()
            print("Video stream disconnected. Code: %d, Reason: %s" % [close_code, close_reason])
            is_connected = false
        
        # Try to reconnect
        reconnect_timer += delta
        if reconnect_timer >= RECONNECT_INTERVAL:
            reconnect_timer = 0.0
            print("Attempting to reconnect...")
            connect_to_stream()
    
    # Calculate FPS
    if is_connected:
        fps_timer += delta
        if fps_timer >= 1.0:
            print("Video FPS: ", frame_count)
            frame_count = 0
            fps_timer = 0.0

func decode_and_display_frame(base64_data: String):
    """Decode base64 image data and update texture"""
    # Decode base64
    var img_data = Marshalls.base64_to_raw(base64_data)
    
    if img_data.size() == 0:
        print("Error: Empty image data")
        return
    
    # Create and load image
    var image = Image.new()
    var error = image.load_jpg_from_buffer(img_data)
    
    if error != OK:
        print("Error loading image: ", error)
        return
    
    # Update texture
    if video_texture.get_width() == 0:
        # First frame - create texture
        video_texture = ImageTexture.create_from_image(image)
        video_material.albedo_texture = video_texture
    else:
        # Update existing texture
        video_texture.update(image)
    
    frame_count += 1

func update_controller_displays():
    """Update 3D labels with controller positions"""
    # Update left controller
    var left_tracker = XRServer.get_tracker("left_hand")
    if left_tracker:
        var left_pose = left_tracker.get_pose("default")
        if left_pose:
            var left_pos = left_pose.transform.origin
            left_label.text = "L: %.2f, %.2f, %.2f" % [left_pos.x, left_pos.y, left_pos.z]
            # Position label slightly above and to the side of controller
            left_label.position = left_pos + Vector3(-0.1, 0.15, 0)
            left_label.visible = true
        else:
            left_label.text = "L: No pose"
            left_label.visible = false
    else:
        left_label.text = "L: Not found"
        left_label.visible = false
    
    # Update right controller
    var right_tracker = XRServer.get_tracker("right_hand")
    if right_tracker:
        var right_pose = right_tracker.get_pose("default")
        if right_pose:
            var right_pos = right_pose.transform.origin
            right_label.text = "R: %.2f, %.2f, %.2f" % [right_pos.x, right_pos.y, right_pos.z]
            # Position label slightly above and to the side of controller
            right_label.position = right_pos + Vector3(0.1, 0.15, 0)
            right_label.visible = true
        else:
            right_label.text = "R: No pose"
            right_label.visible = false
    else:
        right_label.text = "R: Not found"
        right_label.visible = false

func print_controller_positions():
    """Print the positions of left and right controllers"""
    # Get left controller
    var left_tracker = XRServer.get_tracker("left_hand")
    if left_tracker:
        var left_pose = left_tracker.get_pose("default")
        if left_pose:
            var left_pos = left_pose.transform.origin
            print("Left Controller: ", left_pos)
        else:
            print("Left Controller: No pose available")
    else:
        print("Left Controller: Not found")
    
    # Get right controller
    var right_tracker = XRServer.get_tracker("right_hand")
    if right_tracker:
        var right_pose = right_tracker.get_pose("default")
        if right_pose:
            var right_pos = right_pose.transform.origin
            print("Right Controller: ", right_pos)
        else:
            print("Right Controller: No pose available")
    else:
        print("Right Controller: Not found")

func send_controller_positions():
    """Send controller positions to the WebSocket server"""
    if not is_connected:
        return
    
    # Get controller positions and orientations
    var left_pos = Vector3.ZERO
    var left_rot = Quaternion.IDENTITY
    var left_valid = false
    var right_pos = Vector3.ZERO
    var right_rot = Quaternion.IDENTITY
    var right_valid = false
    
    var left_tracker = XRServer.get_tracker("left_hand")
    if left_tracker:
        var left_pose = left_tracker.get_pose("default")
        if left_pose:
            left_pos = left_pose.transform.origin
            left_rot = left_pose.transform.basis.get_rotation_quaternion()
            left_valid = true
    
    var right_tracker = XRServer.get_tracker("right_hand")
    if right_tracker:
        var right_pose = right_tracker.get_pose("default")
        if right_pose:
            right_pos = right_pose.transform.origin
            right_rot = right_pose.transform.basis.get_rotation_quaternion()
            right_valid = true
    
    # Get button values (grip and trigger) from controllers
    var left_grip = 0.0
    var left_trigger = 0.0
    var right_grip = 0.0
    var right_trigger = 0.0
    
    if left_controller:
        left_grip = left_controller.get_float("grip")
        left_trigger = left_controller.get_float("trigger")
    
    if right_controller:
        right_grip = right_controller.get_float("grip")
        right_trigger = right_controller.get_float("trigger")
    
    # Create JSON message
    var data = {
        "type": "controller_positions",
        "left": {
            "valid": left_valid,
            "x": left_pos.x,
            "y": left_pos.y,
            "z": left_pos.z,
            "ox": left_rot.x,
            "oy": left_rot.y,
            "oz": left_rot.z,
            "ow": left_rot.w,
            "grip": left_grip,
            "trigger": left_trigger
        },
        "right": {
            "valid": right_valid,
            "x": right_pos.x,
            "y": right_pos.y,
            "z": right_pos.z,
            "ox": right_rot.x,
            "oy": right_rot.y,
            "oz": right_rot.z,
            "ow": right_rot.w,
            "grip": right_grip,
            "trigger": right_trigger
        }
    }
    
    # Send as JSON string
    var json_string = JSON.stringify(data)
    var error = ws.send_text(json_string)
    
    if error != OK:
        print("Error sending controller positions: ", error)

func _exit_tree():
    # Clean up WebSocket connection
    if ws:
        ws.close()
        ws = null
