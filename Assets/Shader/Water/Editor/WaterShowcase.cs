using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace WaterRendering.Editor
{
    public static class WaterShowcase
    {
        [MenuItem("Tools/Water/Create Ocean Showcase Copy")]
        public static void Build()
        {
            var scene = SceneManager.GetActiveScene();
            var water = GameObject.Find("Water Surface");
            if (!water || !water.GetComponent<WaterSwash>() || scene.isDirty ||
                SceneManager.sceneCount != 1 || EditorApplication.isPlayingOrWillChangePlaymode)
                throw new System.InvalidOperationException("Open a saved BeachSwash scene first.");
            string path = AssetDatabase.GenerateUniqueAssetPath("Assets/Scenes/OceanShowcase.unity");
            if (!EditorSceneManager.SaveScene(scene,path,true)) throw new System.IO.IOException(path);
            scene = EditorSceneManager.OpenScene(path);
            var sun = RenderSettings.sun;
            if (sun && sun.gameObject.scene == scene && sun.type == LightType.Directional)
                sun.transform.rotation = Quaternion.Euler(22f, 26f, 0f);
            water = GameObject.Find("Water Surface");
            if (!water.GetComponent<WaterOceanLOD>()) water.AddComponent<WaterOceanLOD>();
            if (!water.GetComponent<WaterInteraction>()) water.AddComponent<WaterInteraction>();
            EditorSceneManager.MarkSceneDirty(scene);
            if (!EditorSceneManager.SaveScene(scene)) throw new System.IO.IOException(path);
        }
    }
}
