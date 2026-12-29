# frozen_string_literal: true

require 'active_support/core_ext/enumerable'
require 'active_support/core_ext/object/blank'

require 'scrapers/dataset/collection'
require 'scrapers/dataset/units/abbreviated_names'
require 'scrapers/dataset/units/availabilities'
require 'scrapers/dataset/units/external_ids'
require 'scrapers/dataset/units/extras'
require 'scrapers/dataset/units/themes'
require 'scrapers/dataset/units/unit_ids'
require 'scrapers/dataset/units/updates'

module Scrapers
  class Dataset < Base
    # a unit is a hash with :id (TagID), :wikiname, :page & :int_id, plus the data from the `fill_*` methods
    # (the data from feh-assets-json being retrieved with `asset_unit`)
    class Units < Collection
      # must be included first
      include Scrapers::Dataset::Units::UnitIds

      include Scrapers::Dataset::Units::AbbreviatedNames
      include Scrapers::Dataset::Units::Availabilities
      include Scrapers::Dataset::Units::ExternalIds
      include Scrapers::Dataset::Units::Extras
      include Scrapers::Dataset::Units::Themes
      include Scrapers::Dataset::Units::Updates

      attr_reader(
        :all_units,
        :all_units_by_id,
        # only to match the rows of the websites
        :all_units_by_wikiname,
        :all_units_by_pagename,
      )

      def initialize(*)
        super

        @all_units = []
        @all_units_by_id = {}
        @all_units_by_wikiname = {}
        @all_units_by_pagename = {}
      end

      def build
        @all_units = feh_assets.all_units.map do |f_unit|
          {
            id: f_unit['TagID'],
            wikiname: f_unit['WikiName'],
            page: f_unit['Page'],
            int_id: f_unit['IntID'].to_i,
            properties: (f_unit['Properties'] || '').split(','),
          }
        end

        @all_units_by_id = all_units.index_by { |unit| unit[:id] }
        @all_units_by_wikiname = all_units.index_by { |unit| unit[:wikiname] }
        @all_units_by_pagename = all_units.index_by { |unit| unit[:page] }

        nil
      end

      def asset_unit(unit)
        feh_assets.all_units_by_tag_id[unit[:id]]
      end

      def relevant_unit?(unit)
        return false if unit[:properties].include?('enemy')

        true
      end

      def relevant_units
        all_units.select { |unit| relevant_unit?(unit) }
      end

      # sorted by ID. The other files about the units are made by feh-data-builder.
      def export_units
        export_files(
          'units-extras.json' => -> { sort_by_id(units_extras_as_json) },
          'units-links.json' => -> { sort_by_id(units_links_as_json) },
          'units-availabilities.json' => -> { sort_by_id(unit_availabilities_as_json) },
        )
      end

      private

      def unit_availabilities_as_json
        relevant_units.map { |unit| unit_availability_as_json(unit) }
      end

      def unit_availability_as_json(unit)
        {
          id: unit[:id],

          is_in: obfuscate_keys(unit[:is_in]),
          lowest_rarity: obfuscate_keys(unit[:lowest_rarity].compact),
          divine_codes: unit[:divine_codes].presence,
        }.compact
      end
    end
  end
end
