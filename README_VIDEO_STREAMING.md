# WebSocket Video Streaming Setup

This project now includes WebSocket-based video streaming from an external camera to your Godot VR scene on Quest 2.

## Quick Start

### 1. Install Python Dependencies (on your PC)

```bash
pip install opencv-python websockets
```

### 2. Configure the Server IP

Edit `main.gd` and change the IP address to your PC's IP:

```gdscript
const STREAM_SERVER_IP = "192.168.178.30"  # Change to your PC's IP
```

To find your PC's IP:
- **Windows**: `ipconfig` (look for IPv4 Address)
- **macOS/Linux**: `ifconfig` or `ip addr` (look for inet address on your WiFi/Ethernet interface)

### 3. Start the Camera Streamer (on your PC)

```bash
python camera_streamer.py
```

You should see:
```
Camera WebSocket Streamer
========================================
Camera opened successfully
Streaming on ws://0.0.0.0:8765
Target FPS: 30, JPEG Quality: 70%
Waiting for clients...
```

### 4. Run Your Godot App on Quest 2

Deploy and run your app on Quest 2. It will automatically connect to the video stream.

## Configuration Options

### Camera Streamer Settings (camera_streamer.py)

```python
CAMERA_INDEX = 0        # Camera device (0 = default, 1 = second camera, etc.)
PORT = 8765            # WebSocket port
JPEG_QUALITY = 70      # Image quality (1-100, lower = faster)
TARGET_FPS = 30        # Target frames per second
RESIZE_WIDTH = 640     # Video width (maintains aspect ratio)
```

### Godot Settings (main.gd)

```gdscript
const STREAM_SERVER_IP = "192.168.178.30"  # Your PC's IP
const STREAM_SERVER_PORT = 8765             # Must match Python script
const RECONNECT_INTERVAL = 3.0              # Seconds between reconnect attempts
```

## Adjusting the Video Display

The video is displayed on a mesh at position `Vector3(0, 1.5, -3)` by default.

To adjust position, size, or add it to your scene:

```gdscript
# In setup_video_stream() function
video_mesh.position = Vector3(0, 1.5, -3)  # Move closer/farther
quad_mesh.size = Vector2(2.0, 1.5)         # Change size
```

Or add a MeshInstance3D node named "VideoMesh" to your scene in the editor.

## Troubleshooting

### Connection Issues

1. **Check firewall**: Ensure port 8765 is open on your PC
2. **Check network**: Quest 2 and PC must be on the same WiFi network
3. **Check IP address**: Verify `STREAM_SERVER_IP` matches your PC's IP
4. **Check camera**: Run `python -c "import cv2; print(cv2.VideoCapture(0).read())"` to test camera access

### Performance Issues

1. **Lower JPEG quality**: Set `JPEG_QUALITY` to 50-60 in `camera_streamer.py`
2. **Reduce resolution**: Set `RESIZE_WIDTH` to 480 or 320
3. **Lower FPS**: Set `TARGET_FPS` to 20 or 15
4. **Check network**: Use `ping` to check latency between PC and Quest 2

### No Video Appears

1. Check Godot console for connection messages
2. Verify `VideoMesh` node exists in the scene
3. Try moving the video mesh to a visible position
4. Check that camera streamer shows "Client connected" message

## Advanced Usage

### Multiple Cameras

Run multiple instances with different cameras and ports:

```bash
# Terminal 1 - Front camera
python camera_streamer.py  # Uses CAMERA_INDEX=0, PORT=8765

# Terminal 2 - Second camera (edit script first)
# Set CAMERA_INDEX=1, PORT=8766
python camera_streamer.py
```

### Custom Camera Source

Edit `camera_streamer.py` to use video file or RTSP stream:

```python
# Use video file instead of camera
cap = cv2.VideoCapture("video.mp4")

# Use RTSP stream
cap = cv2.VideoCapture("rtsp://camera_ip:554/stream")
```

## Network Requirements

- **Bandwidth**: ~1-5 Mbps depending on quality settings
- **Latency**: Typically 50-200ms on local WiFi
- **Protocol**: WebSocket (TCP-based, reliable)

## License

This video streaming implementation is provided as-is for use with your Godot VR project.
