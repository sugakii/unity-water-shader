using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
#if UNITY_EDITOR
using UnityEditor;
#endif

namespace WaterRendering
{
    [ExecuteAlways, DisallowMultipleComponent, RequireComponent(typeof(MeshRenderer))]
    public sealed class WaterPlanarReflection : MonoBehaviour
    {
        [SerializeField] Camera sourceCamera;
        [SerializeField, Range(0.1f, 1f)] float resolutionScale = 0.5f;
        [SerializeField, Range(128, 2048)] int maximumSize = 1024;
        [SerializeField, Range(1, 60)] int updatesPerSecond = 30;
        [SerializeField, Min(0f)] float clipOffset = 0.03f;
        [SerializeField] LayerMask reflectionLayers = ~0;
        [SerializeField] bool previewInSceneView = true;

        sealed class Capture
        {
            public RenderTexture texture;
            public Matrix4x4 viewProjection;
            public double nextUpdate;
            public bool valid;
        }

        static readonly int TextureId = Shader.PropertyToID("_WaterPlanarTexture");
        static readonly int MatrixId = Shader.PropertyToID("_WaterPlanarVP");
        static readonly int PlaneId = Shader.PropertyToID("_WaterPlanarPlane");
        static readonly int ValidId = Shader.PropertyToID("_WaterPlanarValid");
        static readonly int MipId = Shader.PropertyToID("_WaterPlanarMaxMip");
        static bool capturing;
        readonly Dictionary<Camera, Capture> captures = new Dictionary<Camera, Capture>();
        readonly List<Camera> expiredCameras = new List<Camera>();
        MaterialPropertyBlock properties;
        Camera reflectionCamera;
        MeshRenderer surface;

        void OnEnable()
        {
            surface = GetComponent<MeshRenderer>();
            properties = new MaterialPropertyBlock();
            RenderPipelineManager.beginCameraRendering += BindForCamera;
#if UNITY_EDITOR
            EditorApplication.update += UpdateEditorPreview;
#endif
        }

        void LateUpdate()
        {
            if (Application.isPlaying)
                RefreshForCamera(sourceCamera != null ? sourceCamera : Camera.main);
        }

#if UNITY_EDITOR
        void UpdateEditorPreview()
        {
            if (Application.isPlaying || EditorApplication.isCompiling || capturing) return;
            RefreshForCamera(sourceCamera != null ? sourceCamera : Camera.main);
            if (previewInSceneView && SceneView.lastActiveSceneView != null)
                RefreshForCamera(SceneView.lastActiveSceneView.camera);
        }
#endif

        // 必须在渲染循环外调用。渲染回调仅绑定已采集的数据。
        public void RefreshForCamera(Camera source, bool force = false)
        {
            if (!isActiveAndEnabled || source == null || capturing || source.stereoEnabled
                || source.cameraType == CameraType.Reflection || source.cameraType == CameraType.Preview
                || !(GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset))
                return;

            RemoveExpiredCaptures();
            if (!captures.TryGetValue(source, out Capture capture))
            {
                capture = new Capture();
                captures.Add(source, capture);
            }
            Vector3 normal = transform.up.normalized;
            Vector3 point = transform.position;
            if (Vector3.Dot(normal, source.transform.position - point) <= 0.02f)
            {
                capture.valid = false;
                return;
            }
            double now = Time.realtimeSinceStartupAsDouble;
            if (!force && now < capture.nextUpdate && capture.valid) return;
            capture.nextUpdate = now + 1.0 / Mathf.Max(updatesPerSecond, 1);
            EnsureCamera();
            EnsureTexture(source, capture);

            reflectionCamera.CopyFrom(source);
            reflectionCamera.enabled = false;
            reflectionCamera.cameraType = CameraType.Reflection;
            reflectionCamera.targetTexture = capture.texture;
            reflectionCamera.allowMSAA = false;
            reflectionCamera.allowHDR = true;
            reflectionCamera.useOcclusionCulling = false;
            reflectionCamera.cullingMask = source.cullingMask & reflectionLayers.value;
            var data = reflectionCamera.GetUniversalAdditionalCameraData();
            data.renderPostProcessing = false;
            data.renderShadows = false;
            data.requiresColorTexture = false;
            data.requiresDepthTexture = false;
            data.antialiasing = AntialiasingMode.None;

            Matrix4x4 reflection = WaterPlanarReflectionMath.ReflectionMatrix(normal, point);
            Matrix4x4 view = source.worldToCameraMatrix * reflection;
            reflectionCamera.transform.SetPositionAndRotation(
                reflection.MultiplyPoint(source.transform.position),
                Quaternion.LookRotation(reflection.MultiplyVector(source.transform.forward),
                    reflection.MultiplyVector(source.transform.up)));
            reflectionCamera.worldToCameraMatrix = view;
            reflectionCamera.projectionMatrix = source.projectionMatrix;
            reflectionCamera.projectionMatrix = reflectionCamera.CalculateObliqueMatrix(
                WaterPlanarReflectionMath.CameraClipPlane(view, normal, point, Mathf.Max(clipOffset, 0f)));
            var request = new UniversalRenderPipeline.SingleCameraRequest { destination = capture.texture };
            if (!RenderPipeline.SupportsRenderRequest(reflectionCamera, request))
            {
                capture.valid = false;
                return;
            }

            bool oldCulling = GL.invertCulling;
            bool oldForceOff = surface.forceRenderingOff;
            capture.valid = false;
            try
            {
                capturing = true;
                surface.forceRenderingOff = true;
                GL.invertCulling = !oldCulling;
                RenderPipeline.SubmitRenderRequest(reflectionCamera, request);
                capture.texture.GenerateMips();
                capture.viewProjection = GL.GetGPUProjectionMatrix(
                    reflectionCamera.projectionMatrix, true) * view;
                capture.valid = true;
            }
            finally
            {
                GL.invertCulling = oldCulling;
                surface.forceRenderingOff = oldForceOff;
                capturing = false;
            }
        }

