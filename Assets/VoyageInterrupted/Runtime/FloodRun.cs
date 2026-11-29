using UnityEngine;
using UnityEngine.Rendering;

namespace VoyageInterrupted
{
    public sealed class FloodRun : MonoBehaviour
    {
        private const float AlarmTime = 6f;
        private const float FloodDeadline = 52f;
        private const float UpperDeck = 3.6f;
        private const float MouseSensitivity = 2.2f;
        private static readonly Vector3 Spawn = new(0, 0.1f, -9);
        private static readonly Vector3 Exit = new(-3, UpperDeck, 8.5f);

        private enum Phase { Boarding, Flooding, Escaped, Lost }

        private Phase phase;
        private float elapsed;
        private Transform water;
        private GameObject gate;
        private CharacterController player;
        private Transform cameraRig;
        private float verticalSpeed;
        private float yaw;
        private float pitch;

        private void Awake()
        {
            MakeShip();
            ResetRun();
        }

        private void Update()
        {
            if (Input.GetKeyDown(KeyCode.Escape))
                ReleaseCursor();
            if (Input.GetMouseButtonDown(0) && Application.isFocused)
                CaptureCursor();
            if (Input.GetKeyDown(KeyCode.R))
                ResetRun();

            if (phase == Phase.Escaped || phase == Phase.Lost)
                return;

            float delta = Time.deltaTime;
            elapsed += delta;
            if (phase == Phase.Boarding && elapsed >= AlarmTime)
            {
                phase = Phase.Flooding;
                gate.SetActive(true);
                water.gameObject.SetActive(true);
            }

            if (Cursor.lockState == CursorLockMode.Locked)
            {
                yaw = Mathf.Repeat(yaw + Input.GetAxisRaw("Mouse X") * MouseSensitivity, 360f);
                pitch = Mathf.Clamp(pitch - Input.GetAxisRaw("Mouse Y") * MouseSensitivity, -80, 80);
                ApplyLook();
            }

            Vector3 input = Vector3.zero;
            if (Input.GetKey(KeyCode.W) || Input.GetKey(KeyCode.UpArrow)) input.z += 1;
            if (Input.GetKey(KeyCode.S) || Input.GetKey(KeyCode.DownArrow)) input.z -= 1;
            if (Input.GetKey(KeyCode.D) || Input.GetKey(KeyCode.RightArrow)) input.x += 1;
            if (Input.GetKey(KeyCode.A) || Input.GetKey(KeyCode.LeftArrow)) input.x -= 1;

            verticalSpeed = player.isGrounded ? -2f : verticalSpeed - 20f * delta;
            Vector3 movement = player.transform.TransformDirection(input.normalized) * 5.5f;
            player.Move((movement + Vector3.up * verticalSpeed) * delta);
            Vector3 position = player.transform.position;

            if (phase == Phase.Flooding)
            {
                float progress = Mathf.InverseLerp(AlarmTime, FloodDeadline, elapsed);
                float height = Mathf.Lerp(-0.1f, 2.8f, progress);
                water.position = new Vector3(0, height, 0);
                if (Vector3.Distance(position, Exit) < 1.6f)
                    phase = Phase.Escaped;
                else if (position.y < height - 0.85f || elapsed >= FloodDeadline)
                    phase = Phase.Lost;
            }

            if (position.y < -4f)
                phase = Phase.Lost;

            if (phase == Phase.Escaped || phase == Phase.Lost)
                ReleaseCursor();
        }

        private void ResetRun()
        {
            elapsed = 0;
            phase = Phase.Boarding;
            verticalSpeed = 0;
            player.enabled = false;
            player.transform.position = Spawn;
            player.enabled = true;
            yaw = 0;
            pitch = 0;
            ApplyLook();
            gate.SetActive(false);
            water.gameObject.SetActive(false);
        }

        private void ApplyLook()
        {
            player.transform.rotation = Quaternion.Euler(0, yaw, 0);
            cameraRig.localRotation = Quaternion.Euler(pitch, 0, 0);
        }

        private static void CaptureCursor()
        {
            Cursor.lockState = CursorLockMode.Locked;
            Cursor.visible = false;
        }

        private static void ReleaseCursor()
        {
            Cursor.lockState = CursorLockMode.None;
            Cursor.visible = true;
        }

        private void OnDisable() => ReleaseCursor();

