using UnityEngine;

namespace WaterRendering
{
    internal static class WaterSimulationInputs
    {
        // Wave coordinates remain in the original object space on both grids.
        public static Bounds Window(Material water, Bounds bounds, float span)
        {
            if (water.HasProperty("_OpenSea") && water.GetFloat("_OpenSea") > 0.5f)
            {
                Vector3 size = bounds.size;
                bounds.size = new Vector3(Mathf.Min(span, size.x), size.y, Mathf.Min(span, size.z));
            }
            return bounds;
        }

        // Advance by whole cells. Aim toward the visible water without making the
        // footprint depend on the horizon ray (unstable at grazing angles).
        public static Bounds FollowView(Bounds window, Bounds mesh, int cells, Transform water, Camera camera)
        {
            if (window == mesh) return window;
            Vector3 eye = water.InverseTransformPoint(camera.transform.position);
            Vector3 forward = water.InverseTransformDirection(camera.transform.forward);
            Vector2 target = new Vector2(eye.x, eye.z) +
                new Vector2(forward.x, forward.z) * (0.22f * window.size.x);
            float step = window.size.x / cells;
            // Stay inside the region of full geometric waves on the open sea mesh.
            if (!water.TryGetComponent<WaterOceanLOD>(out var ocean) || !ocean.isActiveAndEnabled || !Application.isPlaying)
                target = Vector2.ClampMagnitude(target, 44f - window.extents.x - step);
            window.center = new Vector3(Mathf.Round(target.x / step) * step, window.center.y,
                Mathf.Round(target.y / step) * step);
            return window;
        }

        public static void Bind(ComputeShader shader, Material water, Bounds bounds, float time)
        {
            Vector4 wind = water.GetVector("_WindDirection");
            wind.z = water.GetFloat("_WindSpeed");
            wind.w = water.GetFloat("_SpectrumStrength");
            shader.SetVector("_Wind", wind);
            shader.SetFloat("_OpenSea", water.HasProperty("_OpenSea") ? water.GetFloat("_OpenSea") : 0f);
            shader.SetVector("_Area", new Vector4(bounds.min.x, bounds.min.z, bounds.size.x, bounds.size.z));
            shader.SetVector("_GridDelta", new Vector4(water.GetFloat("_GridDeltaX"),
                water.GetFloat("_GridDeltaZ"), 0, 0));
            shader.SetFloat("_Seed", water.GetFloat("_RandomSeed"));
            shader.SetFloat("_WaveTime", time);
        }

        public static void BindShelf(ComputeShader shader, int kernel, Material water)
        {
            Texture path = water.HasProperty("_WavePath") ? water.GetTexture("_WavePath") : null;
            shader.SetTexture(kernel, "_WavePath", path ? path : Texture2D.blackTexture);
            shader.SetFloat("_PropagationStrength", path ? water.GetFloat("_PropagationStrength") : 0f);
            shader.SetFloat("_SurfStrength", water.HasProperty("_SurfStrength") ? water.GetFloat("_SurfStrength") : 0f);
            Texture map = water.HasProperty("_ShelfDepth") ? water.GetTexture("_ShelfDepth") : null;
            shader.SetTexture(kernel, "_ShelfDepth", map ? map : Texture2D.blackTexture);
            shader.SetFloat("_ShoalingStrength", map ? water.GetFloat("_ShoalingStrength") : 0f);
            shader.SetFloat("_ShelfSpan", map ? water.GetFloat("_ShelfSpan") : 0f);
        }
    }
}
