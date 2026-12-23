# transcribe-cpp-binaries

transcribe.cpp in a Python wheel.
Build to support NVIDIA Pascal GPUs.

## Installation

```
git clone https://github.com/RSAStudioGames/transcribe-cpp-binaries
cd transcribe-cpp-binaries
bash build-wheel.sh && uv pip install "$(ls -v dist/*/*.whl | tail -1)"
```

## Usage

```python
import transcribe_cpp as tc

print(tc.native_provider())
print(tc.backend_available("cuda"))
```

See [transcribe.cpp](https://github.com/handy-computer/transcribe.cpp) for examples.
