# frozen_string_literal: true

require 'awesome_print'

lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

require 'scrapers/fandom'

x = Scrapers::Fandom.new
# x = Scrapers::Fandom.new(level: Logger::DEBUG)
x.log_and_launch(:scrape_everything)

# after code update

Dir['lib/scrapers/**/*.rb'].each { |file| load(file) }
# x = Scrapers::Fandom.new(level: Logger::DEBUG)
x.log_and_launch(:reset!)
x.log_and_launch(:scrape_everything)

# misc

load 'scrapers/fandom.rb'
x = Scrapers::Fandom.new(level: Logger::DEBUG)

x.reset_all_units!
x.scrape_units

load 'scrapers/fandom/summon_pool.rb'
x.reset_generic_summon_pool!
x.scrape_generic_summon_pool

load 'scrapers/fandom/summon_pool.rb'
x.reset_special_summon_pool!
x.scrape_special_summon_pool

load 'scrapers/fandom/divine_codes.rb'
x.reset_divine_codes!
x.scrape_divine_codes

# (the fill methods are in `Scrapers::Dataset`, cf. labs/scrapers/dataset.rb)

x.reset!

ap(x.all_units_by_wikiname.keys.select { |k| k.include?('Kiria') })
ap(x.current_generic_pool_by_unit_pagename.keys.select { |k| k.include?('Kiria') })
ap(x.current_generic_pool_by_unit_wikiname.keys.select { |k| k.include?('Kiria') })

_units_with_same_wikiname = x.all_units.group_by { |u| u['Page'] }.select { |_, v| v.size > 1 }

load 'scrapers/fandom/skills.rb'
x.reset_all_skills!
x.scrape_skills

x.all_skills.size

ap x.all_units_by_wikiname['Dagr Sunny Bloom']
ap(x.all_skills.find { |s| s['WikiName'] == 'SpdRes Rein 3' })

# TODO: Lyn is 4.5
ap x.all_units_by_wikiname.keys.select { |k| k.include?('Lyn') }.sort
ap x.all_units_by_wikiname['Lyn Ninja-Friend Duo']

_unit = x.all_units_by_wikiname['Timerra Desert Warrior']

y = x.all_units.group_by { |u| u[:max_score] }
y[nil].reject { |z| z['Properties']&.include?('enemy') }.size
# => must be 0

# data on summon pool

generic_summon_pool = x.all_units.reject { |u| u['Properties']&.include?('special') }.to_h do |unit|
  [unit['Page'], x.current_generic_pool_by_unit_pagename[unit['Page']]]
end

ap(generic_summon_pool.reject { |_, v| v })

_xs = x.all_units.reject { |u| u['Properties']&.include?('special') }

title = 'Zelot: Avowed Groom'
title = 'Rhys: Gentle Basker'
title = 'Zephiel: The Liberator'
title = 'Sharena: Princess of Askr'
title = 'Arlen: Mage of Khadein'
unit = x.all_units.find { |u| u['Page'] == title }
ap unit

# https://feheroes.fandom.com/wiki/Summonable_Heroes
x.count { |_,v| v.include?('5') }
# 22+21+17+18
x.count { |_,v| v&.include?('4') }
# 47+49+38+53
x.count { |_,v| v&.include?('4SR') }
# 77+58+48+38
