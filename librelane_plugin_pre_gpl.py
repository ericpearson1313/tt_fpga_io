import os
from typing import List
from librelane.steps import Step, OpenROADStep
from librelane.flows import Flow
from librelane.config import Variable
from librelane.state import DesignFormat

@Step.factory.register()
class PreGlobalPlacementHook(OpenROADStep):
    id = "Project.PreGlobalPlacementHook"
    name = "Pre-Global Placement Hook"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB]

    config_vars = OpenROADStep.config_vars + [
        Variable(
            "PRE_GPL_TCL_SCRIPT",
            List[str],
            "Path to custom OpenROAD Tcl script run before Global Placement",
        ),
    ]

    def get_script_path(self):
        script = self.config["PRE_GPL_TCL_SCRIPT"]
        if isinstance(script, list):
            script = script[0]
        return os.path.abspath(str(script))

    def prepare_env(self, env, state):
        env = super().prepare_env(env, state)
        env["CURRENT_ODB"] = str(state[DesignFormat.ODB])
        env["SAVE_ODB"] = os.path.join(self.step_dir, f"{self.config['DESIGN_NAME']}.odb")
        return env

# Automatically inject PreGlobalPlacementHook right before OpenROAD.GlobalPlacement
# in the Classic flow without requiring "meta": {"version": 2} in config.json
classic_cls = Flow.factory.get("Classic")
if classic_cls is not None:
    new_steps = []
    for step_cls in classic_cls.Steps:
        if getattr(step_cls, "id", "") == "OpenROAD.GlobalPlacement":
            new_steps.append(PreGlobalPlacementHook)
        new_steps.append(step_cls)
    classic_cls.Steps = new_steps

