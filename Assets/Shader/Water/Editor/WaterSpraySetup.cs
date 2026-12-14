using UnityEditor;
using UnityEngine;

namespace WaterRendering.Editor
{
    public static class WaterSpraySetup
    {
        [MenuItem("Tools/Water/Enable Crest Spray")]
        static void EnableSpray()
        {
            var water = Selection.activeGameObject;
            if (water == null || !water.TryGetComponent(out MeshRenderer renderer) ||
                renderer.sharedMaterial == null || !renderer.sharedMaterial.HasProperty("_SpectrumStrength"))
                water = GameObject.Find("Water Surface");
            if (water != null) Configure(water);
        }

        public static void Configure(GameObject water)
        {
            const string root = "Assets/Shader/Water/";
            var compute = AssetDatabase.LoadAssetAtPath<ComputeShader>(root + "WaterCrestSpray.compute");
            var shader = AssetDatabase.LoadAssetAtPath<Shader>(root + "WaterSpray.shader");
            if (!compute || !shader || !water.GetComponent<MeshFilter>() || !water.GetComponent<MeshRenderer>())
            {
                Debug.LogError("Water spray requires a water mesh and both spray shaders.", water);
                return;
            }
            var spray = water.GetComponent<WaterCrestSpray>();
            if (!spray) spray = Undo.AddComponent<WaterCrestSpray>(water);
            var settings = new SerializedObject(spray);
            settings.FindProperty("simulation").objectReferenceValue = compute;
            settings.FindProperty("sprayShader").objectReferenceValue = shader;
            settings.ApplyModifiedProperties();
            SceneView.RepaintAll();
        }
    }
}
