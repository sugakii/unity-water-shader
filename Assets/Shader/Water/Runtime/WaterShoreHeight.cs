using UnityEngine;

namespace WaterRendering
{
    // Static top-down collider heights relative to still water. Extra texels cover walls
    // just outside the mesh. No scene raycasts during the simulation.
    internal static class WaterShoreHeight
    {
        public const int Padding = 8;

        public static Texture2D Bake(Transform water, Bounds bounds, Collider[] shores, int resolution)
        {
            int width = resolution + 2 * Padding;
            float[] heights = new float[width * width];
            System.Array.Fill(heights, -1000f);
            float seaLevel = water.position.y;
            Vector3 dx = water.TransformVector(Vector3.right * (bounds.size.x / resolution));
            Vector3 dz = water.TransformVector(Vector3.forward * (bounds.size.z / resolution));
            Vector3 first = water.TransformPoint(bounds.min.x, 0, bounds.min.z) + (0.5f - Padding) * (dx + dz);
            foreach (var shore in shores)
            {
                if (!shore || !shore.enabled || shore.isTrigger || !shore.gameObject.activeInHierarchy ||
                    shore.transform == water) continue;
                Bounds box = shore.bounds;
                if (box.max.y < seaLevel - 2f) continue;
                for (int z = 0; z < width; z++)
                for (int x = 0; x < width; x++)
                {
                    Vector3 p = first + x * dx + z * dz;
                    if (p.x < box.min.x || p.x > box.max.x || p.z < box.min.z || p.z > box.max.z) continue;
                    p.y = box.max.y + 1f;
                    if (shore.Raycast(new Ray(p, Vector3.down), out var hit, box.size.y + 2f))
                    {
                        int index = x + width * z;
                        heights[index] = Mathf.Max(heights[index], hit.point.y - seaLevel);
                    }
                }
            }
            var map = new Texture2D(width, width, TextureFormat.RFloat, false, true)
            {
                name = "Static shore heights", hideFlags = HideFlags.HideAndDontSave,
                filterMode = FilterMode.Point, wrapMode = TextureWrapMode.Clamp
            };
            map.SetPixelData(heights, 0);
            map.Apply(false, true);
            return map;
        }
    }
}
