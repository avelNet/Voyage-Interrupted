using System;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace VoyageInterrupted
{
    public static class PrototypeScene
    {
        private const string ScenePath = "Assets/VoyageInterrupted/Prototype.unity";

        [MenuItem("Voyage Interrupted/Open Prototype")]
        public static void Open()
        {
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())
                return;
            if (AssetDatabase.LoadAssetAtPath<SceneAsset>(ScenePath) != null)
            {
                EditorSceneManager.OpenScene(ScenePath);
                return;
            }

            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene);
            new GameObject("Flood run").AddComponent<FloodRun>();
            if (!EditorSceneManager.SaveScene(scene, ScenePath))
                throw new InvalidOperationException("Could not save the prototype scene.");
        }
    }
}
