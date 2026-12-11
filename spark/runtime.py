
import os
from pathlib import Path

import shutil
JULIA_COMPILER = shutil.which("julia")

ROOT = Path(__file__).parent
JULIA_DIR = ROOT / "julia"


class JuliaRuntime:
    def __init__(self):
        self.jl = None
        self.core = None

    def initialize(self):
        if self.jl is not None:
            return

        if not Path(JULIA_COMPILER).is_file():
            raise FileNotFoundError(
                f"Julia compiler not found: {JULIA_COMPILER}"
            )

        os.environ["PYTHON_JULIACALL_EXE"] = JULIA_COMPILER

        from juliacall import Main as jl

        jl.include(str(JULIA_DIR / "SparkCore.jl"))

        self.jl = jl
        self.core = jl.SparkCore

    def call(self, function, *args, **kwargs):
        self.initialize()

        target = self.jl

        for part in function.split("."):
            target = getattr(target, part)

        return target(*args, **kwargs)


runtime = JuliaRuntime()

