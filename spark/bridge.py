
import pygame

from .runtime import runtime, JULIA_DIR


class JuliaBridge:

    def initialize(self):
        runtime.initialize()

    def load_sparks(self):
        runtime.initialize()
        runtime.core.load_sparks(str(JULIA_DIR / "sparks"))

    def call(self, function, *args, **kwargs):
        return runtime.call(function, *args, **kwargs)

    def call_spark(self, name, instance_id, screen, dt=0, **kwargs):
        runtime.initialize()

        pixels = pygame.surfarray.array3d(screen)

        runtime.core.call_spark(
            name,
            int(instance_id),
            pixels,
            float(dt),
            **kwargs
        )

        pygame.surfarray.blit_array(screen, pixels)

    def remove_instance(self, instance_id):
        runtime.core.remove_instance(int(instance_id))

