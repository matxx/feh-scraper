# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Units do
  subject(:units) { described_class.new(dataset) }

  let(:dataset) do
    instance_double(
      Scrappers::Dataset,
      feh_assets: instance_double(
        Scrappers::FehAssets,
        all_mythic_heroes_by_tag_id: {
          'PID_A' => { 'MythicEffect2' => 'None', 'MythicEffect3' => 'None' },
          'PID_B' => { 'MythicEffect2' => 'Light', 'MythicEffect3' => 'None' },
          'PID_C' => { 'MythicEffect2' => 'Light', 'MythicEffect3' => 'Light' },
        },
      ),
    )
  end

  it 'gives the icon of the mythic heroes from their extra effects' do
    icons = ['PID_A', 'PID_B', 'PID_C'].map { |id| units.send(:mythic_icon, { id: }) }
    suffixes = ['PID_A', 'PID_B', 'PID_C'].map { |id| units.send(:mythic_suffix, { id: }) }

    expect(icons).to eq([1, 2, 3])
    expect(suffixes).to eq(['', ' 02', ' 03'])
  end
end
