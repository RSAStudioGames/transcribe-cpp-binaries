#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
upstream=https://github.com/handy-computer/transcribe.cpp.git
tag=${1:-$(git ls-remote --tags --refs "$upstream" 'v*' |
    sed -nE 's|^.*refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+)$|\1|p' |
    sort -V | tail -n 1)}
if [[ ! "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "No stable transcribe.cpp release tag found." >&2
    exit 1
fi
echo "Building transcribe.cpp $tag"
if [[ ! -d transcribe.cpp/.git ]]; then
    git clone --depth 1 --branch "$tag" "$upstream" transcribe.cpp
else
    if [[ -n "$(git -C transcribe.cpp status --porcelain --untracked-files=no)" ]]; then
        echo "Commit or stash local changes in transcribe.cpp before building." >&2
        exit 1
    fi
    git -C transcribe.cpp fetch --depth 1 "$upstream" tag "$tag"
    git -C transcribe.cpp checkout --detach "refs/tags/$tag"
fi
cd transcribe.cpp
# Match the noexcept declarations in glibc 2.44 without changing /opt.
if [[ "$(getconf GNU_LIBC_VERSION)" == "glibc 2.44" ]]; then
    mkdir -p ../compat
    cp -r /opt/cuda-12.9/include/{cuda_runtime.h,crt} ../compat/
    sed -i -E '/^extern .* (rsqrt|sinpi|cospi)f?\((float|double) x\);$/ s/;$/ noexcept;/' ../compat/crt/math_functions.h
    export NVCC_PREPEND_FLAGS="-I$(realpath ../compat)"
fi
export PATH=/opt/cuda-12.9/bin:$PATH CUDA_HOME=/opt/cuda-12.9 CUDACXX=/opt/cuda-12.9/bin/nvcc CUDAHOSTCXX=/usr/bin/g++-14 CC=/usr/bin/gcc-14 CXX=/usr/bin/g++-14 CMAKE_GENERATOR=Ninja
export TRANSCRIBE_WHEEL_LANE=cu12-sm61
cmake -B build-python -DTRANSCRIBE_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=61 -DSKBUILD=ON -DTRANSCRIBE_GGML_BACKEND_DL=ON -DTRANSCRIBE_X86_CONSERVATIVE=ON
cmake --build build-python --parallel "${BUILD_JOBS:-7}"
bash ../pack-wheel.sh "$tag"
