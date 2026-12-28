#!/usr/bin/env bash
# Build the onnxruntime CPU wheel for CPython 3.15, for the host's platform.
#
# Linux builds run in a Debian bookworm container, so the wheel needs glibc 2.36 at most.
# macOS builds run on the host, with the python3.15 on PATH.
#
# Usage: onnxruntime/build.sh <out-dir>
set -euo pipefail

VERSION=1.32.0
COMMIT=fab30a46491a40f5e4c968b80e8a59acbbb91b53
IMAGE=python:3.15-bookworm@sha256:24821a1f4b9c4e486aa3f4229dee2c509587aa71e52141ed8bb7aca96f83ab14
MACOS_TARGET=14.0

build() {
    local python=$1 jobs=$2 out_dir=$3 work platform_args=()
    shift 3
    # GCC 12 crashes on KleidiAI, which only speeds up quantised models and SME processors.
    [ "$(uname -s)-$(uname -m)" = Linux-aarch64 ] && platform_args+=(--no_kleidiai)
    work=$(mktemp -d)
    "$python" -m venv "$work/venv"
    # shellcheck disable=SC1091
    . "$work/venv/bin/activate"
    pip install -q cmake==3.31.10 ninja==1.13.0 numpy==2.5.5 packaging==25.0 setuptools==80.9.0 wheel==0.45.1
    git clone -q --depth 1 --branch "v$VERSION" https://github.com/microsoft/onnxruntime.git "$work/src"
    cd "$work/src"
    [ "$(git rev-parse HEAD)" = "$COMMIT" ] || { echo "tag v$VERSION moved" >&2; exit 1; }
    python tools/ci_build/build.py --build_dir "$work/build" --config Release --build_wheel \
        --skip_tests --skip_submodule_sync --parallel "$jobs" --cmake_generator Ninja \
        --no_telemetry --compile_no_warning_as_error ${platform_args[@]+"${platform_args[@]}"} \
        --cmake_extra_defines onnxruntime_BUILD_UNIT_TESTS=OFF "$@"
    capi=$work/build/Release/onnxruntime/capi
    cp "$work"/build/Release/dist/*.whl "$out_dir/"
}

if [ "${1:-}" = --in-container ]; then
    build python "$BUILD_JOBS" /out \
        CMAKE_SHARED_LINKER_FLAGS=-Wl,-z,noexecstack CMAKE_MODULE_LINKER_FLAGS=-Wl,-z,noexecstack
    # glibc 2.41 refuses to load a library that asks for an executable stack.
    if find "$capi" -name '*.so*' -type f -exec readelf -lW {} + | grep GNU_STACK | grep RWE; then
        echo "a library asks for an executable stack" >&2
        rm -f /out/onnxruntime-"$VERSION"-*.whl
        exit 1
    fi
    exit 0
fi

script=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
mkdir -p "${1:?usage: $0 <out-dir>}"
out_dir=$(cd "$1" && pwd)

if [ "$(uname -s)" = Darwin ]; then
    export MACOSX_DEPLOYMENT_TARGET=$MACOS_TARGET
    _PYTHON_HOST_PLATFORM=macosx-$MACOS_TARGET-$(uname -m)
    export _PYTHON_HOST_PLATFORM
    (build python3.15 "${JOBS:-$(sysctl -n hw.ncpu)}" "$out_dir" "CMAKE_OSX_DEPLOYMENT_TARGET=$MACOS_TARGET")
else
    docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp/home -e BUILD_JOBS="${JOBS:-$(nproc)}" \
        -v "$script:/build.sh:ro" -v "$out_dir:/out" "$IMAGE" bash /build.sh --in-container
fi
