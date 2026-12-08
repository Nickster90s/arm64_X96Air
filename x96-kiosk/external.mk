# Fewer parallel jobs for the big C++ packages.
#
# BR2_JLEVEL (defconfig) sets the job count for everything. A few packages
# compile C++ units that take up to ~3 GB of RAM each; at BR2_JLEVEL they
# would push a 16 GB machine into swap or the OOM killer. Buildroot's cmake
# infrastructure passes -j$(PARALLEL_JOBS) to `cmake --build`; options after
# `--` go to the native tool (ninja or make), which uses the last -j given.
X96_HEAVY_JOBS = 4

# ninja backend: BUILD_OPTS is empty, add `-- -jN` ourselves
WPEWEBKIT_BUILD_OPTS += -- -j$(X96_HEAVY_JOBS)
# make backend: BUILD_OPTS is already `-- $(<PKG>_MAKE_OPTS)`
HOST_LLVM_MAKE_OPTS += -j$(X96_HEAVY_JOBS)
HOST_CLANG_MAKE_OPTS += -j$(X96_HEAVY_JOBS)
