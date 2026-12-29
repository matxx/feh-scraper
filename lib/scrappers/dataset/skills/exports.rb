# frozen_string_literal: true

require 'scrappers/dataset/collection'
require 'scrappers/dataset/skills/categories'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module Exports
        SKILLS_WITHOUT_OWNERS = {
          SKILL_CAT_WEAPON => {
            'Keen Gronnwolf' => {
              addition_date: '2017-12-02',
              release_date:  '2017-12-02',
              version:       '2.0',
            },
            'Slaying Spear' => {
              addition_date: '2018-09-14',
              release_date:  '2018-09-14',
              version:       '2.9',
            },
            'Atlas+' => {
              addition_date: '2020-03-31',
              release_date:  '2020-03-31',
              version:       '4.3',
            },
          },
        }.freeze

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

        # owners of the duo/harmonized/emblem skills
        def custom_skill_owners(heroes, error_key)
          heroes.filter_map do |hero|
            owner = units.all_units_by_id[hero['TagID']]
            next (errors[error_key] << hero['TagID']) && nil if owner.nil?

            [hero, owner]
          end
        end

        def custom_skills_owners(suffix = nil)
          [
            [SKILL_CAT_DUO, feh_assets.all_duo_heroes, 'DuoSkill'],
            [SKILL_CAT_HARMONIZED, feh_assets.all_harmonized_heroes, 'HarmonizedSkill'],
            [SKILL_CAT_EMBLEM, feh_assets.all_emblem_heroes, 'Effect'],
          ].flat_map do |category, heroes, desc_key|
            error_key = [category, 'skill_without_owner', suffix].compact.join('_').to_sym
            custom_skill_owners(heroes, error_key).map do |hero, owner|
              [category, hero, owner, hero[desc_key]]
            end
          end
        end

        # what skills-extras.json & skills-links.json are made from
        def skills_rows
          @skills_rows ||=
            (relevant_skills + relevant_seals).map { |skill| skill_as_json(skill) } +
            custom_skills_owners.map { |category, _hero, owner, _desc| custom_skill_as_json(category, owner) }
        end

        def custom_skill_as_json(category, owner)
          {
            id: custom_id(category, owner),
            game8_id: owner[:game8_id],
            fandom_id: units.asset_unit(owner)['OnWiki'] ? escape_url_part(owner[:page]) : nil,
            name: sanitize_name(owner[:page]),
            category:,

            is_prf: true,
            tier: 1,

            # addition_date: owner['AdditionDate'],
            release_date:  units.asset_unit(owner)['ReleaseDate'],
            version:       owner[:version],
          }.compact
        end

        # the owner which gives its release date to a skill without update
        def first_owner_detail(skill)
          skill[:owner_details]
            &.reject { |us| us['additionDate'].blank? }
            &.min_by { |us| us['additionDate'] }
        end

        def skill_as_json(skill)
          f_skill = asset_skill(skill)
          category = skill[:category]

          tier = skill[:tier]
          sp = f_skill['SP'].to_i unless category == SKILL_CAT_PASSIVE_X
          cd = f_skill['Cooldown'] == '-1' ? nil : f_skill['Cooldown'].to_i if category == SKILL_CAT_SPECIAL
          might = f_skill['Might'].presence&.to_i
          range = f_skill['UseRange'].presence&.to_i

          constants[:skills_max_tier] = tier if tier && constants[:skills_max_tier] < tier
          constants[:skills_max_sp] = sp if sp && constants[:skills_max_sp] < sp
          constants[:skills_max_cd] = cd if cd && constants[:skills_max_cd] < cd
          constants[:skills_max_might] = might if might && constants[:skills_max_might] < might
          constants[:skills_max_range] = range if range && constants[:skills_max_range] < range

          # filled from the updates (cf. `fill_skills_with_updates`)
          release_date  = skill[:release_date]
          version       = skill[:version]

          owner_detail = first_owner_detail(skill)
          if release_date.present?
            # dates already known
          elsif owner_detail
            unit = units.all_units_by_id[owner_detail['UnitTagID']]
            if unit.nil?
              errors[:owner_not_found] << owner_detail['UnitTagID']
            else
              release_date  = owner_detail['additionDate']
              version       =
                if release_date == units.asset_unit(unit)['ReleaseDate']
                  unit[:version]
                else
                  version_for_date(release_date)
                end
            end
          elsif category != SKILL_CAT_SACRED_SEAL
            data =
              if f_skill['Name'].include?('Keen Blárwolf') || f_skill['Name'].include?('Keen Rauðrwolf')
                # 3 same tomes in 3 different colors
                # but only one got an owner (the green)
                # all wiki pages got created on 2017-11-17
                # but since green gets the owner dates
                # lets use those for all three
                SKILLS_WITHOUT_OWNERS[SKILL_CAT_WEAPON]['Keen Gronnwolf']
              elsif f_skill['Name'].include?('Armorsmasher') || f_skill['Name'].include?('Slaying Hammer')
                # 3 same weapons in 3 different colors
                # but only one got an owner (the lance/blue)
                # all wiki pages got created on 2017-11-17
                # but since lance/blue gets the owner dates
                # lets use those for all three
                SKILLS_WITHOUT_OWNERS[SKILL_CAT_WEAPON]['Slaying Spear']
              else
                SKILLS_WITHOUT_OWNERS.dig(category, f_skill['Name'])
              end
            if data.nil?
              errors[:no_owner] << { cat: category, wikiname: skill[:wikiname] }
            else
              # addition_date = data[:addition_date]
              release_date  = data[:release_date]
              version       = data[:version]
            end
          end

          name = skill_name(f_skill)

          errors[:missing_tier_on_skill] << name if tier.nil?

          weapons_restrictions = sanitize_weapon_restriction(f_skill)

          is_prf = f_skill['Exclusive'] == '1'

          errors[:missing_refine_image] << name if skill[:base_id].present? && skill[:image_url].blank?

          weapon_type = sanitize_weapon_type(f_skill)
          refine_kind = f_skill['RefinePath'].presence
          if refine_kind == 'skill2' && weapon_type != self.class::WEAPON_C_ST
            errors[:skill2_refine_on_non_staff] << skill[:wikiname]
          end

          fandom_id = skill_page_title(f_skill).tr('/', '_')

          res = {
            id: skill[:id],
            base_id: skill[:base_id],
            game8_id: skill[:game8_id],
            fandom_id: f_skill['OnWiki'] ? escape_url_part(fandom_id) : nil,

            name:,
            category:,
            weapon_type:,

            image_url: skill[:image_url],
            icon_id: f_skill['IconID'],

            is_prf: true_or_nil(is_prf),
            is_arcane: true_or_nil(f_skill['Properties']&.include?('arcane')),
            sp:,
            tier:,
            range:,
            might:,

            has_refine: true_or_nil(skill[:refine_ids].present?),
            refines_max_sp: skill[:refine_ids]&.map { |id| asset_skill(all_skills_by_tag_id[id])['SP'].to_i }&.max,
            refine_kind:,

            cd:,
            eff: f_skill['WeaponEffectiveness'].presence&.split(','),

            restrictions: (
              if is_prf
                nil
              else
                {
                  moves: sanitize_move_restriction(f_skill),
                  weapons: weapons_restrictions,
                }
              end
            ),

            # addition_date:,
            release_date:,
            release_date_verified: skill[:release_date_verified],
            version:,
          }

          items_by_tag_id = category == SKILL_CAT_SACRED_SEAL ? all_seals_by_tag_id : all_skills_by_tag_id
          if skill[:upgrade_tag_ids]
            upgrade_ids = skill[:upgrade_tag_ids].filter_map do |tag_id|
              upgrade = items_by_tag_id[tag_id]
              if upgrade.nil?
                errors[:skills_upgrades_without_skill] << [skill[:wikiname], tag_id]
                next
              end

              upgrade[:id]
            end
            res[:upgrade_ids] = upgrade_ids.sort
          end
          if skill[:downgrade_tag_ids]
            downgrade_ids = skill[:downgrade_tag_ids].filter_map do |tag_id|
              downgrade = items_by_tag_id[tag_id]
              if downgrade.nil?
                errors[:skills_downgrades_without_skill] << [skill[:wikiname], tag_id]
                next
              end

              downgrade[:id]
            end
            res[:downgrade_ids] = downgrade_ids.sort
          end

          res.compact
        end

        def sanitize_move_restriction(f_skill, prefix = :skill)
          can_use = f_skill['CanUseMove'].split(/,[[:space:]]*/)
          can_use.uniq!

          errors[:"#{prefix}_with_unknown_move_restrictions"] << f_skill['WikiName'] if (can_use - ALL_MOVES).any?

          case can_use.length
          when 1, 2
            { can_use: }
          when 3
            { can_not_use: ALL_MOVES - can_use }
          when 4
            { none: true }
          else
            errors[:"#{prefix}_with_weird_move_restrictions"] << f_skill['WikiName']
            {}
          end
        end

        def skill_availabilities_as_json
          relevant_skills.map { |skill| skill_availability_as_json(skill) } +
            custom_skills_owners(:ter).map do |category, _hero, owner, _desc|
              custom_skill_avail_as_json(custom_id(category, owner), owner)
            end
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
