# Exercise animations

A small figure that performs an exercise and can be turned to any side. It exists so a person can see how a
move should look without the app shipping video, GIFs or 3D models.

## How it works

- **The data is tiny.** An exercise is a JSON file of poses: every joint's position in millimeters, about
  24 poses per movement. The single-leg RDL is about 6 KB.
- **The app draws it.** `Views/ExerciseFigureView.swift` projects the joints with a plain camera and draws
  bones, a head and any held prop in the app's colors. Sharp at any size, nothing cached.
- **It plays a loop** from `ExerciseAnimation.progress(at:)`: down, pause, up, pause. The two nearest poses
  are blended, so a motion with 24 poses still looks continuous.
- **You can turn it.** Drag the figure, or tap SIDE, ¾, FRONT or BACK. Left side is gold, right side clay,
  and a floor arrow shows which way it faces.
- **Reduce Motion** holds the bottom of the movement still instead of looping.

Where it shows: a play button next to the move's name, on moves that set `demo:` in `WeekPlan.swift`.

## The animations so far

Squat to depth, box squat, goblet squat, calf raise, wall sit, reverse lunge, single-leg RDL, glute bridge,
clamshell, bird-dog, dead bug, dumbbell curl, barbell curl, chin-up and hip flexor stretch. The play button
shows on every move that sets `demo:` in `WeekPlan.swift`; warm-up moves such as Squat to depth appear in
several buckets.

## Adding or changing an exercise

The shared rig is `tools/animations/rig.py`; the exercises are in `tools/animations/exercises.py`. (The
single-leg RDL is the older stand-alone `single_leg_rdl.py`.)

1. Describe the exercise as a few **key poses**: where the pelvis is, which way the spine points, and each
   limb. A limb is either two directions (`("d", upper, lower)`), or a hand or foot **target** with a
   direction for the elbow or knee to bend toward (`("ik", target, pole)`). Anything given a target stays
   planted, which is what keeps feet on the floor in a squat and hands on the bar in a chin-up.
2. `build(...)` blends the poses, solves every sample, and writes `Animations/<id>.json`. Bone lengths are
   constant by construction.
3. Run `python3 tools/animations/exercises.py`, then look at it with
   `python3 tools/animations/preview.py <out-prefix> [id ...]`, which draws start, end and three-quarter views
   of each exercise to a PNG without opening the app.
4. Give the move `demo: "<id>"` in `WeekPlan.swift`.
5. Run the unit tests. `AllAnimationsTests` runs over every animation the plan uses: bones keep their length,
   nothing goes below the floor, names resolve, the file is small, there are cues and a loop, and no file is
   left unused.
6. For the real renderer, run the form-screen UI tests; they attach a screenshot per move.
   `TEST_RUNNER_HOLD=40` on `testSeeTheFormShowsTheFigureAndItsCues` keeps one playing on a visible simulator.

Props: `dumbbell` (at a joint or between two, along x, y or z), `bar` (between two joints, or fixed
overhead), and `box` (a wireframe bench, step or wall). Each exercise can set `view` (the angle it first
appears from), `focusY` and `extent` (framing; floor exercises zoom in).

The format is described in `ExerciseAnimation.swift`.

## Caveats

- **It is an illustration, not a form guide.** The poses are authored from angles, not captured from a
  person, and the screen says so. Check each new exercise against a physical therapist's or trainer's
  guidance before relying on it.
- One figure rig is shared by every exercise for now. Machines and benches will need props.
