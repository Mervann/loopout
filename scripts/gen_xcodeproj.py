#!/usr/bin/env python3
"""Loopout.xcodeproj/project.pbxproj ve paylaşılan scheme'i üretir.

Neden betik? pbxproj'u elle düzenlemek hataya açık; dosya eklendiğinde bu betik
yeniden çalıştırılır. Üretilen dosyada Team ID, paket kimliği ya da kişisel yol
YOKTUR — bunlar Config/Base.xcconfig + Config/Local.xcconfig'ten gelir.

Kullanım:  python3 scripts/gen_xcodeproj.py
"""
import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = "Loopout"

# (klasör, [dosyalar]) — Loopout/ altı
SOURCES = [
    ("App", ["LoopoutApp.swift", "AppModel.swift", "AppInfo.swift", "Orientation.swift"]),
    ("Settings", ["FilterSettings.swift"]),
    ("Rules", ["Rules.swift"]),
    ("Web", ["WebSession.swift", "WebSetup.swift", "BridgeHandler.swift", "WebContainer.swift", "engine.js"]),
    ("Player", ["PlayerBridge.swift", "PlayerSettings.swift", "PlayerOverlay.swift", "MiniPlayer.swift", "player.js"]),
    ("UI", ["RootView.swift", "SplashView.swift", "SettingsView.swift"]),
]

def oid(*parts):
    return hashlib.sha1("/".join(parts).encode()).hexdigest()[:24].upper()

def ftype(name):
    if name.endswith(".swift"): return "sourcecode.swift"
    if name.endswith(".js"): return "sourcecode.javascript"
    if name.endswith(".xcassets"): return "folder.assetcatalog"
    if name.endswith(".xcconfig"): return "text.xcconfig"
    if name.endswith(".plist"): return "text.plist.xml"
    return "text"

file_refs, build_files, groups = [], [], []
sources_phase, resources_phase = [], []

def add_file(path_key, name):
    ref = oid("ref", path_key)
    file_refs.append(f'\t\t{ref} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype(name)}; path = {name}; sourceTree = "<group>"; }};')
    if name.endswith(".swift") or name.endswith(".js") or name.endswith(".xcassets"):
        bf = oid("bf", path_key)
        phase = "Sources" if name.endswith(".swift") else "Resources"
        build_files.append(f'\t\t{bf} /* {name} in {phase} */ = {{isa = PBXBuildFile; fileRef = {ref} /* {name} */; }};')
        (sources_phase if phase == "Sources" else resources_phase).append(f"\t\t\t\t{bf} /* {name} in {phase} */,")
    return ref

# Uygulama klasörü alt grupları
app_children = []
for folder, files in SOURCES:
    gid = oid("group", folder)
    kids = [f"\t\t\t\t{add_file(folder + '/' + f, f)} /* {f} */," for f in files]
    groups.append(f'\t\t{gid} /* {folder} */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n' + "\n".join(kids) +
                  f'\n\t\t\t);\n\t\t\tpath = {folder};\n\t\t\tsourceTree = "<group>";\n\t\t}};')
    app_children.append(f"\t\t\t\t{gid} /* {folder} */,")
assets = add_file("Assets.xcassets", "Assets.xcassets")
app_children.append(f"\t\t\t\t{assets} /* Assets.xcassets */,")
plist = add_file("Info.plist", "Info.plist")   # yalnızca referans; derleme aşamasına girmez
app_children.append(f"\t\t\t\t{plist} /* Info.plist */,")
app_group = oid("group", APP)
groups.append(f'\t\t{app_group} /* {APP} */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n' + "\n".join(app_children) +
              f'\n\t\t\t);\n\t\t\tpath = {APP};\n\t\t\tsourceTree = "<group>";\n\t\t}};')

# Config grubu
xcc = add_file("Config/Base.xcconfig", "Base.xcconfig")
cfg_group = oid("group", "Config")
groups.append(f'\t\t{cfg_group} /* Config */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t\t{xcc} /* Base.xcconfig */,\n'
              f'\t\t\t);\n\t\t\tpath = Config;\n\t\t\tsourceTree = "<group>";\n\t\t}};')

product = oid("product")
file_refs.append(f'\t\t{product} /* {APP}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {APP}.app; sourceTree = BUILT_PRODUCTS_DIR; }};')
products_group = oid("group", "Products")
groups.append(f'\t\t{products_group} /* Products */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t\t{product} /* {APP}.app */,\n'
              f'\t\t\t);\n\t\t\tname = Products;\n\t\t\tsourceTree = "<group>";\n\t\t}};')
