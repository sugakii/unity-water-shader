using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace WaterRendering.Editor
{
    public static class BeachPropagation
    {
        // Solve k tanh(kh) = k0 at fixed offshore angular frequency.
        static float Extra(float k0, float depth)
        {
            if (depth >= 3.5f) return 0;
            float lo = k0, hi = 3f * k0;
            for (int i = 0; i < 16; i++)
            {
                float k = (lo + hi) * 0.5f;
                if (k * System.Math.Tanh(k * Mathf.Max(0.23f, depth)) < k0) lo = k;
                else hi = k;
            }
            float fade = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(3.5f, 2.7f, depth));
            return (lo / k0 - 1) * fade * Mathf.SmoothStep(0, 1, Mathf.InverseLerp(-0.45f, 0, depth));
        }

        // Integrate along +Z from the offshore edge. RGB are extra optical
        // path lengths in metres for three representative offshore wavenumbers.
        public static Texture2D Bake(Texture2D bed, float span)
        {
            int n = bed.width;
            var depths = bed.GetPixels();
            var data = new Color[n*n];
            for (int x = 0; x < n; x++)
            {
                Vector3 sum = Vector3.zero, previous = Vector3.zero;
                for (int z = 0; z < n; z++)
                {
                    int i = x + z*n;
                    float h = depths[i].r;
                    var extra = new Vector3(Extra(0.5f,h), Extra(1,h), Extra(2,h));
                    if (z > 0) sum += (extra + previous) * (0.5f * span / n);
                    previous = extra;
                    float margin = Mathf.Min(Mathf.Min(x, n-1-x), Mathf.Min(z, n-1-z)) * span / n;
                    float fade = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0.5f, 10f, margin));
                    data[i] = new Color(sum.x*fade, sum.y*fade, sum.z*fade, 1);
                }
            }
            var map = new Texture2D(n,n,TextureFormat.RGBAFloat,false,true)
                { wrapMode = TextureWrapMode.Clamp, filterMode = FilterMode.Bilinear };
            map.SetPixels(data);
            map.Apply(false);
            return map;
        }

        [MenuItem("Tools/Water/Create Shallow Propagation Copy")]
        public static void Build()
        {
            var source = SceneManager.GetActiveScene();
            var go = GameObject.Find("Water Surface");
            var water = go ? go.GetComponent<MeshRenderer>().sharedMaterial : null;
            if (EditorApplication.isPlayingOrWillChangePlaymode || SceneManager.sceneCount != 1 ||
                source.isDirty || !water || !water.GetTexture("_ShelfDepth") || water.GetFloat("_ShelfSpan") <= 0)
                throw new System.InvalidOperationException("Open a saved Beach scene with baked depths.");
            string path = AssetDatabase.GenerateUniqueAssetPath("Assets/Scenes/BeachPropagation.unity");
            if (!EditorSceneManager.SaveScene(source, path, true)) throw new System.IO.IOException(path);
            var scene = EditorSceneManager.OpenScene(path);
            var renderer = GameObject.Find("Water Surface").GetComponent<MeshRenderer>();
            var mat = new Material(renderer.sharedMaterial);
            string dir = AssetDatabase.GUIDToAssetPath(AssetDatabase.CreateFolder("Assets", "PropagationAssets"));
            if (string.IsNullOrEmpty(dir)) throw new System.IO.IOException("Missing propagation folder");
            AssetDatabase.CreateAsset(mat, dir + "/Propagation.mat");
            renderer.sharedMaterial = mat;
            mat.SetFloat("_PropagationStrength", 1);
            WaterShelfSetup.Bake();
            if (!mat.GetTexture("_WavePath")) throw new System.InvalidOperationException("Missing path map");
            EditorSceneManager.MarkSceneDirty(scene);
            if (!EditorSceneManager.SaveScene(scene)) throw new System.IO.IOException(path);
            Debug.Log("Propagation ready " + path);
        }
    }
}
