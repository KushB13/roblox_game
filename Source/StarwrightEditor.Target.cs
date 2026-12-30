using UnrealBuildTool;

public class StarwrightEditorTarget : TargetRules
{
	public StarwrightEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("Starwright");
	}
}
