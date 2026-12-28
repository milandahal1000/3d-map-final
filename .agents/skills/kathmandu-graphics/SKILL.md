---
name: kathmandu-graphics
description: Use when improving visuals of the 3D Kathmandu map in Godot.
---
# Rules
- Keep gameplay and controls working.
- Do one improvement per task: lighting, materials, buildings,
  props and traffic, then optimisation.
- Buildings: modular parts, 2-5 floors, varied colours, brick,
  wooden windows, balconies, shopfronts, tiled roofs, wires.
- Use free CC0 assets (Poly Haven, ambientCG, Kenney) and record
  their sources. Don't copy assets from other games.
- List any model you can't make well so it can be sourced.
- Show before/after screenshots and report FPS.

# Godot (assumes Godot 4)
- Check the version and renderer first. Prefer Forward+ on
  desktop; ask before changing it.
- WorldEnvironment: sky, AgX or Filmic tonemap, SSAO,
  very low glow and fog.
- DirectionalLight3D: warm low sun, shadows on.
- Try SDFGI; keep it only if FPS holds.
- StandardMaterial3D with albedo, normal and roughness maps;
  triplanar for roads, ground and walls.
- Decals for cracks, stains and posters.
- MultiMeshInstance3D for repeated props.
- Mesh LOD, visibility ranges and OccluderInstance3D.