main_group = oid("group", "main")
groups.append(f'\t\t{main_group} = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t\t{app_group} /* {APP} */,\n'
              f'\t\t\t\t{cfg_group} /* Config */,\n\t\t\t\t{products_group} /* Products */,\n\t\t\t);\n\t\t\tsourceTree = "<group>";\n\t\t}};')

P = {k: oid(k) for k in ["project", "target", "srcphase", "fwphase", "resphase",
                         "projcfglist", "tgtcfglist", "projdebug", "projrelease", "tgtdebug", "tgtrelease"]}

COMMON = """				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				GCC_NO_COMMON_BLOCKS = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				SDKROOT = iphoneos;
				SWIFT_VERSION = 5.0;"""

def proj_cfg(cid, name):
    extra = ("""				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_TESTABILITY = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				GCC_PREPROCESSOR_DEFINITIONS = (
					"DEBUG=1",
					"$(inherited)",
				);
				ONLY_ACTIVE_ARCH = YES;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";""" if name == "Debug" else
             """				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
				VALIDATE_PRODUCT = YES;""")
    return f"""		{cid} /* {name} */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
{COMMON}
{extra}
			}};
			name = {name};
		}};"""

def tgt_cfg(cid, name):
    return f"""		{cid} /* {name} */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {xcc} /* Base.xcconfig */;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_CFBundleDisplayName = {APP};
				INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO;
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.productivity";
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;
				INFOPLIST_FILE = {APP}/Info.plist;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = 1;
			}};
			name = {name};
		}};"""

pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(build_files)}
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(file_refs)}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{P['fwphase']} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
{chr(10).join(groups)}
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{P['target']} /* {APP} */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {P['tgtcfglist']} /* Build configuration list for PBXNativeTarget "{APP}" */;
			buildPhases = (
				{P['srcphase']} /* Sources */,
				{P['fwphase']} /* Frameworks */,
				{P['resphase']} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = {APP};
			productName = {APP};
			productReference = {product} /* {APP}.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{P['project']} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
			}};
			buildConfigurationList = {P['projcfglist']} /* Build configuration list for PBXProject "{APP}" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = tr;
			hasScannedForEncodings = 0;
			knownRegions = (
				tr,
				en,
				Base,
			);
			mainGroup = {main_group};
			productRefGroup = {products_group} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{P['target']} /* {APP} */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{P['resphase']} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(resources_phase)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{P['srcphase']} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(sources_phase)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
{proj_cfg(P['projdebug'], 'Debug')}
{proj_cfg(P['projrelease'], 'Release')}
{tgt_cfg(P['tgtdebug'], 'Debug')}
{tgt_cfg(P['tgtrelease'], 'Release')}
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{P['projcfglist']} /* Build configuration list for PBXProject "{APP}" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{P['projdebug']} /* Debug */,
				{P['projrelease']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{P['tgtcfglist']} /* Build configuration list for PBXNativeTarget "{APP}" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{P['tgtdebug']} /* Debug */,
				{P['tgtrelease']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {P['project']} /* Project object */;
}}
"""

# Paylaşılan scheme: Çalıştır = Release, hata ayıklayıcı BAĞLI DEĞİL
# (Debug + bağlı hata ayıklayıcıyla WKWebView belirgin şekilde yavaş hissettiriyor).
ref = f"""<BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{P['target']}"
               BuildableName = "{APP}.app"
               BlueprintName = "{APP}"
               ReferencedContainer = "container:{APP}.xcodeproj">
            </BuildableReference>"""
scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            {ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
   </TestAction>
   <LaunchAction
      buildConfiguration = "Release"
      selectedDebuggerIdentifier = ""
      selectedLauncherIdentifier = "Xcode.IDEFoundation.Launcher.PosixSpawn"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "NO">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""

workspace = """<?xml version="1.0" encoding="UTF-8"?>
<Workspace
   version = "1.0">
   <FileRef
      location = "self:">
   </FileRef>
</Workspace>
"""

proj = ROOT / f"{APP}.xcodeproj"
(proj / "xcshareddata" / "xcschemes").mkdir(parents=True, exist_ok=True)
(proj / "project.xcworkspace").mkdir(parents=True, exist_ok=True)
(proj / "project.pbxproj").write_text(pbx)
(proj / "xcshareddata" / "xcschemes" / f"{APP}.xcscheme").write_text(scheme)
(proj / "project.xcworkspace" / "contents.xcworkspacedata").write_text(workspace)
print("Yazıldı:", proj)
