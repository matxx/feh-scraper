# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'logger'

require 'active_support/core_ext/enumerable'
require 'active_support/core_ext/date/calculations'
require 'active_support/core_ext/object/blank'
require 'active_support/core_ext/string/conversions'
require 'active_support/inflector/transliterate'

require 'scrapers/base'
require 'scrapers/feh_assets/repository'
require 'scrapers/feh_assets/skills'
require 'scrapers/feh_assets/units'
require 'scrapers/feh_assets/units_not_on_wiki'

module Scrapers
  # Reads the game data from feh-assets-json (https://github.com/matxx/feh-assets-json, JSON dumps of the game assets)
  #
  # The rows have the same keys as the ones of the wiki tables they replace ("Units", "Skills", "UnitSkills"...).
  # What the assets do not have is added from the wiki (cf. `Fandom`), the rows being matched by TagID :
  # - the names used by the wiki (page names, WikiName, GroupName)
  # - unit fields : gender, release date, and the
  #   'brave' / 'fallen' / 'ghb' / 'tempest' / 'special' properties
  # For the units unknown to the wiki (just added to the game), the ones needed here are deduced from the assets
  # (cf. `UnitsNotOnWiki`).
  # The skills unknown to the wiki are ignored, except the ones of the units & their refines.
  class FehAssets < Base
    include Scrapers::FehAssets::Repository
    include Scrapers::FehAssets::Skills
    include Scrapers::FehAssets::Units
    include Scrapers::FehAssets::UnitsNotOnWiki

    # the assets
    attr_reader(
      :persons_by_update,
      :persons_by_tag,
      :skills_by_tag,
      :captain_skills,
      :seals,
      :resplendent_tags,
      :messages,
    )

    # the rows
    attr_reader(
      :all_units,
      :all_units_by_tag_id,
      :all_unit_skills,
      :all_unit_skills_by_unit_tag_id,
      :all_unit_skills_by_skill_tag_id,
      :all_skills,
      :all_skills_by_tag_id,
      :all_sacred_seal_costs,
      :all_captain_skills,
    )

    attr_reader :logger, :errors, :fandom, :updates

    WEAPON_TYPES = [
      'Red Sword', 'Blue Lance', 'Green Axe',
      'Red Bow', 'Blue Bow', 'Green Bow', 'Colorless Bow',
      'Red Dagger', 'Blue Dagger', 'Green Dagger', 'Colorless Dagger',
      'Red Tome', 'Blue Tome', 'Green Tome', 'Colorless Tome',
      'Colorless Staff',
      'Red Breath', 'Blue Breath', 'Green Breath', 'Colorless Breath',
      'Red Beast', 'Blue Beast', 'Green Beast', 'Colorless Beast',
    ].freeze

    ELEMENTS = [nil, 'Fire', 'Water', 'Wind', 'Earth', 'Light', 'Dark', 'Astra', 'Anima'].freeze
    MYTHIC_ELEMENTS = ['Light', 'Dark', 'Astra', 'Anima'].freeze

    # `legendary.kind` of a Person
    KIND_LEGENDARY_OR_MYTHIC = 1
    KIND_DUO = 2
    KIND_HARMONIZED = 3
    PROPERTY_BY_KIND = {
      2 => 'duo',
      3 => 'harmonized',
      4 => 'ascended',
      5 => 'rearmed',
      6 => 'attuned',
      7 => 'emblem',
      8 => 'aided',
      9 => 'entwined',
      10 => 'chosen',
      11 => 'vista',
    }.freeze
    # the only unit properties kept from the wiki
    # ('special': `random_pool` does not match the special summon pool,
    # 'ghb' & 'tempest': both are in HolyGrail, without distinction)
    PROPERTIES_FROM_WIKI = ['brave', 'fallen', 'ghb', 'tempest', 'special'].freeze

    # `category` of a Skill => `Scategory` of the wiki
    SKILL_CATEGORIES = {
      0 => 'weapon',
      1 => 'assist',
      2 => 'special',
      3 => 'passivea',
      4 => 'passiveb',
      5 => 'passivec',
      6 => 'passivex',
      7 => 'sacredseal',
      10 => 'captain',
    }.freeze

    # `refine_sort_id` of a refined weapon => `RefinePath` of the wiki
    # (the effect refines are 'skill1', except the second one of staves: 'skill2')
    REFINE_PATHS = {
      101 => 'atk',
      102 => 'spd',
      103 => 'def',
      104 => 'res',
    }.freeze
    # base skill, then its effect refines (skill1 before skill2), then its stat refines
    REFINE_PATHS_ORDER = [nil, 'skill1', 'skill2', *REFINE_PATHS.values].freeze

    # fandom & updates must be scraped before (cf. `scrape_everything`)
    def initialize(fandom:, updates:, level: Logger::INFO)
      @fandom = fandom
      @updates = updates
      @logger = Logger.new($stdout)
      logger.level = level

      boot

      super
    end

    def reset!
      kept = ['@fandom', '@updates', '@logger']
      instance_variables.each { |name| remove_instance_variable(name) unless kept.include?(name.to_s) }
      boot

      nil
    end

    def scrape_everything
      log_and_launch(:load_assets)
      log_and_launch(:build_units)
      log_and_launch(:build_skills)

      nil
    end

    def load_assets
      logger.info "-- loading feh-assets-json from #{path}"
      @persons_by_update = load_files('Common/SRPG/Person')
      @persons_by_tag = persons_by_update.flatten.index_by { |x| x['id_tag'] }
      @skills_by_tag = load_list('Common/SRPG/Skill').index_by { |x| x['id_tag'] }
      @captain_skills = load_list('Common/SRPG/RealTimePvP/CaptainSkill')
      @seals = load_list('Common/SRPG/SkillAccessory')
      @resplendent_tags = load_list('Common/SubscriptionCostume').to_set { |x| x['hero_id'] }
      @messages = load_list('USEN/Message/Data').to_h { |x| [x['key'], x['value']] }

      nil
    end

    def build_units
      @all_units = units_rows
      @all_units_by_tag_id = all_units.index_by { |x| x['TagID'] }

      @all_unit_skills = unit_skills_rows
      @all_unit_skills_by_unit_tag_id = all_unit_skills.group_by { |x| x['UnitTagID'] }
      @all_unit_skills_by_skill_tag_id = all_unit_skills.group_by { |x| x['SkillTagID'] }

      nil
    end

    def build_skills
      @all_skills = skills_rows
      @all_skills_by_tag_id = all_skills.index_by { |x| x['TagID'] }
      @all_sacred_seal_costs = sacred_seal_costs_rows
      @all_captain_skills = captain_skills_rows

      nil
    end

    def inspect
      "<#{self.class}>"
    end

    private

    def boot
      @errors = Hash.new { |h, k| h[k] = [] }
    end

    def load_list(dir)
      load_files(dir).flatten
    end

    # content of each file (one per update)
    def load_files(dir)
      files = Dir[File.join(path, 'files/assets', dir, '*.json')]
      raise "no file found in #{dir} (feh-assets-json: #{path})" if files.empty?

      files.map { |file| JSON.parse(File.read(file)) }
    end

    def message(key)
      return if key.nil?

      messages[key]
    end

    def names_from_mask(mask, names)
      names.each_with_index.filter_map { |name, index| name if mask.to_i.anybits?(1 << index) }
    end
  end
end
