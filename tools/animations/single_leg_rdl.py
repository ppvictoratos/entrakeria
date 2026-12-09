#!/usr/bin/env python3
"""Generates Animations/single-leg-rdl.json: a single-leg Romanian deadlift as joint positions.

The app ships no video and no 3D model. An exercise is a short list of poses; each pose is the position
of every joint in millimeters. The app draws the figure itself and interpolates between poses.

The motion is built with forward kinematics from a few angles, so every bone keeps a constant length
(the unit tests check this). Run from the repo root:  python3 tools/animations/single_leg_rdl.py

Axes: x is the figure's left, y is up, z is forward. The standing leg is the right one; the lifted leg and
the dumbbell are on the left.
"""
import json
import math
import pathlib

# Segment lengths in meters.
THIGH, SHIN, TORSO, NECK = 0.43, 0.43, 0.50, 0.17
UPPER_ARM, FOREARM = 0.28, 0.26
SHOULDER, HIP, FOOT = 0.19, 0.10, 0.18
ANKLE_HEIGHT = 0.08

JOINTS = ["head", "neck", "pelvis",
          "shoulderL", "shoulderR", "elbowL", "elbowR", "wristL", "wristR",
          "hipL", "hipR", "kneeL", "kneeR", "ankleL", "ankleR", "toeL", "toeR"]

BONES = [["pelvis", "neck"], ["neck", "head"],
         ["neck", "shoulderL"], ["neck", "shoulderR"],
         ["shoulderL", "elbowL"], ["elbowL", "wristL"],
         ["shoulderR", "elbowR"], ["elbowR", "wristR"],
         ["pelvis", "hipL"], ["pelvis", "hipR"],
         ["hipL", "kneeL"], ["kneeL", "ankleL"], ["ankleL", "toeL"],
         ["hipR", "kneeR"], ["kneeR", "ankleR"], ["ankleR", "toeR"]]


def add(p, x=0.0, y=0.0, z=0.0):
    return (p[0] + x, p[1] + y, p[2] + z)


def pose(t):
    """t runs 0 (standing) to 1 (the bottom of the hinge)."""
    torso = math.radians(84 * t)       # torso lean from vertical: nearly level at the bottom
    lifted = math.radians(86 * t)      # lifted leg's angle back from straight down: in line with the torso
    shin_tilt = math.radians(3 * t)    # standing shin leans a touch forward
    thigh_back = math.radians(4 + 8 * t)  # soft knee: hip sits slightly behind the knee

    # Standing (right) leg, built up from a planted foot.
    ankle_r = (-HIP, ANKLE_HEIGHT, 0.0)
    knee_r = add(ankle_r, 0, SHIN * math.cos(shin_tilt), SHIN * math.sin(shin_tilt))
    hip_r = add(knee_r, 0, THIGH * math.cos(thigh_back), -THIGH * math.sin(thigh_back))
    toe_r = add(ankle_r, 0, -0.06, FOOT)

    pelvis = (0.0, hip_r[1], hip_r[2])
    hip_l = (HIP, pelvis[1], pelvis[2])

    # Torso and head, leaning forward from the pelvis with a neutral neck.
    neck = add(pelvis, 0, TORSO * math.cos(torso), TORSO * math.sin(torso))
    head_angle = torso * 0.9
    head = add(neck, 0, NECK * math.cos(head_angle), NECK * math.sin(head_angle))
    shoulder_l = add(neck, SHOULDER)
    shoulder_r = add(neck, -SHOULDER)

    # Arms hang straight down, as gravity has them; the dumbbell is in the left hand.
    elbow_l = add(shoulder_l, 0, -UPPER_ARM)
    elbow_r = add(shoulder_r, 0, -UPPER_ARM)
    wrist_l = add(elbow_l, 0, -FOREARM)
    wrist_r = add(elbow_r, 0, -FOREARM)

    # Lifted (left) leg: straight, in line with the torso like a seesaw.
    d = (-math.sin(lifted), -math.cos(lifted))          # (z, y)
    knee_l = add(hip_l, 0, THIGH * d[1], THIGH * d[0])
    ankle_l = add(knee_l, 0, SHIN * d[1], SHIN * d[0])
    toe_l = add(ankle_l, 0, -FOOT * math.sin(lifted), FOOT * math.cos(lifted))

    named = {"head": head, "neck": neck, "pelvis": pelvis,
             "shoulderL": shoulder_l, "shoulderR": shoulder_r,
             "elbowL": elbow_l, "elbowR": elbow_r, "wristL": wrist_l, "wristR": wrist_r,
             "hipL": hip_l, "hipR": hip_r, "kneeL": knee_l, "kneeR": knee_r,
             "ankleL": ankle_l, "ankleR": ankle_r, "toeL": toe_l, "toeR": toe_r}
    flat = []
    for name in JOINTS:
        flat.extend(round(c * 1000) for c in named[name])
    return flat


def main():
    samples = 24
    data = {
        "id": "single-leg-rdl",
        "name": "Single-leg RDL",
        "joints": JOINTS,
        "bones": BONES,
        "head": "head",
        "headRadius": 90,
        "samples": [pose(i / (samples - 1)) for i in range(samples)],
        "timing": {"down": 2.2, "holdBottom": 0.5, "up": 1.8, "holdTop": 0.8},
        "props": [{"kind": "dumbbell", "joint": "wristL", "length": 160, "plate": 55}],
        "cues": ["Soft bend in the standing knee",
                 "Hips go back, not down",
                 "Back flat, head in line",
                 "Back leg and torso move together",
                 "Dumbbell stays close to your leg"],
    }
    out = pathlib.Path(__file__).resolve().parents[2] / "Animations" / "single-leg-rdl.json"
    out.write_text(json.dumps(data, separators=(",", ":")) + "\n")
    print(f"wrote {out} ({out.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
