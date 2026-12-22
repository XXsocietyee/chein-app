# three.js r128 (bundled for City Orienteering)

`three.min.js` is the unmodified `build/three.min.js` of the npm package `three@0.128.0`
(https://registry.npmjs.org/three/-/three-0.128.0.tgz), byte-identical to
`https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js`, which `proto/games/world/index.html` loads.

- size: 603445 bytes
- sha256: 9274bbcec8d96168626c732b5d31c775aa8cfb7eaa0599bec0c175908a2c1ce2

The app injects it into the world page at document start (L19GameGuard), because the game's web view blocks every
network load. `LICENSE` is the package's MIT licence.
