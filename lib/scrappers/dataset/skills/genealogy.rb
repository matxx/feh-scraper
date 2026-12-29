# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Skills < Collection
      module Genealogy
        def fill_skills_with_base_id
          all_skills.each do |skill|
            f_skill = asset_skill(skill)
            next if f_skill['RefineBase'].nil?

            base_id = f_skill['RefineBase']
            skill[:base_id] = base_id

            base = all_skills_by_tag_id[base_id]
            next (errors[:base_skill_not_found] << [skill[:wikiname], base_id]) if base.nil?

            base[:refine_ids] ||= []
            base[:refine_ids] << skill[:id]
          end

          nil
        end

        def fill_skills_with_genealogy
          fill_with_genealogy(all_skills, all_skills_by_tag_id, :skills)
        end

        def fill_seals_with_genealogy
          fill_with_genealogy(all_seals, all_seals_by_tag_id, :seals)
        end

        private

        def fill_with_genealogy(items, items_by_tag_id, prefix)
          items.each do |item|
            required = asset_skill(item)['Required']
            next if required.blank?

            item[:downgrade_tag_ids] = required
            item[:downgrade_tag_ids].each do |downgrade_tag_id|
              downgrade = items_by_tag_id[downgrade_tag_id]
              if downgrade.nil?
                errors[:"#{prefix}_downgrades_not_found"] << [item[:wikiname], downgrade_tag_id]
                next
              end

              downgrade[:upgrade_tag_ids] ||= Set.new
              downgrade[:upgrade_tag_ids].add(item[:tag_id])
            end
          end

          # rubocop:disable Style/CombinableLoops
          # this loop needs all the downgrades/upgrades to be filled,
          # so it can not be combined with previous loop
          items.each do |item|
            next if asset_skill(item)['Required'].present?

            rec_fill_tier(item, 1, items_by_tag_id, prefix)
          end
          # rubocop:enable Style/CombinableLoops

          nil
        end

        def rec_fill_tier(item, tier, items_by_tag_id, prefix)
          item[:tier] = tier
          return if item[:upgrade_tag_ids].nil?

          item[:upgrade_tag_ids].each do |tag_id|
            upgrade = items_by_tag_id[tag_id]
            if upgrade.nil?
              errors[:"#{prefix}_upgrades_not_found"] << [asset_skill(item)['Name'], tier, tag_id]
              next
            end

            rec_fill_tier(upgrade, tier + 1, items_by_tag_id, prefix)
          end
        end
      end
    end
  end
end
