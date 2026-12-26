using UnityEngine;

namespace WaterRendering
{
    // Contact against the mean water plane. Publish only active events per renderer.
    [RequireComponent(typeof(MeshRenderer)), DisallowMultipleComponent]
    public sealed class WaterInteraction : MonoBehaviour
    {
        public Collider[] sources = System.Array.Empty<Collider>();
        const int Capacity = 12;
        readonly Vector4[] pulses = new Vector4[Capacity];
        MaterialPropertyBlock block;
        MeshRenderer surface;
        Vector3[] last;
        bool[] touching;
        int count;
        bool published;

        void OnEnable()
        {
            block = new MaterialPropertyBlock();
            surface = GetComponent<MeshRenderer>();
            count = 0;
            ResetSources();
        }

        void ResetSources()
        {
            last = new Vector3[sources.Length];
            touching = new bool[sources.Length];
        }

        public void Emit(Vector3 worldPosition, float strength = 1)
        {
            if (!isActiveAndEnabled || strength <= 0) return;
            var p = transform.InverseTransformPoint(worldPosition);
            if (count == Capacity)
            {
                System.Array.Copy(pulses,1,pulses,0,Capacity-1);
                count--;
            }
            pulses[count++] = new Vector4(p.x,p.z,Time.time,Mathf.Min(2,strength));
        }

        void LateUpdate()
        {
            if (last.Length != sources.Length) ResetSources();
            for (int i=0; i<sources.Length; i++)
            {
                var c = sources[i];
                if (!c || !c.enabled || !c.gameObject.activeInHierarchy ||
                    c.bounds.min.y > transform.position.y || c.bounds.max.y < transform.position.y)
                {
                    touching[i] = false;
                    continue;
                }
                var p = c.bounds.center;
                if (!touching[i] || (p-last[i]).sqrMagnitude >= 0.0625f)
                {
                    Emit(p,touching[i] ? 0.48f : 1);
                    touching[i] = true;
                    last[i] = p;
                }
            }
            while (count > 0 && Time.time-pulses[0].z >= 2)
                System.Array.Copy(pulses,1,pulses,0,--count);
            if (count > 0 || published) Publish();
        }

        void Publish()
        {
            surface.GetPropertyBlock(block);
            block.SetFloat("_ContactCount",count);
            if (count > 0) block.SetVectorArray("_Contacts",pulses);
            surface.SetPropertyBlock(block);
            published = count > 0;
        }

        void OnDisable()
        {
            count = 0;
            if (surface && published) Publish();
        }
    }
}