        private void MakeShip()
        {
            Color deck = new(0.22f, 0.30f, 0.36f);
            Color wall = new(0.13f, 0.18f, 0.22f);
            Color route = new(0.78f, 0.53f, 0.22f);

            Box("Lower deck", new(0, -0.2f, 0), new(20, 0.4f, 23), deck);
            Box("Upper deck", new(0, UpperDeck - 0.2f, 6), new(20, 0.4f, 11), deck);
            Box("Port wall", new(-10.15f, 2.5f, 0), new(0.3f, 5, 23), wall);
            Box("Starboard wall", new(10.15f, 2.5f, 0), new(0.3f, 5, 23), wall);
            Box("Stern wall", new(0, 2.5f, -11.65f), new(20, 5, 0.3f), wall);
            Box("Bow wall", new(0, 2.5f, 11.65f), new(20, 5, 0.3f), wall);
            Box("Upper rail", new(3.45f, UpperDeck + 0.45f, 0.65f), new(4.1f, 0.9f, 0.16f), wall);
            Box("Upper rail", new(-5.7f, UpperDeck + 0.45f, 0.65f), new(8.6f, 0.9f, 0.16f), wall);

            Ramp("Central route", 0, 0.5f, route);
            Ramp("Starboard route", 7, 0.5f, route);
            // The closed gate spans the upper end of the central ramp.
            gate = Box("Emergency bulkhead", new(0, 4.45f, 0.8f), new(3.1f, 2.7f, 0.3f),
                new Color(0.66f, 0.17f, 0.12f));
            for (int i = 0; i < 4; i++)
                Box("Route marker", new(7, 0.016f, -10f + i), new(0.75f, 0.025f, 0.22f), route, false);

            Box("Muster point", Exit + new Vector3(0, 0.02f, 0), new(2.8f, 0.04f, 2.8f),
                new Color(0.28f, 0.68f, 0.39f), false);
            var boat = Resources.Load<GameObject>("Lifeboat");
            if (boat != null)
                Instantiate(boat, Exit + new Vector3(-3.3f, 0.08f, 0), Quaternion.identity, transform);

            water = Box("Flood visualization", new(0, 0, 0), new(19.9f, 0.10f, 22.9f),
                new Color(0.10f, 0.40f, 0.57f), false).transform;

            var avatar = new GameObject("Passenger");
            avatar.transform.SetParent(transform);
            player = avatar.AddComponent<CharacterController>();
            player.center = new Vector3(0, 0.9f, 0);
            player.height = 1.8f;
            player.radius = 0.34f;
            var coat = Box("Raincoat", new(0, 0.72f, 0), new(0.60f, 0.95f, 0.52f),
                new Color(0.94f, 0.69f, 0.19f), false);
            coat.transform.SetParent(avatar.transform, false);
            coat.GetComponent<Renderer>().shadowCastingMode = ShadowCastingMode.ShadowsOnly;
            var hood = Box("Hood", new(0, 1.45f, 0), new(0.48f, 0.43f, 0.43f),
                new Color(0.97f, 0.78f, 0.31f), false);
            hood.transform.SetParent(avatar.transform, false);
            hood.GetComponent<Renderer>().shadowCastingMode = ShadowCastingMode.ShadowsOnly;

            var view = new GameObject("First-person camera");
            view.transform.SetParent(avatar.transform, false);
            view.transform.localPosition = new Vector3(0, 1.62f, 0);
            var camera = view.AddComponent<Camera>();
            camera.clearFlags = CameraClearFlags.SolidColor;
            camera.backgroundColor = new Color(0.07f, 0.12f, 0.18f);
            camera.fieldOfView = 68;
            camera.nearClipPlane = 0.04f;
            cameraRig = view.transform;
            var sun = new GameObject("Deck lighting");
            sun.transform.SetParent(transform);
            sun.transform.rotation = Quaternion.Euler(55, -30, 0);
            var light = sun.AddComponent<Light>();
            light.type = LightType.Directional;
            light.intensity = 1.25f;
        }

        private void Ramp(string label, float x, float endZ, Color color)
        {
            const float span = 7f;
            const float thickness = 0.22f;
            float angle = Mathf.Atan2(UpperDeck, span) * Mathf.Rad2Deg;
            var ramp = Box(label, new(x, UpperDeck / 2, endZ - span / 2),
                new(2.8f, thickness, Mathf.Sqrt(span * span + UpperDeck * UpperDeck)), color);
            ramp.transform.rotation = Quaternion.Euler(-angle, 0, 0);
            ramp.transform.position -= ramp.transform.up * (thickness / 2);
        }

        private GameObject Box(string label, Vector3 position, Vector3 size, Color color, bool solid = true)
        {
            var box = GameObject.CreatePrimitive(PrimitiveType.Cube);
            box.name = label;
            box.transform.SetParent(transform);
            box.transform.position = position;
            box.transform.localScale = size;
            box.GetComponent<Renderer>().material.color = color;
            if (!solid)
                box.GetComponent<Collider>().enabled = false;
            return box;
        }

        private void OnGUI()
        {
            string objective = phase switch
            {
                Phase.Boarding => "Explore the lower deck.",
                Phase.Flooding => "Central route sealed. Use the starboard ramp and reach the lifeboat.",
                Phase.Escaped => "Evacuated. Press R to sail again.",
                _ => "The lower deck flooded. Press R to try again."
            };
            GUILayout.BeginArea(new Rect(18, 18, 440, 110), GUI.skin.box);
            GUILayout.Label("VOYAGE INTERRUPTED");
            GUILayout.Label(objective);
            if (phase == Phase.Flooding)
                GUILayout.Label($"Time left: {Mathf.CeilToInt(FloodDeadline - elapsed)} s");
            GUILayout.Label("WASD · move    Mouse · look    R · restart");
            GUILayout.Label("Click to capture the mouse. Escape to release it.");
            GUILayout.EndArea();
        }
    }
}
