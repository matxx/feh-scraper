# frozen_string_literal: true

require 'active_support/core_ext/hash/slice'

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      # what only the websites know about the units, or know better than the files of the game
      module Extras
        LINKS_IDS = %i[game8_id guide_id fehpass_id fandom_id].freeze
        EXTRAS_FLAGS = %i[is_brave is_fallen is_tt is_ghb is_special].freeze

        private

        # IDs of the pages of the units on the websites (never guessed)
        def units_links_as_json
          units_rows.map { |row| row.slice(:id, *LINKS_IDS) }.select { |row| row.size > 1 }
        end

        # these fields override the ones of units.json, which can be missing or guessed for the new units
        def units_extras_as_json
          units_rows.select { |row| asset_unit(row)['OnWiki'] }.map { |row| unit_extras_as_json(row) }
        end

        # row: a unit of units.json
        def unit_extras_as_json(row)
          # (the abbreviated name has the flags & the theme, ex: "NY!Alfonse")
          res = row.slice(:id, :abbreviated_name, :gender)
          # explicit `false` & `nil`: they override a wrong guess
          EXTRAS_FLAGS.each { |flag| res[flag] = row[flag] || false }
          # the theme is deduced from the release date
          res.merge!(release_date: row[:release_date], theme: row[:theme]) if row[:release_date]
          res
        end
      end
    end
  end
end
