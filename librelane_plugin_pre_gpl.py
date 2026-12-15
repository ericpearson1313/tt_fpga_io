import os
from librelane.steps import Step
from librelane.steps.odb import OdbpyStep
from librelane.flows import Flow

HERE = os.path.dirname(os.path.abspath(__file__))

@Step.factory.register()
class PreGlobalPlacementHook(OdbpyStep):
    id = "Project.PreGlobalPlacementHook"
    name = "Pre-Global Placement Hook"

    def get_script_path(self):
        return os.path.join(HERE, "src", "pre_gpl.py")

@Step.factory.register()
class PostGlobalPlacementHook(OdbpyStep):
    id = "Project.PostGlobalPlacementHook"
    name = "Post-Global Placement Hook"

    def get_script_path(self):
        return os.path.join(HERE, "src", "post_gpl.py")

# Automatically inject hooks before and after OpenROAD.GlobalPlacement in Classic flow
classic_cls = Flow.factory.get("Classic")
if classic_cls is not None:
    new_steps = []
    for step_cls in classic_cls.Steps:
        if getattr(step_cls, "id", "") == "OpenROAD.GlobalPlacement":
            new_steps.append(PreGlobalPlacementHook)
            new_steps.append(step_cls)
            new_steps.append(PostGlobalPlacementHook)
        else:
            new_steps.append(step_cls)
    classic_cls.Steps = new_steps

