using UnityEngine;

namespace WaterRendering
{
    internal static class WaterSimulationInputs
    {
        // Only simulate persistent effects near the showcase camera. The wave
        // coordinates remain in the original object space on both grids.
        public static Bounds Window(Material water, Bounds bounds, float span)
        {
            if (water.HasProperty("_OpenSea") && water.GetFloat("_OpenSea") > 0.5f)
            {
                Vector3 size = bounds.size;
                bounds.size = new Vector3(Mathf.Min(span, size.x), size.y, Mathf.Min(span, size.z));
            }
            return bounds;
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
            Texture map = water.HasProperty("_ShelfDepth") ? water.GetTexture("_ShelfDepth") : null;
            shader.SetTexture(kernel, "_ShelfDepth", map ? map : Texture2D.blackTexture);
            shader.SetFloat("_ShoalingStrength", map ? water.GetFloat("_ShoalingStrength") : 0f);
            shader.SetFloat("_ShelfSpan", map ? water.GetFloat("_ShelfSpan") : 0f);
        }
    }
}