        void BindForCamera(ScriptableRenderContext context, Camera source)
        {
            if (surface == null || source.cameraType == CameraType.Reflection) return;
            surface.GetPropertyBlock(properties);
            bool valid = captures.TryGetValue(source, out Capture capture) && capture.valid;
            properties.SetFloat(ValidId, valid ? 1f : 0f);
            if (valid)
            {
                Vector3 n = transform.up.normalized;
                properties.SetTexture(TextureId, capture.texture);
                properties.SetMatrix(MatrixId, capture.viewProjection);
                properties.SetVector(PlaneId, new Vector4(n.x, n.y, n.z, -Vector3.Dot(n, transform.position)));
                properties.SetFloat(MipId, capture.texture.mipmapCount - 1);
            }
            surface.SetPropertyBlock(properties);
        }

        void EnsureCamera()
        {
            if (reflectionCamera != null) return;
            var owner = new GameObject("Water planar reflection camera") { hideFlags = HideFlags.HideAndDontSave };
            reflectionCamera = owner.AddComponent<Camera>();
            reflectionCamera.enabled = false;
        }

        void EnsureTexture(Camera source, Capture capture)
        {
            float scale = Mathf.Clamp(resolutionScale, 0.1f, 1f);
            float cap = Mathf.Min(1f, Mathf.Clamp(maximumSize, 128, 2048)
                / (Mathf.Max(source.pixelWidth, source.pixelHeight) * scale));
            int width = Mathf.Max(16, Mathf.RoundToInt(source.pixelWidth * scale * cap));
            int height = Mathf.Max(16, Mathf.RoundToInt(source.pixelHeight * scale * cap));
            if (capture.texture != null && capture.texture.width == width && capture.texture.height == height)
                return;
            ReleaseTexture(capture);
            capture.texture = new RenderTexture(width, height, 24, RenderTextureFormat.DefaultHDR,
                RenderTextureReadWrite.Linear) {
                name = "Water planar HDR", hideFlags = HideFlags.HideAndDontSave,
                useMipMap = true, autoGenerateMips = false,
                filterMode = FilterMode.Trilinear, wrapMode = TextureWrapMode.Clamp
            };
            capture.texture.Create();
        }

        void RemoveExpiredCaptures()
        {
            expiredCameras.Clear();
            foreach (var pair in captures)
                if (pair.Key == null) expiredCameras.Add(pair.Key);
            foreach (var camera in expiredCameras)
            {
                ReleaseTexture(captures[camera]);
                captures.Remove(camera);
            }
        }

        static void ReleaseTexture(Capture capture)
        {
            if (capture.texture == null) return;
            capture.texture.Release();
            DestroyOwned(capture.texture);
            capture.texture = null;
            capture.valid = false;
        }

        static void DestroyOwned(Object item)
        {
            if (Application.isPlaying) Destroy(item);
            else DestroyImmediate(item);
        }

        void OnDisable()
        {
            RenderPipelineManager.beginCameraRendering -= BindForCamera;
#if UNITY_EDITOR
            EditorApplication.update -= UpdateEditorPreview;
#endif
            if (surface != null && properties != null)
            {
                surface.GetPropertyBlock(properties);
                properties.SetFloat(ValidId, 0f);
                surface.SetPropertyBlock(properties);
            }
            foreach (var capture in captures.Values) ReleaseTexture(capture);
            captures.Clear();
            if (reflectionCamera != null) DestroyOwned(reflectionCamera.gameObject);
            reflectionCamera = null;
        }
    }
}
