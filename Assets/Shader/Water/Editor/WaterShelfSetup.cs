using UnityEditor;
using UnityEngine;

namespace WaterRendering.Editor
{
    // Bake the actual seabed in water-local coordinates. No physics queries at runtime.
    public static class WaterShelfSetup
    {
        const int N = 256;
        const float Span = 64f;
        const float Step = Span / N;

        [MenuItem("Tools/Water/Bake Shallow Water From Seabed")]
        public static void Bake()
        {
            var water = GameObject.Find("Water Surface");
            var bed = GameObject.Find("Seabed");
            if (!water || !bed || !bed.TryGetComponent<MeshFilter>(out var filter) ||
                !filter.sharedMesh || !filter.sharedMesh.isReadable ||
                !water.TryGetComponent<MeshRenderer>(out var renderer) ||
                !renderer.sharedMaterial || !renderer.sharedMaterial.HasProperty("_ShelfDepth") ||
                renderer.sharedMaterial.GetFloat("_OpenSea") < 0.5f)
            {
                Debug.LogError("Bake requires Open Sea Grid and a readable Seabed mesh.");
                return;
            }
            var depth = Rasterize(filter.sharedMesh, water.transform.worldToLocalMatrix * bed.transform.localToWorldMatrix);
            var data = new Color[N * N];
            for (int z = 0; z < N; z++)
            for (int x = 0; x < N; x++)
            {
                int i = z * N + x;
                float dx = x > 0 && x < N - 1 ? (depth[i+1] - depth[i-1]) / (2 * Step) : 0;
                float dz = z > 0 && z < N - 1 ? (depth[i+N] - depth[i-N]) / (2 * Step) : 0;
                data[i] = new Color(depth[i], dx, dz, 1);
            }
            var material = renderer.sharedMaterial;
            string path = AssetDatabase.GetAssetPath(material);
            if (!path.StartsWith("Assets/") || !path.EndsWith(".mat"))
            {
                Debug.LogError("Save the open water material as a project asset before baking.");
                return;
            }
            path = path.Substring(0, path.Length - 4) + "_ShelfDepth.asset";
            var map = AssetDatabase.LoadAssetAtPath<Texture2D>(path);
            if (!map)
            {
                map = new Texture2D(N, N, TextureFormat.RGBAHalf, false, true)
                    { name = "Shelf depth and gradient", wrapMode = TextureWrapMode.Clamp, filterMode = FilterMode.Bilinear };
                AssetDatabase.CreateAsset(map, path);
            }
            map.SetPixels(data);
            map.Apply(false);
            EditorUtility.SetDirty(map);
            AssetDatabase.SaveAssetIfDirty(map);
            Undo.RecordObject(material, "Bind seabed depth");
            material.SetTexture("_ShelfDepth", map);
            material.SetFloat("_ShelfSpan", Span);
            if (material.GetFloat("_PropagationStrength") > 0 || material.GetTexture("_WavePath"))
            {
                string pathAsset = path.Replace("_ShelfDepth.asset", "_WavePath.asset");
                var baked = BeachPropagation.Bake(map, Span);
                var existing = AssetDatabase.LoadAssetAtPath<Texture2D>(pathAsset);
                if (existing)
                {
                    EditorUtility.CopySerialized(baked, existing);
                    Object.DestroyImmediate(baked);
                    baked = existing;
                    EditorUtility.SetDirty(existing);
                    AssetDatabase.SaveAssetIfDirty(existing);
                }
                else AssetDatabase.CreateAsset(baked, pathAsset);
                material.SetTexture("_WavePath", baked);
            }
            material.SetFloat("_ShoalingStrength", 1f);
            EditorUtility.SetDirty(material);
            AssetDatabase.SaveAssetIfDirty(material);
            if (water.TryGetComponent<WaterFoam>(out var foam)) foam.RebuildShore();
            SceneView.RepaintAll();
        }

        static float[] Rasterize(Mesh mesh, Matrix4x4 toWater)
        {
            var depth = new float[N * N];
            System.Array.Fill(depth, 100f);
            var v = mesh.vertices;
            for (int i = 0; i < v.Length; i++)
            {
                Vector3 p = toWater.MultiplyPoint3x4(v[i]);
                v[i] = new Vector3(p.x / Step + (N - 1) * 0.5f, -p.y, p.z / Step + (N - 1) * 0.5f);
            }
            var indices = mesh.triangles;
            for (int i = 0; i < indices.Length; i += 3)
            {
                Vector3 a = v[indices[i]], b = v[indices[i+1]], c = v[indices[i+2]];
                Vector3 lo = Vector3.Min(a, Vector3.Min(b,c)), hi = Vector3.Max(a, Vector3.Max(b,c));
                Vector3 e = b-a, f = c-a;
                float det = e.x * f.z - e.z * f.x;
                if (Mathf.Abs(det) < 1e-8f) continue;
                int x0 = Mathf.Max(0, Mathf.CeilToInt(lo.x)), x1 = Mathf.Min(N-1, Mathf.FloorToInt(hi.x));
                int z0 = Mathf.Max(0, Mathf.CeilToInt(lo.z)), z1 = Mathf.Min(N-1, Mathf.FloorToInt(hi.z));
                for (int z = z0; z <= z1; z++)
                for (int x = x0; x <= x1; x++)
                {
                    float s = ((x-a.x)*f.z - (z-a.z)*f.x) / det;
                    float t = ((z-a.z)*e.x - (x-a.x)*e.z) / det;
                    if (s < -1e-5f || t < -1e-5f || s+t > 1.00001f) continue;
                    int pixel = z*N+x;
                    depth[pixel] = Mathf.Min(depth[pixel], a.y + s*e.y + t*f.y);
                }
            }
            return depth;
        }
    }
}
