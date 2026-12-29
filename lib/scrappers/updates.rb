# frozen_string_literal: true

require 'json'
require 'open-uri'
require 'active_support/core_ext/object/blank' # used by String#to_date
require 'active_support/core_ext/string/conversions'

require 'scrappers/base'

module Scrappers
  # Date, refines & remixes of each version update, from db/updates.json of feh-data-builder
  # (https://github.com/matxx/feh-data-builder, cf. its "update-refines-and-remixes" Claude skill):
  #   { version, date, refines: [{ unit, weapon, new }], remixes: [{ unit, skills }] }
  # - refines: the weapons refined by the update, and the new character-specific weapons (`new: true`)
  # - remixes: the skills (not weapons) added to Legendary/Mythic/Emblem Heroes
  # - inheritables: [{ skill, new }], the inheritable skills added (`new: true`) or refined by the update (2.0 only)
  class Updates < Base
    # read from the clone of feh-data-builder next to this repo if any (used as is, never updated), else from GitHub
    FILE = File.expand_path('../../../feh-data-builder/db/updates.json', __dir__)
    URL = 'https://raw.githubusercontent.com/matxx/feh-data-builder/main/db/updates.json'

    # sorted by version
    attr_reader :all_updates

    def initialize(*)
      reset!

      super
    end

    def reset!
      @all_updates = JSON.parse(read_updates).sort_by { |update| update['version'].split('.').map(&:to_i) }
      @remix_dates = nil

      nil
    end

    # last version released before (or on) the given date, or nil
    def version_for_date(date)
      date = date.to_date.iso8601
      all_updates.reverse_each.find { |update| update['date'] <= date }&.fetch('version')
    end

    # date of the version in which a skill (not a weapon) was added to a unit by a remix, or nil
    # unit: full name ("Name: Title"), skill: name
    def remix_date(unit, skill)
      @remix_dates ||= first_remix_dates
      @remix_dates[[unit, skill]]
    end

    # update in which a unit got remixed at the given date, or nil
    def remix_update(unit, date)
      all_updates.find do |update|
        update['date'] == date && update.fetch('remixes', []).any? { |remix| remix['unit'] == unit }
      end
    end

    private

    def read_updates
      File.exist?(FILE) ? File.read(FILE) : URI.parse(URL).open.read
    end

    # { [unit, skill name] => date of its first update }
    def first_remix_dates
      all_updates.each_with_object({}) do |update, res|
        update.fetch('remixes', []).each do |remix|
          remix['skills'].each { |name| res[[remix['unit'], name]] ||= update['date'] }
        end
      end
    end
  end
end
