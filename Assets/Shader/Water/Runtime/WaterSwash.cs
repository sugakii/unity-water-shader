using UnityEngine;
using UnityEngine.Rendering;

namespace WaterRendering
{
    [DefaultExecutionOrder(-100), ExecuteAlways, DisallowMultipleComponent, RequireComponent(typeof(MeshRenderer))]
    public sealed class WaterSwash : MonoBehaviour
    {
        public ComputeShader solver;
        public RenderTexture Field => state;
        public RenderTexture SedimentField => sediment;
        public RenderTexture WetnessField => wetness;
        const float Step = 1f / 72f;
        RenderTexture state, next;
        RenderTexture sediment, sedimentNext;
        RenderTexture wetness, wetnessNext;
        MeshRenderer surface;
        MeshRenderer seabed;
        MaterialPropertyBlock block;
        float clock = -1;
        int kernel;

        void OnEnable()
        {
            surface = GetComponent<MeshRenderer>();
            var floor = GameObject.Find("Seabed");
            seabed = floor ? floor.GetComponent<MeshRenderer>() : null;
            block = new MaterialPropertyBlock();
            RenderPipelineManager.beginCameraRendering += Tick;
        }

        static RenderTexture Allocate()
        {
            var rt = new RenderTexture(256,96,0,RenderTextureFormat.ARGBFloat)
            {
                name = "Shore flow", enableRandomWrite = true,
                wrapMode = TextureWrapMode.Clamp, filterMode = FilterMode.Bilinear,
                hideFlags = HideFlags.HideAndDontSave
            };
            rt.Create();
            return rt;
        }

        static RenderTexture AllocateSediment()
        {
            var rt = new RenderTexture(256,96,0,RenderTextureFormat.RFloat)
            {
                name = "Shore sediment", enableRandomWrite = true,
                wrapMode = TextureWrapMode.Clamp, filterMode = FilterMode.Bilinear,
                hideFlags = HideFlags.HideAndDontSave
            };
            rt.Create();
            return rt;
        }

        static RenderTexture AllocateWetness()
        {
            var rt = new RenderTexture(256,96,0,RenderTextureFormat.RFloat)
            {
                name = "Shore wetness", enableRandomWrite = true,
                wrapMode = TextureWrapMode.Clamp, filterMode = FilterMode.Bilinear,
                hideFlags = HideFlags.HideAndDontSave
            };
            rt.Create();
            return rt;
        }

        void Tick(ScriptableRenderContext context, Camera camera)
        {
            if (camera.cameraType != CameraType.Game && camera.cameraType != CameraType.SceneView) return;
            var m = surface.sharedMaterial;
            if (!solver || !m || !SystemInfo.supportsComputeShaders ||
                !m.HasProperty("_ShelfSpan") || m.GetFloat("_ShelfSpan") != 64 ||
                !(m.GetTexture("_ShelfDepth") is Texture2D depth) || depth.width != 256 || depth.height != 256)
            {
                if (state) Release();
                return;
            }
            float now = Application.isPlaying ? Time.time : Time.realtimeSinceStartup;
            if (!state || !state.IsCreated() || !next.IsCreated() ||
                !sediment || !sediment.IsCreated() || !sedimentNext.IsCreated() ||
                !wetness || !wetness.IsCreated() || !wetnessNext.IsCreated())
            {
                Release();
                kernel = solver.FindKernel("Advance");
                state = Allocate();
                next = Allocate();
                sediment = AllocateSediment();
                sedimentNext = AllocateSediment();
                wetness = AllocateWetness();
                wetnessNext = AllocateWetness();
            }
            // One physical history shared by all cameras. Never enlarge the CFL step.
            bool reset = clock < 0 || now < clock || now-clock > 0.6f;
            if (reset) clock = now - Step;
            int count = reset ? 1 : Mathf.Min(8, Mathf.FloorToInt((now-clock)/Step));
            if (count == 0) return;
            if (now-clock > 9*Step) clock = now-count*Step;
            WaterSimulationInputs.BindShelf(solver,kernel,m);
            WaterSimulationInputs.Bind(solver,m,new Bounds(Vector3.zero,new Vector3(64,1,64)),now);
            solver.SetFloat("_Step",Step);
            solver.SetInt("_Reset",reset ? 1 : 0);
            for (int n=0;n<count;n++)
            {
                clock += Step;
                solver.SetFloat("_WaveTime",clock);
                solver.SetTexture(kernel,"_State",state);
                solver.SetTexture(kernel,"_Result",next);
                solver.SetTexture(kernel,"_SedimentState",sediment);
                solver.SetTexture(kernel,"_SedimentResult",sedimentNext);
                solver.SetTexture(kernel,"_WetnessState",wetness);
                solver.SetTexture(kernel,"_WetnessResult",wetnessNext);
                solver.Dispatch(kernel,32,12,1);
                (state,next) = (next,state);
                (sediment,sedimentNext) = (sedimentNext,sediment);
                (wetness,wetnessNext) = (wetnessNext,wetness);
            }
            surface.GetPropertyBlock(block);
            block.SetTexture("_Swash",state);
            block.SetFloat("_SwashValid",1);
            block.SetTexture("_Sediment",sediment);
            block.SetFloat("_SedimentValid",1);
            block.SetTexture("_Wetness",wetness);
            block.SetFloat("_WetnessValid",1);
            surface.SetPropertyBlock(block);
            if (seabed)
            {
                seabed.GetPropertyBlock(block);
                block.SetTexture("_Swash", state);
                block.SetTexture("_ShelfDepth", m.GetTexture("_ShelfDepth"));
                block.SetFloat("_WetSandStrength", 1);
                block.SetFloat("_SedimentStrength", 0.8f);
                block.SetFloat("_SedimentNormalStrength", 1.0f);
                block.SetFloat("_SandRippleStrength", 0.35f);
                block.SetTexture("_Wetness", wetness);
                block.SetFloat("_WetnessValid", 1);
                seabed.SetPropertyBlock(block);
            }
        }

        static void Free(RenderTexture rt)
        {
            if (!rt) return;
            rt.Release();
            if (Application.isPlaying) Destroy(rt); else DestroyImmediate(rt);
        }

        void Release()
        {
            if (surface && block != null)
            {
                surface.GetPropertyBlock(block);
                block.SetFloat("_SwashValid",0);
                block.SetTexture("_Swash",Texture2D.blackTexture);
                block.SetTexture("_Sediment",Texture2D.blackTexture);
                block.SetFloat("_SedimentValid",0);
                block.SetTexture("_Wetness",Texture2D.blackTexture);
                block.SetFloat("_WetnessValid",0);
                surface.SetPropertyBlock(block);
                if (seabed)
                {
                    seabed.GetPropertyBlock(block);
                    block.SetFloat("_WetSandStrength", 0);
                    block.SetTexture("_Wetness", Texture2D.blackTexture);
                    block.SetFloat("_WetnessValid", 0);
                    seabed.SetPropertyBlock(block);
                }
            }
            Free(state);
            Free(next);
            Free(sediment);
            Free(sedimentNext);
            Free(wetness);
            Free(wetnessNext);
            state = next = sediment = sedimentNext = wetness = wetnessNext = null;
            clock = -1;
        }

        void OnDisable()
        {
            RenderPipelineManager.beginCameraRendering -= Tick;
            Release();
        }
    }
}
