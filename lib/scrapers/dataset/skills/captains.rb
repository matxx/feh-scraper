# frozen_string_literal: true

require 'scrapers/dataset/collection'

module Scrapers
  class Dataset < Base
    class Skills < Collection
      # the captain skills of Summoner Duels, which are not in `all_skills`: no unit has them
      # (only their links: feh-data-builder already has their release dates)
      module Captains
        # same IDs as feh-data-builder
        CAPTAIN_ID_PREFIX = 'CAPTAIN_'

        private

        def captain_id(f_captain)
          "#{CAPTAIN_ID_PREFIX}#{f_captain['TagID']}"
        end

        # (game8 only has a list of them, without a page for each)
        def captain_links_as_json
          feh_assets.all_captain_skills.map do |f_captain|
            { id: captain_id(f_captain), fandom_id: escape_url_part(sanitize_name(f_captain['Page'])) }
          end
        end
      end
    end
  end
end
