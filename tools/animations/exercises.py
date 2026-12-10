#!/usr/bin/env python3
"""Generates the exercise animations in Animations/. Run from the repo root:  python3 tools/animations/exercises.py

Each exercise is a few key poses. Edit an angle, run this, and look at the result with
tools/animations/preview.py (or the form screen in the app). `single_leg_rdl.py` is the older stand-alone one.

Reminder for reading the poses: x is the figure's left, y is up, z is forward. down(30) is straight down swung
30 degrees forward; lean(30) is straight up leaning 30 degrees forward. In a pose, the legs are the thing that
usually need `ik`: give the foot a target on the floor and the knee works itself out.
"""
import math

from rig import *  # noqa: F401,F403  (the rig is the vocabulary here)

LEFT_X, RIGHT_X = 0.10, -0.10
FORWARD = (0, 0, 1)


def squat_poses(depth_y, depth_z, lean_deg, arms, stance=0.16):
    """Standing, then a squat to `depth` with the feet planted. Used by every squat."""
    ankleL, ankleR = (stance, 0.08, 0), (-stance, 0.08, 0)
    legs = lambda: dict(legL=("ik", ankleL, (0, 0.2, 1)), legR=("ik", ankleR, (0, 0.2, 1)))
    top = pose(pelvis=(0, 0.93, 0), **legs(), **arms(0))
    bottom = pose(pelvis=(0, depth_y, depth_z), spine=lean(lean_deg), head=lean(lean_deg * 0.7),
                  **legs(), **arms(1))
    return [top, bottom]


def reach_forward(_phase):
    return dict(armL=("d", down(90), down(90)), armR=("d", down(90), down(90)))


def goblet_hold(phase):
    pole = (0, -1, -0.2)
    return dict(armL=("body", (0.06, -0.12, 0.17), pole), armR=("body", (-0.06, -0.12, 0.17), pole))


