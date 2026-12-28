# python-wheels

Wheels we build ourselves, for packages whose maintainers do not publish one for our Python version yet. Unofficial: use the project's own wheel as soon as it exists.

| Package | Version | Python | Platforms | Until |
| --- | --- | --- | --- | --- |
| [onnxruntime](https://github.com/microsoft/onnxruntime) (CPU, no telemetry) | 1.32.0 | 3.15 | Linux x64 and arm64 (glibc 2.36+), macOS 14+ arm64 | [microsoft/onnxruntime#33271](https://github.com/microsoft/onnxruntime/issues/33271) |

The sources are not modified. The Linux arm64 wheel leaves out KleidiAI, which GCC 12 cannot compile. Each wheel contains its project's licence.

## Publish a version

1. Change `VERSION` and `COMMIT` in `onnxruntime/build.sh`, in a pull request. Its checks build and test the three wheels.
2. After the merge, run the `onnxruntime` workflow on `main` with `release` ticked.
3. Pin the checksums of the release's `SHA256SUMS` where the wheels are used. A published release is never replaced.
