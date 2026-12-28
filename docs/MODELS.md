# Model contract
All GLB, metres, Y up, -Z forward (in Godot), textures embedded or in assets/textures (1024 max, 2048 only for terrain).
## Soldier
Feet at origin, 1.8 m tall, under 2500 triangles, ONE mesh with one or two surfaces, one skeleton, no animations (animation is procedural in code). Bones, exactly: Hips Spine Chest Neck Head UpperArm.L LowerArm.L Hand.L UpperArm.R LowerArm.R Hand.R UpperLeg.L LowerLeg.L Foot.L UpperLeg.R LowerLeg.R Foot.R. L is the soldier's own left (-X in Godot when facing -Z).
Joint positions in rest pose (Godot space): Hips (0,.95,0) Spine (0,1.08,0) Chest (0,1.25,0) Neck (0,1.5,0) Head (0,1.58,0) with head top 1.8; UpperArm.R (.19,1.44,0) LowerArm.R (.34,1.21,0) Hand.R (.49,.99,0) hand tip (.55,.90,0); UpperLeg.R (.1,.92,0) LowerLeg.R (.11,.5,-.01) Foot.R (.11,.09,.02) toe (.11,.03,-.15). Left side mirrored in X. (Godot may import bone names with a dot as an underscore; code accepts both.)
Skin weights: limbs may be cut off by scaling a bone to zero, so limb vertices are weighted only to their own limb chain, blending only across elbow and knee.
## Gibs
assets/gibs/{us|de}_{arm|forearm|leg|shin|head|helmet}.glb, origin at the cut, raw red flesh cap with bone on the cut end. Plus assets/gibs/{chunk1,chunk2,chunk3}.glb.
## Weapon
Origin at the right-hand pistol grip, barrel along -Z, up +Y, true size, under 1200 triangles. Empty nodes: Muzzle, LeftHand, Sight (eye point behind the rear sight, on the sight line), Mag. A separate mesh node named MagMesh if it has a box magazine, BoltMesh if it has a bolt.
