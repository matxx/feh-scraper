# frozen_string_literal: true

module Scrapers
  class FehAssets < Base
    # rows of the tables about the skills: Skills, SacredSealCosts, and the captain skills
    module Skills
      private

      # the skills known by the wiki, or learnt by a unit, and their refines
      def skills
        @skills ||= begin
          tags = persons.flat_map { |person| person['skills'].flatten.compact }.to_set
          tags += skills_by_tag.keys.select { |tag| fandom.all_skills_by_tag_id[tag] }
          refined = skills_by_tag.values.filter_map { |skill| skill['id_tag'] if tags.include?(skill['refine_base']) }
          tags += refined

          skills_by_tag
            .values_at(*tags)
            .compact
            .select { |skill| SKILL_CATEGORIES[skill['category']] }
            .sort_by { |skill| skill_sort_key(skill) }
        end
      end

      def skills_rows
        skills.map do |skill|
          tag = skill['id_tag']
          w = fandom.all_skills_by_tag_id[tag] || {}
          category = SKILL_CATEGORIES[skill['category']]
          name = message(skill['name_id'])

          {
            'GroupName' => w['GroupName'] || name&.sub(/ \d+\z/, ''),
            'Name' => name,
            'WikiName' => skill_wikiname(tag),
            'TagID' => tag,
            'Scategory' => category,
            'RefineBase' => skill['refine_base'],
            'RefinePath' => refine_path(skill),
            'Required' => skill['prerequisites'].compact.presence,
            # the effect refines are exclusive to the units of the base weapon
            'Exclusive' => skill['exclusive'] || effect_refine?(skill) ? '1' : '0',
            'Properties' => ('enemy_only' if skill['enemy_only']),
            # (a refine is on the page of its base weapon)
            'OnWiki' => [tag, skill['refine_base']].any? { |t| fandom.all_skills_by_tag_id.key?(t) },
          }
        end
      end

      def skill_sort_key(skill)
        [
          message(skill['name_id']).to_s.downcase,
          REFINE_PATHS_ORDER.index(refine_path(skill)) || REFINE_PATHS_ORDER.size,
          skill['id_tag'],
        ]
      end

      def refine_path(skill)
        return if skill['refine_base'].nil?

        # effect & stat refines, only used by enemies (ex: "SID_魔器・聖杖ラトナ_神_RES")
        stat = skill['id_tag'][/_[^_]_([A-Z]{3})\z/, 1]
        return "skill1#{stat.downcase}" if stat
        return REFINE_PATHS[skill['refine_sort_id']] unless effect_refine?(skill)

        staff = names_from_mask(skill['wep_equip'], WEAPON_TYPES) == ['Colorless Staff']
        staff && skill['refine_sort_id'] == 2 ? 'skill2' : 'skill1'
      end

      def effect_refine?(skill)
        skill['refine_base'] && !REFINE_PATHS.key?(skill['refine_sort_id'])
      end

      # WikiName of a skill
      # if the wiki does not know it yet: its name, plus its RefinePath for a refine (as on the wiki,
      # ex: "Sword SKILL1"), since a refine has the same name as its base weapon
      def skill_wikiname(tag)
        wikiname = fandom.all_skills_by_tag_id[tag]&.dig('WikiName')
        return wikiname if wikiname

        skill = skills_by_tag[tag]
        return tag if skill.nil?
        return "#{skill_wikiname(skill['refine_base'])} #{refine_path(skill).upcase}" if skill['refine_base']

        message(skill['name_id']) || tag
      end

      def sacred_seal_costs_rows
        seals.filter_map do |seal|
          tag = seal['id_tag']
          # (the placeholder "SID_無し" has no name)
          { 'TagID' => tag } if message(skills_by_tag[tag]&.dig('name_id'))
        end
      end

      # the captain skills of Summoner Duels: they are not in the files of the other skills, and no unit has them
      def captain_skills_rows
        captain_skills.filter_map do |skill|
          tag = skill['id_tag']
          name = message("MID_REALTIME_PVP_SKILL_#{tag}")
          # (the placeholder "無し" has no name)
          next if name.nil?

          # (the page can have another name, ex: "Rallying Cry (Captain Skill)")
          { 'TagID' => tag, 'Name' => name, 'Page' => fandom.all_captain_skills_by_name.dig(name, 'Page') }
        end
      end
    end
  end
end