def main():
    # -- Squat to depth (warm-up) --------------------------------------------------------------
    build("squat", "Squat to depth", squat_poses(0.48, -0.33, 38, reach_forward),
          ["Sit your hips back and down", "Knees track over your toes", "Chest up, back flat", "Heels stay down"],
          dict(down=2.0, holdBottom=0.5, up=1.6, holdTop=0.6), view=90)

    # -- Box squat: sit back to a box, tap, stand -------------------------------------------------
    build("box-squat", "Box squat", squat_poses(0.50, -0.38, 30, reach_forward),
          ["Sit back until you tap the box", "Keep your chest up", "Knees over your toes", "Drive through your heels"],
          dict(down=2.0, holdBottom=0.8, up=1.4, holdTop=0.6), view=90,
          props=[{"kind": "box", "at": [0, 200, -420], "size": [500, 400, 400]}])

    # -- Goblet squat: weight held at the chest --------------------------------------------------
    build("goblet-squat", "Goblet squat", squat_poses(0.50, -0.30, 25, goblet_hold),
          ["Hold the weight at your chest", "Elbows track inside your knees", "Chest tall", "Heels stay down"],
          dict(down=2.2, holdBottom=0.6, up=1.6, holdTop=0.6), view=90,
          props=[{"kind": "dumbbell", "joint": "wristL", "joint2": "wristR", "axis": "y", "length": 200, "plate": 60}])

    # -- Calf raise: heels up on the balls of the feet -------------------------------------------
    flat = (0, 0, 1)
    raised = (0, -0.444, 0.896)
    build("calf-raise", "Calf raise",
          [pose(footL=flat, footR=flat), pose(footL=raised, footR=raised)],
          ["Rise as high as you can", "Pause at the top", "Lower slowly", "Keep your knees straight but soft"],
          dict(down=1.2, holdBottom=0.8, up=1.8, holdTop=0.4), plant="toeL", view=90)

    # -- Wall sit: slide down a wall until the thighs are level, then hold ----------------------
    ankles = dict(legL=("ik", (0.12, 0.08, 0.43), (0, 1, 1)), legR=("ik", (-0.12, 0.08, 0.43), (0, 1, 1)))
    build("wall-sit", "Wall sit",
          [pose(pelvis=(0, 0.80, 0), **ankles), pose(pelvis=(0, 0.51, 0), **ankles)],
          ["Back flat against the wall", "Thighs level, knees over your ankles", "Press through your heels",
           "Breathe steadily while you hold"],
          dict(down=2.0, holdBottom=3.0, up=1.6, holdTop=0.8), ground=False, view=90,
          props=[{"kind": "box", "at": [0, 950, -150], "size": [1000, 1900, 40]}])

    # -- Reverse lunge: step back, lower straight down, press up (one side shown) ---------------------
    carry = dict(armL=("d", down(), down()), armR=("d", down(), down()))
    stand = pose(pelvis=(0, 0.93, 0), legR=("ik", (-0.10, 0.08, 0), (0, 0.2, 1)), legL=("ik", (0.10, 0.08, 0), (0, 0.2, 1)), **carry)
    lunge = pose(pelvis=(0, 0.52, -0.40), spine=lean(6), head=lean(4),
                 legR=("ik", (-0.10, 0.08, 0), (0, 1, 1)), legL=("ik", (0.10, 0.15, -1.0), (0, -1, -0.2)),
                 footL=(0, -0.78, 0.63), **carry)
    build("reverse-lunge", "Reverse lunge", [stand, lunge],
          ["Step back and lower straight down", "Front knee stays over the ankle", "Torso tall",
           "Press through the front heel to stand"],
          dict(down=2.0, holdBottom=0.4, up=1.6, holdTop=0.6), ground=False, view=90,
          props=[{"kind": "dumbbell", "joint": "wristL", "axis": "z", "length": 150, "plate": 50},
                 {"kind": "dumbbell", "joint": "wristR", "axis": "z", "length": 150, "plate": 50}])

    # -- Glute bridge: on your back, lift the hips ---------------------------------------------------
    neck = (0, 0.10, -0.50)
    def bridge(angle):
        a = rad(angle)
        pelvis = add(neck, (0, math.sin(a), math.cos(a)), TORSO)
        legs = dict(legL=("ik", (0.10, 0.06, 0.36), (0, 1, 0)), legR=("ik", (-0.10, 0.06, 0.36), (0, 1, 0)))
        return pose(pelvis=pelvis, spine=norm(sub(neck, pelvis)), head=(0, 0, -1),
                    armL=("d", (0, 0, 1), (0, 0, 1)), armR=("d", (0, 0, 1), (0, 0, 1)), **legs)
    build("glute-bridge", "Glute bridge", [bridge(0), bridge(38)],
          ["Squeeze your glutes at the top", "Ribs down, don't arch your back", "Knees stay in line with your hips",
           "Lower slowly"],
          dict(down=1.4, holdBottom=1.5, up=1.6, holdTop=0.6), ground=False, view=90, focus_y=0.35, extent=1.9)

    # -- Clamshell: on your side, feet together, open the top knee -----------------------------------
    side = dict(pelvis=(0, 0.12, 0), left=(0, 1, 0), spine=(0, 0, -1), head=(0, 0, -1),
                armL=("body", (0.0, -0.18, 0.12), (1, 0, 0)), armR=("body", (0.0, -0.18, 0.12), (-1, 0, 0)),
                legR=("d", (-0.707, 0, 0.707), (0.707, 0, 0.707)), footL=(0, 0, 1), footR=(0, 0, 1))
    rest = solve(pose(**side, legL=("d", (-0.707, 0, 0.707), (0.707, 0, 0.707))))
    closed = pose(**side, legL=("ik", rest["ankleL"], (-1, 0, 0)))
    open_ = pose(**side, legL=("ik", rest["ankleL"], (-1, 0.9, 0)))
    build("clamshell", "Clamshell", [closed, open_],
          ["Keep your feet together", "Open the top knee without rolling your hips back", "Hips stay stacked",
           "Lower slowly"],
          dict(down=1.4, holdBottom=0.5, up=1.4, holdTop=0.4), view=35, focus_y=0.3, extent=1.9)

    # -- Bird-dog: on hands and knees, reach the opposite arm and leg ----------------------------------
    spine = norm((0, 0.14, 1))
    quad = dict(pelvis=(0, 0.47, -0.25), spine=spine, head=norm((0, -0.3, 1)),
                armL=("d", down(), down()), armR=("d", down(), down()),
                legR=("d", down(), (0, 0, -1)), footL=(0, 0, -1), footR=(0, 0, -1))
    four = pose(**quad, legL=("d", down(), (0, 0, -1)))
    quad_reach = {**quad, "armR": ("d", norm((0, 0.05, 1)), norm((0, 0.05, 1))), "footL": (0, -1, 0)}
    reach = pose(**quad_reach, legL=("d", (0, 0, -1), (0, 0, -1)))
    build("bird-dog", "Bird-dog", [four, reach],
          ["Hips and shoulders stay square", "Reach long; don't lift higher than your back",
           "Move slowly and pause", "Keep your neck in line"],
          dict(down=1.8, holdBottom=1.5, up=1.8, holdTop=0.6), view=90, focus_y=0.45, extent=2.0)

    # -- Dead bug: on your back, lower the opposite arm and leg ---------------------------------------
    flat_back = dict(pelvis=(0, 0.10, 0), spine=(0, 0, -1), head=(0, 0, -1), footL="perp", footR="perp")
    table = pose(**flat_back, armL=("d", (0, 1, 0), (0, 1, 0)), armR=("d", (0, 1, 0), (0, 1, 0)),
                 legL=("d", (0, 1, 0), (0, 0, 1)), legR=("d", (0, 1, 0), (0, 0, 1)))
    stretch = pose(**flat_back, armL=("d", (0, 0, -1), (0, 0, -1)), armR=("d", (0, 1, 0), (0, 1, 0)),
                   legL=("d", (0, 1, 0), (0, 0, 1)), legR=("d", (0, 0.15, 1), (0, 0.15, 1)))
    build("dead-bug", "Dead bug", [table, stretch],
          ["Press your lower back gently into the floor", "Lower the opposite arm and leg together",
           "Move slowly", "Stop before your back arches"],
          dict(down=1.8, holdBottom=0.5, up=1.8, holdTop=0.4), view=65, focus_y=0.35, extent=2.0)

    # -- Biceps curls: dumbbells and barbell ----------------------------------------------------------
    hang = dict(armL=("d", down(5), down(5)), armR=("d", down(5), down(5)))
    curled = dict(armL=("d", down(5), norm((0, 0.9, 0.4))), armR=("d", down(5), norm((0, 0.9, 0.4))))
    curl_cues = ["Elbows stay at your sides", "Curl up without swinging", "Squeeze at the top", "Lower slowly"]
    curl_time = dict(down=1.4, holdBottom=0.4, up=2.0, holdTop=0.4)
    build("db-curl", "Dumbbell curl", [pose(**hang), pose(**curled)], curl_cues, curl_time, view=35,
          props=[{"kind": "dumbbell", "joint": "wristL", "axis": "x", "length": 140, "plate": 50},
                 {"kind": "dumbbell", "joint": "wristR", "axis": "x", "length": 140, "plate": 50}])
    build("barbell-curl", "Barbell curl", [pose(**hang), pose(**curled)], curl_cues, curl_time, view=35,
          props=[{"kind": "bar", "joint": "wristL", "joint2": "wristR", "length": 130, "plate": 70}])

    # -- Chin-up: hang from a bar, pull the chin over it ---------------------------------------------
    bar_y = 2.15
    def hanging(neck_y):
        pelvis = (0, neck_y - TORSO, 0)
        return pose(pelvis=pelvis,
                    armL=("ik", (0.22, bar_y, 0), (0, 0, 1)), armR=("ik", (-0.22, bar_y, 0), (0, 0, 1)),
                    legL=("d", down(), down(-30)), legR=("d", down(), down(-30)), footL="perp", footR="perp")
    build("chin-up", "Chin-up", [hanging(bar_y - 0.54), hanging(bar_y - 0.09)],
          ["Start from a full hang", "Pull your chest toward the bar", "Chin over the bar", "Lower with control"],
          dict(down=2.0, holdBottom=0.6, up=2.2, holdTop=0.6), ground=False, view=35, focus_y=1.3, extent=2.2,
          props=[{"kind": "bar", "at": [0, int(bar_y * 1000), 0], "length": 800, "plate": 25}])

    # -- Hip flexor stretch: half-kneeling, tuck the pelvis and shift forward ----------------------
    def half_kneel(pelvis_z):
        return pose(pelvis=(0, 0.47, pelvis_z), spine=lean(0),
                    legR=("ik", (-0.10, 0.08, 0), (0, 1, 1)), legL=("ik", (0.10, 0.04, -0.95), (0, -1, 0)),
                    footL=(0, 0, -1),
                    armL=("body", (0.22, -0.50, 0), (0, 0, -1)), armR=("body", (-0.22, -0.50, 0), (0, 0, -1)))
    build("hip-flexor-stretch", "Hip flexor stretch", [half_kneel(-0.45), half_kneel(-0.33)],
          ["Tuck your pelvis under, ribs down", "Shift forward until you feel the front of the hip",
           "Stay tall; don't arch your back", "Breathe and hold"],
          dict(down=2.5, holdBottom=2.5, up=2.0, holdTop=0.5), ground=False, view=90, extent=1.9, focus_y=0.7)


if __name__ == "__main__":
    main()
