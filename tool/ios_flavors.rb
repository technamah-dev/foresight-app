#!/usr/bin/ruby
# frozen_string_literal: true

# Adds the dev / staging / prod flavours to ios/Runner.xcodeproj without opening Xcode.
#
#   /usr/bin/ruby tool/ios_flavors.rb           apply (idempotent: a second run changes nothing)
#   /usr/bin/ruby tool/ios_flavors.rb --check   exit 1 if any file is out of date, write nothing
#
# Needs only the `xcodeproj` gem (the one CocoaPods uses; 1.27.0 on this machine's system Ruby).
# Written for Ruby 2.6, the macOS system Ruby.
#
# What it does
#   1. project.pbxproj: for the project and for every target, creates <Mode>-<flavor> build
#      configurations (Mode = Debug | Profile | Release) as copies of <Mode>, keeping the same
#      base .xcconfig; sets PRODUCT_BUNDLE_IDENTIFIER and APP_DISPLAY_NAME per flavour; then
#      removes the unflavoured Debug / Profile / Release configurations.
#   2. xcshareddata/xcschemes: writes one shared scheme per flavour (copied from Runner.xcscheme,
#      or from an existing flavour scheme once Runner.xcscheme is gone) whose actions point at the
#      flavour's configurations, then removes Runner.xcscheme.
#   3. Runner/Info.plist: CFBundleDisplayName = $(APP_DISPLAY_NAME), CFBundleName = BUNDLE_NAME.
#
# Naming is what `flutter --flavor <f>` looks up: a scheme called <f> and build configurations
# called Debug-<f> / Profile-<f> / Release-<f> (flutter_tools: lib/src/ios/xcodeproj.dart,
# XcodeProjectInfo.schemeFor / buildConfigurationFor).

require 'digest'
require 'tmpdir'
require 'xcodeproj'

ROOT = File.expand_path('..', __dir__)
IOS_DIR = File.join(ROOT, 'ios')
PROJECT_PATH = File.join(IOS_DIR, 'Runner.xcodeproj')
PBXPROJ_PATH = File.join(PROJECT_PATH, 'project.pbxproj')
SCHEMES_DIR = File.join(PROJECT_PATH, 'xcshareddata', 'xcschemes')
INFO_PLIST_PATH = File.join(IOS_DIR, 'Runner', 'Info.plist')

APP_TARGET = 'Runner'
TEST_TARGET = 'RunnerTests'
UNFLAVORED_SCHEME = 'Runner'

# CFBundleName: fixed for every flavour (Apple documents a 15 character limit, so it cannot carry
# "Foresight Staging"). The per-flavour, user-visible name is CFBundleDisplayName.
BUNDLE_NAME = 'Foresight'

# Insertion order is the order of the configurations in the project file.
FLAVORS = {
  'dev' => { bundle_id: 'com.technamah.foresight.dev', display_name: 'Foresight Dev' },
  'staging' => { bundle_id: 'com.technamah.foresight.staging', display_name: 'Foresight Staging' },
  'prod' => { bundle_id: 'com.technamah.foresight', display_name: 'Foresight' }
}.freeze

MODES = %w[Debug Profile Release].freeze

# Used by `xcodebuild` when neither -configuration nor -scheme is given.
DEFAULT_CONFIGURATION = 'Release-prod'

# Build configuration each scheme action uses, before the "-<flavor>" suffix. Same mapping as the
# Flutter template's Runner.xcscheme.
SCHEME_ACTION_MODES = {
  'TestAction' => 'Debug',
  'LaunchAction' => 'Debug',
  'ProfileAction' => 'Profile',
  'AnalyzeAction' => 'Debug',
  'ArchiveAction' => 'Release'
}.freeze

CHECK_ONLY = ARGV.include?('--check')
unknown_args = ARGV - ['--check']
abort "usage: ruby tool/ios_flavors.rb [--check] (unknown: #{unknown_args.join(' ')})" unless unknown_args.empty?

# Xcode annotates a local package reference with its full relative path; xcodeproj 1.27.0 writes
# only the basename. Keep Xcode's form so that this script and Xcode produce the same bytes.
class Xcodeproj::Project::Object::XCLocalSwiftPackageReference
  def ascii_plist_annotation
    " #{isa} \"#{display_name}\" "
  end
end

@changes = []

def relative(path)
  path.sub("#{ROOT}/", '')
end

def write_if_changed(path, content)
  return if File.file?(path) && File.binread(path) == content.b

  @changes << "#{File.file?(path) ? 'update' : 'create'} #{relative(path)}"
  return if CHECK_ONLY

  FileUtils.mkdir_p(File.dirname(path))
  File.binwrite(path, content)
end

def delete_if_present(path)
  return unless File.exist?(path)

  @changes << "delete #{relative(path)}"
  File.delete(path) unless CHECK_ONLY
end

# ---------------------------------------------------------------------------------------------
# project.pbxproj
# ---------------------------------------------------------------------------------------------

def configuration_name(mode, flavor)
  "#{mode}-#{flavor}"
end

# Deterministic object ids, so every machine generates the same project file.
def stable_uuid(project, seed)
  uuid = Digest::MD5.hexdigest("ios_flavors.rb/#{seed}")[0, 24].upcase
  abort "uuid collision for #{seed}" if project.objects_by_uuid.key?(uuid)
  uuid
end

