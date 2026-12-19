using UnityEngine;
using UnityEngine.Rendering;

namespace WaterRendering
{
    [ExecuteAlways, DisallowMultipleComponent, RequireComponent(typeof(MeshRenderer), typeof(MeshFilter))]
    public sealed class WaterFoam : MonoBehaviour
    {
        [SerializeField] ComputeShader simulation;
        [SerializeField] Collider[] staticShores = System.Array.Empty<Collider>();
        [SerializeField, Range(0.05f, 0.6f)] float shallowDepth = 0.20f;
        [SerializeField, Range(0.1f, 2f)] float halfLife = 0.52f;
        [SerializeField, Min(0)] float standaloneCrestHeight = 0.26f;

        int resolution;
        const int DetailSize = 512;
        const float Interval = 1f / 30f;
        MeshRenderer surface;
        MeshFilter mesh;
        WaterCrestSpray spray;
        Texture2D bed;
        // Scene View and Game View have different origins and update rates.
        sealed class History
        {
            public RenderTexture previous, next;
            public Bounds area;
            public float lastTime = -1f;

            public void Release()
            {
                DisposeTexture(previous);
                DisposeTexture(next);
                previous = next = null;
                lastTime = -1f;
            }
        }

        readonly History sceneHistory = new History();
        readonly History gameHistory = new History();
        RenderTexture detail;
        MaterialPropertyBlock block;
        Matrix4x4 lastTransform;
        Bounds area;
        int updateKernel, collectKernel;
        GraphicsBuffer landingFoam;
        bool rebuild;

        void OnEnable()
        {
            surface = GetComponent<MeshRenderer>();
            mesh = GetComponent<MeshFilter>();
            block = new MaterialPropertyBlock();
            RenderPipelineManager.beginCameraRendering += UpdateForCamera;
            rebuild = true;
        }

        void OnValidate() => rebuild = true;

        [ContextMenu("Rebuild Shore Heights")]
        public void RebuildShore() => rebuild = true;

        void OnDisable()
        {
            RenderPipelineManager.beginCameraRendering -= UpdateForCamera;
            Release();
        }

        static void DisposeTexture(Texture texture)
        {
            if (!texture) return;
            if (Application.isPlaying) Destroy(texture);
            else DestroyImmediate(texture);
        }

        void Release()
        {
            if (surface && block != null)
            {
                surface.GetPropertyBlock(block);
                block.SetFloat("_FoamValid", 0f);
                block.SetTexture("_FoamField", Texture2D.blackTexture);
                block.SetTexture("_FoamDetail", Texture2D.blackTexture);
                surface.SetPropertyBlock(block);
            }
            sceneHistory.Release();
            gameHistory.Release();
            landingFoam?.Dispose();
            landingFoam = null;
            DisposeTexture(detail);
            DisposeTexture(bed);
            detail = null;
            bed = null;
        }

        static RenderTexture Allocate(int size, string label, bool tile = false)
        {
            var texture = new RenderTexture(size, size, 0, RenderTextureFormat.RGHalf, RenderTextureReadWrite.Linear)
            {
                name = label, hideFlags = HideFlags.HideAndDontSave, enableRandomWrite = true,
                useMipMap = tile, autoGenerateMips = false,
                filterMode = tile ? FilterMode.Trilinear : FilterMode.Bilinear,
                wrapMode = tile ? TextureWrapMode.Repeat : TextureWrapMode.Clamp
            };
            texture.Create();
            return texture;
        }

        void Initialize(Bounds window)
        {
            Release();
            spray = GetComponent<WaterCrestSpray>();
            area = window;
            resolution = area != mesh.sharedMesh.bounds ? 256 : 128;
            lastTransform = transform.localToWorldMatrix;
            bed = WaterShoreHeight.Bake(transform, area, staticShores, resolution);
            detail = Allocate(DetailSize, "Foam lace", true);
            int bake = simulation.FindKernel("BakeDetail");
            simulation.SetTexture(bake, "_Detail", detail);
            simulation.Dispatch(bake, DetailSize / 8, DetailSize / 8, 1);
            detail.GenerateMips();
            updateKernel = simulation.FindKernel("UpdateFoam");
            collectKernel = simulation.FindKernel("CollectImpacts");
            landingFoam = new GraphicsBuffer(GraphicsBuffer.Target.Structured, resolution * resolution, sizeof(uint));
            landingFoam.SetData(new uint[resolution * resolution]);
            rebuild = false;
        }

