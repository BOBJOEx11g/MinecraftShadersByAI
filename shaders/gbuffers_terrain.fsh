#version 120

uniform sampler2D texture;
uniform sampler2D lightmap;
uniform sampler2D shadowtex0;

uniform sampler2D sandAlbedo;
uniform sampler2D sandNormal;
uniform sampler2D sandRoughness;
uniform sampler2D sandHeight;
uniform sampler2D sandAO;

uniform sampler2D snowAlbedo;
uniform sampler2D snowNormal;
uniform sampler2D snowRoughness;
uniform sampler2D snowHeight;
uniform sampler2D snowAO;

uniform ivec2 atlasSize;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;

const int shadowMapResolution = 1024;
const float shadowDistance = 96.0;
const float pomHeightScale = 0.035;
const int pomSteps = 12;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 vertexColor;
varying vec3 feetPlayerPos;
varying vec3 worldNormal;
varying float materialId;

float sampleShadow(vec3 shadowCoord) {
    if (shadowCoord.x <= 0.0 || shadowCoord.x >= 1.0 ||
        shadowCoord.y <= 0.0 || shadowCoord.y >= 1.0 ||
        shadowCoord.z <= 0.0 || shadowCoord.z >= 1.0) {
        return 1.0;
    }

    vec2 texel = vec2(1.0 / float(shadowMapResolution));
    float bias = 0.0012;
    float visible = 0.0;

    visible += step(shadowCoord.z - bias, texture2D(shadowtex0, shadowCoord.xy + texel * vec2(-0.5, -0.5)).r);
    visible += step(shadowCoord.z - bias, texture2D(shadowtex0, shadowCoord.xy + texel * vec2( 0.5, -0.5)).r);
    visible += step(shadowCoord.z - bias, texture2D(shadowtex0, shadowCoord.xy + texel * vec2(-0.5,  0.5)).r);
    visible += step(shadowCoord.z - bias, texture2D(shadowtex0, shadowCoord.xy + texel * vec2( 0.5,  0.5)).r);

    return visible * 0.25;
}

// A derivative-built tangent frame follows each terrain face's actual UV orientation.
// The normal maps use the OpenGL (+Y green-channel) convention.
mat3 makeTangentFrame(vec3 position, vec2 uv, vec3 normal) {
    vec3 dp1 = dFdx(position);
    vec3 dp2 = dFdy(position);
    vec2 duv1 = dFdx(uv);
    vec2 duv2 = dFdy(uv);

    vec3 dp2perp = cross(dp2, normal);
    vec3 dp1perp = cross(normal, dp1);
    vec3 tangent = dp2perp * duv1.x + dp1perp * duv2.x;
    vec3 bitangent = dp2perp * duv1.y + dp1perp * duv2.y;

    float invMax = inversesqrt(max(max(dot(tangent, tangent), dot(bitangent, bitangent)), 0.000001));
    return mat3(tangent * invMax, bitangent * invMax, normal);
}

// Parallax occlusion mapping changes the apparent surface only; it does not
// move terrain vertices or alter the depth/shadow geometry.
vec2 parallaxUV(sampler2D heightMap, vec2 uv, vec3 viewDirTS) {
    float viewZ = max(abs(viewDirTS.z), 0.15);
    vec2 totalOffset = (viewDirTS.xy / viewZ) * pomHeightScale;
    vec2 stepUV = totalOffset / float(pomSteps);
    float stepDepth = 1.0 / float(pomSteps);

    vec2 currentUV = uv;
    float layerDepth = 0.0;
    float sampledHeight = texture2D(heightMap, currentUV).r;

    for (int i = 0; i < pomSteps; i++) {
        if (layerDepth >= sampledHeight) {
            break;
        }
        currentUV -= stepUV;
        layerDepth += stepDepth;
        sampledHeight = texture2D(heightMap, currentUV).r;
    }

    return currentUV;
}

