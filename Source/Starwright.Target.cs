using UnrealBuildTool;

public class StarwrightTarget : TargetRules
{
	public StarwrightTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("Starwright");
	}
}
