#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/transcribe.cpp"
out="$(realpath ..)"
tag=${1:-$(git describe --tags --exact-match --match 'v[0-9]*')}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
commit=$(git rev-parse HEAD)
test "$commit" = "$(git rev-parse "refs/tags/$tag^{commit}")"
release=${tag#v}
dest="$out/dist/$tag"
mkdir -p "$out/wheel-stage" "$dest"
stage=$(mktemp -d "$out/wheel-stage/build.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
pkg=transcribe_cpp_native_cc61
version=$release+cu129.sm61
info="$stage/$pkg-$version.dist-info"
mkdir -p "$info/licenses" "$stage/$pkg"
cmake --install build-python --component wheel --prefix "$stage/$pkg" --strip
# Preserve the CUDA runtime preload hook. Give this provider its own identity
# so the loader can tell it apart from the upstream SM 75+ wheel.
{
  echo '"""CUDA 12.9 SM 61 and CPU provider for transcribe-cpp on Linux x86_64."""'
  sed -n '/^from __future__/,$p' bindings/python-native-cu12/transcribe_cpp_native_cu12/__init__.py |
    sed 's/transcribe-cpp-native-cu12/transcribe-cpp-native-cc61/g'
} > "$stage/$pkg/__init__.py"
cp bindings/python-native-cu12/LICENSE* "$info/licenses/"
cat > "$info/METADATA" <<EOF
Metadata-Version: 2.4
Name: transcribe-cpp-native-cc61
Version: $version
Summary: Local CUDA 12.9 build of transcribe.cpp $tag for NVIDIA SM 61 on Linux x86_64
License-Expression: MIT
License-File: LICENSE
License-File: LICENSE-ggml
License-File: LICENSE-miniz
License-File: LICENSE-silero_vad
Requires-Python: >=3.9
Requires-Dist: transcribe-cpp==$release.*
Requires-Dist: nvidia-cuda-runtime-cu12>=12.8,<13
Requires-Dist: nvidia-cublas-cu12>=12.8,<13
Project-URL: Upstream, https://github.com/handy-computer/transcribe.cpp/tree/$tag

Install this wheel on Linux x86_64 for the GTX 1080 Ti (compute capability 6.1).
The Python import is transcribe_cpp. This build provides CUDA and CPU.
It uses the system NVIDIA driver and the CUDA runtime packages listed above.
No compiler, CLI, model weights or system CUDA toolkit is included.
Source commit $commit.
EOF
cat > "$info/WHEEL" <<'EOF'
Wheel-Version: 1.0
Generator: wheel
Root-Is-Purelib: false
Tag: py3-none-linux_x86_64
EOF
printf '[transcribe_cpp.native]\ncc61 = %s:descriptor\n' "$pkg" > "$info/entry_points.txt"
uv run --no-cache --no-project --offline --python /usr/bin/python python -B -m wheel pack "$stage" --dest-dir "$dest"
cd "$dest"
sha256sum "$pkg-$version-py3-none-linux_x86_64.whl" > SHA256SUMS
sha256sum --check SHA256SUMS
