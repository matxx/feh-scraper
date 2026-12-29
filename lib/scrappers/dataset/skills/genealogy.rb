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
          all_skills.each do |skill|
            required = asset_skill(skill)['Required']
            next if required.blank?

            skill[:downgrade_tag_ids] = required
            required.each do |downgrade_tag_id|
              downgrade = all_skills_by_tag_id[downgrade_tag_id]
              if downgrade.nil?
                errors[:skills_downgrades_not_found] << [skill[:wikiname], downgrade_tag_id]
                next
              end

              downgrade[:upgrade_tag_ids] ||= Set.new
              downgrade[:upgrade_tag_ids].add(skill[:tag_id])
            end
          end

          nil
        end
      end
    end
  end
end
