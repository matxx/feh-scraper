# frozen_string_literal: true

require 'active_support/core_ext/hash/slice'

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      # what only the websites know about the skills, or know better than the files of the game
      module Extras
        LINKS_IDS = %i[game8_id fandom_id].freeze

        private

        # IDs of the pages of the skills on the websites (never guessed)
        def skills_links_as_json
          skills_rows.map { |row| row.slice(:id, *LINKS_IDS).compact }.select { |row| row.size > 1 }
        end

        # the release dates override the ones of skills.json, which can be missing or guessed for the new skills
        def skills_extras_as_json
          skills_by_id = (relevant_skills + relevant_seals).index_by { |skill| skill[:id] }
          owners_by_custom_id = custom_skills_owners(:extras).to_h do |category, _hero, owner, _desc|
            [custom_id(category, owner), owner]
          end

          skills_rows.filter_map do |row|
            skill = skills_by_id[row[:id]]
            known = skill ? release_date_known?(skill) : unit_on_wiki?(owners_by_custom_id[row[:id]])
            row.slice(:id, :release_date) if known && row[:release_date]
          end
        end

        # the release date of a skill comes from the updates, else from its owners,
        # whose release date is only a guess when they are not on the wiki yet
        def release_date_known?(skill)
          return true if skill[:release_date] || skill[:owner_details].blank?

          skill[:owner_details].any? { |detail| unit_on_wiki?(units.all_units_by_id[detail['UnitTagID']]) }
        end

        def unit_on_wiki?(unit)
          unit && units.asset_unit(unit)['OnWiki']
        end
      end
    end
  end
end
