# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Units do
  subject(:units) { described_class.new(dataset) }

  let(:exports) { {} }
  let(:dataset) do
    instance_double(
      Scrappers::Dataset,
      errors: Hash.new { |h, k| h[k] = [] },
      constants: { units_genders: Set.new, games: Set.new },
      feh_assets: instance_double(
        Scrappers::FehAssets,
        all_units: f_units,
        all_units_by_tag_id: f_units.index_by { |x| x['TagID'] },
      ),
    )
  end
  let(:f_units) do
    [
      f_unit('PID_A', 'Properties' => 'brave,duo', 'ReleaseDate' => '2025-08-15', 'OnWiki' => true),
      f_unit('PID_B', 'Properties' => 'special', 'ReleaseDate' => '2026-10-07', 'OnWiki' => true),
      f_unit('PID_C', 'Properties' => 'special', 'ReleaseDate' => '2027-01-01', 'OnWiki' => false),
      f_unit('PID_D', 'Properties' => '', 'ReleaseDate' => nil, 'OnWiki' => true),
    ]
  end

  def f_unit(tag, attributes)
    {
      'TagID' => tag, 'WikiName' => tag, 'Page' => "#{tag}: Hero", 'IntID' => '1', 'Name' => tag, 'Title' => 'Hero',
      'Gender' => 'Female', 'Origin' => 'Fire Emblem Heroes', 'MoveType' => 'Infantry', 'WeaponType' => 'Red Sword',
    }.merge(attributes)
  end

  before do
    allow(dataset).to receive(:export_files) { |files| exports.merge!(files) }
    allow(dataset.feh_assets).to receive(:all_chosen_heroes_by_tag_id).and_return({})

    units.build
    units.all_units.each { |unit| unit[:is_in] = {} }
    units.all_units.first[:game8_id] = '123'
    units.all_units[2][:guide_id] = '456'
    units.fill_units_with_themes
    units.export_units
  end

  it 'exports what comes from the websites in units-extras.json' do
    flags = { is_brave: false, is_fallen: false, is_tt: false, is_ghb: false, is_special: false }

    expect(exports['units-extras.json'].call).to eq(
      [
        {
          id: 'PID_A', abbreviated_name: 'D!B!PID_A', gender: 'F', **flags, is_brave: true,
          release_date: '2025-08-15', theme: nil,
        },
        {
          id: 'PID_B', abbreviated_name: 'H!PID_B', gender: 'F', **flags, is_special: true,
          release_date: '2026-10-07', theme: :halloween,
        },
        # PID_C is not on the wiki yet: its guessed fields are only in units.json
        { id: 'PID_D', abbreviated_name: 'PID_D', gender: 'F', **flags },
      ],
    )
    expect(exports['units.json'].call).to include(a_hash_including(id: 'PID_C', theme: :new_year, is_special: true))
  end

  it 'exports the links in units-links.json, without guessing the page on the wiki' do
    expect(exports['units-links.json'].call).to eq(
      [
        { id: 'PID_A', game8_id: '123', fandom_id: 'PID_A%3A_Hero' },
        { id: 'PID_B', fandom_id: 'PID_B%3A_Hero' },
        { id: 'PID_C', guide_id: '456' },
        { id: 'PID_D', fandom_id: 'PID_D%3A_Hero' },
      ],
    )
    expect(exports['units.json'].call.find { |x| x[:id] == 'PID_C' }).not_to have_key(:fandom_id)
  end
end
