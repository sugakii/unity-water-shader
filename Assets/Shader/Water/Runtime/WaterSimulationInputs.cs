using UnityEngine;

namespace WaterRendering
{
    internal static class WaterSimulationInputs
    {
        public static void Bind(ComputeShader shader, Material water, Bounds bounds, float time)
        {
            Vector4 wind = water.GetVector("_WindDirection");
            wind.z = water.GetFloat("_WindSpeed");
            wind.w = water.GetFloat("_SpectrumStrength");
            shader.SetVector("_Wind", wind);
            shader.SetVector("_Area", new Vector4(bounds.min.x, bounds.min.z, bounds.size.x, bounds.size.z));
            shader.SetVector("_GridDelta", new Vector4(water.GetFloat("_GridDeltaX"),
                water.GetFloat("_GridDeltaZ"), 0, 0));
            shader.SetFloat("_Seed", water.GetFloat("_RandomSeed"));
            shader.SetFloat("_WaveTime", time);
        }
    }
}
