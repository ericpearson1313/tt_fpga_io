import os
from librelane.steps import Step
from librelane.steps.odb import OdbpyStep
from librelane.flows import Flow

@Step.factory.register()
class PreGlobalPlacementHook(OdbpyStep):
    id = "Project.PreGlobalPlacementHook"
    name = "Pre-Global Placement Hook"

    def get_script_path(self):
        return os.path.join(
            os.path.dirname(os.path.abspath(__file__)),
            "src",
            "pre_gpl.py",
        )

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

