require 'xcodeproj'
Dir.chdir(__dir__)
project = Xcodeproj::Project.new('TangeNativeDemo.xcodeproj')
target = project.new_target(:application, 'TangeNativeDemo', :ios, '15.0')
target.add_file_references([project.main_group.new_file('main.m')])
target.add_file_references([project.main_group.new_file('TGDemoAppConfiguration.m')])
project.main_group.new_file('TGDemoAppConfiguration.h')
target.add_file_references([project.main_group.new_file('TGFormatDemo.m')])
project.main_group.new_file('TGFormatDemo.h')
project.main_group.new_file('Info.plist')
target.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.tange365.icam365'
  config.build_settings['INFOPLIST_FILE'] = 'Info.plist'
  config.build_settings['CLANG_ENABLE_OBJC_ARC'] = 'YES'
  config.build_settings['TARGETED_DEVICE_FAMILY'] = '1,2'
  config.build_settings['CODE_SIGNING_ALLOWED'] = 'NO'
end
project.save
