require 'xcodeproj'
Dir.chdir(__dir__)
project = Xcodeproj::Project.new('TangeNativeDemo.xcodeproj')
target = project.new_target(:application, 'TangeNativeDemo', :ios, '15.0')
target.add_file_references([project.main_group.new_file('main.m')])
target.add_file_references([project.main_group.new_file('TGDemoAppConfiguration.m')])
project.main_group.new_file('TGDemoAppConfiguration.h')
target.add_file_references([project.main_group.new_file('TGFormatDemo.m')])
project.main_group.new_file('TGFormatDemo.h')
target.add_file_references([project.main_group.new_file('TGDemoHost.m')])
project.main_group.new_file('TGDemoHost.h')
%w[demo-templates.json icam365_logo.png icam365_launch_background.png].each do |name|
  target.resources_build_phase.add_file_reference(project.main_group.new_file(name))
end
project.main_group.new_file('Info.plist')
target.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.tange365.icam365'
  config.build_settings['INFOPLIST_FILE'] = 'Info.plist'
  config.build_settings['CLANG_ENABLE_OBJC_ARC'] = 'YES'
  config.build_settings['TARGETED_DEVICE_FAMILY'] = '1,2'
  config.build_settings['CODE_SIGNING_ALLOWED'] = 'NO'
end
if File.file?(File.expand_path('../scripts/demo-production-preset.py', __dir__))
  preset = target.new_shell_script_build_phase('Prepare local Demo preset')
  preset.input_paths = ['$(SRCROOT)/../scripts/demo-production-preset.py', '$(SRCROOT)/../example/lib/app_configuration.dart']
  preset.output_paths = ['$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/demo-production-id.txt']
  preset.shell_script = 'python3 "$SCRIPT_INPUT_FILE_0" "$SCRIPT_OUTPUT_FILE_0"'
end
project.save
