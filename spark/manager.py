
from .bridge import JuliaBridge


class JuliaEffect:
    def __init__(self, manager, effect_id, name, screen, kwargs):
        self.manager = manager
        self.id = effect_id
        self.name = name
        self.screen = screen
        self.kwargs = kwargs
        self.enabled = True

    def set(self, **kwargs):
        self.kwargs.update(kwargs)

    def enable(self):
        self.enabled = True

    def disable(self):
        self.enabled = False

    def remove(self):
        self.manager.remove(self.id)

    def update(self, dt):
        if not self.enabled:
            return

        self.manager.bridge.call_spark(
            self.name,
            self.id,
            self.screen,
            dt,
            **self.kwargs
        )


class JuliaManager:
    def __init__(self):
        self.bridge = JuliaBridge()
        self.initialized = False

        self.julias = {}
        self._next_id = 0
        self._last_id = None
        self._temp_id = 0

    @property
    def genid(self):
        return self._last_id

    def initialize(self):
        if self.initialized:
            return

        self.bridge.initialize()
        self.bridge.load_sparks()
        self.initialized = True

    def box(self, name, screen, **kwargs):
        self._next_id += 1
        effect_id = self._next_id
        self._last_id = effect_id

        return JuliaEffect(
            self,
            effect_id,
            name,
            screen,
            kwargs
        )

    def remove(self, effect_id):
        effect = self.julias.pop(effect_id, None)

        if effect is not None and self.initialized:
            self.bridge.remove_instance(effect_id)

    def clear(self):
        for effect_id in list(self.julias.keys()):
            self.remove(effect_id)

    def update(self, dt):
        if not self.julias:
            return

        self.initialize()

        for effect in list(self.julias.values()):
            effect.update(dt)

    def nextdraw(self, screen, dt):
        for effect in self.julias.values():
            effect.screen = screen

        self.update(dt)

    def runonce(self, name, screen, dt=0, **kwargs):
        self.initialize()
        self._temp_id -= 1
        temp_id = self._temp_id
        try:
            self.bridge.call_spark(name, temp_id, screen, dt, **kwargs)
        finally:
            self.bridge.remove_instance(temp_id)
