using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

namespace WaterRendering.Editor
{
    public static class OpenSeaSetup
    {
        [MenuItem("Tools/Water/Build Open Sea In Current Scene")]
        public static void Build()
        {
            var original = GameObject.Find("Water Surface");
            if (!original || !original.TryGetComponent<MeshRenderer>(out var renderer) ||
                !renderer.sharedMaterial || !renderer.sharedMaterial.HasProperty("_OpenSea") ||
                renderer.sharedMaterial.GetFloat("_OpenSea") > 0.5f)
            {
                Debug.LogWarning("Start from a scene with the original Water Surface.");
                return;
            }
            var lit = Shader.Find("Universal Render Pipeline/Lit");
            if (!lit) throw new System.InvalidOperationException("Missing URP Lit shader.");
            string dir = AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets", "OpenSeaAssets"));
            if (string.IsNullOrEmpty(dir)) throw new System.IO.IOException("Could not create open sea assets.");
            var water = new Material(renderer.sharedMaterial) { name = "Open Sea" };
            water.SetFloat("_OpenSea", 1f);
            AssetDatabase.CreateAsset(water, dir + "/OpenSea.mat");
            var sand = OpenSeaMesh.Sand();
            AssetDatabase.CreateAsset(sand, dir + "/Sand.asset");
            var bed = new Material(lit) { name = "Sand Shelf" };
            bed.SetTexture("_BaseMap", sand);
            bed.SetFloat("_Smoothness", 0.04f);
            AssetDatabase.CreateAsset(bed, dir + "/Seabed.mat");

            GameObject Place(string name, Material material, bool floor)
            {
                var mesh = OpenSeaMesh.Build(floor);
                AssetDatabase.CreateAsset(mesh, dir + "/" + mesh.name + ".asset");
                var obj = new GameObject(name, typeof(MeshFilter), typeof(MeshRenderer));
                Undo.RegisterCreatedObjectUndo(obj, "Build open sea");
                obj.transform.position = original.transform.position;
                obj.GetComponent<MeshFilter>().sharedMesh = mesh;
                var mr = obj.GetComponent<MeshRenderer>();
                mr.sharedMaterial = material;
                mr.shadowCastingMode = ShadowCastingMode.Off;
                return obj;
            }
            Undo.RecordObject(original, "Retain original grid");
            original.name = "Original water (10m)";
            original.SetActive(false);
            var pool = GameObject.Find("Pool");
            if (pool)
            {
                Undo.RecordObject(pool, "Hide test pool");
                pool.SetActive(false);
            }
            Place("Seabed", bed, true);
            var surface = Place("Water Surface", water, false);
            surface.layer = original.layer;
            // Keep the existing simulation and reflection settings, not ProBuilder geometry.
            void Copy<T>() where T : MonoBehaviour
            {
                if (original.TryGetComponent<T>(out var source))
                    EditorUtility.CopySerialized(source, Undo.AddComponent<T>(surface));
            }
            Copy<WaterPlanarReflection>();
            Copy<WaterCrestSpray>();
            Copy<WaterFoam>();
            if (surface.TryGetComponent<WaterFoam>(out var foam))
            {
                var settings = new SerializedObject(foam);
                settings.FindProperty("staticShores").ClearArray();
                settings.ApplyModifiedProperties();
                foam.RebuildShore();
            }
            var camera = Camera.main;
            if (camera)
            {
                Undo.RecordObject(camera.transform, "Frame the sea");
                camera.transform.SetPositionAndRotation(surface.transform.position + new Vector3(2, 3.15f, 1),
                    Quaternion.Euler(17f, 161f, 0f));
            }
            AssetDatabase.SaveAssetIfDirty(water);
            AssetDatabase.SaveAssetIfDirty(bed);
            Selection.activeGameObject = surface;
            SceneView.RepaintAll();
        }
    }
}
