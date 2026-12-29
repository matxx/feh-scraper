# frozen_string_literal: true

require 'scrappers/dataset/collection'
require 'scrappers/dataset/skills/categories'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module Exports
        # sorted by ID. The other files about the skills are made by feh-data-builder.
        def export_skills
          export_files(
            'skills-extras.json' => -> { sort_by_id(skills_extras_as_json) },
            'skills-links.json' => -> { sort_by_id(skills_links_as_json) },
            'skills-availabilities.json' => -> { sort_by_id(skill_availabilities_as_json) },
          )
        end

        private

        # page title on the wiki (not escaped)
        def skill_page_title(f_skill)
          return "#{skill_name(f_skill)} (weapon)" if f_skill['WikiName'].include?('weapon')
          return skill_name(f_skill) if f_skill['Name'] == 'Falchion'
          # ex: "Missiletainn sword SKILL1" => "Missiletainn (sword)"
          return "Missiletainn (#{f_skill['WikiName'].split[1]})" if f_skill['Name'] == 'Missiletainn'

          sanitize_name(f_skill['GroupName'])
        end

        # Falchion has multiple versions with the same name
        # ex: "Falchion Mystery SKILL1" => "Falchion (Mystery)"
        def skill_name(f_skill)
          name = sanitize_name(f_skill['Name'])
          return name unless name == 'Falchion'

          suffix = f_skill['WikiName'].match(/\AFalchion ([^ ]+)/)[1]
          "#{name} (#{suffix})"
        end

        # [[ID, owner]] of the duo/harmonized/emblem skills
        def custom_skills
          [SKILL_CAT_DUO, SKILL_CAT_HARMONIZED, SKILL_CAT_EMBLEM].flat_map do |category|
            owners = units.relevant_units.select { |unit| unit[:properties].include?(category) }
            owners.map { |owner| [custom_id(category, owner), owner] }
          end
        end

        def skill_availabilities_as_json
          relevant_skills.map { |skill| skill_availability_as_json(skill) } +
            custom_skills.map { |id, owner| custom_skill_avail_as_json(id, owner) }
        end

        def custom_skill_avail_as_json(id, owner)
          {
            id:,
            is_in: obfuscate_keys(owner[:is_in]),
            self.class::OBFUSCATED_KEYS[:owner_lowest_rarity_when_obtained] =>
              obfuscate_keys(owner[:lowest_rarity].compact).presence,
            divine_codes: owner[:divine_codes].compact.presence,
          }.compact
        end

        def skill_availability_as_json(skill)
          {
            id: skill[:id],

            required_slots: skill[:prefodder]&.transform_values { |n| [1, n].max },
            is_in: obfuscate_keys(skill[:is_in]),
            self.class::OBFUSCATED_KEYS[:owner_lowest_rarity_when_obtained] =>
              obfuscate_keys(skill[:owner_lowest_rarity_when_obtained].compact).presence,
            # self.class::OBFUSCATED_KEYS[:owner_lowest_rarity_for_inheritance] =>
            #   obfuscate_keys(skill[:owner_lowest_rarity_for_inheritance].compact).presence,
            divine_codes: skill[:divine_codes].compact.presence,
          }.compact
        end
      end
    end
  end
end
