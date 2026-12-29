# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Units do
  subject(:units) { described_class.new(dataset) }

  let(:exports) { {} }
  let(:dataset) do
    instance_double(
      Scrappers::Dataset,
      errors: Hash.new { |h, k| h[k] = [] },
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
      'Gender' => 'Female',
    }.merge(attributes)
  end

  before do
    allow(dataset).to receive(:export_files) { |files| exports.merge!(files) }

    units.build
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
        # PID_C is not on the wiki yet: its fields are only guesses
        { id: 'PID_D', abbreviated_name: 'PID_D', gender: 'F', **flags },
      ],
    )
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
  end

  it 'records the units with the same abbreviated name' do
    f_units.last['Name'] = 'PID_A'
    f_units.last['Properties'] = 'brave,duo'
    units.build
    exports['units-extras.json'].call

    expect(dataset.errors[:units_with_same_abbr_name]).to eq([['D!B!PID_A', 'PID_A: Hero', 'PID_D: Hero']])
  end
end
