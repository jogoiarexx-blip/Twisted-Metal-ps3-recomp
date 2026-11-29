# Twisted Metal (BCUS98106) — PPU boot harness.
#
# Wires the lifter output to ps3recomp's generic first-boot harness: load the
# EBOOT image -> register the lifted functions + HLE NID handlers -> dispatch
# the entry OPD -> run real game code until it hits an unlifted function, an
# unimplemented import or an lv2 syscall, each logged so the next thing to
# implement is obvious.
#
# Toolchain: clang-cl (the loader uses __builtin_bswap and weak symbols MSVC
# lacks; clang-cl keeps the MSVC ABI so it links the prebuilt runtime .lib).
#   cmake -S . -B build -G Ninja -DCMAKE_C_COMPILER=clang-cl -DCMAKE_CXX_COMPILER=clang-cl
#   cmake --build build
#   ./build/twistedmetal input/EBOOT.ELF
cmake_minimum_required(VERSION 3.20)
project(twistedmetal CXX C)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_C_STANDARD 17)

set(PS3RECOMP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../ps3recomp" CACHE PATH "ps3recomp repo root")
set(PS3RECOMP_RUNTIME_LIB "${PS3RECOMP_DIR}/build/ps3recomp_runtime.lib"
    CACHE FILEPATH "prebuilt runtime library")

# Lifted game code (8 chunks, ~295 MB) + the generated HLE NID table.
file(GLOB RECOMP_SOURCES "src/recomp/*.cpp")
file(GLOB GEN_SOURCES    "src/gen/*.cpp" "src/gen/*.c")
# Lifted SPU images, one directory per image, plus the workload registry that
# maps each guest image's fingerprint to its lifted entry point.
file(GLOB_RECURSE SPU_SOURCES "src/spu_gen/*.c")

add_executable(twistedmetal
    "${CMAKE_CURRENT_SOURCE_DIR}/src/boot_main.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/hle_extra.cpp"     # imports the runtime lacks
    "${CMAKE_CURRENT_SOURCE_DIR}/src/audio/spurs_attr_abi.cpp" # SDK-private SPURS import ABI
    "${CMAKE_CURRENT_SOURCE_DIR}/src/ppu/native_stores.cpp" # lifted-identical guest stores
    "${CMAKE_CURRENT_SOURCE_DIR}/src/tm_inflate.cpp"    # host DEFLATE for the SPU decompressor
    "${CMAKE_CURRENT_SOURCE_DIR}/src/vdec_mf.cpp"       # H.264 for cellVdec, on the Media Foundation MFT
    "${CMAKE_CURRENT_SOURCE_DIR}/src/vdec_hle.cpp"      # the cellVdec*Ex entry points the title actually calls
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_loader.cpp"        # vm + ELF loader + run
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_hle.cpp"           # NID -> handler dispatch
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_sysprx.cpp"        # boot-critical CRT
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_fs.cpp"            # cellFs VFS
    ${GEN_SOURCES}
    ${SPU_SOURCES}
    ${RECOMP_SOURCES}
)

file(GLOB LIB_INC_DIRS LIST_DIRECTORIES true "${PS3RECOMP_DIR}/libs/*")

target_include_directories(twistedmetal PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/src/compat"            # <dirent.h>/<unistd.h> Win shims
    "${CMAKE_CURRENT_SOURCE_DIR}/src/recomp"            # ppu_recomp.h
    "${PS3RECOMP_DIR}/runtime/ppu"
    "${PS3RECOMP_DIR}/runtime/spu"
    "${PS3RECOMP_DIR}/include"
    ${LIB_INC_DIRS}
)

target_link_libraries(twistedmetal PRIVATE "${PS3RECOMP_RUNTIME_LIB}")
if(WIN32)
    target_link_libraries(twistedmetal PRIVATE
        ws2_32 bcrypt xinput ole32 d3d12 dxgi dxguid d3dcompiler
        mfplat mfuuid)   # Media Foundation H.264 decoder (system component)
    # Every guest call is a host call, so recompiled call chains nest deeply.
    # Reserve 256 MB for the main thread; spawned threads get theirs in
    # sys_ppu_thread_create.
    target_link_options(twistedmetal PRIVATE /STACK:268435456 /MAP:twistedmetal.map /FORCE:MULTIPLE)
endif()

# One 20 MB PPU file at /O2 peaks near 1.1 GB (clang 23.1.5, about 65 s).
# Twelve of those at once on a 32 GB machine swap until the build looks hung.
# The pool keeps /O2 and caps how many of those compiles run together.
if(CMAKE_GENERATOR MATCHES "Ninja")
    set_property(GLOBAL PROPERTY JOB_POOLS tm_compile=3 tm_link=1)
    set_property(TARGET twistedmetal PROPERTY JOB_POOL_COMPILE tm_compile)
    set_property(TARGET twistedmetal PROPERTY JOB_POOL_LINK tm_link)
endif()

add_executable(native_stores_test
    "${CMAKE_CURRENT_SOURCE_DIR}/tests/ppu/native_stores_test.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/ppu/native_stores.cpp")
target_include_directories(native_stores_test PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/src/recomp")

add_executable(spurs_attr_abi_test
    "${CMAKE_CURRENT_SOURCE_DIR}/tests/audio/spurs_attr_abi_test.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/audio/spurs_attr_abi.cpp")
target_include_directories(spurs_attr_abi_test PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/src/recomp")
