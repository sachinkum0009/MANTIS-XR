extends Node3D

var xr_interface: XRInterface

func _ready():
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
    