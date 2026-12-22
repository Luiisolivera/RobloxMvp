"""Acompaña la pierna adelantada y la retrasada con paneles independientes."""
import sys
from pathlib import Path
from math import atan2
from mathutils import Vector, Quaternion
sys.path.insert(0,str(Path(__file__).resolve().parent))
import apply_motion_to_character as library

base_pose = library.map_pose_to_rig

def panel_pose(*args,**kwargs):
    rotations,pos,root = base_pose(*args,**kwargs)
    legs = [rotations["Thigh"+side] @ Vector((0,0,-1)) for side in [".L",".R"]]
    angles = [atan2(v.y,-v.z) for v in legs]
    rotations["Mantle"] = Quaternion((1,0,0),min(0,*angles)-.055)
    rotations["Mane"] = Quaternion((1,0,0),max(0,*angles)+.055)
    return rotations,pos,root

library.map_pose_to_rig = panel_pose
library.main()
