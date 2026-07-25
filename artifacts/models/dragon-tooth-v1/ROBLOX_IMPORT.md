# Roblox Studio import gate

Import only into `artifacts/TriFront-最新试玩版.rbxlx`, not an AutoRecovery file.

1. Keep `dragon-tooth-v1.fbx` and `dragon-tooth-v1-albedo.png` in this folder.
2. In Studio, use the 3D Importer and select `dragon-tooth-v1.fbx`.
3. Confirm the preview shows the orange-yellow hazard bars and dark backing panels.
4. Import it as one static mesh with the bottom-center pivot.
5. Use `Box` or `Hull` collision; do not use precise collision for this prop.
6. Record the resulting Mesh ID and texture/SurfaceAppearance ID before changing Luau.
7. Replace only the four fallback layout objects named `LeftHedgehogBeamA/B` and
   `RightHedgehogBeamA/B`, then run one Studio collision and visual pass.

Do not publish or overwrite the protected root `TriFront.rbxlx` during this gate.
