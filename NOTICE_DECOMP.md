# Notice on the Castlevania decompilation
The sotn-decomp project (AGPL-3.0) was consulted only at search-result level for general understanding of how
the original game structures player physics. No code, assets, audio, names or data tables were copied.
All gameplay code in this repo is original. Jump/hit tuning here (lower rise gravity, apex hang, delayed hit
frames, air control) is based on generic platformer feel, not adapted decomp logic.

## Reference read (ideas only, nothing copied)
- frameadvance.net "Jump" mechanics page (summary of sotn-decomp measurements): SotN uses one fixed take-off
  speed (~4.875 px/frame at native res), no run-dependent take-off, and a variable-height cut. Our jump keeps a single
  take-off speed and a release-cut, with our own numbers scaled for a 960x540 canvas.
- No code from Xeeynamo/sotn-decomp (AGPL-3.0-or-later) is included. No permissive-licence code is included either so far.
