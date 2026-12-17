# Modular material system

## Goal

Build one reusable material pipeline for terrain, fluids, particles, entities, and item rendering. Material assets should be replaceable by filename without rewriting the rendering algorithms.

The first material experiments are sand and snow. This document describes the intended architecture; it does not claim that the current prototype already renders these effects.

## Asset layout

Place shader-pack-owned PNG maps under `shaders/textures/materials/<material>/`.

Example:

```text
shaders/
  textures/
    materials/
      sand/
        albedo.png
        normal.png
        roughness.png
        height.png
        ao.png
      snow/
        albedo.png
        normal.png
        roughness.png
        height.png
        ao.png
```

Use PNG for Iris custom texture assets. Keep each map's dimensions aligned within a material set. Use documented channel conventions and consistent height-map direction/range. Do not silently mix height ranges or normal-map conventions between materials.

## Map roles

- **Albedo:** base colour; colour data, not lighting baked into the image.
- **Normal:** tangent-space fine surface orientation.
- **Roughness:** micro-surface roughness; may be packed into a documented channel when appropriate.
- **Height:** scalar surface relief used by parallax and, where geometry permits, displacement.
- **AO:** optional small-scale occlusion; avoid baking large scene shadows into it.

Metallic is optional for the first sand/snow materials. Snow and sand are non-metallic.

## Texture binding

Iris supports shader-pack textures through `shaders.properties`. Its Iris-exclusive `customTexture.<sampler> = <path>` directive creates a named sampler without replacing the normal terrain atlas sampler. Paths are relative to the `shaders/` directory.

When real assets are added, declare each sampler explicitly and use matching `uniform sampler2D` declarations in the relevant shader programs. Do not add active bindings to files that do not exist yet: a missing texture should not be hidden behind an assumed fallback.

Iris also exposes resource-pack PBR atlases through the `normals` and `specular` samplers. Those atlas maps follow the resource-pack naming and channel standards; they are distinct from this pack's standalone custom material maps.

## Rendering layers

1. **Material lookup:** identify the rendered material and select its map set and parameters.
2. **Surface shading:** sample albedo, normal, roughness, optional AO, and lighting.
3. **Parallax:** use the height map to shift texture lookup based on view direction. POM changes the apparent surface, not the mesh silhouette or depth buffer by itself.
4. **Geometry displacement:** modify existing vertices only where the target pass exposes suitable positions, material identity, and enough mesh density. This changes silhouettes but cannot create arbitrary detail from a sparse quad.
5. **Pass consistency:** camera, shadow, depth, and relevant translucent passes must agree about any geometric offset to avoid detached shadows, incorrect depth, and visible seams.

## Rendering targets

- **Terrain:** first target for sand and snow material experiments.
- **Particles:** separate particle programs and particle geometry. PBR-style lighting can be useful on particle quads; POM is only worthwhile when the particle surface and UVs provide a meaningful view-dependent depth effect.
- **Entities and items:** separate programs and attribute availability must be checked before sharing material code.
- **Water:** specialized translucent/refraction/reflection path; do not treat it as an ordinary opaque PBR material.

A shared material definition does not mean every rendering pass can use identical shader code. Each target needs a small adapter that supplies its UVs, material identity, tangent basis, and lighting context.

## Compatibility gate

The repository's existing terrain shaders are an early compatibility-profile prototype. Minecraft 26.4 changed terrain vertex data handling, so do not build displacement on assumptions from the old `gl_Vertex` path. First establish a minimal pack that loads in the exact target Minecraft + Iris + Vulkan setup, then inspect the current Iris terrain interface and validate material identity and vertex attributes.

Keep advanced paths optional. Do not require vendor-specific Vulkan extensions or assume that Vulkan automatically exposes hardware ray tracing to shader packs.

## First implementation sequence

- [ ] Validate the current pack and terrain interface on the target 26.4/Iris/Vulkan setup.
- [ ] Add one sand texture set and bind its maps as named custom textures.
- [ ] Implement and validate basic material sampling before POM.
- [ ] Add POM as an optional terrain feature.
- [ ] Test a controlled geometry-displacement prototype only after the vertex path and shadow pass are understood.
- [ ] Repeat the material workflow for snow.
- [ ] Add particle-specific adapters after terrain materials are stable.

## Validation checklist

For every material/pass combination, record shader compile status, correct texture binding, UV orientation, normal orientation, transparency behaviour, shadow agreement, visual seams, and frame-time cost. CI syntax checks are not proof of in-game correctness.
