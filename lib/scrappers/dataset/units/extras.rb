# frozen_string_literal: true

require 'active_support/core_ext/enumerable'

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      # what only the websites know about the units, or know better than the files of the game
      module Extras
        LINKS_IDS = %i[game8_id guide_id fehpass_id fandom_id].freeze
        # unit property => field
        EXTRAS_FLAGS = {
          'brave' => :is_brave,
          'fallen' => :is_fallen,
          'tempest' => :is_tt,
          'ghb' => :is_ghb,
          'special' => :is_special,
        }.freeze

        private

        # IDs of the pages of the units on the websites (never guessed)
        def units_links_as_json
          relevant_units.filter_map do |unit|
            fandom_id = escape_url_part(unit[:page]) if asset_unit(unit)['OnWiki']
            links = unit.merge(fandom_id:).slice(*LINKS_IDS).compact
            { id: unit[:id], **links } if links.any?
          end
        end

        # these fields override the ones of units.json, which can be missing or guessed for the new units
        def units_extras_as_json
          wiki_units = relevant_units.select { |unit| asset_unit(unit)['OnWiki'] }
          check_abbreviated_names(wiki_units)
          wiki_units.map { |unit| unit_extras_as_json(unit) }
        end

        def unit_extras_as_json(unit)
          f_unit = asset_unit(unit)

          # (the abbreviated name has the flags & the theme, ex: "NY!Alfonse")
          res = {
            id: unit[:id],
            abbreviated_name: abbreviated_name(unit),
            gender: sanitize_gender(f_unit['Gender']),
          }.compact
          # explicit `false` & `nil`: they override a wrong guess
          EXTRAS_FLAGS.each { |property, flag| res[flag] = unit[:properties].include?(property) }
          # the theme is deduced from the release date
          res.merge!(release_date: f_unit['ReleaseDate'], theme: unit[:theme]) if f_unit['ReleaseDate']
          res
        end

        def check_abbreviated_names(list)
          list.group_by { |unit| abbreviated_name(unit) }.each do |name, same|
            errors[:units_with_same_abbr_name] << [name, *same.pluck(:page)] if same.size > 1
          end
        end

        def sanitize_gender(gender)
          case gender
          when 'Male'
            'M'
          when 'Female'
            'F'
          else
            gender
          end
        end
      end
    end
  end
end
