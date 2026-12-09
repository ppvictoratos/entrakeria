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

## Adding an exercise

1. Copy `tools/animations/single_leg_rdl.py` and describe the movement with a few angles. The script builds
   every joint from them with forward kinematics, so each bone keeps a constant length.
2. Run it from the repo root. It writes `Animations/<id>.json`.
3. Give the move `demo: "<id>"` in `WeekPlan.swift`.
4. Run the unit tests. `ExerciseAnimationTests` checks that bones keep their length, nothing goes below the
   floor, the standing foot stays planted, and the file stays small.
5. Look at it. `testSeeTheFormShowsTheFigureAndItsCues` captures a screenshot of every part of the loop;
   `TEST_RUNNER_HOLD=40` keeps it playing on a visible simulator so you can watch.

The file format is in `ExerciseAnimation.swift`: `joints`, `bones`, `head`, `samples`, `timing`, `props`,
`cues`.

## Caveats

- **It is an illustration, not a form guide.** The poses are authored from angles, not captured from a
  person, and the screen says so. Check each new exercise against a physical therapist's or trainer's
  guidance before relying on it.
- One figure rig is shared by every exercise for now. Machines and benches will need props.
