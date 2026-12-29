# frozen_string_literal: true

require 'active_support/core_ext/module/delegation'

require 'scrapers/base'
require 'scrapers/dataset/utils'

module Scrapers
  class Dataset < Base
    # a list of items (units, skills...) built from the scraped data,
    # then filled with extra data (`fill_*` methods), then exported
    #
    # an item only holds what is exported or needed by the `fill_*` methods (symbol keys)
    # the scraped data is retrieved from the original feh_assets hash when needed (cf. `asset_unit` & `asset_skill`)
    class Collection
      include Scrapers::Dataset::Utils

      attr_reader :dataset

      delegate(
        :fandom,
        :feh_assets,
        :updates,
        :game8,
        :pages,
        :errors,
        :logger,
        :export_files,
        :units,
        :skills,
        :game8_ratings,
        to: :dataset,
      )

      def initialize(dataset)
        @dataset = dataset
      end

      def log_and_launch(method)
        logger.info "[#{self.class}] #{method}"
        send(method)
      end

      def inspect
        "<#{self.class}>"
      end
    end
  end
end
