extends RefCounted
class_name ControllerPayloadSerializer

static func build_controller_payload(
    left_valid: bool,
    left_pos: Vector3,
    left_rot: Quaternion,
    left_grip: float,
    left_trigger: float,
    right_valid: bool,
    right_pos: Vector3,
    right_rot: Quaternion,
    right_grip: float,
    right_trigger: float
) -> String:
    var data := {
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

    return JSON.stringify(data)
