extends Node3D

signal stream_connected
signal stream_disconnected(close_code: int, close_reason: String)

@export var server_ip: String = "192.168.178.30"
@export var server_port: int = 8765
@export var reconnect_interval: float = 3.0
@export var video_mesh_size: Vector2 = Vector2(2.0, 1.5)
@export var video_mesh_position: Vector3 = Vector3(0, 1.5, 2)

var ws: WebSocketPeer
var video_texture: ImageTexture
var video_material: StandardMaterial3D
var video_mesh: MeshInstance3D
var stream_is_connected: bool = false
var reconnect_timer: float = 0.0
var frame_count: int = 0
var fps_timer: float = 0.0

func start() -> void:
    setup_video_stream()
    connect_to_stream()

func setup_video_stream() -> void:
    video_texture = ImageTexture.new()

    video_material = StandardMaterial3D.new()
    video_material.albedo_texture = video_texture
    video_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    video_material.cull_mode = BaseMaterial3D.CULL_DISABLED

    var host_node: Node = get_parent() if get_parent() != null else self
    video_mesh = host_node.get_node_or_null("VideoMesh")
    if video_mesh == null:
        video_mesh = MeshInstance3D.new()
        video_mesh.name = "VideoMesh"

        var quad_mesh := QuadMesh.new()
        quad_mesh.size = video_mesh_size
        video_mesh.mesh = quad_mesh

        video_mesh.position = video_mesh_position
        host_node.add_child(video_mesh)

    video_mesh.material_override = video_material

func connect_to_stream() -> void:
    ws = WebSocketPeer.new()
    var url := "ws://%s:%d" % [server_ip, server_port]

    print("Connecting to video stream: ", url)
    var error := ws.connect_to_url(url)

    if error != OK:
        print("Failed to connect to stream server: ", error)
    else:
        print("Connection initiated...")

func _process(delta: float) -> void:
    if ws == null:
        return

    ws.poll()
    var state := ws.get_ready_state()

    if state == WebSocketPeer.STATE_OPEN:
        if not stream_is_connected:
            stream_is_connected = true
            print("Connected to video stream!")
            frame_count = 0
            fps_timer = 0.0
            stream_connected.emit()

        while ws.get_available_packet_count() > 0:
            var packet := ws.get_packet()
            var data := packet.get_string_from_utf8()
            if data.length() > 0:
                decode_and_display_frame(data)

    elif state == WebSocketPeer.STATE_CLOSED:
        if stream_is_connected:
            var close_code := ws.get_close_code()
            var close_reason := ws.get_close_reason()
            print("Video stream disconnected. Code: %d, Reason: %s" % [close_code, close_reason])
            stream_is_connected = false
            stream_disconnected.emit(close_code, close_reason)

        reconnect_timer += delta
        if reconnect_timer >= reconnect_interval:
            reconnect_timer = 0.0
            print("Attempting to reconnect...")
            connect_to_stream()

    if stream_is_connected:
        fps_timer += delta
        if fps_timer >= 1.0:
            print("Video FPS: ", frame_count)
            frame_count = 0
            fps_timer = 0.0

func decode_and_display_frame(base64_data: String) -> void:
    var img_data := Marshalls.base64_to_raw(base64_data)
    if img_data.size() == 0:
        print("Error: Empty image data")
        return

    var image := Image.new()
    var error := image.load_jpg_from_buffer(img_data)
    if error != OK:
        print("Error loading image: ", error)
        return

    if video_texture.get_width() == 0:
        video_texture = ImageTexture.create_from_image(image)
        video_material.albedo_texture = video_texture
    else:
        video_texture.update(image)

    frame_count += 1

func send_text(text: String) -> int:
    if ws == null:
        return ERR_UNAVAILABLE
    if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
        return ERR_UNAVAILABLE

    return ws.send_text(text)

func is_stream_connected() -> bool:
    return stream_is_connected

func stop() -> void:
    if ws:
        ws.close()
        ws = null
        stream_is_connected = false

func _exit_tree() -> void:
    stop()
