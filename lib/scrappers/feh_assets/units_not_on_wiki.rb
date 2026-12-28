# frozen_string_literal: true

module Scrappers
  class FehAssets < Base
    # the units of the game the wiki does not have yet: what is usually read from the wiki is deduced from the assets,
    # until their page is created
    module UnitsNotOnWiki
      # costume of a seasonal unit, with its year since 2017 (ex: "ch51_13_Michaela_F_NewYear26", but neither
      # "ch00_71_Jomun_F_Legend01" nor the "..._ELECTION026" of the brave heroes)
      SEASONAL_FACE_FOLDER = /[A-Za-z](?:1[7-9]|[2-9]\d)\z/
      # ex: "_F_" or "_FM_" (two heroes)
      FACE_FOLDER_GENDER = /_([FMN]{1,2})_/

      private

      # same keys as the rows of `Fandom#all_units`
      def game_unit(person)
        @game_units ||= {}
        @game_units[person['id_tag']] ||= begin
          errors[:units_not_on_wiki] << person['id_tag']
          page = unit_full_name(person).tr('’', "'")

          {
            'Page' => page,
            'WikiName' => fandom.unit_pagename_to_wikiname(page),
            'TagID' => person['id_tag'],
            'IntID' => person['id_num'].to_s,
            'Origin' => game_unit_origin(person),
            'Gender' => person['face_folder'].to_s[FACE_FOLDER_GENDER, 1],
            'ReleaseDate' => game_unit_release_date(person)&.iso8601,
            'Properties' => seasonal?(person) ? 'special' : '',
          }
        end
      end

      # the most common games of the units of the same series
      def game_unit_origin(person)
        @origins_by_series ||=
          persons_by_tag
          .values
          .group_by { |x| x['series'] }
          .transform_values { |list| list.filter_map { |x| fandom_unit(x)&.dig('Origin') }.tally.max_by(&:last)&.first }
        @origins_by_series[person['series']]
      end

      # `timestamp`: one month after the release, only for the units joining a summoning pool
      # the other ones are released with the units of the same update (one day later for the Grand Hero Battles)
      def game_unit_release_date(person)
        return release_date_from_timestamp(person) if person['timestamp']

        dates = persons_of_same_update(person).filter_map { |x| release_date_from_timestamp(x) }.uniq
        dates.first if dates.one?
      end

      def release_date_from_timestamp(person)
        person['timestamp']&.to_date&.prev_month
      end

      def seasonal?(person)
        return seasonal_costume?(person) unless [KIND_DUO, KIND_HARMONIZED].include?(person['legendary']&.dig('kind'))

        persons_of_same_update(person).any? { |x| seasonal_costume?(x) }
      end

      def seasonal_costume?(person)
        person['face_folder'].to_s.match?(SEASONAL_FACE_FOLDER)
      end

      def persons_of_same_update(person)
        persons_by_update.find { |persons| persons.include?(person) } || []
      end
    end
  end
end
