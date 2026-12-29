#!/usr/bin/env ruby

lib = File.expand_path('../lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

require 'scrapers/game8'
require 'awesome_print'

# g = Scrapers::Game8.new
g = Scrapers::Game8.new(level: Logger::INFO)
g.reset_detailed_files
