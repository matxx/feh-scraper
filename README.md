# FEH Scrapper

Extract data from Fandom, Game8 and the official pages and export it as JSON files: the ones of `scraped/` in
[feh-data](https://github.com/matxx/feh-data). The ones which only need the files of the game are made by
[feh-data-builder](https://github.com/matxx/feh-data-builder).

## Sources

- `Scrappers::FehAssets`: the units & skills (IDs, names, owners...), from
  [feh-assets-json](https://github.com/matxx/feh-assets-json).
  It is read from `FEH_ASSETS_JSON_PATH` if set, else from the clone next to this repo if any, else it is cloned from
  GitHub in `data/`.
- `Scrappers::Updates`: the dates of the refines & remixes, from `db/updates.json` of feh-data-builder. It is
  read from the clone next to this repo if any, else from GitHub.
- `Scrappers::Fandom`: what the assets do not have
  - names of the pages (`fandom_id`)
  - units: gender, release date, and the `brave`, `fallen`, `ghb`, `tempest` & `special` properties. A unit just added
    to the game has no page yet: its release date & `special` property are deduced from the assets
    (cf. `FehAssets::UnitsNotOnWiki`), only to compute the other files, never exported
  - availabilities: summoning pools, banners, distributions, divine codes
- `Scrappers::Game8`: ratings
- `Scrappers::Pages`: IDs of the official guide & FEH pass

## Extras & links

`units-extras.json` & `skills-extras.json` have the fields that only the websites know, or know better than the assets.
They override the ones of `units.json` & `skills.json` of feh-data-builder: `false` & `null` remove a wrong guess, a
missing field keeps it.
The units not on the wiki yet are not there: feh-data-builder guesses their fields from the assets.

`units-links.json` & `skills-links.json` have the IDs of the pages on Fandom, Game8, the official guide & FEH pass.
They are never guessed.

## TODO

### Features

1. unit tests

1. reverse engineer FEH exchanges ? (<https://www.reddit.com/r/FireEmblemHeroes/comments/6oqm74/network_decoding_of_feheroes_data/>)

1. unit IDs: when the TagID of a unit differs between the wiki & the game, the export keeps the wiki one
   (listed in the errors as `units_with_different_tag_id_on_wiki`), to switch to the game one later
   - Sharena: Borrowed Divinity: `PID_シャロン22025味方` (wiki) vs `PID_シャロン2味方` (game)

### QoL

### Fixes

1. refactor rarities with BigDecimal ? (comparison to 4.5 (float) can be incorrect)

## Log levels

- `Logger::ERROR` : what went wrong (ex: a page which can not be extracted)
- `Logger::WARN` : what is skipped or retried
- `Logger::INFO` (default) : which method is currently being run, and the data being fetched
- `Logger::DEBUG` : technical details, and what is already done
