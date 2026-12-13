#
# Flutter MASTG Security iOS Plugin
#
Pod::Spec.new do |s|
  s.name             = 'flutter_mastg_security'
  s.version          = '1.1.0'
  s.summary          = 'Multi-layer runtime app security for Flutter'
  s.description      = <<-DESC
Flutter MASTG Security provides App Attest, jailbreak, simulator, debugger,
hooking, proxy and VPN detection, SSL pinning helpers and screen protection.
                       DESC
  s.homepage         = 'https://nabrajkhadka.com.np'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Nabraj Khadka' => 'nabrajkhadka43@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'flutter_mastg_security/Sources/flutter_mastg_security/**/*.swift'
  s.dependency 'Flutter'
  s.platform         = :ios, '14.0'
  s.swift_version    = '5.0'

  # Privacy manifest (required for App Store submission since Spring 2024)
  s.resource_bundles = { 'flutter_mastg_security_privacy' => ['flutter_mastg_security/Sources/flutter_mastg_security/PrivacyInfo.xcprivacy'] }

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
end
