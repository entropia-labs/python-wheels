"""Run the sigmoid model that onnxruntime ships, to prove that the wheel loads and computes."""

import math

import numpy as np
import onnxruntime as ort
from onnxruntime.datasets import get_example

session = ort.InferenceSession(get_example("sigmoid.onnx"), providers=["CPUExecutionProvider"])
source = session.get_inputs()[0]
values = np.full(source.shape, 0.5, dtype=np.float32)
(result,) = session.run(None, {source.name: values})
assert np.allclose(result, 1 / (1 + math.exp(-0.5)), atol=1e-6), result
print("onnxruntime", ort.__version__, "works")
