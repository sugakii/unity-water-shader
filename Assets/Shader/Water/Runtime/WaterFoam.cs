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
        RenderTexture previous, next, detail;
        MaterialPropertyBlock block;
        Matrix4x4 lastTransform;
        Bounds area;
        float lastTime;
        int updateKernel;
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
            DisposeTexture(previous);
            DisposeTexture(next);
            DisposeTexture(detail);
            DisposeTexture(bed);
            previous = next = detail = null;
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
            previous = Allocate(resolution, "Foam A");
            next = Allocate(resolution, "Foam B");
            detail = Allocate(DetailSize, "Foam lace", true);
            int bake = simulation.FindKernel("BakeDetail");
            simulation.SetTexture(bake, "_Detail", detail);
            simulation.Dispatch(bake, DetailSize / 8, DetailSize / 8, 1);
            detail.GenerateMips();
            updateKernel = simulation.FindKernel("UpdateFoam");
            rebuild = false;
            lastTime = -1;
        }

        void UpdateForCamera(ScriptableRenderContext context, Camera camera)
        {
            if (camera.cameraType != CameraType.Game && camera.cameraType != CameraType.SceneView) return;
            if ((camera.cullingMask & (1 << gameObject.layer)) == 0 || !surface.enabled || surface.forceRenderingOff) return;
            SimulateAt(Application.isPlaying ? Time.time : Time.realtimeSinceStartup);
        }

        void SimulateAt(float now)
        {
            if (!simulation || !mesh.sharedMesh || !SystemInfo.supportsComputeShaders ||
                !SystemInfo.SupportsRandomWriteOnRenderTextureFormat(RenderTextureFormat.RGHalf))
            {
                if (previous) Release();
                return;
            }
            Material water = surface.sharedMaterial;
            if (!water || !water.HasProperty("_CrestFoamStrength") ||
                (water.GetFloat("_CrestFoamStrength") <= 0 && water.GetFloat("_ShoreFoamStrength") <= 0))
            {
                if (previous) Release();
                return;
            }
            var window = WaterSimulationInputs.Window(water, mesh.sharedMesh.bounds, 40f);
            if (rebuild || !previous || !previous.IsCreated() || !next.IsCreated() || !detail.IsCreated() ||
                lastTransform != transform.localToWorldMatrix || area != window) Initialize(window);

            float dt = now - lastTime;
            if (lastTime >= 0 && dt >= 0 && dt < Interval - 0.001f) return;
            bool reset = lastTime < 0 || dt < 0 || dt > 0.25f;
            lastTime = now;
            WaterSimulationInputs.Bind(simulation, water, area, now);
            WaterSimulationInputs.BindShelf(simulation, updateKernel, water);
            simulation.SetInt("_Reset", reset ? 1 : 0);
            simulation.SetFloat("_Step", reset ? Interval : dt);
            simulation.SetFloat("_MinHeight", spray ? spray.MinimumHeight : standaloneCrestHeight);
            simulation.SetFloat("_HalfLife", Mathf.Max(0.01f, halfLife));
            simulation.SetFloat("_ShallowDepth", Mathf.Max(0.02f, shallowDepth));
            Vector3 scale = transform.lossyScale;
            simulation.SetVector("_Scale", new Vector4(Mathf.Abs(scale.x), Mathf.Abs(scale.y), Mathf.Abs(scale.z), 0));
            simulation.SetInt("_Padding", WaterShoreHeight.Padding);
            simulation.SetTexture(updateKernel, "_Bed", bed);
            simulation.SetTexture(updateKernel, "_Previous", previous);
            simulation.SetTexture(updateKernel, "_Next", next);
            simulation.Dispatch(updateKernel, resolution / 8, resolution / 8, 1);
            (previous, next) = (next, previous);

            surface.GetPropertyBlock(block);
            block.SetVector("_FoamArea", new Vector4(area.min.x, area.min.z, area.size.x, area.size.z));
            block.SetTexture("_FoamField", previous);
            block.SetTexture("_FoamDetail", detail);
            block.SetFloat("_FoamValid", 1f);
            surface.SetPropertyBlock(block);
        }
    }
}
