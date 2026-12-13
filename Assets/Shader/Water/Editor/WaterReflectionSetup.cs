using UnityEditor;
using UnityEngine;

namespace WaterRendering.Editor
{
    // 只提供场景配置入口，运行时采集仍由 WaterPlanarReflection 负责。
    public static class WaterReflectionSetup
    {
        [MenuItem("Tools/Water/Enable Planar Reflection")]
        static void EnablePlanarReflection()
        {
            GameObject water = Selection.activeGameObject;
            if (water == null || water.GetComponent<MeshRenderer>() == null)
                water = GameObject.Find("Water Surface");
            if (water == null || water.GetComponent<MeshRenderer>() == null)
            {
                Debug.LogWarning("Select the water MeshRenderer before enabling planar reflections.");
                return;
            }
            Material material = water.GetComponent<MeshRenderer>().sharedMaterial;
            if (material == null || !material.HasProperty("_PlanarReflectionStrength"))
            {
                Debug.LogWarning("The selected renderer does not use a water shader with planar reflection support.");
                return;
            }
            if (water.GetComponent<WaterPlanarReflection>() == null)
                Undo.AddComponent<WaterPlanarReflection>(water);
            Selection.activeGameObject = water;
        }
    }
}
