using UnityEngine;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine.SceneManagement;

namespace WaterRendering.Editor
{
    public static class SwashSetup
    {
        [MenuItem("Tools/Water/Create Swash Copy")]
        public static void Build()
        {
            var scene = SceneManager.GetActiveScene();
            var water = GameObject.Find("Water Surface");
            var solver = AssetDatabase.LoadAssetAtPath<ComputeShader>("Assets/Shader/Water/WaterSwash.compute");
            var m = water ? water.GetComponent<MeshRenderer>().sharedMaterial : null;
            if (!solver || !m || scene.isDirty || SceneManager.sceneCount != 1 ||
                EditorApplication.isPlayingOrWillChangePlaymode || water.GetComponent<WaterSwash>() ||
                m.GetFloat("_ShelfSpan") != 64 || !m.GetTexture("_WavePath") || m.GetFloat("_PropagationStrength") <= 0)
                throw new System.InvalidOperationException("Open the saved BeachPropagation scene first.");
            var path = AssetDatabase.GenerateUniqueAssetPath("Assets/Scenes/BeachSwash.unity");
            if (!EditorSceneManager.SaveScene(scene,path,true)) throw new System.IO.IOException(path);
            scene = EditorSceneManager.OpenScene(path);
            GameObject.Find("Water Surface").AddComponent<WaterSwash>().solver = solver;
            EditorSceneManager.MarkSceneDirty(scene);
            if (!EditorSceneManager.SaveScene(scene)) throw new System.IO.IOException(path);
        }
    }
}
