# frozen_string_literal: true

require 'scrapers/fandom'
require 'scrapers/dataset/collection'

module Scrapers
  class Dataset < Base
    # defined before the modules of `Skills`, which use them when loaded
    class Skills < Collection
      # categories
      ## from fandom
      SKILL_CAT_WEAPON = 'weapon'
      SKILL_CAT_SACRED_SEAL = Fandom::SKILL_CAT_SACRED_SEAL
      SKILL_CAT_CAPTAIN = Fandom::SKILL_CAT_CAPTAIN
      ## custom
      SKILL_CAT_DUO = 'duo'
      SKILL_CAT_HARMONIZED = 'harmonized'
      SKILL_CAT_EMBLEM = 'emblem'
    end
  end
end
