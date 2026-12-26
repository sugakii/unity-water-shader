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
        const int EmitterStride = 4 * 16;
        const int DropStride = 3 * 16;
        const int VerticesPerDrop = 24; // Two sheet segments, spindrift and the droplet.
        public float MinimumHeight => minimumHeight;
        MeshRenderer surface;
        MeshFilter mesh;
        sealed class SimulationState
        {
            public GraphicsBuffer emitters, drops, impacts;
            public Material spray;
            public float lastTime = -1f;

            public void Release()
            {
                emitters?.Dispose();
                drops?.Dispose();
                impacts?.Dispose();
                emitters = drops = impacts = null;
                if (spray)
                {
                    if (Application.isPlaying) Destroy(spray);
                    else DestroyImmediate(spray);
                }
                spray = null;
                lastTime = -1f;
            }
        }

        readonly SimulationState sceneState = new SimulationState();
        readonly SimulationState gameState = new SimulationState();
        int detect, simulate;

        void OnEnable()
        {
            surface = GetComponent<MeshRenderer>();
            mesh = GetComponent<MeshFilter>();
            RenderPipelineManager.beginCameraRendering += Render;
        }

        void OnDisable()
        {
            RenderPipelineManager.beginCameraRendering -= Render;
            sceneState.Release();
            gameState.Release();
        }

        void Initialize(SimulationState state)
        {
            detect = simulation.FindKernel("DetectCrests");
            simulate = simulation.FindKernel("SimulateDrops");
            state.emitters = new GraphicsBuffer(GraphicsBuffer.Target.Structured, Cells * Cells, EmitterStride);
            state.drops = new GraphicsBuffer(GraphicsBuffer.Target.Structured, Capacity, DropStride);
            state.impacts = new GraphicsBuffer(GraphicsBuffer.Target.Structured, Capacity, 16);
            state.spray = new Material(sprayShader) { hideFlags = HideFlags.HideAndDontSave };
            state.spray.SetBuffer("_Drops", state.drops);
            state.spray.SetInt("_DropsPerCell", DropsPerCell);
        }

        internal GraphicsBuffer ImpactsFor(Camera camera)
        {
            if (!isActiveAndEnabled || (camera.cameraType == CameraType.SceneView && !previewInSceneView))
                return null;
            return (camera.cameraType == CameraType.SceneView ? sceneState : gameState).impacts;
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
            var state = camera.cameraType == CameraType.SceneView ? sceneState : gameState;
            if (state.spray == null || state.spray.shader != sprayShader)
            {
                state.Release();
                Initialize(state);
            }
            if (now != state.lastTime) Step(water, now, camera, state);
            var bounds = surface.bounds;
            bounds.Expand(4f);
            var draw = new RenderParams(state.spray)
            {
                camera = camera, layer = gameObject.layer, worldBounds = bounds,
                shadowCastingMode = ShadowCastingMode.Off, receiveShadows = false
            };
            Graphics.RenderPrimitives(draw, MeshTopology.Triangles, VerticesPerDrop * Capacity);
        }

        void Step(Material water, float now, Camera camera, SimulationState state)
        {
            float dt = now - state.lastTime;
            bool reset = state.lastTime < 0 || dt < 0 || dt > 0.25f;
            state.lastTime = now;
            var window = WaterSimulationInputs.Window(water, mesh.sharedMesh.bounds, 20f);
            window = WaterSimulationInputs.FollowView(window, mesh.sharedMesh.bounds, Cells, transform, camera);
            WaterSimulationInputs.Bind(simulation, water, window, now);
            WaterSimulationInputs.BindShelf(simulation, detect, water);
            WaterSimulationInputs.BindShelf(simulation, simulate, water);
            var wash = TryGetComponent<WaterSwash>(out var swash) ? swash.Field : null;
            simulation.SetFloat("_SwashValid", wash ? 1 : 0);
            simulation.SetTexture(detect, "_Swash", wash ? (Texture)wash : Texture2D.blackTexture);
            simulation.SetTexture(simulate, "_Swash", wash ? (Texture)wash : Texture2D.blackTexture);
            simulation.SetFloat("_Step", reset ? 0 : dt);
            simulation.SetInt("_Reset", reset ? 1 : 0);
            simulation.SetFloat("_MinHeight", minimumHeight);
            simulation.SetFloat("_LaunchSpeed", launchSpeed);
            simulation.SetFloat("_Radius", dropRadius);
            simulation.SetInt("_Cells", Cells);
            simulation.SetInt("_DropsPerCell", DropsPerCell);
            simulation.SetMatrix("_WaterToWorld", transform.localToWorldMatrix);
            simulation.SetMatrix("_WorldToWater", transform.worldToLocalMatrix);
            simulation.SetBuffer(detect, "_Emitters", state.emitters);
            simulation.Dispatch(detect, (Cells * Cells + 63) / 64, 1, 1);
            simulation.SetBuffer(simulate, "_Emitters", state.emitters);
            simulation.SetBuffer(simulate, "_Drops", state.drops);
            simulation.SetBuffer(simulate, "_Impacts", state.impacts);
            simulation.Dispatch(simulate, (Capacity + 63) / 64, 1, 1);
        }
    }
}