def ensure_flavor_configurations(project, list, owner_name)
  FLAVORS.each_key do |flavor|
    MODES.each do |mode|
      name = configuration_name(mode, flavor)
      next if list[name]

      # <Mode> on the first run; a sibling flavour once the unflavoured configurations are gone
      # (which is how a flavour added to FLAVORS later gets its settings).
      template = list[mode] || list.build_configurations.find { |c| c.name.start_with?("#{mode}-") }
      abort "#{owner_name}: no configuration to derive #{name} from" unless template

      config = Xcodeproj::Project::Object::XCBuildConfiguration.new(
        project, stable_uuid(project, "#{owner_name}/#{name}")
      )
      config.initialize_defaults
      config.name = name
      config.build_settings = Marshal.load(Marshal.dump(template.build_settings))
      # Same base .xcconfig as the template: Flutter/Debug.xcconfig or Flutter/Release.xcconfig on
      # the Runner target, none on the project and on RunnerTests.
      base = template.base_configuration_reference
      config.base_configuration_reference = base if base
      list.build_configurations << config
    end
  end
end

def remove_unflavored_configurations(list)
  MODES.each do |mode|
    config = list[mode]
    config.remove_from_project if config
  end
  list.default_configuration_name = DEFAULT_CONFIGURATION
end

def sort_configurations(list)
  wanted = MODES.product(FLAVORS.keys).map { |mode, flavor| configuration_name(mode, flavor) }
  sorted = list.build_configurations.each_with_index.sort_by do |config, index|
    [wanted.index(config.name) || wanted.size, index]
  end.map(&:first)
  sorted.each_with_index { |config, index| list.build_configurations.move(config, index) }
end

def apply_flavor_settings(target)
  FLAVORS.each do |flavor, values|
    MODES.each do |mode|
      settings = target.build_configuration_list[configuration_name(mode, flavor)].build_settings
      case target.name
      when APP_TARGET
        settings['PRODUCT_BUNDLE_IDENTIFIER'] = values[:bundle_id]
        settings['APP_DISPLAY_NAME'] = values[:display_name]
      when TEST_TARGET
        settings['PRODUCT_BUNDLE_IDENTIFIER'] = "#{values[:bundle_id]}.#{TEST_TARGET}"
      end
    end
  end
end

def serialize(project)
  Dir.mktmpdir('ios_flavors') do |dir|
    project.save(dir)
    File.binread(File.join(dir, 'project.pbxproj'))
  end
end

def update_project
  project = Xcodeproj::Project.open(PROJECT_PATH)
  missing = [APP_TARGET, TEST_TARGET] - project.targets.map(&:name)
  abort "targets not found in #{relative(PROJECT_PATH)}: #{missing.join(', ')}" unless missing.empty?

  owners = [[project.build_configuration_list, 'PBXProject']]
  owners += project.targets.map { |target| [target.build_configuration_list, target.name] }
  owners.each do |list, owner_name|
    ensure_flavor_configurations(project, list, owner_name)
    remove_unflavored_configurations(list)
    sort_configurations(list)
  end
  project.targets.each { |target| apply_flavor_settings(target) }

  write_if_changed(PBXPROJ_PATH, serialize(project))
end

# ---------------------------------------------------------------------------------------------
# Schemes. Edited as text: the Flutter tool inspects these files with plain string matches
# (customLLDBInitFile, the xcode_backend.sh pre-action), so the template's bytes are kept as is.
# ---------------------------------------------------------------------------------------------

def scheme_path(name)
  File.join(SCHEMES_DIR, "#{name}.xcscheme")
end

def flavored_scheme(xml, flavor)
  SCHEME_ACTION_MODES.reduce(xml) do |text, (action, mode)|
    pattern = /(<#{action}\b[^>]*?\bbuildConfiguration\s*=\s*")[^"]*(")/m
    abort "scheme for #{flavor}: no buildConfiguration on #{action}" unless text =~ pattern
    text.sub(pattern) { "#{Regexp.last_match(1)}#{configuration_name(mode, flavor)}#{Regexp.last_match(2)}" }
  end
end

def update_schemes
  fallbacks = ([UNFLAVORED_SCHEME] + FLAVORS.keys).map { |name| scheme_path(name) }
  FLAVORS.each_key do |flavor|
    # An existing flavour scheme is only re-pointed, so edits made in Xcode or by Flutter's own
    # migrators survive.
    source = ([scheme_path(flavor)] + fallbacks).find { |path| File.file?(path) }
    abort "no scheme to derive #{flavor}.xcscheme from in #{relative(SCHEMES_DIR)}" unless source
    write_if_changed(scheme_path(flavor), flavored_scheme(File.binread(source).force_encoding('UTF-8'), flavor))
  end
  delete_if_present(scheme_path(UNFLAVORED_SCHEME))
end

# ---------------------------------------------------------------------------------------------
# Info.plist (edited as text to keep Xcode's formatting)
# ---------------------------------------------------------------------------------------------

def plist_with_string(text, key, value)
  pattern = %r{(<key>#{Regexp.escape(key)}</key>\s*<string>)[^<]*(</string>)}
  abort "#{relative(INFO_PLIST_PATH)}: no <string> value for #{key}" unless text =~ pattern
  text.sub(pattern) { "#{Regexp.last_match(1)}#{value}#{Regexp.last_match(2)}" }
end

def update_info_plist
  text = File.binread(INFO_PLIST_PATH).force_encoding('UTF-8')
  text = plist_with_string(text, 'CFBundleDisplayName', '$(APP_DISPLAY_NAME)')
  text = plist_with_string(text, 'CFBundleName', BUNDLE_NAME)
  write_if_changed(INFO_PLIST_PATH, text)
end

# ---------------------------------------------------------------------------------------------

update_project
update_schemes
update_info_plist

if @changes.empty?
  puts 'ios_flavors: up to date'
elsif CHECK_ONLY
  puts 'ios_flavors: out of date, run `ruby tool/ios_flavors.rb`'
  @changes.each { |change| puts "  would #{change}" }
  exit 1
else
  @changes.each { |change| puts "ios_flavors: #{change}" }
end
