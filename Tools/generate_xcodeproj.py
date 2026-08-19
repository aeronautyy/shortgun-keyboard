#!/usr/bin/env python3
"""
Generates ShotGunKeyboard.xcodeproj from the contents of the source tree.

    python3 Tools/generate_xcodeproj.py

Writing the project file from a script keeps it reproducible and makes adding a
source file a one-command affair instead of a merge conflict. Object IDs are
derived from a hash of each path, so regenerating produces a stable diff.

Author: Adeel Ahsan — https://aeronautyy.com
"""

import hashlib
import os
import re
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_NAME = "ShotGunKeyboard"
PRODUCT_NAME = "ShotGun Keyboard"
BUNDLE_ID = "com.forzuna.ShotGunKeyboard"
DEPLOYMENT_TARGET = "13.0"
MARKETING_VERSION = "1.0"
BUILD_VERSION = "1"

SOURCE_GROUPS = ["App", "Core", "Audio", "UI"]


def detect_signing():
    """Pick the best local code-signing identity.

    This matters more than it looks: macOS frequently refuses to honour an
    Accessibility grant for an ad-hoc signed app, which is exactly the
    permission this app lives or dies by. A real certificate gives the bundle a
    stable designated requirement (identifier + team), so the grant sticks and
    survives rebuilds. Falls back to ad-hoc if nothing is installed.

    Override with SGK_CODE_SIGN_IDENTITY / SGK_DEVELOPMENT_TEAM.
    """
    forced = os.environ.get("SGK_CODE_SIGN_IDENTITY")
    if forced:
        return forced, os.environ.get("SGK_DEVELOPMENT_TEAM", "")

    try:
        out = subprocess.run(["security", "find-identity", "-v", "-p", "codesigning"],
                             capture_output=True, text=True, timeout=10).stdout
    except Exception:
        return "-", ""

    # Developer ID is the most portable; Apple Development is fine locally.
    # The *full* identity string is used rather than the generic name, because
    # the generic "Apple Development" resolves to "Mac Development", which is a
    # different certificate type and usually is not installed.
    for prefix in ("Developer ID Application", "Apple Development", "Mac Developer"):
        match = re.search(r'"(%s: [^"]*)"' % prefix, out)
        if match:
            return match.group(1), team_of(match.group(1))

    return "-", ""


def team_of(identity):
    """Read the Team ID out of a certificate's subject.

    It lives in the OU field. The identifier in parentheses at the end of the
    certificate's common name looks like a Team ID but is not one — using it
    makes Xcode reject the certificate as belonging to another team.
    """
    try:
        pem = subprocess.run(["security", "find-certificate", "-c", identity, "-p"],
                             capture_output=True, text=True, timeout=10).stdout
        subject = subprocess.run(["openssl", "x509", "-noout", "-subject"],
                                 input=pem, capture_output=True, text=True, timeout=10).stdout
    except Exception:
        return ""
    match = re.search(r"OU\s*=\s*([A-Z0-9]+)", subject)
    return match.group(1) if match else ""


def oid(key):
    return hashlib.md5(key.encode()).hexdigest()[:24].upper()


def swift_files(group):
    directory = os.path.join(ROOT, PROJECT_NAME, group)
    if not os.path.isdir(directory):
        return []
    return sorted(f for f in os.listdir(directory) if f.endswith(".swift"))


