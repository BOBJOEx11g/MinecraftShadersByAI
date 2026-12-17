# Modular material system

## Goal

Build one reusable material pipeline for terrain, fluids, particles, entities, and item rendering. Material assets should be replaceable by filename without rewriting the rendering algorithms.

The first material experiments are sand and snow. Both AmbientCG map sets are now in the repository, with their source and CC0 licence recorded in `THIRD_PARTY_NOTICES.md`.

## Asset layout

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

Use PNG for Iris custom texture assets. Keep each map's dimensions aligned within a material set. Both normal maps use the OpenGL tangent-space convention (+Y green channel). The current atlas-to-material UV conversion assumes standard 16x16 Minecraft block sprites; higher-resolution or unusually sized resource-pack sprites need separate validation.

## Map roles

- **Albedo:** base colour; colour data, not lighting baked into the image.
- **Normal:** tangent-space fine surface orientation.
- **Roughness:** micro-surface roughness.
- **Height:** scalar surface relief used by parallax and, where geometry permits, displacement.
- **AO:** small-scale occlusion; avoid baking large scene shadows into it.

Metallic is not used for the first sand/snow materials. Both are non-metallic.

## Texture binding

Iris supports shader-pack textures through `shaders.properties`. Its Iris-exclusive `customTexture.<sampler> = <path>` directive creates a named sampler without replacing the normal terrain atlas sampler. Paths are relative to the `shaders/` directory.

The current terrain program binds all five maps for each material. Do not leave active bindings to missing files. The ordinary block atlas remains responsible for alpha cutouts and for blocks that do not use the custom sand/snow materials.

## Rendering layers

1. **Material lookup:** `block.properties` assigns stable shader material IDs; `mc_Entity.x` passes the ID into `gbuffers_terrain.vsh`.
2. **Surface shading:** sample albedo, normal, roughness, and AO; build a tangent frame from screen-space derivatives and apply directional diffuse/specular shading.
3. **Parallax:** the terrain fragment shader currently uses a 12-step parallax occlusion mapping pass driven by the height map. This changes apparent surface relief only; it does not modify geometry or the depth buffer.
4. **Geometry displacement:** still pending. It requires a validated terrain vertex interface and sufficiently dense geometry; sparse block faces cannot produce detailed silhouettes by moving only their four corners.
5. **Pass consistency:** any future geometric offset must be shared by camera, shadow, and depth passes to avoid detached shadows, incorrect depth, and seams.

## Rendering targets

- **Terrain:** first target; sand and snow are now wired into the terrain fragment shader.
- **Particles:** separate particle programs and particle geometry.
- **Entities and items:** separate programs and attribute availability must be checked before sharing material code.
- **Water:** specialized translucent/refraction/reflection path; do not treat it as an ordinary opaque PBR material.

## Compatibility gate

The repository's current terrain shaders use the GLSL 1.20 compatibility-style interface. The shader must still be compiled and tested in the exact target Minecraft + Iris setup. The use of `mc_Entity`, `atlasSize`, derivative-built tangent frames, and custom textures needs runtime validation on the target version and graphics backend.

Keep advanced paths optional. Do not require vendor-specific extensions or assume that Vulkan automatically exposes hardware ray tracing to shader packs.

## Implementation status

- [x] Add sand and snow texture sets and record provenance.
- [x] Assign material IDs for sand/red sand and snow-related blocks.
- [x] Bind the custom material maps in `shaders.properties`.
- [x] Implement material selection, normal/roughness/AO shading, and initial POM.
- [ ] Validate shader compilation and texture binding in Minecraft + Iris.
- [ ] Verify UV scale/orientation and POM direction in-game.
- [ ] Tune material response and performance.
- [ ] Prototype geometry displacement only after the terrain vertex path and shadow pass are verified.
- [ ] Add particle-specific adapters after terrain materials are stable.

## Validation checklist

For every material/pass combination, record shader compile status, correct texture binding, UV orientation, normal orientation, transparency behaviour, shadow agreement, visual seams, and frame-time cost. CI syntax checks are not proof of in-game correctness.
