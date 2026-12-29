# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module Images
        # images of the game, uploaded to S3 separately
        GAME_IMAGES_URL = 'https://data.feh-peeler.com/assets/high/Common/Face'
        GAME_IMAGES = {
          thumbnail: 'Face_FC.png',
          art_a: 'Face.png',
          art_b: 'BtlFace.png',
          art_c: 'BtlFace_C.png',
          art_d: 'BtlFace_D.png',
        }.freeze
        RESPLENDENT_FOLDER_SUFFIX = 'EX01'

        def fill_units_with_images
          all_units.each do |unit|
            f_unit = asset_unit(unit)

            unit[:image_url_for_portrait] = unit_image_url(f_unit, :thumbnail)

            unit[:image_url_for_art_a] = unit_image_url(f_unit, :art_a)
            unit[:image_url_for_art_b] = unit_image_url(f_unit, :art_b)
            unit[:image_url_for_art_c] = unit_image_url(f_unit, :art_c)
            unit[:image_url_for_art_d] = unit_image_url(f_unit, :art_d)
            if unit[:properties].include?('resplendent')
              unit[:image_url_for_art_resp_a] = unit_image_url(f_unit, :art_resp_a)
              unit[:image_url_for_art_resp_b] = unit_image_url(f_unit, :art_resp_b)
              unit[:image_url_for_art_resp_c] = unit_image_url(f_unit, :art_resp_c)
              unit[:image_url_for_art_resp_d] = unit_image_url(f_unit, :art_resp_d)
            end

            if unit[:properties].include?('chosen')
              unit[:image_url_for_icon_chosen] = fandom.image_url(fandom.img_icon_chosen(chosen_element(unit)))
            end
            if unit[:properties].include?('legendary')
              unit[:image_url_for_icon_legendary] = fandom.image_url(fandom.img_icon_legendary(legendary_element(unit)))
            end
            if unit[:properties].include?('mythic')
              title = fandom.img_icon_mythic(mythic_element(unit), mythic_suffix(unit))
              unit[:image_url_for_icon_mythic] = fandom.image_url(title)
            end
          end

          nil
        end

        private

        # the image of the wiki, else the one of the game (units not on the wiki yet)
        def unit_image_url(f_unit, kind)
          fandom.image_url(fandom.public_send(:"unit_img_#{kind}", f_unit)) || game_image_url(f_unit, kind)
        end

        def game_image_url(f_unit, kind)
          folder = f_unit['FaceFolder']
          return if folder.nil?

          folder += RESPLENDENT_FOLDER_SUFFIX if kind.start_with?('art_resp_')
          "#{GAME_IMAGES_URL}/#{folder}/#{GAME_IMAGES.fetch(kind.to_s.sub('resp_', '').to_sym)}"
        end

        def mythic_suffix(unit)
          icon = mythic_icon(unit)
          icon == 1 ? '' : " 0#{icon}"
        end

        # 1, 2 or 3: the more extra effects, the higher
        def mythic_icon(unit)
          mythic = feh_assets.all_mythic_heroes_by_tag_id[unit[:id]]
          return 3 if mythic['MythicEffect3'] != 'None'
          return 2 if mythic['MythicEffect2'] != 'None'

          1
        end
      end
    end
  end
end
