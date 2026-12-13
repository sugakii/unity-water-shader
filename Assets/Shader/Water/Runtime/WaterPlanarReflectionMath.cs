using UnityEngine;

namespace WaterRendering
{
    // 只负责反射平面的数学计算，不管理相机或纹理资源。
    public static class WaterPlanarReflectionMath
    {
        public static Matrix4x4 ReflectionMatrix(Vector3 normal, Vector3 point)
        {
            normal.Normalize();
            float d = -Vector3.Dot(normal, point);
            Matrix4x4 matrix = Matrix4x4.identity;
            for (int row = 0; row < 3; row++)
            {
                for (int column = 0; column < 3; column++)
                    matrix[row, column] -= 2f * normal[row] * normal[column];
                matrix[row, 3] = -2f * d * normal[row];
            }
            return matrix;
        }

        public static Vector4 CameraClipPlane(
            Matrix4x4 worldToCamera, Vector3 normal, Vector3 point, float offset)
        {
            Vector3 cameraPoint = worldToCamera.MultiplyPoint(point + normal * offset);
            Vector3 cameraNormal = worldToCamera.MultiplyVector(normal).normalized;
            return new Vector4(cameraNormal.x, cameraNormal.y, cameraNormal.z,
                -Vector3.Dot(cameraPoint, cameraNormal));
        }
    }
}
