using UnityEngine;

namespace WaterRendering.Editor
{
    // Bed and exposed beach share the same vertices. Positive Z points inland.
    internal static class BeachProfile
    {
        static float Height(float x, float z, float offshore)
        {
            float coast = 6f + 1.65f * Mathf.Sin(x * 0.19f) + 0.44f * Mathf.Sin(x * 0.46f + 1f);
            float s = z - coast;
            float grade = 0.108f + 0.018f * Mathf.Sin(0.24f * x + 1f);
            float beach = Mathf.Min(s, 16f) * grade;
            float relief = Mathf.PerlinNoise(35f + x * 0.31f, 70f + z * 0.24f) - 0.5f;
            beach += relief * Mathf.SmoothStep(0.035f, 0.32f, Mathf.InverseLerp(1f, 12f, s));
            // Merge back into the original bed well offshore of the waterline.
            return Mathf.Lerp(offshore, beach, Mathf.SmoothStep(0, 1, Mathf.InverseLerp(-24f, -12f, s)));
        }

        public static Mesh Build(Mesh original)
        {
            var mesh = Object.Instantiate(original);
            mesh.name = "Beach and shelf";
            var v = mesh.vertices;
            var uv = new Vector2[v.Length];
            for (int i = 0; i < v.Length; i++)
            {
                Vector3 p = v[i];
                v[i].y = Height(p.x, p.z, p.y);
                uv[i] = new Vector2(p.x, p.z) / 12f;
            }
            mesh.vertices = v;
            mesh.uv = uv;
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mesh.RecalculateTangents();
            return mesh;
        }

        public static Texture2D Sand()
        {
            const int n = 1024;
            var texture = new Texture2D(n, n, TextureFormat.RGBA32, true)
                { name = "Fine beach sand", wrapMode = TextureWrapMode.Mirror, filterMode = FilterMode.Trilinear };
            var pixels = new Color32[n*n];
            var random = new System.Random(907);
            for (int i = 0; i < pixels.Length; i++)
            {
                float x = (i % n) * (12f/n), z = (i / n) * (12f/n);
                float bank = Mathf.PerlinNoise(x * 0.52f + 3f, z * 1.45f + 5f);
                float grain = (float)random.NextDouble();
                float ridges = Mathf.Sin(24f * z + 3f * x + 9f * bank);
                float shade = 0.80f + 0.16f * bank + 0.12f * grain + 0.018f * ridges;
                pixels[i] = new Color(0.98f * shade, 0.856f * shade, 0.695f * shade, 1);
            }
            texture.SetPixels32(pixels);
            texture.Apply(true, true);
            return texture;
        }
    }
}
