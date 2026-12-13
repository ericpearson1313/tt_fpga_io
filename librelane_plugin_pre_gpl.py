import os
from librelane.steps import Step, OpenROADStep
from librelane.config import Variable

@Step.factory.register()
class PreGlobalPlacementHook(OpenROADStep):
    id = "Project.PreGlobalPlacementHook"
    name = "Pre-Global Placement Hook"

    config_vars = OpenROADStep.config_vars + [
        Variable(
            "PRE_GPL_TCL_SCRIPT",
            str,
            "Path to custom OpenROAD Tcl script run before Global Placement",
        ),
    ]

    def get_script_path(self):
        script = self.config["PRE_GPL_TCL_SCRIPT"]
        if isinstance(script, list):
            script = script[0]
        return os.path.abspath(str(script))
