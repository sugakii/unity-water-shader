using UnityEngine;
using UnityEngine.Rendering;

namespace WaterRendering
{
    // Runtime only: the saved mesh and the coastline stay in their original frame.
    [RequireComponent(typeof(MeshFilter),typeof(MeshRenderer)), DisallowMultipleComponent]
    public sealed class WaterOceanLOD : MonoBehaviour
    {
        MeshFilter filter;
        MeshRenderer surface;
        Mesh original;
        readonly Mesh[] grids = new Mesh[3];
        MaterialPropertyBlock block;
        int level;

        void OnEnable()
        {
            block = new MaterialPropertyBlock();
            filter = GetComponent<MeshFilter>();
            surface = GetComponent<MeshRenderer>();
            original = filter.sharedMesh;
            if (!original || !surface.sharedMaterial ||
                !surface.sharedMaterial.HasProperty("_OpenSea") || surface.sharedMaterial.GetFloat("_OpenSea") < 0.5f)
            {
                enabled = false;
                return;
            }
            RenderPipelineManager.beginCameraRendering += Follow;
        }

        static float Axis(int i)
        {
            int n = Mathf.Abs(i);
            float d = n <= 96 ? n*0.125f : n <= 144 ? 12+(n-96)*0.25f :
                n <= 208 ? 24+(n-144)*0.5f : n <= 240 ? 56+(n-208)*0.75f :
                80+432*(n-240)*(n-240)/256f;
            return i<0 ? -d : d;
        }

        static Mesh Build(int step)
        {
            int n = 512/step+1;
            var vertices = new Vector3[n*n];
            var indices = new int[6*(n-1)*(n-1)];
            int t = 0;
            for (int z=0;z<n;z++)
            for (int x=0;x<n;x++)
            {
                int i = x+z*n;
                vertices[i] = new Vector3(Axis(x*step-256),0,Axis(z*step-256));
                if (x==n-1 || z==n-1) continue;
                indices[t++]=i; indices[t++]=i+n; indices[t++]=i+1;
                indices[t++]=i+1; indices[t++]=i+n; indices[t++]=i+n+1;
            }
            var grid = new Mesh {name="Ocean stride "+step, hideFlags=HideFlags.HideAndDontSave,
                indexFormat=IndexFormat.UInt32, vertices=vertices, triangles=indices};
            grid.bounds = new Bounds(Vector3.zero,new Vector3(1024,12,1024));
            grid.UploadMeshData(true);
            return grid;
        }

        void Follow(ScriptableRenderContext context, Camera camera)
        {
            if (camera.cameraType != CameraType.Game && camera.cameraType != CameraType.SceneView) return;
            Vector3 eye = transform.InverseTransformPoint(camera.transform.position);
            float h = Mathf.Abs(eye.y);
            if (h>66) level=2;
            else if (h<18) level=0;
            else if (h>24 && h<54) level=1;
            else if (level==2 && h<54 || level==0 && h>24) level=1;
            int stride = 1<<level;
            if (!grids[level]) grids[level]=Build(stride);
            if (filter.sharedMesh != grids[level]) filter.sharedMesh=grids[level];
            float step = stride*0.125f;
            var center = new Vector3(Mathf.Round(eye.x/step)*step,0,Mathf.Round(eye.z/step)*step);
            float extent = Mathf.Max(512,camera.farClipPlane*1.1f);
            surface.localBounds = new Bounds(center,new Vector3(extent*2,16,extent*2));
            surface.GetPropertyBlock(block);
            block.SetVector("_OceanGrid",new Vector4(center.x,center.z,extent-512,stride));
            surface.SetPropertyBlock(block);
        }

        void OnDisable()
        {
            RenderPipelineManager.beginCameraRendering -= Follow;
            if (!surface || !filter || !grids[0] && !grids[1] && !grids[2]) return;
            filter.sharedMesh=original;
            surface.ResetLocalBounds();
            surface.GetPropertyBlock(block);
            block.SetVector("_OceanGrid",Vector4.zero);
            surface.SetPropertyBlock(block);
            foreach (var m in grids)
            {
                if (!m) continue;
                if (Application.isPlaying) Destroy(m);
                else DestroyImmediate(m);
            }
        }
    }
}