        void UpdateForCamera(ScriptableRenderContext context, Camera camera)
        {
            if (camera.cameraType != CameraType.Game && camera.cameraType != CameraType.SceneView) return;
            if ((camera.cullingMask & (1 << gameObject.layer)) == 0 || !surface.enabled || surface.forceRenderingOff) return;
            SimulateAt(Application.isPlaying ? Time.time : Time.realtimeSinceStartup, camera);
        }

        void SimulateAt(float now, Camera camera)
        {
            if (!simulation || !mesh.sharedMesh || !SystemInfo.supportsComputeShaders ||
                !SystemInfo.SupportsRandomWriteOnRenderTextureFormat(RenderTextureFormat.RGHalf))
            {
                if (detail) Release();
                return;
            }
            Material water = surface.sharedMaterial;
            if (!water || !water.HasProperty("_CrestFoamStrength") ||
                (water.GetFloat("_CrestFoamStrength") <= 0 && water.GetFloat("_ShoreFoamStrength") <= 0))
            {
                if (detail) Release();
                return;
            }
            var window = WaterSimulationInputs.Window(water, mesh.sharedMesh.bounds, 40f);
            if (rebuild || !detail || !detail.IsCreated() ||
                lastTransform != transform.localToWorldMatrix || area != window) Initialize(window);

            // Static collider maps use the baked grid origin. Only an open sea
            // without those colliders can move its history independently.
            if (staticShores == null || staticShores.Length == 0)
                window = WaterSimulationInputs.FollowView(window, mesh.sharedMesh.bounds, resolution, transform, camera);
            History history = camera.cameraType == CameraType.SceneView ? sceneHistory : gameHistory;
            if (!history.previous || !history.previous.IsCreated() || !history.next || !history.next.IsCreated())
            {
                history.Release();
                history.previous = Allocate(resolution, "Foam A");
                history.next = Allocate(resolution, "Foam B");
            }
            float dt = now - history.lastTime;
            if (history.lastTime < 0 || dt < 0 || dt >= Interval - 0.001f)
                Advance(history, window, water, now, dt, camera);

            // Rebind on every camera switch, including frames with no GPU step.
            var a = history.area;
            surface.GetPropertyBlock(block);
            block.SetVector("_FoamArea", new Vector4(a.min.x, a.min.z, a.size.x, a.size.z));
            block.SetTexture("_FoamField", history.previous);
            block.SetTexture("_FoamDetail", detail);
            block.SetFloat("_FoamValid", 1f);
            surface.SetPropertyBlock(block);
        }

        void Advance(History history, Bounds window, Material water, float now, float dt, Camera camera)
        {
            bool reset = history.lastTime < 0 || dt < 0 || dt > 0.25f;
            Vector3 shift = window.min - history.area.min;
            history.lastTime = now;
            history.area = window;
            WaterSimulationInputs.Bind(simulation, water, window, now);
            simulation.SetVector("_HistoryShift", new Vector4(shift.x / window.size.x, shift.z / window.size.z, 0, 0));
            WaterSimulationInputs.BindShelf(simulation, updateKernel, water);
            simulation.SetInt("_Reset", reset ? 1 : 0);
            simulation.SetFloat("_Step", reset ? Interval : dt);
            simulation.SetFloat("_MinHeight", spray ? spray.MinimumHeight : standaloneCrestHeight);
            simulation.SetFloat("_HalfLife", Mathf.Max(0.01f, halfLife));
            simulation.SetFloat("_ShallowDepth", Mathf.Max(0.02f, shallowDepth));
            Vector3 scale = transform.lossyScale;
            simulation.SetVector("_Scale", new Vector4(Mathf.Abs(scale.x), Mathf.Abs(scale.y), Mathf.Abs(scale.z), 0));
            simulation.SetInt("_Padding", WaterShoreHeight.Padding);
            // Scratch space is cleared by UpdateFoam before the next camera.
            var impacts = spray ? spray.ImpactsFor(camera) : null;
            if (impacts != null)
            {
                simulation.SetInt("_FoamResolution", resolution);
                simulation.SetBuffer(collectKernel, "_Impacts", impacts);
                simulation.SetBuffer(collectKernel, "_LandingFoam", landingFoam);
                simulation.Dispatch(collectKernel, (impacts.count + 63) / 64, 1, 1);
            }
            simulation.SetBuffer(updateKernel, "_LandingFoam", landingFoam);
            simulation.SetTexture(updateKernel, "_Bed", bed);
            simulation.SetTexture(updateKernel, "_Previous", history.previous);
            simulation.SetTexture(updateKernel, "_Next", history.next);
            simulation.Dispatch(updateKernel, resolution / 8, resolution / 8, 1);
            (history.previous, history.next) = (history.next, history.previous);
        }
    }
}
