using System;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace WaterRendering.Editor
{
    public static class BeachSetup
    {
        [MenuItem("Tools/Water/Create Beach Scene Copy")]
        public static void Build()
        {
            var source = SceneManager.GetActiveScene();
            var surface = GameObject.Find("Water Surface");
            var floor = GameObject.Find("Seabed");
            if (EditorApplication.isPlayingOrWillChangePlaymode || SceneManager.sceneCount != 1 ||
                source.isDirty || string.IsNullOrEmpty(source.path) || !surface || !floor ||
                !surface.TryGetComponent<MeshRenderer>(out var renderer) || !renderer.sharedMaterial ||
                renderer.sharedMaterial.GetFloat("_OpenSea") < 0.5f ||
                !floor.TryGetComponent<MeshFilter>(out var filter) || !filter.sharedMesh ||
                !filter.sharedMesh.isReadable || floor.transform.localToWorldMatrix != surface.transform.localToWorldMatrix)
                throw new InvalidOperationException("Open one saved open-sea scene with aligned water and seabed.");

            string path = AssetDatabase.GenerateUniqueAssetPath("Assets/Scenes/Beach.unity");
            if (!EditorSceneManager.SaveScene(source, path, true))
                throw new InvalidOperationException("Could not save the beach scene copy.");
            var scene = EditorSceneManager.OpenScene(path);
            string dir = AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets", "BeachAssets"));
            if (string.IsNullOrEmpty(dir)) throw new InvalidOperationException("Could not create beach assets.");
            surface = GameObject.Find("Water Surface");
            floor = GameObject.Find("Seabed");
            filter = floor.GetComponent<MeshFilter>();
            renderer = surface.GetComponent<MeshRenderer>();
            var mesh = BeachProfile.Build(filter.sharedMesh);
            var sand = BeachProfile.Sand();
            var bed = new Material(floor.GetComponent<MeshRenderer>().sharedMaterial);
            var sea = new Material(renderer.sharedMaterial);
            AssetDatabase.CreateAsset(mesh, dir + "/Beach.asset");
            AssetDatabase.CreateAsset(sand, dir + "/Sand.asset");
            bed.SetTexture("_BaseMap", sand);
            AssetDatabase.CreateAsset(bed, dir + "/Sand.mat");
            AssetDatabase.CreateAsset(sea, dir + "/Coast.mat");
            filter.sharedMesh = mesh;
            floor.GetComponent<MeshRenderer>().sharedMaterial = bed;
            renderer.sharedMaterial = sea;
            WaterShelfSetup.Bake();
            var map = sea.GetTexture("_ShelfDepth") as Texture2D;
            if (AssetDatabase.GetAssetPath(map) != dir + "/Coast_ShelfDepth.asset")
                throw new InvalidOperationException("Beach depth bake failed.");
            Validate(map);
            var camera = Camera.main;
            if (camera)
                camera.transform.SetPositionAndRotation(surface.transform.TransformPoint(-6, 3.4f, 10),
                    surface.transform.rotation * Quaternion.Euler(19, 128, 0));
            EditorSceneManager.MarkSceneDirty(scene);
            if (!EditorSceneManager.SaveScene(scene)) throw new InvalidOperationException("Could not save beach.");
            if (camera && SceneView.lastActiveSceneView)
                SceneView.lastActiveSceneView.LookAtDirect(camera.transform.position + 10f * camera.transform.forward,
                    camera.transform.rotation, 5f);
            Debug.Log("Beach ready: " + path);
        }

        static void Validate(Texture2D map)
        {
            var pixels = map.GetPixels();
            float min = float.PositiveInfinity, max = float.NegativeInfinity;
            for (int x = 0; x < map.width; x++)
            {
                int crossings = 0;
                for (int z = 0; z < map.height; z++)
                {
                    int index = z * map.width + x;
                    float d = pixels[index].r;
                    if (!float.IsFinite(d) || d >= 99f) throw new InvalidOperationException("Incomplete depth map.");
                    if (z > 0 && (d > 0) != (pixels[index-map.width].r > 0)) crossings++;
                    min = Mathf.Min(min, d);
                    max = Mathf.Max(max, d);
                }
                if (crossings != 1) throw new InvalidOperationException("Discontinuous waterline at column " + x);
            }
            Debug.Log($"Beach depth {min:F3} to {max:F3} m, {map.width} continuous shoreline samples.");
        }
    }
}
