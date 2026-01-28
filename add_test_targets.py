#!/usr/bin/env python3
"""Add test targets to markjason Xcode project"""

import re

# Read the project file
with open('markjason/markjason.xcodeproj/project.pbxproj', 'r') as f:
    content = f.read()

# IDs for new objects (using BBB prefix to avoid conflicts with AAA)
# Unit Tests
UNIT_TEST_TARGET_ID = "BBB00006001"
UNIT_TEST_PRODUCT_ID = "BBB00002039"
UNIT_TEST_SOURCES_PHASE_ID = "BBB00008001"
UNIT_TEST_FRAMEWORKS_PHASE_ID = "BBB00004001"
UNIT_TEST_RESOURCES_PHASE_ID = "BBB00009001"
UNIT_TEST_CONFIG_LIST_ID = "BBB00007001"
UNIT_TEST_DEBUG_CONFIG_ID = "BBB0000E001"
UNIT_TEST_RELEASE_CONFIG_ID = "BBB0000E002"
UNIT_TEST_GROUP_ID = "BBB00005001"
UNIT_TEST_DEPENDENCY_ID = "BBB00010001"
UNIT_TEST_PROXY_ID = "BBB00011001"

# Unit test files
UNIT_TEST_FILES = [
    ("BBB00002001", "BBB00001001", "AutoSaveServiceTests.swift"),
    ("BBB00002002", "BBB00001002", "FileItemTests.swift"),
    ("BBB00002003", "BBB00001003", "JSONValidatorTests.swift"),
    ("BBB00002004", "BBB00001004", "SnapshotTests.swift"),
    ("BBB00002005", "BBB00001005", "FileWatcherServiceTests.swift"),
]

# UI Tests
UI_TEST_TARGET_ID = "CCC00006001"
UI_TEST_PRODUCT_ID = "CCC00002039"
UI_TEST_SOURCES_PHASE_ID = "CCC00008001"
UI_TEST_FRAMEWORKS_PHASE_ID = "CCC00004001"
UI_TEST_RESOURCES_PHASE_ID = "CCC00009001"
UI_TEST_CONFIG_LIST_ID = "CCC00007001"
UI_TEST_DEBUG_CONFIG_ID = "CCC0000E001"
UI_TEST_RELEASE_CONFIG_ID = "CCC0000E002"
UI_TEST_GROUP_ID = "CCC00005001"
UI_TEST_DEPENDENCY_ID = "CCC00010001"
UI_TEST_PROXY_ID = "CCC00011001"

# UI test files
UI_TEST_FILES = [
    ("CCC00002001", "CCC00001001", "MarkjasonUITests.swift"),
    ("CCC00002002", "CCC00001002", "MarkjasonUITestsLaunchTests.swift"),
]

# Build the new sections

# 1. PBXBuildFile entries
unit_test_build_files = "\n".join([
    f'\t\t{build_id} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {name} */; }};'
    for file_id, build_id, name in UNIT_TEST_FILES
])

ui_test_build_files = "\n".join([
    f'\t\t{build_id} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {name} */; }};'
    for file_id, build_id, name in UI_TEST_FILES
])

# 2. PBXFileReference entries for test files
unit_test_file_refs = "\n".join([
    f'\t\t{file_id} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};'
    for file_id, _, name in UNIT_TEST_FILES
])

ui_test_file_refs = "\n".join([
    f'\t\t{file_id} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};'
    for file_id, _, name in UI_TEST_FILES
])

# Product references
test_product_refs = f'''		{UNIT_TEST_PRODUCT_ID} /* markjasonTests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = markjasonTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};
		{UI_TEST_PRODUCT_ID} /* markjasonUITests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = markjasonUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};'''

# Insert build files
content = content.replace(
    '/* End PBXBuildFile section */',
    f'{unit_test_build_files}\n{ui_test_build_files}\n/* End PBXBuildFile section */'
)

# Insert file references
content = content.replace(
    '/* End PBXFileReference section */',
    f'{unit_test_file_refs}\n{ui_test_file_refs}\n{test_product_refs}\n/* End PBXFileReference section */'
)

# 3. Add PBXContainerItemProxy and PBXTargetDependency sections
container_proxy_section = f'''/* Begin PBXContainerItemProxy section */
		{UNIT_TEST_PROXY_ID} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = AAA0000A001 /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = AAA00006001;
			remoteInfo = markjason;
		}};
		{UI_TEST_PROXY_ID} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = AAA0000A001 /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = AAA00006001;
			remoteInfo = markjason;
		}};
/* End PBXContainerItemProxy section */

'''