def main():
    # ---------------------------------------------------------- gather inputs
    sources = []           # (group, filename, path_in_project)
    for group in SOURCE_GROUPS:
        for name in swift_files(group):
            sources.append((group, name, "%s/%s/%s" % (PROJECT_NAME, group, name)))

    resources = [
        ("Assets.xcassets", "%s/Resources/Assets.xcassets" % PROJECT_NAME, "folder.assetcatalog"),
        ("Sounds", "%s/Resources/Sounds" % PROJECT_NAME, "folder"),
    ]

    proj_id = oid("project")
    target_id = oid("target")
    product_id = oid("product")
    main_group = oid("group:main")
    products_group = oid("group:products")
    app_group = oid("group:app")
    resources_group = oid("group:resources")
    sources_phase = oid("phase:sources")
    frameworks_phase = oid("phase:frameworks")
    resources_phase = oid("phase:resources")
    project_cfg_list = oid("cfglist:project")
    target_cfg_list = oid("cfglist:target")
    info_plist_id = oid("file:Info.plist")
    entitlements_id = oid("file:entitlements")

    lines = []
    add = lines.append

    add("// !$*UTF8*$!")
    add("{")
    add("\tarchiveVersion = 1;")
    add("\tclasses = {")
    add("\t};")
    add("\tobjectVersion = 56;")
    add("\tobjects = {")

    # ------------------------------------------------------------ PBXBuildFile
    add("\n/* Begin PBXBuildFile section */")
    for _, name, path in sources:
        add("\t\t%s /* %s in Sources */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };"
            % (oid("build:" + path), name, oid("file:" + path), name))
    for name, path, _ in resources:
        add("\t\t%s /* %s in Resources */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };"
            % (oid("build:" + path), name, oid("file:" + path), name))
    add("/* End PBXBuildFile section */")

    # -------------------------------------------------------- PBXFileReference
    add("\n/* Begin PBXFileReference section */")
    add('\t\t%s /* %s.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; '
        'includeInIndex = 0; path = "%s.app"; sourceTree = BUILT_PRODUCTS_DIR; };'
        % (product_id, PRODUCT_NAME, PRODUCT_NAME))
    for _, name, path in sources:
        add("\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; "
            "path = %s; sourceTree = \"<group>\"; };" % (oid("file:" + path), name, name))
    for name, path, kind in resources:
        add("\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = %s; "
            "path = %s; sourceTree = \"<group>\"; };" % (oid("file:" + path), name, kind, name))
    add("\t\t%s /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; "
        "path = Info.plist; sourceTree = \"<group>\"; };" % info_plist_id)
    add("\t\t%s /* %s.entitlements */ = {isa = PBXFileReference; "
        "lastKnownFileType = text.plist.entitlements; path = %s.entitlements; "
        "sourceTree = \"<group>\"; };" % (entitlements_id, PROJECT_NAME, PROJECT_NAME))
    add("/* End PBXFileReference section */")

    # ------------------------------------------------------------- PBXGroup
    add("\n/* Begin PBXGroup section */")

    add("\t\t%s = {" % main_group)
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add("\t\t\t\t%s /* %s */," % (app_group, PROJECT_NAME))
    add("\t\t\t\t%s /* Products */," % products_group)
    add("\t\t\t);")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add("\t\t%s /* Products */ = {" % products_group)
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add("\t\t\t\t%s /* %s.app */," % (product_id, PRODUCT_NAME))
    add("\t\t\t);")
    add("\t\t\tname = Products;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add("\t\t%s /* %s */ = {" % (app_group, PROJECT_NAME))
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for group in SOURCE_GROUPS:
        if swift_files(group):
            add("\t\t\t\t%s /* %s */," % (oid("group:" + group), group))
    add("\t\t\t\t%s /* Resources */," % resources_group)
    add("\t\t\t\t%s /* Info.plist */," % info_plist_id)
    add("\t\t\t\t%s /* %s.entitlements */," % (entitlements_id, PROJECT_NAME))
    add("\t\t\t);")
    add("\t\t\tpath = %s;" % PROJECT_NAME)
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    for group in SOURCE_GROUPS:
        files = swift_files(group)
        if not files:
            continue
        add("\t\t%s /* %s */ = {" % (oid("group:" + group), group))
        add("\t\t\tisa = PBXGroup;")
        add("\t\t\tchildren = (")
        for name in files:
            path = "%s/%s/%s" % (PROJECT_NAME, group, name)
            add("\t\t\t\t%s /* %s */," % (oid("file:" + path), name))
        add("\t\t\t);")
        add("\t\t\tpath = %s;" % group)
        add("\t\t\tsourceTree = \"<group>\";")
        add("\t\t};")

    add("\t\t%s /* Resources */ = {" % resources_group)
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for name, path, _ in resources:
        add("\t\t\t\t%s /* %s */," % (oid("file:" + path), name))
    add("\t\t\t);")
    add("\t\t\tpath = Resources;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")
    add("/* End PBXGroup section */")

    # -------------------------------------------------------- PBXNativeTarget
    add("\n/* Begin PBXNativeTarget section */")
    add("\t\t%s /* %s */ = {" % (target_id, PROJECT_NAME))
    add("\t\t\tisa = PBXNativeTarget;")
    add("\t\t\tbuildConfigurationList = %s;" % target_cfg_list)
    add("\t\t\tbuildPhases = (")
    add("\t\t\t\t%s /* Sources */," % sources_phase)
    add("\t\t\t\t%s /* Frameworks */," % frameworks_phase)
    add("\t\t\t\t%s /* Resources */," % resources_phase)
    add("\t\t\t);")
    add("\t\t\tbuildRules = (")
    add("\t\t\t);")
    add("\t\t\tdependencies = (")
    add("\t\t\t);")
    add("\t\t\tname = %s;" % PROJECT_NAME)
    add("\t\t\tproductName = %s;" % PROJECT_NAME)
    add("\t\t\tproductReference = %s /* %s.app */;" % (product_id, PRODUCT_NAME))
    add("\t\t\tproductType = \"com.apple.product-type.application\";")
    add("\t\t};")
    add("/* End PBXNativeTarget section */")

    # -------------------------------------------------------------- PBXProject
    add("\n/* Begin PBXProject section */")
    add("\t\t%s /* Project object */ = {" % proj_id)
    add("\t\t\tisa = PBXProject;")
    add("\t\t\tattributes = {")
    add("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    add("\t\t\t\tLastSwiftUpdateCheck = 1600;")
    add("\t\t\t\tLastUpgradeCheck = 1600;")
    add("\t\t\t\tTargetAttributes = {")
    add("\t\t\t\t\t%s = {" % target_id)
    add("\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;")
    add("\t\t\t\t\t};")
    add("\t\t\t\t};")
    add("\t\t\t};")
    add("\t\t\tbuildConfigurationList = %s;" % project_cfg_list)
    add("\t\t\tdevelopmentRegion = en;")
    add("\t\t\thasScannedForEncodings = 0;")
    add("\t\t\tknownRegions = (")
    add("\t\t\t\ten,")
    add("\t\t\t\tBase,")
    add("\t\t\t);")
    add("\t\t\tmainGroup = %s;" % main_group)
    add("\t\t\tproductRefGroup = %s /* Products */;" % products_group)
    add("\t\t\tprojectDirPath = \"\";")
    add("\t\t\tprojectRoot = \"\";")
    add("\t\t\ttargets = (")
    add("\t\t\t\t%s /* %s */," % (target_id, PROJECT_NAME))
    add("\t\t\t);")
    add("\t\t};")
    add("/* End PBXProject section */")

    # ------------------------------------------------------------ build phases
    add("\n/* Begin PBXResourcesBuildPhase section */")
    add("\t\t%s /* Resources */ = {" % resources_phase)
    add("\t\t\tisa = PBXResourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    for name, path, _ in resources:
        add("\t\t\t\t%s /* %s in Resources */," % (oid("build:" + path), name))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXResourcesBuildPhase section */")

    add("\n/* Begin PBXSourcesBuildPhase section */")
    add("\t\t%s /* Sources */ = {" % sources_phase)
    add("\t\t\tisa = PBXSourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    for _, name, path in sources:
        add("\t\t\t\t%s /* %s in Sources */," % (oid("build:" + path), name))
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXSourcesBuildPhase section */")

    add("\n/* Begin PBXFrameworksBuildPhase section */")
    add("\t\t%s /* Frameworks */ = {" % frameworks_phase)
    add("\t\t\tisa = PBXFrameworksBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXFrameworksBuildPhase section */")

    # -------------------------------------------------------- build settings
    project_common = [
        ("ALWAYS_SEARCH_USER_PATHS", "NO"),
        ("ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS", "YES"),
        ("CLANG_ANALYZER_NONNULL", "YES"),
        ("CLANG_ENABLE_MODULES", "YES"),
        ("CLANG_ENABLE_OBJC_ARC", "YES"),
        ("COPY_PHASE_STRIP", "NO"),
        ("ENABLE_STRICT_OBJC_MSGSEND", "YES"),
        ("GCC_NO_COMMON_BLOCKS", "YES"),
        ("LOCALIZATION_PREFERS_STRING_CATALOGS", "YES"),
        ("MACOSX_DEPLOYMENT_TARGET", DEPLOYMENT_TARGET),
        ("MTL_FAST_MATH", "YES"),
        ("SDKROOT", "macosx"),
        ("SWIFT_EMIT_LOC_STRINGS", "YES"),
        ("SWIFT_VERSION", "5.0"),
    ]
    project_debug = project_common + [
        ("DEBUG_INFORMATION_FORMAT", "dwarf"),
        ("ENABLE_TESTABILITY", "YES"),
        ("GCC_OPTIMIZATION_LEVEL", "0"),
        ("GCC_PREPROCESSOR_DEFINITIONS", "(\n\t\t\t\t\t\"DEBUG=1\",\n\t\t\t\t\t\"$(inherited)\",\n\t\t\t\t)"),
        ("MTL_ENABLE_DEBUG_INFO", "INCLUDE_SOURCE"),
        ("ONLY_ACTIVE_ARCH", "YES"),
        ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "\"DEBUG $(inherited)\""),
        ("SWIFT_OPTIMIZATION_LEVEL", "\"-Onone\""),
    ]
    project_release = project_common + [
        ("DEBUG_INFORMATION_FORMAT", "\"dwarf-with-dsym\""),
        ("ENABLE_NS_ASSERTIONS", "NO"),
        ("MTL_ENABLE_DEBUG_INFO", "NO"),
        ("SWIFT_COMPILATION_MODE", "wholemodule"),
        ("SWIFT_OPTIMIZATION_LEVEL", "\"-O\""),
        ("VALIDATE_PRODUCT", "YES"),
    ]

    identity, team = detect_signing()
    print("Signing with: %s%s"
          % (identity if identity != "-" else "ad-hoc (no certificate found)",
             " [team %s]" % team if team else ""))

    target_common = [
        ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"),
        ("CODE_SIGN_ENTITLEMENTS", "%s/%s.entitlements" % (PROJECT_NAME, PROJECT_NAME)),
        ("CODE_SIGN_IDENTITY", '"%s"' % identity),
        ("CODE_SIGN_STYLE", "Manual"),
        ("COMBINE_HIDPI_IMAGES", "YES"),
        ("CURRENT_PROJECT_VERSION", BUILD_VERSION),
        ("DEVELOPMENT_TEAM", '"%s"' % team),
        ("ENABLE_APP_SANDBOX", "NO"),
        ("ENABLE_HARDENED_RUNTIME", "YES"),
        ("ENABLE_PREVIEWS", "YES"),
        ("GENERATE_INFOPLIST_FILE", "NO"),
        ("INFOPLIST_FILE", "%s/Info.plist" % PROJECT_NAME),
        ("LD_RUNPATH_SEARCH_PATHS", "(\n\t\t\t\t\t\"$(inherited)\",\n\t\t\t\t\t\"@executable_path/../Frameworks\",\n\t\t\t\t)"),
        ("MARKETING_VERSION", MARKETING_VERSION),
        ("PRODUCT_BUNDLE_IDENTIFIER", BUNDLE_ID),
        ("PRODUCT_NAME", "\"%s\"" % PRODUCT_NAME),
        ("PROVISIONING_PROFILE_SPECIFIER", "\"\""),
        ("SWIFT_EMIT_LOC_STRINGS", "YES"),
    ]

    def settings_block(pairs):
        out = []
        for key, value in pairs:
            out.append("\t\t\t\t%s = %s;" % (key, value))
        return out

    add("\n/* Begin XCBuildConfiguration section */")
    for name, pairs, cfg_key in [
        ("Debug", project_debug, "cfg:project:debug"),
        ("Release", project_release, "cfg:project:release"),
    ]:
        add("\t\t%s /* %s */ = {" % (oid(cfg_key), name))
        add("\t\t\tisa = XCBuildConfiguration;")
        add("\t\t\tbuildSettings = {")
        lines.extend(settings_block(pairs))
        add("\t\t\t};")
        add("\t\t\tname = %s;" % name)
        add("\t\t};")

    for name, cfg_key in [("Debug", "cfg:target:debug"), ("Release", "cfg:target:release")]:
        add("\t\t%s /* %s */ = {" % (oid(cfg_key), name))
        add("\t\t\tisa = XCBuildConfiguration;")
        add("\t\t\tbuildSettings = {")
        lines.extend(settings_block(target_common))
        add("\t\t\t};")
        add("\t\t\tname = %s;" % name)
        add("\t\t};")
    add("/* End XCBuildConfiguration section */")

    add("\n/* Begin XCConfigurationList section */")
    for list_id, label, debug_key, release_key in [
        (project_cfg_list, "PBXProject \"%s\"" % PROJECT_NAME, "cfg:project:debug", "cfg:project:release"),
        (target_cfg_list, "PBXNativeTarget \"%s\"" % PROJECT_NAME, "cfg:target:debug", "cfg:target:release"),
    ]:
        add("\t\t%s /* Build configuration list for %s */ = {" % (list_id, label))
        add("\t\t\tisa = XCConfigurationList;")
        add("\t\t\tbuildConfigurations = (")
        add("\t\t\t\t%s /* Debug */," % oid(debug_key))
        add("\t\t\t\t%s /* Release */," % oid(release_key))
        add("\t\t\t);")
        add("\t\t\tdefaultConfigurationIsVisible = 0;")
        add("\t\t\tdefaultConfigurationName = Release;")
        add("\t\t};")
    add("/* End XCConfigurationList section */")

    add("\t};")
    add("\trootObject = %s /* Project object */;" % proj_id)
    add("}")

    # ------------------------------------------------------------------ write
    proj_dir = os.path.join(ROOT, "%s.xcodeproj" % PROJECT_NAME)
    os.makedirs(proj_dir, exist_ok=True)
    with open(os.path.join(proj_dir, "project.pbxproj"), "w") as f:
        f.write("\n".join(lines) + "\n")

    write_scheme(proj_dir, target_id, product_id)
    print("Wrote %s (%d sources, %d resources)"
          % (proj_dir, len(sources), len(resources)))


def write_scheme(proj_dir, target_id, product_id):
    scheme_dir = os.path.join(proj_dir, "xcshareddata", "xcschemes")
    os.makedirs(scheme_dir, exist_ok=True)
    scheme = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target}"
               BuildableName = "{product}.app"
               BlueprintName = "{name}"
               ReferencedContainer = "container:{name}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target}"
            BuildableName = "{product}.app"
            BlueprintName = "{name}"
            ReferencedContainer = "container:{name}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target}"
            BuildableName = "{product}.app"
            BlueprintName = "{name}"
            ReferencedContainer = "container:{name}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
""".format(target=target_id, product=PRODUCT_NAME, name=PROJECT_NAME)
    with open(os.path.join(scheme_dir, "%s.xcscheme" % PROJECT_NAME), "w") as f:
        f.write(scheme)


if __name__ == "__main__":
    main()
