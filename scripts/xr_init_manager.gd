extends Node

signal xr_initialized(success: bool)

var xr_interface: XRInterface

func initialize() -> void:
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
            xr_initialized.emit(true)
            return

        print("OpenXR failed to initialize")
        xr_initialized.emit(false)
        return

    print("OpenXR interface not found")
    xr_initialized.emit(false)