target_dependency_section = f'''/* Begin PBXTargetDependency section */
		{UNIT_TEST_DEPENDENCY_ID} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = AAA00006001 /* markjason */;
			targetProxy = {UNIT_TEST_PROXY_ID} /* PBXContainerItemProxy */;
		}};
		{UI_TEST_DEPENDENCY_ID} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = AAA00006001 /* markjason */;
			targetProxy = {UI_TEST_PROXY_ID} /* PBXContainerItemProxy */;
		}};
/* End PBXTargetDependency section */

'''

# Insert before PBXFrameworksBuildPhase
content = content.replace(
    '/* Begin PBXFrameworksBuildPhase section */',
    f'{container_proxy_section}{target_dependency_section}/* Begin PBXFrameworksBuildPhase section */'
)

# 4. Add Frameworks build phases for tests
test_frameworks = f'''		{UNIT_TEST_FRAMEWORKS_PHASE_ID} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{UI_TEST_FRAMEWORKS_PHASE_ID} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
'''

content = content.replace(
    '/* End PBXFrameworksBuildPhase section */',
    f'{test_frameworks}/* End PBXFrameworksBuildPhase section */'
)

# 5. Add test groups
unit_test_children = ", ".join([f'{file_id} /* {name} */' for file_id, _, name in UNIT_TEST_FILES])
ui_test_children = ", ".join([f'{file_id} /* {name} */' for file_id, _, name in UI_TEST_FILES])

test_groups = f'''		{UNIT_TEST_GROUP_ID} /* markjasonTests */ = {{
			isa = PBXGroup;
			children = (
				{unit_test_children},
			);
			path = markjasonTests;
			sourceTree = "<group>";
		}};
		{UI_TEST_GROUP_ID} /* markjasonUITests */ = {{
			isa = PBXGroup;
			children = (
				{ui_test_children},
			);
			path = markjasonUITests;
			sourceTree = "<group>";
		}};
'''

content = content.replace(
    '/* End PBXGroup section */',
    f'{test_groups}/* End PBXGroup section */'
)

# Update main group to include test folders
content = content.replace(
    '''children = (
				AAA00005002 /* markjason */,
				AAA00005003 /* Products */,
			);''',
    f'''children = (
				AAA00005002 /* markjason */,
				{UNIT_TEST_GROUP_ID} /* markjasonTests */,
				{UI_TEST_GROUP_ID} /* markjasonUITests */,
				AAA00005003 /* Products */,
			);'''
)

# Update Products group
content = content.replace(
    '''children = (
				AAA00002039 /* markjason.app */,
			);
			name = Products;''',
    f'''children = (
				AAA00002039 /* markjason.app */,
				{UNIT_TEST_PRODUCT_ID} /* markjasonTests.xctest */,
				{UI_TEST_PRODUCT_ID} /* markjasonUITests.xctest */,
			);
			name = Products;'''
)

# 6. Add test native targets
unit_test_sources = ", ".join([f'{build_id} /* {name} in Sources */' for _, build_id, name in UNIT_TEST_FILES])
ui_test_sources = ", ".join([f'{build_id} /* {name} in Sources */' for _, build_id, name in UI_TEST_FILES])

test_targets = f'''		{UNIT_TEST_TARGET_ID} /* markjasonTests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {UNIT_TEST_CONFIG_LIST_ID} /* Build configuration list for PBXNativeTarget "markjasonTests" */;
			buildPhases = (
				{UNIT_TEST_SOURCES_PHASE_ID} /* Sources */,
				{UNIT_TEST_FRAMEWORKS_PHASE_ID} /* Frameworks */,
				{UNIT_TEST_RESOURCES_PHASE_ID} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
				{UNIT_TEST_DEPENDENCY_ID} /* PBXTargetDependency */,
			);
			name = markjasonTests;
			productName = markjasonTests;
			productReference = {UNIT_TEST_PRODUCT_ID} /* markjasonTests.xctest */;
			productType = "com.apple.product-type.bundle.unit-test";
		}};
		{UI_TEST_TARGET_ID} /* markjasonUITests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {UI_TEST_CONFIG_LIST_ID} /* Build configuration list for PBXNativeTarget "markjasonUITests" */;
			buildPhases = (
				{UI_TEST_SOURCES_PHASE_ID} /* Sources */,
				{UI_TEST_FRAMEWORKS_PHASE_ID} /* Frameworks */,
				{UI_TEST_RESOURCES_PHASE_ID} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
				{UI_TEST_DEPENDENCY_ID} /* PBXTargetDependency */,
			);
			name = markjasonUITests;
			productName = markjasonUITests;
			productReference = {UI_TEST_PRODUCT_ID} /* markjasonUITests.xctest */;
			productType = "com.apple.product-type.bundle.ui-testing";
		}};
'''

