# O Dentaku embutido usa `require "dentaku/..."` internamente, então a pasta
# lib dele precisa estar no $LOAD_PATH (não dá pra usar Sketchup.require).
vendor_lib = File.expand_path(File.join(__dir__, '..', 'vendor', 'dentaku', 'lib'))
$LOAD_PATH.unshift(vendor_lib) unless $LOAD_PATH.include?(vendor_lib)
require 'dentaku'
