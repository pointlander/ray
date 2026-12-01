# Ray

A sphere scene and trees, ray traced in [Bend](https://bend-lang.com) and served as a live page.

The picture is a square. Every pixel, shadow, and reflection walks a binary tree of spheres. Between frames an 8 by 8 wind field blows across one tree, and each branch bends as a beam. The other six trees are rotated copies of that pose.

## Run

Use Bend 2:

```
~/.bend/bin/bend main.bend [side]
```

`side` is the width and height in pixels, a power of two from 1 to 4096. The default is 128. Then open http://127.0.0.1:8080/.

## Scene

Five spheres stand on grass. The trunks and branches are conical frustums with bark. Each leaf sits on its own stem. Leaves are flat, veined, and translucent. `scene.png` is a still from an earlier frame.

## Controls

The camera is a player standing on the ground.

- The mouse looks around.
- The left and right arrows turn.
- The up and down arrows walk forward and back.
- A click or a held button walks the way you look.
- Space jumps.
- A quiet piano loop plays under the scene.

The player is a capsule and slides off the spheres and the trees.
