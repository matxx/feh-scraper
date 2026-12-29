# frozen_string_literal: true

require 'mediawiki_api'

require 'scrapers/base'
require 'scrapers/fandoms/banner_focuses'
require 'scrapers/fandoms/distributions'
require 'scrapers/fandoms/divine_codes'
require 'scrapers/fandoms/skills'
require 'scrapers/fandoms/summon_pool'
require 'scrapers/fandoms/units'
require 'scrapers/fandoms/utils'

module Scrapers
  # only scrapes the data from the wiki (the units & skills are built, filled & exported by `Scrapers::Dataset`)
  # for the units & skills, only what feh-assets-json does not have is scraped (cf. `Scrapers::FehAssets`)
  # the keys of the scraped hashes are the names of the fields of the cargo tables (strings)
  class Fandom < Base
    include Scrapers::Fandoms::BannerFocuses
    include Scrapers::Fandoms::Distributions
    include Scrapers::Fandoms::DivineCodes
    include Scrapers::Fandoms::Skills
    include Scrapers::Fandoms::SummonPool
    include Scrapers::Fandoms::Units
    include Scrapers::Fandoms::Utils

    attr_reader :client, :now, :errors, :logger

    BATCH_SIZE = 500

    def initialize(level: Logger::INFO)
      @now = Time.now

      @client = MediawikiApi::Client.new 'https://feheroes.fandom.com/api.php'
      username = ENV.fetch('WIKIBOT_USERNAME', '')
      password = ENV.fetch('WIKIBOT_PASSWORD', '')
      client.log_in(username, password) unless username.empty? || password.empty?

      @logger = Logger.new($stdout)
      logger.level = level

      setup_accents_table

      boot
      setup_s3

      super
    end

    # resets the scraped data, except the responses of the wiki
    # so the next `scrape_everything` re-scrapes from the wiki responses (without any request)
    # (to query the wiki again, call `reset_wiki_cache!` before)
    def reset!
      boot
      reset_all_scraped_data!
    end

    # table: name of the cargo table to query again (ex: 'Skills'), or nil for all tables
    def reset_wiki_cache!(table = nil)
      if table
        @wiki_cache&.delete_if { |key, _| key.first == table }
      else
        @wiki_cache = nil
      end
    end

    def scrape_everything
      log_and_launch(:scrape_units)
      log_and_launch(:scrape_skills)
      log_and_launch(:scrape_generic_summon_pool)
      log_and_launch(:scrape_special_summon_pool)
      log_and_launch(:scrape_divine_codes)
      log_and_launch(:scrape_banner_focuses)
      log_and_launch(:scrape_summoning_events)
      log_and_launch(:scrape_distributions)

      nil
    end

    def inspect
      "<#{self.class} @now=#{now}>"
    end

    private

    def boot
      @errors = empty_errors
    end

    # the divine codes are not reset (not altered by the fill methods)
    def reset_all_scraped_data!
      reset_all_banners!
      reset_all_distributions!
      reset_all_skills!
      reset_all_units!
      reset_generic_summon_pool!
      reset_special_summon_pool!
    end

    def empty_errors
      Hash.new { |h, k| h[k] = [] }
    end

    def retry_wiki_error?(error)
      if error.message.include?('unexpected HTTP response (503)')
        logger.warn '--- unexpected HTTP response (503) : retrying in a few'
        sleep 2
        return true
      end

      if error.message.include?('unexpected HTTP response (522)')
        logger.warn '--- unexpected HTTP response (522) : retrying in a few'
        sleep 2
        return true
      end

      if error.message.include?('ratelimited')
        logger.warn '--- rate limit exceeded : going to sleep'
        sleep 5
        return true
      end

      false
    end

    # responses are cached (cf. `reset!` & `reset_wiki_cache!`)
    # a deep copy is returned, so the fill methods never alter the cached responses
    def retrieve_all_pages(table, fields, limit: BATCH_SIZE, cycle_limit: nil)
      @wiki_cache ||= {}
      key = [table, fields, limit, cycle_limit]
      @wiki_cache[key] ||= query_all_pages(table, fields, limit:, cycle_limit:)
      Marshal.load(Marshal.dump(@wiki_cache[key]))
    end

    def query_all_pages(table, fields, limit:, cycle_limit:)
      pages = []
      offset = 0
      cycle = 1
      loop do
        response =
          begin
            logger.info %{-- querying table "#{table}" (with limit: #{limit}, offset: #{offset})}
            client.action(
              :cargoquery,
              tables: table,
              fields: fields.join(','),
              offset:,
              limit:,
            )
          rescue MediawikiApi::ApiError, MediawikiApi::HttpError => e
            raise e unless retry_wiki_error?(e)

            retry
          end
        # logger.warn "--- number of results : #{response.data.size}"
        break if response.data.empty?

        pages += response.data.map { |d| d['title'] }
        break if response.data.size < limit

        offset += limit
        cycle += 1
        break if cycle_limit && cycle_limit < cycle

        sleep 5 # try to avoid rate limits
      end
      pages
    end
  end
end
