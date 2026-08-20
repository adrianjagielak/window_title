#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint window_title.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'window_title'
  s.version          = '0.1.0'
  s.summary          = 'Dynamic window, tab and app-switcher titles for Flutter.'
  s.description      = <<-DESC
Sets the window, browser tab and app-switcher title at run time, with a
Title widget that composes across screens, dialogs and the navigator.
                       DESC
  s.homepage         = 'https://github.com/adrianjagielak/window_title'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Adrian Jagielak' => 'adrianjagielak@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files = 'window_title/Sources/window_title/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  # s.resource_bundles = {'window_title_privacy' => ['window_title/Sources/window_title/PrivacyInfo.xcprivacy']}
end
