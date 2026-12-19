using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace WaterRendering.Editor
{
    // Bake once. All strips share their edges and use metres in object space.
    internal static class OpenSeaMesh
    {
        static float[] Axis(bool bed)
        {
            var positive = new List<float>();
            void Strip(int count, float step)
            {
                float start = positive.Count == 0 ? 0 : positive[positive.Count - 1];
                for (int i = 1; i <= count; ++i) positive.Add(start + step * i);
            }
            if (bed)
            {
                Strip(80, 0.25f);
                Strip(60, 1f);
            }
            else
            {
                Strip(96, 0.125f);
                Strip(48, 0.25f);
                Strip(64, 0.5f);
                Strip(32, 0.75f);
            }
            // Only the flat horizon extends beyond the 80 m wave region.
            for (int i = 1; i <= 16; i++) positive.Add(80 + 432f * i * i / 256f);
            var axis = new float[positive.Count * 2 + 1];
            for (int i = 0; i < positive.Count; i++)
            {
                axis[positive.Count + i + 1] = positive[i];
                axis[positive.Count - i - 1] = -positive[i];
            }
            return axis;
        }

        static float FloorHeight(float x, float z)
        {
            float bank = Mathf.PerlinNoise(14f + x * 0.085f, 21f + z * 0.085f);
            // Keep the shelf below grazing sightlines. A steep drop here produces
            // a hard depth discontinuity through the screen-space refraction.
            float shelf = Mathf.Sqrt(x * x + (z + 7f) * (z + 7f) + 9f) - 3f;
            float relief = Mathf.PerlinNoise(31f + x * 0.43f, 28f + z * 0.43f);
            return -1.16f - bank * 0.49f - relief * 0.09f - Mathf.Min(0.115f * shelf, 14f);
        }

        public static Mesh Build(bool bed)
        {
            float[] axis = Axis(bed);
            int n = axis.Length;
            var vertices = new Vector3[n * n];
            var uv = bed ? new Vector2[n * n] : null;
            var triangles = new int[6 * (n - 1) * (n - 1)];
            int t = 0;
            for (int j = 0; j < n; ++j)
            for (int i = 0; i < n; ++i)
            {
                int a = i + j * n;
                float x = axis[i], z = axis[j];
                vertices[a] = new Vector3(x, bed ? FloorHeight(x, z) : 0, z);
                if (bed) uv[a] = new Vector2(x, z) / 56f + Vector2.one * 0.5f;
                if (i == n - 1 || j == n - 1) continue;
                triangles[t++] = a;
                triangles[t++] = a + n;
                triangles[t++] = a + 1;
                triangles[t++] = a + 1;
                triangles[t++] = a + n;
                triangles[t++] = a + n + 1;
            }
            var mesh = new Mesh { name = bed ? "Sand Shelf" : "Open Sea", indexFormat = IndexFormat.UInt32 };
            mesh.vertices = vertices;
            mesh.triangles = triangles;
            if (bed)
            {
                mesh.uv = uv;
                mesh.RecalculateNormals();
                mesh.RecalculateTangents();
            }
            else mesh.bounds = new Bounds(Vector3.zero, new Vector3(1024, 6, 1024));
            return mesh;
        }

        // A single non-repeating albedo over the visible shelf. No per-frame noise.
        public static Texture2D Sand()
        {
            const int n = 1024;
            var tex = new Texture2D(n, n, TextureFormat.RGBA32, true)
                { name = "Shelf sand", wrapMode = TextureWrapMode.Mirror, filterMode = FilterMode.Trilinear };
            var pixels = new Color32[n * n];
            var light = new Color(0.94f, 0.84f, 0.64f);
            var dark = new Color(0.31f, 0.34f, 0.24f);
            for (int j = 0; j < n; j++)
            for (int i = 0; i < n; i++)
            {
                float x = (i + 0.5f) * (56f / n), z = (j + 0.5f) * (56f / n);
                float broad = Mathf.PerlinNoise(x * 0.21f, z * 0.21f);
                float fine = Mathf.PerlinNoise(x * 1.5f, z * 1.5f);
                float grain = Mathf.PerlinNoise(x * 8.2f, z * 8.2f);
                float silt = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0.5f, 0.79f,
                    0.65f * broad + 0.24f * fine + 0.11f * grain));
                float ripple = Mathf.Sin(16f * z + 3f * x + 7f * fine + 11f * broad);
                Color c = Color.Lerp(light, dark, silt) * (0.89f + 0.18f * grain + 0.045f * ripple);
                c.a = 1;
                pixels[j * n + i] = c;
            }
            tex.SetPixels32(pixels);
            tex.Apply(true, true);
            return tex;
        }
    }
}
