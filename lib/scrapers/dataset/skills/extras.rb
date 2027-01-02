# frozen_string_literal: true

require 'scrapers/dataset/collection'

module Scrapers
  class Dataset < Base
    class Skills < Collection
      # what only the websites know about the skills, or know better than the files of the game
      module Extras
        # their release dates (the ones of their wiki pages)
        WEAPONS_WITHOUT_OWNERS = {
          'Keen Gronnwolf' => '2017-12-02',
          'Slaying Spear' => '2018-09-14',
          'Atlas+' => '2020-03-31',
        }.freeze

        private

        # IDs of the pages of the skills on the websites (never guessed)
        def skills_links_as_json
          links =
            (relevant_skills + relevant_seals).map { |skill| skill_links_as_json(skill) } +
            custom_skills.map { |id, owner| custom_skill_links_as_json(id, owner) } +
            captain_links_as_json
          links.map(&:compact).select { |row| row.size > 1 }
        end

        def skill_links_as_json(skill)
          f_skill = asset_skill(skill)
          fandom_id = escape_url_part(skill_page_title(f_skill).tr('/', '_')) if f_skill['OnWiki']
          { id: skill[:id], game8_id: skill[:game8_id], fandom_id: }
        end

        def custom_skill_links_as_json(id, owner)
          fandom_id = escape_url_part(owner[:page]) if unit_on_wiki?(owner)
          { id:, game8_id: owner[:game8_id], fandom_id: }
        end

        # the release dates override the ones of skills.json, which can be missing or guessed for the new skills
        def skills_extras_as_json
          dates =
            (relevant_skills + relevant_seals).map { |skill| [skill[:id], known_release_date(skill)] } +
            custom_skills.map { |id, owner| [id, (units.asset_unit(owner)['ReleaseDate'] if unit_on_wiki?(owner))] }
          dates.filter_map { |id, release_date| { id:, release_date: } if release_date }
        end

        # the release date of a skill comes from the updates, else from its first owner,
        # whose release date is only a guess when it is not on the wiki yet
        def known_release_date(skill)
          return skill[:release_date] if skill[:release_date]

          detail = first_owner_detail(skill)
          return release_date_without_owner(skill) if detail.nil?

          detail['additionDate'] if unit_on_wiki?(units.all_units_by_id[detail['UnitTagID']])
        end

        def release_date_without_owner(skill)
          return if seal?(skill)

          name = asset_skill(skill)['Name']
          # the same weapon in 3 different colors, but only one has an owner: its dates are used for all three
          name = 'Keen Gronnwolf' if name.include?('Keen Blárwolf') || name.include?('Keen Rauðrwolf')
          name = 'Slaying Spear' if name.include?('Armorsmasher') || name.include?('Slaying Hammer')

          date = WEAPONS_WITHOUT_OWNERS[name]
          errors[:no_owner] << { cat: skill[:category], wikiname: skill[:wikiname] } if date.nil?
          date
        end

        def unit_on_wiki?(unit)
          unit && units.asset_unit(unit)['OnWiki']
        end
      end
    end
  end
end