void main() {
    vec4 texel = texture2D(texture, texcoord) * vertexColor;
    if (texel.a < 0.1) {
        discard;
    }

    vec3 illumination = texture2D(lightmap, lmcoord).rgb;

    vec3 biasedWorldPos = feetPlayerPos + normalize(worldNormal) * 0.015;
    vec3 shadowViewPos = (shadowModelView * vec4(biasedWorldPos, 1.0)).xyz;
    vec4 shadowClipPos = shadowProjection * vec4(shadowViewPos, 1.0);

    float visibility = 1.0;
    if (abs(shadowClipPos.w) > 0.00001) {
        shadowClipPos.z -= 0.0012;
        vec3 shadowNDCPos = shadowClipPos.xyz / shadowClipPos.w;
        vec3 shadowCoord = shadowNDCPos * 0.5 + 0.5;
        visibility = sampleShadow(shadowCoord);
    }

    vec3 baseColor = texel.rgb;
    vec3 shadingNormal = normalize(worldNormal);
    float roughness = 1.0;
    float ao = 1.0;

    // Vanilla block textures are normally 16x16 pixels. atlasSize keeps the
    // custom material UVs independent of the atlas's overall resolution.
    vec2 materialUV = texcoord;
    if (atlasSize.x > 0 && atlasSize.y > 0) {
        materialUV = fract(texcoord * vec2(atlasSize) / 16.0);
    }

    bool isSand = materialId > 9999.5 && materialId < 10000.5;
    bool isSnow = materialId > 10000.5 && materialId < 10001.5;

    if (isSand || isSnow) {
        mat3 tbn = makeTangentFrame(feetPlayerPos, texcoord, normalize(worldNormal));
        vec3 viewDirTS = normalize(transpose(tbn) * normalize(-feetPlayerPos));
        vec2 mappedUV = materialUV;

        if (isSand) {
            mappedUV = parallaxUV(sandHeight, materialUV, viewDirTS);
            baseColor = texture2D(sandAlbedo, mappedUV).rgb * vertexColor.rgb;
            vec3 normalTS = normalize(texture2D(sandNormal, mappedUV).xyz * 2.0 - 1.0);
            shadingNormal = normalize(tbn * normalTS);
            roughness = clamp(texture2D(sandRoughness, mappedUV).r, 0.04, 1.0);
            ao = clamp(texture2D(sandAO, mappedUV).r, 0.0, 1.0);
        } else {
            mappedUV = parallaxUV(snowHeight, materialUV, viewDirTS);
            baseColor = texture2D(snowAlbedo, mappedUV).rgb * vertexColor.rgb;
            vec3 normalTS = normalize(texture2D(snowNormal, mappedUV).xyz * 2.0 - 1.0);
            shadingNormal = normalize(tbn * normalTS);
            roughness = clamp(texture2D(snowRoughness, mappedUV).r, 0.04, 1.0);
            ao = clamp(texture2D(snowAO, mappedUV).r, 0.0, 1.0);
        }
    }

    vec3 sunDirWorld = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 viewDirWorld = normalize(-feetPlayerPos);
    vec3 halfVector = normalize(sunDirWorld + viewDirWorld);

    float skyLight = clamp(illumination.g * 1.5, 0.0, 1.0);
    float diffuseFacing = max(dot(shadingNormal, sunDirWorld), 0.0);
    float diffuseFactor = mix(0.45, 1.0, diffuseFacing * visibility * skyLight);
    float aoFactor = mix(1.0, ao, 0.65);
    vec3 lighting = illumination * diffuseFactor * aoFactor;

    float specularPower = mix(96.0, 8.0, roughness);
    float specular = pow(max(dot(shadingNormal, halfVector), 0.0), specularPower)
                   * (1.0 - roughness) * 0.08 * visibility * skyLight;

    gl_FragColor = vec4(baseColor * lighting + vec3(specular), texel.a);
}
