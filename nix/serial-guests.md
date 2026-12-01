# Reproducible PARSEC serial guests

The static musl builds retain upstream benchmark computation and assertions.
The manifests record the launch arguments, real inputs and created files.

## Facesim

The official PARSEC 3.0 simulation input archive is fetched with a fixed SHA-256
from the Ciro Santilli release mirror or Zenodo record 21314344. Both downloads
were independently verified as
`378b3653d8597cad29476b20ff520bdb25b8e90269a3f044e262ff660899fed2`.
The same checksum is published in
[setup.sh](https://github.com/dupeiran001/cxl-shm-bench/blob/de554b11bdc692bdd7da97e726b415368c48a304/parsec/setup.sh).
The nested `input_simsmall.tar` is additionally checked against
`a1700a08a043ae6e94f02e5f159b8f999051809bc42830fc6614d94b3a75d9bb`.
There is no facesim simdev corpus in that archive. The guest uses simsmall,
including all 87 original input files, and runs its original one-frame simulation.

The existing serial build correction to the 2x2 diagonal-matrix inner product
removes references to nonexistent x33 members. Outputs are placed in cwd rather
than `Storytelling/output`. LOG_ENTRY elapsed times are fixed to zero so stdout
and `log.txt` are reproducible. Simulation times and numerical outputs are unchanged.
All 17 created files are declared outputs, including geometry and particle data.

## Raytrace

The headless derivation compiles the original RTTL, LRT and rtview sources directly,
without the legacy CMake display dependency discovery. PARSEC_HEADLESS excludes
GL/GLUT callbacks and display framebuffers, rejects `-display`, and uses the
original memory framebuffer and finite `-frames` render loop. It does not replace
the renderer or its bunny input. `-nthreads 1` follows the upstream serial path.

AArch64 SSE2 intrinsics use a fixed-output fetch of DLTcollab/sse2neon at the revision
recorded in `raytrace.nix`. Its precise division, square-root and min/max modes are
enabled. AArch64 atomic add uses the compiler's sequentially consistent builtin.
The Windows name aliases are restricted to Windows and obsolete abs overloads
are removed for modern GCC compatibility.

The upstream RTBox3a area/volume implementation incorrectly casts a pair of
16-byte vectors to a box whose aligned scalar vectors occupy 64 bytes each.
The existing coordinate-wise calculation, previously used only with emulated SSE,
is used on both ISAs instead. The voxel-area assertion remains enabled.
Diagnostic object addresses and wall-clock build timings are omitted in the
headless build. Geometry statistics and the render loop remain intact.

## Vips and ferret

Vips image-history timestamps are fixed to Unix epoch, with the harness's `TZ=UTC`.
The command history and image computation are preserved.

Ferret's serial guest omits only the QUERY TIME diagnostic. Query files are visited
in `scandir`/`alphasort` order, rather than filesystem-dependent `readdir` order.
Image extraction, search and ranked results are unchanged. Fixing the timing line
alone was insufficient: repeated native runs produced identical per-query results
in different line orders.

LSH negative hash bins explicitly convert through signed int32 before uint32,
with a range assertion. The upstream float-to-unsigned conversion is undefined
for negative bins and yields different results on AArch64 and x86-64. The patch
preserves the intended modulo-2^32 hash without changing the search algorithm.

## x264

The CLI final summary retains encoded frame count and content bitrate but omits
wall-clock fps. The declared `--quiet` arguments also suppress timed progress
updates. Encoding, frame rate metadata and the output bitstream are unchanged.

## Swaptions

The guest uses 64 trials, rounding simdev's 50 up to a multiple of `BLOCK_SIZE=16`.
The original loop always processes whole batches but divides its accumulated
statistics by the requested count. At 50 it accumulates 64 trials and can take
sqrt of a negative variance, printing ISA-dependent NaN signs. At 64 it reports
real standard errors without any numerical or output-format patch. The manifest
retains the original upstream argument string separately.
