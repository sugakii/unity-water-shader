using UnityEngine;
using UnityEngine.Rendering;

namespace WaterRendering
{
    [ExecuteAlways, DisallowMultipleComponent, RequireComponent(typeof(MeshRenderer), typeof(MeshFilter))]
    public sealed class WaterCrestSpray : MonoBehaviour
    {
        [SerializeField] ComputeShader simulation;
        [SerializeField] Shader sprayShader;
        [SerializeField, Min(0), Tooltip("Minimum crest height above still water (metres).")]
        float minimumHeight = 0.26f;
        [InspectorName("Vertical Speed Limit"), Tooltip("Upper limit in m/s. Actual lift depends on the crest.")]
        [SerializeField, Range(0.5f, 2.5f)] float launchSpeed = 1.65f;
        [SerializeField, Range(0.004f, 0.05f)] float dropRadius = 0.012f;
        [SerializeField] bool previewInSceneView = true;

        const int Cells = 16;
        const int DropsPerCell = 12;
        const int Capacity = Cells * Cells * DropsPerCell;
        MeshRenderer surface;
        MeshFilter mesh;
        GraphicsBuffer emitters, drops;
        Material spray;
        int detect, simulate;
        float lastTime = -1f;

        void OnEnable()
        {
            surface = GetComponent<MeshRenderer>();
            mesh = GetComponent<MeshFilter>();
            RenderPipelineManager.beginCameraRendering += Render;
        }

        void OnDisable()
        {
            RenderPipelineManager.beginCameraRendering -= Render;
            Release();
        }

        void Release()
        {
            emitters?.Dispose();
            drops?.Dispose();
            emitters = drops = null;
            if (spray != null)
            {
                if (Application.isPlaying) Destroy(spray);
                else DestroyImmediate(spray);
            }
            spray = null;
            lastTime = -1f;
        }

        void Initialize()
        {
            detect = simulation.FindKernel("DetectCrests");
            simulate = simulation.FindKernel("SimulateDrops");
            emitters = new GraphicsBuffer(GraphicsBuffer.Target.Structured, Cells * Cells, 32);
            drops = new GraphicsBuffer(GraphicsBuffer.Target.Structured, Capacity, 32);
            spray = new Material(sprayShader) { hideFlags = HideFlags.HideAndDontSave };
            spray.SetBuffer("_Drops", drops);
            spray.SetInt("_DropsPerCell", DropsPerCell);
        }

        void Render(ScriptableRenderContext context, Camera camera)
        {
            if (camera.cameraType != CameraType.Game &&
                !(previewInSceneView && camera.cameraType == CameraType.SceneView)) return;
            if (!surface.enabled || surface.forceRenderingOff || mesh.sharedMesh == null ||
                simulation == null || sprayShader == null || !SystemInfo.supportsComputeShaders ||
                (camera.cullingMask & (1 << gameObject.layer)) == 0) return;
            var water = surface.sharedMaterial;
            if (water == null || !water.HasProperty("_SpectrumStrength") ||
                water.GetFloat("_DebugView") != 0) return;

            // Match URP's _Time.y in both the player and the editor.
            float now = Application.isPlaying ? Time.time : Time.realtimeSinceStartup;
            if (spray == null || spray.shader != sprayShader)
            {
                Release();
                Initialize();
            }
            if (now != lastTime) Step(water, now);
            var bounds = surface.bounds;
            bounds.Expand(4f);
            var draw = new RenderParams(spray)
            {
                camera = camera, layer = gameObject.layer, worldBounds = bounds,
                shadowCastingMode = ShadowCastingMode.Off, receiveShadows = false
            };
            // One short-lived sheet segment and one detached droplet per slot.
            Graphics.RenderPrimitives(draw, MeshTopology.Triangles, 12 * Capacity);
        }

        void Step(Material water, float now)
        {
            float dt = now - lastTime;
            bool reset = lastTime < 0 || dt < 0 || dt > 0.25f;
            lastTime = now;
            Bounds b = mesh.sharedMesh.bounds;
            Vector4 wind = water.GetVector("_WindDirection");
            wind.z = water.GetFloat("_WindSpeed");
            wind.w = water.GetFloat("_SpectrumStrength");
            simulation.SetVector("_Wind", wind);
            simulation.SetVector("_Area", new Vector4(b.min.x, b.min.z, b.size.x, b.size.z));
            simulation.SetVector("_GridDelta", new Vector4(water.GetFloat("_GridDeltaX"),
                water.GetFloat("_GridDeltaZ"), 0, 0));
            simulation.SetFloat("_Seed", water.GetFloat("_RandomSeed"));
            simulation.SetFloat("_WaveTime", now);
            simulation.SetFloat("_Step", reset ? 0 : dt);
            simulation.SetInt("_Reset", reset ? 1 : 0);
            simulation.SetFloat("_MinHeight", minimumHeight);
            simulation.SetFloat("_LaunchSpeed", launchSpeed);
            simulation.SetFloat("_Radius", dropRadius);
            simulation.SetInt("_Cells", Cells);
            simulation.SetInt("_DropsPerCell", DropsPerCell);
            simulation.SetMatrix("_WaterToWorld", transform.localToWorldMatrix);
            simulation.SetMatrix("_WorldToWater", transform.worldToLocalMatrix);
            simulation.SetBuffer(detect, "_Emitters", emitters);
            simulation.Dispatch(detect, (Cells * Cells + 63) / 64, 1, 1);
            simulation.SetBuffer(simulate, "_Emitters", emitters);
            simulation.SetBuffer(simulate, "_Drops", drops);
            simulation.Dispatch(simulate, (Capacity + 63) / 64, 1, 1);
        }
    }
}
