using UnityEditor;
using UnityEngine;

namespace WaterRendering.Editor
{
    public static class WaterFoamSetup
    {
        [MenuItem("Tools/Water/Enable Surface Foam")]
        static void EnableFoam()
        {
            GameObject water = Selection.activeGameObject;
            if (!water || !water.TryGetComponent<MeshRenderer>(out var renderer) ||
                !renderer.sharedMaterial || !renderer.sharedMaterial.HasProperty("_CrestFoamStrength"))
                water = GameObject.Find("Water Surface");
            if (water) Configure(water);
        }

        public static void Configure(GameObject water)
        {
            var compute = AssetDatabase.LoadAssetAtPath<ComputeShader>("Assets/Shader/Water/WaterFoam.compute");
            var renderer = water.GetComponent<MeshRenderer>();
            if (!compute || !renderer || !renderer.sharedMaterial ||
                !renderer.sharedMaterial.HasProperty("_CrestFoamStrength") || !water.GetComponent<MeshFilter>())
            {
                Debug.LogError("Select a water mesh with surface foam support.", water);
                return;
            }
            var foam = water.GetComponent<WaterFoam>();
            bool firstSetup = !foam;
            if (firstSetup) foam = Undo.AddComponent<WaterFoam>(water);
            var settings = new SerializedObject(foam);
            settings.FindProperty("simulation").objectReferenceValue = compute;
            if (firstSetup)
            {
                // Preserve manually edited lists on subsequent runs.
                var list = settings.FindProperty("staticShores");
                Bounds area = renderer.bounds;
                area.Expand(new Vector3(1.5f, 4f, 1.5f));
                foreach (var c in Object.FindObjectsByType<Collider>(FindObjectsInactive.Exclude))
                {
                    if (c.gameObject.scene != water.scene || c.isTrigger || c.attachedRigidbody ||
                        c.transform == water.transform || !area.Intersects(c.bounds)) continue;
                    int index = list.arraySize++;
                    list.GetArrayElementAtIndex(index).objectReferenceValue = c;
                }
            }
            settings.ApplyModifiedProperties();
            foam.RebuildShore();
            SceneView.RepaintAll();
        }
    }
}