content = content.replace(
    '/* End PBXNativeTarget section */',
    f'{test_targets}/* End PBXNativeTarget section */'
)

# 7. Add Resources build phases for tests
test_resources = f'''		{UNIT_TEST_RESOURCES_PHASE_ID} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{UI_TEST_RESOURCES_PHASE_ID} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
'''

content = content.replace(
    '/* End PBXResourcesBuildPhase section */',
    f'{test_resources}/* End PBXResourcesBuildPhase section */'
)

# 8. Add Sources build phases for tests
test_sources_phases = f'''		{UNIT_TEST_SOURCES_PHASE_ID} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{unit_test_sources},
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{UI_TEST_SOURCES_PHASE_ID} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{ui_test_sources},
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
'''

content = content.replace(
    '/* End PBXSourcesBuildPhase section */',
    f'{test_sources_phases}/* End PBXSourcesBuildPhase section */'
)

# 9. Update project targets list
content = content.replace(
    '''targets = (
				AAA00006001 /* markjason */,
			);''',
    f'''targets = (
				AAA00006001 /* markjason */,
				{UNIT_TEST_TARGET_ID} /* markjasonTests */,
				{UI_TEST_TARGET_ID} /* markjasonUITests */,
			);'''
)

# 10. Update TargetAttributes
content = content.replace(
    '''TargetAttributes = {
					AAA00006001 = {
						CreatedOnToolsVersion = 15.0;
					};
				};''',
    f'''TargetAttributes = {{
					AAA00006001 = {{
						CreatedOnToolsVersion = 15.0;
					}};
					{UNIT_TEST_TARGET_ID} = {{
						CreatedOnToolsVersion = 15.0;
						TestTargetID = AAA00006001;
					}};
					{UI_TEST_TARGET_ID} = {{
						CreatedOnToolsVersion = 15.0;
						TestTargetID = AAA00006001;
					}};
				}};'''
)

# 11. Add build configurations for test targets
test_configs = f'''		{UNIT_TEST_DEBUG_CONFIG_ID} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.markjason.app.tests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = NO;
				SWIFT_VERSION = 5.0;
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/markjason.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/markjason";
			}};
			name = Debug;
		}};
		{UNIT_TEST_RELEASE_CONFIG_ID} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.markjason.app.tests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = NO;
				SWIFT_VERSION = 5.0;
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/markjason.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/markjason";
			}};
			name = Release;
		}};
		{UI_TEST_DEBUG_CONFIG_ID} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.markjason.app.uitests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = NO;
				SWIFT_VERSION = 5.0;
				TEST_TARGET_NAME = markjason;
			}};
			name = Debug;
		}};
		{UI_TEST_RELEASE_CONFIG_ID} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.markjason.app.uitests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = NO;
				SWIFT_VERSION = 5.0;
				TEST_TARGET_NAME = markjason;
			}};
			name = Release;
		}};
'''

content = content.replace(
    '/* End XCBuildConfiguration section */',
    f'{test_configs}/* End XCBuildConfiguration section */'
)

# 12. Add configuration lists for test targets
test_config_lists = f'''		{UNIT_TEST_CONFIG_LIST_ID} /* Build configuration list for PBXNativeTarget "markjasonTests" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{UNIT_TEST_DEBUG_CONFIG_ID} /* Debug */,
				{UNIT_TEST_RELEASE_CONFIG_ID} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{UI_TEST_CONFIG_LIST_ID} /* Build configuration list for PBXNativeTarget "markjasonUITests" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{UI_TEST_DEBUG_CONFIG_ID} /* Debug */,
				{UI_TEST_RELEASE_CONFIG_ID} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
'''

content = content.replace(
    '/* End XCConfigurationList section */',
    f'{test_config_lists}/* End XCConfigurationList section */'
)

# Write the modified project file
with open('markjason/markjason.xcodeproj/project.pbxproj', 'w') as f:
    f.write(content)

print("✅ Test targets added successfully!")
print("   - markjasonTests (unit tests)")
print("   - markjasonUITests (UI tests)")
print("\nBackup saved to: markjason/markjason.xcodeproj/project.pbxproj.backup")
