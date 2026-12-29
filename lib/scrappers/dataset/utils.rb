# frozen_string_literal: true

require 'active_support'
require 'active_support/core_ext/object/blank'
require 'erb'

require 'scrappers/base'

module Scrappers
  class Dataset < Base
    module Utils
      OBFUSCATED_KEYS = {
        owner_lowest_rarity_when_obtained: :olrwo,
        # owner_lowest_rarity_for_inheritance: :olrfi,

        generic_summon_pool: :gsp,
        special_summon_pool: :ssp,
        heroic_grails: :hg,
        normal_divine_codes: :dc,
        limited_divine_codes: :ldc,
        focus_only: :foc,
      }.freeze

      def keys_for_is_in
        @keys_for_is_in ||= hash_for_is_in.keys
      end

      def hash_for_is_in
        {
          generic_summon_pool: false,
          special_summon_pool: false,
          heroic_grails: false,
          normal_divine_codes: false,
          limited_divine_codes: false,
          focus_only: false,
        }
      end

      def hash_for_lowest_rarity
        {
          generic_summon_pool: nil,
          special_summon_pool: nil,
          heroic_grails: nil,
          normal_divine_codes: nil,
          limited_divine_codes: nil,
          focus_only: nil,
        }
      end

      def obfuscate_keys(hash)
        hash.transform_keys { |k| OBFUSCATED_KEYS[k] }
      end

      def true_or_nil(bool)
        bool ? true : nil
      end

      # ex: "Light & Shadow: Part 2" => "Light_%26_Shadow%3A_Part_2"
      def escape_url_part(str)
        return if str.nil?

        ERB::Util.url_encode(str.tr(' ', '_'))
      end

      def sort_by_id(items)
        items.sort_by { |item| item[:id].to_s }
      end

      def sanitize_name(str)
        return if str.nil?

        str
          .gsub('&quot;', '"')
          .gsub('&amp;', '&')
      end
    end
  end
end
