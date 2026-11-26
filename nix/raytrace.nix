# PARSEC's `pkgs/apps/raytrace` benchmark is MiniView's `rtview` binary.
# It is intentionally not packaged for static musl: the checked-in build has
# no supported headless compile configuration.
{
  benchmark = "raytrace";
  args = [ "bunny.obj" "-automove" "-nthreads" "1" "-frames" "1" "-res" "16" "16" ];
  inputArchive = "pkgs/apps/raytrace/inputs/input_simdev.tar";
  inputArchiveSha256 = "c814ad9f4f2742151e8fa4d9b0124eda5c46f7e26fd3e8b32137c26c3675217d";
  inputFiles = [ "bunny.obj" ];
  unsupported = "MiniView/rtview.cxx supports runtime glDisplay=false and a memory framebuffer, but src/CMakeLists.txt unconditionally finds X11/OpenGL/GLUT and links them into rtview; the source references GL/GLUT even in headless mode. No supported compile option excludes display code, so a static-musl headless derivation is not implemented.";
}
