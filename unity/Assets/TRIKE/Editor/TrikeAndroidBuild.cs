using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEditor.Build.Reporting;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using System.IO;
namespace TRIKE.Editor {
 public static class TrikeAndroidBuild {
  public static void Build(){
   Directory.CreateDirectory("Assets/TRIKE/Scenes");
   var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
   scene.name="TRIKE_Cuba_Prototype";
   var bootstrap=new GameObject("TRIKE_Prototype");bootstrap.AddComponent<TrikePrototypeBootstrap>();
   EditorSceneManager.SaveScene(scene,"Assets/TRIKE/Scenes/TRIKE_Cuba_Prototype.unity");
   EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene("Assets/TRIKE/Scenes/TRIKE_Cuba_Prototype.unity",true)};
   var urp=AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>("Assets/TRIKE/URP/TrikeURP.asset");\n   if(urp==null){Directory.CreateDirectory("Assets/TRIKE/URP");urp=ScriptableObject.CreateInstance<UniversalRenderPipelineAsset>();AssetDatabase.CreateAsset(urp,"Assets/TRIKE/URP/TrikeURP.asset");AssetDatabase.SaveAssets();}\n   GraphicsSettings.defaultRenderPipeline=urp;QualitySettings.renderPipeline=urp;\n   PlayerSettings.companyName="YEMG";PlayerSettings.productName="TRIKE - Isla en 3 ruedas";
   PlayerSettings.applicationIdentifier="com.yemg.trike";
   PlayerSettings.SetApplicationIdentifier(BuildTargetGroup.Android,"com.yemg.trike");
   PlayerSettings.Android.minSdkVersion=AndroidSdkVersions.AndroidApiLevel23;
   PlayerSettings.Android.targetSdkVersion=AndroidSdkVersions.AndroidApiLevelAuto;
   PlayerSettings.SetScriptingBackend(BuildTargetGroup.Android,ScriptingImplementation.IL2CPP);
   PlayerSettings.Android.targetArchitectures=AndroidArchitecture.ARM64|AndroidArchitecture.ARMv7;
   EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android,BuildTarget.Android);
   var report=BuildPipeline.BuildPlayer(new BuildPlayerOptions{scenes=new[]{"Assets/TRIKE/Scenes/TRIKE_Cuba_Prototype.unity"},locationPathName="Build/TRIKE-Unity-Prototype.apk",target=BuildTarget.Android,options=BuildOptions.None});
   if(report.summary.result!=BuildResult.Succeeded)throw new System.Exception("TRIKE Android build failed: "+report.summary.result);
  }
 }
}
