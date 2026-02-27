#!/usr/bin/env python3
"""
Camera WebSocket Streamer
Streams camera video over WebSocket to Godot VR scene

Requirements:
    pip install opencv-python websockets

Usage:
    python camera_streamer.py
"""

import cv2
import asyncio
import websockets
import base64
import sys

# Configuration
CAMERA_INDEX = 0  # Change to 1, 2, etc. for other cameras
PORT = 8765
HOST = "0.0.0.0"  # Listen on all interfaces
JPEG_QUALITY = 70  # 1-100, lower = smaller file, lower quality
TARGET_FPS = 30
RESIZE_WIDTH = 640  # Resize to this width (maintains aspect ratio)

clients = set()

async def stream_camera(websocket):
    """Handle a single WebSocket client connection"""
    clients.add(websocket)
    print(f"Client connected from {websocket.remote_address}")
    
    try:
        # Keep connection alive
        await websocket.wait_closed()
    finally:
        clients.remove(websocket)
        print(f"Client disconnected from {websocket.remote_address}")

async def broadcast_frames():
    """Capture and broadcast camera frames to all connected clients"""
    cap = cv2.VideoCapture(CAMERA_INDEX)
    
    if not cap.isOpened():
        print(f"Error: Could not open camera {CAMERA_INDEX}")
        return
    
    # Set camera properties for better performance
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)
    cap.set(cv2.CAP_PROP_FPS, TARGET_FPS)
    
    print(f"Camera opened successfully")
    print(f"Streaming on ws://{HOST}:{PORT}")
    print(f"Target FPS: {TARGET_FPS}, JPEG Quality: {JPEG_QUALITY}%")
    print("Waiting for clients...")
    
    frame_time = 1.0 / TARGET_FPS
    
    try:
        while True:
            ret, frame = cap.read()
            
            if not ret:
                print("Error: Failed to capture frame")
                await asyncio.sleep(0.1)
                continue
            
            # Resize frame to reduce bandwidth
            height, width = frame.shape[:2]
            if width > RESIZE_WIDTH:
                scale = RESIZE_WIDTH / width
                new_width = RESIZE_WIDTH
                new_height = int(height * scale)
                frame = cv2.resize(frame, (new_width, new_height))
            
            # Encode frame as JPEG
            encode_param = [int(cv2.IMWRITE_JPEG_QUALITY), JPEG_QUALITY]
            _, buffer = cv2.imencode('.jpg', frame, encode_param)
            
            # Convert to base64
            data = base64.b64encode(buffer).decode('utf-8')
            
            # Broadcast to all connected clients
            if clients:
                # Create list of send tasks
                websockets_to_remove = set()
                for client in clients:
                    try:
                        await client.send(data)
                    except websockets.exceptions.ConnectionClosed:
                        websockets_to_remove.add(client)
                
                # Remove disconnected clients
                clients.difference_update(websockets_to_remove)
            
            # Maintain target frame rate
            await asyncio.sleep(frame_time)
            
    finally:
        cap.release()
        print("Camera released")

async def main():
    """Start WebSocket server and camera streaming"""
    print("=" * 60)
    print("Camera WebSocket Streamer")
    print("=" * 60)
    
    # Start WebSocket server
    async with websockets.serve(stream_camera, HOST, PORT):
        # Start broadcasting frames
        await broadcast_frames()

if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\nShutting down...")
        sys.exit(0)
